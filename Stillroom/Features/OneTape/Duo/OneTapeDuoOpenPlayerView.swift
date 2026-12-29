import SwiftUI

/// Unfolded iPhone Duo playback deck matching Cassette 1.0.5 `DuoOpenPlayerView`:
/// - No LCD screen on Duo Open (hero focus is the full-scale recessed cassette
///   deck over the exposed 3D-shaded audio PCB).
/// - Wide flat (`951×669`): full-bleed upper PCB + red/black/white hanging cables
///   + centered giant matte-black recessed cassette deck with left power cord plug.
/// - Book half-folded (`< 160°` hinge angle): switches to the side-plug-free deck
///   and hides hanging cables for a clean folded tabletop presentation.
/// - Upright (`669×951`): upper half displays the upper PCB + centered recessed deck,
///   metallic hinge bar spans the horizontal center fold, and lower half displays
///   the dedicated lower buffer/line-amp PCB (`duoOpen.lowerBoard`) + vertical cables.
struct OneTapeDuoOpenPlayerView: View {
    let appearance: OneTapeAppearance
    let windowShape: OneTapeDuoWindowShape
    let readout: OneTapePlaybackReadout
    var cassetteReadout: OneTapeCassetteReadout = .empty
    var customPrint: OneTapeResolvedPrint? = nil
    var tiltMonitor: OneTapeTiltMonitor? = nil
    var tapeProgress: Double = 0
    var trackChangeMotionRate: Double = 0
    let onTapFace: () -> Void
    var isTapeFlipped: Bool = false
    var customizingTab: OneTapeCustomizationTab? = nil
    var onCustomisePartTap: ((OneTapeCustomizationTab) -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isCustomizing: Bool { customizingTab != nil }
    private var showsSidePlugAndWideCables: Bool { !windowShape.isDuoUpright && !windowShape.isDuoBook }

    private var activeReelRate: Double {
        if abs(trackChangeMotionRate) > 0.001 { return trackChangeMotionRate }
        return readout.isPlaying ? 1.0 : 0.0
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                if windowShape.isDuoUpright {
                    uprightLayout(in: size)
                } else {
                    wideLayout(in: size)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture {
                if isCustomizing {
                    onCustomisePartTap?(.body)
                } else {
                    onTapFace()
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("duoOpen.player")
    }

    // MARK: - Wide Unfolded Layout (951 × 669)

    private func wideLayout(in size: CGSize) -> some View {
        let baseDeck = OneTapeDuoHardwareBaker.deckLogicalSize // 607.5 × 369
        // Scale to Cassette 1.0.5 hero proportions while clearing top HUD and bottom dock.
        let verticalMargin: CGFloat = isCustomizing ? 210 : 168
        let horizontalMargin: CGFloat = 92
        let assemblyScale = max(
            0.55,
            min((size.width - horizontalMargin) / baseDeck.width,
                (size.height - verticalMargin) / baseDeck.height)
        )
        let deckWidth = baseDeck.width * assemblyScale
        let deckHeight = baseDeck.height * assemblyScale
        let centerY = size.height * 0.5 - (isCustomizing ? 46 : 26)

        return ZStack {
            OneTapeDuoCircuitBoardView(
                color: appearance.duoBoardColor,
                isLower: false,
                isPlaying: readout.isPlaying,
                lightsEnabled: appearance.duoBoardLights,
                blurred: appearance.duoBoardBlur,
                reducedMotion: reduceMotion
            )
            .ignoresSafeArea()

            if showsSidePlugAndWideCables {
                let cableImage = OneTapeDuoHardwareBaker.cablesImage(upright: false)
                Image(uiImage: cableImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 96 * min(1.2, assemblyScale), height: max(160, size.height - (centerY + deckHeight * 0.42)))
                    .position(x: size.width * 0.5, y: centerY + deckHeight * 0.46 + (size.height - (centerY + deckHeight * 0.42)) * 0.48)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            recessedDeckWithCassette(
                deckWidth: deckWidth,
                deckHeight: deckHeight,
                withSidePlug: showsSidePlugAndWideCables
            )
            .position(x: size.width * 0.5, y: centerY)
            .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.88), value: isCustomizing)
        }
    }

    // MARK: - Upright Unfolded Layout (669 × 951)

    private func uprightLayout(in size: CGSize) -> some View {
        let halfHeight = size.height * 0.5
        let baseDeck = OneTapeDuoHardwareBaker.deckLogicalSize
        let deckScale = max(
            0.52,
            min((size.width - 52) / baseDeck.width,
                (halfHeight - 66) / baseDeck.height)
        )
        let deckWidth = baseDeck.width * deckScale
        let deckHeight = baseDeck.height * deckScale

        return ZStack {
            VStack(spacing: 0) {
                // Upper half: upper PCB + centered recessed matte-black cassette deck
                ZStack {
                    OneTapeDuoCircuitBoardView(
                        color: appearance.duoBoardColor,
                        isLower: false,
                        isPlaying: readout.isPlaying,
                        lightsEnabled: appearance.duoBoardLights,
                        blurred: appearance.duoBoardBlur,
                        reducedMotion: reduceMotion
                    )

                    recessedDeckWithCassette(
                        deckWidth: deckWidth,
                        deckHeight: deckHeight,
                        withSidePlug: false
                    )
                    .offset(y: 6)
                }
                .frame(width: size.width, height: halfHeight)
                .clipped()

                // Lower half: dedicated lower buffer/line-amp PCB + vertical 3-wire harness
                ZStack {
                    OneTapeDuoCircuitBoardView(
                        color: appearance.duoBoardColor,
                        isLower: true,
                        isPlaying: readout.isPlaying,
                        lightsEnabled: appearance.duoBoardLights,
                        blurred: appearance.duoBoardBlur,
                        reducedMotion: reduceMotion
                    )

                    let cableImage = OneTapeDuoHardwareBaker.cablesImage(upright: true)
                    Image(uiImage: cableImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 118, height: 220)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .frame(width: size.width, height: halfHeight)
                .clipped()
                .accessibilityIdentifier("duoOpen.lowerBoard")
            }

            // Brushed metallic fold hinge spanning the center horizontal crease
            Image(uiImage: OneTapeDuoHardwareBaker.hingeBarImage())
                .resizable()
                .frame(width: size.width, height: 36)
                .position(x: size.width * 0.5, y: halfHeight)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Recessed Matte-Black Cassette Deck + Live Horizontal Cassette

    private func recessedDeckWithCassette(
        deckWidth: CGFloat,
        deckHeight: CGFloat,
        withSidePlug: Bool
    ) -> some View {
        let baseDeck = OneTapeDuoHardwareBaker.deckLogicalSize
        let plugRatio: CGFloat = withSidePlug ? (42.0 / baseDeck.width) : 0
        let plugWidth = deckWidth * plugRatio
        let deckImage = OneTapeDuoHardwareBaker.deckHousingImage(withSidePlug: withSidePlug)

        // Cassette fills 507/607.5 width and 324/369 height inside the recessed bay.
        let cassetteHorizontalWidth = deckWidth * (507.0 / baseDeck.width)
        let cassetteHorizontalHeight = deckHeight * (324.0 / baseDeck.height)

        return ZStack {
            Image(uiImage: deckImage)
                .resizable()
                .frame(width: deckWidth + plugWidth, height: deckHeight)
                .offset(x: -plugWidth * 0.5)
                .shadow(color: .black.opacity(0.68), radius: 22, x: 4, y: 12)

            horizontalCassette(width: cassetteHorizontalWidth, height: cassetteHorizontalHeight)
                .shadow(color: .black.opacity(0.55), radius: 8, x: 2, y: 4)
        }
        .frame(width: deckWidth, height: deckHeight)
        .overlay {
            if isCustomizing {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(
                        customizingTab == .tape ? Color.white.opacity(0.45) : Color.clear,
                        lineWidth: 2
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        onCustomisePartTap?(.tape)
                    }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("磁带")
        .accessibilityValue(readout.hasTrack ? "\(readout.title) \(readout.artist)" : "无磁带")
        .accessibilityIdentifier("duoOpen.tape")
    }

    private func horizontalCassette(width: CGFloat, height: CGFloat) -> some View {
        // OneTapeGlassCover renders the exact 353.91×553.8 portrait cassette shell
        // (aspect 1.5648, matching 507/324 = 1.5648); scale uniformly and rotate -90°
        // so the cassette lies horizontally inside the recessed deck bay.
        let scale = min(width / 553.8, height / 353.91)
        return OneTapeGlassCover(
            appearance: appearance,
            cassetteReadout: cassetteReadout,
            customPrint: customPrint,
            tiltMonitor: tiltMonitor,
            progress: 1.0,
            reelRate: activeReelRate,
            tapeProgress: tapeProgress,
            side: isTapeFlipped ? .b : .a
        )
        .scaleEffect(scale)
        .rotationEffect(.degrees(-90))
        .rotation3DEffect(
            .degrees(isTapeFlipped ? 180 : 0),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.45
        )
        .animation(
            reduceMotion ? nil : .spring(response: 0.56, dampingFraction: 0.80),
            value: isTapeFlipped
        )
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: max(8, width * 0.02), style: .continuous))
    }
}
