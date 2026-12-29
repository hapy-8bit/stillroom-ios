import CoreGraphics
import Foundation

/// Four-state hardware presentation classifier mirroring native foldable iPhone
/// (`iPhone Duo`) ergonomics alongside classic portrait iPhone and landscape iPad.
enum OneTapeDuoDisplay: String, Equatable, Sendable {
    case phone
    case front
    case open
    case pad
}

/// Platform-independent hinge state fed by `UIHingeInteraction` on iOS 27.1+
/// and safely degrading to `.unavailable` on earlier runtimes or non-folding devices.
enum OneTapeDuoHingeStatus: Int, Equatable, Sendable {
    case unavailable = 0
    case unknown = 1
    case closed = 2
    case partiallyOpen = 3
    case fullyOpen = 4
}

/// Hysteresis-filtered half-open book/flex posture.
/// Enters below 160° and exits only once unfolded to 166° or beyond so slight
/// wrist movement near the threshold never flickers layout geometry.
struct OneTapeDuoBookPosture: Equatable, Sendable {
    static let enterAngleRadians: Double = 160.0 * .pi / 180.0
    static let exitAngleRadians: Double = 166.0 * .pi / 180.0

    private(set) var isBook = false

    mutating func update(hinge: OneTapeDuoHingeStatus, angleRadians: Double?) {
        guard hinge == .partiallyOpen,
              let angle = angleRadians,
              angle.isFinite,
              angle >= 0,
              angle <= .pi else {
            isBook = false
            return
        }
        let threshold = isBook ? Self.exitAngleRadians : Self.enterAngleRadians
        isBook = angle < threshold
    }
}

/// Authoritative input snapshot sampled from the active `UIWindow` and `UIHingeInteraction`.
struct OneTapeDuoOrientationInput: Equatable, Sendable {
    enum Idiom: Equatable, Sendable { case phone, pad, other }

    var idiom: Idiom
    var size: CGSize
    var horizontalRegular: Bool
    var verticalRegular: Bool
    var hinge: OneTapeDuoHingeStatus
    var hingeAngleRadians: Double?
}

/// Pure business-rule state machine classifying `OneTapeDuoDisplay` and permitted
/// interface orientations. Retains `knownDuo` across fold/unfold transitions so a
/// folding phone stays recognized even on transient frames before hinge delivery.
struct OneTapeDuoPolicy: Equatable, Sendable {
    /// Allowed interface orientations expressed as a UIKit-independent option set.
    struct OrientationMask: OptionSet, Equatable, Sendable {
        let rawValue: UInt
        static let portrait = OrientationMask(rawValue: 1 << 1)
        static let portraitUpsideDown = OrientationMask(rawValue: 1 << 2)
        static let landscapeLeft = OrientationMask(rawValue: 1 << 3)
        static let landscapeRight = OrientationMask(rawValue: 1 << 4)

        static let frontAllowed: OrientationMask = [.portrait, .portraitUpsideDown]
        static let openAllowed: OrientationMask = [.portrait, .portraitUpsideDown, .landscapeLeft, .landscapeRight]
        static let padAllowed: OrientationMask = [.landscapeLeft, .landscapeRight]
    }

    private(set) var display: OneTapeDuoDisplay = .phone
    private(set) var knownDuo = false
    private(set) var bookPosture = OneTapeDuoBookPosture()

    /// Matches iPhone Duo cover screen logical bounds (466 × 678 pt, ±1 pt tolerance).
    static func matchesCoverScreenFingerprint(_ size: CGSize) -> Bool {
        let shortSide = min(size.width, size.height)
        let longSide = max(size.width, size.height)
        return abs(shortSide - 466.0) <= 1.0 && longSide >= 668.0 && longSide <= 679.0
    }

    /// Classifies the current display state and updates `knownDuo` + `bookPosture`.
    @discardableResult
    mutating func update(with input: OneTapeDuoOrientationInput) -> OneTapeDuoDisplay {
        bookPosture.update(hinge: input.hinge, angleRadians: input.hingeAngleRadians)

        guard input.idiom != .pad else {
            display = .pad
            return display
        }
        guard input.idiom == .phone else {
            display = .phone
            return display
        }

        let shortSide = min(input.size.width, input.size.height)
        let hasHardwareHinge = input.hinge != .unavailable
        let matchesFront = Self.matchesCoverScreenFingerprint(input.size)
        let matchesOpenSize = shortSide >= 600.0
        let matchesRegularWide = input.horizontalRegular && shortSide > 467.0

        if hasHardwareHinge || matchesFront || matchesOpenSize || matchesRegularWide {
            knownDuo = true
        }

        switch input.hinge {
        case .closed:
            display = .front
        case .partiallyOpen, .fullyOpen:
            display = .open
        case .unavailable, .unknown:
            if matchesOpenSize || (knownDuo && input.horizontalRegular) {
                display = .open
            } else if matchesFront {
                display = .front
            } else if knownDuo {
                display = shortSide > 467.0 ? .open : .front
            } else {
                display = .phone
            }
        }
        return display
    }

    /// Mirrors Cassette 1.0.5 orientation rules:
    /// - straight phone: portrait only
    /// - Duo cover screen: portrait + 180° upside-down (hinge-side flexible)
    /// - Duo unfolded inner screen: all 4 orientations (wide & upright)
    /// - iPad: landscape left/right
    var supportedOrientations: OrientationMask {
        switch display {
        case .phone: .portrait
        case .front: .frontAllowed
        case .open: .openAllowed
        case .pad: .padAllowed
        }
    }
}

/// Live window geometry and folding posture published to One Tape views.
struct OneTapeDuoWindowShape: Equatable, Sendable {
    var size: CGSize = CGSize(width: 393, height: 852)
    var safeArea: CGRect = .zero
    var horizontalRegular = false
    var verticalRegular = false
    var display: OneTapeDuoDisplay = .phone
    var hinge: OneTapeDuoHingeStatus = .unavailable
    var hingeAngleRadians: Double? = nil
    var isBook = false

    var isDuoFront: Bool { display == .front }
    var isDuoOpen: Bool { display == .open || display == .pad }
    var isDuoUpright: Bool { isDuoOpen && size.height > size.width }
    var isDuoWide: Bool { isDuoOpen && size.width >= size.height }
    var isDuoBook: Bool { display == .open && isBook }

    var playerForm: OneTapePlayerForm {
        display == .front ? .duoFront : .phone
    }

    var libraryGridColumns: Int {
        if isDuoWide { return 5 }
        if isDuoUpright { return 4 }
        return 3
    }
}

/// Authoritative logical-point chassis layout differentiating classic portrait
/// iPhone (`393 × 852`) from the iPhone Duo cover screen (`466 × 678`).
/// Both preserve the exact 1:1 `353.91 × 553.8` cassette bay so reels, glass,
/// doodles, halftone prints, and 3D flip remain pixel-consistent across forms.
struct OneTapePlayerForm: Equatable, Sendable {
    struct CornerRadii: Equatable, Sendable {
        let topLeading: CGFloat
        let bottomLeading: CGFloat
        let bottomTrailing: CGFloat
        let topTrailing: CGFloat
    }

    let isDuoFront: Bool
    let canvas: CGSize
    let cornerRadii: CornerRadii
    let pocketFrame: CGRect
    let companionBayFrame: CGRect?
    let lcdFrame: CGRect?
    let cutoutFrame: CGRect?
    let supplyHub: CGPoint
    let takeupHub: CGPoint
    let transportCenterX: CGFloat
    let transportCentersY: [CGFloat]
    let modeKeyCenter: CGPoint
    let verticalControlTrackFrame: CGRect?

    var hasLCD: Bool { lcdFrame != nil }
    var isHorizontalPocket: Bool { pocketFrame.width > pocketFrame.height }

    static let phone = OneTapePlayerForm(
        isDuoFront: false,
        canvas: CGSize(width: 393, height: 852),
        cornerRadii: CornerRadii(topLeading: 59, bottomLeading: 59, bottomTrailing: 59, topTrailing: 59),
        pocketFrame: CGRect(x: 19.55, y: 68.3, width: 353.91, height: 553.8),
        companionBayFrame: nil,
        lcdFrame: CGRect(x: 100.33, y: 651.12, width: 264.39, height: 165.63),
        cutoutFrame: nil,
        supplyHub: CGPoint(x: 212.34, y: 229.14),
        takeupHub: CGPoint(x: 212.34, y: 461.26),
        transportCenterX: OneTapeTransportGeometry.centerX,
        transportCentersY: OneTapeTransportGeometry.centersY,
        modeKeyCenter: CGPoint(x: OneTapeTransportGeometry.centerX, y: 34),
        verticalControlTrackFrame: nil
    )

    /// Matches iPhone Duo cover display (`466 × 678 pt` @3x, 8pt hinge corners
    /// on the left, 59pt outer corners on the right):
    /// - 1:1 cassette pocket shifted left (`13.88, 61.97`)
    /// - LCD cleanly omitted (`nil`) to preserve breathing room on the shorter chassis
    /// - Camera cutout cleared at top-right (`399, 29, 37×38`)
    /// - Right-edge control column (`x = 417`): mode switch (`y = 248`) + 3 keys (`459.3 / 522.3 / 585.3`)
    static let duoFront = OneTapePlayerForm(
        isDuoFront: true,
        canvas: CGSize(width: 466, height: 678),
        cornerRadii: CornerRadii(topLeading: 8, bottomLeading: 8, bottomTrailing: 59, topTrailing: 59),
        pocketFrame: CGRect(x: 13.88, y: 61.97, width: 353.91, height: 553.8),
        companionBayFrame: nil,
        lcdFrame: nil,
        cutoutFrame: CGRect(x: 399, y: 29, width: 37, height: 38),
        supplyHub: CGPoint(x: 206.67, y: 222.81),
        takeupHub: CGPoint(x: 206.67, y: 454.93),
        transportCenterX: 417.0,
        transportCentersY: [459.3, 522.3, 585.3],
        modeKeyCenter: CGPoint(x: 417.0, y: 248.0),
        verticalControlTrackFrame: CGRect(x: 392.67, y: 207.33, width: 48.67, height: 81.33)
    )

    /// Unified full-width unfolded iPhone Duo unibody deck (`951 × 669 pt`, Wide & Book).
    /// Runs ONE continuous Metal/GPU/painted body shell across both halves with symmetric
    /// `55 pt` outer corners, twin flush-aligned `553.8 pt` recessed bays (`16 pt` each side
    /// of the `x = 475.5` center hinge), unified top hardware rail, and right CNC keys.
    static let duoUnibodyWide = OneTapePlayerForm(
        isDuoFront: true,
        canvas: CGSize(width: 951, height: 669),
        cornerRadii: CornerRadii(topLeading: 55, bottomLeading: 55, bottomTrailing: 55, topTrailing: 55),
        pocketFrame: CGRect(x: 491.5, y: 68.0, width: 353.91, height: 553.8),
        companionBayFrame: CGRect(x: 18.0, y: 68.0, width: 441.5, height: 553.8),
        lcdFrame: nil,
        cutoutFrame: nil,
        supplyHub: CGPoint(x: 668.455, y: 244.0),
        takeupHub: CGPoint(x: 668.455, y: 446.0),
        transportCenterX: 898.5,
        transportCentersY: [456.0, 519.0, 582.0],
        modeKeyCenter: CGPoint(x: 898.5, y: 246.0),
        verticalControlTrackFrame: CGRect(x: 874.17, y: 205.33, width: 48.67, height: 81.33)
    )

    /// Unified full-height unfolded iPhone Duo unibody deck (`669 × 951 pt`, Upright).
    /// Runs ONE continuous body shell wrapping both the upper horizontal `553.8 × 353.91`
    /// cassette bay + right CNC controls AND the lower recessed companion shelf bay.
    static let duoUnibodyUpright = OneTapePlayerForm(
        isDuoFront: true,
        canvas: CGSize(width: 669, height: 951),
        cornerRadii: CornerRadii(topLeading: 55, bottomLeading: 55, bottomTrailing: 55, topTrailing: 55),
        pocketFrame: CGRect(x: 20.0, y: 74.0, width: 553.8, height: 353.91),
        companionBayFrame: CGRect(x: 20.0, y: 542.0, width: 629.0, height: 374.0),
        lcdFrame: nil,
        cutoutFrame: nil,
        supplyHub: CGPoint(x: 196.0, y: 250.955),
        takeupHub: CGPoint(x: 398.0, y: 250.955),
        transportCenterX: 618.0,
        transportCentersY: [256.0, 319.0, 382.0],
        modeKeyCenter: CGPoint(x: 618.0, y: 152.0),
        verticalControlTrackFrame: CGRect(x: 593.67, y: 111.33, width: 48.67, height: 81.33)
    )
}

/// Selectable circuit-board finishes for the unfolded iPhone Duo deck.
enum OneTapeDuoBoardColor: String, Codable, CaseIterable, Identifiable, Sendable {
    case original
    case navy
    case green
    case dove
    case cognac
    case white

    var id: String { rawValue }

    var title: String {
        switch self {
        case .original: "深邃黑曜"
        case .navy: "深海蓝"
        case .green: "经典电路绿"
        case .dove: "鸽灰"
        case .cognac: "干邑棕"
        case .white: "陶瓷白"
        }
    }

    var isLightBoard: Bool {
        self == .white || self == .dove
    }
}
