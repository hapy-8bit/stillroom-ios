import SwiftUI
import UIKit

/// Secondary pane inside Apple's iOS 27.1+ `ArrangementView` on iPhone Duo:
/// houses the adaptive companion header (`磁带架 | 副屏 | 歌词`, search, insights, import),
/// the flush recessed dark studio trough containing Stillroom's original 3D flipping
/// Cassette Crate (`OneTapeCrateView`), Precision Companion Display (`OneTapeDisplay`),
/// Inline Synced Lyrics, or In-Place Studio Customiser, plus the 3D Case Inspector
/// strictly contained inside this pane (never straddling the center `.division` fold).
struct OneTapeDuoSecondaryCompanionPane<CustomiserContent: View>: View {
    let appearance: OneTapeAppearance
    let readout: OneTapePlaybackReadout
    let lyricsState: OneTapeLyricsState
    let artwork: UIImage?
    let artworkColor: OneTapeTransportMaterial.RGB?
    let visualization: AudioVisualizationSignal?
    let tapeProgress: Double
    let albums: [MusicCollection]
    let playlists: [MusicCollection]
    let libraryTracks: [Track]
    let queueTracks: [Track]
    let artworks: [String: UIImage]
    let currentCollectionID: String?
    let isCustomizing: Bool
    let glassInteractionEnabled: Bool
    let splitAxis: Axis
    let isLightChassis: Bool
    let onBeginDeckSwap: (MusicCollection, Int?) -> Void
    let onSelectQueueTrack: (Track) -> Void
    let onLoadArtwork: (MusicCollection) -> Void
    let onBrowse: (OneTapeLibraryBrowseEvent) -> Void
    let onSeek: (TimeInterval) -> Void
    let onCycleScreen: () -> Void
    let onOpenScreenCustomise: () -> Void
    let onPinLyricsToLCD: () -> Void
    let onRequestLyrics: () -> Void
    let onInsights: () -> Void
    let onImport: () -> Void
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

    private var isHorizontalSplit: Bool { splitAxis == .horizontal }
    private var isDarkShell: Bool { !isLightChassis }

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
            let reserved = OneTapeDuoReservedRegionReader.snapshot(from: proxy)
            let topAvoid = reserved.topBarHorizontalAvoidance(
                in: size,
                barTopY: 14,
                barHeight: 42,
                baseInset: 16,
                clearanceGap: 12
            )
            let foldPad = reserved.divisionEdgePadding(for: splitAxis, isFirstPane: false, minimumEdgeInset: 14)

            let topPadding: CGFloat = isHorizontalSplit
                ? max(14, reserved.containerMargins.top * 0.4)
                : max(12, foldPad)
            let bottomPadding: CGFloat = isHorizontalSplit
                ? max(44, reserved.containerMargins.bottom + 14)
                : max(30, reserved.containerMargins.bottom + 12)
            let leadingPad: CGFloat = isHorizontalSplit
                ? max(foldPad + 8, 22, topAvoid.leading)
                : max(22, topAvoid.leading)
            let trailingPad: CGFloat = max(20, topAvoid.trailing)

            let availableBayW = max(100, size.width - leadingPad - trailingPad)
            let availableBayH = max(100, size.height - topPadding - bottomPadding - (isCustomizing ? 0 : 54))
            // Match Primary's 1:1 553.8pt cassette bay height in horizontal split so top
            // and bottom edges of both recessed chambers align pixel-for-pixel across the fold.
            let matchedBayH = isHorizontalSplit ? min(availableBayH, 553.8) : availableBayH

            ZStack {
                VStack(spacing: 12) {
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
                        .frame(height: 42)
                        .padding(.leading, leadingPad)
                        .padding(.trailing, trailingPad)
                    }

                    recessedBay(baySize: CGSize(width: availableBayW, height: matchedBayH))
                        .frame(width: availableBayW, height: matchedBayH)
                        .frame(height: availableBayH, alignment: .center)
                        .padding(.leading, leadingPad)
                        .padding(.trailing, trailingPad)
                }
                .padding(.top, topPadding)
                .padding(.bottom, bottomPadding)
                .frame(width: size.width, height: size.height, alignment: .top)

                // 3D Upright Jewel-Case Inspector strictly bounded inside Secondary pane
                // (never straddling the center `.division` fold per Apple iPhone Duo HIG).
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
                        containerSize: size,
                        slideDirection: isHorizontalSplit ? .towardLeading : .towardTop,
                        onBeginDeckSwap: onBeginDeckSwap,
                        onDismiss: { inspectedCollection = nil }
                    )
                    .id(inspected.id)
                    .zIndex(5)
                }
            }
            .frame(width: size.width, height: size.height)
            .coordinateSpace(name: "duoLeftStage")
        }
        .onChange(of: isCustomizing) { _, active in
            if active { inspectedCollection = nil }
        }
        .onDisappear {
            onBrowse(.ended)
        }
        .accessibilityIdentifier("duoOpen.leftStage")
    }

    // MARK: - Machined Recessed Dark Studio Trough

    private func recessedBay(baySize: CGSize) -> some View {
        let focalID = (leftMode == .shelf ? (crateScrollID ?? filteredCollections.first?.id) : nil)
        let ambientImage = focalID.flatMap { artworks[$0] } ?? artwork
        let atmosphere = OneTapeCasePalette(artwork: ambientImage).atmosphere
        let cornerRadius: CGFloat = 19.12

        return ZStack {
            Color(white: 0.036)
            RadialGradient(
                colors: [atmosphere.opacity(0.62), .clear],
                center: .init(x: 0.5, y: 0.42),
                startRadius: 16,
                endRadius: max(baySize.width, baySize.height) * 0.72
            )
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.42), value: crateScrollID)
            .allowsHitTesting(false)

            if isCustomizing {
                leftCustomiserContent()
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
                    onOpenScreenCustomise: onOpenScreenCustomise,
                    onSelectQueueTrack: onSelectQueueTrack,
                    onSeek: onSeek,
                    onPinLyricsToLCD: onPinLyricsToLCD,
                    onRequestLyrics: onRequestLyrics
                )
            }

            // Recessed top/bottom inner cavity shadow so the trough sits physically sunk in the chassis
            VStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(0.54), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 10)
                Spacer(minLength: 0)
                LinearGradient(colors: [.clear, .black.opacity(0.32)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 8)
            }
            .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            OneTapeRecessedBayBevelOverlay(cornerRadius: cornerRadius, isDarkShell: isDarkShell)
        }
    }
}
