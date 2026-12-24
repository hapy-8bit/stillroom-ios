import SwiftUI

/// Unified dark-glass OLED / VFD hardware palette inspired by Teenage Engineering OP-1,
/// Braun Atelier, and Nagra precision audio instruments. Zero bitmap assets required.
enum OneTapeObsidianPalette {
    static let glassCenter = Color(red: 0.074, green: 0.080, blue: 0.078)
    static let glassEdge = Color(red: 0.028, green: 0.032, blue: 0.031)
    static let occlusionFill = Color(red: 0.044, green: 0.049, blue: 0.047)
    static let ivory = Color(red: 0.935, green: 0.942, blue: 0.912)
    static let amber = Color(red: 0.965, green: 0.435, blue: 0.145)
    static let amberCore = Color(red: 0.992, green: 0.680, blue: 0.340)
    static let bezelRim = Color(red: 0.035, green: 0.039, blue: 0.038)
}

/// Shared obsidian glass substrate + subtle recessed sapphire optics overlay.
struct OneTapeObsidianGlassBackdrop: View {
    var energy: Double = 0

    var body: some View {
        ZStack {
            RadialGradient(
                stops: [
                    .init(color: OneTapeObsidianPalette.glassCenter, location: 0.0),
                    .init(color: OneTapeObsidianPalette.glassEdge, location: 1.0)
                ],
                center: UnitPoint(x: 0.50, y: 0.36),
                startRadius: 6,
                endRadius: 210
            )
            if energy > 0.01 {
                RadialGradient(
                    stops: [
                        .init(color: OneTapeObsidianPalette.amber.opacity(min(0.065, energy * 0.065)), location: 0.0),
                        .init(color: .clear, location: 1.0)
                    ],
                    center: UnitPoint(x: 0.50, y: 0.56),
                    startRadius: 4,
                    endRadius: 145
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Recessed sapphire-glass specular bevel, subtle inner lip shadow, and diagonal AR sheen.
struct OneTapeObsidianGlassOptics: View {
    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.42), location: 0.0),
                    .init(color: .clear, location: 0.065),
                    .init(color: .clear, location: 0.94),
                    .init(color: .white.opacity(0.035), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.28), location: 0.0),
                    .init(color: .clear, location: 0.055),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.055), location: 0.0),
                    .init(color: .white.opacity(0.015), location: 0.22),
                    .init(color: .clear, location: 0.44),
                    .init(color: .black.opacity(0.08), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RoundedRectangle(cornerRadius: 2.5)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.14), .white.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.65
                )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Lightweight 60fps acoustic state for the 5 dark-glass vector instruments.
/// Held as a reference outside SwiftUI `@Published` state so only `Canvas` redraws per frame.
/// Live player mode strictly follows measured PCM frames; synthetic showcase runs only in previews.
final class OneTapeObsidianAudioState {
    static let bandCount = 24
    static let ridgeRows = 9
    static let ridgeColumns = 36
    static let waveformCount = 48

    private(set) var phase: Double = 0
    private(set) var rms: Double = 0
    private(set) var peak: Double = 0
    private(set) var vuNeedle: Double = 0
    private(set) var vuPeak: Double = 0
    private(set) var bands = [Double](repeating: 0, count: bandCount)
    private(set) var heldPeaks = [Double](repeating: 0, count: bandCount)
    private(set) var ridges: [[Double]] = Array(
        repeating: [Double](repeating: 0, count: ridgeColumns),
        count: ridgeRows
    )
    private(set) var waveform = [Double](repeating: 0, count: waveformCount)
    private(set) var trail1 = [Double](repeating: 0, count: waveformCount)
    private(set) var trail2 = [Double](repeating: 0, count: waveformCount)
    private(set) var hasSignal = false

    private var vuPeakHold: Double = 0
    private var bandPeakHold = [Double](repeating: 0, count: bandCount)
    private var ridgeAccumulator: Double = 0
    private var trailAccumulator: Double = 0
    private var lastSampleDate: Date?
    private var settleRemaining: Double = 0

    var needsAnimation: Bool { settleRemaining > 0 }

    func resetImmediate() {
        rms = 0
        peak = 0
        vuNeedle = 0
        vuPeak = 0
        vuPeakHold = 0
        bands = [Double](repeating: 0, count: Self.bandCount)
        heldPeaks = [Double](repeating: 0, count: Self.bandCount)
        bandPeakHold = [Double](repeating: 0, count: Self.bandCount)
        ridges = Array(repeating: [Double](repeating: 0, count: Self.ridgeColumns), count: Self.ridgeRows)
        waveform = [Double](repeating: 0, count: Self.waveformCount)
        trail1 = [Double](repeating: 0, count: Self.waveformCount)
        trail2 = [Double](repeating: 0, count: Self.waveformCount)
        hasSignal = false
        settleRemaining = 0
        lastSampleDate = nil
    }

    func markStopped() {
        settleRemaining = 0.55
    }

    func seedPreviewIfEmpty() {
        guard phase == 0, rms == 0 else { return }
        for stepIndex in 0..<26 {
            stepPreview(dt: 1.0 / 30.0, time: Double(stepIndex) / 30.0 + 1.4)
        }
    }

    func advance(date: Date, frame: AudioVisualizationFrame?, isPlaying: Bool, isPreview: Bool) {
        let dt: Double
        if let last = lastSampleDate {
            dt = min(0.05, max(0.001, date.timeIntervalSince(last)))
        } else {
            dt = 1.0 / 60.0
        }
        lastSampleDate = date

        if isPreview {
            stepPreview(dt: dt, time: phase + dt)
            return
        }

        if isPlaying, let frame, frame.status == .active {
            settleRemaining = 0.55
            hasSignal = true
            phase += dt
            let measuredRMS = clampedUnit(Double(frame.rms))
            let measuredPeak = clampedUnit(Double(frame.peak))
            // Perceptual loudness shaping keeps delicate acoustic passages lively
            // while reserving the +1/+3 dB amber zone for genuine musical peaks.
            let targetVU = min(1.0, pow(measuredRMS, 0.58) * 0.88 + measuredPeak * 0.24)
            let targetBands = mapBands(frame.bands)
            let targetWave = mapWaveform(frame.waveform)
            applyEnvelope(
                dt: dt,
                targetRMS: min(1.0, pow(measuredRMS, 0.62) * 1.15),
                targetPeak: measuredPeak,
                targetVU: targetVU,
                targetBands: targetBands,
                targetWave: targetWave,
                pushHistory: true
            )
        } else {
            hasSignal = false
            settleRemaining = max(0, settleRemaining - dt)
            let zeros24 = [Double](repeating: 0, count: Self.bandCount)
            let zeros48 = [Double](repeating: 0, count: Self.waveformCount)
            applyEnvelope(
                dt: dt,
                targetRMS: 0,
                targetPeak: 0,
                targetVU: 0,
                targetBands: zeros24,
                targetWave: zeros48,
                pushHistory: false
            )
            // Gently relax standing mountain ridges back to calm horizon on pause.
            let relax = exp(-dt * 6.5)
            for row in 0..<Self.ridgeRows {
                for col in 0..<Self.ridgeColumns {
                    ridges[row][col] *= relax
                }
            }
        }
    }

    private func stepPreview(dt: Double, time t: Double) {
        phase = t
        hasSignal = true
        let beat = pow(max(0, sin(t * 3.15)), 4.0)
        let groove = 0.5 + 0.5 * sin(t * 1.45)
        let targetVU = min(0.95, 0.30 + beat * 0.54 + groove * 0.14 + 0.05 * sin(t * 9.3))
        var targetBands = [Double](repeating: 0, count: Self.bandCount)
        for idx in 0..<Self.bandCount {
            let u = Double(idx) / Double(Self.bandCount - 1)
            let bass = exp(-u * 4.2) * (0.48 + beat * 0.52)
            let midA = exp(-pow((u - 0.34) / 0.11, 2.0)) * (0.34 + 0.56 * (0.5 + 0.5 * sin(t * 3.2 + Double(idx) * 0.72)))
            let midB = exp(-pow((u - 0.58) / 0.09, 2.0)) * (0.24 + 0.54 * (0.5 + 0.5 * cos(t * 4.1 - Double(idx) * 0.85)))
            let high = exp(-pow((u - 0.80) / 0.13, 2.0)) * (0.16 + 0.38 * (0.5 + 0.5 * sin(t * 5.6 - Double(idx) * 0.9)))
            targetBands[idx] = min(0.98, max(0.05, bass + midA + midB + high))
        }
        var targetWave = [Double](repeating: 0, count: Self.waveformCount)
        for idx in 0..<Self.waveformCount {
            let u = Double(idx) / Double(Self.waveformCount - 1)
            let w1 = sin(u * .pi * 4.0 + t * 5.4) * (0.42 + beat * 0.30)
            let w2 = sin(u * .pi * 9.0 - t * 8.1) * 0.22
            let w3 = sin(u * .pi * 15.0 + t * 11.7) * 0.10
            targetWave[idx] = min(1, max(-1, w1 + w2 + w3))
        }
        applyEnvelope(
            dt: dt,
            targetRMS: targetVU * 0.82,
            targetPeak: min(1, targetVU * 1.06),
            targetVU: targetVU,
            targetBands: targetBands,
            targetWave: targetWave,
            pushHistory: true
        )
    }

    private func applyEnvelope(
        dt: Double,
        targetRMS: Double,
        targetPeak: Double,
        targetVU: Double,
        targetBands: [Double],
        targetWave: [Double],
        pushHistory: Bool
    ) {
        let attack = 1.0 - exp(-dt / 0.038)
        let decay = 1.0 - exp(-dt / 0.22)
        rms += (targetRMS - rms) * (targetRMS > rms ? attack : decay)
        peak += (targetPeak - peak) * (targetPeak > peak ? attack : decay)
        vuNeedle += (targetVU - vuNeedle) * (targetVU > vuNeedle ? attack : decay)

        if vuNeedle >= vuPeak {
            vuPeak = vuNeedle
            vuPeakHold = 0.52
        } else if vuPeakHold > 0 {
            vuPeakHold = max(0, vuPeakHold - dt)
        } else {
            vuPeak = max(vuNeedle, vuPeak - dt * 0.42)
        }

        let barAttack = 1.0 - exp(-dt / 0.032)
        let barDecay = 1.0 - exp(-dt / 0.16)
        for idx in 0..<Self.bandCount {
            let target = targetBands[idx]
            bands[idx] += (target - bands[idx]) * (target > bands[idx] ? barAttack : barDecay)
            if bands[idx] >= heldPeaks[idx] {
                heldPeaks[idx] = bands[idx]
                bandPeakHold[idx] = 0.42
            } else if bandPeakHold[idx] > 0 {
                bandPeakHold[idx] = max(0, bandPeakHold[idx] - dt)
            } else {
                heldPeaks[idx] = max(bands[idx], heldPeaks[idx] - dt * 0.68)
            }
        }

        trailAccumulator += dt
        if trailAccumulator >= 0.042 {
            trailAccumulator = 0
            trail2 = trail1
            trail1 = waveform
        }
        let waveBlend = 1.0 - exp(-dt / 0.026)
        for idx in 0..<Self.waveformCount {
            waveform[idx] += (targetWave[idx] - waveform[idx]) * waveBlend
        }

        if pushHistory {
            ridgeAccumulator += dt
            if ridgeAccumulator >= 0.068 {
                ridgeAccumulator = 0
                let freshRow = buildRidgeRow(from: bands)
                ridges.removeFirst()
                ridges.append(freshRow)
            } else {
                // Keep foreground ridge reactive between scroll steps.
                let liveRow = buildRidgeRow(from: bands)
                let blend = 1.0 - exp(-dt / 0.045)
                let last = Self.ridgeRows - 1
                for col in 0..<Self.ridgeColumns {
                    ridges[last][col] += (liveRow[col] - ridges[last][col]) * blend
                }
            }
        }
    }

    private func buildRidgeRow(from source: [Double]) -> [Double] {
        var raw = [Double](repeating: 0, count: Self.ridgeColumns)
        for col in 0..<Self.ridgeColumns {
            let u = Double(col) / Double(Self.ridgeColumns - 1)
            // Focus expressive multi-band detail in the center 76% while anchoring
            // both horizontal flanks cleanly onto the horizon baseline.
            let mapped = u * Double(Self.bandCount - 1)
            let lo = Int(floor(mapped))
            let hi = min(Self.bandCount - 1, lo + 1)
            let frac = mapped - Double(lo)
            let baseVal = source[lo] * (1.0 - frac) + source[hi] * frac
            // Accentuate local spectral contrast so peaks carve crisp alpine valleys.
            let neighborLo = source[max(0, lo - 2)]
            let neighborHi = source[min(Self.bandCount - 1, hi + 2)]
            let localCrest = max(0, baseVal - (neighborLo + neighborHi) * 0.32)
            let sculpted = min(1.0, baseVal * 0.72 + pow(localCrest, 0.85) * 0.65)
            let window = pow(sin(u * .pi), 1.65)
            raw[col] = min(1.0, sculpted * window)
        }
        // Light 3-tap smoothing preserves sharp Joy Division-style mountain silhouettes.
        var smooth = raw
        for col in 1..<(Self.ridgeColumns - 1) {
            smooth[col] = raw[col - 1] * 0.14 + raw[col] * 0.72 + raw[col + 1] * 0.14
        }
        return smooth
    }

    private func mapBands(_ source: [Float]) -> [Double] {
        guard !source.isEmpty else { return [Double](repeating: 0, count: Self.bandCount) }
        if source.count == Self.bandCount {
            return source.map { min(1.0, pow(clampedUnit(Double($0)), 0.72) * 1.08) }
        }
        return OneTapeScreenDynamics.resample(source, count: Self.bandCount)
            .map { min(1.0, pow(clampedUnit($0), 0.72) * 1.08) }
    }

    private func mapWaveform(_ source: [Float]) -> [Double] {
        guard !source.isEmpty else { return [Double](repeating: 0, count: Self.waveformCount) }
        return (0..<Self.waveformCount).map { idx in
            let pos = Double(idx) / Double(Self.waveformCount - 1) * Double(source.count - 1)
            let lo = Int(floor(pos))
            let hi = min(source.count - 1, lo + 1)
            let frac = pos - Double(lo)
            let a = source[lo].isFinite ? Double(source[lo]) : 0
            let b = source[hi].isFinite ? Double(source[hi]) : 0
            return min(1, max(-1, a * (1 - frac) + b * frac))
        }
    }

    private func clampedUnit(_ value: Double) -> Double {
        value.isFinite ? min(1, max(0, value)) : 0
    }
}
