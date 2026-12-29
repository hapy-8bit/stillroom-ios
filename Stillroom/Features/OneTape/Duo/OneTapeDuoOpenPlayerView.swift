import SwiftUI
import UIKit

/// Dual-screen unfolded iPhone Duo workstation modeled on the `tape · tape`
/// Surface Duo cassette interaction while preserving 100% of Stillroom's 15
/// Metal/GPU body finishes, 8 paints, cover blend, and display ecosystem:
/// - **Wide / Book (`951×669`)**:
///   - Left Half (`475.5×669`): Horizontal cassette spine shelf with red-orange
///     active playback bar, 3D upright case pop-out, Side A/B J-card flip, 3D
///     clamshell cross-screen load, switchable Companion Display (`OneTapeDisplay`)
///     & Inline Lyrics, and in-place Left-Pane Customiser.
///   - Center Hinge: Subtle anodized seam (deepening softly in half-folded Book posture).
///   - Right Half (`475.5×669`): 1:1 `OneTapePlayerFace(form: .duoSplitRight)` running
///     every body finish + top 3-digit odometer counter, play LED, eject, signature
///     orange Customise key, 3D flip, settings, sliding glass door, and CNC transport keys.
/// - **Upright (`669×951`)**:
///   - Top Half: Horizontal unibody deck running Stillroom's full body surface pipeline
///     + top mechanical rail + horizontal cassette + side transport controls.
///   - Bottom Half: Same Left Companion Stage (Spine Shelf / Display / Lyrics / Customiser).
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
    var onSeek: (TimeInterval) -> Void = { _ in }
    var onInsights: () -> Void = {}
    var onImport: () -> Void = {}
    @ViewBuilder var leftCustomiserContent: () -> CustomiserContent

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var leftMode: OneTapeDuoLeftMode = .shelf
    @State private var isSearching = false
    @State private var searchQuery = ""
    @State private var showPlaylists = false
    @State private var inspectedCollection: MusicCollection?
    @State private var inspectedOriginRect: CGRect = .zero
    @State private var isDeckLoadingSwap = false
    @State private var swapTask: Task<Void, Never>?

    private var isCustomizing: Bool { customizingTab != nil }

    private var activeReelRate: Double {
        if let rate = trackChangeMotionRate { return rate }
        return readout.isPlaying ? 1.0 : 0.0
    }

    private var filteredCollections: [MusicCollection] {
        let base = (showPlaylists && !playlists.isEmpty) ? playlists : (albums.isEmpty ? playlists : albums)
        let needle = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return base }
        return base.filter { item in
            item.title.localizedCaseInsensitiveContains(needle)
                || item.subtitle.localizedCaseInsensitiveContains(needle)
        }
    }

    private var tracksByID: [String: Track] {
        Dictionary(libraryTracks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                Color.black.ignoresSafeArea()
                if windowShape.isDuoUpright {
                    uprightSplitLayout(in: size)
                } else {
                    wideSplitLayout(in: size)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .onChange(of: isCustomizing) { _, active in
            if active { inspectedCollection = nil }
        }
        .onDisappear {
            swapTask?.cancel()
            swapTask = nil
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("duoOpen.player")
    }

    // MARK: - Wide & Book Dual-Screen Layout (951 × 669)

    private func wideSplitLayout(in size: CGSize) -> some View {
        let halfWidth = size.width * 0.5
        return ZStack {
            HStack(spacing: 0) {
                companionStage(size: CGSize(width: halfWidth, height: size.height), topInset: max(14, safeAreaTop))
                    .frame(width: halfWidth, height: size.height)
                    .clipped()

                rightHardwareDeck
                    .frame(width: halfWidth, height: size.height)
                    .clipped()
            }

            // Center hinge seam + subtle depth crease when half-folded in Book posture
            centerVerticalHingeSeam(height: size.height)
                .position(x: halfWidth, y: size.height * 0.5)
        }
    }

    // MARK: - Upright Split Layout (669 × 951)

    private func uprightSplitLayout(in size: CGSize) -> some View {
        let halfHeight = size.height * 0.5
        return ZStack {
            VStack(spacing: 0) {
                uprightTopHorizontalDeck(size: CGSize(width: size.width, height: halfHeight))
                    .frame(width: size.width, height: halfHeight)
                    .clipped()

                companionStage(size: CGSize(width: size.width, height: halfHeight), topInset: 10)
                    .frame(width: size.width, height: halfHeight)
                    .clipped()
            }

            // Horizontal hinge crease across the midpoint
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.black.opacity(0.65), .white.opacity(0.14), .black.opacity(0.70)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size.width, height: windowShape.isDuoBook ? 6 : 2.5)
                .position(x: size.width * 0.5, y: halfHeight)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Left (or Bottom) Companion Stage

    private func companionStage(size: CGSize, topInset: CGFloat) -> some View {
        let atmosphere = OneTapeCasePalette(artwork: artwork).atmosphere
        return ZStack {
            // Recessed matte obsidian chamber + gentle current-cover ambient wash
            Color(white: 0.032)
            RadialGradient(
                colors: [atmosphere.opacity(0.55), .clear],
                center: .init(x: 0.5, y: 0.28),
                startRadius: 20,
                endRadius: max(size.width, size.height) * 0.72
            )
            .allowsHitTesting(false)

            if isCustomizing {
                leftCustomiserContent()
                    .frame(width: size.width, height: size.height)
                    .transition(.opacity)
            } else {
                VStack(spacing: 8) {
                    OneTapeDuoLeftHeaderBar(
                        mode: $leftMode,
                        isSearching: $isSearching,
                        searchQuery: $searchQuery,
                        showPlaylistToggle: !playlists.isEmpty && !albums.isEmpty,
                        showPlaylists: $showPlaylists,
                        onInsights: onInsights,
                        onImport: onImport
                    )
                    .padding(.horizontal, 14)
                    .padding(.top, topInset)

                    Group {
                        if leftMode == .shelf {
                            OneTapeDuoSpineShelfView(
                                collections: filteredCollections,
                                artworks: artworks,
                                currentCollectionID: currentCollectionID,
                                inspectedCollectionID: inspectedCollection?.id,
                                isPlaying: readout.isPlaying,
                                tapeProgress: tapeProgress,
                                searchQuery: searchQuery,
                                isEmptyLibrary: albums.isEmpty && playlists.isEmpty,
                                onInspect: { collection, rect in
                                    inspectedOriginRect = rect
                                    inspectedCollection = collection
                                },
                                onLoadArtwork: onLoadArtwork,
                                onImport: onImport
                            )
                        } else {
                            OneTapeDuoDisplayStage(
                                mode: leftMode,
                                appearance: appearance,
                                readout: readout,
                                lyricsState: lyricsState,
                                artwork: artwork,
                                artworkColor: artworkColor,
                                visualization: visualization,
                                queueTracks: queueTracks,
                                onCycleScreen: onCycleScreen,
                                onOpenScreenCustomise: { onQuickCustomise(.screen) },
                                onSelectQueueTrack: onSelectQueueTrack,
                                onSeek: onSeek,
                                onPinLyricsToLCD: onPinLyricsToLCD,
                                onRequestLyrics: onRequestLyrics
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            // 3D Upright Jewel Case Inspector & Clamshell Cross-Screen Loader
            if let inspected = inspectedCollection, !isCustomizing {
                let inspectedTracks = inspected.trackIDs.compactMap { tracksByID[$0] }
                OneTapeDuoCaseInspectorOverlay(
                    collection: inspected,
                    tracks: inspectedTracks,
                    artwork: artworks[inspected.id],
                    currentTrackID: readout.trackID,
                    isCurrentCollection: inspected.id == currentCollectionID,
                    isPlaying: readout.isPlaying,
                    originRect: inspectedOriginRect,
                    containerSize: size,
                    onBeginDeckSwap: performDeckSwap,
                    onDismiss: { inspectedCollection = nil }
                )
                .id(inspected.id)
                .zIndex(5)
            }
        }
        .coordinateSpace(name: "duoLeftStage")
        .accessibilityIdentifier("duoOpen.leftStage")
    }

    // MARK: - Right-Half 1:1 Hardware Player (All 15 Metal/GPU Body Finishes)

    private var rightHardwareDeck: some View {
        OneTapePlayerFace(
            appearance: appearance,
            readout: readout,
            lyricsState: lyricsState,
            cassetteReadout: cassetteReadout,
            customPrint: customPrint,
            artwork: artwork,
            artworkColor: artworkColor,
            visualization: visualization,
            tiltMonitor: tiltMonitor,
            tapeProgress: tapeProgress,
            quarterTurns: 0,
            trackChangeMotionRate: trackChangeMotionRate,
            openingPose: nil,
            playbackMode: playbackMode,
            glassInteractionEnabled: glassInteractionEnabled,
            onGlass: onTapFace,
            onLCD: onCycleScreen,
            onTransport: onTransport,
            onSetGlassOpen: onSetGlassOpen,
            onBeginWind: onBeginWind,
            onEndWind: onEndWind,
            onPlaybackMode: onPlaybackMode,
            onPlayPressBegan: onPlayPressBegan,
            onQuickCustomise: onQuickCustomise,
            isTapeFlipped: isTapeFlipped,
            customizingTab: customizingTab,
            suppressCustomiseZoom: true,
            showsSplitTopRail: true,
            isDeckLoadingSwap: isDeckLoadingSwap,
            onSplitEjectTap: { onSetGlassOpen(!appearance.glassOpen) },
            onSplitCustomiseTap: onToggleCustomise,
            onSplitFlipTap: onFlipTape,
            onSplitSettingsTap: onOpenSettings,
            safeAreaTop: safeAreaTop,
            form: .duoSplitRight,
            onCustomisePartTap: onCustomisePartTap
        )
        .accessibilityIdentifier("duoOpen.rightDeck")
    }

    // MARK: - Upright Top Horizontal Unibody Deck

    private func uprightTopHorizontalDeck(size: CGSize) -> some View {
        let form = OneTapePlayerForm.duoUprightTop
        let scale = max(0.01, min(size.width / form.canvas.width, size.height / form.canvas.height))
        let isLightChassis = OneTapeBodyFinish(appearance: appearance, artworkColor: artworkColor).brightness > 0.5
        let pocket = form.pocketFrame

        return ZStack(alignment: .topLeading) {
            // Native 669×475 unibody surface running all 15 Metal/GPU & painted finishes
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
                    OneTapeBodySurface(
                        appearance: appearance,
                        artworkColor: artworkColor,
                        artwork: artwork,
                        form: form
                    )
                }
            }
            .allowsHitTesting(false)

            // Recessed horizontal cassette bay aligned pixel-for-pixel to form.pocketFrame
            ZStack {
                RoundedRectangle(cornerRadius: 19.12, style: .continuous)
                    .fill(Color.black.opacity(0.86))
                    .frame(width: pocket.width, height: pocket.height)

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
                .rotation3DEffect(.degrees(isTapeFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
                .frame(width: pocket.width, height: pocket.height)
                .clipShape(RoundedRectangle(cornerRadius: 19.12, style: .continuous))
                .offset(y: isDeckLoadingSwap ? -28 : 0)
                .opacity(isDeckLoadingSwap ? 0.30 : 1.0)
                .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82), value: isDeckLoadingSwap)
            }
            .frame(width: pocket.width, height: pocket.height)
            .offset(x: pocket.minX, y: pocket.minY)
            .contentShape(RoundedRectangle(cornerRadius: 19.12, style: .continuous))
            .onTapGesture {
                if isCustomizing { onCustomisePartTap(.tape) }
                else { onTapFace() }
            }

            // Top mechanical counter rail aligned natively to 669×475
            OneTapeDuoDeckTopRail(
                positionSeconds: readout.positionSeconds,
                isPlaying: readout.isPlaying,
                isDoorOpen: appearance.glassOpen,
                isLoadingSwap: isDeckLoadingSwap,
                isCustomizing: isCustomizing,
                isTapeFlipped: isTapeFlipped,
                supportsFlip: appearance.tapeStyle.supports3DFlip,
                isLightChassis: isLightChassis,
                form: form,
                onEject: { onSetGlassOpen(!appearance.glassOpen) },
                onAccentCustomise: onToggleCustomise,
                onFlipTape: onFlipTape,
                onSettings: onOpenSettings
            )

            // Right-column playback mode switch + 3 CNC transport keys positioned natively
            OneTapePlaybackModeKey(
                mode: playbackMode,
                appearance: appearance,
                artworkColor: artworkColor,
                hitDiameter: max(OneTapePlaybackModeKey.visualDiameter, 44 / scale),
                quarterTurns: 0,
                action: onPlaybackMode
            )
            .position(form.modeKeyCenter)

            uprightTransportKey(.previous, scale: scale)
                .position(x: form.transportCenterX, y: form.transportCentersY[0])
            uprightTransportKey(.play, scale: scale)
                .position(x: form.transportCenterX, y: form.transportCentersY[1])
            uprightTransportKey(.next, scale: scale)
                .position(x: form.transportCenterX, y: form.transportCentersY[2])
        }
        .frame(width: form.canvas.width, height: form.canvas.height)
        .scaleEffect(scale)
        .frame(width: size.width, height: size.height)
        .accessibilityIdentifier("duoOpen.tape")
    }

    private func uprightTransportKey(_ action: OneTapeTransportAction, scale: CGFloat) -> some View {
        let engaged = readout.isPlaying || readout.isPreparing || trackChangeMotionRate != nil
        return OneTapeTransportKey(
            supportsHold: action != .play,
            hitDiameter: OneTapeTransportGeometry.hitDiameter(scale: scale),
            action: { onTransport(action) },
            onPressBegan: { if action == .play, !engaged { onPlayPressBegan() } },
            onHoldBegan: {
                if readout.hasTrack { onBeginWind(action == .previous ? -1 : 1) }
            },
            onHoldEnded: { onEndWind($0) },
            appearance: appearance,
            artworkColor: artworkColor,
            transportAction: action,
            isPlayKey: action == .play,
            illuminated: action == .play && engaged,
            quarterTurns: 0
        )
    }

    // MARK: - Center Hinge Seam

    private func centerVerticalHingeSeam(height: CGFloat) -> some View {
        ZStack {
            if windowShape.isDuoBook {
                LinearGradient(
                    colors: [.clear, .black.opacity(0.55), .black.opacity(0.75), .black.opacity(0.55), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 24, height: height)
            }
            HStack(spacing: 0) {
                Rectangle().fill(.black.opacity(0.82)).frame(width: 1)
                Rectangle().fill(.white.opacity(0.11)).frame(width: 0.6)
            }
            .frame(height: height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Coordinated Dual-Screen Tape Load Choreography

    private func performDeckSwap(collection: MusicCollection, trackIndex: Int?) {
        swapTask?.cancel()
        if reduceMotion {
            onSelectCollection(collection, trackIndex)
            return
        }
        let wasGlassClosed = !appearance.glassOpen
        if wasGlassClosed { onSetGlassOpen(true) }
        withAnimation(.easeIn(duration: 0.16)) {
            isDeckLoadingSwap = true
        }
        swapTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(210))
            guard !Task.isCancelled else { return }
            onSelectCollection(collection, trackIndex)
            try? await Task.sleep(for: .milliseconds(110))
            guard !Task.isCancelled else { return }
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.85)
            withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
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
