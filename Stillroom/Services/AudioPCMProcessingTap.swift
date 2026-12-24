import Foundation
import AVFoundation
import MediaToolbox
import Synchronization

/// Single-slot handoff: audio claims 0→1→2, worker claims 2→3→0.
/// Busy display frames are dropped; the audio thread never waits or allocates.
/// Source audio remains untouched: developer.apple.com/documentation/mediatoolbox/mtaudioprocessingtapprocesscallback
private final class PCMAnalysisSlot: @unchecked Sendable {
    let state = Atomic<Int>(0)
    let availability = Atomic<Int>(0)
    let paused = Atomic<Bool>(false)
    let samples = UnsafeMutablePointer<Float>.allocate(capacity: AudioPCMAnalyzer.capacity)
    var count = 0
    var sampleRate: Double = 0
    var format = AudioStreamBasicDescription()

    init() { samples.initialize(repeating: 0, count: AudioPCMAnalyzer.capacity) }
    deinit { samples.deinitialize(count: AudioPCMAnalyzer.capacity); samples.deallocate() }

    func discardPending() {
        _ = state.compareExchange(expected: 2, desired: 0, ordering: .acquiringAndReleasing)
    }

    func configure(_ format: AudioStreamBasicDescription) {
        self.format = format
        let separate = format.mFormatFlags & kAudioFormatFlagIsNonInterleaved != 0
        let sampleBytes = Int(format.mBitsPerChannel / 8)
        let expectedStride = sampleBytes * (separate ? 1 : Int(format.mChannelsPerFrame))
        let isFloat32 = (format.mFormatFlags & kAudioFormatFlagIsFloat != 0) && format.mBitsPerChannel == 32
        let isSignedPCM = (format.mFormatFlags & kAudioFormatFlagIsSignedInteger != 0)
            && [16, 24, 32].contains(format.mBitsPerChannel)
        // Support Little- and Big-Endian (AIFF), 16/24/32-bit Hi-Res FLAC/WAV,
        // and multi-channel 5.1/7.1 surround streams up to 16 channels.
        let supported = format.mFormatID == kAudioFormatLinearPCM
            && format.mChannelsPerFrame > 0
            && format.mChannelsPerFrame <= 16
            && format.mSampleRate.isFinite && format.mSampleRate / 4 > 0
            && (isFloat32 || isSignedPCM)
            && expectedStride > 0
            && Int(format.mBytesPerFrame) >= expectedStride
        availability.store(supported ? 1 : 2, ordering: .releasing)
    }

    func consume(_ list: UnsafeMutablePointer<AudioBufferList>, frames: Int) {
        guard !paused.load(ordering: .acquiring),
              availability.load(ordering: .acquiring) == 1, frames > 0 else { return }
        guard state.compareExchange(expected: 0, desired: 1, ordering: .acquiringAndReleasing).exchanged else { return }
        let buffers = UnsafeMutableAudioBufferListPointer(list)
        let channels = Int(format.mChannelsPerFrame)
        let separate = format.mFormatFlags & kAudioFormatFlagIsNonInterleaved != 0
        let width = Int(format.mBitsPerChannel / 8)
        let frameBytes = Int(format.mBytesPerFrame)
        let isFloat = format.mFormatFlags & kAudioFormatFlagIsFloat != 0
        let isBigEndian = format.mFormatFlags & kAudioFormatFlagIsBigEndian != 0
        guard buffers.count >= (separate ? channels : 1), width > 0, frameBytes >= width else {
            state.store(0, ordering: .releasing); return
        }
        let requiredBytes = frames * frameBytes
        for channel in 0..<(separate ? channels : 1) {
            guard buffers[channel].mData != nil,
                  Int(buffers[channel].mDataByteSize) >= requiredBytes else {
                state.store(0, ordering: .releasing); return
            }
        }
        let count = min(frames, AudioPCMAnalyzer.capacity)
        let offset = frames - count
        // Use perceptual RMS-preserving gain for surround downmix so 5.1/7.1
        // channels keep natural meter dynamics without clipping or sounding faint.
        let channelGain: Float = channels <= 2 ? (1.0 / Float(channels)) : (1.0 / sqrt(Float(channels)))
        for frame in 0..<count {
            var mono: Float = 0
            let frameByteOffset = (offset + frame) * frameBytes
            for channel in 0..<channels {
                let rawBase = buffers[separate ? channel : 0].mData!.assumingMemoryBound(to: UInt8.self)
                let byteOffset = frameByteOffset + (separate ? 0 : channel * width)
                let value = decodeSample(rawBase + byteOffset, width: width, isFloat: isFloat, isBigEndian: isBigEndian)
                mono += value.isFinite ? value * channelGain : 0
            }
            samples[frame] = min(1, max(-1, mono))
        }
        self.count = count
        sampleRate = format.mSampleRate
        state.store(2, ordering: .releasing)
    }

    private func decodeSample(_ ptr: UnsafePointer<UInt8>, width: Int, isFloat: Bool, isBigEndian: Bool) -> Float {
        if isFloat {
            let bits = isBigEndian
                ? (UInt32(ptr[0]) << 24 | UInt32(ptr[1]) << 16 | UInt32(ptr[2]) << 8 | UInt32(ptr[3]))
                : (UInt32(ptr[0]) | UInt32(ptr[1]) << 8 | UInt32(ptr[2]) << 16 | UInt32(ptr[3]) << 24)
            return Float(bitPattern: bits)
        }
        switch width {
        case 2:
            let raw: UInt16 = isBigEndian
                ? (UInt16(ptr[0]) << 8 | UInt16(ptr[1]))
                : (UInt16(ptr[0]) | UInt16(ptr[1]) << 8)
            return Float(Int16(bitPattern: raw)) / 32_768.0
        case 3:
            let unsigned: UInt32 = isBigEndian
                ? (UInt32(ptr[0]) << 16 | UInt32(ptr[1]) << 8 | UInt32(ptr[2]))
                : (UInt32(ptr[0]) | UInt32(ptr[1]) << 8 | UInt32(ptr[2]) << 16)
            let signed = Int32(bitPattern: (unsigned & 0x0080_0000) != 0 ? (unsigned | 0xFF00_0000) : unsigned)
            return Float(signed) / 8_388_608.0
        default:
            let raw: UInt32 = isBigEndian
                ? (UInt32(ptr[0]) << 24 | UInt32(ptr[1]) << 16 | UInt32(ptr[2]) << 8 | UInt32(ptr[3]))
                : (UInt32(ptr[0]) | UInt32(ptr[1]) << 8 | UInt32(ptr[2]) << 16 | UInt32(ptr[3]) << 24)
            return Float(Int32(bitPattern: raw)) / 2_147_483_648.0
        }
    }
}

final class AudioPCMProcessingTap: @unchecked Sendable {
    let tap: MTAudioProcessingTap
    private let slot: PCMAnalysisSlot
    private let analyzer: AudioPCMAnalyzer
    private let workerQueue: DispatchQueue
    private let worker: DispatchSourceTimer
    private let onFrame: @Sendable (AudioVisualizationFrame, Int) -> Void
    private let playbackStarted = Atomic<Bool>(false)
    private let suspended = Atomic<Bool>(false)
    private let runID = Atomic<Int>(0)
    private var beganWaiting: ContinuousClock.Instant?
    private var scratch = [Float](repeating: 0, count: AudioPCMAnalyzer.capacity)
    private var hadPCM = false
    private var unsupportedSent = false

    init(startSuspended: Bool = false, runID initialRunID: Int = 0,
         onFrame: @escaping @Sendable (AudioVisualizationFrame, Int) -> Void) throws {
        let slot = PCMAnalysisSlot()
        slot.paused.store(startSuspended, ordering: .releasing)
        var callbacks = MTAudioProcessingTapCallbacks(version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: Unmanaged.passUnretained(slot).toOpaque(),
            init: { _, client, storage in
                guard let client else { return }
                _ = Unmanaged<PCMAnalysisSlot>.fromOpaque(client).retain()
                storage.pointee = client
            }, finalize: { tap in
                Unmanaged<PCMAnalysisSlot>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).release()
            }, prepare: { tap, _, format in
                let slot = Unmanaged<PCMAnalysisSlot>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).takeUnretainedValue()
                slot.configure(format.pointee)
            }, unprepare: { _ in }, process: { tap, requested, _, buffers, produced, flags in
                let status = MTAudioProcessingTapGetSourceAudio(tap, requested, buffers, flags, nil, produced)
                guard status == noErr, produced.pointee > 0 else { return }
                let slot = Unmanaged<PCMAnalysisSlot>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).takeUnretainedValue()
                slot.consume(buffers, frames: produced.pointee)
            })
        var created: MTAudioProcessingTap?
        let status = MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks,
                                               kMTAudioProcessingTapCreationFlag_PostEffects, &created)
        guard status == noErr, let tap = created else { throw PCMAnalysisError.unavailable }
        guard let analyzer = AudioPCMAnalyzer() else { throw PCMAnalysisError.unavailable }
        self.tap = tap
        self.slot = slot
        self.analyzer = analyzer
        self.onFrame = onFrame
        suspended.store(startSuspended, ordering: .releasing)
        runID.store(initialRunID, ordering: .releasing)
        workerQueue = DispatchQueue(label: "OneTape.audio-analysis", qos: .utility)
        worker = DispatchSource.makeTimerSource(queue: workerQueue)
        if startSuspended {
            worker.schedule(deadline: .distantFuture)
        } else {
            worker.schedule(deadline: .now() + .milliseconds(65), repeating: .milliseconds(65), leeway: .milliseconds(10))
        }
        worker.setEventHandler { [weak self] in self?.analyzePending() }
        worker.resume()
    }

    deinit { worker.cancel() }

    func markPlaybackStarted() { playbackStarted.store(true, ordering: .releasing) }

    func setRunID(_ id: Int) { runID.store(id, ordering: .releasing) }

    /// Pauses PCM handoff and timer scheduling without detaching item.audioMix,
    /// avoiding a CoreMedia render-graph rebuild on pause/resume.
    func setSuspended(_ isSuspended: Bool) {
        slot.paused.store(isSuspended, ordering: .releasing)
        suspended.store(isSuspended, ordering: .releasing)
        slot.discardPending()
        if isSuspended {
            playbackStarted.store(false, ordering: .releasing)
            worker.schedule(deadline: .distantFuture)
            workerQueue.async { [weak self] in
                self?.beganWaiting = nil
                self?.unsupportedSent = false
            }
        } else {
            workerQueue.async { [weak self] in
                self?.beganWaiting = nil
                self?.unsupportedSent = false
            }
            worker.schedule(deadline: .now() + .milliseconds(45), repeating: .milliseconds(65), leeway: .milliseconds(10))
        }
    }

    private func analyzePending() {
        guard !suspended.load(ordering: .acquiring) else { return }
        let activeRun = runID.load(ordering: .acquiring)
        if beganWaiting == nil, playbackStarted.load(ordering: .acquiring) { beganWaiting = .now }
        if slot.state.compareExchange(expected: 2, desired: 3, ordering: .acquiringAndReleasing).exchanged {
            let count = slot.count
            let rate = slot.sampleRate
            scratch.withUnsafeMutableBufferPointer { destination in
                destination.baseAddress!.update(from: slot.samples, count: count)
            }
            slot.state.store(0, ordering: .releasing)
            guard !suspended.load(ordering: .acquiring) else { return }
            let frame = scratch.withUnsafeBufferPointer { pointer in
                analyzer.analyze(UnsafeBufferPointer(start: pointer.baseAddress, count: count), sampleRate: rate)
            }
            hadPCM = true
            unsupportedSent = false
            onFrame(frame, activeRun)
        } else if !unsupportedSent && (slot.availability.load(ordering: .acquiring) == 2 ||
                    (!hadPCM && beganWaiting.map { $0.duration(to: .now) > .seconds(3) } == true)) {
            unsupportedSent = true
            onFrame(.unsupported, activeRun)
        }
    }
}

enum PCMAnalysisError: Error { case unavailable }
