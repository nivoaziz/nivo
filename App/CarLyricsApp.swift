import SwiftUI

@main
struct CarLyricsApp: App {
    @StateObject private var auth: SpotifyAuth
    @StateObject private var location: LocationManager
    @StateObject private var monitor: PlaybackMonitor

    init() {
        let auth = SpotifyAuth()
        let location = LocationManager()
        _auth = StateObject(wrappedValue: auth)
        _location = StateObject(wrappedValue: location)
        _monitor = StateObject(wrappedValue: PlaybackMonitor(auth: auth, location: location))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(auth)
                .environmentObject(location)
                .environmentObject(monitor)
                .preferredColorScheme(.dark)
                .tint(.green)
        }
    }
}
