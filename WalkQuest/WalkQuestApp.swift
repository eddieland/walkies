import SwiftUI

@main
struct WalkQuestApp: App {
    @State private var store = WalkQuestApp.makeStore()
    @State private var health = WalkQuestApp.makeHealth()

    var body: some Scene {
        WindowGroup {
            TodayView()
                .environment(store)
                .environment(health)
        }
    }

    private static func makeStore() -> Store {
        #if DEBUG
        if let scenario = DemoMode.scenario { return Store.demo(scenario) }
        #endif
        return Store()
    }

    private static func makeHealth() -> Health {
        #if DEBUG
        if DemoMode.scenario == "suggest" {
            // An untimed 25 minutes that falls between the seeded walks.
            let end = Date.now.addingTimeInterval(-125 * 60)
            return Health(walksToday: [DateInterval(start: end.addingTimeInterval(-25 * 60), end: end)])
        }
        #endif
        return Health()
    }
}

/// Debug builds can launch with `-demo mid|walking|done|fresh|suggest|checkin|log|timer|overrun`
/// to show seeded data from a throwaway file, leaving real data untouched. `checkin` shows the
/// morning check-in, `log` opens the log sheet, `timer` opens it for a timer left running, and
/// `overrun` is that timer without the sheet. Always off in release builds.
enum DemoMode {
    static var scenario: String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "demo")
        #else
        nil
        #endif
    }
}
