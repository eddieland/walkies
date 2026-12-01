import SwiftUI

// MARK: - Morning check-in

struct CheckInSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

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
                Button("Feeling fine") { store.checkIn(sore: false) }
                    .buttonStyle(CardButtonStyle())
                    .padding(.top, 20)
                Button("Still sore") { store.checkIn(sore: true) }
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

// MARK: - Shared pieces

/// What both sheets share: the theme's ground behind, a ribbon title with something in the far corner, then the content.
/// It scrolls, so nothing is cut off at large text sizes.
private struct SheetScaffold<Corner: View, Content: View>: View {
    let title: String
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
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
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
