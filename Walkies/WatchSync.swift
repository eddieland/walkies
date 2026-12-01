import Foundation

// What passes between the phone and the watch, and the pure rules for it. Compiled into both apps.
// The phone is the single source of truth: it sends the watch a snapshot of what the watch shows,
// and the watch sends back commands, which the phone checks and applies through its Store.

/// What the watch shows, made on the phone from its Store. The watch keeps only the last one.
struct WatchSnapshot: Codable, Equatable {
    /// When the phone made it. A snapshot older than the one the watch has is ignored.
    var madeAt: Date
    /// Start of the phone's day this describes. One from an earlier day says nothing about today.
    var day: Date
    /// Today's record, or nil before today's check-in.
    var today: DayRecord?
    /// The plan pill's wording for today: "Day 5 of 7", "Day 9", "Full plan" or "Your limit".
    var dayLabel: String?
    var activeBoutStart: Date?
    /// When the running timer begins to look forgotten, so Stop asks first. Nil with no timer running.
    var timerReviewTime: Date?
    /// Set when the phone would ask the morning question now.
    var checkIn: CheckIn?
    var streak: Int
    var level: Int
    /// The look chosen on the phone, as a `Look` raw value.
    var look: String?
    /// The latest watch commands the phone has dealt with, oldest first, whether they changed anything or not.
    var handled: [UUID]

    /// The morning question, with the plan day each answer would give.
    struct CheckIn: Codable, Equatable {
        var fineDay: Int
        var soreDay: Int
        /// Her daily limit, which today's card would take.
        var limitMinutes: Int?
        /// False at the cap or at her limit, where the answer can't change the target.
        var canChangeTarget: Bool
        /// The plan day of the latest card, for "If you're still sore, today repeats Day 4."
        var latestPlanDay: Int?

        func planDay(sore: Bool) -> Int { sore ? soreDay : fineDay }
    }

    var chosenLook: Look { look.flatMap(Look.init(rawValue:)) ?? .girlyPop }

    /// True when it describes the day holding `now`.
    func isCurrent(now: Date, calendar: Calendar = .current) -> Bool {
        day == calendar.startOfDay(for: now)
    }

    /// Minutes today, counting a walk being timed, as the phone counts them.
    func minutes(now: Date, calendar: Calendar = .current) -> Double {
        let walks = today?.bouts ?? []
        guard let start = activeBoutStart, start < now,
              calendar.startOfDay(for: start) == calendar.startOfDay(for: now) else { return Bout.coveredMinutes(walks) }
        return Bout.coveredMinutes(walks + [Bout(start: start, end: now)])
    }

    /// True when Stop must ask before crediting the running timer, as the phone's Stop does.
    func stopNeedsReview(now: Date) -> Bool {
        guard let start = activeBoutStart, now.timeIntervalSince(start) >= Progression.shortestTimedBoutSeconds else {
            return false
        }
        return timerReviewTime.map { now > $0 } ?? false
    }

    /// The same content, apart from when it was made. The phone sends only a snapshot that differs.
    func sameContent(as other: WatchSnapshot?) -> Bool {
        guard var other else { return false }
        other.madeAt = madeAt
        return other == self
    }

    /// What the phone is expected to show once it has applied `command`: the watch draws this
    /// until the phone's next snapshot arrives. It follows the phone's rules closely, but the
    /// phone's snapshot always replaces it. Streak and level are left as they were.
    func applying(_ command: WatchCommand, calendar: Calendar = .current) -> WatchSnapshot {
        var next = self
        let at = command.tappedAt
        switch command.action {
        case .start:
            guard activeBoutStart == nil else { return self }
            next.activeBoutStart = at
            let planned = today?.plan.boutMinutes ?? Plan.plan(for: 1, limit: checkIn?.limitMinutes).boutMinutes
            next.timerReviewTime = Progression.timerReviewTime(start: at, plannedWalkMinutes: planned, calendar: calendar)
        case .stop, .keep, .discard:
            guard let start = activeBoutStart, WatchSync.sameTimer(start, command.timerStart) else { return self }
            if command.action == .stop, stopNeedsReview(now: at) { return self }
            next.activeBoutStart = nil
            next.timerReviewTime = nil
            guard let end = WatchSync.creditedEnd(command.action, start: start, at: at),
                  var record = today, record.date == calendar.startOfDay(for: start) else { return next }
            record.bouts.append(Bout(start: start, end: end))
            next.today = record
        case .checkIn(let sore):
            guard let offer = checkIn, today == nil else { return self }
            let record = DayRecord(date: calendar.startOfDay(for: at), planDay: offer.planDay(sore: sore),
                                   soreAtCheckIn: sore, limitMinutes: offer.limitMinutes)
            next.today = record
            next.dayLabel = record.dayLabel
            next.day = record.date
            next.checkIn = nil
        }
        return next
    }
}

/// Something tapped on the watch, for the phone to apply.
struct WatchCommand: Codable, Equatable, Identifiable {
    enum Action: Codable, Equatable {
        case start
        case stop
        /// Stop after the review asked, keeping the whole walk up to the tap, as the phone's
        /// "Keep all" does. The watch's "Keep N min".
        case keep
        case discard
        case checkIn(sore: Bool)
    }

    var id = UUID()
    var action: Action
    /// When it was tapped. The phone applies it as of then, not as of when it arrived.
    var tappedAt: Date
    /// The start of the timer the watch showed when Stop or Discard was tapped. A stop for another timer does nothing.
    var timerStart: Date?
}

/// What the phone remembers about watch commands, so each is applied once and in order.
struct WatchLedger: Codable, Equatable {
    /// Ids of the latest commands dealt with, oldest first.
    var handled: [UUID] = []
    /// The latest tap time among them. A command tapped before it arrived out of order.
    var lastTap: Date?

    static let kept = 50

    mutating func note(_ command: WatchCommand, inOrder: Bool) {
        handled = Array((handled + [command.id]).suffix(Self.kept))
        if inOrder { lastTap = max(lastTap ?? command.tappedAt, command.tappedAt) }
    }
}

enum WatchSync {
    /// What became of a command on the phone.
    enum Outcome: Equatable {
        case applied
        /// Already dealt with: the same id came again.
        case duplicate
        /// Tapped before a command already applied, so it arrived out of order. Applying it now could
        /// start a timer that was already stopped, so it does nothing.
        case outOfOrder
        /// A start while a timer runs.
        case timerRunning
        /// A stop or discard with no timer running.
        case noTimer
        /// A stop or discard meant for another timer than the one running.
        case otherTimer
        /// A plain stop of a timer that looks forgotten. It is left running for the phone to ask about.
        case needsReview
        /// A check-in when the phone wasn't asking one.
        case notNeeded
        /// Tapped before something the phone has since done: a timer started, stopped or discarded
        /// on the phone after the tap, or a check-in from a day that is over. Applying it now would
        /// start a timer nobody is walking with, or put a card before one that already exists.
        case stale
    }

    /// Keys of the dictionaries WatchConnectivity carries.
    static let snapshotKey = "snapshot"
    static let commandKey = "command"
    /// A message from the watch asking for the latest snapshot.
    static let helloKey = "hello"

    /// Timer starts as they came through JSON. Compared within a millisecond, not exactly.
    static func sameTimer(_ a: Date, _ b: Date?) -> Bool {
        guard let b else { return false }
        return abs(a.timeIntervalSince(b)) < 0.001
    }

    /// Where the walk ends for a stop action, or nil when it records nothing (discarded, or under a minute).
    static func creditedEnd(_ action: WatchCommand.Action, start: Date, at: Date) -> Date? {
        let ran = at.timeIntervalSince(start)
        guard ran >= Progression.shortestTimedBoutSeconds else { return nil }
        switch action {
        case .stop, .keep: return at
        default: return nil
        }
    }

    /// Sorted keys, so the same value always gives the same bytes and a change can be spotted by comparing them.
    static func encode<T: Encodable>(_ value: T) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try? encoder.encode(value)
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Any?) -> T? {
        guard let data = data as? Data else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

#if os(iOS)
// The phone's half: building a snapshot from its Store, and applying a command to it.
extension WatchSync {
    static func snapshot(of store: Store, ledger: WatchLedger, now: Date = .now) -> WatchSnapshot {
        let today = store.todayRecord(now: now)
        let checkIn = store.needsCheckIn(now: now)
            ? WatchSnapshot.CheckIn(fineDay: store.planDayIfCheckedIn(sore: false, now: now),
                                    soreDay: store.planDayIfCheckedIn(sore: true, now: now),
                                    limitMinutes: store.state.dailyLimitMinutes,
                                    canChangeTarget: store.checkInCanChangeTarget,
                                    latestPlanDay: store.latestRecord?.planDay)
            : nil
        return WatchSnapshot(madeAt: now, day: store.startOfDay(now), today: today, dayLabel: today?.dayLabel,
                             activeBoutStart: store.state.activeBoutStart, timerReviewTime: store.timerReviewTime,
                             checkIn: checkIn, streak: store.streak(now: now), level: store.level,
                             look: store.look.rawValue, handled: ledger.handled)
    }

    /// Checks a command against the Store as it is now and applies it through the Store's own
    /// methods, as of the moment it was tapped. Anything that no longer makes sense does nothing.
    /// `now` is when it reached the phone.
    @discardableResult
    static func apply(_ command: WatchCommand, to store: Store, ledger: inout WatchLedger, now: Date = .now) -> Outcome {
        if ledger.handled.contains(command.id) { return .duplicate }
        if let last = ledger.lastTap, command.tappedAt < last {
            ledger.note(command, inOrder: false)
            return .outOfOrder
        }
        ledger.note(command, inOrder: true)
        let at = command.tappedAt
        switch command.action {
        case .start, .stop, .keep, .discard:
            // The ledger orders the watch's taps; this orders them against the phone's own.
            if let changed = store.state.timerChangedAt, at < changed { return .stale }
        case .checkIn:
            break
        }
        switch command.action {
        case .start:
            guard store.state.activeBoutStart == nil else { return .timerRunning }
            store.startBout(now: at)
        case .stop, .keep, .discard:
            guard let start = store.state.activeBoutStart else { return .noTimer }
            guard sameTimer(start, command.timerStart) else { return .otherTimer }
            switch command.action {
            case .stop:
                // A timer that looks forgotten is never credited blindly: the watch asks first and
                // sends what she chose, so a plain stop here means the two disagreed.
                if at.timeIntervalSince(start) >= Progression.shortestTimedBoutSeconds, store.stopNeedsReview(now: at) {
                    return .needsReview
                }
                store.stopBout(now: at)
            case .keep:
                // She was asked and chose to keep it all: credited up to the tap, as "Keep all" on the phone.
                store.stopBout(now: at)
            default:
                store.discardBout(now: at)
            }
        case .checkIn(let sore):
            // Only for the phone's own day, and only before any card on or after it: a check-in
            // from a day that has ended would put a card before one already worked out from it.
            guard store.startOfDay(at) == store.startOfDay(now) else { return .stale }
            guard store.needsCheckIn(now: at) else { return .notNeeded }
            guard store.latestRecord.map({ $0.date < store.startOfDay(at) }) ?? true else { return .stale }
            store.checkIn(sore: sore, now: at)
        }
        return .applied
    }
}
#endif
