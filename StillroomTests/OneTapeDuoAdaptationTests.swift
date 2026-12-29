import CoreGraphics
import Foundation
import SwiftUI
import XCTest
@testable import Stillroom

final class OneTapeDuoAdaptationTests: XCTestCase {
    func testDisplayClassificationAcrossPhoneCoverOpenAndPad() {
        var policy = OneTapeDuoPolicy()

        // Classic straight iPhone (393×852) without hinge stays .phone
        let phone = policy.update(with: .init(
            idiom: .phone,
            size: CGSize(width: 393, height: 852),
            horizontalRegular: false,
            verticalRegular: true,
            hinge: .unavailable,
            hingeAngleRadians: nil
        ))
        XCTAssertEqual(phone, .phone)
        XCTAssertFalse(policy.knownDuo)
        XCTAssertEqual(policy.supportedOrientations, .portrait)

        // iPhone Duo cover screen fingerprint (466×678) without hinge still classifies as .front
        var coverPolicy = OneTapeDuoPolicy()
        let cover = coverPolicy.update(with: .init(
            idiom: .phone,
            size: CGSize(width: 466, height: 678),
            horizontalRegular: false,
            verticalRegular: true,
            hinge: .unavailable,
            hingeAngleRadians: nil
        ))
        XCTAssertEqual(cover, .front)
        XCTAssertTrue(coverPolicy.knownDuo)
        XCTAssertEqual(coverPolicy.supportedOrientations, .frontAllowed)

        // Unfolded inner screen (951×669) classifies as .open with all 4 orientations
        let openWide = coverPolicy.update(with: .init(
            idiom: .phone,
            size: CGSize(width: 951, height: 669),
            horizontalRegular: true,
            verticalRegular: true,
            hinge: .fullyOpen,
            hingeAngleRadians: .pi
        ))
        XCTAssertEqual(openWide, .open)
        XCTAssertEqual(coverPolicy.supportedOrientations, .openAllowed)

        // Closing hinge transitions immediately back to .front
        let closed = coverPolicy.update(with: .init(
            idiom: .phone,
            size: CGSize(width: 466, height: 678),
            horizontalRegular: false,
            verticalRegular: true,
            hinge: .closed,
            hingeAngleRadians: 0
        ))
        XCTAssertEqual(closed, .front)
        XCTAssertEqual(coverPolicy.supportedOrientations, .frontAllowed)

        // iPad classifies as .pad with landscape orientation mask
        var padPolicy = OneTapeDuoPolicy()
        let pad = padPolicy.update(with: .init(
            idiom: .pad,
            size: CGSize(width: 1194, height: 834),
            horizontalRegular: true,
            verticalRegular: true,
            hinge: .unavailable,
            hingeAngleRadians: nil
        ))
        XCTAssertEqual(pad, .pad)
        XCTAssertEqual(padPolicy.supportedOrientations, .padAllowed)
    }

    func testBookPostureHysteresisThresholds() {
        var posture = OneTapeDuoBookPosture()
        let rad: (Double) -> Double = { $0 * .pi / 180.0 }

        // 165° does not enter book posture initially (must drop below 160°)
        posture.update(hinge: .partiallyOpen, angleRadians: rad(165))
        XCTAssertFalse(posture.isBook)

        // 150° enters book posture
        posture.update(hinge: .partiallyOpen, angleRadians: rad(150))
        XCTAssertTrue(posture.isBook)

        // 163° stays in book posture due to 6° hysteresis band (exit at 166°)
        posture.update(hinge: .partiallyOpen, angleRadians: rad(163))
        XCTAssertTrue(posture.isBook)

        // 166.5° exits book posture
        posture.update(hinge: .partiallyOpen, angleRadians: rad(166.5))
        XCTAssertFalse(posture.isBook)

        // Leaving partiallyOpen or receiving invalid angle resets book posture
        posture.update(hinge: .partiallyOpen, angleRadians: rad(115))
        XCTAssertTrue(posture.isBook)
        posture.update(hinge: .fullyOpen, angleRadians: rad(115))
        XCTAssertFalse(posture.isBook)
        posture.update(hinge: .partiallyOpen, angleRadians: .nan)
        XCTAssertFalse(posture.isBook)
    }

    func testPlayerFormPreservesCassetteScaleAndOmitsCoverLCD() {
        let phone = OneTapePlayerForm.phone
        let front = OneTapePlayerForm.duoFront

        XCTAssertEqual(phone.canvas, CGSize(width: 393, height: 852))
        XCTAssertEqual(front.canvas, CGSize(width: 466, height: 678))
        XCTAssertEqual(phone.pocketFrame.size, front.pocketFrame.size)
        XCTAssertTrue(phone.hasLCD)
        XCTAssertFalse(front.hasLCD)
        XCTAssertNotNil(front.cutoutFrame)
        XCTAssertEqual(front.transportCenterX, 417.0, accuracy: 0.01)
        XCTAssertEqual(front.transportCentersY.count, 3)
        XCTAssertEqual(front.transportCentersY[1] - front.transportCentersY[0], 63.0, accuracy: 0.01)
        XCTAssertEqual(front.cornerRadii.topLeading, 8)
        XCTAssertEqual(front.cornerRadii.topTrailing, 59)
    }

    func testWindowShapeGridColumnsAndPostureFlags() {
        let wide = OneTapeDuoWindowShape(
            size: CGSize(width: 951, height: 669),
            display: .open,
            hinge: .fullyOpen,
            isBook: false
        )
        XCTAssertTrue(wide.isDuoOpen)
        XCTAssertTrue(wide.isDuoWide)
        XCTAssertFalse(wide.isDuoUpright)
        XCTAssertEqual(wide.libraryGridColumns, 5)

        let upright = OneTapeDuoWindowShape(
            size: CGSize(width: 669, height: 951),
            display: .open,
            hinge: .partiallyOpen,
            isBook: true
        )
        XCTAssertTrue(upright.isDuoUpright)
        XCTAssertTrue(upright.isDuoBook)
        XCTAssertEqual(upright.libraryGridColumns, 4)

        let cover = OneTapeDuoWindowShape(
            size: CGSize(width: 466, height: 678),
            display: .front,
            hinge: .closed
        )
        XCTAssertTrue(cover.isDuoFront)
        XCTAssertEqual(cover.playerForm, .duoFront)
        XCTAssertEqual(cover.libraryGridColumns, 3)
    }

    func testAppearanceBackwardCompatibleDuoDecoding() throws {
        let legacyJSON = #"{"tapeStyle":"classic","bodyStyle":"black","screenStyle":"lcd"}"#
        let decoded = try JSONDecoder().decode(OneTapeAppearance.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decoded.duoBoardColor, .original)
        XCTAssertFalse(decoded.duoBoardBlur)
        XCTAssertTrue(decoded.duoBoardLights)
        XCTAssertTrue(decoded.duoLibraryBoard)

        var updated = decoded
        updated.duoBoardColor = .green
        updated.duoBoardBlur = true
        updated.duoBoardLights = false
        updated.duoLibraryBoard = false
        let encoded = try JSONEncoder().encode(updated)
        let roundTripped = try JSONDecoder().decode(OneTapeAppearance.self, from: encoded)
        XCTAssertEqual(roundTripped.duoBoardColor, .green)
        XCTAssertTrue(roundTripped.duoBoardBlur)
        XCTAssertFalse(roundTripped.duoBoardLights)
        XCTAssertFalse(roundTripped.duoLibraryBoard)
    }

    @MainActor
    func testUnfoldedDuoPlayerRendersAcrossWideBookAndUprightPostures() throws {
        var appearance = OneTapeAppearance()
        appearance.duoBoardColor = .green
        appearance.duoBoardLights = true
        let readout = OneTapePlaybackReadout(
            title: "Midnight Cassette",
            artist: "Stillroom Trio",
            positionSeconds: 74,
            durationSeconds: 218,
            isPlaying: true,
            isPreparing: false,
            trackIndex: 1,
            trackCount: 8,
            trackID: "duo-sample"
        )
        let exportDir = ProcessInfo.processInfo.environment["DUO_SNAPSHOT_DIR"]

        let cases: [(String, OneTapeDuoWindowShape)] = [
            ("duo-open-wide", OneTapeDuoWindowShape(size: CGSize(width: 951, height: 669), display: .open, hinge: .fullyOpen, isBook: false)),
            ("duo-open-book", OneTapeDuoWindowShape(size: CGSize(width: 951, height: 669), display: .open, hinge: .partiallyOpen, isBook: true)),
            ("duo-open-upright", OneTapeDuoWindowShape(size: CGSize(width: 669, height: 951), display: .open, hinge: .partiallyOpen, isBook: true))
        ]

        for (name, shape) in cases {
            let view = OneTapeDuoOpenPlayerView(
                appearance: appearance,
                windowShape: shape,
                readout: readout,
                glassInteractionEnabled: true,
                onGlass: {},
                onLCD: {},
                onTransport: { _ in },
                onSetGlassOpen: { _ in }
            )
            .frame(width: shape.size.width, height: shape.size.height)

            let renderer = ImageRenderer(content: view)
            renderer.scale = 2.0
            let image = try XCTUnwrap(renderer.uiImage, "Expected rendered image for \(name)")
            XCTAssertGreaterThan(image.size.width, 400)
            XCTAssertGreaterThan(image.size.height, 400)
            if let exportDir, let data = image.pngData() {
                try data.write(to: URL(fileURLWithPath: exportDir).appendingPathComponent("\(name).png"))
            }
        }
    }
}
