import SwiftUI

// MARK: - Morning check-in

struct CheckInSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Called after either answer is saved.
    var onAnswer: () -> Void = {}

    var body: some View {
        SheetScaffold(title: "Morning check-in") {
            if !typeSize.isAccessibilitySize { stamp }
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                Text("Any ache in your shins or feet that's still there this morning?")
                    .font(theme.body(.title3, weight: .bold))
                    .foregroundStyle(theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Tired muscles don't count.")
                    .font(theme.body(.subheadline, weight: .bold))
                    .foregroundStyle(theme.accentAlt)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                Button("Feeling fine") { store.checkIn(sore: false); onAnswer() }
                    .buttonStyle(CardButtonStyle())
                    .padding(.top, 20)
                Button("Still sore") { store.checkIn(sore: true); onAnswer() }
                    .buttonStyle(CardButtonStyle(filled: false))
                    .padding(.top, 10)
                if let day = store.latestRecord?.planDay {
                    // At the cap the answer can't change the target, so the line doesn't say it will.
                    Text(store.checkInCanChangeTarget
                         ? "If you're still sore, today repeats Day \(day)."
                         : "Today's target is the same either way.")
                        .font(theme.body(.footnote))
                        .foregroundStyle(theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                        .padding(.top, 10)
                }
            }
            .sheetCard()
        }
    }

    /// An open stamp slot: today's card is waiting for its first stamp.
    private var stamp: some View {
        ZStack {
            ScallopedCircle(bumps: 12).fill(theme.paper)
            ScallopedCircle(bumps: 12).stroke(theme.outline, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
            if let motif = theme.motifs.first {
                DecorationView(decoration: motif, fill: theme.accent).scaleEffect(0.5)
            }
        }
        .frame(width: 46, height: 46)
        .accessibilityHidden(true)
    }
}

// MARK: - Log a walk

struct LogBoutSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    /// Set when adjusting a walk Health spotted, to start from its length and time.
    var suggestion: WalkSuggestion?
    /// Set when a running timer looks forgotten: the sheet then asks how long the walk really was,
    /// and saving stops the timer with that length.
    var timerStart: Date?

    static let longestLoggedWalk = 240

    @State private var minutes = 20
    @State private var endedAt = DemoMode.scenario == "log-yesterday" ? Date.now.addingTimeInterval(-24 * 3600) : Date.now
    @State private var openedAt = Date.now

    /// A timer can't be credited with more than it ran.
    private var maxMinutes: Int {
        guard let timerStart else { return Self.longestLoggedWalk }
        return max(1, Int(openedAt.timeIntervalSince(timerStart) / 60))
    }

    var body: some View {
        SheetScaffold(title: timerStart == nil ? "Log a walk" : "How long?") {
            Button { dismiss() } label: { RoundGlyph(systemName: "xmark") }
                .accessibilityLabel(timerStart == nil ? "Cancel" : "Cancel and keep the timer running")
        } content: {
            VStack(alignment: .leading, spacing: 16) {
                if let timerStart {
                    Text("The timer has run for \(elapsed(since: timerStart)). How long was the walk?")
                        .font(theme.body(.body, weight: .bold))
                        .foregroundStyle(theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                MinutesStepper(minutes: $minutes, range: 1...maxMinutes)
                if timerStart == nil {
                    DottedLine().padding(.horizontal, -18)
                    endedAtRow
                }
            }
            .sheetCard()

            Button(mainAction, action: save)
                .buttonStyle(StickerButtonStyle(fill: theme.buttonFill, label: theme.buttonLabel))
                .padding(.top, 4)
            if timerStart != nil {
                Button {
                    store.discardBout()
                    dismiss()
                } label: {
                    // The frame is on the label so the whole row takes the tap, not just the words.
                    Text("Discard walk")
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .font(theme.body(.body, weight: .heavy))
                .foregroundStyle(theme.onGround)
            }
        }
        .onAppear(perform: prepare)
    }

    /// The main button says where the walk will go, since yesterday's card is not on screen.
    private var mainAction: String {
        guard timerStart == nil else { return "Save walk" }
        return store.logsToYesterday(endingAt: endedAt, minutes: minutes) ? "Add to yesterday" : "Add walk"
    }

    /// One row when it fits. At larger text the label goes above, and at the largest the day and
    /// the time each get their own line, all starting at the card's left edge.
    private var endedAtRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { endedAtLabel; Spacer(minLength: 8); dayPicker; timePicker }
            VStack(alignment: .leading, spacing: 8) {
                endedAtLabel
                HStack(spacing: 8) { dayPicker; timePicker }
            }
            VStack(alignment: .leading, spacing: 8) { endedAtLabel; dayPicker; timePicker }
        }
    }

    private var endedAtLabel: some View {
        Text("Ended at")
            .font(theme.body(.body, weight: .bold))
            .foregroundStyle(theme.ink)
            .accessibilityHidden(true)
    }

    private var dayPicker: some View { endedAtPicker("Day the walk ended", .date) }
    private var timePicker: some View { endedAtPicker("Time the walk ended", .hourAndMinute) }

    /// The day and the time are two controls on the same value, so they can be laid out apart.
    private func endedAtPicker(_ label: String, _ components: DatePickerComponents) -> some View {
        DatePicker(label, selection: $endedAt, in: store.loggableRange(), displayedComponents: components)
            .labelsHidden()
            // The card stays light in Dark Mode, so the control on it has to stay light too.
            .environment(\.colorScheme, .light)
    }

    private func elapsed(since start: Date) -> String {
        Duration.seconds(max(60, openedAt.timeIntervalSince(start)))
            .formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    private func prepare() {
        openedAt = .now
        if let timerStart {
            minutes = min(store.plannedBoutMinutes(on: timerStart), maxMinutes)
        } else if let suggestion {
            minutes = min(max(suggestion.minutes, 1), maxMinutes)
            let range = store.loggableRange(now: openedAt)
            endedAt = min(max(suggestion.interval.end, range.lowerBound), range.upperBound)
        } else {
            minutes = min(store.plannedBoutMinutes(on: openedAt), maxMinutes)
        }
    }

    private func save() {
        if timerStart != nil {
            store.stopBout(creditingMinutes: minutes)
        } else {
            store.logBout(minutes: minutes, endingAt: store.loggableEnd(endedAt, minutes: minutes))
            if let suggestion { store.markAnswered(suggestion) }
        }
        dismiss()
    }
}

/// A large minutes numeral between a round minus and a round plus. One tap is one minute; holding repeats.
struct MinutesStepper: View {
    @Binding var minutes: Int
    let range: ClosedRange<Int>

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            stepButton("minus", enabled: minutes > range.lowerBound) { step(-1) }
            VStack(spacing: 0) {
                Text("\(minutes)")
                    .font(theme.display(64, relativeTo: .largeTitle))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
                    .animation(theme.motion(reduced: true), value: minutes)
                    .foregroundStyle(theme.ink)
                Text(minutes == 1 ? "minute" : "minutes")
                    .font(theme.body(.callout, weight: .bold))
                    .foregroundStyle(theme.accentAlt)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            stepButton("plus", enabled: minutes < range.upperBound) { step(1) }
        }
        // Already large. Past this size the round buttons squeeze the numeral and break "minutes" in two.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .sensoryFeedback(.selection, trigger: minutes)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Length of the walk")
        .accessibilityValue(minutes == 1 ? "1 minute" : "\(minutes) minutes")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(1)
            case .decrement: step(-1)
            @unknown default: break
            }
        }
    }

    private func step(_ change: Int) {
        minutes = min(max(minutes + change, range.lowerBound), range.upperBound)
    }

    private func stepButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            RoundGlyph(systemName: symbol, fill: theme.track, outline: theme.ink)
        }
        .buttonRepeatBehavior(.enabled)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
    }
}

// MARK: - How it works

/// The rules in plain words, for someone who will never read the code. The numbers come from the
/// rules themselves, so the sheet can't fall out of step with them.
enum HowItWorks {
    struct Line: Identifiable, Equatable {
        let title: String
        let text: String
        var id: String { title }
    }

    static var lines: [Line] {
        let percent = Int((Progression.targetTolerance * 100).rounded())
        return [
            Line(title: "Stamps",
                 text: "Every minute counts, in as many walks as you like: short walks add up to a stamp, and a long one can fill two. A stamp is full at \(percent)% of its minutes, and the card is complete at \(percent)% of the day's."),
            Line(title: "Mornings",
                 text: "One question each morning. Feeling fine after a complete card moves you up a day. Still sore, an unfinished card or a skipped day repeats it."),
            Line(title: "Fixing a walk",
                 text: "Tap a stamp to delete a walk in it. Hold Stop to discard the walk you're timing. The + button adds one you didn't time."),
            Line(title: "XP and levels",
                 text: "\(Progression.xpPerMinute) XP for each minute walked, \(Progression.fullBoutBonus) more for each full stamp and \(Progression.dailyTargetBonus) for a complete card. Every \(Progression.xpPerLevel) XP is a new level."),
            Line(title: "Streak",
                 text: "Days in a row with a complete card. An unfinished today doesn't break it."),
            Line(title: "Day reminders",
                 text: "On a day you haven't opened Walkies yet, a note at 8 with the day's walks. A nudge at 1 if the card isn't full, and a heads-up before it gets too late to finish. They need notifications allowed for Walkies in Settings."),
            Line(title: "Changing things",
                 text: "Tap the plan line under the Today title to change this morning's answer, set a daily limit or change your day reminders."),
        ]
    }

    /// XP earned since the last level, out of what a level takes.
    static func xpIntoLevel(totalXP: Int) -> Int { max(0, totalXP) % Progression.xpPerLevel }

    /// "240 of 500 XP toward Level 4"
    static func xpLine(totalXP: Int) -> String {
        let next = Progression.level(forXP: max(0, totalXP)) + 1
        return "\(xpIntoLevel(totalXP: totalXP)) of \(Progression.xpPerLevel) XP toward Level \(next)"
    }
}

struct HowItWorksSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        SheetScaffold(title: "How it works", tall: true) {
            Button { dismiss() } label: { RoundGlyph(systemName: "xmark") }
                .accessibilityLabel("Close")
        } content: {
            VStack(alignment: .leading, spacing: 16) {
                level
                ForEach(Array(HowItWorks.lines.enumerated()), id: \.element.id) { index, line in
                    DottedLine().padding(.horizontal, -18)
                    row(line, motif: theme.motifs.isEmpty ? nil : theme.motifs[index % theme.motifs.count])
                }
            }
            .sheetCard()
        }
    }

    /// Where she stands now: the level, the bar from the Level tile, and the figure the tile has no room for.
    private var level: some View {
        let xp = store.totalXP
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                if !typeSize.isAccessibilitySize {
                    ZStack {
                        ScallopedCircle(bumps: 12).fill(theme.gold)
                        ScallopedCircle(bumps: 12).stroke(theme.ink, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                        Image(systemName: "star.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(theme.ink)
                    }
                    .frame(width: 46, height: 46)
                }
                Text("Level \(store.level)")
                    .font(theme.display(26, relativeTo: .title))
                    .foregroundStyle(theme.ink)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.track)
                    Capsule().fill(theme.accent)
                        .frame(width: max(geo.size.width * Double(HowItWorks.xpIntoLevel(totalXP: xp))
                                          / Double(Progression.xpPerLevel), geo.size.height))
                    Capsule().strokeBorder(theme.ink, lineWidth: 2)
                }
            }
            .frame(height: 14)
            Text(HowItWorks.xpLine(totalXP: xp))
                .font(theme.body(.subheadline, weight: .bold))
                .foregroundStyle(theme.accentAlt)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Level \(store.level)")
        .accessibilityValue(HowItWorks.xpLine(totalXP: xp))
    }

    private func row(_ line: HowItWorks.Line, motif: Decoration?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            // The stamp pictures, in the order the card uses them. Large text needs the width more.
            if let motif, !typeSize.isAccessibilitySize {
                DecorationView(decoration: motif, fill: theme.accent)
                    .frame(width: 20, height: 20)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(line.title)
                    .font(theme.body(.body, weight: .heavy))
                    .accessibilityAddTraits(.isHeader)
                Text(line.text)
                    .font(theme.body(.subheadline, weight: .medium))
            }
            .foregroundStyle(theme.ink)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Your walking

/// What the walking has added up to: the minutes, Health's steps before Walkies beside the days
/// since, and her own figures, each with what that amount is linked to. Reading only. The words and figures come from
/// `WalkingGains`, and the steps are read again each time the sheet opens and never saved.
struct WalkingGainsSheet: View {
    @Environment(Store.self) private var store
    @Environment(Health.self) private var health
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var openedAt = Date.now

    private var summary: WalkingGains.Summary {
        WalkingGains.summary(.init(days: store.state.days, dailySteps: health.dailySteps,
                                   now: openedAt, calendar: .current))
    }

    var body: some View {
        let summary = summary
        SheetScaffold(title: "Your walking", tall: true) {
            Button { dismiss() } label: { RoundGlyph(systemName: "xmark") }
                .accessibilityLabel("Close")
        } content: {
            VStack(alignment: .leading, spacing: 16) {
                total(summary)
                DottedLine().padding(.horizontal, -18)
                steps(summary)
                if !summary.benefits.isEmpty {
                    DottedLine().padding(.horizontal, -18)
                    heading(WalkingGains.rowsHeading)
                    ForEach(Array(summary.benefits.enumerated()), id: \.element.id) { index, benefit in
                        row(benefit, motif: theme.motifs.isEmpty ? nil : theme.motifs[index % theme.motifs.count])
                    }
                    DottedLine().padding(.horizontal, -18)
                    quiet(WalkingGains.closingLine)
                }
            }
            .sheetCard()
        }
        .task { await health.readDailySteps(from: summary.start ?? openedAt) }
    }

    /// The minutes are the headline: they are the count Walkies trusts.
    private func total(_ summary: WalkingGains.Summary) -> some View {
        let minutes = summary.totalMinutes
        let line = WalkingGains.totalLine(summary, now: openedAt, calendar: .current)
        let week = WalkingGains.weekLine(summary)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                if !typeSize.isAccessibilitySize {
                    ZStack {
                        ScallopedCircle(bumps: 12).fill(theme.gold)
                        ScallopedCircle(bumps: 12).stroke(theme.ink, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                        Image(systemName: "shoeprints.fill")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(theme.ink)
                    }
                    .frame(width: 46, height: 46)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { numeral(minutes); unit(minutes) }
                    VStack(alignment: .leading, spacing: 0) { numeral(minutes); unit(minutes) }
                }
            }
            ForEach([line] + (week.map { [$0] } ?? []), id: \.self) { text in
                Text(text)
                    .font(theme.body(.subheadline, weight: .bold))
                    .foregroundStyle(theme.accentAlt)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(WalkingGains.minutes(minutes)) walked with Walkies")
        .accessibilityValue([line, week].compactMap { $0 }.joined(separator: " "))
    }

    private func numeral(_ minutes: Int) -> some View {
        Text(WalkingGains.number(minutes))
            .font(theme.display(40, relativeTo: .largeTitle))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(theme.ink)
    }

    private func unit(_ minutes: Int) -> some View {
        Text(minutes == 1 ? "minute" : "minutes")
            .font(theme.body(.title3, weight: .heavy))
            .foregroundStyle(theme.ink)
            .lineLimit(1)
    }

    private func steps(_ summary: WalkingGains.Summary) -> some View {
        let bars = WalkingGains.bars(summary)
        let most = bars.map(\.steps).max() ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            heading("Steps a day")
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(bars.enumerated()), id: \.element.id) { index, bar in
                    stepsBar(bar, of: most, fill: index == 0 && bar.label == WalkingGains.beforeLabel
                             ? theme.accentAlt : theme.accent)
                }
                if summary.steps == .loading {
                    quiet(WalkingGains.stepsLine(summary), style: .subheadline)
                } else {
                    Text(WalkingGains.stepsLine(summary))
                        .font(theme.body(.subheadline, weight: .bold))
                        .foregroundStyle(theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !bars.isEmpty { quiet(WalkingGains.stepsFootnote(summary)) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(WalkingGains.spokenSteps(summary))
        }
    }

    /// The label and its figure over a capsule, the same build as the level bar.
    private func stepsBar(_ bar: WalkingGains.Bar, of most: Int, fill: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            // Large text stacks every bar's figure under its label, so the bars read alike.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 0) { barLabel(bar); barFigure(bar) }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    barLabel(bar); Spacer(minLength: 8); barFigure(bar)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.track)
                    Capsule().fill(fill)
                        .frame(width: max(geo.size.width * Double(bar.steps) / Double(max(most, 1)), geo.size.height))
                    Capsule().strokeBorder(theme.ink, lineWidth: 2)
                }
            }
            .frame(height: 14)
        }
    }

    private func barLabel(_ bar: WalkingGains.Bar) -> some View {
        Text(bar.label)
            .font(theme.body(.subheadline, weight: .bold))
            .foregroundStyle(theme.ink)
    }

    private func barFigure(_ bar: WalkingGains.Bar) -> some View {
        Text(WalkingGains.number(bar.steps))
            .font(theme.body(.body, weight: .heavy))
            .monospacedDigit()
            .foregroundStyle(theme.ink)
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(theme.display(18, relativeTo: .title3))
            .foregroundStyle(theme.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    /// The smaller, quieter lines: where a figure comes from and what it does not promise.
    private func quiet(_ text: String, style: Font.TextStyle = .footnote) -> some View {
        Text(text)
            .font(theme.body(style, weight: .semibold))
            .foregroundStyle(theme.accentAlt)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ benefit: WalkingGains.Benefit, motif: Decoration?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if let motif, !typeSize.isAccessibilitySize {
                DecorationView(decoration: motif, fill: theme.accent)
                    .frame(width: 20, height: 20)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(benefit.figure)
                    .font(theme.body(.body, weight: .heavy))
                    .foregroundStyle(theme.ink)
                Text(benefit.text)
                    .font(theme.body(.subheadline, weight: .medium))
                    .foregroundStyle(theme.ink)
                Text(benefit.source)
                    .font(theme.body(.caption, weight: .semibold))
                    .foregroundStyle(theme.accentAlt)
                    .padding(.top, 1)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Shared pieces

/// What both sheets share: the theme's ground behind, a ribbon title with something in the far corner, then the content.
/// It scrolls, so nothing is cut off at large text sizes.
private struct SheetScaffold<Corner: View, Content: View>: View {
    let title: String
    /// A sheet with a page of reading opens at full height.
    var tall = false
    @ViewBuilder var corner: Corner
    @ViewBuilder var content: Content

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    RibbonTitle(text: title, size: 22, relativeTo: .title2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                    corner
                }
                // The ribbon and the close button are already large; past this they crowd out the content.
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                content
            }
            .padding(.horizontal, 16)
            .padding(.top, 30)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationBackground { Ground() }
        // Half height holds everything at ordinary text sizes. Large text opens at full height
        // so the question and both answers are on screen without scrolling.
        .presentationDetents(tall || typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private extension View {
    /// The cream card a sheet's content sits on: the same build as a tile, with no slab.
    func sheetCard() -> some View { modifier(SheetCard()) }
}

private struct SheetCard: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 22).fill(theme.card))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(theme.outline, lineWidth: 3))
    }
}

/// A full-width choice inside a card: filled for the usual answer, outlined for the other one.
struct CardButtonStyle: ButtonStyle {
    var filled = true

    @Environment(\.theme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(theme.body(.body, weight: .heavy))
            .foregroundStyle(filled ? theme.card : theme.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background { if filled { Capsule().fill(theme.ink) } }
            .overlay { if !filled { Capsule().strokeBorder(theme.ink, lineWidth: 2) } }
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
