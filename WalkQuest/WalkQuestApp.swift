import SwiftUI

@main
struct WalkQuestApp: App {
    @State private var store = WalkQuestApp.makeStore()
    @State private var health = Health()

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
}

/// Debug builds can launch with `-demo mid|walking|done|fresh` to show seeded data
/// from a throwaway file, leaving real data untouched. Always off in release builds.
enum DemoMode {
    static var scenario: String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "demo")
        #else
        nil
        #endif
    }
}
