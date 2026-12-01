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
        let start = at(day).addingTimeInterval(9 * 3600)
        return DayRecord(date: at(day), planDay: 1,
                         bouts: minutes.map { Bout(start: start, end: start.addingTimeInterval($0 * 60)) })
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

    // MARK: - Benefits

    private func ids(_ steps: WalkingGains.Steps, weekMinutes: Int = 0, walked: Bool = true, weeks: Int = 0) -> [String] {
        WalkingGains.benefits(steps: steps, weekMinutes: weekMinutes, hasWalked: walked, weeksSinceStart: weeks).map(\.id)
    }

    func testTheStepsStatementFollowsTheGain() {
        XCTAssertEqual(ids(.up(before: 4_000, lately: 5_000)).first, "steps-1000")
        XCTAssertEqual(ids(.up(before: 4_000, lately: 4_900)).first, "steps-early")
        XCTAssertEqual(ids(.flat(before: 7_200, lately: 7_000)).first, "steps-7000")
        XCTAssertEqual(ids(.down(before: 9_000, lately: 7_000)).first, "steps-7000")
        XCTAssertEqual(ids(.noHistory(lately: 7_400)).first, "steps-7000")
    }

    func testNoStepsStatementWhenTheStepsHaveNotEarnedOne() {
        for steps: WalkingGains.Steps in [.loading, .noSteps, .noHistory(lately: nil), .noHistory(lately: 6_900),
                                          .tooSoon(before: 4_000, soFar: 9_000, daysCounted: 3),
                                          .flat(before: 6_800, lately: 6_900), .down(before: 9_000, lately: 6_900)] {
            XCTAssertEqual(ids(steps), ["minutes-sitting", "pool-meals", "pool-ideas"], "\(steps)")
        }
    }

    func testTheMinutesStatementChangesAtOneHundredAndFifty() {
        XCTAssertEqual(ids(.loading, weekMinutes: 149).first, "minutes-sitting")
        XCTAssertEqual(ids(.loading, weekMinutes: 150).first, "minutes-mood")
    }

    func testThePoolRotatesByWeekAndWraps() {
        XCTAssertEqual(ids(.loading, weeks: 0).suffix(2), ["pool-meals", "pool-ideas"])
        XCTAssertEqual(ids(.loading, weeks: 1).suffix(2), ["pool-ideas", "pool-sleep"])
        XCTAssertEqual(ids(.loading, weeks: 3).suffix(2), ["pool-pace", "pool-meals"])
        XCTAssertEqual(ids(.loading, weeks: 4).suffix(2), ["pool-meals", "pool-ideas"])
        // With a steps statement there is one place left.
        XCTAssertEqual(ids(.up(before: 4_000, lately: 6_000), weekMinutes: 200, weeks: 2),
                       ["steps-1000", "minutes-mood", "pool-sleep"])
    }

    func testTheWeekComesFromWholeWeeksSinceTheStart() {
        let days = [record(0)]
        XCTAssertEqual(summary([:], today: 6, days: days).benefits.map(\.id), ["minutes-sitting", "pool-meals", "pool-ideas"])
        XCTAssertEqual(summary([:], today: 7, days: days).benefits.map(\.id), ["minutes-sitting", "pool-ideas", "pool-sleep"])
    }

    func testNeverMoreThanThree() {
        for weeks in 0..<8 {
            for steps: WalkingGains.Steps in [.loading, .up(before: 1_000, lately: 9_000), .flat(before: 8_000, lately: 8_000)] {
                let chosen = ids(steps, weekMinutes: 300, weeks: weeks)
                XCTAssertEqual(chosen.count, 3)
                XCTAssertEqual(Set(chosen).count, 3)
            }
        }
    }

    func testNoBenefitsBeforeTheFirstWalk() {
        XCTAssertEqual(ids(.up(before: 4_000, lately: 6_000), walked: false), [])
        // A first day with nothing walked, even with steps well up since.
        let read = merged(steps(-28..<0, 4_000), steps(0..<8, 9_000))
        let result = summary(read, today: 8, days: [record(0, minutes: [])])
        XCTAssertEqual(result.steps, .up(before: 4_000, lately: 9_000))
        XCTAssertEqual(result.benefits, [])
    }

    func testEveryBenefitIsSourcedAndPromisesNothing() {
        XCTAssertEqual(WalkingGains.allBenefits.count, 9)
        XCTAssertEqual(Set(WalkingGains.allBenefits.map(\.id)).count, 9)
        for benefit in WalkingGains.allBenefits {
            XCTAssertFalse(benefit.title.isEmpty)
            XCTAssertFalse(benefit.source.isEmpty, benefit.id)
            let words = benefit.text.lowercased().split { !$0.isLetter }.map(String.init)
            for banned in ["will", "prevents", "prevent", "missed", "calories", "weight"] {
                XCTAssertFalse(words.contains(banned), "\(benefit.id) says \(banned)")
            }
            XCTAssertFalse(benefit.text.lowercased().contains("you have reduced"), benefit.id)
        }
        for line in [WalkingGains.stepsFootnote, WalkingGains.closingLine] {
            XCTAssertFalse(line.lowercased().contains("missed"))
        }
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

    func testTheWordingThatWasCheckedAgainstItsSource() {
        // The studies compare different people, so "than others" stays in.
        XCTAssertEqual(WalkingGains.moreSteps.text,
                       "Across large studies, people who take about 1,000 more steps a day than others have, on average, around a 15% lower risk of dying early. The link is strongest from a low start, and it doesn't multiply up.")
        XCTAssertEqual(WalkingGains.pool.first { $0.id == "pool-ideas" }?.source,
                       "Oppezzo and Schwartz, Journal of Experimental Psychology: Learning, Memory, and Cognition, 2014")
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
