import SwiftUI
import WatchKit

/// The watch's one screen: today's stamp card and the Start / Stop button, or the morning
/// question when the phone is asking it. Everything shown comes from the phone's snapshot.
struct WatchTodayView: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.theme) private var theme

    /// True while Stop is asking what to do with a timer that looks forgotten.
    @State private var reviewing = false
    /// The timer and its whole minutes when Stop was tapped, kept so the dialog's words don't change under it.
    @State private var reviewedStart: Date?
    @State private var reviewedMinutes = 0

    /// Watches shorter than this draw a tighter card with no minutes under the stamps, so Start and
    /// Stop stay in view. The numeral above them still says the day's minutes.
    private static let roomy = WKInterfaceDevice.current().screenBounds.height >= 240
    private static let buttonHeight: CGFloat = roomy ? 42 : 38
    /// A whole minute in every time zone, so the idle card turns over with the clock.
    private static let minuteAnchor = Date(timeIntervalSinceReferenceDate: 0)

    var body: some View {
        NavigationStack {
            // Minutes on the card move once a minute, on the running timer's own minutes so they turn
            // with the Stop button's clock (which ticks by itself); with no timer, on the clock's.
            TimelineView(.periodic(from: model.shown?.activeBoutStart ?? Self.minuteAnchor, by: 60)) { context in
                content(now: context.date)
                    .toolbar {
                        // Beside the clock, where it takes no room from the card.
                        ToolbarItem(placement: .topBarLeading) { heading(now: context.date) }
                    }
            }
            .containerBackground(for: .navigation) { Ground() }
        }
        .confirmationDialog(reviewTitle, isPresented: $reviewing, titleVisibility: .visible) {
            Button(reviewedMinutes == 1 ? "Keep 1 min" : "Keep \(reviewedMinutes) min") {
                model.send(.keep, timerStart: reviewedStart)
            }
            Button("Discard walk", role: .destructive) {
                model.send(.discard, timerStart: reviewedStart)
            }
            Button("Keep walking", role: .cancel) {}
        } message: {
            Text("The timer has run for \(Self.spokenLength(minutes: reviewedMinutes)). Was it all one walk? To change the length, use your iPhone.")
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Self.roomy ? 8 : 6) {
                if let shown = model.shown {
                    if !shown.isCurrent(now: now) {
                        message("Today's card isn't here yet. Open Walkies on your iPhone.")
                        if shown.activeBoutStart != nil { walkButton(shown) }
                    } else if let today = shown.today {
                        card(today, shown: shown, now: now)
                        walkButton(shown)
                    } else if let checkIn = shown.checkIn {
                        CheckInView(checkIn: checkIn)
                    } else {
                        message("Open Walkies on your iPhone to start today's card.")
                    }
                    if shown.isCurrent(now: now), shown.today != nil { footer(shown) }
                } else {
                    message("Open Walkies on your iPhone to start.")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Beside the clock: that the watch is waiting for the phone, the plan pill's words on a card,
    /// or "Check-in" over the question.
    @ViewBuilder
    private func heading(now: Date) -> some View {
        if model.waitingForPhone {
            // Short, so the clock keeps its place beside it.
            pill("Waiting", symbol: "iphone")
                .accessibilityLabel("Waiting for your iPhone")
        } else if let shown = model.shown, shown.isCurrent(now: now) {
            if let today = shown.today {
                pill(shown.dayLabel ?? today.dayLabel)
            } else if shown.checkIn != nil {
                // A pill, not the ribbon: the ribbon is too wide to leave the clock its place.
                pill("Check-in")
            }
        }
    }

    // MARK: - Pieces

    private func pill(_ text: String, symbol: String? = nil) -> some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
            Text(text)
        }
            .font(theme.body(.footnote, weight: .bold))
            .foregroundStyle(theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(Capsule().fill(theme.card))
            .overlay(Capsule().strokeBorder(theme.outline, lineWidth: 2))
    }

    private func card(_ today: DayRecord, shown: WatchSnapshot, now: Date) -> some View {
        let minutes = shown.minutes(now: now)
        let target = today.plan.totalMinutes
        let progress = target > 0 ? min(minutes / Double(target), 1) : 0
        let walking = shown.activeBoutStart != nil
        let slots = StampCard.slots(for: today.plan, bouts: today.bouts, walking: walking, targetMet: today.targetMet)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6),
                            count: min(max(slots.count, today.plan.bouts, 3), 4))
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(Int(minutes))")
                    .font(theme.display(Self.roomy ? 26 : 22, relativeTo: .title2))
                    .foregroundStyle(theme.ink)
                    .monospacedDigit()
                    .lineLimit(1)
                Text("of \(target) min")
                    .font(theme.body(.footnote, weight: .bold))
                    .foregroundStyle(theme.accentAlt)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .accessibilityElement(children: .combine)
            CandyBar(progress: progress, met: progress >= Progression.targetTolerance, height: Self.roomy ? 10 : 8)
                .padding(.top, Self.roomy ? 4 : 3)
                .accessibilityHidden(true)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(slots) { StampView(slot: $0, compact: true, showsLabel: Self.roomy) }
            }
            .padding(.top, Self.roomy ? 6 : 4)
        }
        .padding(.horizontal, 10)
        .padding(.top, Self.roomy ? 14 : 10)
        .padding(.bottom, today.targetMet ? (Self.roomy ? 14 : 10) : (Self.roomy ? 8 : 6))
        .background {
            ZStack {
                ScallopTopCard(scallopWidth: 14, corner: 16).fill(theme.base).offset(y: 3)
                ScallopTopCard(scallopWidth: 14, corner: 16).fill(theme.card)
                ScallopTopCard(scallopWidth: 14, corner: 16)
                    .stroke(theme.outline, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            }
        }
        .overlay(alignment: .top) {
            if let emblem = theme.cardEmblem {
                DecorationView(decoration: emblem, fill: today.targetMet ? theme.gold : theme.accent,
                               detail: today.targetMet ? theme.ink : theme.card,
                               stroke: theme.outline, lineWidth: 1.5)
                    .frame(width: 30, height: 21)
                    .offset(y: Self.roomy ? -8 : -7)
            }
        }
        .overlay(alignment: .bottom) {
            // A sticker over the card's bottom edge, so a full card grows by only half of it.
            if today.targetMet {
                Text("Card complete!")
                    .font(theme.display(12, relativeTo: .footnote))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(theme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(theme.gold))
                    .overlay(Capsule().strokeBorder(theme.ink, lineWidth: 2))
                    .rotationEffect(.degrees(-3))
                    .offset(y: Self.roomy ? 12 : 9)
            }
        }
        .padding(.top, Self.roomy ? 6 : 4)
        .padding(.bottom, today.targetMet ? (Self.roomy ? 12 : 9) : 0)
    }

    @ViewBuilder
    private func walkButton(_ shown: WatchSnapshot) -> some View {
        if let start = shown.activeBoutStart {
            Button {
                stop(shown, start: start)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "stop.fill")
                        .accessibilityHidden(true)
                    Text("Stop")
                    Text(timerInterval: start...Date.distantFuture, countsDown: false)
                        .monospacedDigit()
                }
            }
            .buttonStyle(WatchStickerStyle(fill: theme.accent, label: theme.onAccent, height: Self.buttonHeight))
            .accessibilityLabel("Stop walk")
        } else {
            Button {
                model.send(.start)
            } label: {
                HStack(spacing: 6) {
                    if let emblem = theme.buttonEmblem {
                        DecorationView(decoration: emblem, fill: theme.buttonMotif)
                            .frame(width: 20, height: 14)
                    }
                    Text("Start walk")
                }
            }
            .buttonStyle(WatchStickerStyle(fill: theme.buttonFill, label: theme.buttonLabel, height: Self.buttonHeight))
        }
    }

    /// As on the phone: a timer that looks forgotten asks first; anything else stops at once.
    private func stop(_ shown: WatchSnapshot, start: Date) {
        let now = Date.now
        guard shown.stopNeedsReview(now: now) else {
            model.send(.stop, timerStart: start, now: now)
            return
        }
        reviewedStart = start
        reviewedMinutes = Int(now.timeIntervalSince(start) / 60)
        reviewing = true
    }

    private var reviewTitle: String {
        Double(reviewedMinutes) > Progression.timerReviewFloorMinutes ? "That's a long walk" : "This walk started yesterday"
    }

    private static func spokenLength(minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }

    private func footer(_ shown: WatchSnapshot) -> some View {
        HStack(spacing: 10) {
            Label("Level \(shown.level)", systemImage: "star.fill")
            Label(shown.streak == 1 ? "1 day" : "\(shown.streak) days", systemImage: theme.streakSymbol)
                .accessibilityLabel("\(shown.streak)-day streak")
        }
        .font(theme.body(.caption2, weight: .bold))
        .foregroundStyle(theme.onGround)
        .labelStyle(TintedIconLabelStyle())
        .frame(maxWidth: .infinity)
    }

    private func message(_ text: String) -> some View {
        VStack(spacing: 8) {
            ZStack {
                ScallopedCircle(bumps: 12).fill(theme.paper)
                ScallopedCircle(bumps: 12).stroke(theme.outline, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                if let motif = theme.motifs.first {
                    DecorationView(decoration: motif, fill: theme.accent).scaleEffect(0.5)
                }
            }
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)
            Text(text)
                .font(theme.body(.footnote, weight: .bold))
                .foregroundStyle(theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18).fill(theme.card))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(theme.outline, lineWidth: 2))
    }
}

/// The morning question, as the phone asks it, with its two answers.
private struct CheckInView: View {
    let checkIn: WatchSnapshot.CheckIn

    @Environment(WatchModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Any ache in your shins or feet that's still there this morning?")
                    .font(theme.body(.footnote, weight: .bold))
                    .foregroundStyle(theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Tired muscles don't count.")
                    .font(theme.body(.caption2, weight: .bold))
                    .foregroundStyle(theme.accentAlt)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 16).fill(theme.card))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(theme.outline, lineWidth: 2))
            Button("Feeling fine") { model.send(.checkIn(sore: false)) }
                .buttonStyle(WatchAnswerStyle(filled: true))
            Button("Still sore") { model.send(.checkIn(sore: true)) }
                .buttonStyle(WatchAnswerStyle(filled: false))
            if let day = checkIn.latestPlanDay {
                Text(checkIn.canChangeTarget
                     ? "If you're still sore, today repeats Day \(day)."
                     : "Today's target is the same either way.")
                    .font(theme.body(.caption2))
                    .foregroundStyle(theme.onGround)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - Styles

/// The phone's sticker button, sized for the watch: a capsule on a solid slab that presses down.
private struct WatchStickerStyle: ButtonStyle {
    let fill: Color
    let label: Color
    var height: CGFloat = 42

    @Environment(\.theme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .font(theme.display(16, relativeTo: .headline))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(label)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: height)
            .background {
                ZStack {
                    Capsule().fill(theme.base).offset(y: pressed ? 0 : 3)
                    Capsule().fill(fill)
                    Capsule().strokeBorder(theme.card, lineWidth: 2)
                }
            }
            .offset(y: pressed ? 3 : 0)
            .padding(.bottom, 3)
            .contentShape(Capsule())
    }
}

/// The check-in answers: filled in ink for the first, outlined for the second, as on the phone's sheet.
private struct WatchAnswerStyle: ButtonStyle {
    let filled: Bool

    @Environment(\.theme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(theme.body(.body, weight: .heavy))
            .foregroundStyle(filled ? theme.card : theme.ink)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(Capsule().fill(filled ? theme.ink : theme.card))
            .overlay(Capsule().strokeBorder(filled ? theme.card : theme.ink, lineWidth: 2))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Capsule())
    }
}

/// A label whose icon takes the theme's accent, like the tiles on the phone.
private struct TintedIconLabelStyle: LabelStyle {
    @Environment(\.theme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon.foregroundStyle(theme.gold)
            configuration.title
        }
    }
}
