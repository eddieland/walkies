import SwiftUI

@main
struct WalkiesApp: App {
    @State private var store: Store
    @State private var health = WalkiesApp.makeHealth()

    @Environment(\.scenePhase) private var scenePhase

    init() {
        let store = WalkiesApp.makeStore()
        _store = State(initialValue: store)
        // Started here, not from a view, so a watch command that wakes the app in the background
        // is still applied and saved. Demo data never reaches the watch, and the watch never changes it.
        if DemoMode.scenario == nil { WatchLink.shared.start(store: store) }
    }

    var body: some Scene {
        WindowGroup {
            TodayView()
                .environment(store)
                .environment(health)
                .environment(\.theme, (DemoMode.look ?? store.look).theme)
                // iOS refuses to change the icon until the app is active.
                .onChange(of: scenePhase, initial: true) { matchIcon() }
                // After the Today screen's own start-of-day work, which runs on the same change.
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active, DemoMode.scenario == nil else { return }
                    DispatchQueue.main.async { WatchLink.shared.refresh() }
                }
                .onChange(of: store.look) { matchIcon() }
        }
    }

    /// The Home Screen icon follows the look this phone chose. Demo data and a look forced for a
    /// screenshot leave it alone: the icon is real, and iOS puts a notice over the screen when it changes.
    private func matchIcon() {
        guard scenePhase == .active, DemoMode.scenario == nil, DemoMode.look == nil else { return }
        AppIcon.match(store.look.theme)
    }

    private static func makeStore() -> Store {
        #if DEBUG
        if let scenario = DemoMode.scenario { return Store.demo(scenario) }
        #endif
        return Store()
    }

    private static func makeHealth() -> Health {
        #if DEBUG
        if let scenario = DemoMode.scenario {
            // Seeded daily steps, so the "Your walking" sheet never reads HealthKit in a demo.
            let dailySteps = Store.demoDailySteps(scenario)
            guard scenario == "suggest" else { return Health(dailySteps: dailySteps) }
            // An untimed 25 minutes that falls between the seeded walks.
            let end = Date.now.addingTimeInterval(-125 * 60)
            return Health(walksToday: [DateInterval(start: end.addingTimeInterval(-25 * 60), end: end)],
                          dailySteps: dailySteps)
        }
        #endif
        return Health()
    }
}

enum AppIcon {
    /// Switches the Home Screen icon to the theme's, if it is showing a different one.
    /// iOS tells the user itself when the icon changes.
    @MainActor
    static func match(_ theme: Theme) {
        let app = UIApplication.shared
        guard app.supportsAlternateIcons, app.alternateIconName != theme.alternateIcon else { return }
        app.setAlternateIconName(theme.alternateIcon)
    }
}

/// Debug builds can launch with
/// `-demo mid|walking|done|fresh|suggest|checkin|log|timer|overrun|repeat|graduate|ramp|steady|limit|first|checkin-steady|ramp-done|steady-done|done-early|log-yesterday|how|gains|gains-small|gains-flat|gains-down|gains-soon|gains-first|gains-nohistory|gains-none`
/// to show seeded data from a throwaway file, leaving real data untouched. `checkin` shows the
/// morning check-in, `log` opens the log sheet, `timer` opens it for a timer left running,
/// `overrun` is that timer without the sheet, and `repeat` is the morning after a card that
/// wasn't filled. `graduate` is a full card on the build-up's last day, `ramp` is two days past
/// the build-up and `steady` is a month into the 4-hour cap. `ramp-done` is a full card on the
/// ramp's last day, `steady-done` a full card at the cap and `checkin-steady` the morning
/// check-in at the cap. `done-early` is a card filled in two walks of a planned three and
/// `log-yesterday` is the log sheet set to this time yesterday. `limit` is `mid` with a 60-minute
/// daily limit and `first` is the very first day. `how` opens the "How it works" sheet over `mid`.
/// The `gains` scenarios open the "Your walking" sheet with seeded steps, one for each of its states:
/// `gains` (steps up by about 2,700, over the `steady` data, showing every row), `gains-small` (up by about 600),
/// `gains-flat`, `gains-down`, `gains-soon` (over `mid`: too few days since the start), `gains-first`
/// (the first day, with steps from before only), `gains-nohistory` (steps since the start only) and
/// `gains-none` (no steps at all). No demo launch reads HealthKit for that sheet.
/// No demo launch sets or clears walk or day reminders, or asks to send them. `-theme girlyPop|tealInk` shows a look without
/// choosing it, for screenshots. Neither one changes the Home Screen icon. Always off in release builds.
enum DemoMode {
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
}
