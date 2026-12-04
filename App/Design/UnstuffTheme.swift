import SwiftUI

enum UnstuffTheme {
    // Signature brand colors
    static let coral = Color(red: 0.949, green: 0.392, blue: 0.286)       // #F26449
    static let coralDeep = Color(red: 0.820, green: 0.282, blue: 0.196)   // #D14832
    static let coralSoft = Color(red: 0.992, green: 0.894, blue: 0.863)   // #FDE4DC
    static let kraft = Color(red: 0.816, green: 0.620, blue: 0.435)       // #D09E6F
    static let kraftDark = Color(red: 0.643, green: 0.459, blue: 0.294)   // #A4754B
    static let sage = Color(red: 0.290, green: 0.616, blue: 0.435)        // #4A9D6F
    static let gold = Color(red: 0.910, green: 0.706, blue: 0.278)        // #E8B447

    static func canvas(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.082, green: 0.078, blue: 0.075)
            : Color(red: 0.980, green: 0.965, blue: 0.941)
    }

    static func cardSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.137, green: 0.130, blue: 0.125)
            : Color.white
    }

    static func cardBorder(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.09)
            : Color(red: 0.88, green: 0.83, blue: 0.77).opacity(0.7)
    }

    static func ink(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.96, green: 0.94, blue: 0.92)
            : Color(red: 0.12, green: 0.10, blue: 0.09)
    }

    static func mutedInk(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.68, green: 0.65, blue: 0.62)
            : Color(red: 0.45, green: 0.41, blue: 0.37)
    }

    static func receiptPaper(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.145, green: 0.141, blue: 0.133)
            : Color(red: 0.996, green: 0.992, blue: 0.976)
    }
}

struct SolidContentCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 24
    var padding: CGFloat = 18
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(UnstuffTheme.cardSurface(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(UnstuffTheme.cardBorder(for: colorScheme), lineWidth: 1)
            )
            .shadow(
                color: colorScheme == .dark ? .black.opacity(0.35) : Color(red: 0.35, green: 0.25, blue: 0.18).opacity(0.06),
                radius: 14,
                x: 0,
                y: 6
            )
    }
}
