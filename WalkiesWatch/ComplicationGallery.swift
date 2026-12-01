#if DEBUG
import SwiftUI
import WidgetKit

/// `-demo faces`: the complication's faces in every family for the seeded glances, drawn in the
/// app so they can be screenshotted without putting them on a watch face. `-theme` picks the look,
/// and `-face mid|walking|done|checkin|none` shows only that glance, so it fits one screen.
/// The corner's curved label is drawn only on a real face, so here the corner shows its middle alone.
/// Sizes are those of a 46mm watch.
struct ComplicationGallery: View {
    let look: Look

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(samples, id: \.name) { sample in
                    Text(sample.name).font(.caption2).foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        face(sample.glance, .accessoryCircular, width: 54, height: 54)
                        face(sample.glance, .accessoryCorner, width: 54, height: 54)
                    }
                    face(sample.glance, .accessoryRectangular, width: 184, height: 84)
                    face(sample.glance, .accessoryInline, width: 184, height: 20)
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private var samples: [(name: String, glance: WatchGlance)] {
        let all = WatchGlance.samples(look: look)
        guard let only = UserDefaults.standard.string(forKey: "face") else { return all }
        return all.filter { $0.name == only }
    }

    private func face(_ glance: WatchGlance, _ family: WidgetFamily, width: CGFloat, height: CGFloat) -> some View {
        ComplicationView(glance: glance, family: family)
            .frame(width: width, height: height)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.08)))
    }
}
#endif
