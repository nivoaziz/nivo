import SwiftUI
import WidgetKit

struct CustomTextEntry: TimelineEntry {
    let date: Date
    let text: String
}

struct CustomTextProvider: TimelineProvider {
    func placeholder(in context: Context) -> CustomTextEntry {
        CustomTextEntry(date: .now, text: "Cause baby, close just isn't close enough")
    }

    func getSnapshot(in context: Context, completion: @escaping (CustomTextEntry) -> Void) {
        let text = SharedStore.customText
        completion(text.isEmpty ? placeholder(in: context) : CustomTextEntry(date: .now, text: text))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CustomTextEntry>) -> Void) {
        let text = SharedStore.customText
        let entry = CustomTextEntry(date: .now, text: text.isEmpty ? "Text in der CarLyrics-App eingeben" : text)
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct CustomTextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKinds.custom, provider: CustomTextProvider()) { entry in
            Text(entry.text)
                .font(.headline)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .containerBackground(for: .widget) { Color.black }
        }
        .configurationDisplayName("Mein Text")
        .description("Zeigt einen eigenen Text oder Lieblings-Lyric.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
