import SwiftUI
import WidgetKit

struct ContentView: View {
    @EnvironmentObject private var auth: SpotifyAuth
    @EnvironmentObject private var location: LocationManager
    @EnvironmentObject private var monitor: PlaybackMonitor

    @State private var customText = SharedStore.customText
    @State private var errorMessage: String?
    @State private var savedCustom = false

    var body: some View {
        NavigationStack {
            List {
                if monitor.nowPlaying != nil || monitor.isRunning {
                    Section { KaraokeView() }
                }

                Section("Fahrt") {
                    Button {
                        monitor.isRunning ? monitor.stop() : monitor.start()
                    } label: {
                        Label(monitor.isRunning ? "Stoppen" : "Starten",
                              systemImage: monitor.isRunning ? "stop.circle.fill" : "play.circle.fill")
                            .font(.headline)
                    }
                    .disabled(!auth.isLoggedIn)
                    LabeledContent("Status", value: monitor.status)
                    if let speed = location.speedKmh {
                        LabeledContent("Tempo", value: "\(speed) km/h")
                    }
                }

                Section {
                    if auth.isLoggedIn {
                        Label("Mit Spotify verbunden", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Button("Abmelden", role: .destructive) {
                            monitor.stop()
                            auth.logout()
                        }
                    } else {
                        TextField("Spotify Client-ID", text: $auth.clientID)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.system(.body, design: .monospaced))
                        Button("Mit Spotify verbinden") {
                            Task {
                                do { try await auth.login() } catch { errorMessage = error.localizedDescription }
                            }
                        }
                    }
                } header: {
                    Text("Spotify")
                } footer: {
                    if !auth.isLoggedIn {
                        Text("Client-ID bekommst du kostenlos unter developer.spotify.com → Dashboard → Create app. Als Redirect URI \(SpotifyAuth.redirectURI) eintragen.")
                    }
                }

                Section {
                    TextEditor(text: $customText)
                        .frame(minHeight: 90)
                    Button(savedCustom ? "Gespeichert ✓" : "Im Widget anzeigen") {
                        SharedStore.customText = customText
                        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKinds.custom)
                        savedCustom = true
                        Task {
                            try? await Task.sleep(for: .seconds(2))
                            savedCustom = false
                        }
                    }
                } header: {
                    Text("Eigener Text")
                } footer: {
                    Text("Erscheint im Widget „Mein Text“, z. B. ein Lieblings-Lyric oder Zitat.")
                }

                Section("So kommt’s in CarPlay (iOS 26)") {
                    Text("1. iPhone-Einstellungen → Allgemein → CarPlay → dein Auto → Widgets: „Live-Lyrics“ und/oder „Mein Text“ hinzufügen.")
                    Text("2. Im Auto in CarPlay nach links wischen, um die Widgets zu sehen.")
                    Text("3. Hier auf „Starten“ tippen – die Live-Aktivität mit der aktuellen Zeile erscheint dann auch in CarPlay.")
                }
                .font(.footnote)
            }
            .navigationTitle("CarLyrics")
            .alert("Fehler", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }
}

/// Große Lyrics-Anzeige in der App selbst.
private struct KaraokeView: View {
    @EnvironmentObject private var monitor: PlaybackMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let np = monitor.nowPlaying {
                VStack(alignment: .leading, spacing: 2) {
                    Text(np.title).font(.headline)
                    Text(np.artist).font(.subheadline).foregroundStyle(.secondary)
                }
            }

            let lines = monitor.lines
            if lines.isEmpty {
                Text(monitor.nowPlaying == nil ? "Warte auf Spotify…" :
                        (monitor.plainLyrics == nil ? "Keine Lyrics gefunden" : "Lyrics nicht synchron verfügbar"))
                    .foregroundStyle(.secondary)
            } else {
                let idx = monitor.currentIndex
                let start = max((idx ?? 0) - 1, 0)
                let end = min((idx ?? -1) + 3, lines.count)
                ForEach(start..<end, id: \.self) { i in
                    Text(LRCParser.display(lines[i]))
                        .font(i == idx ? .title2.bold() : .body)
                        .foregroundStyle(i == idx ? .primary : .secondary)
                        .animation(.easeInOut, value: idx)
                }
            }
        }
        .padding(.vertical, 6)
    }
}
