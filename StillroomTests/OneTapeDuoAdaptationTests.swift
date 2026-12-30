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

    func testPlayerFormPreservesCassetteScaleAcrossPhoneCoverAndUnibodyDuo() {
        let phone = OneTapePlayerForm.phone
        let front = OneTapePlayerForm.duoFront
        let wide = OneTapePlayerForm.duoUnibodyWide
        let upright = OneTapePlayerForm.duoUnibodyUpright

        XCTAssertEqual(phone.canvas, CGSize(width: 393, height: 852))
        XCTAssertEqual(front.canvas, CGSize(width: 466, height: 678))
        XCTAssertEqual(wide.canvas, CGSize(width: 951, height: 669))
        XCTAssertEqual(upright.canvas, CGSize(width: 669, height: 951))
        XCTAssertEqual(phone.pocketFrame.size, front.pocketFrame.size)
        XCTAssertEqual(phone.pocketFrame.size, wide.pocketFrame.size)
        XCTAssertEqual(upright.pocketFrame.width, phone.pocketFrame.height, accuracy: 0.01)
        XCTAssertEqual(upright.pocketFrame.height, phone.pocketFrame.width, accuracy: 0.01)

        // Wide unibody twin bays stay flush-aligned horizontally and symmetric (16pt each side of 475.5 hinge)
        let wideBay = try? XCTUnwrap(wide.companionBayFrame)
        XCTAssertEqual(wideBay?.minY ?? -1, wide.pocketFrame.minY, accuracy: 0.01)
        XCTAssertEqual(wideBay?.height ?? -1, wide.pocketFrame.height, accuracy: 0.01)
        XCTAssertEqual(475.5 - (wideBay?.maxX ?? 0), wide.pocketFrame.minX - 475.5, accuracy: 0.01)
        XCTAssertNotNil(upright.companionBayFrame)

        XCTAssertTrue(phone.hasLCD)
        XCTAssertFalse(front.hasLCD)
        XCTAssertFalse(wide.hasLCD)
        XCTAssertNotNil(front.cutoutFrame)
        XCTAssertNil(wide.cutoutFrame)
        XCTAssertEqual(front.transportCenterX, 417.0, accuracy: 0.01)
        XCTAssertEqual(wide.transportCenterX, 898.5, accuracy: 0.01)
        XCTAssertEqual(front.transportCentersY.count, 3)
        XCTAssertEqual(wide.transportCentersY.count, 3)
        XCTAssertEqual(front.transportCentersY[1] - front.transportCentersY[0], 63.0, accuracy: 0.01)
        XCTAssertEqual(wide.transportCentersY[1] - wide.transportCentersY[0], 63.0, accuracy: 0.01)
        XCTAssertEqual(wide.cornerRadii.topLeading, 55)
        XCTAssertEqual(wide.cornerRadii.topTrailing, 55)
        XCTAssertEqual(upright.cornerRadii.bottomLeading, 55)
        XCTAssertEqual(upright.cornerRadii.bottomTrailing, 55)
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

    func testReservedRegionTopBarOcclusionAvoidanceAcrossRotations() {
        let coverSize = CGSize(width: 466, height: 678)

        // 0° portrait: top-right front camera at (399, 29, 37×38) pushes trailing padding clear
        let rightCam = OneTapeDuoReservedSnapshot(
            occlusionFrames: [CGRect(x: 399, y: 29, width: 37, height: 38)]
        )
        let avoidRight = rightCam.topBarHorizontalAvoidance(
            in: coverSize,
            barTopY: 20,
            barHeight: 50,
            baseInset: 24,
            clearanceGap: 14
        )
        XCTAssertEqual(avoidRight.leading, 24, accuracy: 0.01)
        XCTAssertEqual(avoidRight.trailing, (466 - 399) + 14, accuracy: 0.01)

        // 180° upside-down: camera flips to bottom-left, far outside top bar band -> zero phantom gap!
        let upsideDownCam = OneTapeDuoReservedSnapshot(
            occlusionFrames: [CGRect(x: 30, y: 611, width: 37, height: 38)]
        )
        let avoidUpsideDown = upsideDownCam.topBarHorizontalAvoidance(
            in: coverSize,
            barTopY: 20,
            barHeight: 50,
            baseInset: 24,
            clearanceGap: 14
        )
        XCTAssertEqual(avoidUpsideDown.leading, 24, accuracy: 0.01)
        XCTAssertEqual(avoidUpsideDown.trailing, 24, accuracy: 0.01)

        // Top-left occlusion pushes leading padding cleanly
        let leftCam = OneTapeDuoReservedSnapshot(
            occlusionFrames: [CGRect(x: 22, y: 18, width: 38, height: 38)]
        )
        let avoidLeft = leftCam.topBarHorizontalAvoidance(
            in: coverSize,
            barTopY: 14,
            barHeight: 42,
            baseInset: 16,
            clearanceGap: 12
        )
        XCTAssertEqual(avoidLeft.leading, 72, accuracy: 0.01)
        XCTAssertEqual(avoidLeft.trailing, 16, accuracy: 0.01)
    }

    func testReservedDivisionEdgePaddingAndContinuousHingeShadeFactor() {
        let activeDiv = OneTapeDuoReservedSnapshot(
            divisionFrame: CGRect(x: 472, y: 0, width: 7, height: 669),
            divisionMargins: EdgeInsets(top: 14, leading: 18, bottom: 16, trailing: 20),
            isDivisionActive: true
        )
        XCTAssertEqual(activeDiv.divisionEdgePadding(for: .horizontal, isFirstPane: true, minimumEdgeInset: 14), 26, accuracy: 0.01)
        XCTAssertEqual(activeDiv.divisionEdgePadding(for: .horizontal, isFirstPane: false, minimumEdgeInset: 14), 28, accuracy: 0.01)
        XCTAssertEqual(activeDiv.divisionEdgePadding(for: .vertical, isFirstPane: true, minimumEdgeInset: 14), 22, accuracy: 0.01)
        XCTAssertEqual(activeDiv.divisionEdgePadding(for: .vertical, isFirstPane: false, minimumEdgeInset: 14), 24, accuracy: 0.01)

        // Inactive division returns baseline inset
        let inactiveDiv = OneTapeDuoReservedSnapshot(
            divisionMargins: EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24),
            isDivisionActive: false
        )
        XCTAssertEqual(inactiveDiv.divisionEdgePadding(for: .horizontal, isFirstPane: true, minimumEdgeInset: 14), 14, accuracy: 0.01)

        // Continuous physical hinge shading: flat -> 0, mid-flex -> smooth curve, 95° -> 1.0
        let rad: (Double) -> Double = { $0 * .pi / 180.0 }
        XCTAssertEqual(OneTapeDuoReservedSnapshot.continuousFoldShadeFactor(angleRadians: rad(180), status: .fullyOpen), 0.0, accuracy: 0.001)
        XCTAssertEqual(OneTapeDuoReservedSnapshot.continuousFoldShadeFactor(angleRadians: rad(176), status: .partiallyOpen), 0.0, accuracy: 0.001)
        let midShade = OneTapeDuoReservedSnapshot.continuousFoldShadeFactor(angleRadians: rad(134.5), status: .partiallyOpen)
        XCTAssertEqual(midShade, 0.5, accuracy: 0.02)
        XCTAssertEqual(OneTapeDuoReservedSnapshot.continuousFoldShadeFactor(angleRadians: rad(95), status: .partiallyOpen), 1.0, accuracy: 0.001)
        XCTAssertEqual(OneTapeDuoReservedSnapshot.continuousFoldShadeFactor(angleRadians: rad(90), status: .closed), 0.0, accuracy: 0.001)
    }

    func testCasePaletteSideColorAdaptsToAlbumArtworkHue() {
        let warmArt = Self.makeSwatchImage(UIColor(red: 0.90, green: 0.32, blue: 0.16, alpha: 1))
        let coolArt = Self.makeSwatchImage(UIColor(red: 0.12, green: 0.48, blue: 0.84, alpha: 1))
        let warmPalette = OneTapeCasePalette(artwork: warmArt)
        let coolPalette = OneTapeCasePalette(artwork: coolArt)

        var wr: CGFloat = 0, wg: CGFloat = 0, wb: CGFloat = 0, wa: CGFloat = 0
        var cr: CGFloat = 0, cg: CGFloat = 0, cb: CGFloat = 0, ca: CGFloat = 0
        UIColor(warmPalette.caseSide).getRed(&wr, green: &wg, blue: &wb, alpha: &wa)
        UIColor(coolPalette.caseSide).getRed(&cr, green: &cg, blue: &cb, alpha: &ca)

        XCTAssertGreaterThan(wr, wb + 0.25, "Warm album cover should yield warm-red tinted case side wall")
        XCTAssertGreaterThan(cb, cr + 0.25, "Cool album cover should yield blue tinted case side wall")
    }

    @MainActor
    func testUnfoldedDuoPlayerRendersAcrossWideBookAndUprightPostures() throws {
        var appearance = OneTapeAppearance()
        appearance.selectBodyColor(.slate)
        let readout = OneTapePlaybackReadout(
            title: "Midnight Cassette",
            artist: "Stillroom Trio",
            positionSeconds: 74,
            durationSeconds: 218,
            isPlaying: true,
            isPreparing: false,
            trackIndex: 1,
            trackCount: 8,
            trackID: "sea"
        )
        let sampleAlbums = [
            MusicCollection(id: "alb-1", kind: .album, title: "Stillroom Late Night", subtitle: "Stillroom Sessions", remoteID: "", trackIDs: ["sea", "window"], coverArtID: nil, year: 2026, duration: 2240),
            MusicCollection(id: "alb-2", kind: .album, title: "Midnight Cassette", subtitle: "Harbor Trio", remoteID: "", trackIDs: ["night", "sea", "window"], coverArtID: nil, year: 2025, duration: 2810),
            MusicCollection(id: "alb-3", kind: .album, title: "Analog Weather", subtitle: "Mono Tape Club", remoteID: "", trackIDs: ["sea", "night"], coverArtID: nil, year: 2024, duration: 3420),
            MusicCollection(id: "alb-4", kind: .album, title: "午后的房间", subtitle: "Stillroom Sessions", remoteID: "", trackIDs: ["window"], coverArtID: nil, year: 2026, duration: 1920),
            MusicCollection(id: "alb-5", kind: .album, title: "霓虹海风", subtitle: "City Pop Tape", remoteID: "", trackIDs: ["sea", "window", "night"], coverArtID: nil, year: 1986, duration: 2740),
            MusicCollection(id: "alb-6", kind: .album, title: "磁带日记 Vol.2", subtitle: "Cassette Archive", remoteID: "", trackIDs: ["night"], coverArtID: nil, year: 2023, duration: 4800),
            MusicCollection(id: "alb-7", kind: .album, title: "Velvet Static", subtitle: "Warm Bias", remoteID: "", trackIDs: ["sea"], coverArtID: nil, year: 2022, duration: 2540)
        ]
        let sampleArtworks: [String: UIImage] = [
            "alb-1": Self.makeSwatchImage(UIColor(red: 0.86, green: 0.34, blue: 0.24, alpha: 1)),
            "alb-2": Self.makeSwatchImage(UIColor(red: 0.16, green: 0.44, blue: 0.62, alpha: 1)),
            "alb-3": Self.makeSwatchImage(UIColor(red: 0.84, green: 0.78, blue: 0.66, alpha: 1)),
            "alb-4": Self.makeSwatchImage(UIColor(red: 0.24, green: 0.48, blue: 0.36, alpha: 1)),
            "alb-5": Self.makeSwatchImage(UIColor(red: 0.62, green: 0.24, blue: 0.56, alpha: 1)),
            "alb-6": Self.makeSwatchImage(UIColor(red: 0.76, green: 0.52, blue: 0.24, alpha: 1)),
            "alb-7": Self.makeSwatchImage(UIColor(red: 0.22, green: 0.24, blue: 0.30, alpha: 1))
        ]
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
                artwork: sampleArtworks["alb-2"],
                tapeProgress: 0.56,
                albums: sampleAlbums,
                libraryTracks: Track.demos,
                queueTracks: Track.demos,
                artworks: sampleArtworks,
                currentCollectionID: "alb-2",
                onTapFace: {},
                leftCustomiserContent: { EmptyView() }
            )
            .frame(width: shape.size.width, height: shape.size.height)

            let image = try XCTUnwrap(Self.renderUIKitSnapshot(view, size: shape.size), "Expected rendered image for \(name)")
            XCTAssertGreaterThan(image.size.width, 400)
            XCTAssertGreaterThan(image.size.height, 400)
            if let exportDir, let data = image.pngData() {
                try data.write(to: URL(fileURLWithPath: exportDir).appendingPathComponent("\(name).png"))
            }
        }

        // Also verify light ceramic-white chassis adaptation on Wide unibody
        var lightAppearance = OneTapeAppearance()
        lightAppearance.selectBodyColor(.white)
        let lightView = OneTapeDuoOpenPlayerView(
            appearance: lightAppearance,
            windowShape: cases[0].1,
            readout: readout,
            artwork: sampleArtworks["alb-2"],
            tapeProgress: 0.56,
            albums: sampleAlbums,
            libraryTracks: Track.demos,
            queueTracks: Track.demos,
            artworks: sampleArtworks,
            currentCollectionID: "alb-2",
            onTapFace: {},
            leftCustomiserContent: { EmptyView() }
        )
        .frame(width: 951, height: 669)
        let lightImage = try XCTUnwrap(Self.renderUIKitSnapshot(lightView, size: CGSize(width: 951, height: 669)))
        if let exportDir, let data = lightImage.pngData() {
            try data.write(to: URL(fileURLWithPath: exportDir).appendingPathComponent("duo-unibody-white.png"))
        }

        // Also verify companion Display stage & pure button-free 3D Cuboid Case Inspector
        // directly over light/dark unibody backgrounds (Front 0°, Back 180°, plus 3D mid-spin angles!)
        let inspectorView = ZStack {
            LinearGradient(
                colors: [Color(red: 0.87, green: 0.86, blue: 0.82), Color(red: 0.80, green: 0.79, blue: 0.75)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            OneTapeDuoCaseInspectorOverlay(
                collection: sampleAlbums[1],
                tracks: Track.demos,
                artwork: sampleArtworks["alb-2"],
                currentTrackID: "sea",
                isCurrentCollection: true,
                isPlaying: true,
                originRect: CGRect(x: 20, y: 120, width: 435, height: 68),
                containerSize: CGSize(width: 475, height: 669),
                isLightChassis: true,
                initiallyPresented: true,
                onBeginDeckSwap: { _, _, _ in },
                onDismiss: {}
            )
        }
        .frame(width: 475, height: 669)
        let inspectorImage = try XCTUnwrap(Self.renderUIKitSnapshot(inspectorView, size: CGSize(width: 475, height: 669)))
        if let exportDir, let data = inspectorImage.pngData() {
            try data.write(to: URL(fileURLWithPath: exportDir).appendingPathComponent("duo-inspector.png"))
        }

        // Mid-spin 3D cuboid turning right (+42° yaw, -6° pitch) revealing the thick 54pt printed spine wall + bottom acrylic cap
        let cuboidSpineView = ZStack {
            LinearGradient(
                colors: [Color(red: 0.16, green: 0.18, blue: 0.21), Color(red: 0.10, green: 0.11, blue: 0.13)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            OneTapeDuoCaseInspectorOverlay(
                collection: sampleAlbums[1],
                tracks: Track.demos,
                artwork: sampleArtworks["alb-2"],
                currentTrackID: "sea",
                isCurrentCollection: true,
                isPlaying: true,
                originRect: CGRect(x: 20, y: 120, width: 435, height: 68),
                containerSize: CGSize(width: 475, height: 669),
                isLightChassis: false,
                initiallyPresented: true,
                initialYawDegrees: 42,
                initialPitchDegrees: -7,
                onBeginDeckSwap: { _, _, _ in },
                onDismiss: {}
            )
        }
        .frame(width: 475, height: 669)
        let cuboidSpineImage = try XCTUnwrap(Self.renderUIKitSnapshot(cuboidSpineView, size: CGSize(width: 475, height: 669)))
        if let exportDir, let data = cuboidSpineImage.pngData() {
            try data.write(to: URL(fileURLWithPath: exportDir).appendingPathComponent("duo-inspector-3d-spine.png"))
        }

        // Mid-spin 3D cuboid turning left (-44° yaw, +6° pitch) revealing the right clamshell opening edge & inner cassette
        let cuboidEdgeView = ZStack {
            LinearGradient(
                colors: [Color(red: 0.87, green: 0.86, blue: 0.82), Color(red: 0.80, green: 0.79, blue: 0.75)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            OneTapeDuoCaseInspectorOverlay(
                collection: sampleAlbums[1],
                tracks: Track.demos,
                artwork: sampleArtworks["alb-2"],
                currentTrackID: "sea",
                isCurrentCollection: true,
                isPlaying: true,
                originRect: CGRect(x: 20, y: 120, width: 435, height: 68),
                containerSize: CGSize(width: 475, height: 669),
                isLightChassis: true,
                initiallyPresented: true,
                initialYawDegrees: -44,
                initialPitchDegrees: 6,
                onBeginDeckSwap: { _, _, _ in },
                onDismiss: {}
            )
        }
        .frame(width: 475, height: 669)
        let cuboidEdgeImage = try XCTUnwrap(Self.renderUIKitSnapshot(cuboidEdgeView, size: CGSize(width: 475, height: 669)))
        if let exportDir, let data = cuboidEdgeImage.pngData() {
            try data.write(to: URL(fileURLWithPath: exportDir).appendingPathComponent("duo-inspector-3d-edge.png"))
        }

        let jCardView = ZStack {
            LinearGradient(
                colors: [Color(red: 0.36, green: 0.41, blue: 0.47), Color(red: 0.28, green: 0.33, blue: 0.39)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            OneTapeDuoCaseInspectorOverlay(
                collection: sampleAlbums[1],
                tracks: Track.demos,
                artwork: sampleArtworks["alb-2"],
                currentTrackID: "sea",
                isCurrentCollection: true,
                isPlaying: true,
                originRect: CGRect(x: 20, y: 120, width: 435, height: 68),
                containerSize: CGSize(width: 475, height: 669),
                isLightChassis: false,
                initiallyPresented: true,
                initiallyShowingTracklist: true,
                onBeginDeckSwap: { _, _, _ in },
                onDismiss: {}
            )
        }
        .frame(width: 475, height: 669)
        let jCardImage = try XCTUnwrap(Self.renderUIKitSnapshot(jCardView, size: CGSize(width: 475, height: 669)))
        if let exportDir, let data = jCardImage.pngData() {
            try data.write(to: URL(fileURLWithPath: exportDir).appendingPathComponent("duo-inspector-jcard.png"))
        }

        let displayView = ZStack {
            Color(white: 0.032)
            OneTapeDuoDisplayStage(
                mode: .display,
                appearance: appearance,
                readout: readout,
                lyricsState: .idle,
                artwork: sampleArtworks["alb-2"],
                artworkColor: nil,
                visualization: nil,
                queueTracks: Track.demos,
                onCycleScreen: {},
                onOpenScreenCustomise: {},
                onSelectQueueTrack: { _ in },
                onSeek: { _ in },
                onPinLyricsToLCD: {},
                onRequestLyrics: {}
            )
        }
        .frame(width: 475, height: 669)
        let displayImage = try XCTUnwrap(Self.renderUIKitSnapshot(displayView, size: CGSize(width: 475, height: 669)))
        if let exportDir, let data = displayImage.pngData() {
            try data.write(to: URL(fileURLWithPath: exportDir).appendingPathComponent("duo-display-stage.png"))
        }
    }

    @MainActor
    private static func renderUIKitSnapshot<V: View>(_ view: V, size: CGSize) -> UIImage? {
        let controller = UIHostingController(rootView: view)
        controller.safeAreaRegions = []
        let container = UIViewController()
        container.view.backgroundColor = .black
        container.addChild(controller)
        container.view.addSubview(controller.view)
        controller.didMove(toParent: container)

        let window: UIWindow
        if let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene
            ?? UIApplication.shared.connectedScenes.first as? UIWindowScene {
            window = UIWindow(windowScene: scene)
        } else {
            window = UIWindow(frame: CGRect(origin: .zero, size: size))
        }
        window.rootViewController = container
        window.isHidden = false
        controller.view.frame = CGRect(origin: .zero, size: size)
        controller.view.setNeedsLayout()
        controller.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.14))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            controller.view.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true)
        }
        window.isHidden = true
        return image
    }

    private static func makeSwatchImage(_ color: UIColor) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 96, height: 96), format: format).image { ctx in
            color.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 96, height: 96))
            UIColor.white.withAlphaComponent(0.24).setFill()
            ctx.fill(CGRect(x: 16, y: 16, width: 64, height: 64), blendMode: .normal)
            UIColor.black.withAlphaComponent(0.18).setFill()
            ctx.fill(CGRect(x: 30, y: 30, width: 36, height: 36), blendMode: .normal)
        }
    }
}
