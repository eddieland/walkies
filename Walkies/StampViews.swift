import SwiftUI

// The progress bar and the stamps of the stamp card, shared by the phone's Today screen and the watch.

struct CandyBar: View {
    let progress: Double
    let met: Bool
    /// The bar's height. The star scales with it.
    var height: CGFloat = 16

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The star's own bounce is the look's choice, and Reduce Motion turns it off in any look.
        let bounces = theme.starBounces && !reduceMotion
        GeometryReader { geo in
            let width = geo.size.width
            let filled = width * progress
            ZStack(alignment: .leading) {
                Capsule().fill(theme.track)
                CandyStripes(a: theme.accent, b: theme.stripe)
                    .mask(alignment: .leading) { Rectangle().frame(width: filled) }
                    .clipShape(Capsule())
                Capsule().strokeBorder(theme.ink, lineWidth: 2)
                Image(systemName: "star.fill")
                    .font(.system(size: height * 1.75))
                    .foregroundStyle(theme.gold)
                    .overlay {
                        Image(systemName: "star")
                            .font(.system(size: height * 1.75, weight: .semibold))
                            .foregroundStyle(theme.ink)
                    }
                    .symbolEffect(.bounce, value: bounces ? met : false)
                    .position(x: min(max(filled, height * 0.75), width - height * 0.75), y: geo.size.height / 2)
            }

        }
        .frame(height: height)
    }
}

struct StampView: View {
    let slot: StampSlot
    /// The watch's smaller stamp: a smaller label, closer to the face.
    var compact = false
    /// False leaves the minutes off, for the smallest watches. VoiceOver still reads them.
    var showsLabel = true

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var colour: Color {
        [theme.accent, theme.accentAlt, theme.ink][slot.id % 3]
    }

    private var tilt: Double {
        [-8.0, 6, -4, 9][slot.id % 4]
    }

    var body: some View {
        VStack(spacing: compact ? 2 : 6) {
            face
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: compact ? (showsLabel ? 28 : 20) : nil)
            if showsLabel {
                Text(label)
                    .font(theme.body(compact ? .caption2 : .caption, weight: .heavy))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(compact ? 0.7 : 0.8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var face: some View {
        switch slot.state {
        case .stamped(_, let full):
            ZStack {
                if full {
                    ScallopedCircle().fill(theme.track.opacity(0.7))
                    ScallopedCircle().stroke(colour, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                } else {
                    ScallopedCircle()
                        .stroke(colour, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round, dash: [7, 6]))
                }
                motif(colour).scaleEffect(full ? 0.42 : 0.28)
            }
            .rotationEffect(.degrees(tilt))
            .transition(reduceMotion ? .opacity : .scale(scale: 1.8).combined(with: .opacity))
        case .walking:
            ZStack {
                ScallopedCircle().fill(theme.paper)
                ScallopedCircle().stroke(theme.ink, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                Image(systemName: "figure.walk")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(theme.accent)
                    .symbolEffect(.pulse, isActive: !reduceMotion)
                    .scaleEffect(0.42)
            }
        case .next:
            ZStack {
                ScallopedCircle().fill(theme.paper)
                ScallopedCircle().stroke(theme.ink, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                motif(theme.ink).opacity(0.28).scaleEffect(0.42)
            }
        case .empty:
            ZStack {
                ScallopedCircle()
                    .stroke(theme.ink.opacity(0.3), style: StrokeStyle(lineWidth: 2, lineJoin: .round, dash: [4, 5]))
                motif(theme.ink).opacity(0.12).scaleEffect(0.42)
            }
        }
    }

    /// The picture inside the stamp. Each slot takes the theme's next one.
    @ViewBuilder
    private func motif(_ colour: Color) -> some View {
        if !theme.motifs.isEmpty {
            DecorationView(decoration: theme.motifs[slot.id % theme.motifs.count], fill: colour)
                .compositingGroup()
        }
    }

    private var label: String {
        switch slot.state {
        case .stamped(let minutes, _): "\(minutes) min"
        case .walking: "now"
        case .next: "next"
        case .empty: " "
        }
    }

    private var accessibilityText: String {
        // A stamp is a planned walk's worth of minutes, which can come from several walks.
        let walk = "Stamp \(slot.id + 1)"
        switch slot.state {
        case .stamped(let minutes, let full):
            let from = slot.bouts.count == 1
                ? " from the walk at " + slot.bouts[0].start.formatted(date: .omitted, time: .shortened)
                : slot.bouts.count > 1 ? " from \(slot.bouts.count) walks" : ""
            return full ? "\(walk), \(minutes) minutes\(from), stamped"
                : "\(walk), \(minutes) of \(slot.length) minutes\(from), not full yet"
        case .walking: return "\(walk), in progress"
        case .next: return "\(walk), up next"
        case .empty: return "\(walk), not started"
        }
    }
}
