import SwiftUI
import WidgetKit

// The watch-face complication's faces, one per accessory family. Compiled into the widget and,
// for the debug gallery (`-demo faces`), into the watch app. Colours come from the phone's look;
// a face that tints its complications keeps only the shapes, so every word stands without colour.

/// One complication, drawn for `family` from a glance.
struct ComplicationView: View {
    let glance: WatchGlance
    let family: WidgetFamily

    var body: some View {
        switch family {
        case .accessoryCircular: CircularFace(glance: glance)
        case .accessoryCorner: CornerFace(glance: glance)
        case .accessoryInline: InlineFace(glance: glance)
        default: RectangularFace(glance: glance)
        }
    }
}

extension WatchGlance {
    var theme: Theme { look.theme }
    /// The gauge's colour: the look's stripe, and gold once the card is full, like its "Card complete!" sticker.
    var tint: Color { done ? theme.gold : theme.stripe }

    /// The words when there is no card to show, short enough for one line.
    var waitingWords: String {
        switch state {
        case .checkIn: "Check in"
        case .noPhone, .notToday, .card: "Open on iPhone"
        }
    }
}

/// A ring filling towards the target, with the minutes walked in the middle, or the timer ticking while one runs.
private struct CircularFace: View {
    let glance: WatchGlance

    var body: some View {
        if glance.state != .card, glance.timerStart == nil {
            // No card yet, so no ring: what to do, on the face's own round backing.
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: glance.state == .checkIn ? "sun.max.fill" : "iphone")
                        .font(.title3)
                        .foregroundStyle(glance.tint)
                        .widgetAccentable()
                    Text(glance.state == .checkIn ? "Check in" : "Open")
                        .font(.system(size: 10, weight: .bold, design: glance.theme.bodyDesign))
                        .minimumScaleFactor(0.7)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(glance.spoken))
        } else {
            ring
        }
    }

    private var ring: some View {
        Gauge(value: glance.fraction) {
            Image(systemName: glance.done ? "checkmark" : "figure.walk")
        } currentValueLabel: {
            if let start = glance.timerStart {
                Text(start, style: .timer)
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
            } else {
                Text("\(glance.walkedMinutes)")
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
            }
        }
        .gaugeStyle(.accessoryCircular)
        .tint(glance.tint)
        .widgetAccentable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(glance.spoken))
    }
}

/// The plan pill's words, the minutes against the target, and a bar, or the running timer.
private struct RectangularFace: View {
    let glance: WatchGlance

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Image(systemName: glance.done ? "star.fill" : "figure.walk")
                Text(heading)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .font(.system(.headline, design: glance.theme.bodyDesign, weight: .bold))
            .foregroundStyle(glance.tint)
            .widgetAccentable()
            if glance.state == .card {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(glance.walkedMinutes)")
                        .font(glance.theme.display(20, relativeTo: .title3))
                        .monospacedDigit()
                    Text("of \(glance.targetMinutes) min")
                        .font(.system(.footnote, design: glance.theme.bodyDesign, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .foregroundStyle(glance.theme.onGround)
            } else {
                Text(glance.state == .checkIn ? "Tap to answer" : "Open Walkies on your iPhone")
                    .font(.system(.footnote, design: glance.theme.bodyDesign, weight: .semibold))
                    .foregroundStyle(glance.theme.onGround)
                    .lineLimit(glance.timerStart == nil ? 2 : 1)
                    .minimumScaleFactor(0.8)
            }
            if let start = glance.timerStart {
                HStack(spacing: 4) {
                    Text("Walking")
                    Text(start, style: .timer).monospacedDigit()
                }
                .font(.system(.footnote, design: glance.theme.bodyDesign, weight: .bold))
                .foregroundStyle(glance.tint)
                .widgetAccentable()
            } else if glance.state == .card {
                Gauge(value: glance.fraction) { EmptyView() }
                    .gaugeStyle(.accessoryLinearCapacity)
                    .tint(glance.tint)
                    .widgetAccentable()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(glance.spoken))
    }

    private var heading: String {
        guard glance.state == .card else { return glance.state == .checkIn ? "Morning check-in" : "Walkies" }
        return glance.done ? "Card complete!" : glance.dayLabel ?? "Walkies"
    }
}

/// One line along the top of a face.
private struct InlineFace: View {
    let glance: WatchGlance

    var body: some View {
        if let start = glance.timerStart {
            Text("\(Image(systemName: "figure.walk")) \(glance.state == .card ? "\(glance.walkedMinutes)/\(glance.targetMinutes) · " : "")\(start, style: .timer)")
        } else if glance.state == .card {
            Text(glance.done
                 ? "\(Image(systemName: "star.fill")) Card complete · \(glance.walkedMinutes) min"
                 : "\(Image(systemName: "figure.walk")) \(glance.walkedMinutes) of \(glance.targetMinutes) min")
        } else {
            Text("\(Image(systemName: "figure.walk")) \(glance.waitingWords)")
        }
    }
}

/// The minutes walked in the corner, with a curved gauge from 0 to the target beside them, or the
/// running timer along the curve.
private struct CornerFace: View {
    let glance: WatchGlance

    var body: some View {
        Group {
            if glance.state == .card {
                Text("\(glance.walkedMinutes)")
                    .font(.system(.title3, design: glance.theme.bodyDesign, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(glance.tint)
            } else {
                Image(systemName: glance.state == .checkIn ? "sun.max.fill" : "figure.walk")
                    .font(.title3)
                    .foregroundStyle(glance.tint)
            }
        }
        .widgetCurvesContent()
        .widgetAccentable()
        .widgetLabel {
            if let start = glance.timerStart {
                Text("Walking \(start, style: .timer)")
            } else if glance.state == .card {
                Gauge(value: glance.fraction) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                } minimumValueLabel: {
                    Text("0")
                } maximumValueLabel: {
                    Text("\(glance.targetMinutes)")
                }
                .tint(glance.tint)
            } else {
                Text(glance.waitingWords)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(glance.spoken))
    }
}

extension WatchGlance {
    /// What VoiceOver reads for any of the faces.
    var spoken: String {
        switch state {
        case .noPhone, .notToday:
            return timerStart != nil ? "Walkies: walk being timed. Open Walkies on your iPhone." : "Walkies: open Walkies on your iPhone."
        case .checkIn:
            return "Walkies: morning check-in."
        case .card:
            let words = "\(walkedMinutes) of \(targetMinutes) minutes walked"
            if done { return "Walkies: card complete, \(words)." }
            return "Walkies, \(dayLabel ?? "today"): \(words)\(timerStart != nil ? ", walk being timed" : "")."
        }
    }

    /// Seeded glances for the widget previews and the watch app's `-demo faces` gallery.
    static func samples(now: Date = .now, look: Look = .girlyPop) -> [(name: String, glance: WatchGlance)] {
        [
            ("mid", WatchGlance(state: .card, look: look, timerStart: nil, walkedMinutes: 52, targetMinutes: 90,
                                dayLabel: "Day 5 of 7")),
            ("walking", WatchGlance(state: .card, look: look, timerStart: now.addingTimeInterval(-12 * 60 - 7),
                                    walkedMinutes: 64, targetMinutes: 90, dayLabel: "Day 5 of 7")),
            ("done", WatchGlance(state: .card, look: look, timerStart: nil, walkedMinutes: 91, targetMinutes: 90,
                                 dayLabel: "Day 5 of 7", done: true)),
            ("checkin", WatchGlance(state: .checkIn, look: look, timerStart: nil)),
            ("none", WatchGlance(state: .noPhone, look: look, timerStart: nil)),
        ]
    }
}
