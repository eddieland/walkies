import SwiftUI

struct TodayView: View {
    @Environment(Store.self) private var store
    @Environment(Health.self) private var health
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ScaledMetric(relativeTo: .title3) private var plusSize: CGFloat = 46
    @ScaledMetric(relativeTo: .title2) private var bowWidth: CGFloat = 34

    private var motion: Animation { theme.motion(reduced: reduceMotion) }

    @State private var showingLog = false
    @State private var adjusting: WalkSuggestion?
    /// Refreshed when the app comes to the foreground, so the check-in appears on a new day.
    @State private var foregroundedAt = Date.now

    var body: some View {
        ZStack {
            Gingham().ignoresSafeArea()
            TimelineView(.periodic(from: .now, by: 1)) { context in
                content(now: context.date)
            }
        }
        .tint(theme.ink)
        .sheet(isPresented: $showingLog) { LogBoutSheet().tint(theme.ink) }
        .sheet(item: $adjusting) { LogBoutSheet(suggestion: $0).tint(theme.ink) }
        .sheet(isPresented: checkInBinding) {
            CheckInSheet().interactiveDismissDisabled().tint(theme.ink)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            foregroundedAt = .now
            guard DemoMode.scenario == nil else { return }
            store.startIfFirstLaunch()
            Task { await health.refresh() }
        }
    }

    private var checkInBinding: Binding<Bool> {
        Binding(get: { store.needsCheckIn(now: foregroundedAt) }, set: { _ in })
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        if let today = store.todayRecord(now: now) {
            let walking = store.state.activeBoutStart != nil
            let suggestion = WalkDetection.suggestions(
                walks: health.walksToday, claimed: store.claimedIntervals(now: now)).first
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    planSummary(today)
                        .padding(.top, 12)
                    StampCardView(
                        minutes: store.minutesToday(now: now),
                        target: today.plan.totalMinutes,
                        slots: StampCard.slots(for: today.plan, bouts: today.bouts, walking: walking),
                        onDelete: { id in withAnimation(motion) { store.deleteBout(id: id) } }
                    )
                    .padding(.top, 34)
                    walkButton(now: now)
                        .padding(.top, 24)
                    if let suggestion {
                        SuggestionCard(
                            suggestion: suggestion,
                            onAdd: { withAnimation(theme.spring) { store.accept(suggestion) } },
                            onAdjust: { adjusting = suggestion },
                            onDecline: { withAnimation(theme.spring) { store.markAnswered(suggestion) } }
                        )
                        .padding(.top, 20)
                        .transition(.opacity)
                    }
                    tiles(now: now)
                        .padding(.top, 20)
                    WeekStrip(days: week(endingAt: now))
                        .padding(.top, 14)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            .sensoryFeedback(.impact(weight: .medium), trigger: today.bouts.count)
            .sensoryFeedback(trigger: today.targetMet) { _, met in met ? .success : nil }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                header
                Spacer()
                ContentUnavailableView(
                    "Morning check-in",
                    systemImage: "sunrise.fill",
                    description: Text("Answer one question to set today's target.")
                )
                .foregroundStyle(theme.onGround)
                Spacer()
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Text("Today")
                .font(theme.display(28, relativeTo: .largeTitle))
                .foregroundStyle(.white)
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
            Spacer()
            Button {
                showingLog = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(.title3, design: .rounded, weight: .heavy))
                    .foregroundStyle(theme.ink)
                    .frame(width: plusSize, height: plusSize)
                    .background(Circle().fill(theme.card))
                    .overlay(Circle().strokeBorder(theme.outline, lineWidth: 3))
            }
            .accessibilityLabel("Log a walk")
        }
        .padding(.top, 8)
    }

    private func planSummary(_ today: DayRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 0) {
                Text(planLine(today))
                    .font(theme.body(.subheadline, weight: .bold))
                    .foregroundStyle(theme.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(theme.card))
                    .overlay(Capsule().strokeBorder(theme.outline, lineWidth: 2))
                Spacer(minLength: 8)
                ZStack {
                    Sparkle().frame(width: 22, height: 22).offset(x: -84, y: -24)
                    Sparkle().frame(width: 12, height: 12).offset(x: -60, y: -2)
                    Sparkle().frame(width: 15, height: 15).offset(x: -108, y: 4)
                }
                .foregroundStyle(.white)
                .frame(width: 1, height: 1)
                .accessibilityHidden(true)
            }
            if let detail = planDetail(today) {
                Text(detail)
                    .font(theme.body(.footnote))
                    .foregroundStyle(theme.onGround)
                    .padding(.leading, 4)
            }
        }
    }

    private func planLine(_ today: DayRecord) -> String {
        let day = today.planDay <= Plan.days.count
            ? "Day \(today.planDay) of \(Plan.days.count)"
            : "Day \(today.planDay)"
        let count = Self.spellOut.string(from: today.plan.bouts as NSNumber) ?? "\(today.plan.bouts)"
        let walks = today.plan.bouts == 1 ? "walk" : "walks"
        return "\(day) · \(count) \(today.plan.boutMinutes)-minute \(walks)"
    }

    private static let spellOut: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut
        return formatter
    }()

    private func planDetail(_ today: DayRecord) -> String? {
        var parts: [String] = []
        if let previous = store.previousRecord(before: today), previous.planDay == today.planDay {
            parts.append(today.soreAtCheckIn == true
                         ? "Repeating this day because you were sore."
                         : "Repeating this day to lock it in.")
        }
        if let note = today.plan.note { parts.append(note) }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    // MARK: - Start / stop

    @ViewBuilder
    private func walkButton(now: Date) -> some View {
        if let start = store.state.activeBoutStart {
            let elapsed = Duration.seconds(max(0, now.timeIntervalSince(start)))
            Button {
                withAnimation(motion) { store.stopBout() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "stop.fill")
                    Text("Stop · \(elapsed.formatted(.time(pattern: .minuteSecond)))")
                        .monospacedDigit()
                }
            }
            .buttonStyle(StickerButtonStyle(fill: theme.accent, label: .white))
        } else {
            Button {
                withAnimation(motion) { store.startBout() }
            } label: {
                HStack(spacing: 12) {
                    Bow(fill: theme.buttonMotif).frame(width: bowWidth)
                    Text("Start walk")
                }
            }
            .buttonStyle(StickerButtonStyle(fill: theme.buttonFill, label: theme.buttonLabel))
        }
    }

    // MARK: - Tiles

    private func tiles(now: Date) -> some View {
        let intoLevel = store.totalXP % Progression.xpPerLevel
        return HStack(spacing: 10) {
            Tile(symbol: "star.fill", value: "\(store.level)", label: "Level",
                 progress: Double(intoLevel) / Double(Progression.xpPerLevel),
                 detail: "\(intoLevel) of \(Progression.xpPerLevel) XP toward the next level")
            Tile(symbol: "heart.fill", value: "\(store.streak(now: now))", label: "Day streak")
            Tile(symbol: "shoeprints.fill",
                 value: health.stepsToday.map { $0.formatted() } ?? "—",
                 label: "Steps")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func week(endingAt now: Date) -> [WeekDay] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        return (0..<7).reversed().compactMap { back in
            guard let date = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
            let record = store.state.days.first { calendar.isDate($0.date, inSameDayAs: date) }
            let status: WeekDay.Status
            if record?.targetMet == true {
                status = .met
            } else if back == 0 {
                status = .today
            } else {
                status = record == nil ? .none : .missed
            }
            return WeekDay(date: date, status: status)
        }
    }
}

// MARK: - Stamp card

struct StampCardView: View {
    let minutes: Double
    let target: Int
    let slots: [StampSlot]
    let onDelete: (UUID) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var progress: Double {
        target > 0 ? min(minutes / Double(target), 1) : 0
    }

    private var met: Bool { progress >= Progression.targetTolerance }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 10) { numeral; caption }
                VStack(alignment: .leading, spacing: 0) { numeral; caption }
            }
            .accessibilityElement(children: .combine)

            CandyBar(progress: progress, met: met)
                .padding(.top, 10)
                .accessibilityHidden(true)

            Line()
                .stroke(theme.ink.opacity(0.5), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [0.1, 8]))
                .frame(height: 3)
                .padding(.horizontal, -18)
                .padding(.top, 22)

            HStack(spacing: 6) {
                Image(systemName: "heart.fill").foregroundStyle(theme.accent)
                Text("Today's stamp card")
                    .foregroundStyle(theme.accentAlt)
                Image(systemName: "heart.fill").foregroundStyle(theme.accent)
            }
            .font(theme.body(.footnote, weight: .heavy))
            .textCase(.uppercase)
            .padding(.top, 14)
            .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(slots) { slot in
                    if let bout = slot.bout {
                        Menu {
                            Section(bout.start.formatted(date: .omitted, time: .shortened)) {
                                Button("Delete walk", systemImage: "trash", role: .destructive) {
                                    onDelete(bout.id)
                                }
                            }
                        } label: {
                            StampView(slot: slot)
                        }
                        .buttonStyle(.plain)
                    } else {
                        StampView(slot: slot)
                    }
                }
            }
            .padding(.top, 12)
            .animation(theme.motion(reduced: reduceMotion), value: slots)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .padding(.horizontal, 18)
        .padding(.top, 34)
        .padding(.bottom, 20)
        .background {
            ZStack {
                ScallopTopCard().fill(theme.base).offset(y: 6)
                ScallopTopCard().fill(theme.card)
                ScallopTopCard().stroke(theme.outline, style: StrokeStyle(lineWidth: 3, lineJoin: .round))
            }
        }
        .overlay(alignment: .top) {
            Bow(fill: met ? theme.gold : theme.accent, stroke: theme.outline, lineWidth: 2.5)
                .frame(width: 66)
                .offset(y: -18)
        }
        .overlay(alignment: .topTrailing) {
            if met {
                Text("Card complete!")
                    .font(theme.display(16, relativeTo: .callout))
                    .foregroundStyle(theme.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(theme.gold))
                    .overlay(Capsule().strokeBorder(theme.ink, lineWidth: 2.5))
                    .overlay(alignment: .topLeading) {
                        Sparkle().fill(.white).frame(width: 16, height: 16).offset(x: -8, y: -8)
                    }
                    .rotationEffect(.degrees(7))
                    .offset(x: 6, y: -6)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.3).combined(with: .opacity))
            }
        }
        .animation(theme.motion(reduced: reduceMotion), value: met)
    }

    private var columns: [GridItem] {
        let count = min(max(slots.count, 3), 4)
        return Array(repeating: GridItem(.flexible(), spacing: 12), count: count)
    }

    private var numeral: some View {
        Text("\(Int(minutes))")
            .font(theme.display(72, relativeTo: .largeTitle))
            .foregroundStyle(theme.ink)
            .monospacedDigit()
            .contentTransition(.numericText())
            .animation(theme.motion(reduced: true), value: Int(minutes))
    }

    private var caption: some View {
        Text("of \(target) minutes walked")
            .font(theme.body(.callout, weight: .bold))
            .foregroundStyle(theme.accentAlt)
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

struct CandyBar: View {
    let progress: Double
    let met: Bool

    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let filled = width * progress
            ZStack(alignment: .leading) {
                Capsule().fill(theme.track)
                CandyStripes(a: theme.accent, b: theme.pink)
                    .mask(alignment: .leading) { Rectangle().frame(width: filled) }
                    .clipShape(Capsule())
                Capsule().strokeBorder(theme.ink, lineWidth: 2)
                Image(systemName: "star.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(theme.gold)
                    .overlay {
                        Image(systemName: "star")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(theme.ink)
                    }
                    .symbolEffect(.bounce, value: met)
                    .position(x: min(max(filled, 12), width - 12), y: geo.size.height / 2)
            }

        }
        .frame(height: 16)
    }
}

struct StampView: View {
    let slot: StampSlot

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var colour: Color {
        [theme.accent, theme.accentAlt, theme.ink][slot.id % 3]
    }

    private var tilt: Double {
        [-8.0, 6, -4, 9][slot.id % 4]
    }

    var body: some View {
        VStack(spacing: 6) {
            face
                .aspectRatio(1, contentMode: .fit)
            Text(label)
                .font(theme.body(.caption, weight: .heavy))
                .foregroundStyle(theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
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
                Motif(index: slot.id, colour: colour).scaleEffect(full ? 0.42 : 0.28)
            }
            .rotationEffect(.degrees(tilt))
            .transition(reduceMotion ? .opacity : .scale(scale: 1.8).combined(with: .opacity))
        case .walking:
            ZStack {
                ScallopedCircle().fill(.white)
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
                ScallopedCircle().fill(.white)
                ScallopedCircle().stroke(theme.ink, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                Motif(index: slot.id, colour: theme.ink).opacity(0.28).scaleEffect(0.42)
            }
        case .empty:
            ZStack {
                ScallopedCircle()
                    .stroke(theme.ink.opacity(0.3), style: StrokeStyle(lineWidth: 2, lineJoin: .round, dash: [4, 5]))
                Motif(index: slot.id, colour: theme.ink).opacity(0.12).scaleEffect(0.42)
            }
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
        let walk = "Walk \(slot.id + 1)"
        switch slot.state {
        case .stamped(let minutes, let full):
            let time = slot.bout.map { " at " + $0.start.formatted(date: .omitted, time: .shortened) } ?? ""
            return full ? "\(walk)\(time), \(minutes) minutes, stamped" : "\(walk)\(time), \(minutes) minutes, short of a full walk"
        case .walking: return "\(walk), in progress"
        case .next: return "\(walk), up next"
        case .empty: return "\(walk), not started"
        }
    }
}

/// The picture inside a stamp. Each slot gets a different one.
struct Motif: View {
    let index: Int
    let colour: Color

    var body: some View {
        Group {
            switch index % 4 {
            case 0: Bow(fill: colour)
            case 1: Image(systemName: "star.fill").resizable().scaledToFit()
            case 2: Image(systemName: "heart.fill").resizable().scaledToFit()
            default: Sparkle().aspectRatio(1, contentMode: .fit)
            }
        }
        .foregroundStyle(colour)
        .compositingGroup()
        .accessibilityHidden(true)
    }
}

// MARK: - Suggested walk

/// Offers a walk Health spotted that was never timed. Nothing is credited until the user says so.
struct SuggestionCard: View {
    let suggestion: WalkSuggestion
    let onAdd: () -> Void
    let onAdjust: () -> Void
    let onDecline: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(theme.accent)
                    .accessibilityHidden(true)
                Text("Looks like you walked about \(suggestion.minutes) min around \(time). Add it?")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(theme.body(.subheadline, weight: .bold))
            .foregroundStyle(theme.ink)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { buttons }
                VStack(alignment: .leading, spacing: 8) { buttons }
            }
            .font(theme.body(.subheadline, weight: .heavy))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 22).fill(theme.card))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(theme.outline, lineWidth: 3))
    }

    private var time: String {
        suggestion.interval.start.formatted(date: .omitted, time: .shortened)
    }

    @ViewBuilder
    private var buttons: some View {
        Button(action: onAdd) {
            Text("Add \(suggestion.minutes) min")
                .foregroundStyle(theme.card)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(Capsule().fill(theme.ink))
        }
        Button(action: onAdjust) {
            Text("Change")
                .foregroundStyle(theme.ink)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .overlay(Capsule().strokeBorder(theme.ink, lineWidth: 2))
        }
        .accessibilityLabel("Change the minutes or time")
        Button(action: onDecline) {
            Text("Not a walk")
                .foregroundStyle(theme.ink)
                .padding(.horizontal, 8)
                .frame(minHeight: 44)
        }
    }
}

// MARK: - Supporting views

struct StickerButtonStyle: ButtonStyle {
    let fill: Color
    let label: Color

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .font(theme.display(22, relativeTo: .title2))
            .foregroundStyle(label)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background {
                ZStack {
                    Capsule().fill(theme.base).offset(y: pressed ? 0 : 5)
                    Capsule().fill(fill)
                    Capsule().strokeBorder(theme.card, lineWidth: 3)
                }
            }
            .offset(y: pressed ? 5 : 0)
            .animation(theme.motion(reduced: reduceMotion), value: pressed)
    }
}

struct Tile: View {
    let symbol: String
    let value: String
    let label: String
    /// Draws a small bar under the label. Tiles without one keep the same space so all three line up.
    var progress: Double? = nil
    var detail: String? = nil

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: symbol)
                .font(.system(.subheadline, weight: .bold))
                .foregroundStyle(theme.accent)
                .accessibilityHidden(true)
            Text(value)
                .font(theme.display(22, relativeTo: .title2))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(theme.body(.caption, weight: .bold))
            Group {
                if let progress {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(theme.track)
                            Capsule().fill(theme.accent)
                                .frame(width: max(geo.size.width * min(max(progress, 0), 1), geo.size.height))
                            Capsule().strokeBorder(theme.ink, lineWidth: 1.5)
                        }
                    }
                } else {
                    Color.clear
                }
            }
            .frame(height: 9)
            .padding(.horizontal, 10)
            .padding(.top, 4)
        }
        .foregroundStyle(theme.ink)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 22).fill(theme.card))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(theme.outline, lineWidth: 3))
        .accessibilityElement(children: .combine)
        .accessibilityValue(detail ?? "")
    }
}

struct WeekDay: Identifiable {
    enum Status { case met, today, missed, none }
    let date: Date
    let status: Status
    var id: Date { date }
}

struct WeekStrip: View {
    let days: [WeekDay]

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                VStack(spacing: 4) {
                    stamp(day.status)
                        .frame(width: 30, height: 30)
                    Text(day.date, format: .dateTime.weekday(.abbreviated))
                        .font(theme.body(.caption2, weight: .heavy))
                        .foregroundStyle(theme.onGround)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(day.date, format: .dateTime.weekday(.wide)))
                .accessibilityValue(value(day.status))
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .background(RoundedRectangle(cornerRadius: 20).fill(theme.wash))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    @ViewBuilder
    private func stamp(_ status: WeekDay.Status) -> some View {
        let line = StrokeStyle(lineWidth: 2, lineJoin: .round)
        switch status {
        case .met:
            ZStack {
                ScallopedCircle(bumps: 12).fill(theme.accent)
                ScallopedCircle(bumps: 12).stroke(theme.outline, style: line)
            }
        case .today:
            ZStack {
                ScallopedCircle(bumps: 12).fill(theme.gold)
                ScallopedCircle(bumps: 12).stroke(theme.ink, style: line)
            }
        case .missed:
            ZStack {
                ScallopedCircle(bumps: 12).fill(theme.card)
                ScallopedCircle(bumps: 12).stroke(theme.outline, style: line)
            }
        case .none:
            ScallopedCircle(bumps: 12)
                .stroke(theme.onGround.opacity(0.45), style: StrokeStyle(lineWidth: 2, lineJoin: .round, dash: [3, 4]))
        }
    }

    private func value(_ status: WeekDay.Status) -> String {
        switch status {
        case .met: "Target met"
        case .today: "Today, in progress"
        case .missed: "Target not met"
        case .none: "No walks recorded"
        }
    }
}
