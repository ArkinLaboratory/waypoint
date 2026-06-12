import SwiftUI

/// Full backdrop for the board panel, per theme.
struct ThemeBackground: View {
    let theme: Theme

    var body: some View {
        switch theme.id {
        case .garden: GardenBackground()
        case .aurora: AuroraBackground()
        case .paper:  PaperBackground()
        case .noir:   NoirBackground()
        case .neon:   NeonBackground()
        }
    }
}

// MARK: - Stone Garden: procedurally drawn grass

struct GardenBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.62, green: 0.76, blue: 0.45),
                    Color(red: 0.48, green: 0.66, blue: 0.35),
                    Color(red: 0.40, green: 0.58, blue: 0.30),
                ],
                startPoint: .top, endPoint: .bottom
            )
            Canvas { ctx, size in
                var rng = SeededRNG(42)
                let blades = Int(size.width * size.height / 110)
                for _ in 0..<blades {
                    let x = Double.random(in: 0...size.width, using: &rng)
                    let y = Double.random(in: 0...size.height, using: &rng)
                    let h = Double.random(in: 3...9, using: &rng)
                    let lean = Double.random(in: -2.5...2.5, using: &rng)
                    let g = Double.random(in: 0.45...0.75, using: &rng)
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: y))
                    p.addQuadCurve(
                        to: CGPoint(x: x + lean, y: y - h),
                        control: CGPoint(x: x + lean * 0.3, y: y - h * 0.6)
                    )
                    ctx.stroke(
                        p,
                        with: .color(Color(red: 0.22 + g * 0.25, green: 0.40 + g * 0.35, blue: 0.18 + g * 0.18).opacity(0.55)),
                        lineWidth: 0.8
                    )
                }
            }
            // Soft sunlight from the top-left
            RadialGradient(
                colors: [Color.white.opacity(0.22), .clear],
                center: .topLeading, startRadius: 0, endRadius: 420
            )
        }
    }
}

// MARK: - Aurora Glass: drifting gradient blobs under frosted glass

struct AuroraBackground: View {
    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.06, blue: 0.12)
            TimelineView(.animation(minimumInterval: 1 / 20)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate * 0.18
                Canvas { ctx, size in
                    func blob(_ phase: Double, _ color: Color, _ r: Double) {
                        let x = size.width * (0.5 + 0.42 * sin(t + phase))
                        let y = size.height * (0.5 + 0.42 * cos(t * 0.8 + phase * 1.7))
                        let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                        ctx.fill(Path(ellipseIn: rect), with: .color(color.opacity(0.5)))
                    }
                    ctx.addFilter(.blur(radius: 42))
                    blob(0.0, Color(red: 0.20, green: 0.75, blue: 0.70), 120)
                    blob(2.1, Color(red: 0.45, green: 0.35, blue: 0.95), 140)
                    blob(4.2, Color(red: 0.90, green: 0.35, blue: 0.65), 100)
                }
            }
            Rectangle().fill(.ultraThinMaterial).environment(\.colorScheme, .dark)
        }
    }
}

// MARK: - Tactile Paper: warm stock with subtle speckle

struct PaperBackground: View {
    var body: some View {
        ZStack {
            Color(red: 0.96, green: 0.94, blue: 0.88)
            Canvas { ctx, size in
                var rng = SeededRNG(7)
                let specks = Int(size.width * size.height / 320)
                for _ in 0..<specks {
                    let x = Double.random(in: 0...size.width, using: &rng)
                    let y = Double.random(in: 0...size.height, using: &rng)
                    let r = Double.random(in: 0.3...0.9, using: &rng)
                    let dark = Double.random(in: 0...1, using: &rng) > 0.85
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                        with: .color(Color(white: dark ? 0.25 : 0.6).opacity(dark ? 0.18 : 0.12))
                    )
                }
            }
            LinearGradient(
                colors: [Color.white.opacity(0.35), .clear, Color(red: 0.7, green: 0.6, blue: 0.45).opacity(0.10)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
    }
}

// MARK: - Terminal Noir: phosphor black with scanlines

struct NoirBackground: View {
    var body: some View {
        ZStack {
            Color(red: 0.02, green: 0.045, blue: 0.025)
            Canvas { ctx, size in
                var y: Double = 0
                while y < size.height {
                    ctx.fill(
                        Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                        with: .color(Color.black.opacity(0.35))
                    )
                    y += 3
                }
            }
            RadialGradient(
                colors: [Color(red: 0.2, green: 0.9, blue: 0.35).opacity(0.10), .clear],
                center: .center, startRadius: 0, endRadius: 380
            )
        }
    }
}

// MARK: - Studio Neon: dark arcade with a faint perspective grid

struct NeonBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.09, green: 0.05, blue: 0.16), Color(red: 0.04, green: 0.03, blue: 0.09)],
                startPoint: .top, endPoint: .bottom
            )
            Canvas { ctx, size in
                let spacing: Double = 26
                let gridColor = Color(red: 0.5, green: 0.3, blue: 0.9).opacity(0.14)
                var x: Double = 0
                while x < size.width {
                    ctx.stroke(Path { $0.move(to: CGPoint(x: x, y: 0)); $0.addLine(to: CGPoint(x: x, y: size.height)) },
                               with: .color(gridColor), lineWidth: 0.5)
                    x += spacing
                }
                var y: Double = 0
                while y < size.height {
                    ctx.stroke(Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: size.width, y: y)) },
                               with: .color(gridColor), lineWidth: 0.5)
                    y += spacing
                }
            }
            RadialGradient(
                colors: [Color(red: 1.0, green: 0.3, blue: 0.6).opacity(0.10), .clear],
                center: .topTrailing, startRadius: 0, endRadius: 400
            )
        }
    }
}
