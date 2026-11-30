import SwiftUI

@main
struct WalkQuestApp: App {
    @State private var store = Store()
    @State private var health = Health()

    var body: some Scene {
        WindowGroup {
            TodayView()
                .environment(store)
                .environment(health)
        }
    }
}
