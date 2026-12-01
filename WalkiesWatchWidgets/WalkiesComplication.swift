import SwiftUI
import WidgetKit

/// The watch-face complication: today's minutes against the target, ticking while a walk is timed.
/// It reads the snapshot the watch app last showed from the App Group, and tapping it opens the app.
@main
struct WalkiesComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WalkiesToday", provider: GlanceProvider()) { entry in
            GlanceEntryView(entry: entry)
        }
        .configurationDisplayName("Today's walking")
        .description("Minutes walked against today's target.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct GlanceEntry: TimelineEntry {
    let date: Date
    let glance: WatchGlance
}

struct GlanceProvider: TimelineProvider {
    func placeholder(in context: Context) -> GlanceEntry {
        GlanceEntry(date: .now, glance: WatchGlance.samples()[0].glance)
    }

    func getSnapshot(in context: Context, completion: @escaping (GlanceEntry) -> Void) {
        let now = Date.now
        let snapshot = Self.storedSnapshot()
        // The face gallery shows a filled-in example until the phone has sent something.
        if context.isPreview, snapshot == nil {
            completion(placeholder(in: context))
        } else {
            completion(GlanceEntry(date: now, glance: WatchGlance(snapshot: snapshot, now: now)))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlanceEntry>) -> Void) {
        let now = Date.now
        let snapshot = Self.storedSnapshot()
        let entries = WatchGlance.timeline(for: snapshot, now: now).map {
            GlanceEntry(date: $0, glance: WatchGlance(snapshot: snapshot, now: $0))
        }
        let policy: TimelineReloadPolicy = WatchGlance.renewal(for: snapshot, now: now).map { .after($0) } ?? .atEnd
        completion(Timeline(entries: entries, policy: policy))
    }

    /// The snapshot the watch app last showed, with its unanswered taps laid over it.
    static func storedSnapshot() -> WatchSnapshot? {
        WatchSync.decode(WatchSnapshot.self,
                         from: UserDefaults(suiteName: WatchGlance.appGroup)?.data(forKey: WatchGlance.snapshotKey))
    }
}

struct GlanceEntryView: View {
    let entry: GlanceEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        ComplicationView(glance: entry.glance, family: family)
            // Shown in the Smart Stack; a face draws its own background instead.
            .containerBackground(for: .widget) { entry.glance.theme.ground }
    }
}

#if DEBUG
private func previewEntries(_ look: Look = .girlyPop) -> [GlanceEntry] {
    WatchGlance.samples(look: look).map { GlanceEntry(date: .now, glance: $0.glance) }
}

#Preview("Circular", as: .accessoryCircular) { WalkiesComplication() } timeline: { for entry in previewEntries() { entry } }
#Preview("Rectangular", as: .accessoryRectangular) { WalkiesComplication() } timeline: { for entry in previewEntries() { entry } }
#Preview("Rectangular, Teal ink", as: .accessoryRectangular) { WalkiesComplication() } timeline: { for entry in previewEntries(.tealInk) { entry } }
#Preview("Inline", as: .accessoryInline) { WalkiesComplication() } timeline: { for entry in previewEntries() { entry } }
#Preview("Corner", as: .accessoryCorner) { WalkiesComplication() } timeline: { for entry in previewEntries() { entry } }
#endif
