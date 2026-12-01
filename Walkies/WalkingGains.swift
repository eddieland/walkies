import Foundation

/// What the "Your walking" sheet says: the minutes walked with Walkies, Health's daily steps
/// before the first Walkies day beside the days since, and a few sourced statements about what
/// walking more is linked to. A pure rule: no I/O and no UI. Its numbers live here and nowhere else.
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
    /// A gain of at least this many steps a day gets the "More steps" statement.
    static let largeGain = 1_000
    /// A typical day at or above this gets the "Around 7,000 a day" statement when steps are not up.
    static let steadyLevel = 7_000
    /// Minutes in the last seven days at which the minutes statement changes.
    static let weeklyMinutes = 150
    static let mostBenefits = 3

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

    struct Benefit: Identifiable, Equatable {
        let id: String
        let title: String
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
        let weekMinutes = input.days
            .filter { $0.date >= weekStart && $0.date < day(1, from: today) }
            .reduce(0) { $0 + $1.minutes }
        let daysSinceStart = start.map { calendar.dateComponents([.day], from: $0, to: today).day ?? 0 } ?? 0

        var summary = Summary(
            totalMinutes: Int(input.days.reduce(0) { $0 + $1.minutes }),
            daysWalked: input.days.filter { !$0.bouts.isEmpty }.count,
            start: start,
            weekMinutes: Int(weekMinutes),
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

        summary.benefits = benefits(steps: summary.steps, weekMinutes: summary.weekMinutes,
                                    hasWalked: summary.daysWalked > 0, weeksSinceStart: daysSinceStart / 7)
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

    /// Every sentence here was checked against its source. Change the words only with the source in hand.
    static let moreSteps = Benefit(
        id: "steps-1000", title: "More steps",
        text: "Across large studies, people who take about 1,000 more steps a day than others have, on average, around a 15% lower risk of dying early. The link is strongest from a low start, and it doesn't multiply up.",
        source: "Banach and others, European Journal of Preventive Cardiology, 2023")
    static let smallGains = Benefit(
        id: "steps-early", title: "Small gains count",
        text: "The link between steps and health starts early. In pooled studies, people taking around 2,600 to 2,800 steps a day already had a slightly lower risk of early death and heart disease than those taking 2,000.",
        source: "Stens and others, Journal of the American College of Cardiology, 2023")
    static let sevenThousand = Benefit(
        id: "steps-7000", title: "Around 7,000 a day",
        text: "People who average around 7,000 steps a day, compared with around 2,000, have been found to have lower rates of early death, heart disease, type 2 diabetes, dementia and depressive symptoms.",
        source: "Ding and others, The Lancet Public Health, 2025")
    static let mood = Benefit(
        id: "minutes-mood", title: "Mood",
        text: "Even a modest amount of regular activity, well below the official guideline, is linked to a lower risk of depression. The biggest difference is between doing nothing and doing something.",
        source: "Pearce and others, JAMA Psychiatry, 2022")
    static let lessSitting = Benefit(
        id: "minutes-sitting", title: "Less sitting",
        text: "The World Health Organization says that swapping sitting time for movement of any intensity, including light movement, is good for health.",
        source: "World Health Organization guidelines, 2020")
    /// Taken in turn, a different starting place each week.
    static let pool = [
        Benefit(id: "pool-meals", title: "After meals",
                text: "In short trials, breaking up sitting with a few minutes of easy walking lowered the rise in blood sugar after eating.",
                source: "Buffey and others, Sports Medicine, 2022"),
        Benefit(id: "pool-ideas", title: "Ideas",
                text: "In a set of small experiments at Stanford, most people came up with more creative ideas while walking than while sitting, even on a treadmill indoors.",
                source: "Oppezzo and Schwartz, Journal of Experimental Psychology: Learning, Memory, and Cognition, 2014"),
        Benefit(id: "pool-sleep", title: "Sleep",
                text: "People in a small walking study tended to report sleeping better on the days they moved more than usual.",
                source: "Sullivan Bisson and others, Sleep Health, 2019"),
        Benefit(id: "pool-pace", title: "Any pace",
                text: "Total daily steps are the measure most consistently linked to living longer. Slower steps appear to count as well, though brisker ones may count for a little more.",
                source: "Saint-Maurice and others, JAMA, 2020"),
    ]
    static let allBenefits = [moreSteps, smallGains, sevenThousand, mood, lessSitting] + pool

    /// At most three: one about steps when the steps earn it, one about minutes, then the pool.
    /// None before the first walk.
    static func benefits(steps: Steps, weekMinutes: Int, hasWalked: Bool, weeksSinceStart: Int) -> [Benefit] {
        guard hasWalked else { return [] }
        var chosen: [Benefit] = []
        switch steps {
        case .up(let before, let lately):
            chosen.append(lately - before >= largeGain ? moreSteps : smallGains)
        case .flat(_, let lately), .down(_, let lately):
            if lately >= steadyLevel { chosen.append(sevenThousand) }
        case .noHistory(let lately):
            if let lately, lately >= steadyLevel { chosen.append(sevenThousand) }
        case .loading, .noSteps, .tooSoon:
            break
        }
        chosen.append(weekMinutes >= weeklyMinutes ? mood : lessSitting)
        let first = max(0, weeksSinceStart) % pool.count
        for offset in 0..<pool.count where chosen.count < mostBenefits {
            chosen.append(pool[(first + offset) % pool.count])
        }
        return chosen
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
    static let closingLine = "From studies of many people. Linked with walking more, not a promise about you, and not medical advice."

    /// The steps block as VoiceOver reads it: one sentence with every figure, the line under the
    /// bars, then the footnote when a bar shows.
    static func spokenSteps(_ summary: Summary) -> String {
        let figures = bars(summary).map { "\($0.label), \(number($0.steps)) steps a day." }
        return (figures + [stepsLine(summary)] + (figures.isEmpty ? [] : [stepsFootnote(summary)]))
            .joined(separator: " ")
    }
}
