import SwiftUI

@main
struct WalkiesWatchApp: App {
    @State private var model = WalkiesWatchApp.makeModel()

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
