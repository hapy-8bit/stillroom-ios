import AVFoundation
import Synchronization

/// Serial system work stays off the main actor; activating an audio route can block for hundreds of milliseconds.
actor AudioSessionActivation {
    static let shared = AudioSessionActivation()
    private let invalidationCount = Atomic<Int>(0)
    private var active = false
    private var activatedEpoch = -1
    private var lastActivatedAt: ContinuousClock.Instant?

    func activate(refreshAfter: Duration = .seconds(45)) throws {
        let session = AVAudioSession.sharedInstance()
        let epoch = invalidationCount.load(ordering: .acquiring)
        if active,
           activatedEpoch == epoch,
           session.category == .playback,
           let lastActivatedAt,
           lastActivatedAt.duration(to: .now) < refreshAfter {
            return
        }
        do {
            if session.category != .playback { try session.setCategory(.playback, mode: .default) }
            try session.setActive(true)
            // Only cache activation when no interruption or background invalidation
            // arrived while setActive(true) was blocking on mediaserverd.
            if invalidationCount.load(ordering: .acquiring) == epoch {
                active = true
                activatedEpoch = epoch
                lastActivatedAt = .now
            } else {
                active = false
                lastActivatedAt = nil
            }
        } catch {
            active = false
            lastActivatedAt = nil
            throw error
        }
    }

    /// Synchronous invalidation prevents a queued background/interruption event from
    /// losing a race against an immediately following play() activation check.
    nonisolated func invalidate() {
        _ = invalidationCount.wrappingAdd(1, ordering: .acquiringAndReleasing)
    }
}
