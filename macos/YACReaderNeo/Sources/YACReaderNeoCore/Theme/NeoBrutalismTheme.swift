import SwiftUI

public struct NeoPalette: Sendable {
    public let background: Color
    public let primary: Color
    public let secondary: Color
    public let accent: Color
    public let blue: Color
    public let text: Color
    public let mutedText: Color
    public let border: Color
    public let card: Color
    public let surfaceAlt: Color

    public static let light = NeoPalette(
        background: Color(hex: "#F5F0E8"),
        primary: Color(hex: "#FFD84D"),
        secondary: Color(hex: "#FF6B6B"),
        accent: Color(hex: "#A8E6CF"),
        blue: Color(hex: "#7AA7FF"),
        text: Color(hex: "#171717"),
        mutedText: Color(hex: "#4A4A4A"),
        border: Color(hex: "#171717"),
        card: Color(hex: "#FFFFFF"),
        surfaceAlt: Color(hex: "#EAE2D3")
    )

    public static let dark = NeoPalette(
        background: Color(hex: "#141414"),
        primary: Color(hex: "#FFD84D"),
        secondary: Color(hex: "#FF6B6B"),
        accent: Color(hex: "#A8E6CF"),
        blue: Color(hex: "#7AA7FF"),
        text: Color(hex: "#F5F0E8"),
        mutedText: Color(hex: "#B5AFA4"),
        border: Color(hex: "#000000"),
        card: Color(hex: "#222222"),
        surfaceAlt: Color(hex: "#2C2C2C")
    )

    public static func forScheme(_ scheme: ColorScheme) -> NeoPalette {
        scheme == .dark ? .dark : .light
    }
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (255, 216, 77)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

public struct NeoBrutalCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var fill: Color?
    var cornerRadius: CGFloat
    var borderWidth: CGFloat
    var shadowOffset: CGFloat

    public init(fill: Color? = nil, cornerRadius: CGFloat = 6, borderWidth: CGFloat = 2.5, shadowOffset: CGFloat = 4) {
        self.fill = fill
        self.cornerRadius = cornerRadius
        self.borderWidth = borderWidth
        self.shadowOffset = shadowOffset
    }

    public func body(content: Content) -> some View {
        let palette = NeoPalette.forScheme(colorScheme)
        content
            .background(fill ?? palette.card)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(palette.border, lineWidth: borderWidth)
            )
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(palette.border)
                    .offset(x: shadowOffset, y: shadowOffset)
            )
    }
}

public struct NeoBrutalButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    var fill: Color?
    var foreground: Color?
    var compact: Bool

    public init(fill: Color? = nil, foreground: Color? = nil, compact: Bool = false) {
        self.fill = fill
        self.foreground = foreground
        self.compact = compact
    }

    public func makeBody(configuration: Configuration) -> some View {
        let palette = NeoPalette.forScheme(colorScheme)
        let bg = fill ?? palette.primary
        let fg = foreground ?? Color(hex: "#171717")
        let offset: CGFloat = configuration.isPressed ? 1 : 3

        configuration.label
            .font(.system(size: compact ? 12 : 13, weight: .bold, design: .rounded))
            .foregroundStyle(fg)
            .padding(.horizontal, compact ? 10 : 14)
            .padding(.vertical, compact ? 6 : 9)
            .background(bg)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(palette.border, lineWidth: 2)
            )
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(palette.border)
                    .offset(x: 3, y: 3)
            )
            .offset(x: configuration.isPressed ? 2 : 0, y: configuration.isPressed ? 2 : 0)
            .animation(.linear(duration: 0.05), value: offset)
    }
}

public extension View {
    func neoCard(fill: Color? = nil, cornerRadius: CGFloat = 6, borderWidth: CGFloat = 2.5, shadowOffset: CGFloat = 4) -> some View {
        modifier(NeoBrutalCardModifier(fill: fill, cornerRadius: cornerRadius, borderWidth: borderWidth, shadowOffset: shadowOffset))
    }
}
