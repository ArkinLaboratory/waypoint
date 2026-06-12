import SwiftUI

enum HistoryRange: String, CaseIterable, Identifiable {
    case day = "Day", week = "Week", month = "Month", all = "All"
    var id: String { rawValue }

    func interval(now: Date, earliest: Date?) -> (Date, Date) {
        switch self {
        case .day:   return (now.addingTimeInterval(-86400), now)
        case .week:  return (now.addingTimeInterval(-7 * 86400), now)
        case .month: return (now.addingTimeInterval(-30 * 86400), now)
        case .all:   return (earliest ?? now.addingTimeInterval(-3600), now)
        }
    }
}

struct HistoryView: View {
    @ObservedObject var store: Store
    @State private var range: HistoryRange = .day
    @State private var streamFilter: UUID? = nil   // nil = all

    var theme: Theme { store.theme }

    private var visibleStreams: [Stream] {
        if let id = streamFilter {
            return store.board.streams.filter { $0.id == id }
        }
        return store.board.streams
    }

    var body: some View {
        let now = Date()
        let earliest = store.board.events.map(\.start).min()
        let (from, to) = range.interval(now: now, earliest: earliest)

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("HISTORY · \(store.board.name.uppercased())")
                    .font(.system(size: 11, weight: .heavy, design: theme.id == .noir ? .monospaced : .rounded))
                    .tracking(2.5)
                    .foregroundStyle(theme.textSecondary)
                Spacer()
                Menu {
                    Button("All streams") { streamFilter = nil }
                    ForEach(store.board.streams) { s in
                        Button(s.name) { streamFilter = s.id }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(streamFilterLabel)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 7, weight: .bold))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(theme.isDark ? Color.white.opacity(0.1) : Color.black.opacity(0.06)))
                    .overlay(Capsule().stroke(theme.textSecondary.opacity(0.55), lineWidth: 1))
                    .foregroundStyle(theme.textPrimary)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                HStack(spacing: 5) {
                    ForEach(HistoryRange.allCases) { r in
                        rangeChip(r)
                    }
                }
            }

            // Legend
            HStack(spacing: 12) {
                ForEach(Array(store.board.stages.enumerated()), id: \.element.id) { ix, stage in
                    HStack(spacing: 4) {
                        Circle().fill(store.stageColor(index: ix)).frame(width: 7, height: 7)
                        Text(stage.name)
                            .font(theme.smallFont)
                            .foregroundStyle(theme.textSecondary)
                    }
                }
                Spacer()
                Text(rangeCaption(from: from, to: to))
                    .font(theme.smallFont)
                    .foregroundStyle(theme.textSecondary.opacity(0.7))
            }

            // Ribbons
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(visibleStreams) { stream in
                        RibbonRow(store: store, stream: stream, from: from, to: to)
                    }
                    if visibleStreams.isEmpty {
                        Text("No streams yet.")
                            .font(theme.smallFont)
                            .foregroundStyle(theme.textSecondary)
                    }
                }
                .padding(.vertical, 2)
            }
            .frame(minHeight: 120, maxHeight: 240)

            Divider().overlay(theme.textSecondary.opacity(0.3))

            StatsStrip(store: store, streams: visibleStreams, from: from, to: to)
        }
        .padding(18)
        .frame(width: 660)
        .frame(minHeight: 420)
        .background(
            ZStack {
                ThemeBackground(theme: theme)
                // scrim — keeps the art but lets content pop
                Rectangle().fill(theme.isDark ? Color.black.opacity(0.32) : Color.white.opacity(0.34))
            }
            .ignoresSafeArea()
        )
    }

    private var streamFilterLabel: String {
        if let id = streamFilter, let s = store.board.streams.first(where: { $0.id == id }) {
            return s.name
        }
        return "All streams"
    }

    private func rangeChip(_ r: HistoryRange) -> some View {
        let selected = range == r
        return Button {
            range = r
        } label: {
            Text(r.rawValue)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(selected ? theme.accent : Color.clear))
                .overlay(
                    Capsule().stroke(
                        selected ? theme.accent : theme.textSecondary.opacity(0.55),
                        lineWidth: 1
                    )
                )
                .foregroundStyle(selected ? (theme.isDark ? Color.black : Color.white) : theme.textPrimary)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func rangeCaption(from: Date, to: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateStyle = .short
        fmt.timeStyle = .short
        return "\(fmt.string(from: from)) → \(fmt.string(from: to))"
    }
}

// MARK: - One stream's ribbon timeline

struct RibbonRow: View {
    @ObservedObject var store: Store
    let stream: Stream
    let from: Date
    let to: Date

    var theme: Theme { store.theme }

    var body: some View {
        let segments = store.board.clippedEvents(streamID: stream.id, from: from, to: to)
        let total = to.timeIntervalSince(from)

        VStack(alignment: .leading, spacing: 3) {
            Text(stream.name)
                .font(theme.smallFont)
                .foregroundStyle(theme.textPrimary)
            Canvas { ctx, size in
                // base track
                let track = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.height / 2)
                ctx.fill(track, with: .color(theme.isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.08)))
                ctx.clip(to: track)
                for seg in segments {
                    let x0 = seg.start.timeIntervalSince(from) / total * size.width
                    let x1 = seg.end.timeIntervalSince(from) / total * size.width
                    guard x1 - x0 >= 0.5 else { continue }
                    let color = store.color(forStageID: seg.event.stageID)
                    ctx.fill(
                        Path(CGRect(x: x0, y: 0, width: x1 - x0, height: size.height)),
                        with: .color(color.opacity(0.92))
                    )
                    // hairline separator at segment start
                    ctx.fill(
                        Path(CGRect(x: x0, y: 0, width: 0.75, height: size.height)),
                        with: .color(.black.opacity(0.25))
                    )
                }
            }
            .frame(height: 20)
            .help(ribbonHelp(segments: segments))
        }
    }

    private func ribbonHelp(segments: [(event: StageEvent, start: Date, end: Date)]) -> String {
        segments.suffix(6).map { seg in
            let name = store.board.stage(seg.event.stageID)?.name ?? "?"
            return "\(name) \(formatDuration(seg.end.timeIntervalSince(seg.start)))"
        }.joined(separator: " · ")
    }
}

// MARK: - Aggregate stats

private struct StatsStrip: View {
    @ObservedObject var store: Store
    let streams: [Stream]
    let from: Date
    let to: Date

    var theme: Theme { store.theme }

    private struct StageStat: Identifiable {
        let id: UUID
        let name: String
        let color: Color
        var total: TimeInterval = 0
        var visits: Int = 0
        var avg: TimeInterval { visits > 0 ? total / Double(visits) : 0 }
    }

    var body: some View {
        let (stats, transitions, backtracks) = compute()

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 18) {
                metric("Transitions", "\(transitions)")
                metric("Backtracks", "\(backtracks)")
                metric("Streams", "\(streams.count)")
                Spacer()
            }
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 4) {
                GridRow {
                    Text("STAGE").gridColumnAlignment(.leading)
                    Text("TOTAL")
                    Text("VISITS")
                    Text("AVG / VISIT")
                }
                .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(theme.textSecondary.opacity(0.8))
                ForEach(stats) { st in
                    GridRow {
                        HStack(spacing: 5) {
                            Circle().fill(st.color).frame(width: 7, height: 7)
                            Text(st.name).font(theme.smallFont).foregroundStyle(theme.textPrimary)
                        }
                        Text(formatDuration(st.total)).font(theme.smallFont).foregroundStyle(theme.textPrimary)
                        Text("\(st.visits)").font(theme.smallFont).foregroundStyle(theme.textPrimary)
                        Text(st.visits > 0 ? formatDuration(st.avg) : "—")
                            .font(theme.smallFont).foregroundStyle(theme.textPrimary)
                    }
                }
            }
        }
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(.system(size: 16, weight: .bold, design: theme.id == .noir ? .monospaced : .rounded))
                .foregroundStyle(theme.textPrimary)
            Text(label.uppercased())
                .font(.system(size: 8, weight: .heavy, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(theme.textSecondary)
        }
    }

    private func compute() -> ([StageStat], Int, Int) {
        var byStage: [UUID: StageStat] = [:]
        for (ix, stage) in store.board.stages.enumerated() {
            byStage[stage.id] = StageStat(id: stage.id, name: stage.name, color: store.stageColor(index: ix))
        }
        var transitions = 0
        var backtracks = 0
        for stream in streams {
            let segs = store.board.clippedEvents(streamID: stream.id, from: from, to: to)
            for seg in segs {
                byStage[seg.event.stageID]?.total += seg.end.timeIntervalSince(seg.start)
                byStage[seg.event.stageID]?.visits += 1
            }
            if segs.count > 1 {
                transitions += segs.count - 1
                for i in 1..<segs.count {
                    let prev = store.board.stageIndex(of: segs[i - 1].event.stageID) ?? 0
                    let cur = store.board.stageIndex(of: segs[i].event.stageID) ?? 0
                    if cur < prev { backtracks += 1 }
                }
            }
        }
        let ordered = store.board.stages.compactMap { byStage[$0.id] }
        return (ordered, transitions, backtracks)
    }
}
