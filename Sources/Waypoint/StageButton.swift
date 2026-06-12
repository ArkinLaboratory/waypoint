import SwiftUI

/// The recessed channel a row's stage buttons sit in — makes the buttons read
/// as one physical assembly (a worn path in Garden, a routed channel elsewhere).
struct RowTrack: View {
    let theme: Theme
    let seed: UInt64

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        ZStack {
            shape.fill(theme.trackFill)
            if theme.id == .garden {
                // scattered dirt + pebbles in the path
                Canvas { ctx, size in
                    var rng = SeededRNG(seed)
                    for _ in 0..<22 {
                        let x = Double.random(in: 2...(size.width - 2), using: &rng)
                        let y = Double.random(in: 2...(size.height - 2), using: &rng)
                        let r = Double.random(in: 0.5...1.8, using: &rng)
                        let light = Double.random(in: 0...1, using: &rng) > 0.5
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 1.4)),
                            with: .color(light
                                ? Color(red: 0.78, green: 0.72, blue: 0.60).opacity(0.5)
                                : Color(red: 0.25, green: 0.20, blue: 0.13).opacity(0.45))
                        )
                    }
                }
                .clipShape(shape)
            }
            // recessed: dark inner shadow along the top lip
            shape.stroke(Color.black.opacity(theme.isDark ? 0.75 : 0.5), lineWidth: 3)
                .blur(radius: 2.5)
                .offset(y: 2)
                .mask(shape)
            // light catching the bottom lip
            shape.stroke(Color.white.opacity(theme.isDark ? 0.12 : 0.4), lineWidth: 1.5)
                .blur(radius: 1)
                .offset(y: -1)
                .mask(shape)
            shape.stroke(theme.trackRim, lineWidth: 1)
        }
    }
}

/// One cell of the matrix: a themed radio button for (stream, stage).
struct StageButton: View {
    let theme: Theme
    let color: Color
    let isActive: Bool
    let seed: UInt64
    let action: () -> Void

    @State private var hovering = false
    @State private var pressed = false

    var body: some View {
        cell
            .frame(width: theme.cellSize.width, height: theme.cellSize.height)
            .contentShape(Rectangle())
            .scaleEffect(pressed ? 0.84 : (hovering && !isActive ? 1.07 : 1.0))
            .animation(.spring(response: 0.28, dampingFraction: 0.55), value: pressed)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: hovering)
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: isActive)
            .onHover { hovering = $0 }
            .onTapGesture {
                pressed = true
                action()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { pressed = false }
            }
    }

    @ViewBuilder
    private var cell: some View {
        switch theme.id {
        case .garden: gardenStone
        case .aurora: auroraPill
        case .paper:  paperStamp
        case .noir:   noirToggle
        case .neon:   neonPill
        }
    }

    // MARK: Stone Garden — a granite pebble; the active one sits pressed into the path

    private var speckle: some View {
        Canvas { ctx, size in
            var rng = SeededRNG(seed &* 7 &+ 3)
            for _ in 0..<16 {
                let x = Double.random(in: size.width * 0.2...size.width * 0.8, using: &rng)
                let y = Double.random(in: size.height * 0.2...size.height * 0.8, using: &rng)
                let r = Double.random(in: 0.4...1.1, using: &rng)
                let dark = Double.random(in: 0...1, using: &rng) > 0.45
                ctx.fill(
                    Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)),
                    with: .color(dark ? Color.black.opacity(0.22) : Color.white.opacity(0.5))
                )
            }
        }
    }

    private var gardenStone: some View {
        let blob = BlobShape(seed: seed)
        return ZStack {
            if isActive {
                // the socket the stone has settled into
                blob
                    .fill(Color.black.opacity(0.38))
                    .blur(radius: 2)
                    .scaleEffect(1.10)
                    .offset(y: 1)
                // wet, seated stone
                blob
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.50), Color(white: 0.33)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .overlay(speckle.opacity(0.7).clipShape(blob))
                    // inner shadow along the top — pressed *into* the ground
                    .overlay(
                        blob.stroke(Color.black.opacity(0.55), lineWidth: 3)
                            .blur(radius: 2)
                            .offset(y: 2)
                            .mask(blob)
                    )
                    // vivid moss ring + glow
                    .overlay(blob.stroke(color, lineWidth: 2.6))
                    .overlay(blob.stroke(color.opacity(0.55), lineWidth: 6).blur(radius: 3))
                    .scaleEffect(0.94)
                    .offset(y: 1)
            } else {
                // contact shadow on the dirt
                blob
                    .fill(Color.black.opacity(0.42))
                    .blur(radius: 2.5)
                    .offset(x: 1.5, y: 3)
                // raised granite
                blob
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.97), Color(white: 0.80), Color(white: 0.58)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .overlay(speckle.clipShape(blob))
                    // specular kiss top-left
                    .overlay(
                        Ellipse()
                            .fill(Color.white.opacity(0.65))
                            .frame(width: 11, height: 6)
                            .blur(radius: 2.5)
                            .offset(x: -7, y: -8)
                            .clipShape(blob)
                    )
                    .overlay(blob.stroke(Color.black.opacity(0.30), lineWidth: 0.8))
            }
        }
        .padding(3)
    }

    // MARK: Aurora Glass — dim frosted chip → vivid lit glass

    private var auroraPill: some View {
        ZStack {
            if isActive {
                Capsule()
                    .fill(LinearGradient(colors: [color, color.opacity(0.6)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(
                        Capsule()
                            .fill(LinearGradient(colors: [.white.opacity(0.55), .clear],
                                                 startPoint: .top, endPoint: .center))
                            .padding(1.5)
                    )
                    .overlay(Capsule().stroke(.white.opacity(0.6), lineWidth: 0.9))
                    .shadow(color: color.opacity(0.95), radius: 9)
                    .shadow(color: color.opacity(0.45), radius: 18)
            } else {
                Capsule()
                    .fill(.white.opacity(hovering ? 0.16 : 0.06))
                    .overlay(Capsule().stroke(.white.opacity(hovering ? 0.4 : 0.25), lineWidth: 0.9))
            }
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 4)
    }

    // MARK: Tactile Paper — embossed blank chip → stamped ink

    private var paperStamp: some View {
        let ink = Color(red: 0.10, green: 0.08, blue: 0.06)
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return ZStack {
            // hard offset shadow plate
            shape
                .fill(ink.opacity(isActive ? 0 : 0.9))
                .offset(x: 2.5, y: 2.5)
            shape
                .fill(isActive ? color : Color(red: 0.99, green: 0.98, blue: 0.94))
                // embossed bevel: light top-left, shade bottom-right
                .overlay(
                    shape.stroke(Color.white.opacity(isActive ? 0.25 : 0.9), lineWidth: 1.2)
                        .blur(radius: 0.6)
                        .offset(x: -0.6, y: -0.6)
                        .mask(shape)
                )
                .overlay(
                    shape.stroke(ink.opacity(isActive ? 0.5 : 0.25), lineWidth: 1.2)
                        .blur(radius: 0.6)
                        .offset(x: 0.8, y: 0.8)
                        .mask(shape)
                )
                .overlay(shape.stroke(ink, lineWidth: 1.6))
                .offset(x: isActive ? 2.5 : 0, y: isActive ? 2.5 : 0)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 5)
    }

    // MARK: Terminal Noir — dark socket → lit hardware indicator

    private var noirToggle: some View {
        let shape = RoundedRectangle(cornerRadius: 2)
        return ZStack {
            shape
                .fill(isActive ? color.opacity(0.32) : Color.white.opacity(hovering ? 0.07 : 0.02))
                .overlay(shape.stroke(isActive ? color : color.opacity(0.4), lineWidth: isActive ? 1.4 : 1))
            Rectangle()
                .fill(isActive ? color : color.opacity(0.28))
                .frame(width: 12, height: 4)
                .shadow(color: isActive ? color : .clear, radius: 5)
        }
        .shadow(color: isActive ? color.opacity(0.7) : .clear, radius: 8)
        .padding(.vertical, 2)
        .padding(.horizontal, 4)
    }

    // MARK: Studio Neon — unlit tube → blazing arcade pill

    private var neonPill: some View {
        ZStack {
            if isActive {
                Capsule()
                    .fill(color)
                    .overlay(
                        Capsule()
                            .fill(LinearGradient(colors: [.white.opacity(0.5), .clear],
                                                 startPoint: .top, endPoint: .center))
                            .padding(1.5)
                    )
                    .overlay(Capsule().stroke(.white.opacity(0.5), lineWidth: 0.8))
                    .shadow(color: color.opacity(0.95), radius: 11)
                    .shadow(color: color.opacity(0.5), radius: 24)
            } else {
                Capsule()
                    .fill(Color.white.opacity(hovering ? 0.12 : 0.04))
                    .overlay(Capsule().stroke(color.opacity(hovering ? 0.8 : 0.5), lineWidth: 1.2))
            }
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 4)
    }
}
