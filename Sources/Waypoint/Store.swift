import SwiftUI
import Combine

@MainActor
final class Store: ObservableObject {
    @Published var doc: BoardDoc {
        didSet { scheduleSave() }
    }

    // Transient UI state
    @Published var selectedRow: Int = 0
    @Published var renamingStreamID: UUID?
    @Published var renamingStageID: UUID?
    @Published var renamingBoardID: UUID?
    @Published var editingNoteStreamID: UUID?
    @Published var showSettings = false

    /// Disabled in --snapshot mode so test renders never touch the user's data.
    var persistenceEnabled = true

    private var saveWork: DispatchWorkItem?

    private static var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Waypoint", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("board.json")
    }

    init() {
        if let data = try? Data(contentsOf: Self.fileURL),
           let loaded = try? JSONDecoder().decode(BoardDoc.self, from: data) {
            doc = loaded
        } else {
            doc = .starter()
        }
        if doc.boards.isEmpty { doc.boards = [Board(name: "Main")] }
        // Ensure every stream with a stage has an open event (e.g. after a crash).
        for bIx in doc.boards.indices {
            for stream in doc.boards[bIx].streams {
                guard let stageID = stream.stageID else { continue }
                let hasOpen = doc.boards[bIx].events.contains { $0.streamID == stream.id && $0.end == nil }
                if !hasOpen {
                    doc.boards[bIx].events.append(
                        StageEvent(streamID: stream.id, stageID: stageID, start: stream.enteredAt, end: nil)
                    )
                }
            }
        }
    }

    // MARK: - Active board

    var activeBoardIx: Int {
        if let id = doc.activeBoardID, let ix = doc.boards.firstIndex(where: { $0.id == id }) {
            return ix
        }
        return 0
    }

    var board: Board {
        get { doc.boards[activeBoardIx] }
        set { doc.boards[activeBoardIx] = newValue }
    }

    var theme: Theme { board.theme }

    func switchBoard(to id: UUID) {
        guard doc.activeBoardID != id, doc.boards.contains(where: { $0.id == id }) else { return }
        doc.activeBoardID = id
        selectedRow = min(selectedRow, max(0, board.streams.count - 1))
        renamingStreamID = nil; renamingStageID = nil; editingNoteStreamID = nil
        Feedback.tick(hapticsOn: doc.hapticsOn)
    }

    func cycleBoard(_ delta: Int) {
        guard doc.boards.count > 1 else { return }
        let next = (activeBoardIx + delta + doc.boards.count) % doc.boards.count
        switchBoard(to: doc.boards[next].id)
    }

    func switchBoard(toIndex ix: Int) {
        guard doc.boards.indices.contains(ix) else { return }
        switchBoard(to: doc.boards[ix].id)
    }

    // MARK: - Board management

    func addBoard() {
        var b = Board(name: "New Board")
        b.stages = [Stage(name: "To Do"), Stage(name: "Doing"), Stage(name: "Done")]
        doc.boards.append(b)
        doc.activeBoardID = b.id
        renamingBoardID = b.id
        selectedRow = 0
    }

    func deleteBoard(_ id: UUID) {
        guard doc.boards.count > 1 else { return }   // never delete the last board
        doc.boards.removeAll { $0.id == id }
        if doc.activeBoardID == id { doc.activeBoardID = doc.boards.first?.id }
        selectedRow = min(selectedRow, max(0, board.streams.count - 1))
    }

    func renameBoard(_ id: UUID, to name: String) {
        guard let ix = doc.boards.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { doc.boards[ix].name = trimmed }
    }

    func moveBoard(_ id: UUID, by delta: Int) {
        guard let ix = doc.boards.firstIndex(where: { $0.id == id }) else { return }
        let to = ix + delta
        guard doc.boards.indices.contains(to) else { return }
        doc.boards.swapAt(ix, to)
    }

    private func scheduleSave() {
        guard persistenceEnabled else { return }
        saveWork?.cancel()
        let snapshot = doc
        let work = DispatchWorkItem {
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: Self.fileURL, options: .atomic)
            }
        }
        saveWork = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func saveNow() {
        guard persistenceEnabled else { return }
        saveWork?.cancel()
        if let data = try? JSONEncoder().encode(doc) {
            try? data.write(to: Self.fileURL, options: .atomic)
        }
    }

    // MARK: - Stage changes (telemetry-aware, active board)

    func setStage(streamID: UUID, stageID: UUID) {
        guard let ix = board.streams.firstIndex(where: { $0.id == streamID }) else { return }
        guard board.streams[ix].stageID != stageID else { return }
        let now = Date()
        if let evIx = board.events.lastIndex(where: { $0.streamID == streamID && $0.end == nil }) {
            board.events[evIx].end = now
        }
        board.events.append(StageEvent(streamID: streamID, stageID: stageID, start: now, end: nil))
        board.streams[ix].stageID = stageID
        board.streams[ix].enteredAt = now
    }

    func stepStage(streamID: UUID, by delta: Int) {
        guard let stream = board.streams.first(where: { $0.id == streamID }) else { return }
        guard !board.stages.isEmpty else { return }
        let cur = board.stageIndex(of: stream.stageID) ?? -1
        let next = min(max(cur + delta, 0), board.stages.count - 1)
        setStage(streamID: streamID, stageID: board.stages[next].id)
    }

    // MARK: - Structure edits (active board)

    func addStream() {
        let s = Stream(name: "New Stream", stageID: board.stages.first?.id)
        board.streams.append(s)
        if let stageID = s.stageID {
            board.events.append(StageEvent(streamID: s.id, stageID: stageID, start: s.enteredAt, end: nil))
        }
        renamingStreamID = s.id
        selectedRow = board.streams.count - 1
    }

    func addStage() {
        let st = Stage(name: "Stage \(board.stages.count + 1)")
        board.stages.append(st)
        renamingStageID = st.id
    }

    func deleteStream(_ id: UUID) {
        board.streams.removeAll { $0.id == id }
        board.events.removeAll { $0.streamID == id }
        selectedRow = min(selectedRow, max(0, board.streams.count - 1))
    }

    func deleteStage(_ id: UUID) {
        guard let ix = board.stages.firstIndex(where: { $0.id == id }) else { return }
        board.stages.remove(at: ix)
        let now = Date()
        for i in board.streams.indices where board.streams[i].stageID == id {
            board.streams[i].stageID = nil
            board.streams[i].enteredAt = now
            if let evIx = board.events.lastIndex(where: { $0.streamID == board.streams[i].id && $0.end == nil }) {
                board.events[evIx].end = now
            }
        }
    }

    func renameStream(_ id: UUID, to name: String) {
        guard let ix = board.streams.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { board.streams[ix].name = trimmed }
    }

    func renameStage(_ id: UUID, to name: String) {
        guard let ix = board.stages.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { board.stages[ix].name = trimmed }
    }

    func moveStream(_ id: UUID, by delta: Int) {
        guard let ix = board.streams.firstIndex(where: { $0.id == id }) else { return }
        let to = ix + delta
        guard board.streams.indices.contains(to) else { return }
        board.streams.swapAt(ix, to)
    }

    func moveStage(_ id: UUID, by delta: Int) {
        guard let ix = board.stages.firstIndex(where: { $0.id == id }) else { return }
        let to = ix + delta
        guard board.stages.indices.contains(to) else { return }
        board.stages.swapAt(ix, to)
    }

    func setNote(_ id: UUID, note: String) {
        guard let ix = board.streams.firstIndex(where: { $0.id == id }) else { return }
        board.streams[ix].note = note
    }

    // MARK: - Derived

    func elapsed(for stream: Stream, now: Date = Date()) -> TimeInterval {
        now.timeIntervalSince(stream.enteredAt)
    }

    func isStale(_ stream: Stream, now: Date = Date()) -> Bool {
        stream.stageID != nil && elapsed(for: stream, now: now) > doc.staleHours * 3600
    }

    /// 0 → fresh, 1 → at/past the stale threshold.
    func ageFraction(_ stream: Stream, now: Date = Date()) -> Double {
        guard doc.staleHours > 0 else { return 0 }
        return min(1, elapsed(for: stream, now: now) / (doc.staleHours * 3600))
    }

    func stageColor(index: Int) -> Color {
        Self.stageColor(index: index, theme: theme)
    }

    func color(forStageID id: UUID?) -> Color {
        guard let ix = board.stageIndex(of: id) else { return theme.emptyDotColor }
        return stageColor(index: ix)
    }

    nonisolated static func stageColor(index: Int, theme: Theme) -> Color {
        let palette = theme.stageColors
        guard !palette.isEmpty else { return .gray }
        return palette[index % palette.count]
    }

    /// Dot color for any stream in any board (mini strip shows all boards).
    func dotColor(stream: Stream, in b: Board) -> Color {
        guard let ix = b.stageIndex(of: stream.stageID) else { return b.theme.emptyDotColor }
        return Self.stageColor(index: ix, theme: b.theme)
    }
}
