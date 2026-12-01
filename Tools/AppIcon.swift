// Draws each theme's app icon and writes its icon set (light, dark and tinted) into the asset catalog,
// and the watch's single icon from the Teal ink picture.
// Each theme brings its own picture, drawn in the theme's colours with the app's own shapes. Run from the repo root on a Mac:
//   swiftc -parse-as-library Walkies/Theme.swift Walkies/Shapes.swift Tools/AppIcon.swift -o build/appicon && build/appicon

import AppKit
import SwiftUI

struct Icon {
    var theme: Theme
    /// The picture, on a 1024 square. It reads its colours from the theme in the environment.
    var art: AnyView
    /// The theme recoloured in greys on black, for the tinted version. iOS lays the user's tint over it by brightness.
    var tinted: Theme
}

/// Every theme's icon. A new theme goes here with its own picture, and sets its `alternateIcon`.
let icons: [Icon] = [
    Icon(theme: .girlyPop, art: AnyView(StampIcon()), tinted: StampIcon.greys(of: .girlyPop)),
    Icon(theme: .tealInk, art: AnyView(PostmarkIcon()), tinted: StampIcon.greys(of: .tealInk)),
]

/// A right shoe print: a sole and a heel, drawn on a 24 × 40 grid. Flip it for the left.
struct ShoePrint: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x / 24 * rect.width, y: rect.minY + y / 40 * rect.height)
        }
        var path = Path()
        path.move(to: p(12, 0))
        path.addCurve(to: p(23, 11), control1: p(19, 0), control2: p(23, 5))
        path.addCurve(to: p(19, 24), control1: p(23, 17), control2: p(20, 21))
        path.addQuadCurve(to: p(6, 24), control: p(12.5, 25.5))
        path.addCurve(to: p(2, 11), control1: p(4, 20), control2: p(2, 16))
        path.addCurve(to: p(12, 0), control1: p(2, 5), control2: p(6, 0))
        path.closeSubpath()
        path.move(to: p(6, 28.5))
        path.addQuadCurve(to: p(19, 28.5), control: p(12.5, 30))
        path.addCurve(to: p(12.5, 40), control1: p(19.5, 35), control2: p(17, 40))
        path.addCurve(to: p(6, 28.5), control1: p(8, 40), control2: p(5.5, 35))
        path.closeSubpath()
        return path
    }
}

/// The girly-pop picture: one walk stamp with a bow on it, on gingham.
struct StampIcon: View {
    @Environment(\.theme) private var theme

    private var print: some View {
        ZStack {
            ShoePrint().fill(theme.accent)
            // A same-colour line with round joins, to soften the corners.
            ShoePrint().stroke(theme.accent, style: StrokeStyle(lineWidth: 12, lineJoin: .round))
        }
        .frame(width: 174, height: 290)
    }

    var body: some View {
        ZStack {
            Gingham(square: 128)

            Sparkle().fill(theme.card).frame(width: 120, height: 120).offset(x: 372, y: -330)
            Sparkle().fill(theme.card).frame(width: 64, height: 64).offset(x: 290, y: -420)
            Sparkle().fill(theme.card).frame(width: 84, height: 84).offset(x: -386, y: 352)

            ZStack {
                ScallopedCircle().fill(theme.card)
                ScallopedCircle().stroke(theme.outline, style: StrokeStyle(lineWidth: 30, lineJoin: .round))
                HStack(spacing: 40) {
                    print.scaleEffect(x: -1).rotationEffect(.degrees(-9)).offset(y: 58)
                    print.rotationEffect(.degrees(9)).offset(y: -58)
                }
                .offset(y: 28)
            }
            .frame(width: 744, height: 744)
            .offset(y: 44)

            Bow(fill: theme.accent, stroke: theme.outline, lineWidth: 26)
                .frame(width: 340)
                .offset(y: -312)
        }
        .frame(width: 1024, height: 1024)
    }

    /// Only the colours this picture uses.
    static func greys(of theme: Theme) -> Theme {
        var grey = theme
        grey.ground = .black
        grey.check = .white.opacity(0.05)
        grey.card = Color(white: 0.92)
        grey.outline = Color(white: 0.12)
        grey.accent = Color(white: 0.3)
        return grey
    }
}

/// The teal-ink picture: the same walk stamp on its own, larger, on the dot grid. No bow, no sparkles.
struct PostmarkIcon: View {
    @Environment(\.theme) private var theme

    private var print: some View {
        ZStack {
            ShoePrint().fill(theme.accent)
            ShoePrint().stroke(theme.accent, style: StrokeStyle(lineWidth: 12, lineJoin: .round))
        }
        .frame(width: 192, height: 320)
    }

    var body: some View {
        ZStack {
            DotGrid(spacing: 128)
            ZStack {
                ScallopedCircle().fill(theme.base).offset(y: 26)
                ScallopedCircle().fill(theme.card)
                ScallopedCircle().stroke(theme.outline, style: StrokeStyle(lineWidth: 30, lineJoin: .round))
                HStack(spacing: 44) {
                    print.scaleEffect(x: -1).rotationEffect(.degrees(-9)).offset(y: 64)
                    print.rotationEffect(.degrees(9)).offset(y: -64)
                }
            }
            .frame(width: 800, height: 800)
            .offset(y: -8)
        }
        .frame(width: 1024, height: 1024)
    }
}

@main
struct AppIconTool {
    @MainActor
    static func main() throws {
        for icon in icons {
            let folder = URL(fileURLWithPath: "Walkies/Assets.xcassets/\(icon.theme.alternateIcon ?? "AppIcon").appiconset")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try draw(icon.art, icon.theme, .light, to: folder.appendingPathComponent("icon.png"))
            try draw(icon.art, icon.theme, .dark, to: folder.appendingPathComponent("icon-dark.png"))
            try draw(icon.art, icon.tinted, .dark, to: folder.appendingPathComponent("icon-tinted.png"))
            try contents.write(to: folder.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
            Swift.print("Wrote \(folder.lastPathComponent)")
        }
        // The watch has one icon and no alternates. Eddie chose Teal ink's picture for it, as on the phone in light.
        let watchIcon = icons.first { $0.theme.alternateIcon == Theme.tealInk.alternateIcon } ?? icons[0]
        let watch = URL(fileURLWithPath: "WalkiesWatch/Assets.xcassets/AppIcon.appiconset")
        try FileManager.default.createDirectory(at: watch, withIntermediateDirectories: true)
        try draw(watchIcon.art, watchIcon.theme, .light, to: watch.appendingPathComponent("icon.png"))
        try watchContents.write(to: watch.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
        Swift.print("Wrote the watch's \(watch.lastPathComponent)")
    }

    @MainActor
    static func draw(_ art: AnyView, _ theme: Theme, _ scheme: ColorScheme, to file: URL) throws {
        let renderer = ImageRenderer(content: art.environment(\.theme, theme).environment(\.colorScheme, scheme))
        renderer.scale = 1
        guard let drawn = renderer.cgImage,
              // Redrawn without an alpha channel, which an app icon must not have.
              let context = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
            fatalError("Could not draw \(file.lastPathComponent)")
        }
        context.draw(drawn, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
        let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
        try png.write(to: file)
    }

    static let contents = """
    {
      "images" : [
        {
          "filename" : "icon.png",
          "idiom" : "universal",
          "platform" : "ios",
          "size" : "1024x1024"
        },
        {
          "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ],
          "filename" : "icon-dark.png",
          "idiom" : "universal",
          "platform" : "ios",
          "size" : "1024x1024"
        },
        {
          "appearances" : [ { "appearance" : "luminosity", "value" : "tinted" } ],
          "filename" : "icon-tinted.png",
          "idiom" : "universal",
          "platform" : "ios",
          "size" : "1024x1024"
        }
      ],
      "info" : { "author" : "xcode", "version" : 1 }
    }

    """

    static let watchContents = """
    {
      "images" : [
        {
          "filename" : "icon.png",
          "idiom" : "universal",
          "platform" : "watchos",
          "size" : "1024x1024"
        }
      ],
      "info" : { "author" : "xcode", "version" : 1 }
    }

    """
}
