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
/// Never modifies AVAudioSession category, mode, or options, and falls back to quiet
/// system sound if another app is already playing audio so cold launch never interrupts music.
@MainActor
final class OneTapeOpeningFeedbackService: OneTapeOpeningFeedbackProviding {
    private var tickSound: SystemSoundID = 0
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
        if latchSound == 0 {
            if let splash = try? loadSystemSound(named: "OneTapeSplashLatch") {
                latchSound = splash
            } else {
                latchSound = try loadSystemSound(named: "OneTapePlayLatch")
            }
        }
        if snapSound == 0 {
            snapSound = (try? loadSystemSound(named: "OneTapePauseRelease")) ?? latchSound
        }
        if tickSound == 0 {
            tickSound = (try? loadSystemSound(named: "OneTapeTrackStep")) ?? 0
        }
        if splashLatchPlayer == nil {
            splashLatchPlayer = (try? makePreparedResourcePlayer(named: "OneTapeSplashLatch", volume: 0.80))
                ?? (try? makePreparedResourcePlayer(named: "OneTapePlayLatch", volume: 0.72))
        }
        if snapPlayer == nil {
            snapPlayer = try? makePreparedResourcePlayer(named: "OneTapePauseRelease", volume: 0.70)
        }
    }

    func tickPerforation() {
        lightHaptic.impactOccurred(intensity: 0.55)
        lightHaptic.prepare()
    }

    func snapStrip() {
        snapHaptic.impactOccurred(intensity: 0.85)
        if !AVAudioSession.sharedInstance().isOtherAudioPlaying, let player = snapPlayer {
            player.currentTime = 0
            if player.play() { return }
        }
        if snapSound != 0 { AudioServicesPlaySystemSound(snapSound) }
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
        if latchSound != 0 { AudioServicesPlaySystemSound(latchSound) }
    }

    func stop() {
        splashLatchPlayer?.stop()
        splashLatchPlayer = nil
        snapPlayer?.stop()
        snapPlayer = nil
        if tickSound != 0 {
            AudioServicesDisposeSystemSoundID(tickSound)
            tickSound = 0
        }
        if snapSound != 0 && snapSound != latchSound {
            AudioServicesDisposeSystemSoundID(snapSound)
        }
        snapSound = 0
        if latchSound != 0 {
            AudioServicesDisposeSystemSoundID(latchSound)
            latchSound = 0
        }
    }

    private func makePreparedResourcePlayer(named resource: String, volume: Float) throws -> AVAudioPlayer {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "wav") else {
            throw OneTapeTransportSoundError.missingResource
        }
        let data = try Data(contentsOf: url)
        let player = try AVAudioPlayer(data: data, fileTypeHint: AVFileType.wav.rawValue)
        player.numberOfLoops = 0
        player.volume = volume
        player.prepareToPlay()
        return player
    }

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

    deinit {
        let tick = tickSound
        let snap = snapSound
        let latch = latchSound
        if tick != 0 { AudioServicesDisposeSystemSoundID(tick) }
        if snap != 0 && snap != latch { AudioServicesDisposeSystemSoundID(snap) }
        if latch != 0 { AudioServicesDisposeSystemSoundID(latch) }
    }
}
