import ActivityKit
import Foundation

/// Manages the single active Lock Screen & Dynamic Island Live Activity for One Cassette.
/// Throttles non-structural updates to preserve battery and degrades silently whenever
/// Live Activities are disabled in iOS Settings.
@MainActor
final class OneTapeLiveActivityService {
    static let shared = OneTapeLiveActivityService()

    private var activity: Activity<OneTapeLiveActivityAttributes>?
    private var lastPublishedTrackID: String?
    private var lastPublishedPlaying: Bool?
    private var lastUpdateDate: Date = .distantPast

    private init() {}

    func sync(
        track: Track?,
        queueCount: Int,
        trackIndex: Int,
        position: TimeInterval,
        duration: TimeInterval,
        progress: Double,
        isPlaying: Bool
    ) {
        let info = ActivityAuthorizationInfo()
        guard info.areActivitiesEnabled else { return }

        guard let track else {
            endAll()
            return
        }

        let now = Date()
        let safeDuration = duration.isFinite && duration > 0 ? duration : max(0, track.duration)
        let safePosition = position.isFinite ? min(max(0, position), max(safeDuration, 0)) : 0
        let sideLabel = queueCount <= 1 || trackIndex < queueCount / 2 ? "A" : "B"
        let state = OneTapeLiveActivityAttributes.ContentState(
            title: track.title.isEmpty ? "未命名歌曲" : track.title,
            artist: track.artist.isEmpty ? "未知艺人" : track.artist,
            album: track.album.isEmpty ? "One Cassette" : track.album,
            trackNumber: trackIndex + 1,
            trackCount: max(1, queueCount),
            isPlaying: isPlaying,
            progress: min(1, max(0, progress)),
            positionSeconds: safePosition,
            durationSeconds: safeDuration,
            sideLabel: sideLabel,
            updatedAt: now
        )

        if activity == nil {
            activity = Activity<OneTapeLiveActivityAttributes>.activities.first
        }

        if let active = activity {
            let structuralChange = lastPublishedTrackID != track.id || lastPublishedPlaying != isPlaying
            guard structuralChange || now.timeIntervalSince(lastUpdateDate) >= 4.0 else { return }
            lastPublishedTrackID = track.id
            lastPublishedPlaying = isPlaying
            lastUpdateDate = now
            let content = ActivityContent(state: state, staleDate: now.addingTimeInterval(30 * 60))
            Task {
                await active.update(content)
            }
        } else if isPlaying {
            let attributes = OneTapeLiveActivityAttributes(sessionID: "one-cassette-deck")
            let content = ActivityContent(state: state, staleDate: now.addingTimeInterval(30 * 60))
            do {
                activity = try Activity.request(
                    attributes: attributes,
                    content: content,
                    pushType: nil
                )
                lastPublishedTrackID = track.id
                lastPublishedPlaying = isPlaying
                lastUpdateDate = now
            } catch {
                // Live Activities can fail on unsupported contexts; never interrupt audio.
            }
        }
    }

    func endAll() {
        let targets = Activity<OneTapeLiveActivityAttributes>.activities
        activity = nil
        lastPublishedTrackID = nil
        lastPublishedPlaying = nil
        guard !targets.isEmpty else { return }
        Task {
            for item in targets {
                await item.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
