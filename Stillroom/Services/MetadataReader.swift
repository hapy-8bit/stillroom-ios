import AVFoundation
import Foundation

struct LocalMetadataReadResult: Sendable {
    var track: Track
    var artworkNotice: String?
}

enum MetadataReader {
    static func read(_ url: URL, id: String, originalName: String, directory: URL) async throws -> Track {
        try await readForPreview(url, id: id, originalName: originalName, directory: directory).track
    }

    static func readForPreview(_ url: URL, id: String, originalName: String,
                               directory: URL, fallbackAlbum: String? = nil) async throws -> LocalMetadataReadResult {
        let asset = AVURLAsset(url: url)
        let playable = try await asset.load(.isPlayable)
        let duration = try await asset.load(.duration).seconds
        guard playable, duration.isFinite, duration > 0 else { throw LibraryError.missingAudio }
        let defaultAlbum = fallbackAlbum?.nonEmpty ?? originalName
        var track = Track(id: id, title: originalName, artist: "未知艺术家", album: defaultAlbum,
                          audioFile: url.lastPathComponent, palette: .local, duration: duration,
                          lyrics: "", isDemo: false, isLyricDemo: false)
        var hasTitleTag = false
        var hasArtistTag = false
        var hasAlbumTag = false
        let common = (try? await asset.load(.commonMetadata)) ?? []
        let metadata = (try? await asset.load(.metadata)) ?? common
        for item in common {
            switch item.commonKey {
            case .commonKeyTitle:
                if let value = (try? await item.load(.stringValue))?.nonEmpty { track.title = value; hasTitleTag = true }
            case .commonKeyArtist:
                if let value = (try? await item.load(.stringValue))?.nonEmpty { track.artist = value; hasArtistTag = true }
            case .commonKeyAlbumName:
                if let value = (try? await item.load(.stringValue))?.nonEmpty { track.album = value; hasAlbumTag = true }
            default: break
            }
        }
        for item in metadata {
            switch item.identifier {
            case .id3MetadataBand, .iTunesMetadataAlbumArtist:
                track.albumArtist = (try? await item.load(.stringValue))?.nonEmpty ?? track.albumArtist
            case .id3MetadataTrackNumber, .iTunesMetadataTrackNumber:
                track.trackNumber = await position(item) ?? track.trackNumber
            case .id3MetadataPartOfASet, .iTunesMetadataDiscNumber:
                track.discNumber = await position(item) ?? track.discNumber
            default: break
            }
        }
        let artworkItem = findArtworkItem(common: common, metadata: metadata)
        // Supplement missing tags or embedded artwork from native FLAC / WAV / AIFF headers
        // whenever AVURLAsset omits Vorbis comments, FLAC picture blocks, or RIFF/AIFF chunks.
        let needsFallback = !hasTitleTag || !hasArtistTag || !hasAlbumTag
            || track.albumArtist == nil || track.trackNumber == nil || artworkItem == nil
        let losslessFallback = needsFallback ? LosslessMetadataFallback.read(url: url) : nil
        if let losslessFallback {
            if !hasTitleTag, let title = losslessFallback.title { track.title = title }
            if !hasArtistTag, let artist = losslessFallback.artist { track.artist = artist }
            if !hasAlbumTag, let album = losslessFallback.album { track.album = album }
            if track.albumArtist == nil { track.albumArtist = losslessFallback.albumArtist }
            if track.trackNumber == nil { track.trackNumber = losslessFallback.trackNumber }
            if track.discNumber == nil { track.discNumber = losslessFallback.discNumber }
        }
        // A damaged optional image never invalidates playable music. Its
        // explicit preview/result notice offers a later album-cover repair.
        var result = LocalMetadataReadResult(track: track)
        var embeddedBytes: Data?
        if let artworkItem {
            embeddedBytes = await extractArtworkData(from: artworkItem)
        }
        if embeddedBytes == nil {
            embeddedBytes = losslessFallback?.artworkData
        }
        if let embeddedBytes {
            do {
                let filename = id + ".jpg"
                try CoverImportAdapter.normalize(data: embeddedBytes, destination: directory.appendingPathComponent(filename))
                result.track.artworkFile = filename
            } catch {
                result.artworkNotice = "内嵌封面未能读取或保存；音乐仍可导入，稍后可添加专辑封面。"
            }
        } else if artworkItem != nil {
            result.artworkNotice = "内嵌封面未能读取或保存；音乐仍可导入，稍后可添加专辑封面。"
        }
        return result
    }

    private static func findArtworkItem(common: [AVMetadataItem], metadata: [AVMetadataItem]) -> AVMetadataItem? {
        if let item = common.first(where: { $0.commonKey == .commonKeyArtwork }) { return item }
        let artworkIDs: Set<AVMetadataIdentifier> = [
            .id3MetadataAttachedPicture,
            .iTunesMetadataCoverArt,
            .quickTimeMetadataArtwork
        ]
        return metadata.first { item in
            guard let id = item.identifier else { return false }
            return artworkIDs.contains(id)
        }
    }

    private static func extractArtworkData(from item: AVMetadataItem) async -> Data? {
        if let data = try? await item.load(.dataValue), !data.isEmpty { return data }
        if let raw = try? await item.load(.value) {
            if let data = raw as? Data, !data.isEmpty { return data }
            if let dict = raw as? [AnyHashable: Any], let data = dict["data"] as? Data, !data.isEmpty {
                return data
            }
        }
        return nil
    }

    private static func position(_ item: AVMetadataItem) async -> Int? {
        if let value = LocalAudioMetadata.position(text: try? await item.load(.stringValue)) { return value }
        if let number = try? await item.load(.numberValue), number.intValue > 0 { return number.intValue }
        return LocalAudioMetadata.iTunesPosition(data: try? await item.load(.dataValue))
    }
}

private extension String {
    var nonEmpty: String? { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self }
}
