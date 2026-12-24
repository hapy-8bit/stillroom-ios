import AVFoundation
import Foundation

/// Mechanical cassette fast-forward / rewind audio service.
/// Plays an immediate looping DC-motor whirr + oxide tape hiss bed for every track
/// (local or Navidrome) and, for local files, layers real time-compressed forward or
/// reversed 6x spool audio rendered safely off the main actor via `AVAudioPlayer`.
/// Never alters `AVAudioSession` category, mode, or routing.
@MainActor
final class OneTapeWindingSoundService {
    private var motorPlayer: AVAudioPlayer?
    private var spoolPlayer: AVAudioPlayer?
    private var spoolTask: Task<Void, Never>?
    private var cachedMotorWAV: Data?
    private var generation = 0
    private var isActive = false

    func start(direction: Int, localURL: URL?, startPosition: TimeInterval, duration: TimeInterval) {
        guard direction != 0 else { return }
        stop(playReleaseClick: false)
        guard !AVAudioSession.sharedInstance().isOtherAudioPlaying else { return }
        isActive = true
        generation += 1
        let request = generation
        let dir = direction > 0 ? 1 : -1

        // 1. Immediate motor whirr + tape friction hiss bed (<5ms start).
        let motorData = cachedMotorWAV ?? Self.synthesizeMotorLoopWAV()
        cachedMotorWAV = motorData
        if let player = try? AVAudioPlayer(data: motorData, fileTypeHint: AVFileType.wav.rawValue) {
            player.numberOfLoops = -1
            player.volume = 0.0
            player.prepareToPlay()
            if player.play() {
                player.setVolume(0.24, fadeDuration: 0.045)
                motorPlayer = player
            }
        }

        // 2. For local recordings, render real 6x forward/reversed tape-head audio.
        guard let localURL, localURL.isFileURL, duration.isFinite, duration > 0 else { return }
        let safeStart = min(max(0, startPosition), duration)
        spoolTask = Task { [weak self] in
            var windowOrigin = safeStart
            let windowMediaSeconds = 18.0
            let spoolSpeed = OneTapeTransportRules.windingRate // 6.0x
            while !Task.isCancelled {
                let wav = await Task.detached(priority: .userInitiated) {
                    Self.renderSpoolSegmentWAV(
                        url: localURL,
                        startSeconds: windowOrigin,
                        mediaSpanSeconds: windowMediaSeconds,
                        direction: dir,
                        speed: spoolSpeed
                    )
                }.value
                guard !Task.isCancelled, let self, self.generation == request, self.isActive else { return }
                guard let wav else { return }
                self.playSpoolWAV(wav)
                let playbackDuration = (windowMediaSeconds / spoolSpeed) - 0.12
                windowOrigin += Double(dir) * windowMediaSeconds
                if windowOrigin <= 0.05 || windowOrigin >= duration - 0.05 { return }
                do {
                    try await Task.sleep(for: .milliseconds(Int(max(250, playbackDuration * 1_000))))
                } catch { return }
            }
        }
    }

    func stop(playReleaseClick: Bool = false) {
        generation += 1
        spoolTask?.cancel()
        spoolTask = nil
        let hadActive = isActive
        isActive = false
        fadeOutAndRelease(&motorPlayer)
        fadeOutAndRelease(&spoolPlayer)
        if playReleaseClick && hadActive {
            playSoftStopClick()
        }
    }

    private func playSpoolWAV(_ data: Data) {
        fadeOutAndRelease(&spoolPlayer)
        guard let player = try? AVAudioPlayer(data: data, fileTypeHint: AVFileType.wav.rawValue) else { return }
        player.numberOfLoops = 0
        player.volume = 0.0
        player.prepareToPlay()
        if player.play() {
            player.setVolume(0.32, fadeDuration: 0.04)
            spoolPlayer = player
        }
    }

    private func fadeOutAndRelease(_ slot: inout AVAudioPlayer?) {
        guard let existing = slot else { return }
        slot = nil
        existing.setVolume(0, fadeDuration: 0.04)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(45))
            existing.stop()
        }
    }

    private func playSoftStopClick() {
        guard let url = Bundle.main.url(forResource: "OneTapeTrackStep", withExtension: "wav"),
              let data = try? Data(contentsOf: url),
              let click = try? AVAudioPlayer(data: data, fileTypeHint: AVFileType.wav.rawValue) else { return }
        click.volume = 0.35
        click.prepareToPlay()
        click.play()
        // Keep alive briefly until the 158ms cue completes.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(220))
            _ = click
        }
    }

    // MARK: - Seamless Motor Whirr + Tape Hiss Synthesizer (Pure PCM16 WAV)

    private static func synthesizeMotorLoopWAV() -> Data {
        let sampleRate = 22_050
        let loopDuration = 2.4
        let fadeSamples = Int(Double(sampleRate) * 0.22)
        let loopSamples = Int(Double(sampleRate) * loopDuration)
        let totalSamples = loopSamples + fadeSamples

        var raw = [Float](repeating: 0, count: totalSamples)
        var rng: UInt64 = 0x51C5_A7E1_9042_3D11
        var lpState: Float = 0
        var hpState: Float = 0
        var prevIn: Float = 0
        let twoPi = Float.pi * 2.0

        for i in 0..<totalSamples {
            let t = Float(i) / Float(sampleRate)
            // Subtle brushed DC motor hum + reel hub eccentricity flutter (~6.2 Hz).
            let flutter = 1.0 + 0.14 * sinf(twoPi * 6.25 * t) + 0.06 * sinf(twoPi * 12.5 * t + 0.9)
            let motor = (
                0.34 * sinf(twoPi * 182.0 * t) +
                0.18 * sinf(twoPi * 364.0 * t + 0.4) +
                0.08 * sinf(twoPi * 546.0 * t + 1.1) +
                0.05 * sinf(twoPi * 41.5 * t)
            ) * flutter

            // Deterministic band-limited analog oxide tape hiss (~1.1 kHz – 5.2 kHz).
            rng = rng &* 6364136223846793005 &+ 1442695040888963407
            let white = Float(Int32(bitPattern: UInt32(truncatingIfNeeded: rng >> 32))) / Float(Int32.max)
            hpState = 0.78 * (hpState + white - prevIn)
            prevIn = white
            lpState += 0.46 * (hpState - lpState)
            let hiss = lpState * (0.28 + 0.04 * sinf(twoPi * 3.1 * t))

            raw[i] = max(-0.92, min(0.92, motor * 0.36 + hiss * 0.52))
        }

        // Equal-power Hann crossfade tail onto head for a click-free loop.
        var loop = [Float](repeating: 0, count: loopSamples)
        for i in 0..<loopSamples {
            if i < fadeSamples {
                let u = Float(i) / Float(fadeSamples)
                let fadeIn = 0.5 - 0.5 * cosf(Float.pi * u)
                let fadeOut = 1.0 - fadeIn
                loop[i] = raw[i] * fadeIn + raw[loopSamples + i] * fadeOut
            } else {
                loop[i] = raw[i]
            }
        }
        return encodeMonoPCM16WAV(samples: loop, sampleRate: sampleRate)
    }

    // MARK: - Local Audio 6x Forward / Reversed Tape-Head Spool Renderer

    private nonisolated static func renderSpoolSegmentWAV(
        url: URL,
        startSeconds: TimeInterval,
        mediaSpanSeconds: TimeInterval,
        direction: Int,
        speed: Double
    ) -> Data? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let fileRate = file.processingFormat.sampleRate
        let totalFrames = file.length
        guard fileRate > 0, totalFrames > 0 else { return nil }

        let targetRate = 22_050.0
        let spanFrames = AVAudioFramePosition(mediaSpanSeconds * fileRate)
        let startFrame: AVAudioFramePosition
        let readCount: AVAudioFramePosition
        if direction > 0 {
            startFrame = min(totalFrames, max(0, AVAudioFramePosition(startSeconds * fileRate)))
            readCount = min(spanFrames, totalFrames - startFrame)
        } else {
            let endFrame = min(totalFrames, max(0, AVAudioFramePosition(startSeconds * fileRate)))
            startFrame = max(0, endFrame - spanFrames)
            readCount = endFrame - startFrame
        }
        guard readCount > Int64(fileRate * 0.15) else { return nil }

        // Step through source in bounded 0.5s chunks so memory stays tiny even for 192 kHz Hi-Res files.
        let outputCount = Int((Double(readCount) / fileRate / speed) * targetRate)
        guard outputCount > 64, outputCount < 160_000 else { return nil }

        // Read directly using file's processingFormat and mix to mono while decimating.
        let strideFrames = (fileRate * speed) / targetRate
        var output = [Float](repeating: 0, count: outputCount)
        let chunkCapacity: AVAudioFrameCount = 32_768
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: chunkCapacity) else {
            return nil
        }

        file.framePosition = startFrame
        var framesConsumed: Int64 = 0
        var nextSamplePos: Double = 0
        var outIndex = 0
        let channels = Int(file.processingFormat.channelCount)
        guard channels > 0 else { return nil }

        while framesConsumed < readCount && outIndex < outputCount {
            let remaining = AVAudioFrameCount(min(Int64(chunkCapacity), readCount - framesConsumed))
            do { try file.read(into: buffer, frameCount: remaining) } catch { break }
            let got = Int(buffer.frameLength)
            guard got > 0, let floatData = buffer.floatChannelData else { break }

            while nextSamplePos < Double(framesConsumed + Int64(got)) && outIndex < outputCount {
                let localIdx = Int(nextSamplePos - Double(framesConsumed))
                if localIdx >= 0 && localIdx < got {
                    var sum: Float = 0
                    for ch in 0..<channels {
                        sum += floatData[ch][localIdx]
                    }
                    output[outIndex] = sum / Float(channels)
                    outIndex += 1
                }
                nextSamplePos += strideFrames
            }
            framesConsumed += Int64(got)
        }
        guard outIndex > 64 else { return nil }
        if outIndex < output.count { output.removeLast(output.count - outIndex) }
        if direction < 0 { output.reverse() }

        // Tape-head bandpass (~650 Hz – 4.2 kHz) + gentle soft-clip so squeaky cueing
        // sits warmly inside the cassette deck without harsh piercing highs.
        var hp: Float = 0
        var prev: Float = 0
        var lp: Float = 0
        let ramp = min(output.count / 4, Int(targetRate * 0.03))
        for i in 0..<output.count {
            let x = output[i]
            hp = 0.84 * (hp + x - prev)
            prev = x
            lp += 0.52 * (hp - lp)
            var shaped = tanhf(lp * 1.45) * 0.72
            if i < ramp {
                shaped *= Float(i) / Float(max(1, ramp))
            } else if i > output.count - ramp {
                shaped *= Float(output.count - i) / Float(max(1, ramp))
            }
            output[i] = shaped
        }
        return encodeMonoPCM16WAV(samples: output, sampleRate: Int(targetRate))
    }

    private nonisolated static func encodeMonoPCM16WAV(samples: [Float], sampleRate: Int) -> Data {
        let dataBytes = samples.count * 2
        var data = Data(capacity: 44 + dataBytes)
        func appendLE32(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendLE16(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: "RIFF".utf8)
        appendLE32(UInt32(36 + dataBytes))
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        appendLE32(16)
        appendLE16(1) // PCM
        appendLE16(1) // Mono
        appendLE32(UInt32(sampleRate))
        appendLE32(UInt32(sampleRate * 2))
        appendLE16(2)
        appendLE16(16)
        data.append(contentsOf: "data".utf8)
        appendLE32(UInt32(dataBytes))
        for sample in samples {
            let clamped = max(-1.0, min(1.0, sample))
            let int16 = Int16(clamped * 32_767.0)
            var le = int16.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        return data
    }
}
