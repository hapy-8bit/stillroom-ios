import AVFoundation
import UIKit

struct PlaybackSnapshot: Equatable {
    var position: TimeInterval = 0
    var duration: TimeInterval = 0
    var isPlaying = false
    var isPreparing = false
}

/// One AVPlayer owns both local files and HTTP streams. UI samples this engine;
/// visual reel phases remain independent of its media clock.
@MainActor
final class AudioPlayback {
    var onSnapshot: (PlaybackSnapshot) -> Void = { _ in }
    var onFinish: () -> Void = {}
    var onError: (String) -> Void = { _ in }
    var onExternalPause: () -> Void = {}
    var onSeekCompleted: () -> Void = {}
    var onAnalysis: (AudioVisualizationFrame) -> Void = { _ in }
    private let player = AVPlayer()
    private var ticker: Any?
    private var itemObservation: NSKeyValueObservation?
    private var controlObservation: NSKeyValueObservation?
    private var observations: [NSObjectProtocol] = []
    private var itemNotifications: [NSObjectProtocol] = []
    private var activationTask: Task<Void, Never>?
    private var warmSessionTask: Task<Void, Never>?
    private var generation = 0
    private var warmGeneration = 0
    private var seekGeneration = 0
    private var playWanted = false
    private var sessionReady = false
    private var sessionActivatedAt: ContinuousClock.Instant?
    private var seeking = false
    private var pendingSeek: TimeInterval?
    private var pendingSeekRelaxed = false
    private var resumeDisplayPosition: TimeInterval?
    private var silentPreload = false
    private var currentURL: URL?
    private var durationHint: TimeInterval = 0
    private var resumeAfterInterruption = false
    private var processingTap: AudioPCMProcessingTap?
    private weak var processingTapItem: AVPlayerItem?
    private var analysisTask: Task<Void, Never>?
    private var tapGeneration = 0
    private var analysisRunGeneration = 0
    private var allowsAnalysis = true
    private var demandAnalysis = true
    private var shouldAnalyze: Bool { allowsAnalysis && demandAnalysis }
    private var diagnosticState: (playing: Bool, preparing: Bool)?

    var canPlayCurrentItem: Bool {
        guard let item = player.currentItem else { return false }
        return item.status != .failed && item.error == nil
    }

    var isRemoteBufferStale: Bool {
        guard !playWanted, let item = player.currentItem,
              let url = currentURL, !url.isFileURL else { return false }
        if item.status == .failed || item.error != nil { return true }
        guard item.status == .readyToPlay, !seeking, pendingSeek == nil else { return false }
        if mediaDuration > 0, item.currentTime().seconds >= mediaDuration - 1.0 { return false }
        return bufferedAhead(of: item) < 0.25 && !item.isPlaybackLikelyToKeepUp
    }

    init() {
        player.automaticallyWaitsToMinimizeStalling = true
        allowsAnalysis = UIApplication.shared.applicationState != .background
        controlObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.emit() }
        }
        let center = NotificationCenter.default
        observations.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) {
            [weak self] note in Task { @MainActor in self?.handleInterruption(note) }
        })
        observations.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) {
            [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
            Task { @MainActor in self?.onExternalPause(); self?.pause() }
        })
        observations.append(center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) {
            [weak self] _ in
            Task { @MainActor in
                self?.invalidateAudioSession()
                self?.stop()
                self?.onError("系统音频服务已重置，请重新点播放。")
            }
        })
        observations.append(center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) {
            [weak self] _ in
            Task { @MainActor in
                self?.allowsAnalysis = false
                self?.pauseAnalysis()
            }
        })
        observations.append(center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) {
            [weak self] _ in
            Task { @MainActor in
                guard let self, !self.playWanted else { return }
                self.invalidateAudioSession()
            }
        })
        observations.append(center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) {
            [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.allowsAnalysis = true
                if self.playWanted {
                    self.startAnalysis()
                } else if self.shouldAnalyze, let item = self.player.currentItem, item.status == .readyToPlay {
                    self.preattachAnalysisIfNeeded(for: item)
                }
            }
        })
    }

    /// Suspends or resumes real-time PCM FFT work based on whether the visible
    /// player surface actually displays live audio-reactive meters/LEDs.
    func setVisualizationDemand(_ needed: Bool) {
        guard demandAnalysis != needed else { return }
        demandAnalysis = needed
        if needed {
            if playWanted {
                startAnalysis()
            } else if shouldAnalyze, let item = player.currentItem, item.status == .readyToPlay {
                preattachAnalysisIfNeeded(for: item)
            }
        } else {
            pauseAnalysis()
        }
    }

    deinit {
        activationTask?.cancel()
        warmSessionTask?.cancel()
        analysisTask?.cancel()
        if let ticker { player.removeTimeObserver(ticker) }
        itemObservation?.invalidate()
        controlObservation?.invalidate()
        (observations + itemNotifications).forEach(NotificationCenter.default.removeObserver)
    }

    func load(_ url: URL, durationHint: TimeInterval = 0, initialPosition: TimeInterval = 0) throws {
        PlaybackDiagnostics.shared.record(.load)
        try prepareItem(url, durationHint: durationHint, initialPosition: initialPosition, silent: false)
    }

    /// Loads and buffers a parked track without starting playback, activating
    /// AVAudioSession, publishing UI snapshots, or surfacing offline errors.
    func preload(_ url: URL, durationHint: TimeInterval = 0, initialPosition: TimeInterval = 0) throws {
        try prepareItem(url, durationHint: durationHint, initialPosition: initialPosition, silent: true)
    }

    @discardableResult
    func promotePreloaded() -> Bool {
        guard silentPreload, canPlayCurrentItem else { return false }
        silentPreload = false
        return true
    }

    /// Called on Play key touch-down so CoreAudio route activation overlaps
    /// finger contact time (~100ms) without interrupting another active app.
    func warmForUpcomingPlay() {
        guard !playWanted else { return }
        if sessionReady, let activatedAt = sessionActivatedAt,
           activatedAt.duration(to: .now) < .seconds(30) {
            return
        }
        guard !AVAudioSession.sharedInstance().isOtherAudioPlaying else { return }
        guard warmSessionTask == nil else { return }
        let token = warmGeneration
        warmSessionTask = Task { [weak self] in
            defer {
                if let self, self.warmGeneration == token { self.warmSessionTask = nil }
            }
            do {
                try await AudioSessionActivation.shared.activate(refreshAfter: .seconds(25))
                guard !Task.isCancelled, let self, self.warmGeneration == token else { return }
                self.sessionReady = true
                self.sessionActivatedAt = .now
            } catch {
                // Opportunistic touch-down warming stays silent; explicit play() reports errors.
            }
        }
    }

    private func prepareItem(_ url: URL, durationHint: TimeInterval,
                             initialPosition: TimeInterval, silent: Bool) throws {
        guard url.isFileURL || ["https", "http"].contains(url.scheme?.lowercased() ?? "") else {
            throw LibraryError.missingAudio
        }
        var localDuration: TimeInterval = 0
        if url.isFileURL {
            // Header validation preserves synchronous import-file errors without
            // allocating a second playback engine or reading the whole recording.
            let file = try AVAudioFile(forReading: url)
            if file.processingFormat.sampleRate > 0 {
                localDuration = Double(file.length) / file.processingFormat.sampleRate
            }
        }
        stop(silent: silent)
        self.silentPreload = silent
        self.currentURL = url
        self.durationHint = localDuration > 0 ? localDuration :
            (durationHint.isFinite ? max(0, durationHint) : 0)
        let sanitizedInitial = initialPosition.isFinite ? max(0, initialPosition) : 0
        let targetInitial = self.durationHint > 0 ?
            MediaTime.clamped(sanitizedInitial, duration: self.durationHint) : sanitizedInitial
        if targetInitial > 0 {
            pendingSeek = targetInitial
            // Relaxed tolerance avoids multi-range HTTP pre-roll on bookmark resume;
            // explicit user seeks keep frame-exact zero tolerance.
            pendingSeekRelaxed = !url.isFileURL
            resumeDisplayPosition = targetInitial
        }
        let item = AVPlayerItem(url: url)
        if !url.isFileURL {
            item.preferredForwardBufferDuration = 2.5
            item.canUseNetworkResourcesForLiveStreamingWhilePaused = true
        }
        player.replaceCurrentItem(with: item)
        itemObservation = item.observe(\.status, options: [.initial, .new]) { [weak self, weak item] _, _ in
            Task { @MainActor in
                guard let self, let item, self.player.currentItem === item else { return }
                self.itemChanged(item)
            }
        }
        let center = NotificationCenter.default
        itemNotifications.append(center.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) {
            [weak self, weak item] _ in
            Task { @MainActor in
                guard let self, let item, self.player.currentItem === item else { return }
                self.playWanted = false
                self.pauseAnalysis()
                self.removeTicker()
                self.emit()
                self.onFinish()
            }
        })
        itemNotifications.append(center.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) {
            [weak self, weak item] _ in
            Task { @MainActor in
                guard let self, let item, self.player.currentItem === item else { return }
                if self.silentPreload {
                    self.releaseAnalysis(silent: true)
                    return
                }
                self.failPlayback(item.error)
            }
        })
        if !silent { emit() }
    }

    func play() throws {
        PlaybackDiagnostics.shared.record(.play)
        guard let item = player.currentItem, item.status != .failed, item.error == nil else {
            throw LibraryError.missingAudio
        }
        silentPreload = false
        activationTask?.cancel()
        generation += 1
        let request = generation
        playWanted = true
        startAnalysis()
        emit()
        let sessionFresh = sessionReady &&
            sessionActivatedAt.map { $0.duration(to: .now) < .seconds(45) } == true
        activationTask = Task { [weak self, weak item] in
            do {
                if !sessionFresh {
                    try await AudioSessionActivation.shared.activate()
                }
                guard !Task.isCancelled, let self, let item, self.generation == request,
                      self.player.currentItem === item, self.playWanted else { return }
                if !sessionFresh {
                    self.sessionReady = true
                    self.sessionActivatedAt = .now
                }
                self.attemptPlayback()
            } catch {
                guard !Task.isCancelled, let self, self.generation == request else { return }
                self.failPlayback(error)
            }
        }
    }

    func pause() {
        PlaybackDiagnostics.shared.record(.pause, position: player.currentTime().seconds)
        generation += 1
        activationTask?.cancel()
        activationTask = nil
        playWanted = false
        resumeAfterInterruption = false
        player.pause()
        pauseAnalysis()
        removeTicker()
        emit()
    }

    func seek(_ seconds: TimeInterval) {
        PlaybackDiagnostics.shared.record(.seek, position: seconds)
        guard let item = player.currentItem, seconds.isFinite else { return }
        silentPreload = false
        resumeDisplayPosition = nil
        pendingSeekRelaxed = false
        pendingSeek = mediaDuration > 0 ? MediaTime.clamped(seconds, duration: mediaDuration) : max(0, seconds)
        if item.status == .readyToPlay, !seeking { performPendingSeek(item) }
    }

    func stop() { stop(silent: false) }

    private func stop(silent: Bool) {
        if !silent { PlaybackDiagnostics.shared.record(.stop) }
        generation += 1
        activationTask?.cancel()
        activationTask = nil
        playWanted = false
        resumeAfterInterruption = false
        silentPreload = false
        player.pause()
        releaseAnalysis(silent: silent)
        removeTicker()
        seekGeneration += 1
        pendingSeek = nil
        pendingSeekRelaxed = false
        resumeDisplayPosition = nil
        seeking = false
        durationHint = 0
        currentURL = nil
        itemObservation?.invalidate()
        itemObservation = nil
        itemNotifications.forEach(NotificationCenter.default.removeObserver)
        itemNotifications = []
        player.replaceCurrentItem(with: nil)
        if !silent { emit() }
    }

    private func invalidateAudioSession() {
        warmGeneration += 1
        warmSessionTask?.cancel()
        warmSessionTask = nil
        sessionReady = false
        sessionActivatedAt = nil
        AudioSessionActivation.shared.invalidate()
    }

    private var mediaDuration: TimeInterval {
        let seconds = player.currentItem?.duration.seconds ?? 0
        return seconds.isFinite && seconds > 0 ? seconds : durationHint
    }

    private func itemChanged(_ item: AVPlayerItem) {
        switch item.status {
        case .readyToPlay:
            if pendingSeek != nil { performPendingSeek(item) }
            else if silentPreload { preattachAnalysisIfNeeded(for: item) }
            else { attemptPlayback() }
        case .failed:
            if silentPreload { releaseAnalysis(silent: true) }
            else { failPlayback(item.error) }
        default:
            if !silentPreload { emit() }
        }
    }

    private func attemptPlayback() {
        guard playWanted, sessionReady, !seeking,
              let item = player.currentItem, item.status == .readyToPlay else { emit(); return }
        if pendingSeek != nil { performPendingSeek(item); return }
        let currentSeconds = player.currentTime().seconds
        if mediaDuration > 0, currentSeconds.isFinite, currentSeconds >= mediaDuration - 0.001 {
            pendingSeek = 0
            pendingSeekRelaxed = false
            performPendingSeek(item)
            return
        }
        if canStartImmediately(item) {
            player.playImmediately(atRate: 1.0)
        } else {
            player.play()
        }
        startTicker()
        // Reuse the pre-play timestamp instead of synchronously re-entering
        // FigFilePlayer's item lock while MediaToolbox applies the new rate.
        emit(positionOverride: currentSeconds.isFinite ? max(0, currentSeconds) : nil)
    }

    private func canStartImmediately(_ item: AVPlayerItem) -> Bool {
        if currentURL?.isFileURL == true { return true }
        return item.isPlaybackLikelyToKeepUp || bufferedAhead(of: item) >= 0.35
    }

    private func bufferedAhead(of item: AVPlayerItem) -> TimeInterval {
        let current = item.currentTime().seconds
        guard current.isFinite else { return 0 }
        var best: TimeInterval = 0
        for value in item.loadedTimeRanges {
            let range = value.timeRangeValue
            let start = range.start.seconds
            let duration = range.duration.seconds
            guard start.isFinite, duration.isFinite, duration > 0 else { continue }
            let end = start + duration
            if current >= start - 0.15, end > current {
                best = max(best, end - current)
            }
        }
        return best
    }

    private func performPendingSeek(_ item: AVPlayerItem) {
        guard !seeking, let target = pendingSeek else { return }
        let relaxed = pendingSeekRelaxed
        pendingSeek = nil
        pendingSeekRelaxed = false
        seeking = true
        seekGeneration += 1
        let request = seekGeneration
        let tolerance = relaxed ? CMTime(seconds: 0.5, preferredTimescale: 600) : .zero
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                    toleranceBefore: tolerance, toleranceAfter: tolerance) { [weak self, weak item] _ in
            Task { @MainActor in
                guard let self, let item, self.seekGeneration == request,
                      self.player.currentItem === item else { return }
                self.seeking = false
                self.resumeDisplayPosition = nil
                if self.silentPreload {
                    if self.pendingSeek != nil { self.performPendingSeek(item) }
                    else { self.preattachAnalysisIfNeeded(for: item) }
                    return
                }
                self.emit()
                // Keep at most one physical seek and the newest pending target.
                // Repeated wind intents must not keep canceling a slow HTTP seek.
                if self.pendingSeek != nil { self.performPendingSeek(item) }
                else { self.onSeekCompleted(); self.attemptPlayback() }
            }
        }
    }

    private func startTicker() {
        guard ticker == nil else { return }
        ticker = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
                                                queue: .main) { [weak self] _ in
            Task { @MainActor in self?.emit() }
        }
    }

    private func removeTicker() {
        if let ticker { player.removeTimeObserver(ticker); self.ticker = nil }
    }

    private func emit(positionOverride: TimeInterval? = nil) {
        guard !silentPreload else { return }
        let rawSeconds = positionOverride ?? player.currentTime().seconds
        let seconds: TimeInterval
        if let resume = resumeDisplayPosition, (seeking || pendingSeek != nil),
           (!rawSeconds.isFinite || rawSeconds < 0.05) {
            seconds = resume
        } else {
            seconds = rawSeconds.isFinite ? max(0, rawSeconds) : 0
        }
        let playing = player.timeControlStatus == .playing && player.rate > 0
        let preparing = playWanted && !playing
        if diagnosticState?.playing != playing || diagnosticState?.preparing != preparing {
            diagnosticState = (playing, preparing)
            PlaybackDiagnostics.shared.record(.state, position: seconds,
                playing: playing, preparing: preparing)
        }
        if playing { processingTap?.markPlaybackStarted() }
        else if shouldAnalyze, playWanted, processingTap != nil { onAnalysis(.preparing) }
        onSnapshot(PlaybackSnapshot(position: seconds,
            duration: mediaDuration, isPlaying: playing, isPreparing: playWanted && !playing))
    }

    private func failPlayback(_ error: Error? = nil) {
        PlaybackDiagnostics.shared.record(.failure, error: (error ?? player.currentItem?.error) as NSError?)
        invalidateAudioSession()
        pause()
        // NSError can contain the authenticated streaming URL. Keep failures
        // actionable without allowing credentials into UI, logs or diagnostics.
        onError("音乐暂时无法播放，请检查服务器连接或音频格式后重试。")
    }

    private func startAnalysis() {
        guard shouldAnalyze, playWanted, let item = player.currentItem else { return }
        if let tap = processingTap, processingTapItem === item {
            analysisRunGeneration += 1
            tap.setRunID(analysisRunGeneration)
            tap.setSuspended(false)
            if player.timeControlStatus == .playing { tap.markPlaybackStarted() }
            else { onAnalysis(.preparing) }
            return
        }
        analysisRunGeneration += 1
        onAnalysis(.preparing)
        guard analysisTask == nil else { return }
        attachAnalysis(to: item)
    }

    private func preattachAnalysisIfNeeded(for item: AVPlayerItem) {
        guard shouldAnalyze, processingTap == nil, analysisTask == nil,
              player.currentItem === item else { return }
        attachAnalysis(to: item)
    }

    private func attachAnalysis(to item: AVPlayerItem) {
        tapGeneration += 1
        let tapToken = tapGeneration
        analysisTask = Task { [weak self, weak item] in
            defer {
                if let self, self.tapGeneration == tapToken { self.analysisTask = nil }
            }
            guard let item else { return }
            do {
                let tracks = try await item.asset.loadTracks(withMediaType: .audio)
                guard !Task.isCancelled, let self, self.tapGeneration == tapToken,
                      self.player.currentItem === item, self.shouldAnalyze else { return }
                guard let track = tracks.first else { throw PCMAnalysisError.unavailable }
                // Bitstream surround/spatial tracks (AC-3, E-AC-3, APAC) cannot host an
                // MTAudioProcessingTap without risking silent output; bypass cleanly.
                let descriptions = (try? await track.load(.formatDescriptions)) ?? []
                if descriptions.contains(where: { Self.isPassthroughSurround($0) }) {
                    throw PCMAnalysisError.unavailable
                }
                let startSuspended = !self.playWanted
                let initialRun = self.analysisRunGeneration
                let pipeline = try AudioPCMProcessingTap(startSuspended: startSuspended, runID: initialRun) {
                    [weak self, weak item] frame, run in
                    Task { @MainActor in
                        guard let self, let item, self.tapGeneration == tapToken,
                              self.analysisRunGeneration == run,
                              self.player.currentItem === item, self.playWanted, self.shouldAnalyze,
                              self.player.timeControlStatus == .playing else { return }
                        self.onAnalysis(frame)
                    }
                }
                let parameters = AVMutableAudioMixInputParameters(track: track)
                parameters.audioTapProcessor = pipeline.tap
                let mix = AVMutableAudioMix()
                mix.inputParameters = [parameters]
                item.audioMix = mix
                self.processingTap = pipeline
                self.processingTapItem = item
                if self.playWanted, self.player.timeControlStatus == .playing {
                    pipeline.markPlaybackStarted()
                }
            } catch {
                guard !Task.isCancelled, let self, self.tapGeneration == tapToken else { return }
                if !self.silentPreload, self.playWanted {
                    PlaybackDiagnostics.shared.record(.analysisUnavailable, error: error as NSError)
                    self.onAnalysis(.unsupported)
                }
            }
        }
    }

    private static func isPassthroughSurround(_ description: CMFormatDescription) -> Bool {
        let subType = CMFormatDescriptionGetMediaSubType(description)
        let passthroughCodes: Set<FourCharCode> = [
            kAudioFormatAC3,
            kAudioFormat60958AC3,
            kAudioFormatEnhancedAC3
        ]
        return passthroughCodes.contains(subType)
    }

    private func pauseAnalysis() {
        analysisRunGeneration += 1
        processingTap?.setRunID(analysisRunGeneration)
        processingTap?.setSuspended(true)
        if !silentPreload { onAnalysis(.idle) }
    }

    private func releaseAnalysis(silent: Bool = false) {
        // Detach before dropping our tap owner. CoreMedia keeps its callback
        // context alive until finalize; queued worker frames fail generation checks.
        tapGeneration += 1
        analysisRunGeneration += 1
        analysisTask?.cancel(); analysisTask = nil
        processingTap?.setSuspended(true)
        player.currentItem?.audioMix = nil
        processingTap = nil
        processingTapItem = nil
        if !silent { onAnalysis(.idle) }
    }

    private func handleInterruption(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        if type == .began {
            let wasPlaying = playWanted || player.rate > 0
            invalidateAudioSession()
            onExternalPause()
            pause()
            resumeAfterInterruption = wasPlaying
        } else {
            let rawOptions = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let shouldResume = resumeAfterInterruption &&
                AVAudioSession.InterruptionOptions(rawValue: rawOptions).contains(.shouldResume)
            resumeAfterInterruption = false
            if shouldResume {
                do { try play() } catch { onError("音频中断后未能恢复，请点播放重试。") }
            }
        }
    }
}

