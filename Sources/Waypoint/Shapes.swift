import SwiftUI

/// Deterministic SplitMix64 — stable visuals across renders/launches.
struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

/// An organic, irregular stone blob; shape is stable for a given seed.
struct BlobShape: Shape {
    let seed: UInt64

    func path(in rect: CGRect) -> Path {
        var rng = SeededRNG(seed)
        let n = 8
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var pts: [CGPoint] = []
        for i in 0..<n {
            let a = (Double(i) / Double(n)) * 2 * .pi + Double.random(in: -0.12...0.12, using: &rng)
            let rx = rect.width / 2 * (0.74 + Double.random(in: 0...0.24, using: &rng))
            let ry = rect.height / 2 * (0.70 + Double.random(in: 0...0.28, using: &rng))
            pts.append(CGPoint(x: c.x + CGFloat(cos(a)) * rx, y: c.y + CGFloat(sin(a)) * ry))
        }
        // Closed Catmull-Rom → cubic Bézier for a smooth pebble outline.
        var path = Path()
        path.move(to: pts[0])
        for i in 0..<n {
            let p0 = pts[(i - 1 + n) % n]
            let p1 = pts[i]
            let p2 = pts[(i + 1) % n]
            let p3 = pts[(i + 2) % n]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
        path.closeSubpath()
        return path
    }
}
