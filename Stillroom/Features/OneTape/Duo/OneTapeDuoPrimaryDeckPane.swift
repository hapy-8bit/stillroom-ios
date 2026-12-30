import SwiftUI

/// Right (Horizontal Wide/Book) / Bottom (Vertical Upright/Laptop) cassette deck pane
/// inside Apple's iOS 27.1+ `ArrangementView` on iPhone Duo (Scheme A):
/// - Zero horizontal top toolbar: gives the 1:1 physical cassette bay equal top & bottom
///   breathing room (`57.6 pt` on `951×669`) and pure unibody shoulders.
/// - Consolidates all deck controls onto the outer-right vertical bar (aligned with Apple's
///   `84 pt` iPhone Duo vertical-bar HIG and preserving 1:1 right-thumb continuity with the
///   folded cover screen's CNC transport keys):
///   - Top cluster: Braun orange Customise orb, optional 3D Flip orb, Settings orb
///   - Middle: Playback mode key inside machined capsule well
///   - Bottom cluster: 3 CNC physical transport keys (`previous`, `play`, `next`)
/// - Dynamically clears hardware `.occlusion` camera cutouts and `.division` fold margins.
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
            let foldPad = reserved.divisionEdgePadding(for: splitAxis, isFirstPane: false, minimumEdgeInset: 16)

            // Check if any top-right hardware camera cutout intersects the vertical rail column
            let railOcclusionTopPad: CGFloat = {
                let railBand = CGRect(x: size.width - 96, y: 0, width: 96, height: 110)
                let maxBlockedY = reserved.occlusionFrames
                    .filter { $0.intersects(railBand) }
                    .map(\.maxY)
                    .max() ?? 0
                return maxBlockedY > 0 ? maxBlockedY + 12 : 0
            }()

            let leadingPad: CGFloat = isHorizontalSplit
                ? max(foldPad + 4, 22)
                : max(20, reserved.containerMargins.leading + 8)
            let trailingPad: CGFloat = max(16, reserved.containerMargins.trailing + 4)
            let verticalPad: CGFloat = isHorizontalSplit
                ? max(24, reserved.containerMargins.bottom + 8)
                : max(foldPad + 4, 22)

            let railWidth: CGFloat = 64
            let interSpacing: CGFloat = 14
            let availableW = max(180, size.width - leadingPad - trailingPad)
            let availableH = max(160, size.height - verticalPad * 2)

            let nativeW: CGFloat = isHorizontalSplit ? 353.91 : 553.8
            let nativeH: CGFloat = isHorizontalSplit ? 553.8 : 353.91
            let maxPocketW = max(120, availableW - railWidth - interSpacing)
            let pocketScale = min(1.0, min(maxPocketW / nativeW, availableH / nativeH))
            let pocketW = nativeW * pocketScale
            let pocketH = nativeH * pocketScale

            HStack(spacing: interSpacing) {
                recessedCassetteBay(
                    width: pocketW,
                    height: pocketH,
                    scale: pocketScale
                )

                rightVerticalControlRail(
                    scale: pocketScale,
                    height: pocketH,
                    occlusionTopInset: railOcclusionTopPad
                )
                .frame(width: railWidth, height: pocketH)
            }
            .padding(.leading, leadingPad)
            .padding(.trailing, trailingPad)
            .padding(.top, isHorizontalSplit ? 0 : max(foldPad + 6, 18))
            .padding(.bottom, isHorizontalSplit ? 0 : max(18, reserved.containerMargins.bottom + 6))
            .frame(width: size.width, height: size.height, alignment: .center)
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
        .background {
            GeometryReader { bayGeo in
                Color.clear.preference(
                    key: OneTapeDuoDeckBayFrameKey.self,
                    value: bayGeo.frame(in: .named("duoOpenCanvas"))
                )
            }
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

    // MARK: - Right Outer Apple Duo 84pt Vertical Control Rail

    private func rightVerticalControlRail(scale: CGFloat, height: CGFloat, occlusionTopInset: CGFloat) -> some View {
        let isCompactRail = height < 420
        let keyScale: CGFloat = isCompactRail ? min(0.80, scale) : min(1.0, max(0.86, scale))
        let orbSize: CGFloat = isCompactRail ? 30 : 38
        let orbSpacing: CGFloat = isCompactRail ? 8 : 13
        let transportSpacing: CGFloat = isCompactRail ? 8 : 14

        return VStack(spacing: 0) {
            if occlusionTopInset > 0 {
                Spacer().frame(height: max(0, occlusionTopInset - 54))
            }

            // Top micro hardware cluster: Customise (Braun orange), optional Flip, Settings
            VStack(spacing: orbSpacing) {
                customiseOrb(size: orbSize)
                if appearance.tapeStyle.supports3DFlip {
                    flipOrb(size: orbSize)
                }
                settingsOrb(size: orbSize)
            }

            Spacer(minLength: isCompactRail ? 8 : 18)

            // Middle: Playback mode switch in machined recessed vertical capsule well
            ZStack {
                Capsule()
                    .fill(Color.black.opacity(isDarkShell ? 0.34 : 0.14))
                    .frame(width: 46 * keyScale, height: (isCompactRail ? 62 : 76) * keyScale)
                    .overlay {
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.black.opacity(isDarkShell ? 0.62 : 0.30), .white.opacity(isDarkShell ? 0.18 : 0.50)],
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
                    hitDiameter: 44,
                    quarterTurns: 0,
                    action: onPlaybackMode
                )
                .scaleEffect(keyScale)
            }

            Spacer(minLength: isCompactRail ? 8 : 18)

            // Bottom: 3 CNC physical transport keys matching Cover Screen right-thumb placement
            VStack(spacing: transportSpacing) {
                keyWithWell(.previous, keyScale: keyScale)
                keyWithWell(.play, keyScale: keyScale)
                keyWithWell(.next, keyScale: keyScale)
            }
        }
        .padding(.vertical, isCompactRail ? 2 : 4)
    }

    private func customiseOrb(size: CGFloat) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.82)
            onToggleCustomise()
        } label: {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.99, green: 0.46, blue: 0.18),
                                Color(red: 0.85, green: 0.30, blue: 0.10)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        Circle().strokeBorder(.white.opacity(isCustomizing ? 0.90 : 0.32), lineWidth: isCustomizing ? 1.8 : 0.9)
                    }
                    .shadow(color: .black.opacity(isDarkShell ? 0.44 : 0.20), radius: 5, y: 2.5)

                Image(systemName: isCustomizing ? "checkmark" : "slider.horizontal.3")
                    .font(.system(size: size * 0.37, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isCustomizing ? "完成自定义" : "自定义机身与外观")
        .accessibilityIdentifier("duoDeck.customise")
    }

    private func flipOrb(size: CGFloat) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.70)
            onFlipTape()
        } label: {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: size * 0.37, weight: .semibold))
                .foregroundStyle(isTapeFlipped ? Color(red: 0.96, green: 0.46, blue: 0.18) : railInk)
                .frame(width: size, height: size)
                .background(railOrbBackground)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isTapeFlipped ? "翻回磁带正面" : "翻转磁带看 B 面")
        .accessibilityIdentifier("duoDeck.flip")
    }

    private func settingsOrb(size: CGFloat) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
            onOpenSettings()
        } label: {
            ZStack {
                Image(systemName: "hexagon").font(.system(size: size * 0.44, weight: .medium))
                Circle().stroke(lineWidth: 1.3).frame(width: size * 0.18, height: size * 0.18)
            }
            .foregroundStyle(railInk)
            .frame(width: size, height: size)
            .background(railOrbBackground)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("设置")
        .accessibilityIdentifier("duoDeck.settings")
    }

    private var railInk: Color {
        isLightChassis ? Color(white: 0.16) : Color(white: 0.90)
    }

    @ViewBuilder
    private var railOrbBackground: some View {
        // Frosted hardware finish avoids live UIVisualEffectView backdrop blur capture
        // over the full-screen Metal unibody layer, keeping unfolded Duo locked at 60 FPS.
        Circle()
            .fill(
                LinearGradient(
                    colors: isLightChassis
                        ? [Color.white.opacity(0.86), Color(white: 0.88).opacity(0.80)]
                        : [Color(white: 0.22).opacity(0.90), Color(white: 0.11).opacity(0.92)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                Circle().strokeBorder(
                    isLightChassis ? Color.white.opacity(0.92) : Color.white.opacity(0.20),
                    lineWidth: 0.9
                )
            }
            .shadow(color: .black.opacity(isLightChassis ? 0.16 : 0.42), radius: 5, y: 2.5)
    }

    private func keyWithWell(_ action: OneTapeTransportAction, keyScale: CGFloat) -> some View {
        let wellDiameter = (OneTapeTransportGeometry.visualDiameter + 4.4) * keyScale
        return ZStack {
            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            .black.opacity(isDarkShell ? 0.65 : 0.34),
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
