import SwiftUI

struct BoardActions {
    var collapse: () -> Void = {}
    var openHistory: () -> Void = {}
    var quit: () -> Void = {}
}

private let labelColumnWidth: CGFloat = 158

struct BoardView: View {
    @ObservedObject var store: Store
    let actions: BoardActions

    var theme: Theme { store.theme }

    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 6) {
                topBar
                boardChips
                headerRow
                ForEach(Array(store.board.streams.enumerated()), id: \.element.id) { ix, stream in
                    StreamRow(store: store, stream: stream, rowIndex: ix)
                }
                footer
            }
            .padding(14)

            if store.showSettings {
                SettingsOverlay(store: store, quit: actions.quit)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .background(ThemeBackground(theme: theme))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.isDark ? Color.white.opacity(0.28) : Color.black.opacity(0.3), lineWidth: 1)
        )
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: store.showSettings)
        .fixedSize()
    }

    // MARK: top bar

    private var topBar: some View {
        HStack(spacing: 10) {
            Text("WAYPOINT")
                .font(.system(size: 10, weight: .heavy, design: theme.id == .noir ? .monospaced : .rounded))
                .tracking(2.5)
                .foregroundStyle(theme.textSecondary)
            Spacer()
            iconButton("chart.bar.xaxis", help: "History (H)") { actions.openHistory() }
            iconButton("gearshape", help: "Settings") {
                store.showSettings.toggle()
            }
            iconButton("chevron.right.2", help: "Collapse (esc)") { actions.collapse() }
        }
    }

    // MARK: board chips (one per board; ⌘1-9 / Tab to switch)

    private var boardChips: some View {
        HStack(spacing: 5) {
            ForEach(Array(store.doc.boards.enumerated()), id: \.element.id) { ix, b in
                BoardChip(store: store, board: b, index: ix)
            }
            Button {
                store.addBoard()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(theme.textSecondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Add board")
            Spacer()
        }
    }

    private func iconButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
                .frame(width: 22, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: header row (stage names)

    private var headerRow: some View {
        HStack(spacing: 0) {
            // +7 matches the track's horizontal inset so headers sit over cells
            Spacer().frame(width: labelColumnWidth + 7)
            ForEach(Array(store.board.stages.enumerated()), id: \.element.id) { ix, stage in
                StageHeaderCell(store: store, stage: stage, index: ix)
                    .frame(width: theme.cellSize.width)
            }
            Button {
                store.addStage()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(theme.textSecondary)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Add stage")
        }
    }

    // MARK: footer

    private var footer: some View {
        HStack {
            Button {
                store.addStream()
            } label: {
                Label("stream", systemImage: "plus")
                    .font(theme.smallFont)
                    .foregroundStyle(theme.textSecondary)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Add work stream")
            Spacer()
            Text("⌥⌘M summon · esc dismiss · ↑↓←→ move · ⌘1-9 board")
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(theme.textSecondary.opacity(0.7))
        }
        .padding(.top, 4)
    }
}

// MARK: - Stage header cell

private struct StageHeaderCell: View {
    @ObservedObject var store: Store
    let stage: Stage
    let index: Int
    @State private var draft = ""
    @FocusState private var focused: Bool

    var theme: Theme { store.theme }

    var body: some View {
        VStack(spacing: 3) {
            if store.renamingStageID == stage.id {
                TextField("", text: $draft)
                    .textFieldStyle(.plain)
                    .font(theme.headerFont)
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .focused($focused)
                    .onAppear { draft = stage.name; focused = true }
                    .onSubmit {
                        store.renameStage(stage.id, to: draft)
                        store.renamingStageID = nil
                    }
                    .onExitCommand { store.renamingStageID = nil }
                    .frame(maxWidth: .infinity)
            } else {
                Text(stage.name)
                    .font(theme.headerFont)
                    .foregroundStyle(theme.textPrimary.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(stage.name)
                    .onTapGesture(count: 2) { store.renamingStageID = stage.id }
            }
            Capsule()
                .fill(store.stageColor(index: index))
                .frame(width: 18, height: 3)
        }
        .frame(maxWidth: .infinity)
        .contextMenu {
            Button("Rename") { store.renamingStageID = stage.id }
            Button("Move Left") { store.moveStage(stage.id, by: -1) }
            Button("Move Right") { store.moveStage(stage.id, by: 1) }
            Divider()
            Button("Delete Stage", role: .destructive) { store.deleteStage(stage.id) }
        }
    }
}

// MARK: - One stream row

private struct StreamRow: View {
    @ObservedObject var store: Store
    let stream: Stream
    let rowIndex: Int
    @State private var nameDraft = ""
    @State private var noteDraft = ""
    @FocusState private var nameFocused: Bool
    @FocusState private var noteFocused: Bool

    var theme: Theme { store.theme }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { tl in
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 0) {
                    labelBlock(now: tl.date)
                        .frame(width: labelColumnWidth, alignment: .leading)
                    HStack(spacing: 0) {
                        ForEach(Array(store.board.stages.enumerated()), id: \.element.id) { ix, stage in
                            StageButton(
                                theme: theme,
                                color: store.stageColor(index: ix),
                                isActive: stream.stageID == stage.id,
                                seed: seed(row: stream.id, col: stage.id)
                            ) {
                                store.setStage(streamID: stream.id, stageID: stage.id)
                                store.selectedRow = rowIndex
                                Feedback.click(theme: theme, doc: store.doc, stageIndex: ix)
                            }
                            .frame(width: theme.cellSize.width)
                        }
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 7)
                    .background(RowTrack(theme: theme, seed: seed(row: stream.id, col: stream.id)))
                    Spacer().frame(width: 13)
                }
                if store.editingNoteStreamID == stream.id {
                    noteEditor
                }
            }
            .padding(.vertical, 2)
            .background(selectionBackground)
            .contextMenu {
                Button("Rename") { beginRename() }
                Button("Edit Note") { beginNote() }
                Button("Move Up") { store.moveStream(stream.id, by: -1) }
                Button("Move Down") { store.moveStream(stream.id, by: 1) }
                Divider()
                Button("Delete Stream", role: .destructive) { store.deleteStream(stream.id) }
            }
            .onTapGesture { store.selectedRow = rowIndex }
        }
    }

    private func seed(row: UUID, col: UUID) -> UInt64 {
        UInt64(bitPattern: Int64(row.hashValue)) &+ UInt64(bitPattern: Int64(col.hashValue)) &* 31
    }

    @ViewBuilder
    private var selectionBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        shape
            .fill(theme.rowBacking)
            .overlay(
                store.selectedRow == rowIndex
                    ? shape.stroke(theme.accent.opacity(0.6), lineWidth: 1.4)
                    : shape.stroke(theme.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.07), lineWidth: 1)
            )
            .padding(.horizontal, -6)
    }

    private func beginRename() {
        nameDraft = stream.name
        store.renamingStreamID = stream.id
    }

    private func beginNote() {
        noteDraft = stream.note
        store.editingNoteStreamID = stream.id
    }

    // MARK: label block: name + elapsed + note

    private func labelBlock(now: Date) -> some View {
        let elapsed = store.elapsed(for: stream, now: now)
        let frac = store.ageFraction(stream, now: now)
        let stale = store.isStale(stream, now: now)

        return VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
                if store.renamingStreamID == stream.id {
                    TextField("", text: $nameDraft)
                        .textFieldStyle(.plain)
                        .font(theme.labelFont)
                        .foregroundStyle(theme.textPrimary)
                        .focused($nameFocused)
                        .onAppear { nameDraft = stream.name; nameFocused = true }
                        .onSubmit {
                            store.renameStream(stream.id, to: nameDraft)
                            store.renamingStreamID = nil
                        }
                        .onExitCommand { store.renamingStreamID = nil }
                } else {
                    Text(stream.name)
                        .font(theme.labelFont)
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .onTapGesture(count: 2) { beginRename() }
                }
                if stale {
                    Circle()
                        .fill(Color.red.opacity(0.9))
                        .frame(width: 6, height: 6)
                        .modifier(PulseEffect())
                        .help("Stale: in this stage \(formatDuration(elapsed))")
                }
            }
            HStack(spacing: 5) {
                if stream.stageID != nil {
                    Text(formatDuration(elapsed))
                        .font(theme.smallFont)
                        .foregroundStyle(ageColor(frac))
                        .help("In this stage for \(formatDuration(elapsed))")
                } else {
                    Text("no stage")
                        .font(theme.smallFont)
                        .foregroundStyle(theme.textSecondary.opacity(0.7))
                }
                if !stream.note.isEmpty {
                    Image(systemName: "text.alignleft")
                        .font(.system(size: 8))
                        .foregroundStyle(theme.textSecondary)
                    Text(stream.note)
                        .font(theme.smallFont)
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(stream.note)
                        .onTapGesture(count: 2) { beginNote() }
                }
            }
        }
        .padding(.trailing, 8)
    }

    private func ageColor(_ frac: Double) -> Color {
        if frac >= 1.0 { return Color.red.opacity(0.95) }
        if frac >= 0.6 { return Color.orange.opacity(0.95) }
        return theme.textSecondary
    }

    private var noteEditor: some View {
        TextField("note — e.g. waiting on review", text: $noteDraft)
            .textFieldStyle(.plain)
            .font(theme.smallFont)
            .foregroundStyle(theme.textPrimary)
            .padding(.vertical, 3)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(theme.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
            )
            .frame(width: labelColumnWidth + 120)
            .focused($noteFocused)
            .onAppear { noteDraft = stream.note; noteFocused = true }
            .onSubmit {
                store.setNote(stream.id, note: noteDraft)
                store.editingNoteStreamID = nil
            }
            .onExitCommand { store.editingNoteStreamID = nil }
    }
}

struct PulseEffect: ViewModifier {
    @State private var on = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(on ? 1.5 : 0.9)
            .opacity(on ? 0.45 : 1.0)
            .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: on)
            .onAppear { on = true }
    }
}


// MARK: - One board tab chip

private struct BoardChip: View {
    @ObservedObject var store: Store
    let board: Board
    let index: Int
    @State private var draft = ""
    @FocusState private var focused: Bool

    var theme: Theme { store.theme }
    private var isActive: Bool { store.activeBoardIx == index }

    var body: some View {
        Group {
            if store.renamingBoardID == board.id {
                TextField("", text: $draft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.textPrimary)
                    .frame(width: max(50, CGFloat(draft.count) * 7))
                    .focused($focused)
                    .onAppear { draft = board.name; focused = true }
                    .onSubmit {
                        store.renameBoard(board.id, to: draft)
                        store.renamingBoardID = nil
                    }
                    .onExitCommand { store.renamingBoardID = nil }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(theme.rowBacking))
            } else {
                Text(board.name)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(isActive ? theme.accent : Color.clear))
                    .overlay(
                        Capsule().stroke(
                            isActive ? theme.accent : theme.textSecondary.opacity(0.45),
                            lineWidth: 1
                        )
                    )
                    .foregroundStyle(isActive ? (theme.isDark ? Color.black : Color.white) : theme.textPrimary)
                    .contentShape(Capsule())
                    .onTapGesture(count: 2) { store.renamingBoardID = board.id }
                    .onTapGesture { store.switchBoard(to: board.id) }
                    .help("\(board.name) — ⌘\(index + 1)")
                    .contextMenu {
                        Button("Rename") { store.renamingBoardID = board.id }
                        Button("Move Left") { store.moveBoard(board.id, by: -1) }
                        Button("Move Right") { store.moveBoard(board.id, by: 1) }
                        Divider()
                        Button("Delete Board", role: .destructive) { store.deleteBoard(board.id) }
                            .disabled(store.doc.boards.count <= 1)
                    }
            }
        }
    }
}
