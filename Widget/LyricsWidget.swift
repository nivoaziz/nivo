import SwiftUI
import WidgetKit

struct LyricsEntry: TimelineEntry {
    let date: Date
    let title: String
    let artist: String
    let current: String
    let next: String
    let isPlaying: Bool

    static let sample = LyricsEntry(
        date: .now, title: "Ivy", artist: "Frank Ocean",
        current: "I thought that I was dreamin' when you said you love me",
        next: "The start of nothin'", isPlaying: true)
}

/// Trick: Weil wir die Zeitstempel jeder Lyrics-Zeile kennen, legen wir für jede
/// Zeile einen eigenen Timeline-Eintrag an. iOS schaltet die Zeilen dann selbst
/// zum richtigen Zeitpunkt um – ohne dass die App das Widget ständig neu laden muss.
struct LyricsProvider: TimelineProvider {
    func placeholder(in context: Context) -> LyricsEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (LyricsEntry) -> Void) {
        completion(context.isPreview ? .sample : Self.entries(now: .now).first ?? .sample)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LyricsEntry>) -> Void) {
        let now = Date()
        let snap = SharedStore.load()
        var policy: TimelineReloadPolicy = .never
        if let np = snap.nowPlaying, np.isPlaying {
            policy = .after(np.trackStart.addingTimeInterval(np.duration + 5))
        }
        completion(Timeline(entries: Self.entries(now: now), policy: policy))
    }

    static func entries(now: Date) -> [LyricsEntry] {
        let snap = SharedStore.load()
        guard let np = snap.nowPlaying else {
            return [LyricsEntry(date: now, title: "CarLyrics", artist: "",
                                current: "Starte CarLyrics & Spotify", next: "", isPlaying: false)]
        }
        let lines = snap.lines

        func entry(_ date: Date, _ index: Int?) -> LyricsEntry {
            var current: String
            var next = ""
            if let i = index {
                current = LRCParser.display(lines[i])
                if i + 1 < lines.count { next = LRCParser.display(lines[i + 1]) }
            } else if let first = lines.first {
                current = "♪"
                next = LRCParser.display(first)
            } else {
                current = snap.plainLyrics == nil ? "Keine Lyrics gefunden" : "Lyrics nicht synchron"
            }
            return LyricsEntry(date: date, title: np.title, artist: np.artist,
                               current: current, next: next, isPlaying: np.isPlaying)
        }

        let position = np.position(at: now)
        var result = [entry(now, LRCParser.index(at: position, in: lines))]
        guard np.isPlaying, !lines.isEmpty else { return result }

        let start = np.trackStart
        for (i, line) in lines.enumerated() where line.time > position {
            result.append(entry(start.addingTimeInterval(line.time), i))
            if result.count >= 200 { break }
        }
        let end = start.addingTimeInterval(np.duration)
        if end > now {
            result.append(LyricsEntry(date: end, title: np.title, artist: np.artist,
                                      current: "♪", next: "", isPlaying: false))
        }
        return result
    }
}

struct LyricsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: LyricsEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: entry.isPlaying ? "waveform" : "pause.fill")
                    .foregroundStyle(.green)
                VStack(alignment: .leading, spacing: 0) {
                    Text(entry.title).font(.caption.bold()).lineLimit(1)
                    if !entry.artist.isEmpty {
                        Text(entry.artist).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
            Text(entry.current)
                .font(family == .systemSmall ? .headline : .title3.bold())
                .lineLimit(4)
                .minimumScaleFactor(0.6)
            if !entry.next.isEmpty && family != .systemSmall {
                Text(entry.next)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .foregroundStyle(.white)
    }
}

struct LyricsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKinds.lyrics, provider: LyricsProvider()) { entry in
            LyricsWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [.black, Color(white: 0.12)], startPoint: .top, endPoint: .bottom)
                }
        }
        .configurationDisplayName("Live-Lyrics")
        .description("Zeigt die aktuelle Zeile des Songs, der bei Spotify läuft.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
