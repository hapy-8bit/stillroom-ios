import SwiftUI
import UIKit

/// Left (Horizontal Wide/Book) / Top (Vertical Upright/Laptop) companion pane inside
/// Apple's iOS 27.1+ `ArrangementView` on iPhone Duo (Scheme A):
/// - Zero top toolbar and zero recessed black hole: the continuous unibody chassis
///   material flows directly underneath the full-height 3D flipping Cassette Crate
///   (`OneTapeCrateView`), giving 1:1 optical mass parity with the adjacent cassette deck.
/// - Whisper-light floating bottom Liquid Glass dock switches `磁带架 | 副屏 | 歌词`,
///   opens search/import, and reaches Insights & Playlists without cluttering the top edge.
/// - Companion Display, Inline Lyrics, and In-Place Customiser sit inside sleek frosted
///   studio cards so text and LCD readouts remain razor-sharp over all 27 finishes.
/// - 3D Case Inspector stays strictly within this pane (never straddling `.division`),
///   sliding loaded tapes rightward (Wide) or downward (Upright) across the fold into the deck.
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
    let onBeginDeckSwap: (MusicCollection, Int?, CGRect) -> Void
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

    private var filteredCollections: [MusicCollection] {
        let base = (showPlaylists && !playlists.isEmpty) ? playlists : (albums.isEmpty ? playlists : albums)
        let needle = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return base }
        return base.filter { item in
            item.title.localizedCaseInsensitiveContains(needle)
                || item.subtitle.localizedCaseInsensitiveContains(needle)
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let reserved = OneTapeDuoReservedRegionReader.snapshot(from: proxy)
            let foldPad = reserved.divisionEdgePadding(for: splitAxis, isFirstPane: true, minimumEdgeInset: 14)

            let bottomDockPad: CGFloat = isHorizontalSplit
                ? max(22, reserved.containerMargins.bottom + 8)
                : max(14, foldPad)

            ZStack {
                if isCustomizing {
                    // Floating studio card for live customization — keeps surrounding unibody visible
                    leftCustomiserContent()
                        .background(Color(white: 0.05).opacity(0.88))
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(.white.opacity(isLightChassis ? 0.45 : 0.14), lineWidth: 0.9)
                        }
                        .shadow(color: .black.opacity(isLightChassis ? 0.22 : 0.50), radius: 20, y: 8)
                        .padding(.leading, max(18, reserved.containerMargins.leading + 8))
                        .padding(.trailing, isHorizontalSplit ? max(foldPad + 4, 18) : max(18, reserved.containerMargins.trailing + 8))
                        .padding(.top, max(20, reserved.containerMargins.top * 0.5))
                        .padding(.bottom, isHorizontalSplit ? max(24, reserved.containerMargins.bottom + 8) : max(foldPad + 4, 16))
                        .transition(.opacity)
                } else if leftMode == .shelf {
                    // Scheme A: Full-height 3D flipping Cassette Crate floating directly on the unibody finish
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
                        isLightChassis: isLightChassis,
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
                    .frame(width: size.width, height: size.height)
                } else {
                    // Companion Display / Synced Lyrics framed cleanly inside an adaptive frosted studio card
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
                    .padding(.vertical, 8)
                    .background(Color(white: 0.045).opacity(0.84))
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(.white.opacity(isLightChassis ? 0.42 : 0.14), lineWidth: 0.85)
                    }
                    .shadow(color: .black.opacity(isLightChassis ? 0.22 : 0.48), radius: 22, y: 10)
                    .padding(.leading, max(22, reserved.containerMargins.leading + 8))
                    .padding(.trailing, isHorizontalSplit ? max(foldPad + 6, 22) : max(22, reserved.containerMargins.trailing + 8))
                    .padding(.top, isHorizontalSplit ? 57.6 : max(20, reserved.containerMargins.top * 0.5))
                    .padding(.bottom, bottomDockPad + 54)
                }

                // Minimal floating bottom Liquid Glass dock (the sole persistent chrome on this half)
                if !isCustomizing && inspectedCollection == nil {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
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
                        .padding(.horizontal, 16)
                        .padding(.bottom, bottomDockPad)
                    }
                    .zIndex(3)
                }

                // 3D Upright Jewel-Case Inspector strictly bounded inside this pane
                if let inspected = inspectedCollection, !isCustomizing {
                    let lookup = Dictionary(libraryTracks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                    let inspectedTracks = inspected.trackIDs.compactMap { lookup[$0] }
                    OneTapeDuoCaseInspectorOverlay(
                        appearance: appearance,
                        collection: inspected,
                        tracks: inspectedTracks,
                        artwork: artworks[inspected.id],
                        currentTrackID: readout.trackID,
                        isCurrentCollection: inspected.id == currentCollectionID,
                        isPlaying: readout.isPlaying,
                        originRect: inspectedOriginRect,
                        originPitch: inspectedOriginPitch,
                        containerSize: size,
                        slideDirection: isHorizontalSplit ? .towardTrailing : .towardBottom,
                        isLightChassis: isLightChassis,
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
}
