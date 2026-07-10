import SwiftUI

enum CinemaTheme {
    // MARK: - Obsidian palette

    static let appBackground = Color(red: 0.022, green: 0.022, blue: 0.029)
    static let sidebarBackground = Color(red: 0.035, green: 0.034, blue: 0.043)
    static let panelBackground = Color(red: 0.064, green: 0.061, blue: 0.074)
    static let headerBackground = Color(red: 0.028, green: 0.027, blue: 0.035).opacity(0.96)
    static let elevatedBackground = Color(red: 0.095, green: 0.09, blue: 0.107)
    static let softBackground = Color(red: 0.135, green: 0.126, blue: 0.145)

    // MARK: - Champagne accents

    static let accent = Color(red: 0.76, green: 0.61, blue: 0.36)
    static let accentHot = Color(red: 0.96, green: 0.84, blue: 0.61)
    static let gold = Color(red: 0.86, green: 0.72, blue: 0.46)
    static let blue = Color(red: 0.56, green: 0.66, blue: 0.86)
    static let teal = Color(red: 0.47, green: 0.69, blue: 0.63)
    static let danger = Color(red: 0.88, green: 0.38, blue: 0.42)

    static let textPrimary = Color(red: 0.975, green: 0.958, blue: 0.91)
    static let textSecondary = Color(red: 0.88, green: 0.84, blue: 0.76).opacity(0.7)
    static let textTertiary = Color(red: 0.82, green: 0.77, blue: 0.68).opacity(0.46)
    static let separator = Color(red: 0.86, green: 0.76, blue: 0.59).opacity(0.13)
    static let goldLine = Color(red: 0.91, green: 0.77, blue: 0.5).opacity(0.42)

    static let smallRadius: CGFloat = 10
    static let controlRadius: CGFloat = 12
    static let panelRadius: CGFloat = 18
    static let heroRadius: CGFloat = 24

    static let goldGradient = LinearGradient(
        colors: [accentHot, gold, accent],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Kept as a compatibility alias for existing call sites while the visual
    // language now uses champagne rather than saturated red.
    static let redGradient = goldGradient

    static let glassGradient = LinearGradient(
        colors: [Color.white.opacity(0.085), Color.white.opacity(0.018)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let panelGradient = LinearGradient(
        colors: [
            Color(red: 0.105, green: 0.099, blue: 0.117),
            Color(red: 0.056, green: 0.054, blue: 0.066)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let panelBorder = LinearGradient(
        colors: [goldLine, Color.white.opacity(0.075), Color.white.opacity(0.025)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

struct LuxuryBackdrop: View {
    var body: some View {
        ZStack {
            CinemaTheme.appBackground

            LinearGradient(
                colors: [
                    Color(red: 0.068, green: 0.058, blue: 0.071),
                    CinemaTheme.appBackground,
                    Color(red: 0.026, green: 0.034, blue: 0.043)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [CinemaTheme.gold.opacity(0.14), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 760
            )

            RadialGradient(
                colors: [CinemaTheme.blue.opacity(0.075), .clear],
                center: .bottomLeading,
                startRadius: 20,
                endRadius: 680
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

struct LuxuryEyebrow: View {
    let text: String
    var systemImage: String?

    var body: some View {
        HStack(spacing: 8) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 9, weight: .black))
            } else {
                Capsule()
                    .fill(CinemaTheme.goldGradient)
                    .frame(width: 24, height: 2)
            }

            Text(text.uppercased())
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(2.2)
                .lineLimit(1)
        }
        .foregroundStyle(CinemaTheme.accentHot)
    }
}

struct LuxuryPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12 : 14, weight: .bold, design: .rounded))
            .foregroundStyle(Color(red: 0.105, green: 0.085, blue: 0.055))
            .padding(.horizontal, compact ? 13 : 18)
            .frame(height: compact ? 32 : 40)
            .background(CinemaTheme.goldGradient, in: RoundedRectangle(cornerRadius: CinemaTheme.controlRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CinemaTheme.controlRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.28), lineWidth: 0.7)
            }
            .shadow(color: CinemaTheme.accent.opacity(configuration.isPressed ? 0.12 : 0.24), radius: configuration.isPressed ? 4 : 12, y: 6)
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .opacity(isEnabled ? 1 : 0.42)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct LuxurySecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12 : 14, weight: .semibold, design: .rounded))
            .foregroundStyle(configuration.isPressed ? CinemaTheme.accentHot : CinemaTheme.textPrimary)
            .padding(.horizontal, compact ? 12 : 16)
            .frame(height: compact ? 32 : 40)
            .background(
                configuration.isPressed ? CinemaTheme.softBackground : CinemaTheme.elevatedBackground,
                in: RoundedRectangle(cornerRadius: CinemaTheme.controlRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: CinemaTheme.controlRadius, style: .continuous)
                    .stroke(configuration.isPressed ? CinemaTheme.goldLine : CinemaTheme.separator, lineWidth: 1)
            }
            .opacity(isEnabled ? 1 : 0.42)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct LuxuryIconButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(configuration.isPressed ? CinemaTheme.accentHot : CinemaTheme.textPrimary)
            .frame(width: 38, height: 36)
            .background(
                configuration.isPressed ? CinemaTheme.softBackground : CinemaTheme.elevatedBackground,
                in: RoundedRectangle(cornerRadius: CinemaTheme.controlRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: CinemaTheme.controlRadius, style: .continuous)
                    .stroke(configuration.isPressed ? CinemaTheme.goldLine : CinemaTheme.separator, lineWidth: 1)
            }
            .opacity(isEnabled ? 1 : 0.38)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

private struct LuxuryPanelModifier: ViewModifier {
    let cornerRadius: CGFloat
    let highlighted: Bool

    func body(content: Content) -> some View {
        content
            .background(CinemaTheme.panelGradient, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(highlighted ? CinemaTheme.goldGradient : CinemaTheme.panelBorder, lineWidth: highlighted ? 1.15 : 0.8)
            }
            .shadow(color: .black.opacity(0.3), radius: 24, x: 0, y: 14)
    }
}

extension View {
    func cinemaPanel(cornerRadius: CGFloat = CinemaTheme.panelRadius) -> some View {
        modifier(LuxuryPanelModifier(cornerRadius: cornerRadius, highlighted: false))
    }

    func luxuryPanel(cornerRadius: CGFloat = CinemaTheme.panelRadius, highlighted: Bool = false) -> some View {
        modifier(LuxuryPanelModifier(cornerRadius: cornerRadius, highlighted: highlighted))
    }
}
