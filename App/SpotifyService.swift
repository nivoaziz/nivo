import Foundation

@MainActor
struct SpotifyService {
    let auth: SpotifyAuth

    /// Liefert den aktuell laufenden Song oder `nil`, wenn nichts läuft.
    func currentlyPlaying() async throws -> NowPlaying? {
        let token = try await auth.validAccessToken()
        var req = URLRequest(url: URL(string: "https://api.spotify.com/v1/me/player/currently-playing")!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, resp) = try await URLSession.shared.data(for: req)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200: break
        case 204: return nil
        case 401:
            auth.invalidateAccessToken()
            throw SpotifyError.unauthorized
        default: throw SpotifyError.http(status)
        }

        let r = try JSONDecoder().decode(CurrentlyPlayingResponse.self, from: data)
        guard let item = r.item else { return nil }
        return NowPlaying(
            trackID: item.id ?? "\(item.name)-\(item.duration_ms)",
            title: item.name,
            artist: item.artists?.map(\.name).joined(separator: ", ") ?? "",
            album: item.album?.name ?? "",
            durationMs: item.duration_ms,
            progressMs: r.progress_ms ?? 0,
            isPlaying: r.is_playing,
            fetchedAt: Date()
        )
    }
}

private struct CurrentlyPlayingResponse: Decodable {
    struct Artist: Decodable { let name: String }
    struct Album: Decodable { let name: String }
    struct Item: Decodable {
        let id: String?
        let name: String
        let duration_ms: Int
        let artists: [Artist]?
        let album: Album?
    }
    let progress_ms: Int?
    let is_playing: Bool
    let item: Item?
}
