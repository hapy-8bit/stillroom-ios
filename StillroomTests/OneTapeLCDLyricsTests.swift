import SwiftUI
import UIKit
import XCTest
@testable import Stillroom

final class OneTapeLCDLyricsTests: XCTestCase {
    func testTimedProjectionHandlesIntroActiveBilingualAndInterlude() {
        let lines = [
            LyricLine(id: 0, time: 5.0, text: "First line"),
            LyricLine(id: 1, time: 10.0, text: "Second line\n第二行译文"),
            LyricLine(id: 2, time: 16.0, text: ""),
            LyricLine(id: 3, time: 20.0, text: "Final line")
        ]

        let intro = OneTapeLCDLyricsProjection.project(
            state: .timed(lines), position: 1.5, duration: 60, hasTrack: true
        )
        XCTAssertEqual(intro.mode, .timed)
        XCTAssertNil(intro.lineIndex)
        XCTAssertEqual(intro.active?.isInterlude, true)
        XCTAssertEqual(intro.next, "First line")
        XCTAssertEqual(intro.nextFar, "Second line")
        XCTAssertEqual(intro.counterLabel, "L--/04")

        let bilingual = OneTapeLCDLyricsProjection.project(
            state: .timed(lines), position: 12.0, duration: 60, hasTrack: true
        )
        XCTAssertEqual(bilingual.lineIndex, 1)
        XCTAssertEqual(bilingual.previous, "First line")
        XCTAssertEqual(bilingual.active?.primary, "Second line")
        XCTAssertEqual(bilingual.active?.secondary, "第二行译文")
        XCTAssertEqual(bilingual.active?.isInterlude, false)
        XCTAssertEqual(bilingual.next, "·  ·  ·")
        XCTAssertEqual(bilingual.nextFar, "Final line")
        XCTAssertEqual(bilingual.counterLabel, "L02/04")

        let interlude = OneTapeLCDLyricsProjection.project(
            state: .timed(lines), position: 17.0, duration: 60, hasTrack: true
        )
        XCTAssertEqual(interlude.lineIndex, 2)
        XCTAssertEqual(interlude.active?.isInterlude, true)
        XCTAssertEqual(interlude.next, "Final line")
    }

    func testPlainProjectionAdvancesProportionallyWithTrackProgress() {
        let plain = ["第一句", "第二句", "第三句", "第四句"]
        let early = OneTapeLCDLyricsProjection.project(
            state: .plain(plain), position: 10, duration: 100, hasTrack: true
        )
        XCTAssertEqual(early.mode, .plain)
        XCTAssertEqual(early.badgeLabel, "TEXT")
        XCTAssertEqual(early.lineIndex, 0)
        XCTAssertEqual(early.active?.primary, "第一句")
        XCTAssertEqual(early.next, "第二句")

        let mid = OneTapeLCDLyricsProjection.project(
            state: .plain(plain), position: 60, duration: 100, hasTrack: true
        )
        XCTAssertEqual(mid.lineIndex, 2)
        XCTAssertEqual(mid.previous, "第二句")
        XCTAssertEqual(mid.active?.primary, "第三句")
        XCTAssertEqual(mid.next, "第四句")

        let end = OneTapeLCDLyricsProjection.project(
            state: .plain(plain), position: 100, duration: 100, hasTrack: true
        )
        XCTAssertEqual(end.lineIndex, 3)
        XCTAssertEqual(end.active?.primary, "第四句")
    }

    func testPreviewUsesLiveLyricsWhenAvailableAndFallsBackToShowcaseOtherwise() {
        let showcase = OneTapeLCDLyricsProjection.project(
            state: .empty, position: 0, duration: 0, hasTrack: false, isPreview: true
        )
        XCTAssertEqual(showcase.mode, .preview)
        XCTAssertNotNil(showcase.active)
        XCTAssertNotNil(showcase.active?.secondary)

        let live = OneTapeLCDLyricsProjection.project(
            state: .timed([LyricLine(id: 0, time: 0, text: "真实同步歌词")]),
            position: 2, duration: 120, hasTrack: true, isPreview: true
        )
        XCTAssertEqual(live.mode, .timed)
        XCTAssertEqual(live.active?.primary, "真实同步歌词")
    }

    func testLosslessMetadataFallbackExtractsFLACVorbisLyricsAndWAVID3USLT() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        // Minimal valid FLAC header + Vorbis Comment block containing synced LRC.
        let flacURL = dir.appendingPathComponent("sample.flac")
        let lrc = "[00:01.00]夜航开始了\n[00:04.50]磁带正在旋转"
        let comment = "LYRICS=" + lrc
        var vorbis = Data()
        vorbis.append(contentsOf: [0, 0, 0, 0]) // vendor length = 0
        vorbis.append(contentsOf: [1, 0, 0, 0]) // 1 comment
        let commentData = Data(comment.utf8)
        var len = UInt32(commentData.count).littleEndian
        withUnsafeBytes(of: &len) { vorbis.append(contentsOf: $0) }
        vorbis.append(commentData)

        var flac = Data("fLaC".utf8)
        let blockLen = vorbis.count
        flac.append(0x80 | 0x04) // isLast | VORBIS_COMMENT
        flac.append(UInt8((blockLen >> 16) & 0xFF))
        flac.append(UInt8((blockLen >> 8) & 0xFF))
        flac.append(UInt8(blockLen & 0xFF))
        flac.append(vorbis)
        try flac.write(to: flacURL)

        let flacMeta = try XCTUnwrap(LosslessMetadataFallback.read(url: flacURL))
        XCTAssertEqual(flacMeta.lyrics, lrc)

        // Minimal WAV with embedded ID3v2.3 chunk containing UTF-8 USLT lyrics frame.
        let wavURL = dir.appendingPathComponent("sample.wav")
        var usltBody = Data([0x03]) // UTF-8
        usltBody.append(contentsOf: "chi".utf8)
        usltBody.append(0x00) // empty descriptor
        usltBody.append(contentsOf: "纯文本内嵌歌词\n第二行".utf8)

        var frame = Data("USLT".utf8)
        var fSize = UInt32(usltBody.count).bigEndian
        withUnsafeBytes(of: &fSize) { frame.append(contentsOf: $0) }
        frame.append(contentsOf: [0, 0])
        frame.append(usltBody)

        let id3Size = frame.count
        var id3 = Data("ID3".utf8)
        id3.append(contentsOf: [3, 0, 0]) // v2.3.0
        id3.append(UInt8((id3Size >> 21) & 0x7F))
        id3.append(UInt8((id3Size >> 14) & 0x7F))
        id3.append(UInt8((id3Size >> 7) & 0x7F))
        id3.append(UInt8(id3Size & 0x7F))
        id3.append(frame)

        let riffPayloadSize = 4 + 8 + id3.count + (id3.count & 1)
        var wav = Data("RIFF".utf8)
        var rSize = UInt32(riffPayloadSize).littleEndian
        withUnsafeBytes(of: &rSize) { wav.append(contentsOf: $0) }
        wav.append(contentsOf: "WAVE".utf8)
        wav.append(contentsOf: "ID3 ".utf8)
        var cSize = UInt32(id3.count).littleEndian
        withUnsafeBytes(of: &cSize) { wav.append(contentsOf: $0) }
        wav.append(id3)
        if id3.count & 1 == 1 { wav.append(0) }
        try wav.write(to: wavURL)

        let wavMeta = try XCTUnwrap(LosslessMetadataFallback.read(url: wavURL))
        XCTAssertEqual(wavMeta.lyrics, "纯文本内嵌歌词\n第二行")
    }

    @MainActor
    func testLyricsDisplayRendersBothPortraitAndLandscapeOrientations() throws {
        let readout = OneTapePlaybackReadout(
            title: "夜航信号", artist: "Stillroom Band",
            positionSeconds: 12, durationSeconds: 210,
            isPlaying: true, isPreparing: false,
            trackIndex: 0, trackCount: 8, trackID: "track-1"
        )
        let state: OneTapeLyricsState = .timed([
            LyricLine(id: 0, time: 4, text: "前一句微光"),
            LyricLine(id: 1, time: 10, text: "磁带在黑曜石屏中轻转\nTape spinning softly"),
            LyricLine(id: 2, time: 16, text: "下一句在前方等待")
        ])

        for turns in [0, 1] {
            let view = OneTapeDisplay(
                style: .lyrics,
                readout: readout,
                lyricsState: state,
                quarterTurns: turns,
                isPreview: false
            )
            let renderer = ImageRenderer(content: view)
            renderer.scale = 3.0
            let image = try XCTUnwrap(renderer.cgImage, "Failed to render .lyrics display at quarterTurns=\(turns)")
            XCTAssertGreaterThan(image.width, 600)
            XCTAssertGreaterThan(image.height, 400)
            let attachment = XCTAttachment(image: UIImage(cgImage: image))
            attachment.name = "lcd-lyrics-turn-\(turns)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        let emptyView = OneTapeDisplay(
            style: .lyrics,
            readout: readout,
            lyricsState: .empty,
            quarterTurns: 0,
            isPreview: false
        )
        let emptyRenderer = ImageRenderer(content: emptyView)
        emptyRenderer.scale = 3.0
        let emptyImage = try XCTUnwrap(emptyRenderer.cgImage, "Failed to render .lyrics empty fallback")
        let emptyAttachment = XCTAttachment(image: UIImage(cgImage: emptyImage))
        emptyAttachment.name = "lcd-lyrics-empty"
        emptyAttachment.lifetime = .keepAlways
        add(emptyAttachment)
    }
}
