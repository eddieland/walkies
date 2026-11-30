import SwiftUI

struct TodayView: View {
    @Environment(Store.self) private var store
    @Environment(Health.self) private var health
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.theme) private var theme

    @State private var showingLog = false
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
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    planSummary(today)
                        .padding(.top, 12)
                    StampCardView(
                        minutes: store.minutesToday(now: now),
                        target: today.plan.totalMinutes,
                        slots: StampCard.slots(for: today.plan, bouts: today.bouts, walking: walking)
                    )
                    .padding(.top, 34)
                    walkButton(now: now)
                        .padding(.top, 24)
                    tiles(now: now)
                        .padding(.top, 20)
                    WeekStrip(days: week(endingAt: now))
                        .padding(.top, 14)
                    walks(today)
                        .padding(.top, 30)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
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
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(theme.card))
                    .overlay(Circle().strokeBorder(theme.outline, lineWidth: 3))
            }
            .accessibilityLabel("Log a walk")
        }
        .padding(.top, 8)
    }

    private func planSummary(_ today: DayRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(planLine(today))
                .font(theme.body(.subheadline, weight: .bold))
                .foregroundStyle(theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Capsule().fill(theme.card))
                .overlay(Capsule().strokeBorder(theme.outline, lineWidth: 2))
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
        return "\(day) · \(today.plan.bouts) × \(today.plan.boutMinutes) min"
    }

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
                withAnimation(theme.spring) { store.stopBout() }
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
                withAnimation(theme.spring) { store.startBout() }
            } label: {
                HStack(spacing: 12) {
                    Bow(fill: theme.buttonMotif).frame(width: 34)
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
            Tile(symbol: "star.fill", value: "\(store.level)", label: "Level") {
                ProgressView(value: Double(intoLevel), total: Double(Progression.xpPerLevel))
                    .tint(theme.accent)
                    .accessibilityLabel("XP toward next level")
                    .accessibilityValue("\(intoLevel) of \(Progression.xpPerLevel)")
            }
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

    // MARK: - Walks

    private func walks(_ today: DayRecord) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Today's walks")
                .font(theme.display(20, relativeTo: .title3))
                .foregroundStyle(theme.onGround)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                if today.bouts.isEmpty {
                    Text("No walks yet. Your first stamp is waiting.")
                        .font(theme.body(.body))
                        .foregroundStyle(theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 14)
                }
                let sorted = today.bouts.sorted { $0.start > $1.start }
                ForEach(sorted) { bout in
                    WalkRow(bout: bout, fullBoutMinutes: today.plan.boutMinutes) {
                        withAnimation(theme.spring) { store.deleteBout(id: bout.id) }
                    }
                    if bout.id != sorted.last?.id {
                        Rectangle().fill(theme.track).frame(height: 2)
                    }
                }
            }
            .padding(.horizontal, 16)
            .background(RoundedRectangle(cornerRadius: 22).fill(theme.card))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(theme.outline, lineWidth: 3))
            Text("Steps come from Apple Health and run low on a treadmill desk. Your minutes are what count.")
                .font(theme.body(.footnote))
                .foregroundStyle(theme.onGround)
                .padding(.horizontal, 4)
        }
    }
}

// MARK: - Stamp card

struct StampCardView: View {
    let minutes: Double
    let target: Int
    let slots: [StampSlot]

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
                    StampView(slot: slot)
                }
            }
            .padding(.top, 12)
            .animation(theme.spring, value: slots)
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
            Bow(fill: theme.accent, stroke: theme.outline, lineWidth: 2.5)
                .frame(width: 66)
                .offset(y: -18)
        }
        .overlay(alignment: .topTrailing) {
            if met {
                Text("Card complete!")
                    .font(theme.display(13, relativeTo: .footnote))
                    .foregroundStyle(theme.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(theme.gold))
                    .overlay(Capsule().strokeBorder(theme.ink, lineWidth: 2))
                    .rotationEffect(.degrees(6))
                    .padding(.top, 30)
                    .padding(.trailing, 12)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.3).combined(with: .opacity))
            }
        }
        .animation(theme.spring, value: met)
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
            .animation(.default, value: Int(minutes))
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
            .animation(theme.spring, value: progress >= 1)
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
                ScallopedCircle().fill(theme.track.opacity(0.7))
                ScallopedCircle().stroke(colour, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                Motif(index: slot.id, colour: colour).scaleEffect(0.42)
            }
            .opacity(full ? 1 : 0.5)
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
            return full ? "\(walk), \(minutes) minutes, stamped" : "\(walk), \(minutes) minutes, short of a full walk"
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
            default: Image(systemName: "sparkle").resizable().scaledToFit()
            }
        }
        .foregroundStyle(colour)
        .compositingGroup()
        .accessibilityHidden(true)
    }
}

// MARK: - Supporting views

struct StickerButtonStyle: ButtonStyle {
    let fill: Color
    let label: Color

    @Environment(\.theme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .font(theme.display(22, relativeTo: .title2))
            .foregroundStyle(label)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background {
                ZStack {
                    Capsule().fill(theme.base).offset(y: pressed ? 0 : 5)
                    Capsule().fill(fill)
                    Capsule().strokeBorder(theme.card, lineWidth: 3)
                }
            }
            .offset(y: pressed ? 5 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: pressed)
    }
}

struct Tile<Footer: View>: View {
    let symbol: String
    let value: String
    let label: String
    @ViewBuilder var footer: Footer

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: symbol)
                .font(.footnote)
                .foregroundStyle(theme.accent)
                .accessibilityHidden(true)
            Text(value)
                .font(theme.display(22, relativeTo: .title2))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(theme.body(.caption, weight: .bold))
            footer
                .padding(.horizontal, 10)
                .padding(.top, 2)
        }
        .foregroundStyle(theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 22).fill(theme.card))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(theme.outline, lineWidth: 3))
        .accessibilityElement(children: .combine)
    }
}

extension Tile where Footer == EmptyView {
    init(symbol: String, value: String, label: String) {
        self.init(symbol: symbol, value: value, label: label) { EmptyView() }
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
        .background(RoundedRectangle(cornerRadius: 20).fill(theme.card.opacity(0.35)))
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
                ScallopedCircle(bumps: 12).stroke(theme.outline, style: line)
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

struct WalkRow: View {
    let bout: Bout
    let fullBoutMinutes: Int
    let onDelete: () -> Void

    @Environment(\.theme) private var theme

    private var full: Bool {
        bout.minutes >= Double(fullBoutMinutes) * Progression.targetTolerance
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(bout.start, format: .dateTime.hour().minute())
            Spacer()
            Text("\(Int(bout.minutes)) min").monospacedDigit()
            if full {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(theme.accent)
                    .accessibilityLabel("Full walk")
            }
            Menu {
                Button("Delete walk", systemImage: "trash", role: .destructive, action: onDelete)
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More")
        }
        .font(theme.body(.body))
        .foregroundStyle(theme.ink)
    }
}
