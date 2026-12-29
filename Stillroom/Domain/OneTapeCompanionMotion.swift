import Foundation

/// High-level expressive state derived from authoritative playback, winding,
/// measured PCM audio energy, and user double-tap interactions.
enum OneTapeCompanionMood: Equatable, Sendable {
    case waiting
    case listening
    case grooving
    case winding(Int)
    case dozing
    case reacting
}

/// Pure, deterministic spring-damper and beat-onset state machine shared by all
/// reflective-LCD companions (`.listener` glasses girl and `.cat` pixel black cat).
/// Kept free of UI frameworks so timing, beat detection, blinking, and doze rules
/// remain unit-testable and isolated from SwiftUI redraws.
struct OneTapeCompanionMotionState: Equatable, Sendable {
    static let dozeDelaySeconds: Double = 12.0
    static let reactionDurationSeconds: Double = 2.0
    static let blinkDurationSeconds: Double = 0.14

    private(set) var phase: Double = 0
    private(set) var energy: Double = 0
    private(set) var bassEnergy: Double = 0
    private(set) var midEnergy: Double = 0
    private(set) var kickImpulse: Double = 0
    private(set) var beatSpring: Double = 0
    private(set) var beatVelocity: Double = 0
    private(set) var awakeWeight: Double = 0
    private(set) var reactionRemaining: Double = 0
    private(set) var idleSeconds: Double = 0
    private(set) var blinkRemaining: Double = 0
    private(set) var windingDirection: Int = 0
    private(set) var isActivelyPlaying: Bool = false

    private var bassBaseline: Double = 0.12
    private var kickCooldown: Double = 0
    private var nextBlinkCountdown: Double = 2.6
    private var blinkCycleIndex: Int = 0
    private var previewBeatIndex: Int = -1

    var mood: OneTapeCompanionMood {
        if reactionRemaining > 0 { return .reacting }
        if windingDirection != 0 { return .winding(windingDirection) }
        if isActivelyPlaying {
            return energy >= 0.34 ? .grooving : .listening
        }
        return idleSeconds >= Self.dozeDelaySeconds ? .dozing : .waiting
    }

    /// Vertical rhythmic head/body offset in logical points.
    var nodOffsetPoints: Double {
        if reactionRemaining > 0 {
            let p = reactionRemaining / Self.reactionDurationSeconds
            let bounce = sin(p * .pi * 2.0) * p * 2.2
            return beatSpring * 2.4 - bounce * 0.5
        }
        if windingDirection != 0 { return 0 }
        if isActivelyPlaying {
            return max(-4.5, min(4.5, beatSpring * 3.2))
        }
        return sin(phase * 1.15) * (mood == .dozing ? 0.9 : 0.45)
    }

    /// Subtle body sway rotation in radians.
    var swayAngleRadians: Double {
        if windingDirection != 0 {
            return Double(windingDirection > 0 ? 1 : -1) * 0.036
        }
        if isActivelyPlaying {
            let baseSway = sin(phase * 2.15) * (0.012 + energy * 0.014)
            return max(-0.045, min(0.045, baseSway + beatSpring * 0.012))
        }
        return mood == .dozing ? sin(phase * 0.85) * 0.012 : 0
    }

    /// Gentle breathing scale factor around 1.0.
    var breatheScale: Double {
        if isActivelyPlaying {
            return 1.032 + min(0.014, kickImpulse * 0.010)
        }
        return 1.032 + sin(phase * 1.1) * 0.003
    }

    /// Soft peach-orange editorial blush opacity during double-tap reactions.
    var blushOpacity: Double {
        guard reactionRemaining > 0 else { return 0 }
        let progress = reactionRemaining / Self.reactionDurationSeconds
        return sin(progress * .pi) * 0.54
    }

    /// Normalized reaction progress from `0` (start) to `1` (finished).
    var reactionProgress: Double {
        guard reactionRemaining > 0 else { return 0 }
        return 1.0 - (reactionRemaining / Self.reactionDurationSeconds)
    }

    mutating func triggerInteraction() {
        reactionRemaining = Self.reactionDurationSeconds
        idleSeconds = 0
        blinkRemaining = 0
        beatVelocity += 3.6
    }

    mutating func resetForTrackChange(isPlaying: Bool) {
        idleSeconds = 0
        kickImpulse = 0
        kickCooldown = 0
        bassBaseline = 0.12
        beatSpring = 0
        beatVelocity = 0
        isActivelyPlaying = isPlaying
        awakeWeight = isPlaying ? 0 : 1
    }

    mutating func snapStatic(isPlaying: Bool) {
        isActivelyPlaying = isPlaying
        windingDirection = 0
        reactionRemaining = 0
        blinkRemaining = 0
        kickImpulse = 0
        beatSpring = 0
        beatVelocity = 0
        energy = isPlaying ? 0.35 : 0
        awakeWeight = isPlaying ? 0 : 1
    }

    mutating func advance(
        dt rawDT: Double,
        isPlaying: Bool,
        isPreparing: Bool,
        windingDirection: Int,
        frame: AudioVisualizationFrame?,
        isPreview: Bool
    ) {
        let dt = min(0.05, max(0.001, rawDT.isFinite ? rawDT : 0.016))
        phase += dt
        let activePlayback = (isPlaying && !isPreparing) || isPreview
        self.isActivelyPlaying = activePlayback
        self.windingDirection = isPreview ? 0 : windingDirection

        if reactionRemaining > 0 {
            reactionRemaining = max(0, reactionRemaining - dt)
        }
        if kickCooldown > 0 {
            kickCooldown = max(0, kickCooldown - dt)
        }

        if activePlayback || self.windingDirection != 0 {
            idleSeconds = 0
            blinkRemaining = 0
        } else {
            idleSeconds += dt
            stepWaitingBlink(dt: dt)
        }

        stepAudioAndSpring(dt: dt, activePlayback: activePlayback, frame: frame, isPreview: isPreview)
        stepAwakeBlend(dt: dt, activePlayback: activePlayback)
    }

    private mutating func stepWaitingBlink(dt: Double) {
        if idleSeconds >= Self.dozeDelaySeconds || reactionRemaining > 0 {
            blinkRemaining = 0
            return
        }
        if blinkRemaining > 0 {
            blinkRemaining = max(0, blinkRemaining - dt)
            return
        }
        nextBlinkCountdown -= dt
        if nextBlinkCountdown <= 0 {
            blinkRemaining = Self.blinkDurationSeconds
            // Deterministic varied intervals (2.4s .. 4.3s) without RNG jitter.
            let intervals = [2.8, 3.6, 2.4, 4.3, 3.1]
            blinkCycleIndex = (blinkCycleIndex + 1) % intervals.count
            nextBlinkCountdown = intervals[blinkCycleIndex]
        }
    }

    private mutating func stepAudioAndSpring(
        dt: Double,
        activePlayback: Bool,
        frame: AudioVisualizationFrame?,
        isPreview: Bool
    ) {
        var targetEnergy = 0.0
        var targetMid = 0.0

        if activePlayback && windingDirection == 0 {
            if let frame, frame.status == .active, !isPreview {
                let lowCount = min(4, frame.bands.count)
                let bass = lowCount > 0
                    ? Double(frame.bands.prefix(lowCount).reduce(0, +)) / Double(lowCount)
                    : Double(frame.rms)
                let midSlice = frame.bands.count >= 12 ? frame.bands[4..<12] : frame.bands[...]
                let mid = midSlice.isEmpty ? Double(frame.rms)
                    : Double(midSlice.reduce(0, +)) / Double(midSlice.count)

                bassEnergy = max(0, min(1, bass))
                targetMid = max(0, min(1, mid))

                // Real kick onset detector: compare instantaneous sub-bass against adaptive envelope.
                let delta = bassEnergy - bassBaseline
                let baselineRate = bassEnergy > bassBaseline ? 3.2 : 1.4
                bassBaseline += (bassEnergy - bassBaseline) * min(1, dt * baselineRate)

                if delta > 0.085 && bassEnergy > 0.18 && kickCooldown <= 0 {
                    let strength = min(1.0, max(0.35, delta * 3.8 + Double(frame.peak) * 0.25))
                    kickImpulse = max(kickImpulse, strength)
                    beatVelocity += strength * 7.6
                    kickCooldown = 0.19
                }
                targetEnergy = min(1.0, Double(frame.rms) * 1.15 + kickImpulse * 0.35)
            } else if isPreview {
                // Gentle 110 BPM showcase cadence exclusively in customization previews.
                let beatPos = phase * (110.0 / 60.0)
                let idx = Int(floor(beatPos))
                if idx != previewBeatIndex {
                    previewBeatIndex = idx
                    let strength = (idx % 2 == 0) ? 0.85 : 0.52
                    kickImpulse = strength
                    beatVelocity += strength * 6.8
                }
                targetEnergy = 0.42 + kickImpulse * 0.32
                targetMid = 0.35
            } else {
                // Fallback for remote/codec streams without PCM tap: calm breathing without fake spikes.
                targetEnergy = 0.24 + 0.06 * sin(phase * 1.8)
                targetMid = 0.20
                beatSpring += (sin(phase * 1.9) * 0.22 - beatSpring) * min(1, dt * 6)
                beatVelocity *= 0.85
            }

            kickImpulse *= exp(-dt * 8.8)
            if isPreview || frame?.status == .active {
                let accel = -96.0 * beatSpring - 13.5 * beatVelocity
                beatVelocity += accel * dt
                beatSpring += beatVelocity * dt
                beatSpring = max(-1.2, min(1.2, beatSpring))
            }
        } else {
            kickImpulse *= exp(-dt * 10.0)
            beatSpring += (0 - beatSpring) * min(1, dt * 8.0)
            beatVelocity *= 0.82
            targetEnergy = windingDirection != 0 ? 0.55 : 0.0
            targetMid = 0.0
        }

        let rate = targetEnergy > energy ? 14.0 : 5.0
        energy += (targetEnergy - energy) * min(1, dt * rate)
        midEnergy += (targetMid - midEnergy) * min(1, dt * 8.0)
    }

    private mutating func stepAwakeBlend(dt: Double, activePlayback: Bool) {
        let targetAwake: Double
        if reactionRemaining > 0 {
            // While playing, briefly open eyes to greet the user with a blush;
            // while paused, do a quick happy blink then stay warmly awake.
            targetAwake = activePlayback
                ? (reactionRemaining > 0.35 ? 1.0 : 0.0)
                : (reactionRemaining > 1.60 ? 0.0 : 1.0)
        } else if activePlayback || windingDirection != 0 || idleSeconds >= Self.dozeDelaySeconds {
            targetAwake = 0.0
        } else {
            targetAwake = blinkRemaining > 0 ? 0.0 : 1.0
        }
        let blendSpeed = blinkRemaining > 0 ? 36.0 : 12.0
        awakeWeight += (targetAwake - awakeWeight) * min(1, dt * blendSpeed)
    }
}
