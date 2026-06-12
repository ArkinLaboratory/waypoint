import AppKit
import SwiftUI

/// Development verification: renders board / strip / history in every theme to
/// PNGs. Never touches saved user data.
@MainActor
enum Snapshot {
    static func run(dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let store = Store()
        store.persistenceEnabled = false
        store.doc = .starter()

        // Backdate so elapsed labels / staleness / ribbons have something to show.
        let now = Date()
        store.doc.boards[0].streams[0].enteredAt = now.addingTimeInterval(-9300)
        store.doc.boards[0].streams[1].enteredAt = now.addingTimeInterval(-5 * 3600)
        store.doc.boards[0].streams[2].enteredAt = now.addingTimeInterval(-40 * 60)
        store.doc.boards[0].events = []
        let stages = store.doc.boards[0].stages
        for (i, s) in store.doc.boards[0].streams.enumerated() {
            var t = now.addingTimeInterval(Double(-(20 + i * 5)) * 3600)
            var ix = i
            while t < s.enteredAt {
                let dur = Double.random(in: 1...5) * 3600
                let end = min(t.addingTimeInterval(dur), s.enteredAt)
                store.doc.boards[0].events.append(
                    StageEvent(streamID: s.id, stageID: stages[ix % stages.count].id, start: t, end: end)
                )
                t = end
                ix += 1
            }
            if let stageID = s.stageID {
                store.doc.boards[0].events.append(
                    StageEvent(streamID: s.id, stageID: stageID, start: s.enteredAt, end: nil)
                )
            }
        }

        for tid in ThemeID.allCases {
            store.doc.boards[0].themeID = tid.rawValue
            store.doc.activeBoardID = store.doc.boards[0].id
            render(BoardView(store: store, actions: BoardActions()), name: "board-\(tid.rawValue)", dir: dir)
            render(
                MiniStripView(store: store, actions: BoardActions(), expand: {}).padding(4),
                name: "strip-\(tid.rawValue)", dir: dir
            )
        }
        store.doc.boards[0].themeID = ThemeID.garden.rawValue
        render(HistoryView(store: store).frame(height: 460), name: "history-garden", dir: dir)
        store.doc.boards[0].themeID = ThemeID.noir.rawValue
        render(HistoryView(store: store).frame(height: 460), name: "history-noir", dir: dir)

        // Ribbons rendered directly (ScrollView content is invisible to ImageRenderer).
        store.doc.boards[0].themeID = ThemeID.garden.rawValue
        let board = store.doc.boards[0]
        let ribbons = VStack(alignment: .leading, spacing: 10) {
            ForEach(board.streams) { s in
                RibbonRow(store: store, stream: s, from: now.addingTimeInterval(-86400), to: now)
            }
        }
        .padding(16)
        .frame(width: 620)
        .background(ThemeBackground(theme: store.theme))
        render(ribbons, name: "ribbons-garden", dir: dir)

        // Second board active (Writing/paper) — shows chips + sectioned strip.
        if store.doc.boards.count > 1 {
            store.doc.activeBoardID = store.doc.boards[1].id
            render(BoardView(store: store, actions: BoardActions()), name: "board-writing-paper", dir: dir)
            render(
                MiniStripView(store: store, actions: BoardActions(), expand: {}).padding(4),
                name: "strip-multiboard", dir: dir
            )
        }
    }

    private static func render<V: View>(_ view: V, name: String, dir: URL) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let img = renderer.nsImage,
              let tiff = img.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: dir.appendingPathComponent("\(name).png"))
    }
}
