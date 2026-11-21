import Foundation

enum WidgetKinds {
    static let lyrics = "CarLyricsLyricsWidget"
    static let custom = "CarLyricsCustomTextWidget"
}

/// Eine Zeile synchroner Lyrics (Zeit in Sekunden ab Songbeginn).
struct LyricLine: Codable, Hashable {
    let time: TimeInterval
    let text: String
}

/// Momentaufnahme dessen, was bei Spotify gerade läuft.
struct NowPlaying: Codable, Equatable {
    var trackID: String
    var title: String
    var artist: String
    var album: String
    var durationMs: Int
    var progressMs: Int
    var isPlaying: Bool
    var fetchedAt: Date

    var duration: TimeInterval { Double(durationMs) / 1000 }

    /// Zeitpunkt, an dem der Song (rechnerisch) begonnen hat.
    var trackStart: Date { fetchedAt.addingTimeInterval(-Double(progressMs) / 1000) }

    /// Aktuelle Position im Song in Sekunden.
    func position(at date: Date = Date()) -> TimeInterval {
        let base = Double(progressMs) / 1000
        guard isPlaying else { return base }
        return min(base + date.timeIntervalSince(fetchedAt), duration)
    }
}

/// Was die App für die Widgets ablegt.
struct WidgetSnapshot: Codable {
    var nowPlaying: NowPlaying?
    var lines: [LyricLine] = []
    var plainLyrics: String?
}

/// Datenaustausch zwischen App und Widget über die App Group.
enum SharedStore {
    static let appGroup = "group.com.nivo.carlyrics"
    private static let snapshotKey = "snapshot"
    private static let customTextKey = "customText"

    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    static func load() -> WidgetSnapshot {
        guard let data = defaults.data(forKey: snapshotKey),
              let snap = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else { return WidgetSnapshot() }
        return snap
    }

    static func save(_ snapshot: WidgetSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot) { defaults.set(data, forKey: snapshotKey) }
    }

    static var customText: String {
        get { defaults.string(forKey: customTextKey) ?? "" }
        set { defaults.set(newValue, forKey: customTextKey) }
    }
}

enum LRCParser {
    private static let tag = try! NSRegularExpression(pattern: #"\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]"#)

    /// Parst LRC-Text („[01:23.45] Zeile“) in sortierte Zeilen.
    static func parse(_ lrc: String) -> [LyricLine] {
        var result: [LyricLine] = []
        for raw in lrc.components(separatedBy: .newlines) {
            let ns = raw as NSString
            let full = NSRange(location: 0, length: ns.length)
            let matches = tag.matches(in: raw, range: full)
            guard !matches.isEmpty else { continue }
            let text = tag.stringByReplacingMatches(in: raw, range: full, withTemplate: "")
                .trimmingCharacters(in: .whitespaces)
            for m in matches {
                let min = Double(ns.substring(with: m.range(at: 1))) ?? 0
                let sec = Double(ns.substring(with: m.range(at: 2))) ?? 0
                var frac = 0.0
                if m.range(at: 3).location != NSNotFound {
                    let f = ns.substring(with: m.range(at: 3))
                    frac = (Double(f) ?? 0) / pow(10, Double(f.count))
                }
                result.append(LyricLine(time: min * 60 + sec + frac, text: text))
            }
        }
        return result.sorted { $0.time < $1.time }
    }

    /// Index der Zeile, die zur Zeit `t` aktiv ist.
    static func index(at t: TimeInterval, in lines: [LyricLine]) -> Int? {
        lines.lastIndex { $0.time <= t }
    }

    static func display(_ line: LyricLine) -> String {
        line.text.isEmpty ? "♪" : line.text
    }
}
