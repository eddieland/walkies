import SwiftUI
#if canImport(UIKit)
import UIKit
typealias PlatformColor = UIColor
#else
// Only for Tools/AppIcon.swift, which draws the app icon from the theme on the Mac.
import AppKit
typealias PlatformColor = NSColor
#endif

/// Everything that makes one look different from another: colours, type and motion.
/// Views read it from the environment so a second theme can be swapped in per phone.
struct Theme {
    /// Screen background and the lighter gingham check drawn over it.
    var ground: Color
    var check: Color
    /// Cards, tiles and pills.
    var card: Color
    /// Text and motifs drawn on a card.
    var ink: Color
    /// Text drawn straight on the ground.
    var onGround: Color
    /// Line around cards, and the solid drop beneath them.
    var outline: Color
    var base: Color
    var accent: Color
    /// Words drawn on the accent colour: the ribbon title and the Stop button.
    var onAccent: Color
    var accentAlt: Color
    var gold: Color
    var pink: Color
    /// The brightest surface: the face of an open stamp slot, and sparkles.
    var paper: Color
    var track: Color
    /// Translucent panel laid on the ground, behind the week strip.
    var wash: Color
    var buttonFill: Color
    var buttonLabel: Color
    /// The bow on the main button.
    var buttonMotif: Color

    var displayFontName: String
    /// The Home Screen icon that goes with this look: the name of its icon set in the asset catalog,
    /// or nil for the app's main icon. Tools/AppIcon.swift draws the set from these colours.
    var alternateIcon: String? = nil

    func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(displayFontName, size: size, relativeTo: style)
    }

    func body(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .rounded, weight: weight)
    }

    /// The one motion rule: a quick overshoot that settles.
    var spring: Animation { .spring(response: 0.4, dampingFraction: 0.55) }

    /// Every animation goes through here, so Reduce Motion swaps the bounce for a short fade everywhere.
    func motion(reduced: Bool) -> Animation {
        reduced ? .easeOut(duration: 0.2) : spring
    }
}

extension Theme {
    /// Stamp-rally card on pink gingham. Dark appearance moves the ground to deep garnet.
    static let girlyPop = Theme(
        ground: Color(light: 0xFF7FB0, dark: 0x4A0E2A),
        check: Color(light: .white.withAlphaComponent(0.22), dark: .white.withAlphaComponent(0.06)),
        card: Color(light: 0xFFF4EC, dark: 0xFFE9EF),
        ink: Color(light: 0x6B1230, dark: 0x6B1230),
        onGround: Color(light: 0x6B1230, dark: 0xFFD9E6),
        outline: Color(light: 0x6B1230, dark: 0xE9B949),
        base: Color(light: 0x6B1230, dark: 0x2A0716),
        accent: Color(light: 0xE8324F, dark: 0xE8324F),
        onAccent: Color(light: 0xFFFFFF, dark: 0xFFFFFF),
        accentAlt: Color(light: 0x17332E, dark: 0x17332E),
        gold: Color(light: 0xFFD23F, dark: 0xFFD23F),
        pink: Color(light: 0xFF7FB0, dark: 0xFF7FB0),
        paper: Color(light: 0xFFFFFF, dark: 0xFFFFFF),
        track: Color(light: 0xFFD3E2, dark: 0xF8CBDA),
        wash: Color(light: PlatformColor(red: 1, green: 0.957, blue: 0.925, alpha: 0.4),
                    dark: .black.withAlphaComponent(0.32)),
        buttonFill: Color(light: 0x6B1230, dark: 0xFF7FB0),
        buttonLabel: Color(light: 0xFFFFFF, dark: 0x4A0E2A),
        buttonMotif: Color(light: 0xFF7FB0, dark: 0x6B1230),
        displayFontName: "MochiyPopOne-Regular"
    )
}

extension EnvironmentValues {
    @Entry var theme: Theme = .girlyPop
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(light: PlatformColor(hex: light), dark: PlatformColor(hex: dark))
    }

    init(light: PlatformColor, dark: PlatformColor) {
        #if canImport(UIKit)
        self.init(UIColor { $0.userInterfaceStyle == .dark ? dark : light })
        #else
        self.init(NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light })
        #endif
    }
}

private extension PlatformColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
