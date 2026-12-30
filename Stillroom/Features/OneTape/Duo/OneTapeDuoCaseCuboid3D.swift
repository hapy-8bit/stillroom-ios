import SwiftUI
import UIKit

/// Preference key reporting the exact right/bottom recessed cassette bay rect
/// in `duoOpenCanvas` coordinates so the cross-fold tape transfer flies directly
/// from the opened left acrylic case into the right cassette bay.
struct OneTapeDuoDeckBayFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next.width > 10, next.height > 10 { value = next }
    }
}

/// Active cross-fold cassette flight payload rendered above `ArrangementView` so
/// the physical cassette visibly glides from the left acrylic tray across the
/// center hinge seam into the right cassette bay without split-pane clipping.
struct OneTapeDuoCrossFoldFlight: Identifiable, Equatable {
    let id = UUID()
    let collection: MusicCollection
    let readout: OneTapeCassetteReadout
    let sourceRect: CGRect
    let targetRect: CGRect
    let splitAxis: Axis
}

/// Exact rigid-body 3D cuboid projector for the upright Norelco cassette jewel case.
/// All 6 faces (Front, Back, Left Hinged Spine, Right Clamshell Seam, Top & Bottom Caps)
/// share identical 3D vertices and perspective camera (`focal = W * 3.0`), guaranteeing
/// watertight sub-pixel corner seams across full 360° horizontal spin & vertical hand-tilt.
struct OneTapeDuoCaseCuboidProjection {
    let caseSize: CGSize
    let depth: CGFloat
    let yawDegrees: Double
    let pitchDegrees: Double
    let canvasSize: CGSize

    private let cosY: CGFloat
    private let sinY: CGFloat
    private let cosP: CGFloat
    private let sinP: CGFloat
    private let focal: CGFloat
    private let restScaleNumerator: CGFloat
    private let center: CGPoint

    init(
        caseSize: CGSize,
        depth: CGFloat,
        yawDegrees: Double,
        pitchDegrees: Double,
        canvasSize: CGSize
    ) {
        self.caseSize = caseSize
        self.depth = depth
        self.yawDegrees = yawDegrees
        self.pitchDegrees = pitchDegrees
        self.canvasSize = canvasSize
        let yawRad = yawDegrees * .pi / 180.0
        let pitchRad = pitchDegrees * .pi / 180.0
        self.cosY = CGFloat(cos(yawRad))
        self.sinY = CGFloat(sin(yawRad))
        self.cosP = CGFloat(cos(pitchRad))
        self.sinP = CGFloat(sin(pitchRad))
        let f = max(480, caseSize.width * 3.0)
        self.focal = f
        // Normalize so that at yaw = 0° / 180° & pitch = 0°, the front/back plane (z = +depth/2)
        // projects at exact 1.0× scale with zero jump when entering/leaving the affine rest path.
        self.restScaleNumerator = f - depth * 0.5
        self.center = CGPoint(x: canvasSize.width * 0.5, y: canvasSize.height * 0.5)
    }

    struct ProjectedFace {
        let corners: [CGPoint]
        let averageZ: CGFloat
        let isFrontFacing: Bool
        let shadeAmount: Double
    }

    private func rotate(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
        let x1 = x * cosY + z * sinY
        let y1 = y
        let z1 = -x * sinY + z * cosY
        let x2 = x1
        let y2 = y1 * cosP - z1 * sinP
        let z2 = y1 * sinP + z1 * cosP
        return (x2, y2, z2)
    }

    private func project(_ v: (CGFloat, CGFloat, CGFloat)) -> CGPoint {
        let p = restScaleNumerator / max(focal * 0.24, focal - v.2)
        return CGPoint(x: center.x + v.0 * p, y: center.y + v.1 * p)
    }

    private func makeFace(
        _ v0: (CGFloat, CGFloat, CGFloat),
        _ v1: (CGFloat, CGFloat, CGFloat),
        _ v2: (CGFloat, CGFloat, CGFloat),
        _ v3: (CGFloat, CGFloat, CGFloat),
        normal: (CGFloat, CGFloat, CGFloat)
    ) -> ProjectedFace {
        let r0 = rotate(v0.0, v0.1, v0.2)
        let r1 = rotate(v1.0, v1.1, v1.2)
        let r2 = rotate(v2.0, v2.1, v2.2)
        let r3 = rotate(v3.0, v3.1, v3.2)
        let p0 = project(r0)
        let p1 = project(r1)
        let p2 = project(r2)
        let p3 = project(r3)
        let cross = (p1.x - p0.x) * (p3.y - p0.y) - (p1.y - p0.y) * (p3.x - p0.x)
        let avgZ = (r0.2 + r1.2 + r2.2 + r3.2) * 0.25

        // Studio key light from upper-left-front (-0.34, -0.26, +0.90)
        let rn = rotate(normal.0, normal.1, normal.2)
        let dot = max(0.0, min(1.0, Double(rn.0 * (-0.34) + rn.1 * (-0.26) + rn.2 * 0.90)))
        let shade = max(0.0, min(0.32, (1.0 - dot) * 0.30))
        return ProjectedFace(
            corners: [p0, p1, p2, p3],
            averageZ: avgZ,
            isFrontFacing: cross > 1.0,
            shadeAmount: shade
        )
    }

    var front: ProjectedFace {
        let hw = caseSize.width * 0.5, hh = caseSize.height * 0.5, hd = depth * 0.5
        return makeFace((-hw, -hh, hd), (hw, -hh, hd), (hw, hh, hd), (-hw, hh, hd), normal: (0, 0, 1))
    }

    var back: ProjectedFace {
        let hw = caseSize.width * 0.5, hh = caseSize.height * 0.5, hd = depth * 0.5
        return makeFace((hw, -hh, -hd), (-hw, -hh, -hd), (-hw, hh, -hd), (hw, hh, -hd), normal: (0, 0, -1))
    }

    /// Left thick hinged spine wall (width = `depth`, height = `H`), visible as case turns right (`sin(yaw) > 0`).
    var leftSpine: ProjectedFace {
        let hw = caseSize.width * 0.5, hh = caseSize.height * 0.5, hd = depth * 0.5
        return makeFace((-hw, -hh, -hd), (-hw, -hh, hd), (-hw, hh, hd), (-hw, hh, -hd), normal: (-1, 0, 0))
    }

    /// Right clamshell opening seam wall (width = `depth`, height = `H`), visible as case turns left (`sin(yaw) < 0`).
    var rightOpening: ProjectedFace {
        let hw = caseSize.width * 0.5, hh = caseSize.height * 0.5, hd = depth * 0.5
        return makeFace((hw, -hh, hd), (hw, -hh, -hd), (hw, hh, -hd), (hw, hh, hd), normal: (1, 0, 0))
    }

    /// Top translucent acrylic cap (width = `W`, height = `depth`), visible when tilted downward.
    var topCap: ProjectedFace {
        let hw = caseSize.width * 0.5, hh = caseSize.height * 0.5, hd = depth * 0.5
        return makeFace((-hw, -hh, -hd), (hw, -hh, -hd), (hw, -hh, hd), (-hw, -hh, hd), normal: (0, -1, 0))
    }

    /// Bottom translucent acrylic cap (width = `W`, height = `depth`), visible when tilted upward.
    var bottomCap: ProjectedFace {
        let hw = caseSize.width * 0.5, hh = caseSize.height * 0.5, hd = depth * 0.5
        return makeFace((-hw, hh, hd), (hw, hh, hd), (hw, hh, -hd), (-hw, hh, -hd), normal: (0, 1, 0))
    }
}

/// Animatable 3D solid acrylic jewel-case stage that interpolates `(yawDegrees, pitchDegrees)`
/// on every 60 FPS CoreAnimation frame inside `withAnimation(.spring(...))`, keeping all 6
/// cuboid faces tightly locked at every angle with zero edge gaps or offscreen blur overhead.
struct OneTapeDuoCaseCuboidView<Front: View, Back: View>: View, Animatable {
    var yawDegrees: Double
    var pitchDegrees: Double
    let caseSize: CGSize
    let depth: CGFloat
    let canvasSize: CGSize
    let collection: MusicCollection
    let palette: OneTapeCasePalette
    let formatBadge: String
    let isDarkCassetteShell: Bool
    @ViewBuilder let front: (_ specularShift: CGFloat) -> Front
    @ViewBuilder let back: (_ specularShift: CGFloat) -> Back

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(yawDegrees, pitchDegrees) }
        set {
            yawDegrees = newValue.first
            pitchDegrees = newValue.second
        }
    }

    private var normalizedYaw: Double {
        let mod = yawDegrees.truncatingRemainder(dividingBy: 360.0)
        return mod < 0 ? mod + 360.0 : mod
    }

    private var isSettledFlatFront: Bool {
        (normalizedYaw < 0.15 || normalizedYaw > 359.85) && abs(pitchDegrees) < 0.15
    }

    private var isSettledFlatBack: Bool {
        abs(normalizedYaw - 180.0) < 0.15 && abs(pitchDegrees) < 0.15
    }

    var body: some View {
        let yawRad = yawDegrees * .pi / 180.0
        let glareShift = CGFloat(sin(yawRad)) * 0.28

        ZStack(alignment: .topLeading) {
            if isSettledFlatFront {
                front(0)
                    .frame(width: caseSize.width, height: caseSize.height)
                    .position(x: canvasSize.width * 0.5, y: canvasSize.height * 0.5)
            } else if isSettledFlatBack {
                back(0)
                    .frame(width: caseSize.width, height: caseSize.height)
                    .position(x: canvasSize.width * 0.5, y: canvasSize.height * 0.5)
            } else {
                let proj = OneTapeDuoCaseCuboidProjection(
                    caseSize: caseSize,
                    depth: depth,
                    yawDegrees: yawDegrees,
                    pitchDegrees: pitchDegrees,
                    canvasSize: canvasSize
                )
                let fFront = proj.front
                let fBack = proj.back
                let fLeft = proj.leftSpine
                let fRight = proj.rightOpening
                let fTop = proj.topCap
                let fBottom = proj.bottomCap
                let sideSize = CGSize(width: depth, height: caseSize.height)
                let capSize = CGSize(width: caseSize.width, height: depth)

                if fTop.isFrontFacing {
                    OneTapeDuoCaseEndCapWall(palette: palette, isTop: true)
                        .frame(width: capSize.width, height: capSize.height)
                        .overlay(.black.opacity(fTop.shadeAmount))
                        .clipped()
                        .drawingGroup(opaque: false)
                        .projectionEffect(OneTapeCaseProjection.transform(size: capSize, corners: fTop.corners))
                        .zIndex(Double(fTop.averageZ))
                        .allowsHitTesting(false)
                }

                if fBottom.isFrontFacing {
                    OneTapeDuoCaseEndCapWall(palette: palette, isTop: false)
                        .frame(width: capSize.width, height: capSize.height)
                        .overlay(.black.opacity(fBottom.shadeAmount))
                        .clipped()
                        .drawingGroup(opaque: false)
                        .projectionEffect(OneTapeCaseProjection.transform(size: capSize, corners: fBottom.corners))
                        .zIndex(Double(fBottom.averageZ))
                        .allowsHitTesting(false)
                }

                if fLeft.isFrontFacing {
                    OneTapeDuoCaseHingedSpineWall(
                        collection: collection,
                        palette: palette,
                        formatBadge: formatBadge,
                        depth: depth,
                        height: caseSize.height
                    )
                    .frame(width: sideSize.width, height: sideSize.height)
                    .overlay(.black.opacity(fLeft.shadeAmount * 0.85))
                    .clipped()
                    .drawingGroup(opaque: false)
                    .projectionEffect(OneTapeCaseProjection.transform(size: sideSize, corners: fLeft.corners))
                    .zIndex(Double(fLeft.averageZ))
                    .allowsHitTesting(false)
                }

                if fRight.isFrontFacing {
                    OneTapeDuoCaseClamshellEdgeWall(
                        palette: palette,
                        isDarkCassetteShell: isDarkCassetteShell,
                        depth: depth,
                        height: caseSize.height
                    )
                    .frame(width: sideSize.width, height: sideSize.height)
                    .overlay(.black.opacity(fRight.shadeAmount * 0.85))
                    .clipped()
                    .drawingGroup(opaque: false)
                    .projectionEffect(OneTapeCaseProjection.transform(size: sideSize, corners: fRight.corners))
                    .zIndex(Double(fRight.averageZ))
                    .allowsHitTesting(false)
                }

                if fFront.isFrontFacing {
                    front(glareShift)
                        .frame(width: caseSize.width, height: caseSize.height)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                .fill(.black.opacity(fFront.shadeAmount * 0.72))
                                .allowsHitTesting(false)
                        )
                        .clipped()
                        .drawingGroup(opaque: false)
                        .projectionEffect(OneTapeCaseProjection.transform(size: caseSize, corners: fFront.corners))
                        .zIndex(Double(fFront.averageZ))
                }

                if fBack.isFrontFacing {
                    back(-glareShift)
                        .frame(width: caseSize.width, height: caseSize.height)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                .fill(.black.opacity(fBack.shadeAmount * 0.72))
                                .allowsHitTesting(false)
                        )
                        .clipped()
                        .drawingGroup(opaque: false)
                        .projectionEffect(OneTapeCaseProjection.transform(size: caseSize, corners: fBack.corners))
                        .zIndex(Double(fBack.averageZ))
                }
            }
        }
        .frame(width: canvasSize.width, height: canvasSize.height, alignment: .topLeading)
    }
}

/// Thick `~54 pt` translucent hinged spine wall of the 3D Norelco cassette jewel box:
/// shows the album-tinted rear tray + printed vertical J-Card paper spine (`TITLE · ARTIST · C60`)
/// + center two-piece clamshell hinge seam + bright light-piped clear front lid thickness.
struct OneTapeDuoCaseHingedSpineWall: View {
    let collection: MusicCollection
    let palette: OneTapeCasePalette
    let formatBadge: String
    let depth: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack {
            // Outer molded translucent album-colored acrylic wall
            LinearGradient(
                stops: [
                    .init(color: palette.caseSideDeep, location: 0.0),
                    .init(color: palette.caseSide, location: 0.34),
                    .init(color: palette.caseSideHighlight.opacity(0.88), location: 0.62),
                    .init(color: .white.opacity(0.68), location: 0.88),
                    .init(color: palette.caseSideHighlight.opacity(0.92), location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )

            // Recessed printed paper J-card spine strip visible behind the clear lid plastic
            ZStack {
                LinearGradient(
                    colors: [palette.paper, palette.paperShadow],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Top color index bar matching the crate spine
                VStack(spacing: 0) {
                    Rectangle().fill(palette.accentStrip).frame(height: 14)
                    Spacer(minLength: 0)
                }

                // Vertical album title + artist + format mark
                HStack(spacing: 12) {
                    Text(collection.title.uppercased())
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(palette.ink)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    if !collection.subtitle.isEmpty {
                        Text(collection.subtitle.uppercased())
                            .font(.system(size: 9.2, weight: .medium))
                            .foregroundStyle(palette.ink.opacity(0.62))
                            .lineLimit(1)
                    }
                    Text(formatBadge)
                        .font(.custom("GeistMono-Regular", size: 8.5))
                        .foregroundStyle(palette.ink.opacity(0.55))
                }
                .padding(.horizontal, 16)
                .frame(width: height - 22, height: max(22, depth - 14))
                .rotationEffect(.degrees(90))
            }
            .frame(width: max(22, depth - 14), height: height - 18)
            .clipShape(RoundedRectangle(cornerRadius: 2.5, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .strokeBorder(.black.opacity(0.32), lineWidth: 0.9)
            }

            // Physical two-piece clamshell seam & specular refraction line running down the spine
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                Rectangle().fill(.black.opacity(0.42)).frame(width: 1.1)
                Rectangle().fill(.white.opacity(0.48)).frame(width: 1.0)
                Spacer().frame(width: depth * 0.24)
            }

            // Glossy acrylic reflection sweeping across the spine face
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.26), location: 0.0),
                    .init(color: .clear, location: 0.32),
                    .init(color: .white.opacity(0.14), location: 0.68),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Crisp clear polycarbonate double outer bevel
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.84), palette.caseSideHighlight.opacity(0.75), .white.opacity(0.58)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.6
                )
        }
        .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
    }
}

/// Thick `~54 pt` right-hand clamshell opening edge wall: reveals the overlapping clear front lid
/// lip, translucent peek at the inner cassette shell edge seated inside, and smoked tray thumb recess.
struct OneTapeDuoCaseClamshellEdgeWall: View {
    let palette: OneTapeCasePalette
    let isDarkCassetteShell: Bool
    let depth: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack {
            // Left = Clear front lid wall; Right = Album-tinted smoked rear tray wall
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.76), location: 0.0),
                    .init(color: palette.caseSideHighlight.opacity(0.84), location: 0.14),
                    .init(color: palette.caseSide.opacity(0.88), location: 0.44),
                    .init(color: .black.opacity(0.52), location: 0.50), // Clamshell opening split
                    .init(color: palette.caseSideDeep.opacity(0.95), location: 0.58),
                    .init(color: palette.caseSide.opacity(0.86), location: 0.86),
                    .init(color: palette.caseSideHighlight.opacity(0.78), location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )

            // Subtle translucent peek of the seated cassette tape shell inside the clear case
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: isDarkCassetteShell
                            ? [Color(white: 0.18).opacity(0.72), Color(white: 0.10).opacity(0.76)]
                            : [Color(red: 0.90, green: 0.89, blue: 0.85).opacity(0.66), Color(red: 0.78, green: 0.77, blue: 0.73).opacity(0.62)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: depth * 0.42, height: height * 0.78)
                .overlay {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .strokeBorder(.black.opacity(0.28), lineWidth: 0.8)
                }

            // Molded center clamshell seam + thumb-opening indent notch
            VStack(spacing: 0) {
                Rectangle().fill(.black.opacity(0.45)).frame(width: 1.2)
            }
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(.white.opacity(0.32))
                .frame(width: 4.5, height: 42)
                .overlay {
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .strokeBorder(.black.opacity(0.36), lineWidth: 0.7)
                }

            // Crisp specular outer plastic rim
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.80), palette.caseSideHighlight.opacity(0.70), .white.opacity(0.54)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        }
        .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
    }
}

/// Top or bottom thick clear acrylic end cap visible whenever the user pitches the box slightly
/// up or down while spinning it horizontally.
struct OneTapeDuoCaseEndCapWall: View {
    let palette: OneTapeCasePalette
    let isTop: Bool

    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: palette.caseSideDeep, location: 0.0),
                    .init(color: palette.caseSide, location: 0.42),
                    .init(color: .black.opacity(0.48), location: 0.50),
                    .init(color: palette.caseSideHighlight.opacity(0.85), location: 0.62),
                    .init(color: .white.opacity(0.72), location: 1.0)
                ],
                startPoint: isTop ? .top : .bottom,
                endPoint: isTop ? .bottom : .top
            )

            Rectangle()
                .strokeBorder(.white.opacity(0.66), lineWidth: 1.3)
        }
    }
}

/// Full-canvas cross-fold flying cassette layer mounted at `OneTapeDuoOpenPlayerView` root.
/// Animates the actual styled `OneTapeCassetteArtwork` smoothly out of the opened left acrylic
/// case, right across the center hinge fold, and down onto the right cassette bay spindles.
struct OneTapeDuoCrossFoldTransferView: View {
    let flight: OneTapeDuoCrossFoldFlight
    let appearance: OneTapeAppearance
    let customPrint: OneTapeResolvedPrint?
    let reduceMotion: Bool

    @State private var progress: CGFloat = 0

    var body: some View {
        let src = flight.sourceRect
        let dst = flight.targetRect
        let isHorizontal = flight.splitAxis == .horizontal
        let nativeSize = OneTapeCassetteStandard.portraitCanvasSize

        // Smooth S-arc across the hinge fold: rises slightly mid-flight for tangible physical clearance
        let arcLift: CGFloat = sin(progress * .pi)
        let cx = src.midX + (dst.midX - src.midX) * progress
        let cy = src.midY + (dst.midY - src.midY) * progress - arcLift * (isHorizontal ? 26 : 12)

        let srcW = max(120, src.width * 0.86)
        let srcScale = srcW / nativeSize.width
        let dstScale = isHorizontal
            ? (dst.width / nativeSize.width)
            : (dst.width / nativeSize.height)
        let liveScale = srcScale + (dstScale - srcScale) * progress + arcLift * 0.055
        let rotationDeg: Double = isHorizontal ? Double(arcLift) * -4.0 : Double(-90.0 * progress)
        let bankYDeg: Double = isHorizontal ? Double(arcLift) * -14.0 : 0.0

        ZStack {
            // Soft floating shadow cast on the unibody directly beneath the airborne cassette
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    EllipticalGradient(
                        stops: [
                            .init(color: .black.opacity(0.46 * Double(0.35 + 0.65 * arcLift)), location: 0.0),
                            .init(color: .black.opacity(0.18 * Double(0.35 + 0.65 * arcLift)), location: 0.62),
                            .init(color: .clear, location: 1.0)
                        ],
                        center: .center,
                        startRadiusFraction: 0.0,
                        endRadiusFraction: 0.56
                    )
                )
                .frame(width: nativeSize.width * liveScale * 1.12, height: nativeSize.height * liveScale * 1.08)
                .rotationEffect(.degrees(rotationDeg))
                .position(x: cx + 10 * arcLift, y: cy + 20 * arcLift + 8)

            // Actual styled physical cassette matching the user's current tape finish
            OneTapeCassetteArtwork(
                appearance: appearance,
                showsFineTexture: false,
                cassetteReadout: flight.readout,
                customPrint: customPrint
            )
            .frame(width: nativeSize.width, height: nativeSize.height)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(.white.opacity(0.28 * Double(arcLift)), lineWidth: 1.2)
            }
            .scaleEffect(liveScale)
            .rotationEffect(.degrees(rotationDeg))
            .rotation3DEffect(.degrees(bankYDeg), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .position(x: cx, y: cy)
        }
        .allowsHitTesting(false)
        .onAppear {
            if reduceMotion {
                progress = 1
            } else {
                withAnimation(.timingCurve(0.22, 0.86, 0.28, 1.0, duration: 0.44)) {
                    progress = 1
                }
            }
        }
    }
}
