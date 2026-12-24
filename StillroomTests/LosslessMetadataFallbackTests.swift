import XCTest
@testable import Stillroom

final class LosslessMetadataFallbackTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let root { try? FileManager.default.removeItem(at: root) }
    }

    func testFLACVorbisCommentsAndFrontCoverPicture() throws {
        let imageBytes = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46])
        let vorbis = makeVorbisPayload([
            "TITLE=夜航信号",
            "ARTIST=Stillroom Trio",
            "ALBUM=Midnight Tape",
            "ALBUMARTIST=Stillroom Collective",
            "TRACKNUMBER=03/10",
            "DISCNUMBER=2/2"
        ])
        let picture = makeFLACPicturePayload(pictureType: 3, mime: "image/jpeg", image: imageBytes)

        var flac = Data("fLaC".utf8)
        flac.append(makeFLACBlock(type: 4, isLast: false, payload: vorbis))
        flac.append(makeFLACBlock(type: 6, isLast: true, payload: picture))

        let file = root.appendingPathComponent("track.flac")
        try flac.write(to: file)

        let parsed = try XCTUnwrap(LosslessMetadataFallback.read(url: file))
        XCTAssertEqual(parsed.title, "夜航信号")
        XCTAssertEqual(parsed.artist, "Stillroom Trio")
        XCTAssertEqual(parsed.album, "Midnight Tape")
        XCTAssertEqual(parsed.albumArtist, "Stillroom Collective")
        XCTAssertEqual(parsed.trackNumber, 3)
        XCTAssertEqual(parsed.discNumber, 2)
        XCTAssertEqual(parsed.artworkData, imageBytes)
    }

    func testWAVListInfoAndTrailingID3Artwork() throws {
        let fakePNG = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0xAA, 0xBB])
        let info = makeRIFFInfoChunk([
            ("INAM", Data("海边录音\0".utf8)),
            ("IART", Data("A. Wave\0".utf8)),
            ("IPRD", Data("Coastal Cassette\0".utf8)),
            ("ITRK", Data("4\0".utf8))
        ])
        let id3 = makeID3v23(frames: [
            makeID3v23APICFrame(mime: "image/png", pictureType: 3, image: fakePNG)
        ])

        var body = Data("WAVE".utf8)
        body.append(makeRIFFChunk(id: "data", payload: Data(repeating: 0, count: 64)))
        body.append(info)
        body.append(makeRIFFChunk(id: "id3 ", payload: id3))

        var wav = Data("RIFF".utf8)
        appendLE32(&wav, UInt32(body.count))
        wav.append(body)

        let file = root.appendingPathComponent("coastal.wav")
        try wav.write(to: file)

        let parsed = try XCTUnwrap(LosslessMetadataFallback.read(url: file))
        XCTAssertEqual(parsed.title, "海边录音")
        XCTAssertEqual(parsed.artist, "A. Wave")
        XCTAssertEqual(parsed.album, "Coastal Cassette")
        XCTAssertEqual(parsed.trackNumber, 4)
        XCTAssertEqual(parsed.artworkData, fakePNG)
    }

    func testAIFFNameAuthAndID3Chunk() throws {
        let fakeJPG = Data([0xFF, 0xD8, 0xFF, 0xDB, 0x11, 0x22])
        let id3 = makeID3v23(frames: [
            makeID3v23TextFrame(id: "TALB", text: "Studio Master"),
            makeID3v23APICFrame(mime: "image/jpeg", pictureType: 3, image: fakeJPG)
        ])

        var body = Data("AIFF".utf8)
        body.append(makeAIFFChunk(id: "NAME", payload: Data("Analog Dawn".utf8)))
        body.append(makeAIFFChunk(id: "AUTH", payload: Data("Deck Ensemble".utf8)))
        body.append(makeAIFFChunk(id: "SSND", payload: Data(repeating: 0, count: 32)))
        body.append(makeAIFFChunk(id: "ID3 ", payload: id3))

        var aiff = Data("FORM".utf8)
        appendBE32(&aiff, UInt32(body.count))
        aiff.append(body)

        let file = root.appendingPathComponent("dawn.aiff")
        try aiff.write(to: file)

        let parsed = try XCTUnwrap(LosslessMetadataFallback.read(url: file))
        XCTAssertEqual(parsed.title, "Analog Dawn")
        XCTAssertEqual(parsed.artist, "Deck Ensemble")
        XCTAssertEqual(parsed.album, "Studio Master")
        XCTAssertEqual(parsed.artworkData, fakeJPG)
    }

    // MARK: - Binary Fixture Builders

    private func makeFLACBlock(type: UInt8, isLast: Bool, payload: Data) -> Data {
        var out = Data()
        out.append((isLast ? 0x80 : 0x00) | (type & 0x7F))
        out.append(UInt8((payload.count >> 16) & 0xFF))
        out.append(UInt8((payload.count >> 8) & 0xFF))
        out.append(UInt8(payload.count & 0xFF))
        out.append(payload)
        return out
    }

    private func makeVorbisPayload(_ comments: [String]) -> Data {
        var out = Data()
        let vendor = Data("stillroom-test".utf8)
        appendLE32(&out, UInt32(vendor.count))
        out.append(vendor)
        appendLE32(&out, UInt32(comments.count))
        for comment in comments {
            let bytes = Data(comment.utf8)
            appendLE32(&out, UInt32(bytes.count))
            out.append(bytes)
        }
        return out
    }

    private func makeFLACPicturePayload(pictureType: UInt32, mime: String, image: Data) -> Data {
        var out = Data()
        let mimeBytes = Data(mime.utf8)
        appendBE32(&out, pictureType)
        appendBE32(&out, UInt32(mimeBytes.count))
        out.append(mimeBytes)
        appendBE32(&out, 0) // empty description
        appendBE32(&out, 600); appendBE32(&out, 600); appendBE32(&out, 24); appendBE32(&out, 0)
        appendBE32(&out, UInt32(image.count))
        out.append(image)
        return out
    }

    private func makeRIFFInfoChunk(_ entries: [(String, Data)]) -> Data {
        var payload = Data("INFO".utf8)
        for (id, value) in entries {
            payload.append(makeRIFFChunk(id: id, payload: value))
        }
        return makeRIFFChunk(id: "LIST", payload: payload)
    }

    private func makeRIFFChunk(id: String, payload: Data) -> Data {
        var out = Data(id.utf8)
        appendLE32(&out, UInt32(payload.count))
        out.append(payload)
        if payload.count % 2 == 1 { out.append(0) }
        return out
    }

    private func makeAIFFChunk(id: String, payload: Data) -> Data {
        var out = Data(id.utf8)
        appendBE32(&out, UInt32(payload.count))
        out.append(payload)
        if payload.count % 2 == 1 { out.append(0) }
        return out
    }

    private func makeID3v23(frames: [Data]) -> Data {
        let body = frames.reduce(into: Data()) { $0.append($1) }
        var out = Data("ID3".utf8)
        out.append(contentsOf: [3, 0, 0]) // v2.3.0, no flags
        appendSyncSafe32(&out, body.count)
        out.append(body)
        return out
    }

    private func makeID3v23TextFrame(id: String, text: String) -> Data {
        var payload = Data([3]) // UTF-8
        payload.append(Data(text.utf8))
        var out = Data(id.utf8)
        appendBE32(&out, UInt32(payload.count))
        out.append(contentsOf: [0, 0])
        out.append(payload)
        return out
    }

    private func makeID3v23APICFrame(mime: String, pictureType: UInt8, image: Data) -> Data {
        var payload = Data([0]) // ISO-8859-1 description
        payload.append(Data(mime.utf8))
        payload.append(0)
        payload.append(pictureType)
        payload.append(0) // empty description
        payload.append(image)
        var out = Data("APIC".utf8)
        appendBE32(&out, UInt32(payload.count))
        out.append(contentsOf: [0, 0])
        out.append(payload)
        return out
    }

    private func appendLE32(_ data: inout Data, _ value: UInt32) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private func appendBE32(_ data: inout Data, _ value: UInt32) {
        var be = value.bigEndian
        withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
    }

    private func appendSyncSafe32(_ data: inout Data, _ value: Int) {
        data.append(UInt8((value >> 21) & 0x7F))
        data.append(UInt8((value >> 14) & 0x7F))
        data.append(UInt8((value >> 7) & 0x7F))
        data.append(UInt8(value & 0x7F))
    }
}
