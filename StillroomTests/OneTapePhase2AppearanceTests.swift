import XCTest
@testable import Stillroom

@MainActor
final class OneTapePhase2AppearanceTests: XCTestCase {
    func testNewCopperAndGlowBodyMetalShadersCompileCleanly() {
        let engine = OneTapeBodyMetalEngine.shared
        guard engine.device != nil else { return }
        for program in [OneTapeBodyShaderProgram.copper, .copperDark, .darkGlow, .mintGlow] {
            XCTAssertNotNil(engine.pipeline(for: program), "Metal pipeline failed to compile for \(program)")
        }
    }

    func testChromeMirrorCassetteEnablesTiltAndCodableRoundTrip() throws {
        var appearance = OneTapeAppearance()
        appearance.selectTapeStyle(.chromeMirror)
        appearance.selectBodyMaterial(.mintGlow)
        XCTAssertTrue(appearance.needsMotionTilt)
        let encoded = try JSONEncoder().encode(appearance)
        let decoded = try JSONDecoder().decode(OneTapeAppearance.self, from: encoded)
        XCTAssertEqual(decoded.tapeStyle, .chromeMirror)
        XCTAssertEqual(decoded.bodyMaterial, .mintGlow)
    }

    func testLyricsServiceParsesTimedAndPlainLocalLyrics() {
        let timed = OneTapeLyricsService.parseState(from: "[00:01.50]夜航开始了\n[00:05.00]磁带在转动")
        if case .timed(let lines) = timed {
            XCTAssertEqual(lines.count, 2)
            XCTAssertEqual(lines[0].text, "夜航开始了")
            XCTAssertEqual(lines[1].time, 5.0, accuracy: 0.01)
        } else {
            XCTFail("Expected timed LRC lines")
        }

        let plain = OneTapeLyricsService.parseState(from: "第一行纯文本\n第二行纯文本")
        XCTAssertEqual(plain, .plain(["第一行纯文本", "第二行纯文本"]))
        XCTAssertEqual(OneTapeLyricsService.parseState(from: "   \n  "), .empty)
    }

    func testNavidromeOfflineCacheManifestAndAlbumStatus() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let audioFile = tempDir.appendingPathComponent("cached.audio")
        try Data(repeating: 0x5A, count: 128).write(to: audioFile)
        let entry = NavidromeOfflineCacheStore.Entry(
            cacheKey: "conn1:song1",
            connectionID: "conn1",
            songID: "song1",
            fileName: "cached.audio",
            bytes: 128
        )
        try JSONEncoder().encode([entry]).write(to: tempDir.appendingPathComponent("manifest.json"))

        let store = NavidromeOfflineCacheStore(directory: tempDir)
        XCTAssertEqual(store.totalBytes, 128)
        XCTAssertEqual(store.cachedFileURL(connectionID: "conn1", songID: "song1"), audioFile)

        var t1 = Track(id: "navidrome:conn1:song:song1", title: "A", artist: "X", album: "Alb",
                       audioFile: "", palette: .local, duration: 100, lyrics: "", isDemo: false, isLyricDemo: false)
        t1.remote = RemoteTrackReference(connectionID: "conn1", songID: "song1", albumID: "alb1", coverArtID: nil)
        var t2 = Track(id: "navidrome:conn1:song:song2", title: "B", artist: "X", album: "Alb",
                       audioFile: "", palette: .local, duration: 100, lyrics: "", isDemo: false, isLyricDemo: false)
        t2.remote = RemoteTrackReference(connectionID: "conn1", songID: "song2", albumID: "alb1", coverArtID: nil)
        let collection = MusicCollection(id: "navidrome:conn1:album:alb1", kind: .album, title: "Alb", subtitle: "X",
                                         remoteID: "alb1", trackIDs: [t1.id, t2.id], coverArtID: nil, year: nil, duration: 200)

        XCTAssertEqual(store.albumStatus(for: collection, tracks: [t1, t2]), .partial(cached: 1, total: 2, bytes: 128))
        XCTAssertEqual(store.albumStatus(for: collection, tracks: [t1]), .cached(count: 1, bytes: 128))

        store.removeAlbum(collection, tracks: [t1, t2])
        XCTAssertEqual(store.totalBytes, 0)
        XCTAssertNil(store.cachedFileURL(connectionID: "conn1", songID: "song1"))
    }
}
