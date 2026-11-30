import SwiftUI

/// A circle with a ring of round bumps, like the edge of a rubber stamp.
struct ScallopedCircle: Shape {
    var bumps = 16

    func path(in rect: CGRect) -> Path {
        let n = max(bumps, 6)
        let outer = min(rect.width, rect.height) / 2
        let s = sin(Double.pi / Double(n))
        let ring = outer / (1 + s)
        let bump = ring * s
        var path = Path()
        for i in 0..<n {
            let angle = 2 * Double.pi * Double(i) / Double(n)
            let center = CGPoint(x: rect.midX + ring * cos(angle), y: rect.midY + ring * sin(angle))
            path.addArc(center: center, radius: bump,
                        startAngle: .radians(angle - .pi / 2),
                        endAngle: .radians(angle + .pi / 2),
                        clockwise: false)
        }
        path.closeSubpath()
        return path
    }
}

/// A card whose top edge is a row of scallops. One path, so the outline is one even line.
struct ScallopTopCard: Shape {
    var scallopWidth: CGFloat = 24
    var corner: CGFloat = 28

    /// Height of the scalloped band, for callers that need to pad content below it.
    static func scallopHeight(forWidth width: CGFloat, scallopWidth: CGFloat = 24) -> CGFloat {
        let n = max(Int((width / scallopWidth).rounded()), 1)
        return width / CGFloat(n) / 2
    }

    func path(in rect: CGRect) -> Path {
        let n = max(Int((rect.width / scallopWidth).rounded()), 1)
        let r = rect.width / CGFloat(n) / 2
        let top = rect.minY + r
        let corner = min(corner, rect.height / 2, rect.width / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: top))
        for i in 0..<n {
            let cx = rect.minX + r * CGFloat(2 * i + 1)
            path.addArc(center: CGPoint(x: cx, y: top), radius: r,
                        startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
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
