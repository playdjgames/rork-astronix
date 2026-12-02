import SwiftUI
import UIKit

/// Central visual contract for Starfall Squadron: toxic green + amber neon on a near-black void.
enum Theme {
    static let void = Color(red: 0.024, green: 0.031, blue: 0.027)
    static let surface = Color(red: 0.067, green: 0.086, blue: 0.067)
    static let green = Color(red: 0.224, green: 1.0, blue: 0.078)
    static let greenDim = Color(red: 0.145, green: 0.64, blue: 0.075)
    static let amber = Color(red: 1.0, green: 0.722, blue: 0.0)
    static let ember = Color(red: 1.0, green: 0.231, blue: 0.122)
    static let ink = Color(red: 0.043, green: 0.055, blue: 0.043)

    enum UI {
        static let void = UIColor(red: 0.024, green: 0.031, blue: 0.027, alpha: 1)
        static let green = UIColor(red: 0.224, green: 1.0, blue: 0.078, alpha: 1)
        static let greenDeep = UIColor(red: 0.086, green: 0.451, blue: 0.055, alpha: 1)
        static let amber = UIColor(red: 1.0, green: 0.722, blue: 0.0, alpha: 1)
        static let amberDeep = UIColor(red: 0.60, green: 0.36, blue: 0.0, alpha: 1)
        static let ember = UIColor(red: 1.0, green: 0.231, blue: 0.122, alpha: 1)
        static let bone = UIColor(red: 0.85, green: 1.0, blue: 0.82, alpha: 1)
        static let violetSteel = UIColor(red: 0.55, green: 0.78, blue: 0.72, alpha: 1)
    }

    /// Heavy condensed display face used for titles, score, and arcade buttons.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black, design: .default).width(.condensed)
    }

    /// Condensed label face for HUD chips, stat rows, and secondary buttons.
    static func label(_ size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .default).width(.condensed)
    }

    /// Tabular digits for score counters so numbers never jitter.
    static func mono(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static let corner: CGFloat = 18
    static let margin: CGFloat = 20

    /// Widest readable content column. Large phones (Pro Max) get a little more
    /// room than a standard iPhone but never stretch panels edge to edge.
    static let maxContentWidth: CGFloat = 380
}

extension View {
    /// Lays a screen's content out as a centered, width-capped column with the
    /// app's standard side margins. Guarantees every panel fills the same width
    /// and stays centered from iPhone SE up to Pro Max.
    func screenColumn(margin: CGFloat = Theme.margin) -> some View {
        self
            .frame(maxWidth: Theme.maxContentWidth)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, margin)
    }

    /// Soft neon bloom applied to text and glyphs.
    func neonGlow(_ color: Color, radius: CGFloat = 10, intensity: Double = 0.85) -> some View {
        self
            .shadow(color: color.opacity(intensity), radius: radius * 0.35)
            .shadow(color: color.opacity(intensity * 0.6), radius: radius)
    }
}

/// Glassy dark panel with a glowing hairline border — the app's recurring surface.
struct GlowPanel<Content: View>: View {
    var tint: Color = Theme.green
    var cornerRadius: CGFloat = Theme.corner
    @ViewBuilder var content: Content

    var body: some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.surface.opacity(0.72))
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [tint.opacity(0.85), tint.opacity(0.25)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1.5
                    )
            }
            .shadow(color: tint.opacity(0.28), radius: 18)
    }
}
