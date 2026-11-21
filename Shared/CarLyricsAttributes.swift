import ActivityKit
import Foundation

/// Live Activity – wird auf dem Sperrbildschirm, in der Dynamic Island
/// und (ab iOS 26) in CarPlay angezeigt.
struct CarLyricsAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var artist: String
        var currentLine: String
        var nextLine: String
        var isPlaying: Bool
        var speedKmh: Int?
    }
}
