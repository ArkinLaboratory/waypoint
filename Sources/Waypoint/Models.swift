import Foundation

struct Stage: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
}

struct Stream: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var note: String = ""
    var stageID: UUID?
    var enteredAt: Date = Date()
}

struct StageEvent: Identifiable, Codable, Hashable {
    var id = UUID()
    var streamID: UUID
    var stageID: UUID
    var start: Date
    var end: Date?
}

/// One board: its own stages, streams, telemetry, and skin.
struct Board: Identifiable, Codable {
    var id = UUID()
    var name: String = "Board"
    var stages: [Stage] = []
    var streams: [Stream] = []
    var events: [StageEvent] = []
    var themeID: String = ThemeID.garden.rawValue
}

extension Board {
    var theme: Theme { Theme.theme(for: ThemeID(rawValue: themeID) ?? .garden) }

    func stageIndex(of id: UUID?) -> Int? {
        guard let id else { return nil }
        return stages.firstIndex { $0.id == id }
    }

    func stage(_ id: UUID?) -> Stage? {
        guard let id else { return nil }
        return stages.first { $0.id == id }
    }

    /// Events for one stream overlapping [from, to], clipped, oldest first.
    func clippedEvents(streamID: UUID, from: Date, to: Date) -> [(event: StageEvent, start: Date, end: Date)] {
        events
            .filter { $0.streamID == streamID }
            .compactMap { ev in
                let end = ev.end ?? to
                let s = max(ev.start, from)
                let e = min(end, to)
                guard e > s else { return nil }
                return (ev, s, e)
            }
            .sorted { $0.start < $1.start }
    }
}

struct BoardDoc: Codable {
    var boards: [Board] = []
    var activeBoardID: UUID?
    var staleHours: Double = 4
    var soundOn: Bool = true
    var hapticsOn: Bool = true
    /// "skin" = use the active skin's signature sound; otherwise a SoundID rawValue.
    var soundChoice: String = "skin"
    var soundVolume: Double = 0.6
    /// Vertical position of the mini strip as a fraction of screen height (0 = top).
    var stripYFraction: Double = 0.35

    init() {}

    enum CodingKeys: String, CodingKey {
        case boards, activeBoardID, staleHours, soundOn, hapticsOn
        case soundChoice, soundVolume, stripYFraction
        // legacy single-board fields (pre-multiboard)
        case stages, streams, events, themeID
    }

    // Tolerant decoding; migrates pre-multiboard files into a single "Main" board.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        staleHours = try c.decodeIfPresent(Double.self, forKey: .staleHours) ?? 4
        soundOn = try c.decodeIfPresent(Bool.self, forKey: .soundOn) ?? true
        hapticsOn = try c.decodeIfPresent(Bool.self, forKey: .hapticsOn) ?? true
        soundChoice = try c.decodeIfPresent(String.self, forKey: .soundChoice) ?? "skin"
        soundVolume = try c.decodeIfPresent(Double.self, forKey: .soundVolume) ?? 0.6
        stripYFraction = try c.decodeIfPresent(Double.self, forKey: .stripYFraction) ?? 0.35
        activeBoardID = try c.decodeIfPresent(UUID.self, forKey: .activeBoardID)

        if let decoded = try c.decodeIfPresent([Board].self, forKey: .boards), !decoded.isEmpty {
            boards = decoded
        } else {
            // legacy migration
            var b = Board(name: "Main")
            b.stages = try c.decodeIfPresent([Stage].self, forKey: .stages) ?? []
            b.streams = try c.decodeIfPresent([Stream].self, forKey: .streams) ?? []
            b.events = try c.decodeIfPresent([StageEvent].self, forKey: .events) ?? []
            b.themeID = try c.decodeIfPresent(String.self, forKey: .themeID) ?? ThemeID.garden.rawValue
            boards = [b]
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(boards, forKey: .boards)
        try c.encodeIfPresent(activeBoardID, forKey: .activeBoardID)
        try c.encode(staleHours, forKey: .staleHours)
        try c.encode(soundOn, forKey: .soundOn)
        try c.encode(hapticsOn, forKey: .hapticsOn)
        try c.encode(soundChoice, forKey: .soundChoice)
        try c.encode(soundVolume, forKey: .soundVolume)
        try c.encode(stripYFraction, forKey: .stripYFraction)
    }

    static func starter() -> BoardDoc {
        var doc = BoardDoc()
        let now = Date()

        var coding = Board(name: "Coding", themeID: ThemeID.garden.rawValue)
        coding.stages = [Stage(name: "Design"), Stage(name: "Code"), Stage(name: "Test"), Stage(name: "Deploy")]
        var a = Stream(name: "Project Alpha", note: "double-click names to rename")
        var b = Stream(name: "Project Beta")
        var c = Stream(name: "Project Gamma", note: "right-click for more")
        a.stageID = coding.stages[1].id
        b.stageID = coding.stages[0].id
        c.stageID = coding.stages[2].id
        coding.streams = [a, b, c]
        coding.events = coding.streams.compactMap { s in
            s.stageID.map { StageEvent(streamID: s.id, stageID: $0, start: now, end: nil) }
        }

        var writing = Board(name: "Writing", themeID: ThemeID.paper.rawValue)
        writing.stages = [Stage(name: "Draft"), Stage(name: "Edit"), Stage(name: "Review"), Stage(name: "Submit")]
        var p = Stream(name: "Paper draft")
        var g = Stream(name: "Grant report")
        p.stageID = writing.stages[0].id
        g.stageID = writing.stages[2].id
        writing.streams = [p, g]
        writing.events = writing.streams.compactMap { s in
            s.stageID.map { StageEvent(streamID: s.id, stageID: $0, start: now, end: nil) }
        }

        doc.boards = [coding, writing]
        doc.activeBoardID = coding.id
        return doc
    }
}

extension Board {
    init(name: String, themeID: String) {
        self.init()
        self.name = name
        self.themeID = themeID
    }
}

func formatDuration(_ seconds: TimeInterval) -> String {
    let s = max(0, Int(seconds))
    let d = s / 86400, h = (s % 86400) / 3600, m = (s % 3600) / 60
    if d > 0 { return "\(d)d \(h)h" }
    if h > 0 { return "\(h)h \(m)m" }
    if m > 0 { return "\(m)m" }
    return "<1m"
}
