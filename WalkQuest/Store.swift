import Foundation
import Observation

/// App state, persisted as one JSON file in Application Support.
@Observable
final class Store {
    private(set) var state = GameState()

    private let url: URL
    private let calendar: Calendar

    init(url: URL = Store.defaultURL, calendar: Calendar = .current) {
        self.url = url
        self.calendar = calendar
        load()
    }

    static var defaultURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("walkquest.json")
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

    /// True when today has no record yet and there's history to check in against.
    func needsCheckIn(now: Date = .now) -> Bool {
        todayRecord(now: now) == nil && !state.days.isEmpty
    }

    /// Minutes today, including a bout that's running right now.
    func minutesToday(now: Date = .now) -> Double {
        let done = todayRecord(now: now)?.minutes ?? 0
        guard let start = state.activeBoutStart else { return done }
        return done + max(0, now.timeIntervalSince(start) / 60)
    }

    var totalXP: Int { Progression.totalXP(state.days) }
    var level: Int { Progression.level(forXP: totalXP) }
    func streak(now: Date = .now) -> Int {
        Progression.streak(state.days, today: now, calendar: calendar)
    }

    // MARK: - Actions

    /// On first launch there's nothing to check in against, so start at Day 1.
    func startIfFirstLaunch(now: Date = .now) {
        guard state.days.isEmpty else { return }
        state.days.append(DayRecord(date: calendar.startOfDay(for: now), planDay: 1))
        save()
    }

    func checkIn(sore: Bool, now: Date = .now) {
        guard todayRecord(now: now) == nil else { return }
        let today = calendar.startOfDay(for: now)
        let last = state.days.max { $0.date < $1.date }
        let gap = last.map { calendar.dateComponents([.day], from: $0.date, to: today).day ?? 1 } ?? 0
        let planDay = Progression.planDay(after: last, daysSinceLast: gap, sore: sore)
        state.days.append(DayRecord(date: today, planDay: planDay, soreAtCheckIn: sore))
        save()
    }

    func startBout(now: Date = .now) {
        guard state.activeBoutStart == nil else { return }
        state.activeBoutStart = now
        save()
    }

    func stopBout(now: Date = .now) {
        guard let start = state.activeBoutStart else { return }
        state.activeBoutStart = nil
        add(Bout(start: start, end: now))
    }

    /// For bouts done without the timer running.
    func logBout(minutes: Int, endingAt end: Date = .now) {
        add(Bout(start: end.addingTimeInterval(-Double(minutes) * 60), end: end))
    }

    func deleteBout(id: UUID) {
        for i in state.days.indices {
            state.days[i].bouts.removeAll { $0.id == id }
        }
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
            state.days.append(DayRecord(date: day, planDay: planDay, bouts: [bout]))
        }
        save()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: url) else { return }
        do {
            state = try JSONDecoder().decode(GameState.self, from: data)
        } catch {
            print("WalkQuest: couldn't decode saved state: \(error)")
        }
    }

    private func save() {
        do {
            try JSONEncoder().encode(state).write(to: url, options: .atomic)
        } catch {
            print("WalkQuest: couldn't save state: \(error)")
        }
    }
}

#if DEBUG
extension Store {
    /// Seeded state for screenshots and previews. Writes to a temporary file.
    static func demo(_ scenario: String, now: Date = .now) -> Store {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("walkquest-demo-\(UUID().uuidString).json")
        let store = Store(url: url)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)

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

        var days = [
            past(5, planDay: 1, [20, 8]),
            past(4, planDay: 1, [20, 20]),
            past(3, planDay: 2, [20, 20, 20]),
            past(2, planDay: 3, [25, 25, 25]),
            past(1, planDay: 4, [30, 30]),
        ]
        let walked: [Int]
        switch scenario {
        case "fresh": walked = []
        case "walking": walked = [30]
        case "done": walked = [30, 31, 30]
        default: walked = [30, 22]
        }
        days.append(DayRecord(date: today, planDay: 5,
                              bouts: bouts(walked, lastEnding: now.addingTimeInterval(-3600)),
                              soreAtCheckIn: false))
        store.state.days = days
        store.state.activeBoutStart = scenario == "walking" ? now.addingTimeInterval(-12 * 60) : nil
        return store
    }
}
#endif
