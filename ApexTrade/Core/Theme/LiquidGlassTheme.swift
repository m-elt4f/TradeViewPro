import SwiftUI

/// Apple Liquid Glass visual design tokens supporting native Dark and Light appearances.
enum LiquidGlassTheme {
    // MARK: - Brand & Semantic Colors
    static let accent = Color(hex: "#38BDF8")
    static let accentSecondary = Color(hex: "#818CF8")
    static let bullish = Color(hex: "#10B981")
    static let bearish = Color(hex: "#F43F5E")
    static let warning = Color(hex: "#F59E0B")
    static let neutral = Color.secondary

    // MARK: - Adaptive Canvas Backgrounds
    static func ambientGradient(for colorScheme: ColorScheme) -> LinearGradient {
        if colorScheme == .dark {
            return LinearGradient(
                colors: [
                    Color(hex: "#060911"),
                    Color(hex: "#0B1221"),
                    Color(hex: "#090E1A")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            return LinearGradient(
                colors: [
                    Color(hex: "#EEF4FB"),
                    Color(hex: "#F8FAFC"),
                    Color(hex: "#E6EEF8")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    static func glassBorder(for colorScheme: ColorScheme) -> LinearGradient {
        let topOpacity: Double = colorScheme == .dark ? 0.28 : 0.72
        let bottomOpacity: Double = colorScheme == .dark ? 0.06 : 0.18
        return LinearGradient(
            colors: [
                Color.white.opacity(topOpacity),
                Color.white.opacity(bottomOpacity)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Reusable Liquid Glass View Modifiers

struct LiquidGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 20
    var material: Material = .ultraThinMaterial

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(material)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            colorScheme == .dark
                            ? Color.white.opacity(0.03)
                            : Color.white.opacity(0.35)
                        )
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(LiquidGlassTheme.glassBorder(for: colorScheme), lineWidth: 0.9)
            )
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.32 : 0.08),
                radius: 5,
                x: 0,
                y: 3
            )
    }
}

struct LiquidGlassPillModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var isActive: Bool = false

    func body(content: Content) -> some View {
        content
            .background(
                Capsule(style: .continuous)
                    .fill(isActive ? LiquidGlassTheme.accent.opacity(0.24) : Color.clear)
                    .background(Color.primary.opacity(0.055), in: Capsule(style: .continuous))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        isActive
                        ? LiquidGlassTheme.accent.opacity(0.65)
                        : Color.white.opacity(colorScheme == .dark ? 0.16 : 0.55),
                        lineWidth: 0.8
                    )
            )
    }
}

extension View {
    func liquidGlassCard(cornerRadius: CGFloat = 20, material: Material = .ultraThinMaterial) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, material: material))
    }

    @ViewBuilder func liquidGlassPill(isActive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.tint(isActive ? LiquidGlassTheme.accent.opacity(0.32) : .clear).interactive(), in: Capsule())
        } else {
            modifier(LiquidGlassPillModifier(isActive: isActive))
        }
    }
}

// MARK: - Hex Color Extension

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 56, 189, 248)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
