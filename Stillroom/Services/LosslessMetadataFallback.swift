import CoreFoundation
import Foundation

/// Parsed metadata extracted directly from FLAC / WAV / AIFF binary headers.
/// Serves as a lossless fallback whenever AVURLAsset omits Vorbis comments,
/// FLAC `METADATA_BLOCK_PICTURE`, WAV `LIST/INFO`, or embedded `ID3 ` chunks.
struct LosslessMetadataFallbackResult: Sendable {
    var title: String?
    var artist: String?
    var album: String?
    var albumArtist: String?
    var trackNumber: Int?
    var discNumber: Int?
    var artworkData: Data?
    var lyrics: String?
}

/// Bounded streaming parser that seeks past audio payloads (`data` / `SSND`)
/// without loading multi-hundred-megabyte lossless files into memory.
enum LosslessMetadataFallback {
    private static let maxTextBlockBytes = 2 * 1_048_576
    private static let maxArtworkBlockBytes = 16 * 1_048_576
    private static let maxBlocks = 128

    static func read(url: URL) -> LosslessMetadataFallbackResult? {
        guard url.isFileURL, let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let fileSize = try? handle.seekToEnd(), fileSize >= 12 else { return nil }
        guard (try? handle.seek(toOffset: 0)) != nil,
              let magic = try? handle.read(upToCount: 4), magic.count == 4 else { return nil }
        switch String(decoding: magic, as: UTF8.self) {
        case "fLaC":
            return parseFLAC(handle: handle, fileSize: fileSize)
        case "RIFF":
            return parseWAV(handle: handle, fileSize: fileSize)
        case "FORM":
            return parseAIFF(handle: handle, fileSize: fileSize)
        default:
            return nil
        }
    }

    // MARK: - FLAC (Vorbis Comments + METADATA_BLOCK_PICTURE)

    private static func parseFLAC(handle: FileHandle, fileSize: UInt64) -> LosslessMetadataFallbackResult? {
        var result = LosslessMetadataFallbackResult()
        var foundFrontCover = false
        var offset: UInt64 = 4
        for _ in 0..<maxBlocks {
            guard offset + 4 <= fileSize else { break }
            guard (try? handle.seek(toOffset: offset)) != nil,
                  let header = try? handle.read(upToCount: 4), header.count == 4 else { break }
            let isLast = (header[0] & 0x80) != 0
            let blockType = header[0] & 0x7F
            let length = Int(header[1]) << 16 | Int(header[2]) << 8 | Int(header[3])
            let payloadStart = offset + 4
            let nextOffset = payloadStart + UInt64(length)
            guard nextOffset <= fileSize else { break }

            if blockType == 4, length > 0, length <= maxTextBlockBytes,
               let payload = try? handle.read(upToCount: length), payload.count == length {
                parseVorbisComments(payload, into: &result)
            } else if blockType == 6, length > 32, length <= maxArtworkBlockBytes, !foundFrontCover,
                      let payload = try? handle.read(upToCount: length), payload.count == length {
                if let (pictureType, imageData) = parseFLACPicture(payload) {
                    if pictureType == 3 {
                        result.artworkData = imageData
                        foundFrontCover = true
                    } else if result.artworkData == nil {
                        result.artworkData = imageData
                    }
                }
            }
            offset = nextOffset
            if isLast { break }
        }
        return result.hasAnyValue ? result : nil
    }

    private static func parseVorbisComments(_ data: Data, into result: inout LosslessMetadataFallbackResult) {
        var cursor = 0
        guard let vendorLen = readUInt32LE(data, at: cursor) else { return }
        cursor += 4
        guard vendorLen <= data.count - cursor else { return }
        cursor += Int(vendorLen)
        guard let count = readUInt32LE(data, at: cursor) else { return }
        cursor += 4
        let limit = min(Int(count), 512)
        for _ in 0..<limit {
            guard let len = readUInt32LE(data, at: cursor) else { break }
            cursor += 4
            guard len <= data.count - cursor else { break }
            let slice = data[cursor..<(cursor + Int(len))]
            cursor += Int(len)
            let entry = String(decoding: slice, as: UTF8.self)
            guard let eq = entry.firstIndex(of: "=") else { continue }
            let key = entry[..<eq].trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            let value = entry[entry.index(after: eq)...].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            switch key {
            case "TITLE": result.title = result.title ?? value
            case "ARTIST": result.artist = result.artist ?? value
            case "ALBUM": result.album = result.album ?? value
            case "ALBUMARTIST", "ALBUM_ARTIST", "ALBUM ARTIST":
                result.albumArtist = result.albumArtist ?? value
            case "TRACKNUMBER":
                result.trackNumber = result.trackNumber ?? LocalAudioMetadata.position(text: value)
            case "DISCNUMBER":
                result.discNumber = result.discNumber ?? LocalAudioMetadata.position(text: value)
            case "SYNCEDLYRICS":
                result.lyrics = value
            case "LYRICS", "UNSYNCEDLYRICS":
                result.lyrics = result.lyrics ?? value
            default: break
            }
        }
    }

    private static func parseFLACPicture(_ data: Data) -> (UInt32, Data)? {
        var cursor = 0
        guard let pictureType = readUInt32BE(data, at: cursor) else { return nil }
        cursor += 4
        guard let mimeLen = readUInt32BE(data, at: cursor),
              mimeLen <= data.count - (cursor + 4) else { return nil }
        cursor += 4 + Int(mimeLen)
        guard let descLen = readUInt32BE(data, at: cursor),
              descLen <= data.count - (cursor + 4) else { return nil }
        cursor += 4 + Int(descLen)
        guard cursor + 20 <= data.count else { return nil }
        cursor += 16 // width, height, depth, indexed colors
        guard let imageLen = readUInt32BE(data, at: cursor), imageLen > 0,
              Int(imageLen) <= data.count - (cursor + 4) else { return nil }
        cursor += 4
        return (pictureType, Data(data[cursor..<(cursor + Int(imageLen))]))
    }

    // MARK: - WAV (RIFF LIST/INFO + embedded ID3 chunk)

    private static func parseWAV(handle: FileHandle, fileSize: UInt64) -> LosslessMetadataFallbackResult? {
        guard (try? handle.seek(toOffset: 8)) != nil,
              let formType = try? handle.read(upToCount: 4),
              String(decoding: formType, as: UTF8.self) == "WAVE" else { return nil }
        var result = LosslessMetadataFallbackResult()
        var offset: UInt64 = 12
        for _ in 0..<maxBlocks {
            guard offset + 8 <= fileSize else { break }
            guard (try? handle.seek(toOffset: offset)) != nil,
                  let header = try? handle.read(upToCount: 8), header.count == 8 else { break }
            let chunkID = String(decoding: header.prefix(4), as: UTF8.self)
            let chunkSize = UInt64(readUInt32LE(header, at: 4) ?? 0)
            let payloadStart = offset + 8
            let paddedSize = chunkSize + (chunkSize & 1)
            guard payloadStart + chunkSize <= fileSize else { break }

            if chunkID == "LIST", chunkSize >= 4, chunkSize <= UInt64(maxTextBlockBytes),
               let payload = try? handle.read(upToCount: Int(chunkSize)), payload.count == Int(chunkSize),
               String(decoding: payload.prefix(4), as: UTF8.self) == "INFO" {
                parseRIFFInfo(Data(payload.dropFirst(4)), into: &result)
            } else if (chunkID == "id3 " || chunkID == "ID3 "),
                      chunkSize >= 10, chunkSize <= UInt64(maxArtworkBlockBytes),
                      let payload = try? handle.read(upToCount: Int(chunkSize)), payload.count == Int(chunkSize) {
                parseID3v2(payload, into: &result)
            }
            let next = payloadStart + paddedSize
            guard next > offset else { break }
            offset = next
        }
        return result.hasAnyValue ? result : nil
    }

    private static func parseRIFFInfo(_ data: Data, into result: inout LosslessMetadataFallbackResult) {
        var cursor = 0
        while cursor + 8 <= data.count {
            let tag = String(decoding: data[cursor..<(cursor + 4)], as: UTF8.self)
            let size = Int(readUInt32LE(data, at: cursor + 4) ?? 0)
            cursor += 8
            guard size >= 0, cursor + size <= data.count else { break }
            let slice = Data(data[cursor..<(cursor + size)])
            cursor += size + (size & 1)
            guard let text = decodeLegacyText(slice)?.nonEmptyTrimmed else { continue }
            switch tag {
            case "INAM": result.title = result.title ?? text
            case "IART": result.artist = result.artist ?? text
            case "IPRD": result.album = result.album ?? text
            case "IAAR": result.albumArtist = result.albumArtist ?? text
            case "ITRK", "IPRT":
                result.trackNumber = result.trackNumber ?? LocalAudioMetadata.position(text: text)
            default: break
            }
        }
    }

    // MARK: - AIFF / AIFC (NAME / AUTH + embedded ID3 chunk)

    private static func parseAIFF(handle: FileHandle, fileSize: UInt64) -> LosslessMetadataFallbackResult? {
        guard (try? handle.seek(toOffset: 8)) != nil,
              let formType = try? handle.read(upToCount: 4),
              ["AIFF", "AIFC"].contains(String(decoding: formType, as: UTF8.self)) else { return nil }
        var result = LosslessMetadataFallbackResult()
        var offset: UInt64 = 12
        for _ in 0..<maxBlocks {
            guard offset + 8 <= fileSize else { break }
            guard (try? handle.seek(toOffset: offset)) != nil,
                  let header = try? handle.read(upToCount: 8), header.count == 8 else { break }
            let chunkID = String(decoding: header.prefix(4), as: UTF8.self)
            let chunkSize = UInt64(readUInt32BE(header, at: 4) ?? 0)
            let payloadStart = offset + 8
            let paddedSize = chunkSize + (chunkSize & 1)
            guard payloadStart + chunkSize <= fileSize else { break }

            if (chunkID == "NAME" || chunkID == "AUTH"), chunkSize > 0, chunkSize <= 8_192,
               let payload = try? handle.read(upToCount: Int(chunkSize)), payload.count == Int(chunkSize),
               let text = decodeLegacyText(payload)?.nonEmptyTrimmed {
                if chunkID == "NAME" { result.title = result.title ?? text }
                else { result.artist = result.artist ?? text }
            } else if (chunkID == "ID3 " || chunkID == "id3 "),
                      chunkSize >= 10, chunkSize <= UInt64(maxArtworkBlockBytes),
                      let payload = try? handle.read(upToCount: Int(chunkSize)), payload.count == Int(chunkSize) {
                parseID3v2(payload, into: &result)
            }
            let next = payloadStart + paddedSize
            guard next > offset else { break }
            offset = next
        }
        return result.hasAnyValue ? result : nil
    }

    // MARK: - Shared ID3v2.3 / ID3v2.4 Chunk Parser

    private static func parseID3v2(_ data: Data, into result: inout LosslessMetadataFallbackResult) {
        guard data.count >= 10,
              data[0] == 0x49, data[1] == 0x44, data[2] == 0x33 else { return }
        let version = data[3]
        guard version == 3 || version == 4 else { return }
        let flags = data[5]
        let tagSize = readSyncSafe32(data, at: 6)
        let tagEnd = min(data.count, 10 + tagSize)
        var cursor = 10
        if (flags & 0x40) != 0, cursor + 4 <= tagEnd {
            let extSize = version == 4
                ? readSyncSafe32(data, at: cursor)
                : Int(readUInt32BE(data, at: cursor) ?? 0) + 4
            cursor += max(4, extSize)
        }
        var foundFrontCover = result.artworkData != nil
        while cursor + 10 <= tagEnd {
            guard data[cursor] != 0 else { break }
            let frameID = String(decoding: data[cursor..<(cursor + 4)], as: UTF8.self)
            let frameSize = version == 4
                ? readSyncSafe32(data, at: cursor + 4)
                : Int(readUInt32BE(data, at: cursor + 4) ?? 0)
            let frameFlags1 = data[cursor + 9]
            cursor += 10
            guard frameSize > 0, cursor + frameSize <= tagEnd else { break }
            var frameData = Data(data[cursor..<(cursor + frameSize)])
            cursor += frameSize
            if version == 4, (frameFlags1 & 0x02) != 0 {
                frameData = removeUnsynchronisation(frameData)
            }
            if frameID == "APIC", !foundFrontCover {
                if let (picType, imageData) = parseID3APIC(frameData) {
                    if picType == 3 {
                        result.artworkData = imageData
                        foundFrontCover = true
                    } else if result.artworkData == nil {
                        result.artworkData = imageData
                    }
                }
            } else if frameID == "USLT", result.lyrics == nil,
                      let text = decodeID3USLT(frameData)?.nonEmptyTrimmed {
                result.lyrics = text
            } else if ["TIT2", "TPE1", "TALB", "TPE2", "TRCK", "TPOS"].contains(frameID),
                      let text = decodeID3TextFrame(frameData)?.nonEmptyTrimmed {
                switch frameID {
                case "TIT2": result.title = text
                case "TPE1": result.artist = text
                case "TALB": result.album = text
                case "TPE2": result.albumArtist = text
                case "TRCK": result.trackNumber = LocalAudioMetadata.position(text: text)
                case "TPOS": result.discNumber = LocalAudioMetadata.position(text: text)
                default: break
                }
            }
        }
    }

    private static func decodeID3TextFrame(_ data: Data) -> String? {
        guard data.count >= 2 else { return nil }
        return decodeID3EncodedBytes(Data(data.dropFirst()), encoding: data[0])
    }

    private static func decodeID3USLT(_ data: Data) -> String? {
        // ID3v2 USLT: [encoding:1][language:3][content descriptor\0(\0)][lyrics text]
        guard data.count >= 5 else { return nil }
        let encoding = data[0]
        var idx = 4
        if encoding == 1 || encoding == 2 {
            while idx + 1 < data.count && !(data[idx] == 0 && data[idx + 1] == 0) { idx += 2 }
            idx += 2
        } else {
            while idx < data.count && data[idx] != 0 { idx += 1 }
            idx += 1
        }
        guard idx < data.count else { return nil }
        return decodeID3EncodedBytes(Data(data[idx...]), encoding: encoding)
    }

    private static func decodeID3EncodedBytes(_ body: Data, encoding: UInt8) -> String? {
        switch encoding {
        case 0: return decodeLegacyText(body)
        case 1: return String(data: body, encoding: .utf16)?.trimmingNulls
        case 2: return String(data: body, encoding: .utf16BigEndian)?.trimmingNulls
        case 3: return String(data: body, encoding: .utf8)?.trimmingNulls
        default: return nil
        }
    }

    private static func parseID3APIC(_ data: Data) -> (UInt8, Data)? {
        guard data.count > 6 else { return nil }
        let encoding = data[0]
        var idx = 1
        while idx < data.count && data[idx] != 0 { idx += 1 }
        idx += 1 // skip MIME terminator
        guard idx < data.count else { return nil }
        let pictureType = data[idx]
        idx += 1
        if encoding == 1 || encoding == 2 {
            while idx + 1 < data.count && !(data[idx] == 0 && data[idx + 1] == 0) { idx += 2 }
            idx += 2
        } else {
            while idx < data.count && data[idx] != 0 { idx += 1 }
            idx += 1
        }
        guard idx < data.count else { return nil }
        return (pictureType, Data(data[idx...]))
    }

    private static func removeUnsynchronisation(_ data: Data) -> Data {
        var output = Data()
        output.reserveCapacity(data.count)
        var i = 0
        while i < data.count {
            let byte = data[i]
            output.append(byte)
            if byte == 0xFF, i + 1 < data.count, data[i + 1] == 0x00 { i += 2 }
            else { i += 1 }
        }
        return output
    }

    // MARK: - Byte & Text Decoding Helpers

    private static func decodeLegacyText(_ data: Data) -> String? {
        let trimmed = trimTrailingNulls(data)
        guard !trimmed.isEmpty else { return nil }
        if let utf8 = String(data: trimmed, encoding: .utf8) { return utf8 }
        let gbEncoding = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        ))
        if let gb = String(data: trimmed, encoding: gbEncoding) { return gb }
        return String(data: trimmed, encoding: .isoLatin1)
    }

    private static func trimTrailingNulls(_ data: Data) -> Data {
        var end = data.count
        while end > 0 && data[end - 1] == 0 { end -= 1 }
        return data.prefix(end)
    }

    private static func readUInt32LE(_ data: Data, at offset: Int) -> UInt32? {
        guard offset >= 0, offset + 4 <= data.count else { return nil }
        return UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }

    private static func readUInt32BE(_ data: Data, at offset: Int) -> UInt32? {
        guard offset >= 0, offset + 4 <= data.count else { return nil }
        return (UInt32(data[offset]) << 24)
            | (UInt32(data[offset + 1]) << 16)
            | (UInt32(data[offset + 2]) << 8)
            | UInt32(data[offset + 3])
    }

    private static func readSyncSafe32(_ data: Data, at offset: Int) -> Int {
        guard offset >= 0, offset + 4 <= data.count else { return 0 }
        return (Int(data[offset] & 0x7F) << 21)
            | (Int(data[offset + 1] & 0x7F) << 14)
            | (Int(data[offset + 2] & 0x7F) << 7)
            | Int(data[offset + 3] & 0x7F)
    }
}

private extension LosslessMetadataFallbackResult {
    var hasAnyValue: Bool {
        title != nil || artist != nil || album != nil || albumArtist != nil
            || trackNumber != nil || discNumber != nil || artworkData != nil || lyrics != nil
    }
}

private extension String {
    var trimmingNulls: String {
        replacingOccurrences(of: "\0", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    var nonEmptyTrimmed: String? {
        let value = trimmingNulls
        return value.isEmpty ? nil : value
    }
}
