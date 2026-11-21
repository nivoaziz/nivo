import ActivityKit
import SwiftUI
import WidgetKit

struct CarLyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CarLyricsAttributes.self) { context in
            LiveLyricsView(state: context.state)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "music.note").foregroundStyle(.green)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let speed = context.state.speedKmh {
                        Text("\(speed) km/h").font(.caption.monospacedDigit())
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.currentLine).font(.headline).lineLimit(2)
                        Text(context.state.nextLine).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Image(systemName: "music.note").foregroundStyle(.green)
            } compactTrailing: {
                Text(context.state.speedKmh.map { "\($0)" } ?? "♪").font(.caption.monospacedDigit())
            } minimal: {
                Image(systemName: "music.note").foregroundStyle(.green)
            }
        }
        // .small wird von CarPlay (iOS 26) und der Apple Watch genutzt.
        .supplementalActivityFamilies([.small, .medium])
    }
}

struct LiveLyricsView: View {
    @Environment(\.activityFamily) private var family
    let state: CarLyricsAttributes.ContentState

    var body: some View {
        switch family {
        case .small:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(state.title).font(.caption2.bold()).lineLimit(1)
                    Spacer()
                    if let speed = state.speedKmh {
                        Text("\(speed) km/h").font(.caption2.monospacedDigit()).foregroundStyle(.green)
                    }
                }
                Text(state.currentLine)
                    .font(.headline)
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
            }
            .foregroundStyle(.white)
            .padding(8)
        default:
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(state.title)\(state.artist.isEmpty ? "" : " · \(state.artist)")")
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                        .lineLimit(1)
                    Text(state.currentLine)
                        .font(.title3.bold())
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    if !state.nextLine.isEmpty {
                        Text(state.nextLine).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                if let speed = state.speedKmh {
                    VStack(spacing: 0) {
                        Text("\(speed)").font(.title.bold().monospacedDigit())
                        Text("km/h").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            .foregroundStyle(.white)
            .padding()
        }
    }
}
