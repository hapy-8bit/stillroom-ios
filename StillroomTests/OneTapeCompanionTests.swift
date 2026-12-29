import SwiftUI
import UIKit
import XCTest
@testable import Stillroom

final class OneTapeCompanionTests: XCTestCase {
    func testCompanionCategoryMetadataAndReflectiveLCDClassification() {
        XCTAssertEqual(OneTapeScreenCategory.companion.title, "陪伴角色")
        XCTAssertEqual(OneTapeScreenCategory.companion.activeStyles, [.listener, .cat])

        for style in [OneTapeAppearance.ScreenStyle.listener, .cat] {
            XCTAssertTrue(style.isSelectable)
            XCTAssertTrue(style.isCompanion)
            XCTAssertTrue(style.isReflectiveLCD)
            XCTAssertFalse(style.requiresStudioPass)
            XCTAssertEqual(style.resolvedStyle, style)
            XCTAssertFalse(style.customizationTitle.isEmpty)
            XCTAssertFalse(style.customizationDescription.isEmpty)
        }
    }

    func testBundledCompanionAssetsLoadCleanlyAtRetinaResolution() {
        for name in [
            "OneTapeCompanionGirlBase",
            "OneTapeCompanionGirlAwake",
            "OneTapeCompanionCatBody",
            "OneTapeCompanionCatDeck"
        ] {
            let image = UIImage(named: name)
            XCTAssertNotNil(image, "Missing bundled asset \(name)")
            if let cg = image?.cgImage {
                XCTAssertEqual(cg.width, 793)
                XCTAssertEqual(cg.height, 497)
            }
        }
    }

    func testMotionRespondsToRealPCMKickAndSettlesDuringPauseBlinkAndDoze() {
        var motion = OneTapeCompanionMotionState()
        motion.snapStatic(isPlaying: false)
        XCTAssertEqual(motion.mood, .waiting)
        XCTAssertEqual(motion.awakeWeight, 1.0, accuracy: 0.001)

        // Quiet playback baseline followed by a strong sub-bass kick burst.
        let quietBands = Array(repeating: Float(0.08), count: 24)
        let quietFrame = AudioVisualizationFrame(rms: 0.10, peak: 0.12, bands: quietBands, status: .active)
        for _ in 0..<20 {
            motion.advance(dt: 1.0 / 30.0, isPlaying: true, isPreparing: false,
                           windingDirection: 0, frame: quietFrame, isPreview: false)
        }
        XCTAssertLessThan(motion.awakeWeight, 0.15, "Eyes close smoothly once playback starts")

        var kickBands = Array(repeating: Float(0.22), count: 24)
        for i in 0..<4 { kickBands[i] = 0.85 }
        let kickFrame = AudioVisualizationFrame(rms: 0.52, peak: 0.88, bands: kickBands, status: .active)
        motion.advance(dt: 1.0 / 30.0, isPlaying: true, isPreparing: false,
                       windingDirection: 0, frame: kickFrame, isPreview: false)
        XCTAssertGreaterThan(motion.kickImpulse, 0.35, "Real low-band spike triggers kick impulse")
        motion.advance(dt: 1.0 / 30.0, isPlaying: true, isPreparing: false,
                       windingDirection: 0, frame: kickFrame, isPreview: false)
        XCTAssertGreaterThan(abs(motion.beatSpring), 0.05)
        XCTAssertEqual(motion.mood, .grooving)

        // Winding leans directionally and clears beat impulse.
        motion.advance(dt: 1.0 / 30.0, isPlaying: false, isPreparing: false,
                       windingDirection: 1, frame: nil, isPreview: false)
        XCTAssertEqual(motion.mood, .winding(1))
        XCTAssertGreaterThan(motion.swayAngleRadians, 0)
        motion.advance(dt: 1.0 / 30.0, isPlaying: false, isPreparing: false,
                       windingDirection: -1, frame: nil, isPreview: false)
        XCTAssertEqual(motion.mood, .winding(-1))
        XCTAssertLessThan(motion.swayAngleRadians, 0)

        // Pause -> opens eyes, blinks naturally, then dozes after 12 seconds.
        var sawBlink = false
        for _ in 0..<420 { // 14 seconds at 30fps
            motion.advance(dt: 1.0 / 30.0, isPlaying: false, isPreparing: false,
                           windingDirection: 0, frame: nil, isPreview: false)
            if motion.blinkRemaining > 0 { sawBlink = true }
        }
        XCTAssertTrue(sawBlink, "Waiting companion should blink naturally before dozing")
        XCTAssertEqual(motion.mood, .dozing)
        XCTAssertLessThan(motion.awakeWeight, 0.25, "Eyes close gently while dozing")

        // Double-tap interaction wakes from dozing with blush and reaction state.
        motion.triggerInteraction()
        for _ in 0..<12 {
            motion.advance(dt: 1.0 / 30.0, isPlaying: true, isPreparing: false,
                           windingDirection: 0, frame: quietFrame, isPreview: false)
        }
        XCTAssertEqual(motion.mood, .reacting)
        XCTAssertGreaterThan(motion.blushOpacity, 0.2)
        XCTAssertGreaterThan(motion.awakeWeight, 0.5, "Playing reaction briefly opens eyes to greet user")
    }

    @MainActor
    func testBothCompanionsRenderVisiblyInPortraitAndLandscapeOrientations() throws {
        let playing = OneTapePlaybackReadout(
            title: "Night Tape", artist: "Artist", positionSeconds: 42, durationSeconds: 180,
            isPlaying: true, isPreparing: false, trackIndex: 0, trackCount: 5, trackID: "t1"
        )
        for style in [OneTapeAppearance.ScreenStyle.listener, .cat] {
            for turns in [0, 1] {
                let renderer = ImageRenderer(content:
                    OneTapeDisplay(
                        style: style,
                        readout: playing,
                        quarterTurns: turns,
                        lcdMaterial: .original,
                        isPreview: true
                    )
                )
                renderer.scale = 2.0
                let image = try XCTUnwrap(renderer.uiImage, "Failed to render \(style.rawValue) turns=\(turns)")
                let cg = try XCTUnwrap(image.cgImage)
                XCTAssertGreaterThan(cg.width, 400)
                XCTAssertGreaterThan(cg.height, 250)
            }
        }
    }
}
