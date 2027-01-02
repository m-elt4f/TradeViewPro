import SwiftUI

/// Apple Liquid Glass visual design tokens supporting native Dark and Light appearances.
enum LiquidGlassTheme {
    // MARK: - Brand & Semantic Colors
    static let accent = Color(hex: "#5ED9F2")
    static let actionInk = Color(uiColor:UIColor { $0.userInterfaceStyle == .light ? UIColor(red:0,green:0.38,blue:0.48,alpha:1):UIColor(red:0.37,green:0.85,blue:0.95,alpha:1) })
    static let accentSecondary = Color(hex: "#818CF8")
    static let bullish = Color(uiColor:UIColor { $0.userInterfaceStyle == .light ? UIColor(red:0.0,green:0.43,blue:0.28,alpha:1):UIColor(red:0.22,green:0.86,blue:0.67,alpha:1) })
    static let bearish = Color(uiColor:UIColor { $0.userInterfaceStyle == .light ? UIColor(red:0.76,green:0.09,blue:0.2,alpha:1):UIColor(red:1,green:0.39,blue:0.47,alpha:1) })
    static let warning = Color(hex: "#F59E0B")
    static let neutral = Color.secondary

    // MARK: - Adaptive Canvas Backgrounds
    static func ambientGradient(for colorScheme: ColorScheme) -> LinearGradient {
        if colorScheme == .dark {
            return LinearGradient(
                colors: [
                    Color(hex: "#0B1A24"),
                    Color(hex: "#070B11"),
                    Color(hex: "#030507")
                ],
                startPoint: .topLeading,
                endPoint: .center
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
    var cornerRadius: CGFloat = Desk.card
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

enum Desk {
    static let menuCard = Color(uiColor:UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red:21/255,green:24/255,blue:27/255,alpha:1) : .secondarySystemGroupedBackground
    })
    static let target:CGFloat = 44, row:CGFloat = 48, inset:CGFloat = 16
    static let gap:CGFloat = 8, card:CGFloat = 20, sheet:CGFloat = 26
    static let title = Font.system(.title3,design:.rounded,weight:.semibold)
    static let heading = Font.system(.headline,design:.rounded,weight:.semibold)
    static let body = Font.system(.callout,design:.rounded)
    static let action = Font.system(.subheadline,design:.rounded,weight:.semibold)
    static let secondary = Font.system(.subheadline,design:.rounded)
    static let detail = Font.system(.footnote,design:.rounded)
    static let caption = Font.system(.caption,design:.rounded)
    static let badge = Font.system(.caption,design:.rounded,weight:.semibold)
}

extension View {
    func deskTitle(_ title:String) -> some View {
        navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .environment(\.defaultMinListRowHeight,Desk.row)
            .font(Desk.body)
            .presentationCornerRadius(Desk.sheet)
    }
    // The native Chart tools presentation. Keep detent state local to each sheet.
    func deskMenu() -> some View {
        presentationDetents([.fraction(0.79),.large])
            .presentationContentInteraction(.resizes)
            .presentationCornerRadius(Desk.sheet)
            .presentationDragIndicator(.visible)
    }
    func menuRow() -> some View {
        listRowInsets(EdgeInsets(top:2,leading:Desk.inset,bottom:2,trailing:Desk.inset))
    }
    func deskInfoSheet() -> some View {
        deskMenu()
    }
}

private struct DeskSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content:Content) -> some View {
        content.background { LiquidGlassTheme.ambientGradient(for:scheme).ignoresSafeArea() }
            .tint(scheme == .dark ? LiquidGlassTheme.accent:Color(hex:"#006783"))
    }
}

extension View {
    func deskSurface() -> some View { modifier(DeskSurface()) }

    func deskList() -> some View {
        self.scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight,Desk.row)
            .scrollDismissesKeyboard(.interactively)
            .listSectionSpacing(Desk.inset)
            .fontDesign(.rounded)
            .deskSurface()
    }

    @ViewBuilder func floatingSurface(_ radius:CGFloat) -> some View {
        if #available(iOS 26.0,*) {
            self.glassEffect(.regular,in:RoundedRectangle(cornerRadius:radius))
        } else {
            self.liquidGlassCard(cornerRadius:radius)
        }
    }

    func filterPill(_ selected:Bool = false) -> some View {
        self.font(Desk.action).padding(.horizontal,12).padding(.vertical,7)
            .foregroundStyle(selected ? Color.black:Color.primary)
            .background(selected ? LiquidGlassTheme.accent:Color.primary.opacity(0.08),in:Capsule())
            .frame(minHeight:Desk.target).contentShape(Capsule())
            .accessibilityAddTraits(selected ? .isSelected:[])
    }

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
        // The chart palette is predominantly #RRGGBB. Avoid a Scanner for each stroke.
        if hex.utf8.count == 7,hex.first == "#",let rgb = UInt32(hex.dropFirst(),radix:16) {
            self.init(.sRGB,red:Double(rgb >> 16)/255,green:Double((rgb >> 8)&255)/255,blue:Double(rgb&255)/255,opacity:1)
            return
        }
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
