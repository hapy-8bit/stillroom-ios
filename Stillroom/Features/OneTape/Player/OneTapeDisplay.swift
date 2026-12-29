import SwiftUI

/// Unified display router pairing classic reflective LCD readouts, reflective-LCD
/// companion characters, and five zero-bitmap obsidian dark-glass instruments.
struct OneTapeDisplay: View {
    let style: OneTapeAppearance.ScreenStyle
    var readout: OneTapePlaybackReadout = .empty
    var lyricsState: OneTapeLyricsState = .idle
    var visualization: AudioVisualizationSignal? = nil
    var quarterTurns: Int = 0
    var lcdMaterial: OneTapeLCDMaterial = .original
    var windingDirection: Int = 0
    var companionInteractionID: Int = 0
    var isPreview: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var resolvedStyle: OneTapeAppearance.ScreenStyle { style.resolvedStyle }
    private var isReflectiveLCD: Bool { resolvedStyle.isReflectiveLCD }
    private var isObsidian: Bool { !isReflectiveLCD }

    var body: some View {
        ZStack {
            surfaceColor
            if resolvedStyle == .lcd {
                OneTapeEmptyLCD(readout: readout, quarterTurns: quarterTurns, material: lcdMaterial)
                OneTapeLCDGlassOverlay()
            } else if resolvedStyle == .lyrics {
                OneTapePixelLyricsLCD(
                    readout: readout,
                    lyricsState: lyricsState,
                    quarterTurns: quarterTurns,
                    material: lcdMaterial,
                    isPreview: isPreview
                )
                OneTapeLCDGlassOverlay()
            } else if resolvedStyle.isCompanion {
                OneTapeCompanionLCD(
                    style: resolvedStyle,
                    readout: readout,
                    visualization: visualization,
                    windingDirection: windingDirection,
                    interactionID: companionInteractionID,
                    material: lcdMaterial,
                    isPreview: isPreview
                )
                OneTapeLCDGlassOverlay()
            } else {
                OneTapeObsidianScreenHost(
                    style: resolvedStyle,
                    readout: readout,
                    visualization: visualization,
                    isPreview: isPreview
                )
                OneTapeObsidianGlassOptics()
            }
        }
        .modifier(OneTapeScreenTurn(
            angle: Double(quarterTurns) * 90,
            tallFraction: abs(quarterTurns % 2) == 1 ? 1 : 0))
        .frame(width: 264.39, height: 165.63)
        .background(surfaceColor)
        .clipShape(RoundedRectangle(cornerRadius: 2.5))
        .accessibilityHidden(true)
        .animation(reduceMotion || scenePhase != .active ? nil
            : .timingCurve(0.25, 0.1, 0.25, 1, duration: 0.32), value: quarterTurns)
    }

    private var surfaceColor: Color {
        if isObsidian {
            return OneTapeObsidianPalette.bezelRim
        }
        return Color(red: lcdMaterial.background.red,
                     green: lcdMaterial.background.green,
                     blue: lcdMaterial.background.blue)
    }
}

/// Hosts the 60fps pure-vector dark-glass screens with automatic idle pause so
/// paused playback consumes zero display-loop CPU.
private struct OneTapeObsidianScreenHost: View {
    let style: OneTapeAppearance.ScreenStyle
    let readout: OneTapePlaybackReadout
    var visualization: AudioVisualizationSignal?
    var isPreview: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var thermalPolicy = OneTapeThermalPolicy.shared
    @State private var audioState = OneTapeObsidianAudioState()
    @State private var settling = false
    @State private var settleTask: Task<Void, Never>?

    private var activelyPlaying: Bool { readout.isPlaying && !readout.isPreparing }
    private var runsTimeline: Bool {
        !reduceMotion && scenePhase == .active && (activelyPlaying || isPreview || settling)
    }

    var body: some View {
        let interval = thermalPolicy.screenFrameInterval(for: style)
        TimelineView(.animation(minimumInterval: interval, paused: !runsTimeline)) { timeline in
            let _ = step(at: timeline.date)
            if style == .name {
                OneTapeEditorialJCardScreen(readout: readout, state: audioState, isPreview: isPreview)
            } else {
                OneTapeObsidianInstrumentScreen(
                    style: style,
                    readout: readout,
                    state: audioState,
                    isPreview: isPreview
                )
            }
        }
        .onAppear {
            if isPreview { audioState.seedPreviewIfEmpty() }
            else if !activelyPlaying { audioState.resetImmediate() }
        }
        .onChange(of: activelyPlaying) { wasPlaying, nowPlaying in
            settleTask?.cancel(); settleTask = nil
            if nowPlaying {
                settling = false
            } else if wasPlaying && !isPreview {
                audioState.markStopped()
                settling = true
                settleTask = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(600))
                    guard !Task.isCancelled else { return }
                    audioState.resetImmediate()
                    settling = false
                }
            }
        }
        .onChange(of: readout.trackID) { _, _ in
            if !activelyPlaying && !isPreview {
                audioState.resetImmediate()
                settling = false
            }
        }
        .onDisappear {
            settleTask?.cancel()
            settleTask = nil
        }
    }

    private func step(at date: Date) {
        if isPreview && reduceMotion {
            audioState.seedPreviewIfEmpty()
            return
        }
        guard !reduceMotion, scenePhase == .active else { return }
        audioState.advance(
            date: date,
            frame: visualization?.frame,
            isPlaying: activelyPlaying,
            isPreview: isPreview
        )
    }
}

/// Physical recessed reflective LCD shading reserved for classic `.lcd`.
private struct OneTapeLCDGlassOverlay: View {
    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.075), location: 0.0),
                    .init(color: .clear, location: 0.075),
                    .init(color: .clear, location: 0.94),
                    .init(color: .white.opacity(0.045), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.055), location: 0.0),
                    .init(color: .clear, location: 0.055),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One presentation pair drives the logical proposal and the rigid rotation.
struct OneTapeScreenTurn: AnimatableModifier {
    var angle: Double
    var tallFraction: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { .init(angle, tallFraction) }
        set { angle = newValue.first; tallFraction = newValue.second }
    }

    func body(content: Content) -> some View {
        let geometry = OneTapeScreenLayoutGeometry(fraction: tallFraction)
        content
            .transaction { $0.animation = nil }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .rotationEffect(.degrees(angle))
    }
}
