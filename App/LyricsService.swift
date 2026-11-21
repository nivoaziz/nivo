import Foundation

/// Antwort von LRCLIB (https://lrclib.net) – kostenlose Datenbank mit synchronen Lyrics.
struct LyricsResult: Decodable {
    let syncedLyrics: String?
    let plainLyrics: String?
    let instrumental: Bool?
}

actor LyricsService {
    static let shared = LyricsService()
    private var cache: [String: LyricsResult] = [:]

    func lyrics(for track: NowPlaying) async -> LyricsResult? {
        if let cached = cache[track.trackID] { return cached }

        var exact = URLComponents(string: "https://lrclib.net/api/get")!
        exact.queryItems = [
            .init(name: "track_name", value: track.title),
            .init(name: "artist_name", value: track.artist),
            .init(name: "album_name", value: track.album),
            .init(name: "duration", value: String(track.durationMs / 1000)),
        ]
        if let result: LyricsResult = try? await fetch(exact.url!) {
            cache[track.trackID] = result
            return result
        }

        // Fallback: unscharfe Suche (z. B. wenn Album/Länge leicht abweichen)
        var search = URLComponents(string: "https://lrclib.net/api/search")!
        search.queryItems = [
            .init(name: "track_name", value: track.title),
            .init(name: "artist_name", value: track.artist.components(separatedBy: ",").first ?? track.artist),
        ]
        if let list: [LyricsResult] = try? await fetch(search.url!),
           let best = list.first(where: { $0.syncedLyrics != nil }) ?? list.first {
            cache[track.trackID] = best
            return best
        }
        return nil
    }

    private func fetch<T: Decodable>(_ url: URL) async throws -> T {
        var req = URLRequest(url: url)
        req.setValue("CarLyrics/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
