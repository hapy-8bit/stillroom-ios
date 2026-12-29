import SwiftUI
import UIKit

/// A reference canvas in logical design points. Resource pixels are resolved by
/// the image catalog; the window transform applies to drawing and controls once.
struct OneTapePlayerFace: View {
    let appearance: OneTapeAppearance
    var readout: OneTapePlaybackReadout = .empty
    var lyricsState: OneTapeLyricsState = .idle
    var cassetteReadout: OneTapeCassetteReadout = .empty
    var customPrint: OneTapeResolvedPrint? = nil
    var artwork: UIImage? = nil
    var artworkColor: OneTapeTransportMaterial.RGB? = nil
    var visualization: AudioVisualizationSignal? = nil
    var tiltMonitor: OneTapeTiltMonitor? = nil
    var tapeProgress: Double = 0
    var quarterTurns: Int = 0
    var trackChangeMotionRate: Double? = nil
    var openingPose: OneTapeOpeningPlayerPose? = nil
    var playbackMode: OneTapePlaybackMode = .listLoop
    let glassInteractionEnabled: Bool
    let onGlass: () -> Void
    let onLCD: () -> Void
    let onTransport: (OneTapeTransportAction) -> Void
    let onSetGlassOpen: (Bool) -> Void
    var onBeginWind: (Int) -> Void = { _ in }
    var onEndWind: (Bool) -> Void = { _ in }
    var onPlaybackMode: () -> Void = {}
    var onPlayPressBegan: () -> Void = {}
    var onQuickCustomise: (OneTapeCustomizationTab) -> Void = { _ in }
    var isTapeFlipped: Bool = false
    var customizingTab: OneTapeCustomizationTab? = nil
    var suppressCustomiseZoom: Bool = false
    var showsSplitTopRail: Bool = false
    var isDeckLoadingSwap: Bool = false
    var onSplitEjectTap: (() -> Void)? = nil
    var onSplitCustomiseTap: (() -> Void)? = nil
    var onSplitFlipTap: (() -> Void)? = nil
    var onSplitSettingsTap: (() -> Void)? = nil
    var safeAreaTop: CGFloat = 54
    var form: OneTapePlayerForm = .phone
    var onCustomisePartTap: (OneTapeCustomizationTab) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var windingDirection = 0
    @State private var companionInteractionID = 0
    @State private var pendingCompanionCycleTask: Task<Void, Never>?

    private var canvas: CGSize { form.canvas }
    private var bodyReveal: Double { openingPose?.bodyReveal ?? 1 }
    private var isCustomizing: Bool { customizingTab != nil }
    private var effectiveZoomTab: OneTapeCustomizationTab? { suppressCustomiseZoom ? nil : customizingTab }
    private var isZoomCustomizing: Bool { effectiveZoomTab != nil }

    private var chassisShape: UnevenRoundedRectangle {
        let r = form.cornerRadii
        return UnevenRoundedRectangle(
            topLeadingRadius: r.topLeading,
            bottomLeadingRadius: r.bottomLeading,
            bottomTrailingRadius: r.bottomTrailing,
            topTrailingRadius: r.topTrailing,
            style: .continuous
        )
    }

    private var cameraAnimation: Animation? {
        reduceMotion ? nil : .spring(response: 0.44, dampingFraction: 0.86)
    }

    var body: some View {
        GeometryReader { proxy in
            let scale = max(0.01, min(proxy.size.width / canvas.width,
                                      proxy.size.height / canvas.height))
            let pose = OneTapeCustomiseCameraPose.resolve(
                for: effectiveZoomTab,
                windowSize: proxy.size,
                safeTop: safeAreaTop,
                form: form
            )
            let stageHeight = proxy.size.height * OneTapeCustomiseCameraPose.stageHeightFraction

            ZStack {
                Color.black
                if !form.isDuoFront {
                    OneTapeBodyFinish(appearance: appearance, artworkColor: artworkColor).backdrop
                        .opacity(isZoomCustomizing ? 0 : bodyReveal)
                        .animation(cameraAnimation, value: isZoomCustomizing)
                }

                // Render the floating drop shadow on an independent solid rounded
                // silhouette behind `face` so CoreAnimation never offscreen-blurs
                // the live Metal body + spinning reels + LCD every frame.
                if isZoomCustomizing && effectiveZoomTab == .body {
                    chassisShape
                        .fill(Color.black)
                        .frame(width: canvas.width, height: canvas.height)
                        .shadow(color: .black.opacity(0.65), radius: 24, y: 12)
                        .scaleEffect(scale * pose.scale)
                        .position(
                            x: proxy.size.width / 2 + pose.offsetX,
                            y: proxy.size.height / 2 + pose.offsetY
                        )
                        .allowsHitTesting(false)
                        .animation(cameraAnimation, value: pose)
                }

                face(scale: scale, windowSize: proxy.size)
                    .overlay {
                        if let activeTab = customizingTab {
                            OneTapeCanvasCustomiseHotspots(
                                activeTab: activeTab,
                                reducedMotion: reduceMotion,
                                form: form,
                                onSelectTab: onCustomisePartTap
                            )
                        }
                    }
                    .frame(width: canvas.width, height: canvas.height)
                    .overlay {
                        if isZoomCustomizing {
                            chassisShape
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [.white.opacity(0.14), .white.opacity(0.05), .white.opacity(0.09)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.0 / max(0.5, pose.scale)
                                )
                                .allowsHitTesting(false)
                        }
                    }
                    .scaleEffect(scale * pose.scale)
                    .position(
                        x: proxy.size.width / 2 + pose.offsetX,
                        y: proxy.size.height / 2 + pose.offsetY
                    )
                    .animation(cameraAnimation, value: pose)

                // Seamless studio stage floor mask: smoothly feathers the bottom of
                // zoomed-in close-ups into the pure-black picker tray with zero harsh cuts.
                if isZoomCustomizing {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        if pose.usesBottomFeather {
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: .black.opacity(0.55), location: 0.48),
                                    .init(color: .black, location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: 62)
                        }
                        Color.black
                            .frame(height: max(0, proxy.size.height - stageHeight))
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                    .animation(cameraAnimation, value: isCustomizing)
                }
            }
        }
        .onChange(of: appearance.screenStyle) { _, _ in
            pendingCompanionCycleTask?.cancel()
            pendingCompanionCycleTask = nil
        }
        .onDisappear {
            pendingCompanionCycleTask?.cancel()
            pendingCompanionCycleTask = nil
        }
    }

    private func face(scale: CGFloat, windowSize: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            Group {
                if let tiltMonitor, appearance.needsMotionTilt {
                    OneTapeLiveBodySurface(
                        appearance: appearance,
                        artworkColor: artworkColor,
                        artwork: artwork,
                        tiltMonitor: tiltMonitor,
                        visualization: visualization,
                        isPlaying: readout.isPlaying && !readout.isPreparing,
                        form: form
                    )
                } else {
                    OneTapeBodySurface(appearance: appearance, artworkColor: artworkColor, artwork: artwork, form: form)
                }
            }
            .opacity(bodyReveal)
            .accessibilityHidden(true)

            // Long-pressing exposed chassis bezel jumps straight to Body customisation
            // without ever competing with foreground glass, LCD, or transport keys.
            if glassInteractionEnabled {
                Color.clear
                    .frame(width: canvas.width, height: canvas.height)
                    .contentShape(Rectangle())
                    .onLongPressGesture(minimumDuration: 0.45) {
                        onQuickCustomise(.body)
                    }
                    .accessibilityHidden(true)
            }

            cassette(reelRate: trackChangeMotionRate ?? (windingDirection != 0
                ? Double(windingDirection) * OneTapeTransportRules.windingRate : readout.isPlaying ? 1 : 0))
                .offset(y: isDeckLoadingSwap ? -38 : 0)
                .scaleEffect(isDeckLoadingSwap ? 0.96 : 1.0)
                .opacity(isDeckLoadingSwap ? 0.28 : 1.0)
                .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82), value: isDeckLoadingSwap)
                .modifier(OneTapeOpeningCassetteTransform(pose: openingPose, windowSize: windowSize))
                .frame(width: canvas.width, height: canvas.height)
                .zIndex(1)

            if showsSplitTopRail {
                OneTapeDuoDeckTopRail(
                    positionSeconds: readout.positionSeconds,
                    isPlaying: readout.isPlaying,
                    isDoorOpen: appearance.glassOpen,
                    isLoadingSwap: isDeckLoadingSwap,
                    isCustomizing: isCustomizing,
                    isTapeFlipped: isTapeFlipped,
                    supportsFlip: appearance.tapeStyle.supports3DFlip,
                    isLightChassis: OneTapeBodyFinish(appearance: appearance, artworkColor: artworkColor).isLightChassis,
                    form: form,
                    onEject: { onSplitEjectTap?() },
                    onAccentCustomise: { onSplitCustomiseTap?() },
                    onFlipTape: { onSplitFlipTap?() },
                    onSettings: { onSplitSettingsTap?() }
                )
                .zIndex(2)
            }

            if let lcdFrame = form.lcdFrame {
                Button(action: handleLCDTap) {
                    OneTapeDisplay(style: appearance.screenStyle, readout: readout,
                        lyricsState: lyricsState,
                        visualization: visualization, quarterTurns: quarterTurns,
                        lcdMaterial: OneTapeLCDMaterial(appearance: appearance, artworkColor: artworkColor),
                        windingDirection: windingDirection,
                        companionInteractionID: companionInteractionID)
                        .frame(width: lcdFrame.width, height: lcdFrame.height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                        pendingCompanionCycleTask?.cancel()
                        pendingCompanionCycleTask = nil
                        guard glassInteractionEnabled else { return }
                        onQuickCustomise(.screen)
                    }
                )
                .offset(x: lcdFrame.minX, y: lcdFrame.minY)
                .opacity(bodyReveal)
                .accessibilityIdentifier("tape.lcd")
                .accessibilityLabel(readout.hasTrack
                    ? "\(readout.title)，\(readout.artist)，第 \(readout.trackIndex + 1) 首，共 \(readout.trackCount) 首"
                    : "当前播放，还没有磁带")
                .accessibilityValue(readout.hasTrack
                    ? "\(appearance.screenStyle.resolvedStyle.rawValue)；\(screenAccessibilityState)；\(readout.positionLabel)；\(MediaTime.label(readout.durationSeconds))；\(readout.screenRemainingLabel)；\(readout.screenSideLabel)"
                    : appearance.screenStyle.resolvedStyle.rawValue)
                .accessibilityHint(lcdAccessibilityHint)
            }

            key(quarterTurns == -1 ? .next : .previous,
                y: form.transportCentersY[0], scale: scale)
                .opacity(bodyReveal)
            key(.play, y: form.transportCentersY[1], scale: scale)
                .opacity(bodyReveal)
            key(quarterTurns == -1 ? .previous : .next,
                y: form.transportCentersY[2], scale: scale)
                .opacity(bodyReveal)

            OneTapePlaybackModeKey(
                mode: playbackMode,
                appearance: appearance,
                artworkColor: artworkColor,
                hitDiameter: max(OneTapePlaybackModeKey.visualDiameter, 44 / max(0.01, scale)),
                quarterTurns: quarterTurns,
                action: onPlaybackMode
            )
            .position(form.modeKeyCenter)
            .opacity(bodyReveal)
        }
    }

    private var lcdAccessibilityHint: String {
        guard readout.hasTrack else { return "查看播放器外观" }
        let style = appearance.screenStyle.resolvedStyle
        if style == .meters { return "轻点切换屏幕样式；电平仅在可读取音频信号时显示" }
        if style.isCompanion { return "轻点切换屏幕样式；连续轻点两下与角色互动" }
        return "轻点切换屏幕样式"
    }

    /// Distinguishes single-tap screen switching from double-tap companion greeting
    /// only while a companion character is active, keeping zero tap latency on all
    /// readout and obsidian instrument screens.
    private func handleLCDTap() {
        guard appearance.screenStyle.resolvedStyle.isCompanion, readout.hasTrack else {
            pendingCompanionCycleTask?.cancel()
            pendingCompanionCycleTask = nil
            onLCD()
            return
        }
        if let pending = pendingCompanionCycleTask {
            pending.cancel()
            pendingCompanionCycleTask = nil
            companionInteractionID &+= 1
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.72)
            return
        }
        pendingCompanionCycleTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(230))
            guard !Task.isCancelled else { return }
            pendingCompanionCycleTask = nil
            onLCD()
        }
    }

    private var screenAccessibilityState: String {
        switch readout.screenState {
        case .empty: "暂无歌曲"
        case .loading: "正在加载"
        case .playing: "播放中"
        case .paused: "已暂停"
        }
    }

    private func cassette(reelRate: Double) -> some View {
        ZStack(alignment: .topLeading) {
            OneTapeCassette3DFlip(
                isFlipped: isTapeFlipped,
                isDarkShell: appearance.tapeStyle.usesLightInk,
                reducedMotion: reduceMotion
            ) {
                cassetteSideControl(side: .a, reelRate: reelRate)
            } back: {
                cassetteSideControl(side: .b, reelRate: reelRate)
            }
            .frame(width: form.pocketFrame.width, height: form.pocketFrame.height)
            .offset(x: form.pocketFrame.minX, y: form.pocketFrame.minY)
        }
        .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
    }

    private func cassetteSideControl(side: OneTapeCassetteSide, reelRate: Double) -> some View {
        OneTapeGlassControl(
            isOpen: appearance.glassOpen,
            summary: "\(appearance.tapeStyle.customizationTitle)，\(side == .a ? "A 面" : "B 面")，\(printAccessibilitySummary)"
                + (appearance.tapeStyle.isSculpted ? "，\(cassetteReadout.accessibilitySummary)" : ""),
            isEnabled: glassInteractionEnabled,
            onTap: onGlass,
            onSetOpen: onSetGlassOpen
        ) { progress, isTransitioning in
            OneTapeGlassCover(appearance: appearance, cassetteReadout: cassetteReadout, customPrint: customPrint,
                tiltMonitor: tiltMonitor, progress: progress, isTransitioning: isTransitioning,
                reelRate: reelRate, tapeProgress: tapeProgress, side: side)
        }
        .frame(width: 353.91, height: 553.8)
    }

    private func key(_ action: OneTapeTransportAction, y: CGFloat, scale: CGFloat) -> some View {
        let label: String
        let identifier: String
        switch action {
        case .previous:
            label = "上一首"
            identifier = "tape.previous"
        case .play:
            label = playKeyEngaged ? "暂停" : "播放"
            identifier = "tape.play"
        case .next:
            label = "下一首"
            identifier = "tape.next"
        }
        return OneTapeTransportKey(
            supportsHold: action != .play,
            hitDiameter: OneTapeTransportGeometry.hitDiameter(scale: scale),
            action: { onTransport(action) },
            onPressBegan: {
                if action == .play, !playKeyEngaged { onPlayPressBegan() }
            },
            onHoldBegan: {
                if readout.hasTrack {
                    windingDirection = action == .previous ? -1 : 1
                    onBeginWind(windingDirection)
                }
            },
            onHoldEnded: { windingDirection = 0; onEndWind($0) },
            appearance: appearance,
            artworkColor: artworkColor,
            transportAction: action,
            isPlayKey: action == .play,
            illuminated: action == .play && playKeyEngaged,
            quarterTurns: quarterTurns
        )
        .position(x: form.transportCenterX, y: y)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
        .accessibilityValue(action == .play ? playKeyAccessibilityValue : "")
    }

    // During a short mechanical change the engine is deliberately paused. The
    // key still means cancel/pause; media labels continue to show real time.
    private var playKeyEngaged: Bool {
        readout.isPlaying || readout.isPreparing || trackChangeMotionRate != nil
    }

    private var playKeyAccessibilityValue: String {
        if let rate = trackChangeMotionRate { return rate == 0 ? "亮起；切歌停顿" : "亮起；切歌快转" }
        return playKeyEngaged ? "亮起" : "未亮起"
    }

    private var printAccessibilitySummary: String {
        let foilNote = appearance.tapeFoilStyle == .holo ? "，全息镭射箔" : ""
        if appearance.trackListEnabled {
            return "曲目表印花\(foilNote)"
        }
        if appearance.customDrawingID != nil {
            return "自定义画作\(foilNote)"
        }
        if appearance.customArtworkID != nil {
            return "自定义照片印花\(foilNote)"
        }
        return "\(appearance.isBrandPrintVisible ? "One Cassette 印字" : "无品牌印字")，\(appearance.doodleStyle.customizationTitle)\(foilNote)"
    }
}

/// The source still's 376.33×576 logical canvas includes 11-point backdrop
/// padding. The rounded boundary aligns with the sliding glass and keeps its
/// narrow photographed rim, while allowing the body color to show outside it.
struct OneTapeCassettePocketMask: Shape {
    // The fixed module frame is shared by the tape crop and body-finish cutout.
    // Its size is in player design points, independent of tape or screen style.
    static let openingFrame = CGRect(x: 19.55, y: 68.3, width: 353.91, height: 553.8)

    // Visible plastic bounds in the cassette's 376.33×576 logical canvas.
    // Calibrate every shell to the classic shell, not its photograph's padding;
    // the surrounding pocket and its separation from the body stay fixed.
    static let shellFrame = OneTapeCassetteStandard.portraitShellFrame

    func path(in rect: CGRect) -> Path {
        let xScale = rect.width / 376.33
        let yScale = rect.height / 576
        let pocket = CGRect(x: rect.minX + (Self.openingFrame.minX - 8.33) * xScale,
                            y: rect.minY + (Self.openingFrame.minY - 57.33) * yScale,
                            width: Self.openingFrame.width * xScale,
                            height: Self.openingFrame.height * yScale)
        return Path(roundedRect: pocket,
                    cornerSize: CGSize(width: 19.12 * xScale, height: 19.12 * yScale))
    }
}
