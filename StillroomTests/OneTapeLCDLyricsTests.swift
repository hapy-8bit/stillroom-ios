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
        XCTAssertEqual(intro.badgeLabel, "LRC")
        XCTAssertNil(intro.lineIndex)
        XCTAssertEqual(intro.active?.isInterlude, true)
        XCTAssertEqual(intro.next, "First line")
        XCTAssertEqual(intro.nextFar, "Second line")
        XCTAssertEqual(intro.counterLabel, "--/04")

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
        XCTAssertEqual(bilingual.counterLabel, "02/04")

        let reel = OneTapeLCDLyricsProjection.projectReel(
            state: .timed(lines), position: 13.0, duration: 60, hasTrack: true
        )
        XCTAssertEqual(reel.activeIndex, 1)
        XCTAssertEqual(reel.scrollPosition, 1.0, accuracy: 0.001)
        XCTAssertEqual(reel.activeLineProgress, 0.5, accuracy: 0.001)

        let interlude = OneTapeLCDLyricsProjection.project(
            state: .timed(lines), position: 17.0, duration: 60, hasTrack: true
        )
        XCTAssertEqual(interlude.lineIndex, 2)
        XCTAssertEqual(interlude.active?.isInterlude, true)
        XCTAssertEqual(interlude.next, "Final line")
    }

    func testPlainReelScrollsContinuouslyWithPlaybackProgress() {
        let plain = ["can you feel the pain", "of the sad sad robot", "driving him insane", "every single day"]

        let start = OneTapeLCDLyricsProjection.projectReel(
            state: .plain(plain), position: 0, duration: 120, hasTrack: true
        )
        XCTAssertEqual(start.mode, .plain)
        XCTAssertEqual(start.badgeLabel, "TXT")
        XCTAssertEqual(start.scrollPosition, 0.0, accuracy: 0.001)
        XCTAssertEqual(start.activeIndex, 0)

        let mid = OneTapeLCDLyricsProjection.projectReel(
            state: .plain(plain), position: 50, duration: 120, hasTrack: true
        )
        XCTAssertEqual(mid.scrollPosition, (50.0 / 120.0) * 3.0, accuracy: 0.001)
        XCTAssertEqual(mid.activeIndex, 1)

        let later = OneTapeLCDLyricsProjection.projectReel(
            state: .plain(plain), position: 65, duration: 120, hasTrack: true
        )
        XCTAssertGreaterThan(later.scrollPosition, mid.scrollPosition)

        let end = OneTapeLCDLyricsProjection.projectReel(
            state: .plain(plain), position: 120, duration: 120, hasTrack: true
        )
        XCTAssertEqual(end.scrollPosition, 3.0, accuracy: 0.001)
        XCTAssertEqual(end.activeIndex, 3)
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

        let flacURL = dir.appendingPathComponent("sample.flac")
        let lrc = "[00:01.00]夜航开始了\n[00:04.50]磁带正在旋转"
        let comment = "LYRICS=" + lrc
        var vorbis = Data()
        vorbis.append(contentsOf: [0, 0, 0, 0])
        vorbis.append(contentsOf: [1, 0, 0, 0])
        let commentData = Data(comment.utf8)
        var len = UInt32(commentData.count).littleEndian
        withUnsafeBytes(of: &len) { vorbis.append(contentsOf: $0) }
        vorbis.append(commentData)

        var flac = Data("fLaC".utf8)
        let blockLen = vorbis.count
        flac.append(0x80 | 0x04)
        flac.append(UInt8((blockLen >> 16) & 0xFF))
        flac.append(UInt8((blockLen >> 8) & 0xFF))
        flac.append(UInt8(blockLen & 0xFF))
        flac.append(vorbis)
        try flac.write(to: flacURL)

        let flacMeta = try XCTUnwrap(LosslessMetadataFallback.read(url: flacURL))
        XCTAssertEqual(flacMeta.lyrics, lrc)

        let wavURL = dir.appendingPathComponent("sample.wav")
        var usltBody = Data([0x03])
        usltBody.append(contentsOf: "chi".utf8)
        usltBody.append(0x00)
        usltBody.append(contentsOf: "纯文本内嵌歌词\n第二行".utf8)

        var frame = Data("USLT".utf8)
        var fSize = UInt32(usltBody.count).bigEndian
        withUnsafeBytes(of: &fSize) { frame.append(contentsOf: $0) }
        frame.append(contentsOf: [0, 0])
        frame.append(usltBody)

        let id3Size = frame.count
        var id3 = Data("ID3".utf8)
        id3.append(contentsOf: [3, 0, 0])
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
    func testPixelLyricsDisplayRendersTimedPlainLandscapeAndEmptyStates() throws {
        let readout = OneTapePlaybackReadout(
            title: "sad robot", artist: "pornophonique",
            positionSeconds: 54, durationSeconds: 240,
            isPlaying: true, isPreparing: false,
            trackIndex: 0, trackCount: 8, trackID: "track-1"
        )
        let timedState: OneTapeLyricsState = .timed([
            LyricLine(id: 0, time: 45, text: "CAN YOU FEEL THE PAIN"),
            LyricLine(id: 1, time: 51, text: "OF THE SAD SAD ROBOT\n悲伤机器人的低语"),
            LyricLine(id: 2, time: 59, text: "DRIVING HIM INSANE")
        ])
        let plainState: OneTapeLyricsState = .plain([
            "deep inside his circuits",
            "can you feel the pain",
            "of the sad sad robot",
            "driving him insane",
            "waiting for a friend"
        ])

        let cases: [(String, OneTapeLyricsState, Int)] = [
            ("pixel-lyrics-timed-turn0", timedState, 0),
            ("pixel-lyrics-plain-turn0", plainState, 0),
            ("pixel-lyrics-timed-turn1", timedState, 1),
            ("pixel-lyrics-empty", .empty, 0)
        ]

        for (name, state, turns) in cases {
            let view = OneTapeDisplay(
                style: .lyrics,
                readout: readout,
                lyricsState: state,
                quarterTurns: turns,
                isPreview: false
            )
            let renderer = ImageRenderer(content: view)
            renderer.scale = 3.0
            let image = try XCTUnwrap(renderer.cgImage, "Failed to render \(name)")
            XCTAssertGreaterThan(image.width, 600)
            XCTAssertGreaterThan(image.height, 400)
            let attachment = XCTAttachment(image: UIImage(cgImage: image))
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
