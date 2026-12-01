import SwiftUI

@main
struct WalkiesWatchApp: App {
    /// One model for the app, reached also from the background task, which has no view to ask.
    private static let shared = makeModel()

    @State private var model = WalkiesWatchApp.shared

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if WatchDemo.scenario == "faces" {
                ComplicationGallery(look: WatchDemo.look ?? .girlyPop)
            } else {
                today
            }
            #else
            today
            #endif
        }
        // The phone sent a snapshot while the app wasn't running: take it now, so the face
        // shows it without waiting for the app to be opened.
        .backgroundTask(.watchConnectivity) {
            await WalkiesWatchApp.shared.catchUp()
        }
    }

    private var today: some View {
        WatchTodayView()
            .environment(model)
            // The look the phone chose. Before the phone has said, the first look.
            .environment(\.theme, (WatchDemo.look ?? model.snapshot?.chosenLook ?? .girlyPop).theme)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { model.refresh() }
            }
    }

    private static func makeModel() -> WatchModel {
        #if DEBUG
        if let scenario = WatchDemo.scenario { return WatchDemo.model(scenario) }
        #endif
        return WatchModel()
    }
}
