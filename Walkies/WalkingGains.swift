import Foundation

/// What the "Your walking" sheet says: the minutes walked with Walkies, Health's daily steps
/// before the first Walkies day beside the days since, and rows built from her own figures, each
/// with what that amount is linked to and its source. A pure rule: no I/O and no UI. Its numbers live here and nowhere else.
enum WalkingGains {
    /// The longest either window runs, in calendar days.
    static let windowDays = 28
    /// A window needs this many days with steps before its figure is shown as a verdict.
    static let minCountedDays = 7
    /// Step figures are rounded to this, so they read as "about".
    static let roundTo = 100
    /// A change smaller than this, or than `flatFraction` of the before figure, is "about the same".
    static let flatSteps = 500
    static let flatFraction = 0.1
    /// A step gain of at least this many a day gets the 1,000-step row, and at least `smallGain` the 500-step one.
    static let largeGain = 1_000
    static let smallGain = 500
    /// A typical day at or above this gets the 7,000 row; going up past `lowerLevel` from below gets the 5,000 one.
    /// "Past" is said only when steps are up: a gap inside the flat band is not a crossing.
    static let upperLevel = 7_000
    static let lowerLevel = 5_000
    /// All walked minutes at which the time-walked row shows.
    static let leastMinutes = 60
    /// Days with a walk among the last seven at which the regular-days row shows.
    static let regularDays = 3
    /// Walks today at which the breaking-up-sitting row shows. Its finding is a same-day effect,
    /// so the figure is today's walks, never a running total.
    static let leastWalksToday = 2
    /// Whole weeks since the start that had a walk, and days with a walk among the last 28, for the fitness row.
    static let fitnessWeeks = 4
    static let fitnessDays = 12
    /// Days from the start before this week can be set beside the first. At 13 this week is days
    /// 7 to 13 and the first week days 0 to 6: the first day on which the two don't overlap.
    static let weekLineDays = 13

    struct Input: Equatable {
        var days: [DayRecord]
        /// Steps for each day, keyed by the local start of that day. Nil means not read yet.
        var dailySteps: [Date: Int]?
        var now: Date
        var calendar: Calendar
    }

    enum Steps: Equatable {
        /// Health has not been read yet.
        case loading
        /// Read, and nothing was counted in either window.
        case noSteps
        /// Too few counted days before the start. `lately` is the since figure, if there is one.
        case noHistory(lately: Int?)
        /// Too few counted days since the start for a verdict.
        case tooSoon(before: Int, soFar: Int?, daysCounted: Int)
        case up(before: Int, lately: Int)
        case flat(before: Int, lately: Int)
        case down(before: Int, lately: Int)
    }

    /// One row under `rowsHeading`: her own figure, what that amount is linked to, and where that comes from.
    struct Benefit: Identifiable, Equatable {
        let id: String
        let figure: String
        let text: String
        let source: String
    }

    struct Summary: Equatable {
        /// All walked minutes, rounded down.
        var totalMinutes: Int
        /// Days with at least one walk.
        var daysWalked: Int
        /// The first day's date.
        var start: Date?
        /// Walked minutes in the seven calendar days ending today: the week strip's days.
        var weekMinutes: Int
        /// Walked minutes in the seven calendar days starting on the first day.
        var firstWeekMinutes = 0
        /// Whole calendar days from the first day to today.
        var daysSinceStart = 0
        /// True when there are more days since the start than the since window holds.
        var latelyIsCapped: Bool
        var steps: Steps
        var benefits: [Benefit]
    }

    static func summary(_ input: Input) -> Summary {
        let calendar = input.calendar
        let today = calendar.startOfDay(for: input.now)
        func day(_ offset: Int, from date: Date) -> Date {
            calendar.startOfDay(for: calendar.date(byAdding: .day, value: offset, to: date) ?? date)
        }

        let start = input.days.map(\.date).min().map { calendar.startOfDay(for: $0) }
        let weekStart = day(-6, from: today)
        /// The days from `first` up to, not including, `end`.
        func within(_ first: Date, _ end: Date) -> [DayRecord] {
            input.days.filter { $0.date >= first && $0.date < end }
        }
        let tomorrow = day(1, from: today)
        let weekMinutes = within(weekStart, tomorrow).reduce(0) { $0 + $1.minutes }
        let firstWeekMinutes = start.map { within($0, day(7, from: $0)).reduce(0) { $0 + $1.minutes } } ?? 0
        let daysSinceStart = start.map { calendar.dateComponents([.day], from: $0, to: today).day ?? 0 } ?? 0
        /// Days with a walk among the `count` calendar days ending today. No day before the start
        /// can have a walk, so the count needs no clipping; `recentDays` says how many days exist.
        func daysWalked(last count: Int) -> Int {
            within(day(1 - count, from: today), tomorrow).filter { !$0.bouts.isEmpty }.count
        }
        /// Whole weeks from the start (days 0 to 6, 7 to 13, ...) that are over and had a walk.
        /// The week that holds today is not over, so it is not counted.
        let weeksWalked: Int = start.map { start in
            let walkedWeeks = Set(input.days.filter { !$0.bouts.isEmpty }.compactMap { record in
                calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: record.date)).day.map { $0 / 7 }
            })
            return walkedWeeks.filter { $0 < daysSinceStart / 7 }.count
        } ?? 0

        var summary = Summary(
            totalMinutes: Int(input.days.reduce(0) { $0 + $1.minutes }),
            daysWalked: input.days.filter { !$0.bouts.isEmpty }.count,
            start: start,
            weekMinutes: Int(weekMinutes),
            firstWeekMinutes: Int(firstWeekMinutes),
            daysSinceStart: daysSinceStart,
            latelyIsCapped: daysSinceStart > windowDays,
            steps: .loading,
            benefits: []
        )

        if let read = input.dailySteps {
            // Keys are matched by day, so a key a little off the start of its day still counts.
            let steps = Dictionary(read.map { (calendar.startOfDay(for: $0.key), $0.value) },
                                   uniquingKeysWith: max)
            /// The counted days among `count` days ending the day before `end`. No entry and zero
            /// are both missing data, never a zero.
            func counted(_ count: Int, before end: Date) -> [Int] {
                guard count > 0 else { return [] }
                return (1...count).compactMap { steps[day(-$0, from: end)] }.filter { $0 > 0 }
            }
            let before = start.map { counted(windowDays, before: $0) } ?? []
            // Start through yesterday, at most the latest window. Today is a partial day.
            let since = counted(min(daysSinceStart, windowDays), before: today)

            if before.isEmpty, since.isEmpty {
                summary.steps = .noSteps
            } else if before.count < minCountedDays {
                summary.steps = .noHistory(lately: since.count >= minCountedDays ? typical(since) : nil)
            } else if since.count < minCountedDays {
                summary.steps = .tooSoon(before: typical(before) ?? 0, soFar: typical(since),
                                         daysCounted: since.count)
            } else {
                let was = typical(before) ?? 0, now = typical(since) ?? 0
                let band = max(Double(flatSteps), Double(was) * flatFraction)
                if abs(Double(now - was)) < band {
                    summary.steps = .flat(before: was, lately: now)
                } else {
                    summary.steps = now > was ? .up(before: was, lately: now) : .down(before: was, lately: now)
                }
            }
        }

        summary.benefits = benefits(steps: summary.steps, effort: Effort(
            totalMinutes: summary.totalMinutes,
            walks: input.days.reduce(0) { $0 + $1.bouts.count },
            walksToday: within(today, tomorrow).reduce(0) { $0 + $1.bouts.count },
            daysLast7: daysWalked(last: 7),
            recentDays: min(7, daysSinceStart + 1),
            daysLast28: daysWalked(last: 28),
            weeksWalked: weeksWalked))
        return summary
    }

    /// The median of the days, rounded to the nearest hundred. Nil when there are none.
    static func typical(_ days: [Int]) -> Int? {
        guard !days.isEmpty else { return nil }
        let sorted = days.sorted()
        let middle = sorted.count / 2
        let median = sorted.count.isMultiple(of: 2)
            ? Double(sorted[middle - 1] + sorted[middle]) / 2
            : Double(sorted[middle])
        return Int((median / Double(roundTo)).rounded()) * roundTo
    }

    // MARK: - Benefits

    /// Her own counts, the ones the rows are built from.
    struct Effort: Equatable {
        /// All walked minutes, rounded down.
        var totalMinutes = 0
        /// Every walk, on every day.
        var walks = 0
        /// Walks on today's date.
        var walksToday = 0
        /// Days with a walk among the 7 calendar days ending today, and among the 28.
        var daysLast7 = 0
        /// How many of those 7 days are Walkies days: fewer than 7 in the first week.
        var recentDays = 7
        var daysLast28 = 0
        /// Whole weeks from the start, over and with at least one walk.
        var weeksWalked = 0
    }

    /// What each row says its amount is linked to. Every sentence here was checked against its
    /// source. Change the words only with the source in hand.
    static let banachSource = "Banach and others, European Journal of Preventive Cardiology, 2023"
    static let largeGainText = "Across large studies, people who take about 1,000 more steps a day than others have around a 15% lower risk of dying early. The link is strongest from a low start and doesn't multiply up."
    static let smallGainText = "Across large studies, people who take about 500 more steps a day than others have around a 7% lower risk of dying from heart disease."
    static let dingSource = "Ding and others, The Lancet Public Health, 2025"
    static let upperLevelText = "People who average around 7,000 steps a day, compared with around 2,000, have been found to have lower rates of early death, heart disease, type 2 diabetes, dementia and depressive symptoms."
    static let lowerLevelText = "For early death, heart disease, dementia and falls, the link with steps is steepest on the way up to about 5,000 to 7,000 a day. Steps beyond that are still linked to lower risk, only more gently."
    static let minutesText = "The World Health Organization says that swapping sitting time for movement of any intensity, including light movement, is good for health."
    static let minutesSource = "World Health Organization guidelines, 2020"
    static let regularText = "Even a modest amount of regular activity is linked to a lower risk of depression. The biggest difference is between doing nothing and doing something."
    static let regularSource = "Pearce and others, JAMA Psychiatry, 2022"
    static let walksText = "In short trials, breaking up sitting with a few minutes of easy walking lowered the rise in blood sugar after eating."
    static let walksSource = "Buffey and others, Sports Medicine, 2022"
    /// Murtagh EM, Nichols L, Mohammed MA, Holder R, Nevill AM, Murphy MH. Prev Med 2015;72:34-43.
    /// PMID 25579505: walking for 4 weeks or more in inactive adults raised aerobic capacity by
    /// 3.04 mL/kg/min (95% CI 2.48 to 3.60).
    static let fitnessText = "In trials, people who were inactive before and took up walking for 4 weeks or more improved their aerobic fitness."
    static let fitnessSource = "Murtagh and others, Preventive Medicine, 2015"

    /// Every row her figures earn, in a fixed order: the step gain, where her steps sit now, time
    /// walked, regular days, walks today, weeks. At most six, and none before the first walk. A row
    /// names only a figure she has reached.
    static func benefits(steps: Steps, effort: Effort) -> [Benefit] {
        guard effort.walks > 0 else { return [] }
        var rows: [Benefit] = []

        let before: Int?, lately: Int?
        switch steps {
        case .up(let was, let now), .flat(let was, let now), .down(let was, let now):
            before = was; lately = now
        case .noHistory(let now):
            before = nil; lately = now
        case .loading, .noSteps, .tooSoon:
            before = nil; lately = nil
        }

        // The bars and the sentence above already give both figures, so the row adds only the finding.
        var isUp = false
        if case .up(let was, let now) = steps {
            isUp = true
            if now - was >= smallGain {
                let large = now - was >= largeGain
                rows.append(Benefit(id: large ? "steps-1000" : "steps-500",
                                    figure: "+\(number(now - was)) steps a day",
                                    text: large ? largeGainText : smallGainText,
                                    source: banachSource))
            }
        }

        if let lately {
            if lately >= upperLevel {
                let crossed = isUp && (before.map { $0 < upperLevel } ?? false)
                rows.append(Benefit(id: "steps-7000",
                                    figure: crossed ? "Past \(number(upperLevel)) a day" : "About \(number(lately)) a day",
                                    text: upperLevelText, source: dingSource))
            } else if isUp, let before, before < lowerLevel, lately >= lowerLevel {
                rows.append(Benefit(id: "steps-5000", figure: "Past \(number(lowerLevel)) a day",
                                    text: lowerLevelText, source: dingSource))
            }
        }

        if effort.totalMinutes >= leastMinutes {
            let hours = effort.totalMinutes / 60
            rows.append(Benefit(id: "minutes", figure: "\(hours == 1 ? "1 hour" : "\(number(hours)) hours") walked",
                                text: minutesText, source: minutesSource))
        }

        if effort.daysLast7 >= regularDays {
            // In the first week only the days since the start are counted, so no day before it reads as missed.
            let out = min(7, max(effort.recentDays, effort.daysLast7))
            let days = effort.daysLast7 >= out ? "all \(out)" : "\(effort.daysLast7)"
            let of = out == 7 ? "the last 7 days" : "your first \(out) days"
            rows.append(Benefit(id: "days", figure: "Walked on \(days) of \(of)",
                                text: regularText, source: regularSource))
        }

        if effort.walksToday >= leastWalksToday {
            rows.append(Benefit(id: "walks", figure: "\(number(effort.walksToday)) walks today",
                                text: walksText, source: walksSource))
        }

        if effort.weeksWalked >= fitnessWeeks, effort.daysLast28 >= fitnessDays {
            rows.append(Benefit(id: "weeks", figure: "\(number(effort.weeksWalked)) weeks of walking",
                                text: fitnessText, source: fitnessSource))
        }
        return rows
    }

    /// "This week: 410 minutes, up from 290 in your first week." Only once the two weeks don't
    /// overlap, and only when this week is the bigger. Never said as a fall.
    static func weekLine(_ summary: Summary) -> String? {
        guard summary.daysSinceStart >= weekLineDays, summary.weekMinutes > summary.firstWeekMinutes else { return nil }
        return "This week: \(minutes(summary.weekMinutes)), up from \(number(summary.firstWeekMinutes)) in your first week."
    }

    // MARK: - Words

    /// English, like every other string in the app.
    private static let locale = Locale(identifier: "en_GB")

    /// "1,240"
    static func number(_ value: Int) -> String {
        value.formatted(.number.locale(locale))
    }

    /// "1,240 minutes", "1 minute"
    static func minutes(_ value: Int) -> String {
        value == 1 ? "1 minute" : "\(number(value)) minutes"
    }

    /// "20 hours 40 minutes", "2 hours", "1 hour 5 minutes"
    static func hoursAndMinutes(_ value: Int) -> String {
        let hours = value / 60, rest = value % 60
        let hourWords = hours == 1 ? "1 hour" : "\(number(hours)) hours"
        return rest == 0 ? hourWords : "\(hourWords) \(minutes(rest))"
    }

    /// The line under the big numeral: "20 hours 40 minutes, on 18 days, since 12 November."
    /// Under an hour the numeral has already said it, so the line starts at the days.
    /// A start in an earlier year than `now` carries its year: "since 12 November 2026."
    static func totalLine(_ summary: Summary, now: Date, calendar: Calendar) -> String {
        guard summary.totalMinutes > 0, let start = summary.start else {
            return "Your first walk starts this page."
        }
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        style = style.day().month(.wide)
        if calendar.component(.year, from: start) != calendar.component(.year, from: now) {
            style = style.year()
        }
        let days = summary.daysWalked == 1 ? "on 1 day" : "on \(number(summary.daysWalked)) days"
        let since = "since \(start.formatted(style))."
        guard summary.totalMinutes >= 60 else { return "On\(days.dropFirst(2)), \(since)" }
        return "\(hoursAndMinutes(summary.totalMinutes)), \(days), \(since)"
    }

    /// One bar of the steps comparison.
    struct Bar: Identifiable, Equatable {
        let label: String
        let steps: Int
        var id: String { label }
    }

    static let beforeLabel = "Before Walkies"

    /// The bars to draw, the before one first. Empty when there is no figure to show.
    static func bars(_ summary: Summary) -> [Bar] {
        let sinceLabel = summary.latelyIsCapped ? "Last 4 weeks" : "Since you started"
        switch summary.steps {
        case .loading, .noSteps:
            return []
        case .noHistory(let lately):
            return lately.map { [Bar(label: sinceLabel, steps: $0)] } ?? []
        case .tooSoon(let before, let soFar, let daysCounted):
            // "So far" is only true while the window still reaches back to the start.
            let soFarLabel = "\(summary.latelyIsCapped ? sinceLabel : "So far") (\(daysCounted == 1 ? "1 day" : "\(daysCounted) days"))"
            return [Bar(label: beforeLabel, steps: before)] + (soFar.map { [Bar(label: soFarLabel, steps: $0)] } ?? [])
        case .up(let before, let lately), .flat(let before, let lately), .down(let before, let lately):
            return [Bar(label: beforeLabel, steps: before), Bar(label: sinceLabel, steps: lately)]
        }
    }

    static let readingHealth = "Reading Health…"

    /// The one sentence under the bars.
    static func stepsLine(_ summary: Summary) -> String {
        let total = summary.totalMinutes
        switch summary.steps {
        case .loading:
            return readingHealth
        case .noSteps:
            return "Health has no steps from earlier days to show. If Health access is off, turn it on in Settings > Privacy & Security > Health > Walkies."
        case .noHistory:
            return "Health has too little from before Walkies to compare with."
        case .tooSoon(let before, _, _):
            let was = "Before Walkies, a typical day was \(number(before)) steps."
            // Past the first four weeks this is a gap in Health, not a new start.
            guard !summary.latelyIsCapped else { return "\(was) Health has counted too few days lately to compare." }
            return "\(was) Your before-and-since settles after a week of full days."
        case .up(let before, let lately):
            return "About \(number(lately - before)) more steps on a typical day than before you started."
        case .flat:
            let same = "About the same steps as before you started."
            guard total > 0 else { return same }
            return "\(same) The \(minutes(total)) \(total == 1 ? "is" : "are") new."
        case .down:
            let fewer = "Health counted fewer steps on a typical day lately. Steps run low at a treadmill desk"
            guard total > 0 else { return "\(fewer)." }
            return "\(fewer); your \(minutes(total)) \(total == 1 ? "was" : "were all") walked."
        }
    }

    static let stepsFootnote = "A typical day, from Apple Health. Today isn't counted. Steps run low at a treadmill desk, so your minutes are the count Walkies trusts."
    /// For the fewer-steps state, whose sentence has already said steps run low at a treadmill desk.
    static let shortStepsFootnote = "A typical day, from Apple Health. Today isn't counted."

    /// The quiet line under the steps sentence, shown whenever a bar shows.
    static func stepsFootnote(_ summary: Summary) -> String {
        if case .down = summary.steps { return shortStepsFootnote }
        return stepsFootnote
    }
    /// The heading over the rows: each row is her figure and what that amount is linked to.
    static let rowsHeading = "What your figures are linked to"
    /// Under the rows. They come from trials, studies of many people and a guideline, so it names none of those.
    static let closingLine = "Each line is from published research or guidance. Not a promise about you, and not medical advice."

    /// The steps block as VoiceOver reads it: one sentence with every figure, the line under the
    /// bars, then the footnote when a bar shows.
    static func spokenSteps(_ summary: Summary) -> String {
        let figures = bars(summary).map { "\($0.label), \(number($0.steps)) steps a day." }
        return (figures + [stepsLine(summary)] + (figures.isEmpty ? [] : [stepsFootnote(summary)]))
            .joined(separator: " ")
    }
}
