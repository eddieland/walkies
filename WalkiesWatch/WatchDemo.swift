import Foundation

/// Debug builds of the watch app can launch with `-demo mid|walking|overrun|done|checkin|checkin-steady|stale|waiting|none|faces`
/// to show a seeded snapshot instead of the phone's. A demo never sends anything to the phone:
/// taps change only what is drawn. `mid` is Day 5 with two walks in, `walking` has a timer running
/// for 12 minutes, `overrun` a timer left running for three hours (Stop asks), `done` a full card,
/// `checkin` the morning question, `checkin-steady` that question at the cap, `stale` yesterday's
/// snapshot (the phone hasn't sent today's), `waiting` `mid` with a Start not yet answered by the
/// phone, `none` a watch that has never heard from the phone, and `faces` the complication's faces
/// in every family (see ComplicationGallery).
/// `-theme girlyPop|tealInk` shows a look without the phone choosing it. Always off in release builds.
enum WatchDemo {
    static var look: Look? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "theme").flatMap(Look.init(rawValue:))
        #else
        nil
        #endif
    }

    static var scenario: String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "demo")
        #else
        nil
        #endif
    }

    #if DEBUG
    static func model(_ scenario: String, now: Date = .now) -> WatchModel {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)

        func bouts(_ minutes: [Int]) -> [Bout] {
            minutes.reversed().enumerated().map { index, length in
                let end = now.addingTimeInterval(-3600 - Double(index) * 2 * 3600)
                return Bout(start: end.addingTimeInterval(-Double(length) * 60), end: end)
            }
        }
        func snapshot(planDay: Int, walked: [Int], timerMinutesAgo: Double? = nil) -> WatchSnapshot {
            let record = DayRecord(date: today, planDay: planDay, bouts: bouts(walked), soreAtCheckIn: false)
            let start = timerMinutesAgo.map { now.addingTimeInterval(-$0 * 60) }
            return WatchSnapshot(
                madeAt: now, day: today, today: record, dayLabel: record.dayLabel, activeBoutStart: start,
                timerReviewTime: start.map {
                    Progression.timerReviewTime(start: $0, plannedWalkMinutes: record.plan.boutMinutes, calendar: calendar)
                },
                checkIn: nil, streak: 4, level: 3, look: nil, handled: [])
        }
        func checkIn(latest: Int, canChange: Bool) -> WatchSnapshot {
            WatchSnapshot(madeAt: now, day: today, today: nil, dayLabel: nil, activeBoutStart: nil, timerReviewTime: nil,
                          checkIn: .init(fineDay: canChange ? latest + 1 : latest, soreDay: latest, limitMinutes: nil,
                                         canChangeTarget: canChange, latestPlanDay: latest),
                          streak: 4, level: 3, look: nil, handled: [])
        }

        switch scenario {
        case "none": return WatchModel(demo: nil)
        case "walking": return WatchModel(demo: snapshot(planDay: 5, walked: [30], timerMinutesAgo: 12))
        case "overrun": return WatchModel(demo: snapshot(planDay: 5, walked: [], timerMinutesAgo: 182))
        case "done": return WatchModel(demo: snapshot(planDay: 5, walked: [30, 31, 30]))
        case "checkin": return WatchModel(demo: checkIn(latest: 4, canChange: true))
        case "checkin-steady": return WatchModel(demo: checkIn(latest: Plan.current.firstSteadyDay + 30, canChange: false))
        case "stale":
            var old = snapshot(planDay: 4, walked: [30, 30])
            old.day = calendar.date(byAdding: .day, value: -1, to: today) ?? today
            old.today?.date = old.day
            return WatchModel(demo: old)
        case "waiting":
            let start = WatchCommand(action: .start, tappedAt: now.addingTimeInterval(-40))
            return WatchModel(demo: snapshot(planDay: 5, walked: [30, 22]), pending: [start])
        default: return WatchModel(demo: snapshot(planDay: 5, walked: [30, 22]))
        }
    }
    #endif
}
