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
    /// The second stripe of the progress bar, beside the accent.
    var stripe: Color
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
    /// The design of the system font used for everything that isn't display type.
    var bodyDesign: Font.Design = .rounded
    /// The one motion rule for this look.
    var spring: Animation = .spring(response: 0.4, dampingFraction: 0.55)

    /// What is drawn over the ground colour.
    var pattern: GroundPattern = .gingham
    /// The decoration on the top edge of the stamp card, and the one on the main button. Nil leaves it off.
    var cardEmblem: Decoration? = .bow
    var buttonEmblem: Decoration? = .bow
    /// The pictures inside stamps, taken in turn.
    var motifs: [Decoration] = [.bow, .symbol("star.fill"), .symbol("heart.fill"), .sparkle]
    /// Loose sparkles beside the title and on the "Card complete!" badge.
    var sparkles = true
    /// The symbol either side of the stamp card's heading. Nil leaves the heading bare.
    var headingSymbol: String? = "heart.fill"
    var streakSymbol = "heart.fill"
    /// Whether the star on the progress bar bounces when the target is met.
    var starBounces = true
    /// The Home Screen icon that goes with this look: the name of its icon set in the asset catalog,
    /// or nil for the app's main icon. Tools/AppIcon.swift draws the set from these colours.
    var alternateIcon: String? = nil

    func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        #if os(watchOS)
        // The watch has no Charter, so Teal ink's display face falls back to the system serif.
        if UIFont(name: displayFontName, size: size) == nil {
            return .system(size: size, weight: .black, design: .serif)
        }
        #endif
        return .custom(displayFontName, size: size, relativeTo: style)
    }

    func body(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: bodyDesign, weight: weight)
    }

    /// Every animation goes through here, so Reduce Motion swaps the spring for a short fade everywhere.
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
        stripe: Color(light: 0xFF7FB0, dark: 0xFF7FB0),
        paper: Color(light: 0xFFFFFF, dark: 0xFFFFFF),
        track: Color(light: 0xFFD3E2, dark: 0xF8CBDA),
        wash: Color(light: PlatformColor(red: 1, green: 0.957, blue: 0.925, alpha: 0.4),
                    dark: .black.withAlphaComponent(0.32)),
        buttonFill: Color(light: 0x6B1230, dark: 0xFF7FB0),
        buttonLabel: Color(light: 0xFFFFFF, dark: 0x4A0E2A),
        buttonMotif: Color(light: 0xFF7FB0, dark: 0x6B1230),
        displayFontName: "MochiyPopOne-Regular"
    )

    /// The same stamp card in deep teal, bone and rust, with a serif display face and no bounce.
    /// A first proposal for Eddie, chosen without references from him.
    static let tealInk = Theme(
        ground: Color(light: 0x245A61, dark: 0x0B1E22),
        check: Color(light: .white.withAlphaComponent(0.13), dark: .white.withAlphaComponent(0.08)),
        card: Color(light: 0xF4EEE1, dark: 0xEDE6D6),
        ink: Color(light: 0x12292E, dark: 0x12292E),
        onGround: Color(light: 0xF4EEE1, dark: 0xD5E4E1),
        outline: Color(light: 0x12292E, dark: 0x4F8F92),
        base: Color(light: 0x12292E, dark: 0x030B0D),
        accent: Color(light: 0xC8551F, dark: 0xC8551F),
        onAccent: Color(light: 0xFFFFFF, dark: 0xFFFFFF),
        accentAlt: Color(light: 0x1F5F66, dark: 0x1F5F66),
        gold: Color(light: 0xF2B33D, dark: 0xF2B33D),
        stripe: Color(light: 0xDD7440, dark: 0xDD7440),
        paper: Color(light: 0xFFFDF7, dark: 0xFFFDF7),
        track: Color(light: 0xD9E3DC, dark: 0xD3DDD6),
        wash: Color(light: .black.withAlphaComponent(0.16), dark: .black.withAlphaComponent(0.34)),
        buttonFill: Color(light: 0x12292E, dark: 0xEDE6D6),
        buttonLabel: Color(light: 0xF4EEE1, dark: 0x12292E),
        buttonMotif: Color(light: 0xDD7440, dark: 0xC8551F),
        displayFontName: "Charter-Black",
        bodyDesign: .default,
        spring: .spring(response: 0.32, dampingFraction: 0.9),
        pattern: .dots,
        cardEmblem: .seal("star.fill"),
        buttonEmblem: .symbol("figure.walk"),
        motifs: [.symbol("shoeprints.fill"), .symbol("star.fill"), .sparkle, .symbol("flag.fill")],
        sparkles: false,
        headingSymbol: nil,
        streakSymbol: "flame.fill",
        starBounces: false,
        alternateIcon: "AppIcon-TealInk"
    )
}

enum GroundPattern {
    case gingham, dots
}

/// A small drawn picture a theme can place: on the card's top edge, on the main button, inside a stamp.
enum Decoration: Hashable {
    case bow, sparkle
    case symbol(String)
    /// The scalloped stamp shape with this SF Symbol pressed into the middle.
    case seal(String)
}

/// The looks a phone can choose between. The save file keeps the raw value.
enum Look: String, CaseIterable, Identifiable {
    case girlyPop, tealInk

    var id: String { rawValue }

    var theme: Theme {
        switch self {
        case .girlyPop: .girlyPop
        case .tealInk: .tealInk
        }
    }

    /// The name shown in the Look menu.
    var title: String {
        switch self {
        case .girlyPop: "Pink gingham"
        case .tealInk: "Teal ink"
        }
    }
}

extension EnvironmentValues {
    @Entry var theme: Theme = .girlyPop
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(light: PlatformColor(hex: light), dark: PlatformColor(hex: dark))
    }

    init(light: PlatformColor, dark: PlatformColor) {
        #if os(watchOS)
        // A watch is always dark, and its UIColor has no dynamic provider.
        self.init(dark)
        #elseif canImport(UIKit)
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
