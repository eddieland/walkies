import SwiftUI

struct TodayView: View {
    @Environment(Store.self) private var store
    @Environment(Health.self) private var health
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ScaledMetric(relativeTo: .title2) private var bowWidth: CGFloat = 34

    private var motion: Animation { theme.motion(reduced: reduceMotion) }

    @State private var showingLog = DemoMode.scenario == "log" || DemoMode.scenario == "log-yesterday"
    /// Opens the log sheet in timer mode, to credit a timer that ran too long with its real length.
    @State private var changingTimerLength = DemoMode.scenario == "timer"
    @State private var adjusting: WalkSuggestion?
    /// True while Stop is asking what to do with a timer that looks forgotten.
    @State private var reviewingStop = false
    /// Minutes on that timer when Stop was tapped. Kept after the dialog closes so its words don't change on the way out.
    @State private var reviewedMinutes = 0
    /// Refreshed when the app comes to the foreground or the day changes, so the check-in appears on a new day.
    @State private var foregroundedAt = Date.now
    @State private var showingGains = DemoMode.scenario?.hasPrefix("gains") == true
    @State private var showingHow = DemoMode.scenario == "how"
    /// The saved-file notice the alert is showing. Kept after it is cleared so the alert's words don't change on the way out.
    @State private var shownNotice: Store.Notice?

    var body: some View {
        ZStack {
            Ground().ignoresSafeArea()
            TimelineView(.periodic(from: .now, by: 1)) { context in
                content(now: context.date)
                    // When the day changes with the app open, ask the morning question now instead
                    // of waiting for the next time the app comes to the front.
                    .onChange(of: Calendar.current.startOfDay(for: context.date)) {
                        foregroundedAt = .now
                    }
            }
        }
        .tint(theme.ink)
        .sheet(isPresented: $showingLog) { LogBoutSheet().tint(theme.ink) }
        .sheet(item: $adjusting) { LogBoutSheet(suggestion: $0).tint(theme.ink) }
        .sheet(isPresented: $changingTimerLength) {
            if let start = store.state.activeBoutStart {
                LogBoutSheet(timerStart: start).tint(theme.ink)
            }
        }
        .sheet(isPresented: $showingHow) { HowItWorksSheet().tint(theme.ink) }
        .sheet(isPresented: $showingGains) { WalkingGainsSheet().tint(theme.ink) }
        .sheet(isPresented: checkInBinding) {
            // Answering the morning question is the moment to ask about notifications, for a phone
            // that has never tapped Start. Asked from the answer itself: the question can also go
            // away unanswered, when a time-zone move puts a saved day on today.
            CheckInSheet(onAnswer: askForDayReminders).interactiveDismissDisabled().tint(theme.ink)
        }
        .confirmationDialog(
            Self.stopReviewTitle(minutes: reviewedMinutes),
            isPresented: $reviewingStop,
            titleVisibility: .visible
        ) {
            Button(reviewedMinutes == 1 ? "Keep 1 minute" : "Keep all \(reviewedMinutes) minutes") {
                withAnimation(motion) { store.stopBout() }
            }
            Button("Change the length") { changingTimerLength = true }
            Button("Discard walk", role: .destructive) {
                withAnimation(motion) { store.discardBout() }
            }
            Button("Keep walking", role: .cancel) {}
        } message: {
            Text("The timer has run for \(Self.spokenLength(minutes: reviewedMinutes)). Was it all one walk?")
        }
        .alert(noticeTitle, isPresented: noticeBinding) {
            Button("OK") { store.clearNotice() }
        } message: {
            Text(noticeMessage)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            foregroundedAt = .now
            guard DemoMode.scenario == nil else { return }
            store.startIfFirstLaunch()
            Task { await health.refresh() }
        }
        // The one place the walk reminders are set and cleared: it sees every start, stop, discard
        // and corrected length, and puts them right at launch. Demo launches never touch them.
        .onChange(of: store.state.activeBoutStart, initial: true) { _, start in
            guard DemoMode.scenario == nil else { return }
            syncWalkReminders(start: start)
        }
        // The planned walk can change under a running timer (a new limit, a changed check-in answer),
        // and so can the stamp it is filling (an earlier walk logged or deleted).
        .onChange(of: store.state.activeBoutStart.map { TimedStamp(planned: store.plannedBoutMinutes(on: $0),
                                                                  stamp: store.stampBeingFilled(by: $0)) }) {
            guard DemoMode.scenario == nil else { return }
            syncWalkReminders(start: store.state.activeBoutStart)
        }
        // The one place the day reminders are set: every check-in, walk, timer, limit, setting, new day
        // and return to the front changes this value. Demo launches never touch them.
        .onChange(of: store.dayReminderInput(now: foregroundedAt), initial: true) { syncDayReminders() }
        .onChange(of: store.notice, initial: true) { _, notice in
            if let notice { shownNotice = notice }
        }
    }

    private func syncDayReminders() {
        guard DemoMode.scenario == nil else { return }
        let input = store.dayReminderInput(now: .now)   // the clock now, not when the app came forward
        DayReminder.sync(DayReminder.reminders(input), calendar: input.calendar)
    }

    /// Requests added before permission was granted were dropped, so they are set again after a yes.
    private func askForDayReminders() {
        guard DemoMode.scenario == nil, store.reminderFinishByHour != nil else { return }
        Task { if await WalkReminder.askPermission() { syncDayReminders() } }
    }

    private func syncWalkReminders(start: Date?) {
        WalkReminder.sync(start: start, plannedWalkMinutes: start.map { store.plannedBoutMinutes(on: $0) } ?? 0,
                          filling: start.flatMap { store.stampBeingFilled(by: $0) })
    }

    /// What the walk reminders for a running timer depend on, so a change to either resets them.
    private struct TimedStamp: Equatable {
        let planned: Int
        let stamp: WalkReminder.Stamp?
    }

    /// Starts the timer first, so the walk never waits on the permission question. iOS asks once;
    /// after that this returns the earlier answer at once. If she says no, nothing more happens.
    private func startWalk() {
        withAnimation(motion) { store.startBout() }
        guard DemoMode.scenario == nil else { return }
        Task {
            guard await WalkReminder.askPermission() else { return }
            // The reminders set when the timer started were refused if permission came after them.
            syncWalkReminders(start: store.state.activeBoutStart)
            syncDayReminders()
        }
    }

    /// Stop also asks about a short walk that began before midnight, and that one isn't long.
    private static func stopReviewTitle(minutes: Int) -> String {
        Double(minutes) > Progression.timerReviewFloorMinutes ? "That's a long walk" : "This walk started yesterday"
    }

    private static func spokenLength(minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }

    /// Trouble with the saved file, told once in plain words. Demo launches use a throwaway file and stay quiet.
    private var noticeBinding: Binding<Bool> {
        Binding(get: { store.notice != nil && DemoMode.scenario == nil },
                set: { showing in if !showing { store.clearNotice() } })
    }

    private var noticeTitle: String {
        switch store.notice ?? shownNotice {
        case .oldDataSetAside: "Walkies couldn't read your saved progress"
        case .couldNotSave, nil: "Walkies couldn't save"
        }
    }

    private var noticeMessage: String {
        switch store.notice ?? shownNotice {
        case .oldDataSetAside:
            "The old file is still on this phone and Eddie can bring it back. For now, Walkies has started again from Day 1."
        case .couldNotSave, nil:
            "Your latest change may not be kept. Free up some space on this phone, then try again."
        }
    }

    private var checkInBinding: Binding<Bool> {
        Binding(get: { store.needsCheckIn(now: foregroundedAt) }, set: { _ in })
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        if let today = store.todayRecord(now: now) {
            let walking = store.state.activeBoutStart != nil
            let claimed = store.claimedIntervals(now: now)
            let readAt = health.walksReadAt ?? now
            let suggestion = WalkDetection.suggestions(
                walks: health.walksToday, claimed: claimed, asOf: readAt).first
            // A stretch that was still going when Health was read is held back, so Health is read
            // again once it could have ended. Without this it would wait for the next time the app opens.
            let readAgain = WalkDetection.nextReadTime(
                walks: health.walksToday, claimed: claimed, asOf: readAt).map { now >= $0 } ?? false
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    planSummary(today)
                        .padding(.top, 12)
                    StampCardView(
                        minutes: store.minutesToday(now: now),
                        target: today.plan.totalMinutes,
                        complete: today.targetMet,
                        planned: today.plan.bouts,
                        slots: StampCard.slots(for: today.plan, bouts: today.bouts, walking: walking,
                                               targetMet: today.targetMet),
                        onDelete: { id in withAnimation(motion) { store.deleteBout(id: id) } }
                    )
                    .padding(.top, 34)
                    walkButton(now: now)
                        .padding(.top, 24)
                    if let suggestion {
                        SuggestionCard(
                            suggestion: suggestion,
                            onAdd: { withAnimation(motion) { store.accept(suggestion) } },
                            onAdjust: { adjusting = suggestion },
                            onDecline: { withAnimation(motion) { store.markAnswered(suggestion) } }
                        )
                        .padding(.top, 20)
                        .transition(.opacity)
                    }
                    tiles(now: now)
                        .padding(.top, 20)
                    WeekStrip(days: week(endingAt: now),
                              onDelete: { id in withAnimation(motion) { store.deleteBout(id: id) } })
                        .padding(.top, 14)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: readAgain, initial: true) { _, due in
                guard due, DemoMode.scenario == nil else { return }
                Task { await health.refresh() }
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: today.bouts.count)
            .sensoryFeedback(trigger: today.targetMet) { _, met in met ? .success : nil }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                header
                // Only when there is a question to answer. On the very first launch there is no
                // record for a moment before Day 1 starts, and no question either.
                if store.needsCheckIn(now: now) {
                    // On the full plan the answer no longer sets the target, so the line doesn't say it does.
                    Text(store.checkInCanChangeTarget
                         ? "Answer one question to set today's target."
                         : "Answer one question to start today's card.")
                        .font(theme.body(.title3, weight: .bold))
                        .foregroundStyle(theme.onGround)
                        .padding(.top, 20)
                        .padding(.leading, 4)
                }
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            RibbonTitle(text: "Today")
            Spacer(minLength: 0)
            // Sparkles sit in the gap between the ribbon and the + button, clear of the plan pill.
            // They go when large text leaves no gap.
            if theme.sparkles {
                ViewThatFits(in: .horizontal) {
                    ZStack {
                        Sparkle().frame(width: 15, height: 15).position(x: 8, y: 12)
                        Sparkle().frame(width: 12, height: 12).position(x: 61, y: 9)
                        Sparkle().frame(width: 22, height: 22).position(x: 40, y: 37)
                    }
                    .foregroundStyle(theme.paper)
                    .frame(width: 68, height: 50)
                    Color.clear.frame(width: 0, height: 0)
                }
                .layoutPriority(-1)
                .accessibilityHidden(true)
            }
            lookButton
            Button {
                showingLog = true
            } label: {
                RoundGlyph(systemName: "plus")
            }
            .accessibilityLabel("Log a walk")
        }
        .padding(.top, 8)
    }

    /// The look has its own button, always in view, so nobody has to find it inside another menu.
    private var lookButton: some View {
        Menu {
            Picker("Look", selection: lookBinding) {
                ForEach(Look.allCases) { look in
                    Text(look.title).tag(look)
                }
            }
            .pickerStyle(.inline)
        } label: {
            RoundGlyph(systemName: "paintpalette.fill")
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Look")
        .accessibilityValue(store.look.title)
    }

    private func planSummary(_ today: DayRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // No answer means no check-in this morning (the first day), so there is no answer to change.
            let checkedIn = today.soreAtCheckIn != nil && store.previousRecord(before: today) != nil
            Menu {
                if let sore = today.soreAtCheckIn, checkedIn {
                    Section(sore ? "This morning: still sore" : "This morning: feeling fine") {
                        Button(sore ? "Change to feeling fine" : "Change to still sore") {
                            withAnimation(motion) { store.changeCheckIn(sore: !sore) }
                        }
                    }
                }
                Picker("Daily limit", selection: limitBinding) {
                    Text("No limit").tag(Int?.none)
                    ForEach(limitChoices, id: \.self) { minutes in
                        Text("\(minutes) minutes").tag(Int?.some(minutes))
                    }
                }
                .pickerStyle(.menu)
                Picker("Day reminders", selection: remindersBinding) {
                    Text("Off").tag(Int?.none)
                    ForEach(DayReminder.finishByChoices, id: \.self) { hour in
                        Text("Walking done by \(DayReminder.clock(hour * 60))").tag(Int?.some(hour))
                    }
                }
                .pickerStyle(.menu)
                Section {
                    Button("Your walking", systemImage: "shoeprints.fill") { showingGains = true }
                    Button("How it works", systemImage: "questionmark.circle") { showingHow = true }
                }
            } label: {
                planPill(today)
                    // A full-height tap target without making the row taller.
                    .padding(.vertical, 7)
                    .contentShape(Rectangle())
                    .padding(.vertical, -7)
            }
            .buttonStyle(.plain)
            .accessibilityHint(checkedIn
                ? "Changes this morning's answer, your daily limit or your day reminders, shows your walking so far, and says how Walkies works"
                : "Sets your daily limit or your day reminders, shows your walking so far, and says how Walkies works")
            if let detail = planDetail(today) {
                Text(detail)
                    .font(theme.body(.footnote))
                    .foregroundStyle(theme.onGround)
                    .padding(.leading, 4)
            }
        }
    }

    /// Her daily limit, set from the plan pill's menu. It changes today's card and the days after it,
    /// unless walking has already filled today's card: then it starts with the next one.
    private var limitBinding: Binding<Int?> {
        Binding(get: { store.state.dailyLimitMinutes },
                set: { limit in withAnimation(motion) { store.setDailyLimit(limit) } })
    }

    /// The day reminders, set from the plan pill's menu: off, or the hour the day's walking should
    /// be done by. Picking an hour is one of the moments the app asks to send notifications.
    private var remindersBinding: Binding<Int?> {
        Binding(get: { store.reminderFinishByHour },
                set: { hour in
                    store.setReminders(finishByHour: hour)
                    askForDayReminders()
                })
    }

    /// The look this phone uses, set from the palette button in the header.
    private var lookBinding: Binding<Look> {
        Binding(get: { store.look }, set: { store.setLook($0) })
    }

    /// The limits on offer, plus the one in use if it isn't among them.
    private var limitChoices: [Int] {
        guard let current = store.state.dailyLimitMinutes, !Plan.limitChoices.contains(current) else {
            return Plan.limitChoices
        }
        return (Plan.limitChoices + [current]).sorted()
    }

    private func planPill(_ today: DayRecord) -> some View {
        HStack(spacing: 6) {
            Text(planLine(today))
            Image(systemName: "chevron.down")
                .font(theme.body(.caption, weight: .heavy))
                .accessibilityHidden(true)
        }
        .font(theme.body(.subheadline, weight: .bold))
        .foregroundStyle(theme.ink)
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 16).fill(theme.card))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(theme.outline, lineWidth: 2))
    }

    private func planLine(_ today: DayRecord) -> String {
        let day: String
        switch Plan.phase(for: today.planDay, limit: today.limitMinutes) {
        // Held at her own limit, the day number stops meaning anything: the limit sets the card.
        case .held: day = "Your limit"
        case .buildUp(let number, let count): day = "Day \(number) of \(count)"
        // Past the table the day number still names the target, but there is no total to count against.
        case .ramp: day = "Day \(today.planDay)"
        // At the cap every day is the same, so a day number would only be a tally.
        case .steady: day = "Full plan"
        }
        return "\(day) · \(today.plan.walksPhrase)"
    }

    /// What a full card leads to. It never promises a bigger target once the plan has stopped growing.
    private func nextLine(_ today: DayRecord) -> String {
        // Today keeps the limit it was walked under; the next card takes the one in use now.
        switch Plan.next(after: today.planDay, limit: today.limitMinutes, nextLimit: store.state.dailyLimitMinutes) {
        case .tableDay(let day): "Card complete. Day \(day) is next."
        case .adds(let minutes, finishedTable: true): "Build-up done! Next card adds \(DayPlan.length(minutes))."
        case .adds(let minutes, finishedTable: false): "Card complete. Next card adds \(DayPlan.length(minutes))."
        case .reachesCap(let minutes): "Card complete. Next card is the full \(DayPlan.length(minutes))."
        case .same: "Card complete. Same again next time."
        case .total(let minutes): "Card complete. Next card is \(DayPlan.length(minutes))."
        }
    }

    /// One line under the pill: what comes next once the card is full, or why this day is a repeat.
    private func planDetail(_ today: DayRecord) -> String? {
        if today.targetMet {
            return nextLine(today)
        }
        var parts: [String] = []
        switch store.repeatReason(for: today) {
        case .sore: parts.append("Day \(today.planDay) again because you were sore.")
        case .skippedDay: parts.append("You missed a day, so it's Day \(today.planDay) again.")
        case .missedTarget: parts.append("Yesterday's card wasn't full, so Day \(today.planDay) gets another go.")
        case nil: break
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
                if Date.now.timeIntervalSince(start) < Store.shortestTimedBoutSeconds {
                    // Too short to be a walk, so there is nothing to ask about.
                    withAnimation(motion) { store.stopBout() }
                } else if store.stopNeedsReview() {
                    reviewedMinutes = Int(Date.now.timeIntervalSince(start) / 60)
                    reviewingStop = true
                } else {
                    withAnimation(motion) { store.stopBout() }
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "stop.fill")
                        .accessibilityHidden(true)
                    Text("Stop · \(elapsed.formatted(.time(pattern: elapsed < .seconds(3600) ? .minuteSecond : .hourMinuteSecond)))")
                        .monospacedDigit()
                }
            }
            .buttonStyle(StickerButtonStyle(fill: theme.accent, label: theme.onAccent))
            .accessibilityLabel("Stop walk")
            .accessibilityValue(elapsed.formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide)))
            .accessibilityAddTraits(.updatesFrequently)
            .contextMenu {
                Button("Discard walk", systemImage: "trash", role: .destructive) {
                    withAnimation(motion) { store.discardBout() }
                }
            }
        } else {
            Button(action: startWalk) {
                HStack(spacing: 12) {
                    if let emblem = theme.buttonEmblem {
                        DecorationView(decoration: emblem, fill: theme.buttonMotif)
                            .frame(width: bowWidth, height: bowWidth * 0.7)
                    }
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
            Tile(symbol: theme.streakSymbol, value: "\(store.streak(now: now))", label: "Day streak")
            // Zero is what Health gives when it has nothing to show, so it gets the dash too.
            let steps = health.stepsToday.flatMap { $0 > 0 ? $0.formatted() : nil }
            Tile(symbol: "shoeprints.fill", value: steps ?? "—", label: "Steps",
                 spoken: steps == nil ? "No steps from Health yet" : nil,
                 // The sheet behind it has the steps before and since, and says where to turn
                 // Health access on when there is nothing to show.
                 action: { showingGains = true },
                 hint: "Shows your walking so far")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func week(endingAt now: Date) -> [WeekDay] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        return (0..<7).reversed().compactMap { back in
            guard let date = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
            let record = store.state.days.first { calendar.isDate($0.date, inSameDayAs: date) }
            let walks = (record?.bouts ?? []).sorted { $0.start < $1.start }
            let status: WeekDay.Status
            if record?.targetMet == true {
                status = .met
            } else if back == 0 {
                status = .today
            } else {
                status = record == nil ? .none : .missed
            }
            return WeekDay(date: date, status: status, daysAgo: back, bouts: walks,
                           minutes: record.map { Int($0.minutes) }, target: record?.plan.totalMinutes)
        }
    }
}

// MARK: - Stamp card

struct StampCardView: View {
    let minutes: Double
    let target: Int
    /// True once the recorded walks fill the card. A walk still being timed doesn't count yet.
    let complete: Bool
    /// How many walks the day planned. It sets the columns, so stamps past the plan move nothing.
    let planned: Int
    let slots: [StampSlot]
    let onDelete: (UUID) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let bowWidth: CGFloat = 66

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

            DottedLine()
                .padding(.horizontal, -18)
                .padding(.top, 22)

            HStack(spacing: 6) {
                if let symbol = theme.headingSymbol {
                    Image(systemName: symbol).foregroundStyle(theme.accent).accessibilityHidden(true)
                }
                Text("Today's stamp card")
                    .foregroundStyle(theme.accentAlt)
                if let symbol = theme.headingSymbol {
                    Image(systemName: symbol).foregroundStyle(theme.accent).accessibilityHidden(true)
                }
            }
            .font(theme.body(.footnote, weight: .heavy))
            .textCase(.uppercase)
            .padding(.top, 14)
            .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(slots) { slot in
                    if !slot.bouts.isEmpty {
                        // A stamp can hold several short walks, and a long walk can span two stamps.
                        Menu {
                            ForEach(slot.bouts) { bout in
                                Section("\(bout.start.formatted(date: .omitted, time: .shortened)) · \(Int(bout.minutes)) min") {
                                    Button("Delete walk", systemImage: "trash", role: .destructive) {
                                        onDelete(bout.id)
                                    }
                                }
                            }
                        } label: {
                            // A short walk's stamp is a dashed ring with nothing inside, so the
                            // whole slot takes the tap, not just the drawn lines.
                            StampView(slot: slot).contentShape(Rectangle())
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
            if let emblem = theme.cardEmblem {
                DecorationView(decoration: emblem, fill: complete ? theme.gold : theme.accent,
                               detail: complete ? theme.ink : theme.card,
                               stroke: theme.outline, lineWidth: 2.5)
                    .frame(width: Self.bowWidth, height: Self.bowWidth * 0.7)
                    .offset(y: -18)
            }
        }
        .overlay(alignment: .top) {
            // The badge gets the stretch of the top edge to the right of the bow, plus a little
            // overhang past the corner, and shrinks its words before it would reach the bow.
            HStack(spacing: 0) {
                Color.clear.frame(maxWidth: .infinity)
                Color.clear.frame(width: Self.bowWidth + 20)
                ZStack(alignment: .topTrailing) {
                    Color.clear
                    if complete {
                        Text("Card complete!")
                            .font(theme.display(16, relativeTo: .callout))
                            .dynamicTypeSize(...DynamicTypeSize.large)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .foregroundStyle(theme.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(theme.gold))
                            .overlay(Capsule().strokeBorder(theme.ink, lineWidth: 2.5))
                            .overlay(alignment: .topLeading) {
                                if theme.sparkles {
                                    Sparkle().fill(theme.paper).frame(width: 14, height: 14).offset(x: 0, y: -9)
                                }
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            .rotationEffect(.degrees(7))
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.3).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.trailing, -10)
            }
            .frame(height: 1, alignment: .top)
            .offset(y: -4)
        }
        .animation(theme.motion(reduced: reduceMotion), value: complete)
    }

    private var columns: [GridItem] {
        let count = min(max(slots.count, planned, 3), 4)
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

struct CandyBar: View {
    let progress: Double
    let met: Bool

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
                    .font(.system(size: 28))
                    .foregroundStyle(theme.gold)
                    .overlay {
                        Image(systemName: "star")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(theme.ink)
                    }
                    .symbolEffect(.bounce, value: bounces ? met : false)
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
    /// What VoiceOver says in place of the value, for a value that is only a mark (the dash).
    var spoken: String? = nil
    /// Makes the tile a button. Nil leaves it as plain reading.
    var action: (() -> Void)? = nil
    /// What the button does, for VoiceOver. Used only with `action`.
    var hint: String = ""

    @Environment(\.theme) private var theme

    /// The name first, then the number: "Level, 3, 120 of 500 XP toward the next level".
    private var spokenValue: String {
        let said = spoken ?? value
        return detail.map { "\(said), \($0)" } ?? said
    }

    var body: some View {
        if let action {
            Button(action: action) { face }
                .buttonStyle(.plain)
                .accessibilityLabel(label)
                .accessibilityValue(spokenValue)
                .accessibilityHint(hint)
        } else {
            face
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
                .accessibilityValue(spokenValue)
        }
    }

    private var face: some View {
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
        .contentShape(RoundedRectangle(cornerRadius: 22))
    }
}

struct WeekDay: Identifiable {
    enum Status { case met, today, missed, none }
    let date: Date
    let status: Status
    /// How many days back from today: 0 is today, 1 is yesterday.
    var daysAgo = 0
    /// That day's walks, earliest first.
    var bouts: [Bout] = []
    /// Minutes walked and the day's target. Nil for a day with no record.
    var minutes: Int? = nil
    var target: Int? = nil
    var id: Date { date }

    /// "45 of 60 minutes", or nil for a day with no record.
    var summary: String? {
        guard let minutes, let target else { return nil }
        return "\(minutes) of \(target) minutes"
    }
}

/// Seven small stamps, one per day. Tapping a day lists its walks. Yesterday's can be deleted
/// there, because a walk can still be logged for yesterday; today's are deleted from the card.
struct WeekStrip: View {
    let days: [WeekDay]
    let onDelete: (UUID) -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                Menu {
                    walks(day)
                } label: {
                    VStack(spacing: 4) {
                        stamp(day.status)
                            .frame(width: 30, height: 30)
                        Text(day.date, format: .dateTime.weekday(.abbreviated))
                            .font(theme.body(.caption2, weight: .heavy))
                            .foregroundStyle(theme.onGround)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(day.date, format: .dateTime.weekday(.wide)))
                    .accessibilityValue([value(day.status), day.summary].compactMap { $0 }.joined(separator: ", "))
                }
                .buttonStyle(.plain)
                .accessibilityHint(day.daysAgo == 1 && !day.bouts.isEmpty
                                   ? "Lists this day's walks. A walk can be deleted there."
                                   : "Lists this day's walks")
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .background(RoundedRectangle(cornerRadius: 20).fill(theme.wash))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// The menu for one day: the day and its minutes as a heading, then a row for each walk.
    @ViewBuilder
    private func walks(_ day: WeekDay) -> some View {
        let name = day.date.formatted(.dateTime.weekday(.wide))
        Section(day.summary.map { "\(name) · \($0)" } ?? name) {
            if day.bouts.isEmpty {
                Text("No walks")
            }
            ForEach(day.bouts) { bout in
                let row = "\(bout.start.formatted(date: .omitted, time: .shortened)) · \(Int(bout.minutes)) min"
                if day.daysAgo == 1 {
                    Menu(row) {
                        Button("Delete walk", systemImage: "trash", role: .destructive) { onDelete(bout.id) }
                    }
                } else {
                    Text(row)
                }
            }
        }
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
