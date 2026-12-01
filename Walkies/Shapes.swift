import SwiftUI

/// A circle with a ring of round bumps, like the edge of a rubber stamp.
/// Each bump is less than a half circle, so neighbours meet in a clean V and a stroke stays even.
struct ScallopedCircle: Shape {
    var bumps = 16
    /// Half the angle each bump sweeps.
    var sweep: Double = 68 * .pi / 180

    func path(in rect: CGRect) -> Path {
        let n = max(bumps, 6)
        let outer = Double(min(rect.width, rect.height) / 2)
        let step = Double.pi / Double(n)
        // q: radius of the points where neighbouring bumps meet.
        let q = outer / (cos(step) + sin(step) * (1 - cos(sweep)) / sin(sweep))
        let bump = q * sin(step) / sin(sweep)
        let ring = q * cos(step) - bump * cos(sweep)
        var path = Path()
        for i in 0..<n {
            let angle = 2 * Double.pi * Double(i) / Double(n)
            let center = CGPoint(x: Double(rect.midX) + ring * cos(angle), y: Double(rect.midY) + ring * sin(angle))
            path.addArc(center: center, radius: bump,
                        startAngle: .radians(angle - sweep),
                        endAngle: .radians(angle + sweep),
                        clockwise: false)
        }
        path.closeSubpath()
        return path
    }
}

/// A card whose top edge is a row of scallops. One path, so the outline is one even line.
struct ScallopTopCard: Shape {
    var scallopWidth: CGFloat = 26
    var corner: CGFloat = 28
    /// Half the angle each scallop sweeps, in degrees.
    var sweep: Double = 68

    func path(in rect: CGRect) -> Path {
        let n = max(Int((rect.width / scallopWidth).rounded()), 1)
        let half = rect.width / CGFloat(n) / 2
        let radians = sweep * .pi / 180
        let r = half / CGFloat(sin(radians))
        let rise = r * CGFloat(1 - cos(radians))
        let centerY = rect.minY + r
        let shoulder = rect.minY + rise
        let corner = min(corner, rect.height / 2, rect.width / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: shoulder))
        for i in 0..<n {
            let cx = rect.minX + half * CGFloat(2 * i + 1)
            path.addArc(center: CGPoint(x: cx, y: centerY), radius: r,
                        startAngle: .degrees(270 - sweep), endAngle: .degrees(270 + sweep), clockwise: false)
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - corner))
        path.addArc(center: CGPoint(x: rect.maxX - corner, y: rect.maxY - corner), radius: corner,
                    startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: CGPoint(x: rect.minX + corner, y: rect.maxY))
        path.addArc(center: CGPoint(x: rect.minX + corner, y: rect.maxY - corner), radius: corner,
                    startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        path.closeSubpath()
        return path
    }
}

/// A four-point sparkle with curved sides.
struct Sparkle: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let points = [CGPoint(x: rect.midX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.midY),
                      CGPoint(x: rect.midX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.midY)]
        var path = Path()
        path.move(to: points[0])
        for i in 1...4 {
            let next = points[i % 4]
            let previous = points[i - 1]
            let control = CGPoint(x: c.x + (previous.x + next.x - 2 * c.x) * 0.12,
                                  y: c.y + (previous.y + next.y - 2 * c.y) * 0.12)
            path.addQuadCurve(to: next, control: control)
        }
        path.closeSubpath()
        return path
    }
}

/// A ribbon banner with a swallowtail cut into its trailing end.
struct RibbonShape: Shape {
    func path(in rect: CGRect) -> Path {
        let notch = rect.height * 0.36
        let radius: CGFloat = 8
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + radius, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - notch, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY),
                    tangent2End: CGPoint(x: rect.minX, y: rect.maxY - radius), radius: radius)
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY),
                    tangent2End: CGPoint(x: rect.minX + radius, y: rect.minY), radius: radius)
        path.closeSubpath()
        return path
    }
}

/// The two loops of a bow, drawn on a 40 × 28 grid.
struct BowLoops: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x / 40 * rect.width, y: rect.minY + y / 28 * rect.height)
        }
        var path = Path()
        path.move(to: p(20, 14))
        path.addCurve(to: p(3, 14), control1: p(12, 1), control2: p(2, 2))
        path.addCurve(to: p(20, 14), control1: p(2, 26), control2: p(12, 27))
        path.addCurve(to: p(37, 14), control1: p(28, 1), control2: p(38, 2))
        path.addCurve(to: p(20, 14), control1: p(38, 26), control2: p(28, 27))
        path.closeSubpath()
        return path
    }
}

/// The knot in the middle of a bow.
struct BowKnot: Shape {
    func path(in rect: CGRect) -> Path {
        let r = rect.width * 5 / 40
        return Path(ellipseIn: CGRect(x: rect.midX - r, y: rect.midY - r, width: r * 2, height: r * 2))
    }
}

struct Bow: View {
    var fill: Color
    var stroke: Color? = nil
    var lineWidth: CGFloat = 2

    var body: some View {
        ZStack {
            BowLoops().fill(fill)
            if let stroke { BowLoops().stroke(stroke, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round)) }
            BowKnot().fill(fill)
            if let stroke { BowKnot().stroke(stroke, lineWidth: lineWidth) }
        }
        .aspectRatio(40.0 / 28.0, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// A stamped seal: the scalloped stamp shape with a small picture pressed into the middle.
struct Seal: View {
    /// SF Symbol name of the picture.
    var symbol: String
    var fill: Color
    /// Colour of the picture. Defaults to the theme's colour for words on the accent.
    var detail: Color? = nil
    var stroke: Color? = nil
    var lineWidth: CGFloat = 2

    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { geo in
            let mark = geo.size.width * 0.44
            ZStack {
                ScallopedCircle(bumps: 12).fill(fill)
                if let stroke {
                    ScallopedCircle(bumps: 12).stroke(stroke, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))
                }
                Image(systemName: symbol).resizable().scaledToFit()
                    .foregroundStyle(detail ?? theme.onAccent)
                    .frame(width: mark, height: mark)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Draws one of a theme's decorations in a single colour, with an outline where the shape takes one.
struct DecorationView: View {
    let decoration: Decoration
    var fill: Color
    /// Colour of the picture inside a seal. Other decorations are one colour and ignore it.
    var detail: Color? = nil
    var stroke: Color? = nil
    var lineWidth: CGFloat = 2

    var body: some View {
        Group {
            switch decoration {
            case .bow:
                Bow(fill: fill, stroke: stroke, lineWidth: lineWidth)
            case .seal(let symbol):
                Seal(symbol: symbol, fill: fill, detail: detail, stroke: stroke, lineWidth: lineWidth)
            case .sparkle:
                Sparkle().aspectRatio(1, contentMode: .fit)
            case .symbol(let name):
                Image(systemName: name).resizable().scaledToFit()
            }
        }
        .foregroundStyle(fill)
        .accessibilityHidden(true)
    }
}

/// The screen or sheet title: display font on a ribbon with a notched tail, sitting on its slab.
struct RibbonTitle: View {
    let text: String
    var size: CGFloat = 28
    var relativeTo: Font.TextStyle = .largeTitle

    @Environment(\.theme) private var theme

    var body: some View {
        Text(text)
            .font(theme.display(size, relativeTo: relativeTo))
            .foregroundStyle(theme.onAccent)
            .padding(.leading, 18)
            .padding(.trailing, 34)
            .padding(.vertical, 8)
            .background {
                ZStack {
                    RibbonShape().fill(theme.base).offset(y: 4)
                    RibbonShape().fill(theme.accent)
                    RibbonShape().stroke(theme.outline, style: StrokeStyle(lineWidth: 3, lineJoin: .round))
                }
            }
            .accessibilityAddTraits(.isHeader)
    }
}

/// The face of a round button: a heavy symbol on a cream circle with an outline.
struct RoundGlyph: View {
    let systemName: String
    /// Defaults suit a button on the ground. On a card, pass colours that stand out from it.
    var fill: Color? = nil
    var outline: Color? = nil

    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .title3) private var size: CGFloat = 46

    var body: some View {
        Image(systemName: systemName)
            .font(theme.body(.title3, weight: .heavy))
            .foregroundStyle(theme.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(fill ?? theme.card))
            .overlay(Circle().strokeBorder(outline ?? theme.outline, lineWidth: 3))
    }
}

/// A row of round dots, like the tear line on a card.
struct DottedLine: View {
    @Environment(\.theme) private var theme

    var body: some View {
        HorizontalLine()
            .stroke(theme.ink.opacity(0.5), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [0.1, 8]))
            .frame(height: 3)
            .accessibilityHidden(true)
    }
}

private struct HorizontalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/// The theme's ground, pattern and all, filling whatever space it is given.
struct Ground: View {
    @Environment(\.theme) private var theme

    var body: some View {
        switch theme.pattern {
        case .gingham: Gingham()
        case .dots: DotGrid()
        }
    }
}

/// Small dots on the ground colour, like a dot-grid notebook page. Spaced to the gingham's square.
struct DotGrid: View {
    @Environment(\.theme) private var theme
    var spacing: CGFloat = 18

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(theme.ground))
            let r = spacing / 12
            var dots = Path()
            var y = spacing / 2
            while y < size.height {
                var x = spacing / 2
                while x < size.width {
                    dots.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                    x += spacing
                }
                y += spacing
            }
            context.fill(dots, with: .color(theme.check))
        }
        .accessibilityHidden(true)
    }
}

/// Gingham check that fills whatever space it is given.
struct Gingham: View {
    @Environment(\.theme) private var theme
    var square: CGFloat = 18

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(theme.ground))
            var x: CGFloat = 0
            while x < size.width {
                context.fill(Path(CGRect(x: x, y: 0, width: square, height: size.height)), with: .color(theme.check))
                x += square * 2
            }
            var y: CGFloat = 0
            while y < size.height {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: square)), with: .color(theme.check))
                y += square * 2
            }
        }
        .accessibilityHidden(true)
    }
}

/// Diagonal candy stripes.
struct CandyStripes: View {
    var a: Color
    var b: Color
    var band: CGFloat = 8

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(a))
            var x = -size.height
            while x < size.width {
                var stripe = Path()
                stripe.move(to: CGPoint(x: x, y: size.height))
                stripe.addLine(to: CGPoint(x: x + band, y: size.height))
                stripe.addLine(to: CGPoint(x: x + band + size.height, y: 0))
                stripe.addLine(to: CGPoint(x: x + size.height, y: 0))
                stripe.closeSubpath()
                context.fill(stripe, with: .color(b))
                x += band * 2
            }
        }
    }
}
