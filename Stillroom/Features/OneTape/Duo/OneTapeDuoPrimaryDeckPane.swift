import SwiftUI

/// Primary pane inside Apple's iOS 27.1+ `ArrangementView` on iPhone Duo:
/// houses the 1:1 physical One Cassette deck, top mechanical odometer/LED/eject/
/// orange-customise rail, and outer-edge CNC transport column.
///
/// Follows Apple's iPhone Duo HIG:
/// - Automatically adapts to horizontal split (vertical cassette + outer-leading CNC
///   keys kept far clear of the center `.division` fold) and vertical split (horizontal
///   tabletop stereo deck + outer-trailing CNC keys kept clear of the bottom fold).
/// - Dynamically clears hardware `.occlusion` camera cutouts in every rotation.
/// - Aligns top mechanical rail columns pixel-for-pixel with the cassette bay and
///   outer CNC transport column while framing the recessed pocket with a 3D stepped bevel.
struct OneTapeDuoPrimaryDeckPane: View {
    let appearance: OneTapeAppearance
    let readout: OneTapePlaybackReadout
    let cassetteReadout: OneTapeCassetteReadout
    let customPrint: OneTapeResolvedPrint?
    let artworkColor: OneTapeTransportMaterial.RGB?
    let tiltMonitor: OneTapeTiltMonitor?
    let tapeProgress: Double
    let trackChangeMotionRate: Double?
    let playbackMode: OneTapePlaybackMode
    let isTapeFlipped: Bool
    let isDeckLoadingSwap: Bool
    let customizingTab: OneTapeCustomizationTab?
    let glassInteractionEnabled: Bool
    let splitAxis: Axis
    let isLightChassis: Bool
    let onTapFace: () -> Void
    let onTransport: (OneTapeTransportAction) -> Void
    let onSetGlassOpen: (Bool) -> Void
    let onBeginWind: (Int) -> Void
    let onEndWind: (Bool) -> Void
    let onPlaybackMode: () -> Void
    let onPlayPressBegan: () -> Void
    let onQuickCustomise: (OneTapeCustomizationTab) -> Void
    let onCustomisePartTap: (OneTapeCustomizationTab) -> Void
    let onToggleCustomise: () -> Void
    let onFlipTape: () -> Void
    let onOpenSettings: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var windingDirection = 0

    private var isCustomizing: Bool { customizingTab != nil }
    private var isHorizontalSplit: Bool { splitAxis == .horizontal }
    private var isDarkShell: Bool { !isLightChassis }

    private var activeReelRate: Double {
        if let rate = trackChangeMotionRate { return rate }
        if windingDirection != 0 { return Double(windingDirection) * OneTapeTransportRules.windingRate }
        return readout.isPlaying ? 1.0 : 0.0
    }

    private var playKeyEngaged: Bool {
        readout.isPlaying || readout.isPreparing || trackChangeMotionRate != nil
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let reserved = OneTapeDuoReservedRegionReader.snapshot(from: proxy)
            let topAvoid = reserved.topBarHorizontalAvoidance(
                in: size,
                barTopY: 14,
                barHeight: 42,
                baseInset: 16,
                clearanceGap: 12
            )
            let foldPad = reserved.divisionEdgePadding(for: splitAxis, isFirstPane: true, minimumEdgeInset: 14)

            let topPadding: CGFloat = max(14, reserved.containerMargins.top * 0.4)
            let bottomPadding: CGFloat = isHorizontalSplit
                ? max(44, reserved.containerMargins.bottom + 14)
                : max(26, foldPad + 12)
            let leadingPad: CGFloat = max(20, topAvoid.leading)
            let trailingPad: CGFloat = isHorizontalSplit
                ? max(foldPad, 16, topAvoid.trailing)
                : max(20, topAvoid.trailing)

            let railHeight: CGFloat = 42
            let railSpacing: CGFloat = 12
            let availableW = max(180, size.width - leadingPad - trailingPad)
            let availableStageH = max(140, size.height - topPadding - bottomPadding - railHeight - railSpacing)

            let controlColumnWidth: CGFloat = 58
            let interSpacing: CGFloat = 14
            let nativeW: CGFloat = isHorizontalSplit ? 353.91 : 553.8
            let nativeH: CGFloat = isHorizontalSplit ? 553.8 : 353.91
            let maxPocketW = max(120, availableW - controlColumnWidth - interSpacing)
            let pocketScale = min(1.0, min(maxPocketW / nativeW, availableStageH / nativeH))
            let pocketW = nativeW * pocketScale
            let pocketH = nativeH * pocketScale
            let deckBlockW = controlColumnWidth + interSpacing + pocketW

            VStack(spacing: railSpacing) {
                // Top mechanical rail locked to the exact deck block columns:
                // Settings centers directly over the CNC column; odometer & controls align over the cassette bay.
                OneTapeDuoDeckTopRail(
                    positionSeconds: readout.positionSeconds,
                    isPlaying: readout.isPlaying,
                    isDoorOpen: appearance.glassOpen,
                    isLoadingSwap: isDeckLoadingSwap,
                    isCustomizing: isCustomizing,
                    isTapeFlipped: isTapeFlipped,
                    supportsFlip: appearance.tapeStyle.supports3DFlip,
                    isLightChassis: isLightChassis,
                    fluidMode: true,
                    settingsOnLeading: isHorizontalSplit,
                    settingsColumnWidth: controlColumnWidth,
                    onEject: { onSetGlassOpen(!appearance.glassOpen) },
                    onAccentCustomise: onToggleCustomise,
                    onFlipTape: onFlipTape,
                    onSettings: onOpenSettings
                )
                .frame(width: deckBlockW, height: railHeight)

                HStack(spacing: interSpacing) {
                    if isHorizontalSplit {
                        cncControlColumn(scale: pocketScale, height: pocketH)
                            .frame(width: controlColumnWidth, height: pocketH)
                    }

                    recessedCassetteBay(
                        width: pocketW,
                        height: pocketH,
                        scale: pocketScale
                    )

                    if !isHorizontalSplit {
                        cncControlColumn(scale: pocketScale, height: pocketH)
                            .frame(width: controlColumnWidth, height: pocketH)
                    }
                }
                .frame(width: deckBlockW, height: availableStageH, alignment: .center)
            }
            .padding(.top, topPadding)
            .padding(.bottom, bottomPadding)
            .padding(.leading, leadingPad)
            .padding(.trailing, trailingPad)
            .frame(width: size.width, height: size.height, alignment: .top)
            .contentShape(Rectangle())
            .onTapGesture {
                if isCustomizing { onCustomisePartTap(.body) }
            }
            .onLongPressGesture(minimumDuration: 0.45) {
                guard glassInteractionEnabled else { return }
                onQuickCustomise(.body)
            }
        }
        .accessibilityIdentifier("duoOpen.rightDeck")
    }

    // MARK: - 1:1 Recessed Cassette Bay with Stepped Molding Bevel

    private func recessedCassetteBay(width: CGFloat, height: CGFloat, scale: CGFloat) -> some View {
        let cornerRadius = 19.12 * scale
        return ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color.black.opacity(0.88))

            Group {
                if isHorizontalSplit {
                    OneTapeCassette3DFlip(
                        isFlipped: isTapeFlipped,
                        isDarkShell: appearance.tapeStyle.usesLightInk,
                        reducedMotion: reduceMotion
                    ) {
                        verticalCassetteControl(side: .a)
                    } back: {
                        verticalCassetteControl(side: .b)
                    }
                    .scaleEffect(scale)
                } else {
                    ZStack {
                        OneTapeGlassCover(
                            appearance: appearance,
                            cassetteReadout: cassetteReadout,
                            customPrint: customPrint,
                            tiltMonitor: tiltMonitor,
                            progress: appearance.glassOpen ? 1.0 : 0.0,
                            reelRate: activeReelRate,
                            tapeProgress: tapeProgress,
                            side: isTapeFlipped ? .b : .a
                        )
                        .rotationEffect(.degrees(-90))
                        .scaleEffect(scale)
                        .rotation3DEffect(.degrees(isTapeFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.45)

                        // Explicit transparent hit surface because OneTapeGlassCover sets allowsHitTesting(false)
                        if !isCustomizing {
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture { onTapFace() }
                        }
                    }
                }
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .offset(y: isDeckLoadingSwap ? -30 : 0)
            .scaleEffect(isDeckLoadingSwap ? 0.96 : 1.0)
            .opacity(isDeckLoadingSwap ? 0.28 : 1.0)
            .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82), value: isDeckLoadingSwap)

            if let activeTab = customizingTab {
                cassetteCustomiseHotspots(activeTab: activeTab, width: width, height: height, cornerRadius: cornerRadius)
            }
        }
        .frame(width: width, height: height)
        .overlay {
            OneTapeRecessedBayBevelOverlay(cornerRadius: cornerRadius, isDarkShell: isDarkShell)
        }
    }

    private func verticalCassetteControl(side: OneTapeCassetteSide) -> some View {
        OneTapeGlassControl(
            isOpen: appearance.glassOpen,
            summary: "\(appearance.tapeStyle.customizationTitle)，\(side == .a ? "A 面" : "B 面")",
            isEnabled: glassInteractionEnabled,
            onTap: onTapFace,
            onSetOpen: onSetGlassOpen
        ) { progress, isTransitioning in
            OneTapeGlassCover(
                appearance: appearance,
                cassetteReadout: cassetteReadout,
                customPrint: customPrint,
                tiltMonitor: tiltMonitor,
                progress: progress,
                isTransitioning: isTransitioning,
                reelRate: activeReelRate,
                tapeProgress: tapeProgress,
                side: side
            )
        }
        .frame(width: 353.91, height: 553.8)
    }

    private func cassetteCustomiseHotspots(
        activeTab: OneTapeCustomizationTab,
        width: CGFloat,
        height: CGFloat,
        cornerRadius: CGFloat
    ) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color.clear)
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .onTapGesture {
                    onCustomisePartTap(activeTab == .tape ? .print : .tape)
                }

            if isHorizontalSplit {
                VStack(spacing: height * 0.14) {
                    reelHotspot
                    reelHotspot
                }
            } else {
                HStack(spacing: width * 0.14) {
                    reelHotspot
                    reelHotspot
                }
            }
        }
    }

    private var reelHotspot: some View {
        Circle()
            .fill(Color.clear)
            .frame(width: 84, height: 84)
            .contentShape(Circle())
            .onTapGesture { onCustomisePartTap(.reel) }
    }

    // MARK: - Outer-Edge CNC Transport Column & Machined Wells

    private func cncControlColumn(scale: CGFloat, height: CGFloat) -> some View {
        let keyScale = min(1.0, max(0.82, scale))
        let spacing = max(10, min(14, (height - 260) * 0.08))
        return VStack(spacing: 0) {
            Spacer(minLength: 8)

            ZStack {
                Capsule()
                    .fill(Color.black.opacity(isDarkShell ? 0.34 : 0.14))
                    .frame(width: 48 * keyScale, height: 78 * keyScale)
                    .overlay {
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.black.opacity(isDarkShell ? 0.62 : 0.32), .white.opacity(isDarkShell ? 0.18 : 0.50)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.3
                            )
                    }

                OneTapePlaybackModeKey(
                    mode: playbackMode,
                    appearance: appearance,
                    artworkColor: artworkColor,
                    hitDiameter: 46,
                    quarterTurns: 0,
                    action: onPlaybackMode
                )
                .scaleEffect(keyScale)
            }

            Spacer(minLength: 18)

            VStack(spacing: spacing) {
                keyWithWell(.previous, keyScale: keyScale)
                keyWithWell(.play, keyScale: keyScale)
                keyWithWell(.next, keyScale: keyScale)
            }

            Spacer(minLength: 4)
        }
    }

    private func keyWithWell(_ action: OneTapeTransportAction, keyScale: CGFloat) -> some View {
        let wellDiameter = (OneTapeTransportGeometry.visualDiameter + 4.4) * keyScale
        return ZStack {
            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            .black.opacity(isDarkShell ? 0.65 : 0.36),
                            .black.opacity(isDarkShell ? 0.22 : 0.10),
                            .white.opacity(isDarkShell ? 0.20 : 0.54)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.7
                )
                .frame(width: wellDiameter, height: wellDiameter)

            OneTapeTransportKey(
                supportsHold: action != .play,
                hitDiameter: 48,
                action: { onTransport(action) },
                onPressBegan: { if action == .play, !playKeyEngaged { onPlayPressBegan() } },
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
                quarterTurns: 0
            )
            .scaleEffect(keyScale)
            .accessibilityIdentifier(action == .play ? "tape.play" : action == .previous ? "tape.previous" : "tape.next")
        }
    }
}
