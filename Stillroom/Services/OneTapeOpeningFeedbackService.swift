import AudioToolbox
import AVFoundation
import Foundation
import UIKit

@MainActor
protocol OneTapeOpeningFeedbackProviding: AnyObject {
    func prepare() throws
    func tickPerforation()
    func snapStrip()
    func latch()
    func stop()
}

/// Tactile opening & splash feedback using real CC0 mechanical cassette latch audio.
/// Uses `AVAudioPlayer` as the primary voice and never eagerly registers `SystemSoundID`
/// clients (which can trigger CoreAudio/AudioToolbox `CA_UISoundClientBase` deadlocks
/// when audio devices idle or switch in Simulator). Never alters `AVAudioSession`.
@MainActor
final class OneTapeOpeningFeedbackService: OneTapeOpeningFeedbackProviding {
    private var snapSound: SystemSoundID = 0
    private var latchSound: SystemSoundID = 0
    private var splashLatchPlayer: AVAudioPlayer?
    private var snapPlayer: AVAudioPlayer?
    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let snapHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let latchHaptic = UIImpactFeedbackGenerator(style: .rigid)

    func prepare() throws {
        lightHaptic.prepare()
        snapHaptic.prepare()
        latchHaptic.prepare()
        if splashLatchPlayer == nil {
            splashLatchPlayer = try makePreparedResourcePlayer(named: "OneTapeSplashLatch", volume: 0.80)
                ?? makePreparedResourcePlayer(named: "OneTapePlayLatch", volume: 0.72)
        }
        if snapPlayer == nil {
            snapPlayer = try makePreparedResourcePlayer(named: "OneTapePauseRelease", volume: 0.70)
        }
        guard splashLatchPlayer != nil else {
            throw OneTapeTransportSoundError.missingResource
        }
    }

    func tickPerforation() {
        lightHaptic.impactOccurred(intensity: 0.55)
        lightHaptic.prepare()
    }

    func snapStrip() {
        snapHaptic.impactOccurred(intensity: 0.85)
        if !AVAudioSession.sharedInstance().isOtherAudioPlaying {
            if let player = snapPlayer {
                player.currentTime = 0
                if player.play() { return }
            }
        }
        playSystemFallbackIfSupported(named: "OneTapePauseRelease", slot: &snapSound)
    }

    func latch() {
        latchHaptic.impactOccurred(intensity: 0.82)
        if !AVAudioSession.sharedInstance().isOtherAudioPlaying {
            if splashLatchPlayer == nil {
                splashLatchPlayer = (try? makePreparedResourcePlayer(named: "OneTapeSplashLatch", volume: 0.80))
                    ?? (try? makePreparedResourcePlayer(named: "OneTapePlayLatch", volume: 0.72))
            }
            if let player = splashLatchPlayer {
                player.currentTime = 0
                if player.play() { return }
            }
        }
        playSystemFallbackIfSupported(named: "OneTapeSplashLatch", slot: &latchSound)
    }

    func stop() {
        splashLatchPlayer?.stop()
        splashLatchPlayer = nil
        snapPlayer?.stop()
        snapPlayer = nil
        disposeSystemSounds()
    }

    private func playSystemFallbackIfSupported(named resource: String, slot: inout SystemSoundID) {
        #if !targetEnvironment(simulator)
        if slot == 0 {
            slot = (try? loadSystemSound(named: resource)) ?? 0
        }
        if slot != 0 { AudioServicesPlaySystemSound(slot) }
        #endif
    }

    private func makePreparedResourcePlayer(named resource: String, volume: Float) throws -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "wav") else {
            return nil
        }
        let data = try Data(contentsOf: url)
        let player = try AVAudioPlayer(data: data, fileTypeHint: AVFileType.wav.rawValue)
        player.numberOfLoops = 0
        player.volume = volume
        player.prepareToPlay()
        return player
    }

    #if !targetEnvironment(simulator)
    private func loadSystemSound(named resource: String) throws -> SystemSoundID {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "wav") else {
            throw OneTapeTransportSoundError.missingResource
        }
        var soundID: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &soundID) == kAudioServicesNoError else {
            throw OneTapeTransportSoundError.cannotStart
        }
        return soundID
    }
    #endif

    private func disposeSystemSounds() {
        if snapSound != 0 && snapSound != latchSound {
            AudioServicesDisposeSystemSoundID(snapSound)
        }
        snapSound = 0
        if latchSound != 0 {
            AudioServicesDisposeSystemSoundID(latchSound)
            latchSound = 0
        }
    }

    deinit {
        let snap = snapSound
        let latch = latchSound
        if snap != 0 && snap != latch { AudioServicesDisposeSystemSoundID(snap) }
        if latch != 0 { AudioServicesDisposeSystemSoundID(latch) }
    }
}
