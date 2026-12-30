import SwiftUI
import UIKit

/// Apple iPhone Duo HIG-native unfolded player built on iOS 27.1+ `ArrangementView`:
/// - Flows ONE continuous edge-to-edge unibody Metal/GPU/painted/cover-blend chassis
///   (`OneTapeFluidUnibodySurface`) underneath both panes across the fold with zero seam.
/// - Delegates split geometry, rotation switching (Horizontal Wide ↔ Vertical Upright),
///   and `.division` avoidance to SwiftUI's native `ArrangementView(primary:secondary:)`
///   with `.arrangementViewStyle(.split.axes([.horizontal, .vertical]))` and
///   `@Environment(\.splitArrangementAxis)`.
/// - Strictly separates layout from physical hinge sensors: `View.onHingeChange` drives
///   ONLY continuous physical visual lighting (fold-crease shadow & Metal specular tilt),
///   never layout switching.
/// - Primary pane owns the 1:1 physical One Cassette deck + outer CNC transport column;
///   Secondary pane owns the 3D flipping Cassette Crate (`OneTapeCrateView`), companion
///   `OneTapeDisplay` suite, inline synced lyrics, in-place Customiser, and 3D Case Inspector.
struct OneTapeDuoOpenPlayerView<CustomiserContent: View>: View {
    let appearance: OneTapeAppearance
    let windowShape: OneTapeDuoWindowShape
    let readout: OneTapePlaybackReadout
    var lyricsState: OneTapeLyricsState = .idle
    var cassetteReadout: OneTapeCassetteReadout = .empty
    var customPrint: OneTapeResolvedPrint? = nil
    var artwork: UIImage? = nil
    var artworkColor: OneTapeTransportMaterial.RGB? = nil
    var visualization: AudioVisualizationSignal? = nil
    var tiltMonitor: OneTapeTiltMonitor? = nil
    var tapeProgress: Double = 0
    var trackChangeMotionRate: Double? = nil
    var playbackMode: OneTapePlaybackMode = .listLoop
    var albums: [MusicCollection] = []
    var playlists: [MusicCollection] = []
    var libraryTracks: [Track] = []
    var queueTracks: [Track] = []
    var artworks: [String: UIImage] = [:]
    var currentCollectionID: String? = nil
    var isTapeFlipped: Bool = false
    var customizingTab: OneTapeCustomizationTab? = nil
    var glassInteractionEnabled: Bool = true
    var safeAreaTop: CGFloat = 14
    let onTapFace: () -> Void
    var onTransport: (OneTapeTransportAction) -> Void = { _ in }
    var onSetGlassOpen: (Bool) -> Void = { _ in }
    var onBeginWind: (Int) -> Void = { _ in }
    var onEndWind: (Bool) -> Void = { _ in }
    var onPlaybackMode: () -> Void = {}
    var onPlayPressBegan: () -> Void = {}
    var onQuickCustomise: (OneTapeCustomizationTab) -> Void = { _ in }
    var onCustomisePartTap: (OneTapeCustomizationTab) -> Void = { _ in }
    var onToggleCustomise: () -> Void = {}
    var onFlipTape: () -> Void = {}
    var onOpenSettings: () -> Void = {}
    var onCycleScreen: () -> Void = {}
    var onPinLyricsToLCD: () -> Void = {}
    var onRequestLyrics: () -> Void = {}
    var onSelectCollection: (MusicCollection, Int?) -> Void = { _, _ in }
    var onSelectQueueTrack: (Track) -> Void = { _ in }
    var onLoadArtwork: (MusicCollection) -> Void = { _ in }
    var onBrowse: (OneTapeLibraryBrowseEvent) -> Void = { _ in }
    var onSeek: (TimeInterval) -> Void = { _ in }
    var onInsights: () -> Void = {}
    var onImport: () -> Void = {}
    @ViewBuilder var leftCustomiserContent: () -> CustomiserContent

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDeckLoadingSwap = false
    @State private var activeCrossFoldFlight: OneTapeDuoCrossFoldFlight?
    @State private var deckBayCanvasFrame: CGRect = .zero
    @State private var swapTask: Task<Void, Never>?
    @State private var liveHingeAngleRadians: Double?
    @State private var liveHingeStatus: OneTapeDuoHingeStatus = .unavailable

    private var isCustomizing: Bool { customizingTab != nil }

    private var isLightChassis: Bool {
        OneTapeBodyFinish(appearance: appearance, artworkColor: artworkColor).isLightChassis
    }

    /// Continuous [0, 1] physical crease shadow intensity driven by live `onHingeChange`
    /// (falling back to coordinator's snapshot for deterministic simulator tests).
    private var foldShadeFactor: Double {
        let status = liveHingeStatus != .unavailable ? liveHingeStatus : windowShape.hinge
        let angle = liveHingeAngleRadians ?? windowShape.hingeAngleRadians
        let continuous = OneTapeDuoReservedSnapshot.continuousFoldShadeFactor(
            angleRadians: angle,
            status: status
        )
        if continuous > 0 { return continuous }
        return windowShape.isDuoBook ? 0.55 : 0.0
    }

    var body: some View {
        GeometryReader { proxy in
            let containerSize = proxy.size
            let reserved = OneTapeDuoReservedRegionReader.snapshot(from: proxy)
            let fallbackAxis: Axis = containerSize.width >= containerSize.height ? .horizontal : .vertical
            let shade = foldShadeFactor
            let hingeSpecularBoost = CGSize(
                width: fallbackAxis == .horizontal ? CGFloat(shade) * 0.16 : 0,
                height: fallbackAxis == .vertical ? CGFloat(shade) * 0.16 : 0
            )

            ZStack {
                Color.black.ignoresSafeArea()

                // 1. Edge-to-edge continuous unibody chassis spanning across the fold
                OneTapeFluidUnibodySurface(
                    appearance: appearance,
                    artworkColor: artworkColor,
                    artwork: artwork,
                    tiltMonitor: tiltMonitor,
                    visualization: visualization,
                    isPlaying: readout.isPlaying && !readout.isPreparing,
                    size: containerSize,
                    cornerRadius: 55,
                    hingeTiltBoost: hingeSpecularBoost
                )

                // 2. Continuous physical fold crease lighting anchored to `.division`
                foldCreaseLighting(
                    in: containerSize,
                    reserved: reserved,
                    axis: fallbackAxis,
                    shadeFactor: shade
                )

                // 3. Apple HIG native ArrangementView splitting Primary (Companion) & Secondary (Deck)
                splitArrangementContent(fallbackAxis: fallbackAxis)
                    .frame(width: containerSize.width, height: containerSize.height)

                // 4. Full-canvas unclipped cross-fold flying cassette transfer (Left acrylic case → Right deck bay)
                if let flight = activeCrossFoldFlight {
                    OneTapeDuoCrossFoldTransferView(
                        flight: flight,
                        appearance: appearance,
                        customPrint: customPrint,
                        reduceMotion: reduceMotion
                    )
                    .id(flight.id)
                    .zIndex(20)
                }
            }
            .coordinateSpace(name: "duoOpenCanvas")
            .onPreferenceChange(OneTapeDuoDeckBayFrameKey.self) { frame in
                if frame.width > 10, frame.height > 10 {
                    deckBayCanvasFrame = frame
                }
            }
            .frame(width: containerSize.width, height: containerSize.height)
            .clipped()
        }
        .ignoresSafeArea()
        .modifier(OneTapeDuoLiveHingeObserverModifier(
            angleRadians: $liveHingeAngleRadians,
            status: $liveHingeStatus
        ))
        .onDisappear {
            swapTask?.cancel()
            swapTask = nil
            onBrowse(.ended)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("duoOpen.player")
    }

    // MARK: - Native iOS 27.1+ ArrangementView + Graceful Fallback
    // Follows Apple Music/List-Detail Duo HIG, Deck-Man, and dual-screen cassette ergonomics:
    // - Primary (Left in Wide/Book, Top in Upright/Laptop) = Unibody-floating 3D Crate / Companion
    // - Secondary (Right in Wide/Book, Bottom in Upright/Laptop) = 1:1 Cassette Deck + 84pt Vertical Rail

    @ViewBuilder
    private func splitArrangementContent(fallbackAxis: Axis) -> some View {
        #if compiler(>=6.0)
        if #available(iOS 27.1, *) {
            ArrangementView {
                OneTapeDuoSplitAxisBridge(fallbackAxis: fallbackAxis) { resolvedAxis in
                    secondaryCompanionPane(splitAxis: resolvedAxis)
                }
                .splitArrangementLayoutRatio(0.5)
            } secondary: {
                OneTapeDuoSplitAxisBridge(fallbackAxis: fallbackAxis) { resolvedAxis in
                    primaryDeckPane(splitAxis: resolvedAxis)
                }
                .splitArrangementLayoutRatio(0.5)
            }
            .arrangementViewStyle(.split.axes([.horizontal, .vertical]))
        } else {
            legacySplitFallback(axis: fallbackAxis)
        }
        #else
        legacySplitFallback(axis: fallbackAxis)
        #endif
    }

    @ViewBuilder
    private func legacySplitFallback(axis: Axis) -> some View {
        if axis == .horizontal {
            HStack(spacing: 0) {
                secondaryCompanionPane(splitAxis: .horizontal)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                primaryDeckPane(splitAxis: .horizontal)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            VStack(spacing: 0) {
                secondaryCompanionPane(splitAxis: .vertical)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                primaryDeckPane(splitAxis: .vertical)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func primaryDeckPane(splitAxis: Axis) -> some View {
        OneTapeDuoPrimaryDeckPane(
            appearance: appearance,
            readout: readout,
            cassetteReadout: cassetteReadout,
            customPrint: customPrint,
            artworkColor: artworkColor,
            tiltMonitor: tiltMonitor,
            tapeProgress: tapeProgress,
            trackChangeMotionRate: trackChangeMotionRate,
            playbackMode: playbackMode,
            isTapeFlipped: isTapeFlipped,
            isDeckLoadingSwap: isDeckLoadingSwap,
            customizingTab: customizingTab,
            glassInteractionEnabled: glassInteractionEnabled,
            splitAxis: splitAxis,
            isLightChassis: isLightChassis,
            onTapFace: onTapFace,
            onTransport: onTransport,
            onSetGlassOpen: onSetGlassOpen,
            onBeginWind: onBeginWind,
            onEndWind: onEndWind,
            onPlaybackMode: onPlaybackMode,
            onPlayPressBegan: onPlayPressBegan,
            onQuickCustomise: onQuickCustomise,
            onCustomisePartTap: onCustomisePartTap,
            onToggleCustomise: onToggleCustomise,
            onFlipTape: onFlipTape,
            onOpenSettings: onOpenSettings
        )
    }

    private func secondaryCompanionPane(splitAxis: Axis) -> some View {
        // Quantize progress passed to the 50-album 3D crate to 0.5% steps (~1px on the
        // J-card rail) so periodic playback timer ticks never force redundant crate diffs.
        let quantizedCrateProgress = (tapeProgress * 200.0).rounded() / 200.0
        return OneTapeDuoSecondaryCompanionPane(
            appearance: appearance,
            readout: readout,
            lyricsState: lyricsState,
            artwork: artwork,
            artworkColor: artworkColor,
            visualization: visualization,
            tapeProgress: quantizedCrateProgress,
            albums: albums,
            playlists: playlists,
            libraryTracks: libraryTracks,
            queueTracks: queueTracks,
            artworks: artworks,
            currentCollectionID: currentCollectionID,
            isCustomizing: isCustomizing,
            glassInteractionEnabled: glassInteractionEnabled,
            splitAxis: splitAxis,
            isLightChassis: isLightChassis,
            onBeginDeckSwap: { collection, trackIndex, sourceRect in
                performDeckSwap(
                    collection: collection,
                    trackIndex: trackIndex,
                    sourceRect: sourceRect,
                    splitAxis: splitAxis
                )
            },
            onSelectQueueTrack: onSelectQueueTrack,
            onLoadArtwork: onLoadArtwork,
            onBrowse: onBrowse,
            onSeek: onSeek,
            onCycleScreen: onCycleScreen,
            onOpenScreenCustomise: { onQuickCustomise(.screen) },
            onPinLyricsToLCD: onPinLyricsToLCD,
            onRequestLyrics: onRequestLyrics,
            onInsights: onInsights,
            onImport: onImport,
            leftCustomiserContent: leftCustomiserContent
        )
    }

    // MARK: - Continuous Physical Hinge Crease Lighting

    @ViewBuilder
    private func foldCreaseLighting(
        in size: CGSize,
        reserved: OneTapeDuoReservedSnapshot,
        axis: Axis,
        shadeFactor: Double
    ) -> some View {
        let horizontalCreaseDiv = reserved.divisionFrame.flatMap { $0.height >= $0.width ? $0 : nil }
        let verticalCreaseDiv = reserved.divisionFrame.flatMap { $0.width >= $0.height ? $0 : nil }
        let creaseX = horizontalCreaseDiv?.midX ?? (size.width * 0.5)
        let creaseY = verticalCreaseDiv?.midY ?? (size.height * 0.5)
        let shadowWidth = max(24, (horizontalCreaseDiv?.width ?? 0) + 22)
        let shadowHeight = max(22, (verticalCreaseDiv?.height ?? 0) + 20)

        if axis == .horizontal {
            ZStack {
                if shadeFactor > 0.01 {
                    LinearGradient(
                        colors: [
                            .clear,
                            .black.opacity(0.32 * shadeFactor),
                            .black.opacity(0.56 * shadeFactor),
                            .black.opacity(0.32 * shadeFactor),
                            .clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: shadowWidth, height: size.height)
                }
                HStack(spacing: 0) {
                    Rectangle().fill(.black.opacity(0.32 + 0.22 * shadeFactor)).frame(width: 1)
                    Rectangle().fill(.white.opacity(isLightChassis ? 0.34 : 0.11)).frame(width: 0.7)
                }
                .frame(height: size.height)
            }
            .position(x: creaseX, y: size.height * 0.5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        } else {
            ZStack {
                if shadeFactor > 0.01 {
                    LinearGradient(
                        colors: [
                            .clear,
                            .black.opacity(0.30 * shadeFactor),
                            .black.opacity(0.52 * shadeFactor),
                            .black.opacity(0.30 * shadeFactor),
                            .clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(width: size.width, height: shadowHeight)
                }
                VStack(spacing: 0) {
                    Rectangle().fill(.black.opacity(0.30 + 0.22 * shadeFactor)).frame(height: 1)
                    Rectangle().fill(.white.opacity(isLightChassis ? 0.32 : 0.10)).frame(height: 0.7)
                }
                .frame(width: size.width)
            }
            .position(x: size.width * 0.5, y: creaseY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    // MARK: - Coordinated Dual-Screen Tape Load Choreography

    private func performDeckSwap(
        collection: MusicCollection,
        trackIndex: Int?,
        sourceRect: CGRect,
        splitAxis: Axis
    ) {
        swapTask?.cancel()
        if reduceMotion {
            onSelectCollection(collection, trackIndex)
            return
        }
        let wasGlassClosed = !appearance.glassOpen
        if wasGlassClosed { onSetGlassOpen(true) }

        let fallbackTarget = splitAxis == .horizontal
            ? CGRect(x: 500, y: 57.6, width: 353.91, height: 553.8)
            : CGRect(x: 57.6, y: 500, width: 553.8, height: 353.91)
        let targetRect = deckBayCanvasFrame.width > 40 ? deckBayCanvasFrame : fallbackTarget

        // Lift out outgoing deck tape and launch the real styled cassette visibly across the fold
        withAnimation(.easeIn(duration: 0.16)) {
            isDeckLoadingSwap = true
        }
        activeCrossFoldFlight = OneTapeDuoCrossFoldFlight(
            collection: collection,
            readout: OneTapeCassetteReadout(
                queueIDs: collection.trackIDs,
                tracks: libraryTracks
            ),
            sourceRect: sourceRect,
            targetRect: targetRect,
            splitAxis: splitAxis
        )

        swapTask = Task { @MainActor in
            // Commit the new collection right as the flying cassette touches down on the right spindles
            try? await Task.sleep(for: .milliseconds(370))
            guard !Task.isCancelled else { return }
            onSelectCollection(collection, trackIndex)
            try? await Task.sleep(for: .milliseconds(80))
            guard !Task.isCancelled else { return }
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.88)
            activeCrossFoldFlight = nil
            withAnimation(.spring(response: 0.34, dampingFraction: 0.80)) {
                isDeckLoadingSwap = false
            }
            if wasGlassClosed {
                try? await Task.sleep(for: .milliseconds(260))
                guard !Task.isCancelled else { return }
                onSetGlassOpen(false)
            }
            swapTask = nil
        }
    }
}

/// Reads `@Environment(\.splitArrangementAxis)` inside an iOS 27.1+ `ArrangementView`
/// pane so Primary and Secondary panes react to the authoritative system split axis.
@available(iOS 27.1, *)
private struct OneTapeDuoSplitAxisBridge<Content: View>: View {
    let fallbackAxis: Axis
    @ViewBuilder let content: (Axis) -> Content
    @Environment(\.splitArrangementAxis) private var splitAxis

    var body: some View {
        content(splitAxis ?? fallbackAxis)
    }
}

/// Attaches SwiftUI's iOS 27.1+ `View.onHingeChange` strictly for continuous visual
/// fold-crease shading (never layout changes, per Apple iPhone Duo HIG).
private struct OneTapeDuoLiveHingeObserverModifier: ViewModifier {
    @Binding var angleRadians: Double?
    @Binding var status: OneTapeDuoHingeStatus

    func body(content: Content) -> some View {
        #if compiler(>=6.0)
        if #available(iOS 27.1, *) {
            content.onHingeChange { _, newContext in
                guard let hinge = newContext.hinge else {
                    status = .unavailable
                    angleRadians = nil
                    return
                }
                angleRadians = hinge.angle.radians
                if hinge.status == .closed {
                    status = .closed
                } else if hinge.status == .partiallyOpen {
                    status = .partiallyOpen
                } else if hinge.status == .fullyOpen {
                    status = .fullyOpen
                } else {
                    status = .unknown
                }
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

extension OneTapeDuoOpenPlayerView where CustomiserContent == EmptyView {
    init(
        appearance: OneTapeAppearance,
        windowShape: OneTapeDuoWindowShape,
        readout: OneTapePlaybackReadout,
        cassetteReadout: OneTapeCassetteReadout = .empty,
        onTapFace: @escaping () -> Void
    ) {
        self.appearance = appearance
        self.windowShape = windowShape
        self.readout = readout
        self.cassetteReadout = cassetteReadout
        self.onTapFace = onTapFace
        self.leftCustomiserContent = { EmptyView() }
    }
}
