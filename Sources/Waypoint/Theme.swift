import SwiftUI

enum ThemeID: String, CaseIterable, Identifiable {
    case garden, aurora, paper, noir, neon
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .garden: return "Stone Garden"
        case .aurora: return "Aurora Glass"
        case .paper:  return "Tactile Paper"
        case .noir:   return "Terminal Noir"
        case .neon:   return "Studio Neon"
        }
    }
}

struct Theme {
    let id: ThemeID
    let isDark: Bool
    let stageColors: [Color]
    let textPrimary: Color
    let textSecondary: Color
    let accent: Color
    let emptyDotColor: Color
    let signatureSound: SoundID
    let cellSize: CGSize

    /// Subtle backing behind each board row — separation + label readability.
    var rowBacking: Color {
        switch id {
        case .garden: return Color.white.opacity(0.15)
        case .paper:  return Color.black.opacity(0.04)
        default:      return Color.white.opacity(0.05)
        }
    }

    /// The recessed channel the stage buttons sit in.
    var trackFill: Color {
        switch id {
        case .garden: return Color(red: 0.36, green: 0.30, blue: 0.20).opacity(0.42)
        case .paper:  return Color(red: 0.88, green: 0.85, blue: 0.77)
        case .noir:   return Color.black.opacity(0.5)
        default:      return Color.black.opacity(0.30)
        }
    }

    var trackRim: Color {
        switch id {
        case .garden: return Color(red: 0.20, green: 0.16, blue: 0.10).opacity(0.55)
        case .paper:  return Color(red: 0.15, green: 0.13, blue: 0.10).opacity(0.5)
        case .noir:   return accent.opacity(0.35)
        default:      return Color.black.opacity(0.6)
        }
    }

    var labelFont: Font {
        switch id {
        case .garden: return .system(size: 13, weight: .semibold, design: .rounded)
        case .aurora: return .system(size: 13, weight: .semibold)
        case .paper:  return .system(size: 13, weight: .semibold, design: .serif)
        case .noir:   return .system(size: 12, weight: .bold, design: .monospaced)
        case .neon:   return .system(size: 13, weight: .bold, design: .rounded)
        }
    }

    var smallFont: Font {
        switch id {
        case .noir: return .system(size: 9.5, weight: .medium, design: .monospaced)
        case .paper: return .system(size: 10, weight: .regular, design: .serif)
        default: return .system(size: 10, weight: .medium, design: .rounded)
        }
    }

    var headerFont: Font {
        switch id {
        case .noir: return .system(size: 10, weight: .bold, design: .monospaced)
        case .paper: return .system(size: 11, weight: .semibold, design: .serif)
        default: return .system(size: 11, weight: .semibold, design: .rounded)
        }
    }

    static func theme(for id: ThemeID) -> Theme {
        switch id {
        case .garden:
            return Theme(
                id: .garden, isDark: false,
                stageColors: [
                    Color(red: 0.33, green: 0.55, blue: 0.29),   // moss
                    Color(red: 0.91, green: 0.65, blue: 0.21),   // marigold
                    Color(red: 0.79, green: 0.42, blue: 0.29),   // terracotta
                    Color(red: 0.33, green: 0.56, blue: 0.74),   // pond blue
                    Color(red: 0.58, green: 0.46, blue: 0.72),   // lavender
                    Color(red: 0.72, green: 0.30, blue: 0.42),   // berry
                ],
                textPrimary: Color(red: 0.09, green: 0.14, blue: 0.06),
                textSecondary: Color(red: 0.09, green: 0.14, blue: 0.06).opacity(0.78),
                accent: Color(red: 0.24, green: 0.45, blue: 0.20),
                emptyDotColor: Color(white: 0.55),
                signatureSound: .stoneClack,
                cellSize: CGSize(width: 46, height: 40)
            )
        case .aurora:
            return Theme(
                id: .aurora, isDark: true,
                stageColors: [
                    Color(red: 0.25, green: 0.85, blue: 0.75),
                    Color(red: 0.55, green: 0.50, blue: 0.98),
                    Color(red: 0.95, green: 0.45, blue: 0.75),
                    Color(red: 0.40, green: 0.70, blue: 1.00),
                    Color(red: 0.55, green: 0.90, blue: 0.45),
                    Color(red: 1.00, green: 0.72, blue: 0.35),
                ],
                textPrimary: .white.opacity(0.98),
                textSecondary: .white.opacity(0.72),
                accent: Color(red: 0.25, green: 0.85, blue: 0.75),
                emptyDotColor: .white.opacity(0.30),
                signatureSound: .thock,
                cellSize: CGSize(width: 46, height: 30)
            )
        case .paper:
            return Theme(
                id: .paper, isDark: false,
                stageColors: [
                    Color(red: 0.80, green: 0.22, blue: 0.17),   // bauhaus red
                    Color(red: 0.13, green: 0.34, blue: 0.62),   // blue
                    Color(red: 0.89, green: 0.69, blue: 0.16),   // ochre
                    Color(red: 0.18, green: 0.49, blue: 0.36),   // green
                    Color(red: 0.42, green: 0.27, blue: 0.55),   // plum
                    Color(red: 0.85, green: 0.45, blue: 0.20),   // orange
                ],
                textPrimary: Color(red: 0.09, green: 0.07, blue: 0.05),
                textSecondary: Color(red: 0.09, green: 0.07, blue: 0.05).opacity(0.68),
                accent: Color(red: 0.80, green: 0.22, blue: 0.17),
                emptyDotColor: Color(white: 0.62),
                signatureSound: .typewriter,
                cellSize: CGSize(width: 46, height: 32)
            )
        case .noir:
            return Theme(
                id: .noir, isDark: true,
                stageColors: [
                    Color(red: 0.35, green: 1.00, blue: 0.45),   // phosphor green
                    Color(red: 1.00, green: 0.75, blue: 0.25),   // amber
                    Color(red: 0.35, green: 0.90, blue: 1.00),   // cyan
                    Color(red: 1.00, green: 0.45, blue: 0.75),   // magenta
                    Color(red: 0.80, green: 1.00, blue: 0.50),   // lime
                    Color(red: 0.75, green: 0.60, blue: 1.00),   // violet
                ],
                textPrimary: Color(red: 0.68, green: 1.00, blue: 0.72),
                textSecondary: Color(red: 0.68, green: 1.00, blue: 0.72).opacity(0.66),
                accent: Color(red: 0.35, green: 1.00, blue: 0.45),
                emptyDotColor: Color(red: 0.35, green: 1.00, blue: 0.45).opacity(0.25),
                signatureSound: .typewriter,
                cellSize: CGSize(width: 46, height: 26)
            )
        case .neon:
            return Theme(
                id: .neon, isDark: true,
                stageColors: [
                    Color(red: 1.00, green: 0.27, blue: 0.60),   // hot pink
                    Color(red: 0.20, green: 0.95, blue: 0.95),   // electric cyan
                    Color(red: 0.65, green: 1.00, blue: 0.25),   // lime
                    Color(red: 1.00, green: 0.62, blue: 0.15),   // orange
                    Color(red: 0.70, green: 0.40, blue: 1.00),   // purple
                    Color(red: 1.00, green: 0.90, blue: 0.25),   // yellow
                ],
                textPrimary: .white.opacity(0.98),
                textSecondary: .white.opacity(0.68),
                accent: Color(red: 0.20, green: 0.95, blue: 0.95),
                emptyDotColor: .white.opacity(0.25),
                signatureSound: .thock,
                cellSize: CGSize(width: 46, height: 30)
            )
        }
    }
}
