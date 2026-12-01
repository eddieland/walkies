import Foundation
import Observation

/// App state, persisted as one JSON file in Application Support.
@Observable
final class Store {
    private(set) var state = GameState()

    /// Something went wrong with the saved file that she should be told about once.
    enum Notice: Equatable {
        /// The saved file couldn't be read. It was moved aside and a fresh one started.
        case oldDataSetAside
        /// The last save failed, so what is on screen may not be kept.
        case couldNotSave
    }

    /// The notice waiting to be shown, if any. The view shows it and calls `clearNotice()`.
    private(set) var notice: Notice?

    private let url: URL
    private var calendar: Calendar
    /// True when no calendar was handed in, so the store keeps up with the phone's time zone.
    private let followsSystemTimeZone: Bool
    /// True while the save file exists but couldn't be opened. That can pass (the phone may not have
    /// been unlocked since a restart), so the file stays where it is and nothing is saved over it.
    @ObservationIgnored private var loadPending = false
    /// True from a failed save until the next one that works, so a disk that keeps failing
    /// raises the notice once and not on every action.
    @ObservationIgnored private var saveFailing = false

    /// A calendar handed in (tests) is kept as it is. Without one the store uses the phone's,
    /// and follows the phone to a new time zone.
    init(url: URL = Store.defaultURL, calendar: Calendar? = nil) {
        self.url = url
        self.calendar = calendar ?? .current
        followsSystemTimeZone = calendar == nil
        load()
    }

    static var defaultURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("walkies.json")
    }

    // MARK: - Derived

    func todayRecord(now: Date = .now) -> DayRecord? {
        let today = calendar.startOfDay(for: now)
        return state.days.first { $0.date == today }
    }

    /// The record just before the given one, if any.
    func previousRecord(before record: DayRecord) -> DayRecord? {
        state.days.filter { $0.date < record.date }.max { $0.date < $1.date }
    }

    /// The most recent day with a record.
    var latestRecord: DayRecord? {
        state.days.max { $0.date < $1.date }
    }

    /// Why the given day repeats the plan day before it, or nil when it doesn't.
    /// Counts the days between the two records with the store's own calendar.
    /// A day with no check-in answer (the first day) was never set by the rules, so it has no reason.
    func repeatReason(for record: DayRecord) -> Progression.RepeatReason? {
        guard record.soreAtCheckIn != nil, let previous = previousRecord(before: record) else { return nil }
        let gap = calendar.dateComponents([.day], from: previous.date, to: record.date).day ?? 1
        return Progression.repeatReason(today: record, previous: previous, daysBetween: gap)
    }

    /// Length of one planned walk on the given date's day, or on the latest day if that day has no record.
    func plannedBoutMinutes(on date: Date = .now) -> Int {
        let day = calendar.startOfDay(for: date)
        let record = state.days.first { $0.date == day } ?? latestRecord
        return record?.plan.boutMinutes ?? Plan.plan(for: 1, limit: state.dailyLimitMinutes).boutMinutes
    }

    /// The stamp a timer started at `start` is filling, on the day it will be filed under, with the
    /// minutes the walks before it already put there. Nil when that day has no record yet.
    func stampBeingFilled(by start: Date) -> WalkReminder.Stamp? {
        let day = calendar.startOfDay(for: start)
        guard let record = state.days.first(where: { $0.date == day }) else { return nil }
        let before = Bout.coveredMinutes(record.bouts, until: start)
        let index = Progression.stampBeingFilled(minutes: before, plan: record.plan)
        let from = Progression.stampEnd(index - 1, plan: record.plan)
        let to = Progression.stampEnd(index, plan: record.plan)
        return WalkReminder.Stamp(length: to - from, carried: max(0, Int(before) - from))
    }

    /// When a walk logged by hand may have ended: from the start of yesterday up to now.
    /// Anything older would land on a day that can no longer be looked at or corrected.
    func loggableRange(now: Date = .now) -> ClosedRange<Date> {
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        return yesterday...now
    }

    /// The end time to record for a walk logged by hand: never after now, and never so early that
    /// the walk would start before the loggable range. A walk is filed under the day it starts,
    /// so without this a walk ending just after midnight yesterday would land on the day before.
    func loggableEnd(_ end: Date, minutes: Int, now: Date = .now) -> Date {
        let range = loggableRange(now: now)
        let earliest = range.lowerBound.addingTimeInterval(Double(minutes) * 60)
        return min(max(end, earliest), range.upperBound)
    }

    /// True when a walk logged by hand with this end time and length would be filed under yesterday.
    /// A walk goes on the day it starts, so one that ends this morning can still land there.
    func logsToYesterday(endingAt end: Date, minutes: Int, now: Date = .now) -> Bool {
        let start = loggableEnd(end, minutes: minutes, now: now).addingTimeInterval(-Double(minutes) * 60)
        return start < calendar.startOfDay(for: now)
    }

    /// True when today has no record yet and there's history to check in against.
    func needsCheckIn(now: Date = .now) -> Bool {
        todayRecord(now: now) == nil && !state.days.isEmpty
    }

    /// False once the plan has stopped growing, at the cap or at her own limit: sore or not, the
    /// next card has the same target, so the check-in must not say the answer decides it.
    var checkInCanChangeTarget: Bool {
        guard let latest = latestRecord else { return true }
        return Plan.phase(for: latest.planDay) != .steady && !latest.limitHolds
    }

    /// Minutes today, including a bout that's running right now. A timer started on an earlier
    /// day is left out: its walk will be filed under the day it started.
    func minutesToday(now: Date = .now) -> Double {
        let walks = todayRecord(now: now)?.bouts ?? []
        guard let start = state.activeBoutStart, start < now,
              calendar.startOfDay(for: start) == calendar.startOfDay(for: now) else { return Bout.coveredMinutes(walks) }
        // Time the running walk shares with a recorded one counts once, as it will when it is stopped.
        return Bout.coveredMinutes(walks + [Bout(start: start, end: now)])
    }

    var totalXP: Int { Progression.totalXP(state.days) }
    var level: Int { Progression.level(forXP: totalXP) }
    func streak(now: Date = .now) -> Int {
        Progression.streak(state.days, today: now, calendar: calendar)
    }

    /// The look chosen on this phone. A file with no choice, or one this build doesn't know, gets the first look.
    var look: Look { state.look.flatMap(Look.init(rawValue:)) ?? .girlyPop }

    /// The finish-by hour in use, or nil when day reminders are off.
    var reminderFinishByHour: Int? {
        state.remindersOff == true ? nil : (state.finishByHour ?? DayReminder.defaultFinishByHour)
    }

    /// Everything the day-reminder rule needs, with the store's own calendar.
    func dayReminderInput(now: Date = .now) -> DayReminder.Input {
        DayReminder.Input(days: state.days, activeBoutStart: state.activeBoutStart,
                          dailyLimitMinutes: state.dailyLimitMinutes,
                          finishByHour: reminderFinishByHour, now: now, calendar: calendar)
    }

    // MARK: - Actions

    /// Called when the notice has been shown and dismissed.
    func clearNotice() {
        notice = nil
    }

    func setLook(_ look: Look) {
        state.look = look.rawValue
        save()
    }

    /// Nil turns the day reminders off and keeps the hour for next time.
    func setReminders(finishByHour hour: Int?) {
        if let hour {
            state.remindersOff = nil
            state.finishByHour = hour
        } else {
            state.remindersOff = true
        }
        save()
    }

    /// On first launch there's nothing to check in against, so start at Day 1.
    /// Called each time the app comes to the front, so it also finishes a load that had to wait.
    func startIfFirstLaunch(now: Date = .now) {
        finishLoading()
        if followsSystemTimeZone {
            // The app may have stayed in memory across a flight, still holding the old zone.
            NSTimeZone.resetSystemTimeZone()
            move(to: .current)
        }
        guard state.days.isEmpty else { return }
        state.days.append(DayRecord(date: calendar.startOfDay(for: now), planDay: 1,
                                    limitMinutes: state.dailyLimitMinutes))
        save()
    }

    /// Moves the store to another time zone while it is running: the days are re-anchored to the
    /// same calendar dates there, as a launch does for a file saved in another zone.
    func move(to zone: TimeZone) {
        guard zone.identifier != calendar.timeZone.identifier else { return }
        state.timeZone = calendar.timeZone.identifier
        calendar.timeZone = zone
        reanchorDaysIfTheTimeZoneChanged()
        if !state.days.isEmpty { save() }
    }

    func checkIn(sore: Bool, now: Date = .now) {
        guard todayRecord(now: now) == nil else { return }
        state.days.append(DayRecord(date: calendar.startOfDay(for: now),
                                    planDay: planDayIfCheckedIn(sore: sore, now: now),
                                    soreAtCheckIn: sore, limitMinutes: state.dailyLimitMinutes))
        save()
    }

    /// The plan day a check-in with this answer would give today, while today has no record yet.
    func planDayIfCheckedIn(sore: Bool, now: Date = .now) -> Int {
        let today = calendar.startOfDay(for: now)
        let last = state.days.max { $0.date < $1.date }
        let gap = last.map { calendar.dateComponents([.day], from: $0.date, to: today).day ?? 1 } ?? 0
        return Progression.planDay(after: last, daysSinceLast: gap, sore: sore)
    }

    /// Sets or clears her daily limit. It applies to today and every day after it. Earlier days
    /// keep the limit they were walked under, so their targets, XP and the streak don't change.
    /// The same goes for today once walking has filled its card: the card stays as it was walked
    /// and the new limit starts with the next day. A card that only a limit filled is not kept
    /// that way, so a limit picked by mistake can be changed or taken off again.
    func setDailyLimit(_ minutes: Int?, now: Date = .now) {
        state.dailyLimitMinutes = minutes
        let today = calendar.startOfDay(for: now)
        if let i = state.days.firstIndex(where: { $0.date == today }),
           !state.days[i].targetMet || state.days[i].filledByLimit == true {
            applyLimit(minutes, at: i)
        }
        save()
    }

    /// Puts a limit on a record and notes whether the limit, not a walk, is what filled its card.
    private func applyLimit(_ minutes: Int?, at index: Int) {
        state.days[index].limitMinutes = minutes
        state.days[index].filledByLimit = state.days[index].targetMet ? true : nil
    }

    /// Called after a walk was removed or the plan day changed. A card that is not full was not
    /// filled by a limit, so a walk that fills it later keeps it. If it is today's card, it also
    /// takes the limit in use now: a limit changed while the card was full had been waiting.
    private func settleIfNoLongerFull(at index: Int, now: Date) {
        guard !state.days[index].targetMet else { return }
        state.days[index].filledByLimit = nil
        if state.days[index].date == calendar.startOfDay(for: now),
           state.days[index].limitMinutes != state.dailyLimitMinutes {
            applyLimit(state.dailyLimitMinutes, at: index)
        }
    }

    func startBout(now: Date = .now) {
        guard state.activeBoutStart == nil else { return }
        state.activeBoutStart = now
        state.timerChangedAt = now
        save()
    }

    /// A timer stopped sooner than this was a slip of the thumb, not a walk.
    static let shortestTimedBoutSeconds = Progression.shortestTimedBoutSeconds

    /// Stops the timer and records the walk. A timer stopped within a minute records nothing.
    func stopBout(now: Date = .now) {
        guard let start = state.activeBoutStart else { return }
        guard now.timeIntervalSince(start) >= Self.shortestTimedBoutSeconds else { return discardBout(now: now) }
        state.activeBoutStart = nil
        state.timerChangedAt = now
        add(Bout(start: start, end: now))
    }

    /// The moment the running timer starts to look forgotten, or nil with no timer running.
    /// `stopNeedsReview` is true after it.
    var timerReviewTime: Date? {
        state.activeBoutStart.map {
            Progression.timerReviewTime(start: $0, plannedWalkMinutes: plannedBoutMinutes(on: $0), calendar: calendar)
        }
    }

    /// False while the saved file exists but couldn't be opened yet (before the phone's first unlock).
    /// Nothing should change the state then: a save would set the unopened file aside.
    var isLoaded: Bool { !loadPending }

    /// Start of the calendar day holding this moment, in the store's calendar.
    func startOfDay(_ date: Date) -> Date { calendar.startOfDay(for: date) }

    /// True when the running timer looks forgotten, so Stop should ask before crediting it.
    func stopNeedsReview(now: Date = .now) -> Bool {
        guard let start = state.activeBoutStart else { return false }
        let startDay = calendar.startOfDay(for: start)
        // The walk is filed under the day it started, so that day's plan sets what is plausible.
        return Progression.timerNeedsReview(
            elapsedMinutes: now.timeIntervalSince(start) / 60,
            plannedWalkMinutes: plannedBoutMinutes(on: start),
            startedOnEarlierDay: startDay < calendar.startOfDay(for: now))
    }

    /// Stops the timer but credits only the given length, counted from when it started.
    /// A timer that ran under a minute records nothing here either.
    func stopBout(creditingMinutes minutes: Int, now: Date = .now) {
        guard let start = state.activeBoutStart else { return }
        guard minutes > 0, now.timeIntervalSince(start) >= Self.shortestTimedBoutSeconds else { return discardBout(now: now) }
        state.activeBoutStart = nil
        state.timerChangedAt = now
        add(Bout(start: start, end: start.addingTimeInterval(Double(minutes) * 60)))
    }

    /// Stops the timer without recording a walk.
    func discardBout(now: Date = .now) {
        guard state.activeBoutStart != nil else { return }
        state.activeBoutStart = nil
        state.timerChangedAt = now
        save()
    }

    /// Changes this morning's answer and works out today's plan day again. Today's walks stay.
    /// If that leaves a full card unfilled, it takes the limit in use now, as when a walk is deleted.
    /// Does nothing on the first day, when there was no check-in, even if a walk was since logged
    /// for the day before it.
    func changeCheckIn(sore: Bool, now: Date = .now) {
        let today = calendar.startOfDay(for: now)
        guard let i = state.days.firstIndex(where: { $0.date == today }),
              state.days[i].soreAtCheckIn != nil,
              previousRecord(before: state.days[i]) != nil else { return }
        state.days[i].soreAtCheckIn = sore
        recomputePlanDay(at: i)
        settleIfNoLongerFull(at: i, now: now)
        save()
    }

    /// For bouts done without the timer running. Returns the new bout's id.
    @discardableResult
    func logBout(minutes: Int, endingAt end: Date = .now) -> UUID {
        let bout = Bout(start: end.addingTimeInterval(-Double(minutes) * 60), end: end)
        add(bout)
        return bout.id
    }

    /// Removes a walk from whichever day holds it. A record that only a late log created, and
    /// that is now empty, goes with it, so the day reads as skipped again. If the walk was on the
    /// day before the latest one, the latest day's plan day is worked out again, as when adding.
    /// If today's card was full and is no longer, it takes the limit in use now: a limit changed
    /// after the card was filled had been waiting for the next day.
    func deleteBout(id: UUID, now: Date = .now) {
        guard let i = state.days.firstIndex(where: { day in day.bouts.contains { $0.id == id } }) else { return }
        let day = state.days[i].date
        let wasBeforeLatest = latestRecord.flatMap { previousRecord(before: $0) }?.date == day
        state.days[i].bouts.removeAll { $0.id == id }
        settleIfNoLongerFull(at: i, now: now)
        // A day with a check-in answer, the first day and the latest day were not made by a late log.
        // The earliest record is the first day, unless a walk was logged for the day before the
        // first day: then the first day is the record after it, the latest, with no answer either.
        let dates = state.days.map(\.date).sorted()
        let loggedBeforeTheFirstDay = dates.count == 2 && day == dates[0]
            && state.days.first { $0.date == dates[1] }?.soreAtCheckIn == nil
        if state.days[i].bouts.isEmpty, state.days[i].soreAtCheckIn == nil,
           day != dates.first || loggedBeforeTheFirstDay, day != dates.last {
            state.days.remove(at: i)
        }
        if wasBeforeLatest { recomputeLatestIfUnwalked() }
        save()
    }

    // MARK: - Suggested walks

    /// Time already accounted for: recorded walks, the one running now, and suggestions already answered.
    func claimedIntervals(now: Date = .now) -> [DateInterval] {
        var claimed = state.days.flatMap(\.bouts).map { DateInterval(start: $0.start, end: max($0.start, $0.end)) }
        if let start = state.activeBoutStart, start < now {
            claimed.append(DateInterval(start: start, end: now))
        }
        return claimed + (state.answeredSuggestions ?? [])
    }

    /// Credits a suggested walk as an ordinary bout.
    func accept(_ suggestion: WalkSuggestion) {
        add(Bout(start: suggestion.interval.start, end: suggestion.interval.end))
    }

    /// Stops a suggestion being offered again, whether it was declined or logged with different minutes.
    func markAnswered(_ suggestion: WalkSuggestion) {
        let recent = suggestion.interval.start.addingTimeInterval(-2 * 24 * 3600)
        state.answeredSuggestions = (state.answeredSuggestions ?? []).filter { $0.end > recent } + [suggestion.interval]
        save()
    }

    private func add(_ bout: Bout) {
        let day = calendar.startOfDay(for: bout.start)
        let latest = state.days.indices.max { state.days[$0].date < state.days[$1].date }
        if let i = state.days.firstIndex(where: { $0.date == day }) {
            state.days[i].bouts.append(bout)
        } else if let latest, day > state.days[latest].date {
            // No record for that day yet (e.g. logged before checking in): attach to the latest day.
            state.days[latest].bouts.append(bout)
        } else {
            // A skipped day logged afterwards gets its own record, on the plan day it would have had.
            let previous = state.days.filter { $0.date < day }.max { $0.date < $1.date }
            let gap = previous.map { calendar.dateComponents([.day], from: $0.date, to: day).day ?? 1 } ?? 0
            let planDay = Progression.planDay(after: previous, daysSinceLast: gap, sore: false)
            state.days.append(DayRecord(date: day, planDay: planDay, bouts: [bout],
                                        limitMinutes: state.dailyLimitMinutes))
        }
        recomputeLatestAfterWalk(on: day)
        save()
    }

    /// A walk logged late for the day before the latest one can change whether the latest day
    /// advances. Only while the latest day has no walks, recorded or running, so a target never
    /// moves under her feet. A timer left running from an earlier day doesn't count as a walk on it.
    private func recomputeLatestAfterWalk(on day: Date) {
        guard let latest = latestRecord, previousRecord(before: latest)?.date == day else { return }
        recomputeLatestIfUnwalked()
    }

    /// Works out the latest day's plan day again, unless it has a walk, recorded or running,
    /// or had no check-in.
    private func recomputeLatestIfUnwalked() {
        guard let latest = state.days.indices.max(by: { state.days[$0].date < state.days[$1].date }),
              state.days[latest].bouts.isEmpty,
              state.activeBoutStart.map({ calendar.startOfDay(for: $0) < state.days[latest].date }) ?? true,
              state.days[latest].soreAtCheckIn != nil else { return }
        recomputePlanDay(at: latest)
    }

    /// Sets a record's plan day from the record before it and its own check-in answer.
    private func recomputePlanDay(at index: Int) {
        let record = state.days[index]
        guard let previous = previousRecord(before: record) else { return }
        let gap = calendar.dateComponents([.day], from: previous.date, to: record.date).day ?? 1
        state.days[index].planDay = Progression.planDay(
            after: previous, daysSinceLast: gap, sore: record.soreAtCheckIn ?? false)
    }

    // MARK: - Persistence

    private func load() {
        guard FileManager.default.fileExists(atPath: url.path) else { return }  // first launch
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            // Not being able to open the file isn't proof it is bad, so it is tried again later.
            print("Walkies: couldn't open saved state: \(error)")
            loadPending = true
            return
        }
        do {
            state = try JSONDecoder().decode(GameState.self, from: data)
            reanchorDaysIfTheTimeZoneChanged()
        } catch {
            print("Walkies: couldn't read saved state: \(error)")
            setAsideUnreadableFile()
        }
    }

    /// A day is stored as the instant of midnight where it was recorded, which only matches a
    /// calendar day in that time zone. When the file was saved in another zone, each day is moved
    /// to midnight here on the same calendar date. Walks are instants and stay as they are.
    /// A file with no zone saved is left alone.
    private func reanchorDaysIfTheTimeZoneChanged() {
        guard let saved = state.timeZone, saved != calendar.timeZone.identifier,
              let zone = TimeZone(identifier: saved) else { return }
        var there = calendar
        there.timeZone = zone
        for i in state.days.indices {
            let date = there.dateComponents([.year, .month, .day], from: state.days[i].date)
            if let here = calendar.date(from: date) {
                state.days[i].date = calendar.startOfDay(for: here)
            }
        }
        state.timeZone = calendar.timeZone.identifier
    }

    /// Tries once more to open a file that couldn't be opened at launch. This runs when the app
    /// comes to the front, when the phone is unlocked. A file that still won't open is set aside.
    private func finishLoading() {
        guard loadPending else { return }
        loadPending = false
        load()
        if loadPending {
            loadPending = false
            setAsideUnreadableFile()
        }
    }

    /// Moves a save file that can't be read out of the way, so the next save doesn't destroy it.
    private func setAsideUnreadableFile() {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let folder = url.deletingLastPathComponent()
        let stamp = formatter.string(from: .now)
        let names = ["walkies-unreadable-\(stamp).json",
                     "walkies-unreadable-\(stamp)-\(UUID().uuidString).json"]
        for name in names {
            do {
                try FileManager.default.moveItem(at: url, to: folder.appendingPathComponent(name))
                print("Walkies: kept the unreadable file as \(name)")
                notice = .oldDataSetAside
                return
            } catch {
                print("Walkies: couldn't set the unreadable file aside as \(name): \(error)")
            }
        }
    }

    private func save() {
        if loadPending {
            // Never write over a file that was not read. Normally `startIfFirstLaunch` has dealt with it.
            loadPending = false
            setAsideUnreadableFile()
        }
        state.timeZone = calendar.timeZone.identifier
        do {
            try JSONEncoder().encode(state).write(to: url, options: .atomic)
            saveFailing = false
            if notice == .couldNotSave { notice = nil }
        } catch {
            print("Walkies: couldn't save state: \(error)")
            // Only once she has been told. If another notice is up, the next failed save says it.
            if !saveFailing, notice == nil {
                notice = .couldNotSave
                saveFailing = true
            }
        }
    }
}

#if DEBUG
extension Store {
    /// Seeded state for screenshots and previews. Writes to a temporary file.
    static func demo(_ scenario: String, now: Date = .now) -> Store {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("walkies-demo-\(UUID().uuidString).json")
        let calendar = Calendar.current
        let store = Store(url: url, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        // The "Your walking" scenarios open that sheet over data another scenario already seeds.
        let scenario = switch scenario {
        case "gains-soon": "mid"
        case "gains-first": "first"
        case _ where scenario.hasPrefix("gains"): "steady"
        default: scenario
        }

        func bouts(_ minutes: [Int], lastEnding end: Date) -> [Bout] {
            minutes.reversed().enumerated().map { index, length in
                let finish = end.addingTimeInterval(-Double(index) * 2 * 3600)
                return Bout(start: finish.addingTimeInterval(-Double(length) * 60), end: finish)
            }
        }
        func past(_ daysAgo: Int, planDay: Int, _ minutes: [Int]) -> DayRecord {
            let date = calendar.date(byAdding: .day, value: -daysAgo, to: today)!
            return DayRecord(date: date, planDay: planDay,
                             bouts: bouts(minutes, lastEnding: date.addingTimeInterval(15 * 3600)),
                             soreAtCheckIn: false)
        }

        /// A full card every day, one plan day per calendar day, ending yesterday.
        func fullCards(through last: Int) -> [DayRecord] {
            (1...last).map { planDay in
                let plan = Plan.plan(for: planDay)
                return past(last - planDay + 1, planDay: planDay,
                            Array(repeating: plan.boutMinutes, count: plan.bouts))
            }
        }

        // Life after the table: "graduate" fills the table's last day, "ramp" is two days past it
        // and still growing, "steady" is a month into the cap. "ramp-done" is a full card on the
        // ramp's last day and "steady-done" a full card at the cap. "checkin-steady" is the
        // morning check-in at the cap, where the answer no longer changes the target.
        let tableDays = Plan.current.table.count
        let steadyDay = Plan.current.firstSteadyDay + 30
        func fullCard(_ planDay: Int) -> [Int] {
            Array(repeating: Plan.plan(for: planDay).boutMinutes, count: Plan.plan(for: planDay).bouts)
        }
        let longRun: (planDay: Int, walked: [Int])? = switch scenario {
        case "graduate": (tableDays, fullCard(tableDays))
        case "ramp": (tableDays + 2, [Plan.plan(for: tableDays + 2).boutMinutes, 35])
        case "ramp-done": (Plan.current.firstSteadyDay - 1, fullCard(Plan.current.firstSteadyDay - 1))
        case "steady": (steadyDay, [60, 60])
        case "steady-done": (steadyDay, fullCard(steadyDay))
        case "checkin-steady": (steadyDay, [])
        default: nil
        }

        // "repeat" is a morning after a card that wasn't filled, so today is the same plan day again.
        var days: [DayRecord] = if let longRun { fullCards(through: longRun.planDay - 1) } else if scenario == "repeat" { [
            past(5, planDay: 1, [20, 20]),
            past(4, planDay: 2, [20, 20, 20]),
            past(3, planDay: 3, [25, 25, 25]),
            past(2, planDay: 4, [30, 30]),
            past(1, planDay: 5, [30, 22]),
        ] } else { [
            past(5, planDay: 1, [20, 8]),
            past(4, planDay: 1, [20, 20]),
            past(3, planDay: 2, [20, 20, 20]),
            past(2, planDay: 3, [25, 25, 25]),
            past(1, planDay: 4, [30, 30]),
        ] }
        let walked: [Int]
        switch scenario {
        case "fresh", "overrun", "timer", "repeat", "first": walked = []
        // The target met in fewer walks than planned: two long walks fill all three stamps.
        case "done-early": walked = [45, 45]
        case "walking": walked = [30]
        case "limit": walked = [20, 13]
        case "done": walked = [30, 31, 30]
        default: walked = longRun?.walked ?? [30, 22]
        }
        // "first" is the very first day: Day 1 with no check-in and nothing before it.
        if scenario == "first" {
            days = [DayRecord(date: today, planDay: 1)]
        } else if scenario != "checkin", scenario != "checkin-steady" {
            // The check-in scenarios leave today without a record, so the morning check-in shows.
            days.append(DayRecord(date: today, planDay: longRun?.planDay ?? 5,
                                  bouts: bouts(walked, lastEnding: now.addingTimeInterval(-3600)),
                                  soreAtCheckIn: false,
                                  limitMinutes: scenario == "limit" ? 60 : nil))
        }
        // "limit" is the same morning with a 60-minute daily limit set today.
        if scenario == "limit" { store.state.dailyLimitMinutes = 60 }
        store.state.days = days
        switch scenario {
        case "walking": store.state.activeBoutStart = now.addingTimeInterval(-12 * 60)
        // A timer left running for three hours. "timer" also opens the sheet that corrects it.
        case "overrun", "timer": store.state.activeBoutStart = now.addingTimeInterval(-182 * 60)
        default: store.state.activeBoutStart = nil
        }
        return store
    }

    /// Health's daily steps for a demo launch, so no demo touches HealthKit. The "gains" scenarios
    /// each show one state of the "Your walking" sheet; every other scenario has no steps.
    static func demoDailySteps(_ scenario: String, now: Date = .now) -> [Date: Int] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        // Typical days before the first Walkies day and since it. Nil leaves that side empty.
        let typical: (before: Int?, since: Int?)
        switch scenario {
        case "gains": typical = (4_200, 6_900)
        case "gains-small": typical = (4_200, 4_800)
        case "gains-flat": typical = (4_200, 4_400)
        case "gains-down": typical = (6_000, 4_200)
        case "gains-soon": typical = (4_200, 6_500)
        case "gains-first": typical = (4_200, nil)
        case "gains-nohistory": typical = (nil, 7_400)
        default: return [:]
        }
        guard let start = demo(scenario, now: now).state.days.map(\.date).min() else { return [:] }
        // Ordinary days around the typical one, with a long day each week.
        let spread = [-800, -300, 0, 0, 0, 400, 1_200]
        var steps: [Date: Int] = [:]
        func fill(_ typical: Int?, from first: Date, until end: Date) {
            guard let typical else { return }
            var day = first, index = 0
            while day < end {
                steps[day] = typical + spread[index % spread.count]
                index += 1
                day = calendar.date(byAdding: .day, value: 1, to: day)!
            }
        }
        fill(typical.before, from: calendar.date(byAdding: .day, value: -WalkingGains.windowDays, to: start)!, until: start)
        fill(typical.since, from: start, until: today)
        return steps
    }
}
#endif
