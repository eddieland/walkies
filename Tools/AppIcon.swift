// Draws the app icon from the app's own shapes and writes the three PNGs the asset catalog needs.
// Run from the repo root on a Mac:
//   swiftc -parse-as-library WalkQuest/Shapes.swift Tools/AppIcon.swift -o build/appicon && build/appicon
// The colours repeat the girly-pop values in Theme.swift, which cannot be compiled here because it needs UIKit.

import AppKit
import SwiftUI

/// Just the part of the app's Theme that Gingham reads.
struct Theme {
    var ground: Color
    var check: Color
}

extension EnvironmentValues {
    @Entry var theme = Theme(ground: .pink, check: .white)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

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

struct Palette {
    var ground: Color
    var check: Color
    var stamp: Color
    var outline: Color
    var prints: Color
    var bow: Color
    var sparkle: Color
}

extension Palette {
    static let light = Palette(ground: Color(hex: 0xFF7FB0), check: .white.opacity(0.22),
                               stamp: Color(hex: 0xFFF4EC), outline: Color(hex: 0x6B1230),
                               prints: Color(hex: 0xE8324F), bow: Color(hex: 0xE8324F), sparkle: .white)
    static let dark = Palette(ground: Color(hex: 0x4A0E2A), check: .white.opacity(0.06),
                              stamp: Color(hex: 0xFFE9EF), outline: Color(hex: 0xE9B949),
                              prints: Color(hex: 0xE8324F), bow: Color(hex: 0xE8324F), sparkle: Color(hex: 0xFFD9E6))
    /// Greys only. iOS lays the user's tint over this one by brightness.
    static let tinted = Palette(ground: .black, check: .white.opacity(0.05),
                                stamp: Color(white: 0.92), outline: Color(white: 0.12),
                                prints: Color(white: 0.3), bow: Color(white: 0.62), sparkle: Color(white: 0.7))
}

/// One walk stamp with a bow on it, on gingham. Laid out on a 1024 square.
struct IconArt: View {
    var palette: Palette

    private var print: some View {
        ZStack {
            ShoePrint().fill(palette.prints)
            // A same-colour line with round joins, to soften the corners.
            ShoePrint().stroke(palette.prints, style: StrokeStyle(lineWidth: 12, lineJoin: .round))
        }
        .frame(width: 174, height: 290)
    }

    var body: some View {
        ZStack {
            Gingham(square: 128)
                .environment(\.theme, Theme(ground: palette.ground, check: palette.check))

            Sparkle().fill(palette.sparkle).frame(width: 120, height: 120).offset(x: 372, y: -330)
            Sparkle().fill(palette.sparkle).frame(width: 64, height: 64).offset(x: 290, y: -420)
            Sparkle().fill(palette.sparkle).frame(width: 84, height: 84).offset(x: -386, y: 352)

            ZStack {
                ScallopedCircle().fill(palette.stamp)
                ScallopedCircle().stroke(palette.outline, style: StrokeStyle(lineWidth: 30, lineJoin: .round))
                HStack(spacing: 40) {
                    print.scaleEffect(x: -1).rotationEffect(.degrees(-9)).offset(y: 58)
                    print.rotationEffect(.degrees(9)).offset(y: -58)
                }
                .offset(y: 28)
            }
            .frame(width: 744, height: 744)
            .offset(y: 44)

            Bow(fill: palette.bow, stroke: palette.outline, lineWidth: 26)
                .frame(width: 340)
                .offset(y: -312)
        }
        .frame(width: 1024, height: 1024)
    }
}

@main
struct AppIconTool {
    @MainActor
    static func main() throws {
        let folder = URL(fileURLWithPath: "WalkQuest/Assets.xcassets/AppIcon.appiconset")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let icons: [(String, Palette)] = [("icon.png", .light), ("icon-dark.png", .dark), ("icon-tinted.png", .tinted)]
        for (name, palette) in icons {
            let renderer = ImageRenderer(content: IconArt(palette: palette))
            renderer.scale = 1
            guard let drawn = renderer.cgImage,
                  // Redrawn without an alpha channel, which an app icon must not have.
                  let context = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
                fatalError("Could not draw \(name)")
            }
            context.draw(drawn, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
            let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
            try png.write(to: folder.appendingPathComponent(name))
            print("Wrote \(name)")
        }
    }
}
