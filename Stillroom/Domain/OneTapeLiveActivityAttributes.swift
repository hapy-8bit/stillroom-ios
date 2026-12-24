import ActivityKit
import Foundation

/// Shared Live Activity schema compiled into both `Stillroom` and `StillroomWidget`.
struct OneTapeLiveActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var artist: String
        var album: String
        var trackNumber: Int
        var trackCount: Int
        var isPlaying: Bool
        var progress: Double
        var positionSeconds: Double
        var durationSeconds: Double
        var sideLabel: String
        var updatedAt: Date
    }

    var sessionID: String
}
