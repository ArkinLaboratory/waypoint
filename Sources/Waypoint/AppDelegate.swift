import AppKit
import SwiftUI
import Combine

final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class PassivePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let store = Store()

    private var stripPanel: PassivePanel!
    private var boardPanel: KeyablePanel!
    private var stripHosting: NSHostingView<AnyView>!
    private var boardHosting: NSHostingView<AnyView>!
    private var historyWindow: NSWindow?

    private var hotKey: HotKey?
    private var keyMonitor: Any?
    private var clickMonitor: Any?
    private var cancellables = Set<AnyCancellable>()

    // strip dragging
    private var dragInitialMouseY: CGFloat?
    private var dragInitialFrameY: CGFloat?

    private var boardVisible: Bool { boardPanel?.isVisible ?? false }

    private var screen: NSScreen { NSScreen.main ?? NSScreen.screens[0] }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let actions = BoardActions(
            collapse: { [weak self] in self?.collapseBoard() },
            openHistory: { [weak self] in self?.openHistory() },
            quit: { [weak self] in self?.quit() }
        )

        buildStripPanel(actions: actions)
        buildBoardPanel(actions: actions)
        layoutStrip()
        stripPanel.orderFrontRegardless()

        hotKey = HotKey { [weak self] in
            Task { @MainActor in self?.toggleBoard() }
        }

        installKeyMonitor()
        installClickMonitor()
        store.saveNow()

        // Re-layout panels when the model changes (row/column count, theme, …)
        store.objectWillChange
            .debounce(for: .milliseconds(80), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.relayout() }
            .store(in: &cancellables)
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.saveNow()
    }

    // MARK: - Panel construction

    private func buildStripPanel(actions: BoardActions) {
        let view = MiniStripView(
            store: store,
            actions: actions,
            expand: { [weak self] in self?.expandBoard() }
        )
        .gesture(stripDragGesture())

        stripHosting = NSHostingView(rootView: AnyView(view))

        let panel = PassivePanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = false
        panel.contentView = stripHosting
        stripPanel = panel
    }

    private func buildBoardPanel(actions: BoardActions) {
        let view = BoardView(store: store, actions: actions)
        boardHosting = NSHostingView(rootView: AnyView(view))

        let panel = KeyablePanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.delegate = self
        panel.contentView = boardHosting
        boardPanel = panel
    }

    // MARK: - Layout

    private func relayout() {
        layoutStrip()
        if boardVisible { layoutBoard(animated: false) }
    }

    private func layoutStrip() {
        let size = stripHosting.fittingSize
        let vis = screen.visibleFrame
        let yFrac = CGFloat(store.doc.stripYFraction)
        var y = vis.maxY - yFrac * vis.height - size.height / 2
        y = min(max(y, vis.minY + 8), vis.maxY - size.height - 8)
        let x = vis.maxX - size.width
        stripPanel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }

    private func layoutBoard(animated: Bool) {
        let size = boardHosting.fittingSize
        let vis = screen.visibleFrame
        let strip = stripPanel.frame
        var x = strip.minX - size.width - 10
        var y = strip.midY - size.height / 2
        x = min(max(x, vis.minX + 8), vis.maxX - size.width - 8)
        y = min(max(y, vis.minY + 8), vis.maxY - size.height - 8)
        let frame = NSRect(x: x, y: y, width: size.width, height: size.height)
        if animated {
            boardPanel.setFrame(frame, display: true)
        } else {
            boardPanel.setFrame(frame, display: true)
        }
    }

    // MARK: - Expand / collapse

    func toggleBoard() {
        boardVisible ? collapseBoard() : expandBoard()
    }

    func expandBoard() {
        layoutBoard(animated: false)
        boardPanel.alphaValue = 0
        boardPanel.orderFrontRegardless()
        boardPanel.makeKey()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            boardPanel.animator().alphaValue = 1
        }
    }

    func collapseBoard() {
        guard boardVisible else { return }
        store.renamingStreamID = nil
        store.renamingStageID = nil
        store.editingNoteStreamID = nil
        store.showSettings = false
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.14
            boardPanel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                self?.boardPanel.orderOut(nil)
                self?.boardPanel.alphaValue = 1
            }
        })
    }

    func quit() {
        store.saveNow()
        NSApp.terminate(nil)
    }

    // MARK: - History window

    func openHistory() {
        if historyWindow == nil {
            let hosting = NSHostingView(rootView: AnyView(HistoryView(store: store)))
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 660, height: 460),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered, defer: false
            )
            win.title = "Waypoint — History"
            win.isReleasedWhenClosed = false
            win.contentView = hosting
            win.center()
            historyWindow = win
        }
        historyWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - Strip dragging (vertical, along the edge)

    private func stripDragGesture() -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { [weak self] _ in
                guard let self else { return }
                let mouseY = NSEvent.mouseLocation.y
                if self.dragInitialMouseY == nil {
                    self.dragInitialMouseY = mouseY
                    self.dragInitialFrameY = self.stripPanel.frame.origin.y
                }
                guard let m0 = self.dragInitialMouseY, let f0 = self.dragInitialFrameY else { return }
                let vis = self.screen.visibleFrame
                var y = f0 + (mouseY - m0)
                y = min(max(y, vis.minY + 8), vis.maxY - self.stripPanel.frame.height - 8)
                self.stripPanel.setFrameOrigin(NSPoint(x: self.stripPanel.frame.origin.x, y: y))
            }
            .onEnded { [weak self] _ in
                guard let self else { return }
                self.dragInitialMouseY = nil
                self.dragInitialFrameY = nil
                let vis = self.screen.visibleFrame
                let midY = self.stripPanel.frame.midY
                let frac = (vis.maxY - midY) / vis.height
                self.store.doc.stripYFraction = Double(min(max(frac, 0), 1))
                if self.boardVisible { self.layoutBoard(animated: false) }
            }
    }

    // MARK: - Event monitors

    private func installClickMonitor() {
        // Global = clicks in *other* apps → dismiss the board.
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.boardVisible else { return }
                self.collapseBoard()
            }
        }
    }

    private func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return self.handleKey(event)
        }
    }

    private func handleKey(_ event: NSEvent) -> NSEvent? {
        guard boardVisible, boardPanel.isKeyWindow else { return event }

        // While a text field is editing, let everything through (Esc is
        // handled by onExitCommand in the views).
        if boardPanel.firstResponder is NSTextView { return event }

        switch event.keyCode {
        case 53: // esc
            collapseBoard(); return nil
        case 126: // up
            moveSelection(-1); return nil
        case 125: // down
            moveSelection(1); return nil
        case 123: // left
            stepSelectedStage(-1); return nil
        case 124: // right
            stepSelectedStage(1); return nil
        default:
            break
        }

        if event.keyCode == 48 { // tab — cycle boards
            store.cycleBoard(event.modifierFlags.contains(.shift) ? -1 : 1)
            return nil
        }

        if event.modifierFlags.contains(.command) {
            if event.charactersIgnoringModifiers?.lowercased() == "q" { quit(); return nil }
            if let ch = event.charactersIgnoringModifiers, let digit = Int(ch), digit >= 1, digit <= 9 {
                store.switchBoard(toIndex: digit - 1)
                return nil
            }
        }

        guard let ch = event.charactersIgnoringModifiers?.lowercased(), !ch.isEmpty else { return event }

        if let digit = Int(ch), digit >= 1, digit <= 9 {
            jumpSelectedStage(to: digit - 1); return nil
        }
        switch ch {
        case "n":
            if let s = selectedStream() { store.editingNoteStreamID = s.id }
            return nil
        case "r":
            if let s = selectedStream() { store.renamingStreamID = s.id }
            return nil
        case "h":
            openHistory(); return nil
        case ",":
            store.showSettings.toggle(); return nil
        default:
            return event
        }
    }

    private func selectedStream() -> Stream? {
        let streams = store.board.streams
        guard !streams.isEmpty else { return nil }
        let ix = min(max(store.selectedRow, 0), streams.count - 1)
        return streams[ix]
    }

    private func moveSelection(_ delta: Int) {
        let count = store.board.streams.count
        guard count > 0 else { return }
        store.selectedRow = min(max(store.selectedRow + delta, 0), count - 1)
        Feedback.tick(hapticsOn: store.doc.hapticsOn)
    }

    private func stepSelectedStage(_ delta: Int) {
        guard let s = selectedStream() else { return }
        store.stepStage(streamID: s.id, by: delta)
        let ix = store.board.streams.first(where: { $0.id == s.id }).flatMap { store.board.stageIndex(of: $0.stageID) }
        Feedback.click(theme: store.theme, doc: store.doc, stageIndex: ix)
    }

    private func jumpSelectedStage(to index: Int) {
        guard let s = selectedStream(), store.board.stages.indices.contains(index) else { return }
        store.setStage(streamID: s.id, stageID: store.board.stages[index].id)
        Feedback.click(theme: store.theme, doc: store.doc, stageIndex: index)
    }

    // MARK: - NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        guard let win = notification.object as? NSWindow, win === boardPanel else { return }
        // Clicking outside (or another window taking key) dismisses the board.
        collapseBoard()
    }
}
