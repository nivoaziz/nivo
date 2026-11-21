import ActivityKit
import Foundation
import WidgetKit

/// Fragt Spotify regelmäßig ab, lädt Lyrics und hält Widgets + Live Activity aktuell.
@MainActor
final class PlaybackMonitor: ObservableObject {
    @Published private(set) var nowPlaying: NowPlaying?
    @Published private(set) var lines: [LyricLine] = []
    @Published private(set) var plainLyrics: String?
    @Published private(set) var currentIndex: Int?
    @Published private(set) var status = "Nicht gestartet"
    @Published private(set) var isRunning = false

    private let spotify: SpotifyService
    private let location: LocationManager
    private var loopTask: Task<Void, Never>?
    private var activity: Activity<CarLyricsAttributes>?
    private var lastState: CarLyricsAttributes.ContentState?
    private var lastActivityUpdate = Date.distantPast

    init(auth: SpotifyAuth, location: LocationManager) {
        spotify = SpotifyService(auth: auth)
        self.location = location
        activity = Activity<CarLyricsAttributes>.activities.first
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        status = "Startet…"
        location.start()
        loopTask = Task { [weak self] in
            var lastPoll = Date.distantPast
            while !Task.isCancelled {
                guard let self else { return }
                if Date().timeIntervalSince(lastPoll) >= 3 {
                    lastPoll = Date()
                    await self.poll()
                }
                await self.tick()
                try? await Task.sleep(for: .milliseconds(400))
            }
        }
    }

    func stop() {
        loopTask?.cancel()
        loopTask = nil
        isRunning = false
        status = "Gestoppt"
        location.stop()
        let ending = activity
        activity = nil
        lastState = nil
        Task { await ending?.end(nil, dismissalPolicy: .immediate) }
    }

    // MARK: - Spotify abfragen

    private func poll() async {
        do {
            let expected = nowPlaying?.position()
            let previous = nowPlaying
            let np = try await spotify.currentlyPlaying()
            nowPlaying = np

            guard let np else {
                lines = []
                plainLyrics = nil
                currentIndex = nil
                status = "Bei Spotify läuft gerade nichts"
                if previous != nil { publishWidgets() }
                return
            }
            status = np.isPlaying ? "Läuft" : "Pausiert"

            if previous?.trackID != np.trackID {
                lines = []
                plainLyrics = nil
                currentIndex = nil
                if let result = await LyricsService.shared.lyrics(for: np) {
                    lines = result.syncedLyrics.map(LRCParser.parse) ?? []
                    plainLyrics = result.instrumental == true ? "♪ Instrumental ♪" : result.plainLyrics
                }
                publishWidgets()
            } else if previous?.isPlaying != np.isPlaying
                        || abs((expected ?? 0) - np.position()) > 2.5 {
                // Pause/Play oder Spulen erkannt → Widget-Zeitplan neu berechnen
                publishWidgets()
            }
        } catch {
            status = error.localizedDescription
        }
    }

    // MARK: - Aktuelle Zeile bestimmen

    private func tick() async {
        if let np = nowPlaying {
            let idx = LRCParser.index(at: np.position() + 0.3, in: lines)
            if idx != currentIndex { currentIndex = idx }
        }
        await updateLiveActivity()
    }

    private func contentState() -> CarLyricsAttributes.ContentState {
        var current = ""
        var next = ""
        if let i = currentIndex, i < lines.count {
            current = LRCParser.display(lines[i])
            if i + 1 < lines.count { next = LRCParser.display(lines[i + 1]) }
        } else if let first = lines.first {
            current = "♪"
            next = LRCParser.display(first)
        } else if nowPlaying != nil {
            current = plainLyrics == nil ? "Keine Lyrics gefunden" : "Lyrics nicht synchron verfügbar"
        } else {
            let custom = SharedStore.customText
            current = custom.isEmpty ? "Starte Musik in Spotify" : custom
        }
        return .init(
            title: nowPlaying?.title ?? "CarLyrics",
            artist: nowPlaying?.artist ?? "",
            currentLine: current,
            nextLine: next,
            isPlaying: nowPlaying?.isPlaying ?? false,
            speedKmh: location.speedKmh
        )
    }

    private func updateLiveActivity() async {
        let state = contentState()
        let now = Date()
        guard state != lastState else { return }
        // Reine Tempo-Änderungen höchstens alle 2 s schicken, Lyrics-Wechsel sofort.
        let onlySpeedChanged = lastState.map {
            $0.currentLine == state.currentLine && $0.title == state.title && $0.isPlaying == state.isPlaying
        } ?? false
        if onlySpeedChanged && now.timeIntervalSince(lastActivityUpdate) < 2 { return }

        lastState = state
        lastActivityUpdate = now
        let content = ActivityContent(state: state, staleDate: now.addingTimeInterval(120))

        if let activity, activity.activityState == .active {
            await activity.update(content)
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            activity = try? Activity.request(attributes: CarLyricsAttributes(), content: content, pushType: nil)
        }
    }

    // MARK: - Widgets

    private func publishWidgets() {
        SharedStore.save(WidgetSnapshot(nowPlaying: nowPlaying, lines: lines, plainLyrics: plainLyrics))
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKinds.lyrics)
    }
}
