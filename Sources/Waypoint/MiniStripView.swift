import SwiftUI

/// The collapsed edge strip: every board's streams as stage-colored dots,
/// sectioned per board. Clicking a section opens that board.
struct MiniStripView: View {
    @ObservedObject var store: Store
    let actions: BoardActions
    let expand: () -> Void

    @State private var hovering = false

    var theme: Theme { store.theme }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { tl in
            VStack(spacing: 7) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(theme.textSecondary.opacity(hovering ? 1 : 0.55))
                    .contentShape(Rectangle())
                    .onTapGesture { expand() }
                ForEach(Array(store.doc.boards.enumerated()), id: \.element.id) { bix, b in
                    if bix > 0 {
                        RoundedRectangle(cornerRadius: 1)
                            .fill(theme.textSecondary.opacity(0.4))
                            .frame(width: 7, height: 2)
                    }
                    boardSection(b, isActive: bix == store.activeBoardIx, now: tl.date)
                }
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 5)
            .background(stripBackground)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .scaleEffect(hovering ? 1.08 : 1, anchor: .trailing)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: hovering)
            .contextMenu {
                Button("Open Board  (⌥⌘M)") { expand() }
                Button("History") { actions.openHistory() }
                Button("Settings") {
                    store.showSettings = true
                    expand()
                }
                Divider()
                Button("Quit Waypoint") { actions.quit() }
            }
            .help("Waypoint — click to open the board")
        }
    }

    private func boardSection(_ b: Board, isActive: Bool, now: Date) -> some View {
        VStack(spacing: 6) {
            ForEach(b.streams) { stream in
                dot(for: stream, in: b, now: now)
            }
            if b.streams.isEmpty {
                Circle()
                    .stroke(theme.textSecondary.opacity(0.4), lineWidth: 0.8)
                    .frame(width: 7, height: 7)
            }
        }
        .padding(.vertical, 2)
        .background(
            isActive && store.doc.boards.count > 1
                ? Capsule().fill(Color.white.opacity(theme.isDark ? 0.10 : 0.22)).padding(.horizontal, -2.5)
                : nil
        )
        .contentShape(Rectangle())
        .onTapGesture {
            store.switchBoard(to: b.id)
            expand()
        }
        .help(b.name)
    }

    private func dot(for stream: Stream, in b: Board, now: Date) -> some View {
        let color = store.dotColor(stream: stream, in: b)
        let stale = store.isStale(stream, now: now)
        let stageName = b.stage(stream.stageID)?.name ?? "no stage"
        return ZStack {
            if stale {
                Circle()
                    .fill(color.opacity(0.5))
                    .frame(width: 9, height: 9)
                    .modifier(PulseEffect())
            }
            Circle()
                .fill(color)
                .overlay(Circle().stroke(.white.opacity(theme.isDark ? 0.3 : 0.7), lineWidth: 0.7))
                .frame(width: 9, height: 9)
                .shadow(color: theme.isDark ? color.opacity(0.8) : .black.opacity(0.25), radius: theme.isDark ? 3 : 1)
        }
        .frame(width: 11, height: 11)
        .help("\(b.name) · \(stream.name) · \(stageName) · \(formatDuration(store.elapsed(for: stream, now: now)))")
    }

    @ViewBuilder
    private var stripBackground: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 9, bottomLeadingRadius: 9,
            bottomTrailingRadius: 0, topTrailingRadius: 0,
            style: .continuous
        )
        switch theme.id {
        case .garden:
            shape.fill(
                LinearGradient(colors: [Color(red: 0.55, green: 0.70, blue: 0.42),
                                        Color(red: 0.42, green: 0.60, blue: 0.32)],
                               startPoint: .top, endPoint: .bottom)
            )
            .overlay(shape.stroke(Color.black.opacity(0.18), lineWidth: 0.8))
            .shadow(color: .black.opacity(0.3), radius: 4, x: -1)
        case .paper:
            shape.fill(Color(red: 0.97, green: 0.95, blue: 0.90))
                .overlay(shape.stroke(Color(red: 0.15, green: 0.13, blue: 0.10), lineWidth: 1.2))
                .shadow(color: .black.opacity(0.25), radius: 3, x: -1)
        case .noir:
            shape.fill(Color(red: 0.03, green: 0.06, blue: 0.04).opacity(0.92))
                .overlay(shape.stroke(theme.accent.opacity(0.5), lineWidth: 0.8))
                .shadow(color: theme.accent.opacity(0.3), radius: 5, x: -1)
        default:
            shape.fill(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .overlay(shape.stroke(.white.opacity(0.2), lineWidth: 0.8))
                .shadow(color: .black.opacity(0.4), radius: 5, x: -1)
        }
    }
}
