import SwiftUI

/// Equatable trigger ensuring lyrics reload whenever LCD/sheet visibility,
/// track selection, imported local lyrics content, or Navidrome client state changes.
struct OneTapeLyricsLoadTrigger: Equatable {
    let active: Bool
    let trackID: String
    let localLyrics: String
    let hasRemoteClient: Bool
}

extension OneTapeRoot {
    var needsLyrics: Bool {
        store.panel == .lyrics
            || store.appearance.screenStyle.resolvedStyle == .lyrics
            || (store.presentation.customizationVisible && store.customizationTab == .screen)
    }

    var lyricsLoadTrigger: OneTapeLyricsLoadTrigger {
        let track = music.player.currentTrack
        return OneTapeLyricsLoadTrigger(
            active: needsLyrics,
            trackID: track?.id ?? "",
            localLyrics: track?.lyrics ?? "",
            hasRemoteClient: music.hasActiveRemoteClient
        )
    }

    func toggleInkMode(_ drawing: OneTapeCustomDrawing) {
        let next: OneTapeDrawingInkMode = drawing.inkMode == .tapeInk ? .originalColors : .tapeInk
        drawingStore.updateInkMode(id: drawing.id, inkMode: next)
    }

    func deleteDrawing(_ drawing: OneTapeCustomDrawing) {
        drawingStore.deleteDrawing(id: drawing.id)
        if store.appearance.customDrawingID == drawing.id {
            store.appearance.clearCustomDrawingSelection()
        }
    }

    func reprintArtwork(_ artwork: OneTapeCustomArtwork) {
        do {
            let reprinted = try artworkStore.reprintArtwork(id: artwork.id, for: store.appearance.tapeStyle)
            store.appearance.selectCustomArtwork(reprinted.id)
        } catch {
            drawingOperationNotice = error.localizedDescription
        }
    }

    func deleteArtwork(_ artwork: OneTapeCustomArtwork) {
        artworkStore.deleteArtwork(id: artwork.id)
        if store.appearance.customArtworkID == artwork.id {
            store.appearance.clearCustomArtworkSelection()
        }
    }

    func playInsightAlbum(_ albumKey: String) {
        let tracksByID = Dictionary(music.player.libraryTracks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        if let collection = music.albums.first(where: { album in
            if let firstID = album.trackIDs.first, let track = tracksByID[firstID], track.albumKey == albumKey {
                return true
            }
            return (album.title + "\u{001F}" + album.subtitle) == albumKey
        }) {
            music.selectTrack(in: collection, startAt: collection.trackIDs.first, shuffle: false)
            withAnimation(menuAnimation) { store.navigate(to: .player) }
            return
        }
        let matching = music.player.libraryTracks.filter { $0.albumKey == albumKey }
        if let first = matching.first {
            music.player.choose(first, in: matching, autoplay: true)
            withAnimation(menuAnimation) { store.navigate(to: .player) }
        }
    }

    func playInsightTrack(_ trackID: String) {
        if let collection = music.albums.first(where: { $0.trackIDs.contains(trackID) }) {
            music.selectTrack(in: collection, startAt: trackID, shuffle: false)
            withAnimation(menuAnimation) { store.navigate(to: .player) }
            return
        }
        if let track = music.player.libraryTracks.first(where: { $0.id == trackID }) {
            music.player.choose(track, in: music.player.libraryTracks, autoplay: true)
            withAnimation(menuAnimation) { store.navigate(to: .player) }
        }
    }

    func playImportedTracks(_ trackIDs: [String]) {
        guard let firstID = trackIDs.first else { return }
        store.panel = nil
        if let collection = music.albums.first(where: { $0.trackIDs.contains(firstID) }) {
            music.selectTrack(in: collection, startAt: firstID, shuffle: false)
            withAnimation(menuAnimation) { store.navigate(to: .player) }
            return
        }
        let byID = Dictionary(music.player.libraryTracks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let imported = trackIDs.compactMap { byID[$0] }
        if let first = imported.first {
            music.player.choose(first, in: imported, autoplay: true)
            withAnimation(menuAnimation) { store.navigate(to: .player) }
        }
    }
}
