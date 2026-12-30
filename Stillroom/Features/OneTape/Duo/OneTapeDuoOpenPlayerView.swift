import SwiftUI
import UIKit

/// Unified folding unibody workstation for unfolded iPhone Duo (`951×669` Wide/Book
/// and `669×951` Upright):
/// - Runs ONE continuous Metal/GPU/painted/cover-blend body surface across BOTH halves
///   with symmetric `55 pt` outer corners and zero texture seam across the center hinge.
/// - Cuts TWO flush-aligned recessed bays (`companionBayFrame` + `pocketFrame`) framed
///   by identical 3D stepped molding bevels (`OneTapeBodyMoldOverlay`).
/// - Left/Bottom recessed bay hosts the `tape · tape`-style horizontal cassette spine
///   shelf (with red-orange active progress bar & 3D upright jewel-case / clamshell loader),
///   Stillroom's complete `OneTapeDisplay` suite, inline synced lyrics, and in-place Customiser.
/// - Right/Top bay hosts the 1:1 physical cassette deck, top mechanical odometer/LED/eject/
///   orange Customise rail, sliding glass door, 3D flip, and CNC transport column.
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
    @State private var leftMode: OneTapeDuoLeftMode = .shelf
    @State private var isSearching = false
    @State private var searchQuery = ""
    @State private var showPlaylists = false
    @State private var inspectedCollection: MusicCollection?
    @State private var inspectedOriginRect: CGRect = .zero
    @State private var inspectedOriginPitch: CGFloat = 0
    @State private var crateScrollID: String?
    @State private var isDeckLoadingSwap = false
    @State private var windingDirection = 0
    @State private var swapTask: Task<Void, Never>?

    private var form: OneTapePlayerForm {
        windowShape.isDuoUpright ? .duoUnibodyUpright : .duoUnibodyWide
    }

    private var isCustomizing: Bool { customizingTab != nil }

    private var isLightChassis: Bool {
        OneTapeBodyFinish(appearance: appearance, artworkColor: artworkColor).isLightChassis
    }

    private var activeReelRate: Double {
        if let rate = trackChangeMotionRate { return rate }
        if windingDirection != 0 { return Double(windingDirection) * OneTapeTransportRules.windingRate }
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

    private var companionHeaderRect: CGRect {
        let bay = form.companionBayFrame ?? CGRect(x: 18, y: 68, width: 441.5, height: 553.8)
        let y: CGFloat = windowShape.isDuoUpright ? 490.0 : 14.0
        return CGRect(x: bay.minX, y: y, width: bay.width, height: 42.0)
    }

    private var inspectorRegionRect: CGRect {
        if windowShape.isDuoUpright {
            return CGRect(x: 0, y: form.canvas.height * 0.5, width: form.canvas.width, height: form.canvas.height * 0.5)
        }
        return CGRect(x: 0, y: 0, width: form.canvas.width * 0.5, height: form.canvas.height)
    }

    var body: some View {
        GeometryReader { proxy in
            let scale = max(0.01, min(proxy.size.width / form.canvas.width,
                                      proxy.size.height / form.canvas.height))
            ZStack {
                Color.black.ignoresSafeArea()

                unibodyDeckCanvas(scale: scale)
                    .frame(width: form.canvas.width, height: form.canvas.height)
                    .scaleEffect(scale)
                    .position(x: proxy.size.width * 0.5, y: proxy.size.height * 0.5)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .onChange(of: isCustomizing) { _, active in
            if active { inspectedCollection = nil }
        }
        .onDisappear {
            swapTask?.cancel()
            swapTask = nil
            onBrowse(.ended)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("duoOpen.player")
    }

    // MARK: - Unified 1-Piece Folding Hardware Canvas

    private func unibodyDeckCanvas(scale: CGFloat) -> some View {
        let bay = form.companionBayFrame ?? CGRect(x: 18, y: 68, width: 441.5, height: 553.8)
        let headerRect = companionHeaderRect
        let inspectorRect = inspectorRegionRect

        return ZStack(alignment: .topLeading) {
            // 1. Continuous 1-piece body surface across BOTH halves (single Metal view, zero seam)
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
            .accessibilityHidden(true)

            // Long-press exposed unibody chassis bezel anywhere to jump straight into Body customiser
            if glassInteractionEnabled {
                Color.clear
                    .frame(width: form.canvas.width, height: form.canvas.height)
                    .contentShape(Rectangle())
                    .onLongPressGesture(minimumDuration: 0.45) {
                        onQuickCustomise(.body)
                    }
                    .accessibilityHidden(true)
            }

            // 2. Subtle machined center hinge crease (deepening softly in half-folded Book posture)
            hingeCreaseLayer

            // 3. Companion half coordinate space housing recessed bay + top adaptive header + 3D inspector
            ZStack(alignment: .topLeading) {
                // Top adaptive hardware bar aligned pixel-for-pixel on the unified chassis shoulder
                if !isCustomizing {
                    OneTapeDuoLeftHeaderBar(
                        mode: $leftMode,
                        isSearching: $isSearching,
                        searchQuery: $searchQuery,
                        showPlaylistToggle: !playlists.isEmpty && !albums.isEmpty,
                        showPlaylists: $showPlaylists,
                        isLightChassis: isLightChassis,
                        onInsights: onInsights,
                        onImport: onImport
                    )
                    .frame(width: headerRect.width, height: headerRect.height)
                    .offset(x: headerRect.minX - inspectorRect.minX, y: headerRect.minY - inspectorRect.minY)
                }

                // Recessed dark matte studio trough milled into the unibody shell
                recessedCompanionBay(size: bay.size)
                    .frame(width: bay.width, height: bay.height)
                    .offset(x: bay.minX - inspectorRect.minX, y: bay.minY - inspectorRect.minY)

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
                        originPitch: inspectedOriginPitch,
                        containerSize: inspectorRect.size,
                        onBeginDeckSwap: performDeckSwap,
                        onDismiss: { inspectedCollection = nil }
                    )
                    .id(inspected.id)
                    .zIndex(5)
                }
            }
            .frame(width: inspectorRect.width, height: inspectorRect.height, alignment: .topLeading)
            .coordinateSpace(name: "duoLeftStage")
            .offset(x: inspectorRect.minX, y: inspectorRect.minY)
            .zIndex(3)
            .accessibilityIdentifier("duoOpen.leftStage")

            // 4. Right (or Top) 1:1 recessed cassette pocket with glass door, 3D flip & swap drop-in
            cassettePocketLayer
                .zIndex(2)

            // 5. Mechanical odometer counter, active play LED, eject, orange customise & settings rail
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
            .zIndex(4)

            // 6. Right-column playback mode switch & 3 CNC transport keys
            OneTapePlaybackModeKey(
                mode: playbackMode,
                appearance: appearance,
                artworkColor: artworkColor,
                hitDiameter: max(OneTapePlaybackModeKey.visualDiameter, 44 / scale),
                quarterTurns: 0,
                action: onPlaybackMode
            )
            .position(form.modeKeyCenter)
            .zIndex(4)

            transportKey(.previous, y: form.transportCentersY[0], scale: scale).zIndex(4)
            transportKey(.play, y: form.transportCentersY[1], scale: scale).zIndex(4)
            transportKey(.next, y: form.transportCentersY[2], scale: scale).zIndex(4)

            // 7. Touch-to-customise hotspots on exposed unibody chassis, cassette bay & twin reels
            if let activeTab = customizingTab {
                unibodyCustomiseHotspots(activeTab: activeTab, companionBay: bay)
                    .zIndex(2.5)
            }
        }
    }

    // MARK: - Recessed Companion Bay Content

    private func recessedCompanionBay(size: CGSize) -> some View {
        let focalID = (leftMode == .shelf ? (crateScrollID ?? filteredCollections.first?.id) : nil)
        let ambientImage = focalID.flatMap { artworks[$0] } ?? artwork
        let atmosphere = OneTapeCasePalette(artwork: ambientImage).atmosphere
        return ZStack {
            // Deep anodized matte obsidian chamber + dynamic focal-crate ambient wash
            Color(white: 0.036)
            RadialGradient(
                colors: [atmosphere.opacity(0.62), .clear],
                center: .init(x: 0.5, y: 0.42),
                startRadius: 16,
                endRadius: max(size.width, size.height) * 0.72
            )
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.42), value: crateScrollID)
            .allowsHitTesting(false)

            if isCustomizing {
                leftCustomiserContent()
                    .frame(width: size.width, height: size.height)
                    .transition(.opacity)
            } else if leftMode == .shelf {
                OneTapeDuoSpineShelfView(
                    collections: filteredCollections,
                    artworks: artworks,
                    currentCollectionID: currentCollectionID,
                    inspectedCollectionID: inspectedCollection?.id,
                    inspectedOriginY: inspectedOriginRect.midY,
                    isPlaying: readout.isPlaying,
                    isActive: !isCustomizing && inspectedCollection == nil && glassInteractionEnabled,
                    tapeProgress: tapeProgress,
                    searchQuery: searchQuery,
                    isEmptyLibrary: albums.isEmpty && playlists.isEmpty,
                    scrollID: $crateScrollID,
                    onInspect: { collection, rect, pitch in
                        onBrowse(.ended)
                        inspectedOriginRect = rect
                        inspectedOriginPitch = pitch
                        inspectedCollection = collection
                    },
                    onLoadArtwork: onLoadArtwork,
                    onBrowse: onBrowse,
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

            // Realistic recessed cavity top/side inner shadow so the bay reads milled into the chassis
            VStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 10)
                Spacer(minLength: 0)
                LinearGradient(colors: [.clear, .black.opacity(0.32)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 8)
            }
            .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: 19.12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 19.12, style: .continuous)
                .strokeBorder(.black.opacity(0.65), lineWidth: 1.0)
                .allowsHitTesting(false)
        }
    }

    // MARK: - 1:1 Cassette Bay (Vertical in Wide, Horizontal in Upright)

    private var cassettePocketLayer: some View {
        let pocket = form.pocketFrame
        return Group {
            if form.isHorizontalPocket {
                ZStack {
                    RoundedRectangle(cornerRadius: 19.12, style: .continuous)
                        .fill(Color.black.opacity(0.88))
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
                }
                .contentShape(RoundedRectangle(cornerRadius: 19.12, style: .continuous))
                .onTapGesture {
                    if isCustomizing { onCustomisePartTap(.tape) }
                    else { onTapFace() }
                }
            } else {
                OneTapeCassette3DFlip(
                    isFlipped: isTapeFlipped,
                    isDarkShell: appearance.tapeStyle.usesLightInk,
                    reducedMotion: reduceMotion
                ) {
                    cassetteSideControl(side: .a)
                } back: {
                    cassetteSideControl(side: .b)
                }
            }
        }
        .frame(width: pocket.width, height: pocket.height)
        .offset(x: pocket.minX, y: pocket.minY)
        .offset(y: isDeckLoadingSwap ? -34 : 0)
        .scaleEffect(isDeckLoadingSwap ? 0.96 : 1.0)
        .opacity(isDeckLoadingSwap ? 0.28 : 1.0)
        .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82), value: isDeckLoadingSwap)
        .accessibilityIdentifier("duoOpen.rightDeck")
    }

    private func cassetteSideControl(side: OneTapeCassetteSide) -> some View {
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

    // MARK: - CNC Transport Keys & Hinge Crease

    private var playKeyEngaged: Bool {
        readout.isPlaying || readout.isPreparing || trackChangeMotionRate != nil
    }

    private func transportKey(_ action: OneTapeTransportAction, y: CGFloat, scale: CGFloat) -> some View {
        OneTapeTransportKey(
            supportsHold: action != .play,
            hitDiameter: OneTapeTransportGeometry.hitDiameter(scale: scale),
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
        .position(x: form.transportCenterX, y: y)
        .accessibilityIdentifier(action == .play ? "tape.play" : action == .previous ? "tape.previous" : "tape.next")
    }

    @ViewBuilder
    private var hingeCreaseLayer: some View {
        if windowShape.isDuoUpright {
            ZStack {
                if windowShape.isDuoBook {
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.32), .black.opacity(0.50), .black.opacity(0.32), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(width: form.canvas.width, height: 22)
                }
                VStack(spacing: 0) {
                    Rectangle().fill(.black.opacity(0.38)).frame(height: 1)
                    Rectangle().fill(.white.opacity(isLightChassis ? 0.34 : 0.11)).frame(height: 0.7)
                }
                .frame(width: form.canvas.width)
            }
            .position(x: form.canvas.width * 0.5, y: form.canvas.height * 0.5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        } else {
            ZStack {
                if windowShape.isDuoBook {
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.36), .black.opacity(0.56), .black.opacity(0.36), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 24, height: form.canvas.height)
                }
                HStack(spacing: 0) {
                    Rectangle().fill(.black.opacity(0.42)).frame(width: 1)
                    Rectangle().fill(.white.opacity(isLightChassis ? 0.36 : 0.12)).frame(width: 0.7)
                }
                .frame(height: form.canvas.height)
            }
            .position(x: form.canvas.width * 0.5, y: form.canvas.height * 0.5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    // MARK: - Unibody Touch-to-Customise Hotspots

    private func unibodyCustomiseHotspots(activeTab: OneTapeCustomizationTab, companionBay: CGRect) -> some View {
        let pocket = form.pocketFrame
        return ZStack(alignment: .topLeading) {
            // Outer exposed chassis taps switch to Body tab (excluding the recessed customiser bay)
            Color.clear
                .frame(width: form.canvas.width, height: form.canvas.height)
                .contentShape(
                    Rectangle()
                )
                .onTapGesture { onCustomisePartTap(.body) }

            // Cassette shell tap toggles Tape / Print
            RoundedRectangle(cornerRadius: 19.12, style: .continuous)
                .fill(Color.clear)
                .contentShape(RoundedRectangle(cornerRadius: 19.12, style: .continuous))
                .frame(width: pocket.width, height: pocket.height)
                .offset(x: pocket.minX, y: pocket.minY)
                .onTapGesture {
                    onCustomisePartTap(activeTab == .tape ? .print : .tape)
                }

            // Twin reel hubs jump straight to Reel tab
            ForEach(Array([form.supplyHub, form.takeupHub].enumerated()), id: \.offset) { _, center in
                Circle()
                    .fill(Color.clear)
                    .frame(width: 96, height: 96)
                    .contentShape(Circle())
                    .position(center)
                    .onTapGesture { onCustomisePartTap(.reel) }
            }
        }
        .frame(width: form.canvas.width, height: form.canvas.height, alignment: .topLeading)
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
