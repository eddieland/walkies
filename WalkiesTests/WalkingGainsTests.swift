import XCTest
@testable import Walkies

final class WalkingGainsTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    /// The start of the day `day` days from the first Walkies day (day 0).
    private func at(_ day: Int) -> Date {
        calendar.date(byAdding: .day, value: day, to: calendar.startOfDay(for: base))!
    }

    private func record(_ day: Int, minutes: [Double] = [30]) -> DayRecord {
        // One after another with a minute between, so no two walks share time.
        var start = at(day).addingTimeInterval(9 * 3600)
        return DayRecord(date: at(day), planDay: 1, bouts: minutes.map { length in
            defer { start = start.addingTimeInterval((length + 1) * 60) }
            return Bout(start: start, end: start.addingTimeInterval(length * 60))
        })
    }

    /// Steps for a run of days: `steps(-28..<0, 4_000)`.
    private func steps(_ days: Range<Int>, _ count: Int) -> [Date: Int] {
        Dictionary(uniqueKeysWithValues: days.map { (at($0), count) })
    }

    private func steps(_ counts: [Int], from first: Int) -> [Date: Int] {
        Dictionary(uniqueKeysWithValues: counts.enumerated().map { (at(first + $0.offset), $0.element) })
    }

    /// One walked day at day 0 unless told otherwise, seen at noon on day `today`.
    private func summary(_ dailySteps: [Date: Int]?, today: Int, days: [DayRecord]? = nil) -> WalkingGains.Summary {
        WalkingGains.summary(.init(days: days ?? [record(0)], dailySteps: dailySteps,
                                   now: at(today).addingTimeInterval(12 * 3600), calendar: calendar))
    }

    private func merged(_ parts: [Date: Int]...) -> [Date: Int] {
        parts.reduce(into: [:]) { $0.merge($1) { $1 } }
    }

    // MARK: - Windows

    func testNilStepsIsLoadingAndEmptyIsNoSteps() {
        XCTAssertEqual(summary(nil, today: 10).steps, .loading)
        XCTAssertEqual(summary([:], today: 10).steps, .noSteps)
    }

    func testNoDaysHasNoStartAndNoBenefits() {
        let none = summary(steps(-28..<10, 5_000), today: 10, days: [])
        XCTAssertNil(none.start)
        XCTAssertEqual(none.steps, .noSteps)
        XCTAssertEqual(none.benefits, [])
        XCTAssertEqual(none.totalMinutes, 0)
        XCTAssertEqual(summary(nil, today: 10, days: []).steps, .loading)
    }

    func testStartIsTheEarliestDay() {
        let result = summary([:], today: 10, days: [record(3), record(0), record(5)])
        XCTAssertEqual(result.start, at(0))
    }

    func testTodayIsNeverCounted() {
        // Six full days since the start and a huge partial today. Counting today would make
        // seven days and a verdict.
        let read = merged(steps(-28..<0, 4_000), steps(0..<6, 6_000), [at(6): 90_000])
        XCTAssertEqual(summary(read, today: 6).steps, .tooSoon(before: 4_000, soFar: 6_000, daysCounted: 6))
        // One full day and today: counting today would give the mean of the two, 48,000.
        XCTAssertEqual(summary(merged(steps(-28..<0, 4_000), [at(0): 6_000, at(1): 90_000]), today: 1).steps,
                       .tooSoon(before: 4_000, soFar: 6_000, daysCounted: 1))
    }

    func testTheStartDayIsInTheSinceWindowAndNotTheBeforeOne() {
        // The start day is the seventh counted day since: without it there is no verdict.
        let read = merged(steps(-28..<0, 4_000), steps(0..<7, 6_000))
        XCTAssertEqual(summary(read, today: 7).steps, .up(before: 4_000, lately: 6_000))
        var without = read
        without[at(0)] = nil
        XCTAssertEqual(summary(without, today: 7).steps, .tooSoon(before: 4_000, soFar: 6_000, daysCounted: 6))
        // Six days before plus the start day is still six before.
        let short = merged(steps(-6..<0, 4_000), steps(0..<7, 6_000))
        XCTAssertEqual(summary(short, today: 7).steps, .noHistory(lately: 6_000))
    }

    func testTheBeforeWindowIsTwentyEightDays() {
        // Day -29 is outside it, day -28 is inside.
        let outside = merged(steps(-40..<(-28), 9_000), steps(-6..<0, 4_000), steps(0..<7, 6_000))
        XCTAssertEqual(summary(outside, today: 7).steps, .noHistory(lately: 6_000))
        let inside = merged([at(-28): 4_000], steps(-6..<0, 4_000), steps(0..<7, 6_000))
        XCTAssertEqual(summary(inside, today: 7).steps, .up(before: 4_000, lately: 6_000))
    }

    func testTheSinceWindowIsCappedAtTheLatestTwentyEightDays() {
        // Thirty low days, then 28 higher ones. On day 58 only the latest 28 (days 30...57) count.
        // Counting every day since the start would make the low days the majority: about the same.
        let read = merged(steps(-28..<0, 4_000), steps(0..<30, 4_000), steps(30..<58, 8_000))
        let result = summary(read, today: 58)
        XCTAssertEqual(result.steps, .up(before: 4_000, lately: 8_000))
        XCTAssertTrue(result.latelyIsCapped)
    }

    func testTheEdgeOfTheSinceWindow() {
        // On day 58 the window is days 30...57: day 30 is its first day and day 29 is outside.
        let before = steps(-28..<0, 4_000)
        let inside = merged(before, steps(30..<37, 8_000))
        XCTAssertEqual(summary(inside, today: 58).steps, .up(before: 4_000, lately: 8_000))
        var withoutFirst = inside
        withoutFirst[at(30)] = nil
        XCTAssertEqual(summary(withoutFirst, today: 58).steps,
                       .tooSoon(before: 4_000, soFar: 8_000, daysCounted: 6))
        // Day 29 does not make up for it.
        withoutFirst[at(29)] = 8_000
        XCTAssertEqual(summary(withoutFirst, today: 58).steps,
                       .tooSoon(before: 4_000, soFar: 8_000, daysCounted: 6))
        // A day later day 30 has left the window too.
        XCTAssertEqual(summary(inside, today: 59).steps, .tooSoon(before: 4_000, soFar: 8_000, daysCounted: 6))
    }

    func testLatelyIsCappedOnlyPastTwentyEightDays() {
        XCTAssertFalse(summary([:], today: 28).latelyIsCapped)
        XCTAssertTrue(summary([:], today: 29).latelyIsCapped)
        XCTAssertFalse(summary([:], today: 0).latelyIsCapped)
    }

    func testZeroAndMissingDaysAreDropped() {
        // Seven real days and many zeros before: the zeros are not counted as zero.
        var read = merged(steps(-28..<(-7), 0), steps(-7..<0, 4_000), steps(0..<7, 6_000))
        XCTAssertEqual(summary(read, today: 7).steps, .up(before: 4_000, lately: 6_000))
        // A zero since the start leaves six counted days.
        read[at(3)] = 0
        XCTAssertEqual(summary(read, today: 7).steps, .tooSoon(before: 4_000, soFar: 6_000, daysCounted: 6))
    }

    func testSevenCountedDaysAreNeededOnEachSide() {
        let since = steps(0..<10, 6_000)
        XCTAssertEqual(summary(merged(steps(-6..<0, 4_000), since), today: 10).steps, .noHistory(lately: 6_000))
        XCTAssertEqual(summary(merged(steps(-7..<0, 4_000), since), today: 10).steps, .up(before: 4_000, lately: 6_000))
        // Too little on both sides: there is no lately figure either.
        XCTAssertEqual(summary(merged(steps(-6..<0, 4_000), steps(0..<6, 6_000)), today: 10).steps,
                       .noHistory(lately: nil))
        // Before is fine, nothing since yet (the first day).
        XCTAssertEqual(summary(steps(-28..<0, 4_000), today: 0).steps,
                       .tooSoon(before: 4_000, soFar: nil, daysCounted: 0))
        // Steps since only.
        XCTAssertEqual(summary(since, today: 10).steps, .noHistory(lately: 6_000))
    }

    // MARK: - The figure

    func testMedianWithOddAndEvenCounts() {
        XCTAssertEqual(WalkingGains.typical([3_000, 9_000, 5_000]), 5_000)
        XCTAssertEqual(WalkingGains.typical([3_000, 4_000, 5_000, 9_000]), 4_500)
        XCTAssertEqual(WalkingGains.typical([7_000]), 7_000)
        XCTAssertNil(WalkingGains.typical([]))
    }

    func testMedianIgnoresOutlierDays() {
        // One hike and one day in bed don't move a typical day.
        let before = steps([4_000, 4_100, 4_200, 4_200, 4_300, 30_000, 150], from: -7)
        let read = merged(before, steps(0..<7, 6_000))
        XCTAssertEqual(summary(read, today: 7).steps, .up(before: 4_200, lately: 6_000))
    }

    func testFiguresAreRoundedToTheNearestHundred() {
        XCTAssertEqual(WalkingGains.typical([4_249]), 4_200)
        XCTAssertEqual(WalkingGains.typical([4_250]), 4_300)
        XCTAssertEqual(WalkingGains.typical([4_251, 4_350]), 4_300)
    }

    func testTheDifferenceComesFromTheRoundedFigures() {
        // 4,249 and 6,951 are 2,702 apart; the screen shows 4,200 and 7,000, so it says 2,800.
        let result = summary(merged(steps(-28..<0, 4_249), steps(0..<7, 6_951)), today: 7)
        XCTAssertEqual(result.steps, .up(before: 4_200, lately: 7_000))
        XCTAssertEqual(WalkingGains.stepsLine(result), "About 2,800 more steps on a typical day than before you started.")
    }

    // MARK: - Up, flat, down

    private func verdict(before: Int, lately: Int) -> WalkingGains.Steps {
        summary(merged(steps(-28..<0, before), steps(0..<7, lately)), today: 7).steps
    }

    func testTheFlatBandHasAFloorOfFiveHundred() {
        XCTAssertEqual(verdict(before: 3_000, lately: 3_400), .flat(before: 3_000, lately: 3_400))
        XCTAssertEqual(verdict(before: 3_000, lately: 3_500), .up(before: 3_000, lately: 3_500))
        XCTAssertEqual(verdict(before: 3_000, lately: 2_600), .flat(before: 3_000, lately: 2_600))
        XCTAssertEqual(verdict(before: 3_000, lately: 2_500), .down(before: 3_000, lately: 2_500))
    }

    func testTheFlatBandIsTenPercentOfALargeBefore() {
        XCTAssertEqual(verdict(before: 9_000, lately: 9_800), .flat(before: 9_000, lately: 9_800))
        XCTAssertEqual(verdict(before: 9_000, lately: 9_900), .up(before: 9_000, lately: 9_900))
        XCTAssertEqual(verdict(before: 9_000, lately: 8_200), .flat(before: 9_000, lately: 8_200))
        XCTAssertEqual(verdict(before: 9_000, lately: 8_100), .down(before: 9_000, lately: 8_100))
    }

    func testADaylightSavingChangeInsideAWindow() {
        // New York put its clocks forward on 14 March 2027, so that day is 23 hours long.
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        // The change falls in a before window of exactly seven counted days, 10 to 16 March.
        let start = calendar.date(from: DateComponents(year: 2027, month: 3, day: 17))!
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: start)! }
        var read: [Date: Int] = [:]
        for offset in -7..<0 { read[day(offset)] = 4_000 }
        for offset in 0..<7 { read[day(offset)] = 6_000 }
        let bout = Bout(start: start.addingTimeInterval(3600), end: start.addingTimeInterval(5400))
        let input = WalkingGains.Input(days: [DayRecord(date: start, planDay: 1, bouts: [bout])],
                                       dailySteps: read, now: day(7).addingTimeInterval(3600), calendar: calendar)
        // Stepping back by 24 hours would skip 14 March, leave six counted days and give no verdict.
        XCTAssertEqual(WalkingGains.summary(input).steps, .up(before: 4_000, lately: 6_000))
        XCTAssertEqual(WalkingGains.summary(input).weekMinutes, 0)   // the week on day 7 is days 1...7
    }

    // MARK: - Minutes

    func testTotalsAndDaysWalked() {
        let days = [record(0, minutes: [20.5, 10.9]), record(1, minutes: []), record(2, minutes: [45])]
        let result = summary(nil, today: 2, days: days)
        XCTAssertEqual(result.totalMinutes, 76)   // 76.4, rounded down
        XCTAssertEqual(result.daysWalked, 2)
    }

    func testWeekMinutesCoverTheSevenDaysEndingToday() {
        let days = [record(0, minutes: [100]), record(1, minutes: [30]), record(7, minutes: [20])]
        // On day 7 the week is days 1...7.
        XCTAssertEqual(summary(nil, today: 7, days: days).weekMinutes, 50)
        // On day 6 it is days 0...6.
        XCTAssertEqual(summary(nil, today: 6, days: days).weekMinutes, 130)
    }

    // MARK: - Rows

    private typealias Effort = WalkingGains.Effort

    private func rows(_ steps: WalkingGains.Steps = .loading, _ effort: Effort = Effort(walks: 1)) -> [WalkingGains.Benefit] {
        WalkingGains.benefits(steps: steps, effort: effort)
    }

    private func ids(_ steps: WalkingGains.Steps = .loading, _ effort: Effort = Effort(walks: 1)) -> [String] {
        rows(steps, effort).map(\.id)
    }

    private func figure(_ id: String, _ steps: WalkingGains.Steps = .loading, _ effort: Effort = Effort(walks: 1)) -> String? {
        rows(steps, effort).first { $0.id == id }?.figure
    }

    func testTheStepGainRowAtItsEdges() {
        XCTAssertEqual(ids(.up(before: 4_000, lately: 4_499)), [])
        XCTAssertEqual(ids(.up(before: 4_000, lately: 4_500)), ["steps-500"])
        XCTAssertEqual(ids(.up(before: 4_000, lately: 4_999)), ["steps-500"])
        XCTAssertEqual(ids(.up(before: 3_900, lately: 4_900)), ["steps-1000"])
        // Only when up.
        XCTAssertEqual(ids(.flat(before: 4_000, lately: 4_400)), [])
        XCTAssertEqual(ids(.noHistory(lately: 4_900)), [])
    }

    func testTheStepGainRowWords() {
        let large = rows(.up(before: 4_200, lately: 6_900)).first!
        XCTAssertEqual(large.figure, "+2,700 steps a day")
        // The bars above already give both figures, so the row does not repeat them.
        XCTAssertEqual(large.text, "Across large studies, people who take about 1,000 more steps a day than others have around a 15% lower risk of dying early. The link is strongest from a low start and doesn't multiply up.")
        XCTAssertEqual(large.source, "Banach and others, European Journal of Preventive Cardiology, 2023")
        let small = rows(.up(before: 4_200, lately: 4_800)).first!
        XCTAssertEqual(small.figure, "+600 steps a day")
        XCTAssertEqual(small.text, "Across large studies, people who take about 500 more steps a day than others have around a 7% lower risk of dying from heart disease.")
        XCTAssertEqual(small.source, large.source)
    }

    func testTheSevenThousandRowAtItsEdge() {
        XCTAssertEqual(figure("steps-7000", .flat(before: 6_800, lately: 6_999)), nil)
        XCTAssertEqual(figure("steps-7000", .up(before: 6_000, lately: 7_000)), "Past 7,000 a day")
        XCTAssertEqual(figure("steps-7000", .up(before: 6_999, lately: 8_000)), "Past 7,000 a day")
        // Already there before, or no before figure: her own figure, not a crossing.
        XCTAssertEqual(figure("steps-7000", .up(before: 7_000, lately: 8_000)), "About 8,000 a day")
        XCTAssertEqual(figure("steps-7000", .flat(before: 7_000, lately: 7_400)), "About 7,400 a day")
        XCTAssertEqual(figure("steps-7000", .flat(before: 7_200, lately: 7_000)), "About 7,000 a day")
        // A gap inside the flat band is "about the same" in the sentence above, so never "Past".
        XCTAssertEqual(figure("steps-7000", .flat(before: 6_600, lately: 7_000)), "About 7,000 a day")
        XCTAssertEqual(figure("steps-7000", .down(before: 9_000, lately: 7_400)), "About 7,400 a day")
        XCTAssertEqual(figure("steps-7000", .noHistory(lately: 7_400)), "About 7,400 a day")
        XCTAssertEqual(ids(.noHistory(lately: nil)), [])
        XCTAssertEqual(ids(.tooSoon(before: 4_000, soFar: 9_000, daysCounted: 3)), [])
        let row = rows(.noHistory(lately: 7_400)).first!
        XCTAssertEqual(row.text, "People who average around 7,000 steps a day, compared with around 2,000, have been found to have lower rates of early death, heart disease, type 2 diabetes, dementia and depressive symptoms.")
        XCTAssertEqual(row.source, "Ding and others, The Lancet Public Health, 2025")
    }

    func testTheFiveThousandRowAtItsEdges() {
        // `benefits` takes the state as given, so these small gaps stand for an up past the band.
        XCTAssertEqual(ids(.up(before: 4_600, lately: 4_999)), [])
        XCTAssertEqual(figure("steps-5000", .up(before: 4_600, lately: 5_000)), "Past 5,000 a day")
        XCTAssertEqual(figure("steps-5000", .up(before: 4_000, lately: 6_999)), "Past 5,000 a day")
        // Seven thousand takes its place: one steps-level row at most.
        XCTAssertEqual(ids(.up(before: 4_000, lately: 7_000)), ["steps-1000", "steps-7000"])
        // Only a crossing: a before figure already at 5,000, or none at all, gets nothing.
        XCTAssertEqual(ids(.up(before: 5_000, lately: 5_400)), [])
        XCTAssertEqual(ids(.up(before: 4_900, lately: 5_300)), ["steps-5000"])
        XCTAssertEqual(ids(.noHistory(lately: 6_000)), [])
        // "About the same" is not a crossing, whatever side of 5,000 the two figures fall.
        XCTAssertEqual(ids(.flat(before: 4_800, lately: 5_200)), [])
        XCTAssertEqual(ids(.down(before: 4_900, lately: 5_000)), [])
        let row = rows(.up(before: 4_900, lately: 5_300)).first!
        XCTAssertEqual(row.text, "For early death, heart disease, dementia and falls, the link with steps is steepest on the way up to about 5,000 to 7,000 a day. Steps beyond that are still linked to lower risk, only more gently.")
        XCTAssertEqual(row.source, "Ding and others, The Lancet Public Health, 2025")
    }

    func testTheTimeWalkedRow() {
        XCTAssertEqual(ids(.loading, Effort(totalMinutes: 59, walks: 1)), [])
        XCTAssertEqual(figure("minutes", .loading, Effort(totalMinutes: 60, walks: 1)), "1 hour walked")
        XCTAssertEqual(figure("minutes", .loading, Effort(totalMinutes: 119, walks: 1)), "1 hour walked")
        XCTAssertEqual(figure("minutes", .loading, Effort(totalMinutes: 1_240, walks: 1)), "20 hours walked")
        XCTAssertEqual(figure("minutes", .loading, Effort(totalMinutes: 60_000, walks: 1)), "1,000 hours walked")
    }

    func testTheRegularDaysRow() {
        XCTAssertEqual(ids(.loading, Effort(walks: 2, daysLast7: 2)), [])
        XCTAssertEqual(figure("days", .loading, Effort(walks: 3, daysLast7: 3)), "Walked on 3 of the last 7 days")
        XCTAssertEqual(figure("days", .loading, Effort(walks: 4, daysLast7: 6)), "Walked on 6 of the last 7 days")
        XCTAssertEqual(figure("days", .loading, Effort(walks: 4, daysLast7: 7)), "Walked on all 7 of the last 7 days")
        // In the first week only the days since the start are counted.
        XCTAssertEqual(figure("days", .loading, Effort(walks: 6, daysLast7: 6, recentDays: 6)), "Walked on all 6 of your first 6 days")
        XCTAssertEqual(figure("days", .loading, Effort(walks: 4, daysLast7: 4, recentDays: 6)), "Walked on 4 of your first 6 days")
        XCTAssertEqual(figure("days", .loading, Effort(walks: 3, daysLast7: 3, recentDays: 3)), "Walked on all 3 of your first 3 days")
    }

    func testTheRegularDaysRowCountsNoDayBeforeTheStart() {
        // Started on day 0, seen on day 5: six Walkies days, all walked.
        let six = summary([:], today: 5, days: (0...5).map { record($0) })
        XCTAssertEqual(six.benefits.first { $0.id == "days" }?.figure, "Walked on all 6 of your first 6 days")
        // Day 6 is the seventh day: the last 7 days are all Walkies days.
        let seven = summary([:], today: 6, days: (0...6).map { record($0) })
        XCTAssertEqual(seven.benefits.first { $0.id == "days" }?.figure, "Walked on all 7 of the last 7 days")
        // Later on a day off is a day off, said only as a count.
        let later = summary([:], today: 20, days: (14...20).filter { $0 != 16 }.map { record($0) } + [record(0)])
        XCTAssertEqual(later.benefits.first { $0.id == "days" }?.figure, "Walked on 6 of the last 7 days")
    }

    func testTheWalksRowIsTodaysWalks() {
        XCTAssertEqual(ids(.loading, Effort(walks: 40, walksToday: 1)), [])
        XCTAssertEqual(figure("walks", .loading, Effort(walks: 40, walksToday: 2)), "2 walks today")
        XCTAssertEqual(figure("walks", .loading, Effort(walks: 4_000, walksToday: 1_200)), "1,200 walks today")
        // From the summary: walks on earlier days do not count.
        let days = (0..<10).map { record($0, minutes: [30, 30, 30]) } + [record(10, minutes: [20])]
        XCTAssertFalse(summary([:], today: 10, days: days).benefits.map(\.id).contains("walks"))
        let two = (0..<10).map { record($0, minutes: [30, 30, 30]) } + [record(10, minutes: [20, 20])]
        XCTAssertEqual(summary([:], today: 10, days: two).benefits.first { $0.id == "walks" }?.figure, "2 walks today")
    }

    func testTheWeeksRow() {
        XCTAssertEqual(ids(.loading, Effort(walks: 1, daysLast28: 28, weeksWalked: 3)), [])
        XCTAssertEqual(ids(.loading, Effort(walks: 1, daysLast28: 11, weeksWalked: 4)), [])
        XCTAssertEqual(figure("weeks", .loading, Effort(walks: 1, daysLast28: 12, weeksWalked: 4)), "4 weeks of walking")
        let row = rows(.loading, Effort(walks: 1, daysLast28: 12, weeksWalked: 9)).first!
        XCTAssertEqual(row.figure, "9 weeks of walking")
        XCTAssertEqual(row.text, "In trials, people who were inactive before and took up walking for 4 weeks or more improved their aerobic fitness.")
        XCTAssertEqual(row.source, "Murtagh and others, Preventive Medicine, 2015")
    }

    func testEveryRowInOrder() {
        let all = rows(.up(before: 4_200, lately: 6_900),
                       Effort(totalMinutes: 3_000, walks: 60, walksToday: 2, daysLast7: 7, daysLast28: 28, weeksWalked: 6))
        XCTAssertEqual(all.map(\.id), ["steps-1000", "steps-5000", "minutes", "days", "walks", "weeks"])
        XCTAssertEqual(all.map(\.figure), ["+2,700 steps a day", "Past 5,000 a day", "50 hours walked",
                                           "Walked on all 7 of the last 7 days", "2 walks today", "6 weeks of walking"])
        XCTAssertEqual(Set(all.map(\.id)).count, 6)
    }

    func testNoRowsBeforeTheFirstWalk() {
        XCTAssertEqual(ids(.up(before: 4_000, lately: 9_000),
                           Effort(totalMinutes: 0, walks: 0, daysLast7: 0, daysLast28: 0, weeksWalked: 6)), [])
        // A first day with nothing walked, even with steps well up since.
        let read = merged(steps(-28..<0, 4_000), steps(0..<8, 9_000))
        let result = summary(read, today: 8, days: [record(0, minutes: [])])
        XCTAssertEqual(result.steps, .up(before: 4_000, lately: 9_000))
        XCTAssertEqual(result.benefits, [])
    }

    func testTheSummaryCountsHerEffort() {
        // Walks on days 0...29, two a day of 30 minutes, seen on day 30 (nothing walked yet today).
        let days = (0..<30).map { record($0, minutes: [30, 30]) } + [record(30, minutes: [])]
        let result = summary([:], today: 30, days: days)
        XCTAssertEqual(result.benefits.map(\.figure),
                       ["30 hours walked", "Walked on 6 of the last 7 days", "4 weeks of walking"])
        // Nine days with a walk in the last 28 (days 3...30) is too few for the weeks row; twelve is enough.
        let sparse = (0..<30).filter { $0 < 3 || $0 % 3 == 0 }.map { record($0) }
        XCTAssertEqual(sparse.filter { $0.date >= at(3) }.count, 9)
        XCTAssertFalse(summary([:], today: 30, days: sparse).benefits.map(\.id).contains("weeks"))
        let twelve = sparse + [record(28), record(29), record(5)]
        XCTAssertTrue(summary([:], today: 30, days: twelve).benefits.map(\.id).contains("weeks"))
        // Day 2 is outside the last 28 and does not count.
        XCTAssertFalse(summary([:], today: 30, days: sparse + [record(28), record(2), record(29)])
            .benefits.map(\.id).contains("weeks"))
    }

    func testTheWeeksRowCountsOnlyWeeksThatAreOverAndWalked() {
        // A walk every day from day 0: on day 27 the fourth week (days 21 to 27) is not over yet.
        let daily = (0...28).map { record($0) }
        XCTAssertEqual(summary([:], today: 27, days: Array(daily.prefix(28))).benefits.map(\.id).contains("weeks"), false)
        XCTAssertEqual(summary([:], today: 28, days: daily).benefits.first { $0.id == "weeks" }?.figure,
                       "4 weeks of walking")
        // Forty weeks since the start, with twelve weeks off in the middle: 28 weeks walked, not 40.
        let gap = (0..<280).filter { !(84..<168).contains($0) }.map { record($0) }
        XCTAssertEqual(summary([:], today: 280, days: gap).benefits.first { $0.id == "weeks" }?.figure,
                       "28 weeks of walking")
    }

    func testEveryRowIsSourcedAndPromisesNothing() {
        let effort = Effort(totalMinutes: 3_000, walks: 60, walksToday: 3, daysLast7: 7, daysLast28: 28, weeksWalked: 6)
        let every = [rows(.up(before: 4_200, lately: 7_900), effort), rows(.up(before: 4_200, lately: 4_800), effort),
                     rows(.up(before: 4_200, lately: 6_900), effort)].flatMap { $0 }
        XCTAssertEqual(Set(every.map(\.id)), ["steps-1000", "steps-500", "steps-7000", "steps-5000",
                                               "minutes", "days", "walks", "weeks"])
        for row in every {
            XCTAssertFalse(row.figure.isEmpty, row.id)
            XCTAssertFalse(row.source.isEmpty, row.id)
            for text in [row.figure, row.text] {
                let words = text.lowercased().split { !$0.isLetter }.map(String.init)
                for banned in ["will", "prevents", "prevent", "missed", "calories", "weight"] {
                    XCTAssertFalse(words.contains(banned), "\(row.id) says \(banned)")
                }
                XCTAssertFalse(text.lowercased().contains("you have reduced"), row.id)
                XCTAssertFalse(text.contains("!"), row.id)
            }
        }
        for line in [WalkingGains.stepsFootnote, WalkingGains.closingLine] {
            XCTAssertFalse(line.lowercased().contains("missed"))
        }
        // The rows come from trials, studies and a guideline, and most are not about walking more.
        XCTAssertEqual(WalkingGains.closingLine,
                       "Each line is from published research or guidance. Not a promise about you, and not medical advice.")
        XCTAssertEqual(WalkingGains.rowsHeading, "What your figures are linked to")
    }

    // MARK: - This week and the first

    func testTheWeekLineOnlyOnceTheWeeksDoNotOverlap() {
        // First week days 0...6, 20 minutes a day; then 40 a day.
        let days = (0..<7).map { record($0, minutes: [20]) } + (7..<15).map { record($0, minutes: [40]) }
        // On day 12 this week (days 6 to 12) still holds day 6 of the first week.
        let day12 = summary(nil, today: 12, days: days)
        XCTAssertEqual(day12.firstWeekMinutes, 140)
        XCTAssertNil(WalkingGains.weekLine(day12))
        // On day 13 this week is days 7 to 13: the first day the two don't overlap.
        let day13 = summary(nil, today: 13, days: days)
        XCTAssertEqual(day13.weekMinutes, 280)
        XCTAssertEqual(WalkingGains.weekLine(day13), "This week: 280 minutes, up from 140 in your first week.")
    }

    func testTheWeekLineIsNeverAFallOrATie() {
        let same = (0..<7).map { record($0, minutes: [20]) } + (8..<15).map { record($0, minutes: [20]) }
        XCTAssertNil(WalkingGains.weekLine(summary(nil, today: 14, days: same)))
        let lower = (0..<7).map { record($0, minutes: [20]) } + [record(14, minutes: [30])]
        XCTAssertNil(WalkingGains.weekLine(summary(nil, today: 14, days: lower)))
    }

    func testTheWeekLineRoundsDownAndSaysOneMinute() {
        let one = [record(0, minutes: [0.5]), record(14, minutes: [1.9])]
        XCTAssertEqual(WalkingGains.weekLine(summary(nil, today: 14, days: one)),
                       "This week: 1 minute, up from 0 in your first week.")
        let many = [record(0, minutes: [290.7]), record(14, minutes: [1_410.9])]
        XCTAssertEqual(WalkingGains.weekLine(summary(nil, today: 14, days: many)),
                       "This week: 1,410 minutes, up from 290 in your first week.")
    }

    // MARK: - Words

    private func made(_ steps: WalkingGains.Steps, minutes: Int = 1_240, capped: Bool = false) -> WalkingGains.Summary {
        WalkingGains.Summary(totalMinutes: minutes, daysWalked: 18, start: at(0), weekMinutes: 0,
                             latelyIsCapped: capped, steps: steps, benefits: [])
    }

    func testStepsLines() {
        XCTAssertEqual(WalkingGains.stepsLine(made(.up(before: 4_200, lately: 6_900))),
                       "About 2,700 more steps on a typical day than before you started.")
        XCTAssertEqual(WalkingGains.stepsLine(made(.flat(before: 4_200, lately: 4_400))),
                       "About the same steps as before you started. The 1,240 minutes are new.")
        XCTAssertEqual(WalkingGains.stepsLine(made(.down(before: 6_000, lately: 4_200))),
                       "Health counted fewer steps on a typical day lately. Steps run low at a treadmill desk; your 1,240 minutes were all walked.")
        XCTAssertEqual(WalkingGains.stepsLine(made(.tooSoon(before: 4_200, soFar: 6_500, daysCounted: 3))),
                       "Before Walkies, a typical day was 4,200 steps. Your before-and-since settles after a week of full days.")
        XCTAssertEqual(WalkingGains.stepsLine(made(.noHistory(lately: 7_400))),
                       "Health has too little from before Walkies to compare with.")
        XCTAssertEqual(WalkingGains.stepsLine(made(.noSteps)),
                       "Health has no steps from earlier days to show. If Health access is off, turn it on in Settings > Privacy & Security > Health > Walkies.")
        XCTAssertEqual(WalkingGains.stepsLine(made(.loading)), "Reading Health…")
    }

    func testTooFewDaysLatelyIsNotSaidAsANewStart() {
        // Two months in, with three counted days in the last four weeks.
        let read = merged(steps(-28..<0, 4_200), steps(57..<60, 6_500))
        let result = summary(read, today: 60)
        XCTAssertEqual(result.steps, .tooSoon(before: 4_200, soFar: 6_500, daysCounted: 3))
        XCTAssertTrue(result.latelyIsCapped)
        XCTAssertEqual(WalkingGains.bars(result).map(\.label), ["Before Walkies", "Last 4 weeks (3 days)"])
        XCTAssertEqual(WalkingGains.stepsLine(result),
                       "Before Walkies, a typical day was 4,200 steps. Health has counted too few days lately to compare.")
        XCTAssertEqual(WalkingGains.bars(made(.tooSoon(before: 4_200, soFar: 6_500, daysCounted: 1), capped: true)).last?.label,
                       "Last 4 weeks (1 day)")
        // No counted day lately: the before bar alone, and the same sentence.
        let none = made(.tooSoon(before: 4_200, soFar: nil, daysCounted: 0), capped: true)
        XCTAssertEqual(WalkingGains.bars(none).map(\.label), ["Before Walkies"])
        XCTAssertFalse(WalkingGains.stepsLine(none).contains("settles"))
    }

    func testTheFootnoteDoesNotRepeatTheSentence() {
        let full = "A typical day, from Apple Health. Today isn't counted. Steps run low at a treadmill desk, so your minutes are the count Walkies trusts."
        XCTAssertEqual(WalkingGains.stepsFootnote(made(.up(before: 4_200, lately: 6_900))), full)
        XCTAssertEqual(WalkingGains.stepsFootnote(made(.flat(before: 4_200, lately: 4_400))), full)
        XCTAssertEqual(WalkingGains.stepsFootnote(made(.tooSoon(before: 4_200, soFar: 6_500, daysCounted: 3))), full)
        // The fewer-steps sentence has already said it, with or without minutes.
        for minutes in [0, 1, 1_240] {
            let down = made(.down(before: 6_000, lately: 4_200), minutes: minutes)
            XCTAssertEqual(WalkingGains.stepsFootnote(down), "A typical day, from Apple Health. Today isn't counted.")
            let spoken = WalkingGains.spokenSteps(down)
            XCTAssertEqual(spoken.components(separatedBy: "treadmill desk").count, 2, spoken)
        }
    }

    func testStepsLinesWithOneOrNoMinutes() {
        XCTAssertEqual(WalkingGains.stepsLine(made(.flat(before: 4_200, lately: 4_400), minutes: 1)),
                       "About the same steps as before you started. The 1 minute is new.")
        XCTAssertEqual(WalkingGains.stepsLine(made(.flat(before: 4_200, lately: 4_400), minutes: 0)),
                       "About the same steps as before you started.")
        XCTAssertEqual(WalkingGains.stepsLine(made(.down(before: 6_000, lately: 4_200), minutes: 1)),
                       "Health counted fewer steps on a typical day lately. Steps run low at a treadmill desk; your 1 minute was walked.")
        XCTAssertEqual(WalkingGains.stepsLine(made(.down(before: 6_000, lately: 4_200), minutes: 0)),
                       "Health counted fewer steps on a typical day lately. Steps run low at a treadmill desk.")
    }

    func testBars() {
        typealias Bar = WalkingGains.Bar
        XCTAssertEqual(WalkingGains.bars(made(.up(before: 4_200, lately: 6_900))),
                       [Bar(label: "Before Walkies", steps: 4_200), Bar(label: "Since you started", steps: 6_900)])
        XCTAssertEqual(WalkingGains.bars(made(.down(before: 6_000, lately: 4_200), capped: true)),
                       [Bar(label: "Before Walkies", steps: 6_000), Bar(label: "Last 4 weeks", steps: 4_200)])
        XCTAssertEqual(WalkingGains.bars(made(.flat(before: 4_200, lately: 4_400))).count, 2)
        XCTAssertEqual(WalkingGains.bars(made(.tooSoon(before: 4_200, soFar: 6_500, daysCounted: 3))),
                       [Bar(label: "Before Walkies", steps: 4_200), Bar(label: "So far (3 days)", steps: 6_500)])
        XCTAssertEqual(WalkingGains.bars(made(.tooSoon(before: 4_200, soFar: 6_500, daysCounted: 1))).last?.label,
                       "So far (1 day)")
        XCTAssertEqual(WalkingGains.bars(made(.tooSoon(before: 4_200, soFar: nil, daysCounted: 0))),
                       [Bar(label: "Before Walkies", steps: 4_200)])
        XCTAssertEqual(WalkingGains.bars(made(.noHistory(lately: 7_400), capped: true)),
                       [Bar(label: "Last 4 weeks", steps: 7_400)])
        XCTAssertEqual(WalkingGains.bars(made(.noHistory(lately: nil))), [])
        XCTAssertEqual(WalkingGains.bars(made(.noSteps)), [])
        XCTAssertEqual(WalkingGains.bars(made(.loading)), [])
    }

    func testSpokenStepsHasBothFigures() {
        XCTAssertEqual(WalkingGains.spokenSteps(made(.up(before: 4_200, lately: 6_900))),
                       "Before Walkies, 4,200 steps a day. Since you started, 6,900 steps a day. About 2,700 more steps on a typical day than before you started. A typical day, from Apple Health. Today isn't counted. Steps run low at a treadmill desk, so your minutes are the count Walkies trusts.")
        // No bars, no footnote.
        XCTAssertEqual(WalkingGains.spokenSteps(made(.loading)), "Reading Health…")
        XCTAssertEqual(WalkingGains.spokenSteps(made(.noSteps)), WalkingGains.stepsLine(made(.noSteps)))
    }

    func testMinutesWords() {
        XCTAssertEqual(WalkingGains.minutes(1_240), "1,240 minutes")
        XCTAssertEqual(WalkingGains.minutes(1), "1 minute")
        XCTAssertEqual(WalkingGains.minutes(0), "0 minutes")
        XCTAssertEqual(WalkingGains.hoursAndMinutes(1_240), "20 hours 40 minutes")
        XCTAssertEqual(WalkingGains.hoursAndMinutes(61), "1 hour 1 minute")
        XCTAssertEqual(WalkingGains.hoursAndMinutes(120), "2 hours")
    }

    func testTotalLine() {
        // The base day is 15 January 2027 in UTC.
        let now = at(40)
        func line(_ summary: WalkingGains.Summary) -> String {
            WalkingGains.totalLine(summary, now: now, calendar: calendar)
        }
        XCTAssertEqual(line(made(.loading)), "20 hours 40 minutes, on 18 days, since 15 January.")
        var short = made(.loading, minutes: 45)
        short.daysWalked = 1
        XCTAssertEqual(line(short), "On 1 day, since 15 January.")
        short.daysWalked = 2
        XCTAssertEqual(line(short), "On 2 days, since 15 January.")
        XCTAssertEqual(line(made(.loading, minutes: 0)), "Your first walk starts this page.")
    }

    func testTotalLineNamesTheYearOnceItIsNotThisYear() {
        func line(on now: Date, minutes: Int = 1_240) -> String {
            WalkingGains.totalLine(made(.loading, minutes: minutes), now: now, calendar: calendar)
        }
        let lastOfTheYear = calendar.date(from: DateComponents(year: 2027, month: 12, day: 31, hour: 23))!
        let newYear = calendar.date(from: DateComponents(year: 2028, month: 1, day: 1))!
        XCTAssertEqual(line(on: lastOfTheYear), "20 hours 40 minutes, on 18 days, since 15 January.")
        XCTAssertEqual(line(on: newYear), "20 hours 40 minutes, on 18 days, since 15 January 2027.")
        XCTAssertEqual(line(on: at(400)), "20 hours 40 minutes, on 18 days, since 15 January 2027.")
        XCTAssertEqual(line(on: newYear, minutes: 45), "On 18 days, since 15 January 2027.")
    }
}
