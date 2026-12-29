import SwiftUI

/// Unfolded iPhone Duo flagship cassette deck (`951×669` wide, `669×951` upright,
/// and hinge-aware half-open book/flex posture). Shares the exact same authoritative
/// playback readout, glass cover, reel motion, 3D B-side flip, and LCD screen engine
/// as the portrait Walkman player.
struct OneTapeDuoOpenPlayerView: View {
    let appearance: OneTapeAppearance
    let windowShape: OneTapeDuoWindowShape
    var readout: OneTapePlaybackReadout = .empty
    var lyricsState: OneTapeLyricsState = .idle
    var cassetteReadout: OneTapeCassetteReadout = .empty
    var customPrint: OneTapeResolvedPrint? = nil
    var artworkColor: OneTapeTransportMaterial.RGB? = nil
    var visualization: AudioVisualizationSignal? = nil
    var tiltMonitor: OneTapeTiltMonitor? = nil
    var tapeProgress: Double = 0
    var trackChangeMotionRate: Double? = nil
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
    var onCustomisePartTap: (OneTapeCustomizationTab) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var windingDirection = 0
    @State private var companionInteractionID = 0
    @State private var pendingCompanionCycleTask: Task<Void, Never>?

    private var isCustomizing: Bool { customizingTab != nil }
    private var upright: Bool { windowShape.isDuoUpright }
    private var isBook: Bool { windowShape.isDuoBook }

    private var reelRate: Double {
        trackChangeMotionRate ?? (windingDirection != 0
            ? Double(windingDirection) * OneTapeTransportRules.windingRate
            : readout.isPlaying ? 1 : 0)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let stageHeight = isCustomizing
                ? size.height * OneTapeCustomiseCameraPose.stageHeightFraction
                : size.height
            let bottomClearance: CGFloat = isCustomizing ? 12 : 84

            ZStack {
                OneTapeDuoCircuitBoardView(
                    boardColor: appearance.duoBoardColor,
                    upright: upright,
                    isBook: isBook,
                    blurred: appearance.duoBoardBlur,
                    lightsEnabled: appearance.duoBoardLights,
                    isPlaying: readout.isPlaying && !readout.isPreparing,
                    visualization: visualization
                )
                .ignoresSafeArea()

                if isCustomizing {
                    // Dim lower PCB cleanly into the black customizer tray
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.65), .black],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 54)
                        Color.black
                            .frame(height: max(0, size.height - stageHeight))
                    }
                    .allowsHitTesting(false)
                }

                // Active posture layout within the available stage
                Group {
                    if upright {
                        uprightLayout(width: size.width, height: stageHeight, bottomClearance: bottomClearance)
                    } else if isBook && !isCustomizing {
                        wideBookLayout(width: size.width, height: stageHeight, bottomClearance: bottomClearance)
                    } else {
                        wideFlatLayout(width: size.width, height: stageHeight, bottomClearance: bottomClearance)
                    }
                }
                .frame(width: size.width, height: stageHeight, alignment: .top)
                .frame(maxHeight: .infinity, alignment: .top)
                .animation(reduceMotion ? nil : .spring(response: 0.40, dampingFraction: 0.86), value: isCustomizing)
                .animation(reduceMotion ? nil : .spring(response: 0.40, dampingFraction: 0.86), value: isBook)
                .animation(reduceMotion ? nil : .spring(response: 0.40, dampingFraction: 0.86), value: upright)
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
        .accessibilityIdentifier("duoOpen.player")
    }

    // MARK: - Wide Flat Layout (`951 × 669`)

    private func wideFlatLayout(width: CGFloat, height: CGFloat, bottomClearance: CGFloat) -> some View {
        let usableH = max(220, height - bottomClearance - 36)
        let deckScale = isCustomizing
            ? min((width - 80) / 553.8, (usableH - 24) / 353.91, 0.94)
            : min((width - 140) / 553.8, (usableH * 0.64) / 353.91, 0.99)

        return VStack(spacing: isCustomizing ? 12 : 20) {
            Spacer(minLength: isCustomizing ? 22 : 34)

            horizontalDeckBay(scale: deckScale)

            if !isCustomizing {
                HStack(alignment: .center, spacing: 24) {
                    lcdModule(width: 236, height: 148)
                    OneTapeDuoOpenPlayControls(
                        appearance: appearance,
                        readout: readout,
                        artworkColor: artworkColor,
                        playbackMode: playbackMode,
                        trackChangeMotionRate: trackChangeMotionRate,
                        onTransport: onTransport,
                        onBeginWind: { dir in windingDirection = dir; onBeginWind(dir) },
                        onEndWind: { resume in windingDirection = 0; onEndWind(resume) },
                        onPlaybackMode: onPlaybackMode,
                        onPlayPressBegan: onPlayPressBegan,
                        onToggleGlass: { onSetGlassOpen(!appearance.glassOpen) }
                    )
                }
            } else if customizingTab == .screen {
                lcdModule(width: 256, height: 160)
            }

            Spacer(minLength: bottomClearance)
        }
        .frame(width: width, height: height)
    }

    // MARK: - Wide Book Posture (`951 × 669`, vertical crease at center)

    private func wideBookLayout(width: CGFloat, height: CGFloat, bottomClearance: CGFloat) -> some View {
        let gutter: CGFloat = 28
        let halfW = max(180, (width - gutter) / 2)
        let deckScale = min((halfW - 36) / 553.8, (height - bottomClearance - 60) / 353.91, 0.78)
        let lcdW = min(halfW - 44, 304)
        let lcdH = lcdW * (165.63 / 264.39)

        return HStack(spacing: gutter) {
            VStack {
                Spacer(minLength: 24)
                horizontalDeckBay(scale: deckScale)
                Spacer(minLength: bottomClearance)
            }
            .frame(width: halfW, height: height)

            VStack(spacing: 24) {
                Spacer(minLength: 24)
                lcdModule(width: lcdW, height: lcdH)
                OneTapeDuoOpenPlayControls(
                    appearance: appearance,
                    readout: readout,
                    artworkColor: artworkColor,
                    playbackMode: playbackMode,
                    trackChangeMotionRate: trackChangeMotionRate,
                    onTransport: onTransport,
                    onBeginWind: { dir in windingDirection = dir; onBeginWind(dir) },
                    onEndWind: { resume in windingDirection = 0; onEndWind(resume) },
                    onPlaybackMode: onPlaybackMode,
                    onPlayPressBegan: onPlayPressBegan,
                    onToggleGlass: { onSetGlassOpen(!appearance.glassOpen) }
                )
                Spacer(minLength: bottomClearance)
            }
            .frame(width: halfW, height: height)
        }
        .frame(width: width, height: height)
    }

    // MARK: - Upright / Flex Laptop Posture (`669 × 951`, crease at y = H/2)

    private func uprightLayout(width: CGFloat, height: CGFloat, bottomClearance: CGFloat) -> some View {
        let creaseY = isCustomizing ? height : height * 0.5
        let upperH = max(200, creaseY - 14)
        let deckScale = min((width - 68) / 553.8, (upperH - 42) / 353.91, 0.98)

        return VStack(spacing: 0) {
            // Upper half above fold crease: cassette deck bay
            VStack {
                Spacer(minLength: 20)
                horizontalDeckBay(scale: deckScale)
                Spacer(minLength: 16)
            }
            .frame(width: width, height: upperH)

            if !isCustomizing {
                Spacer(minLength: 28) // Clean fold-crease avoidance band

                // Lower half below fold crease (`duoOpen.lowerBoard` control deck)
                VStack(spacing: 26) {
                    Spacer(minLength: 8)
                    lcdModule(width: min(width - 96, 326), height: min(width - 96, 326) * (165.63 / 264.39))
                    OneTapeDuoOpenPlayControls(
                        appearance: appearance,
                        readout: readout,
                        artworkColor: artworkColor,
                        playbackMode: playbackMode,
                        trackChangeMotionRate: trackChangeMotionRate,
                        onTransport: onTransport,
                        onBeginWind: { dir in windingDirection = dir; onBeginWind(dir) },
                        onEndWind: { resume in windingDirection = 0; onEndWind(resume) },
                        onPlaybackMode: onPlaybackMode,
                        onPlayPressBegan: onPlayPressBegan,
                        onToggleGlass: { onSetGlassOpen(!appearance.glassOpen) }
                    )
                    Spacer(minLength: bottomClearance)
                }
                .frame(width: width, height: max(180, height - creaseY - 14))
                .accessibilityIdentifier("duoOpen.lowerBoard")
            }
        }
        .frame(width: width, height: height, alignment: .top)
    }

    // MARK: - Horizontal Cassette Deck Housing

    private func horizontalDeckBay(scale: CGFloat) -> some View {
        let bayWidth = 553.8 * scale
        let bayHeight = 353.91 * scale
        let isLight = appearance.duoBoardColor.isLightBoard

        return ZStack {
            // Machined outer anodized deck chassis casting realistic board shadow
            RoundedRectangle(cornerRadius: 24 * scale, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: isLight
                            ? [Color(white: 0.22), Color(white: 0.14)]
                            : [Color(white: 0.15), Color(white: 0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: bayWidth + 24 * scale, height: bayHeight + 24 * scale)
                .overlay {
                    RoundedRectangle(cornerRadius: 24 * scale, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.24), .white.opacity(0.05), .black.opacity(0.65)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.4
                        )
                }
                .shadow(color: .black.opacity(0.58), radius: 22, y: 12)

            // Live portrait cassette module rotated -90° into canonical horizontal deck orientation
            OneTapeCassette3DFlip(
                isFlipped: isTapeFlipped,
                isDarkShell: appearance.tapeStyle.usesLightInk,
                reducedMotion: reduceMotion
            ) {
                cassetteSideControl(side: .a)
            } back: {
                cassetteSideControl(side: .b)
            }
            .frame(width: 353.91, height: 553.8)
            .rotationEffect(.degrees(-90))
            .frame(width: 553.8, height: 353.91)
            .scaleEffect(scale)
            .frame(width: bayWidth, height: bayHeight)
            .overlay {
                if isCustomizing {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onCustomisePartTap(customizingTab == .tape ? .print : .tape)
                        }
                }
            }
        }
        .accessibilityIdentifier("duoOpen.deck")
    }

    private func cassetteSideControl(side: OneTapeCassetteSide) -> some View {
        OneTapeGlassControl(
            isOpen: appearance.glassOpen,
            summary: "\(appearance.tapeStyle.customizationTitle)，\(side == .a ? "A 面" : "B 面")",
            isEnabled: glassInteractionEnabled,
            onTap: onGlass,
            onSetOpen: onSetGlassOpen
        ) { progress, isTransitioning in
            OneTapeGlassCover(
                appearance: appearance,
                cassetteReadout: cassetteReadout,
                customPrint: customPrint,
                tiltMonitor: tiltMonitor,
                progress: progress,
                isTransitioning: isTransitioning,
                reelRate: reelRate,
                tapeProgress: tapeProgress,
                side: side
            )
        }
        .frame(width: 353.91, height: 553.8)
    }

    // MARK: - Embedded Interactive LCD Module

    private func lcdModule(width: CGFloat, height: CGFloat) -> some View {
        Button(action: handleLCDTap) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(white: 0.09))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.20), .black.opacity(0.70)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.2
                            )
                    }
                    .shadow(color: .black.opacity(0.45), radius: 14, y: 6)

                OneTapeDisplay(
                    style: appearance.screenStyle,
                    readout: readout,
                    lyricsState: lyricsState,
                    visualization: visualization,
                    quarterTurns: 0,
                    lcdMaterial: OneTapeLCDMaterial(appearance: appearance, artworkColor: artworkColor),
                    windingDirection: windingDirection,
                    companionInteractionID: companionInteractionID
                )
                .frame(width: 264.39, height: 165.63)
                .scaleEffect(min((width - 14) / 264.39, (height - 14) / 165.63))
                .frame(width: width - 14, height: height - 14)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .frame(width: width, height: height)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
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
        .accessibilityIdentifier("tape.lcd")
    }

    private func handleLCDTap() {
        if isCustomizing {
            onCustomisePartTap(.screen)
            return
        }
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
}
