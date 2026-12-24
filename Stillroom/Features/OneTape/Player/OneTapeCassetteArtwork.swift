import SwiftUI

/// Material coordinates use logical points within the portrait cassette canvas.
/// Classic uses verified reference layers. Approved sculpted shells use text-free
/// photographic molding and separately turning drives. Legacy colored shells
/// remain native material studies, not recovered full-size reference packs.
struct OneTapeCassetteArtwork: View {
    let appearance: OneTapeAppearance
    var showsPrint = true
    var showsFineTexture = true
    var isFrosted = false
    var supplyAngle: Angle = .zero
    var takeupAngle: Angle = .zero
    var tapeProgress: Double = 0
    var reelExposureDegrees: Double = 0
    var cassetteReadout: OneTapeCassetteReadout = .empty
    var customPrint: OneTapeResolvedPrint? = nil
    var tiltMonitor: OneTapeTiltMonitor? = nil

    private let size = OneTapeCassetteStandard.portraitCanvasSize
    private let supply = OneTapeCassetteStandard.portraitSupplyCenter
    private let takeup = OneTapeCassetteStandard.portraitTakeupCenter

    var body: some View {
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                if appearance.tapeStyle == .clear {
                    OneTapeClearInteriorDeck(size: size)
                } else if appearance.tapeStyle == .window {
                    OneTapeWindowInteriorDeck(size: size)
                } else if appearance.tapeStyle != .bronze && !appearance.tapeStyle.isSculpted && !appearance.tapeStyle.isBespoke {
                    plate("OneTapeClassicStill")
                }
                material
            }
            .blur(radius: isFrosted && appearance.tapeStyle != .classic ? 1.8 : 0)
            // Multiply light instead of subtracting it: an additive brightness
            // reduction clips the already-dark graphite relief to solid black.
            .colorMultiply(isFrosted && appearance.tapeStyle != .classic ? Color(white: 0.82) : .white)
            if showsPrint {
                OneTapeBrandPrint(appearance: appearance, cassetteReadout: cassetteReadout, customPrint: customPrint)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    @ViewBuilder private var material: some View {
        switch appearance.tapeStyle {
        case .classic:
            mechanisms(exposed: false)
            plate("OneTapeClassicShell")
        case .graphite:
            mechanisms(exposed: false)
            OneTapeGraphiteShell(
                size: size,
                shellAssetName: materialAsset("OneTapeClassicShell"),
                showsFineTexture: showsFineTexture
            )
        case .chromeMirror:
            mechanisms(exposed: false)
            OneTapeChromeShellOverlay(size: size, tiltMonitor: tiltMonitor)
        case .clear:
            mechanisms(exposed: true)
            OneTapeClearShellOverlay(size: size)
        case .window:
            mechanisms(exposed: true)
            OneTapeWindowShellOverlay(size: size, shellAssetName: materialAsset("OneTapeClassicShell"))
        case .memphis:
            mechanisms(exposed: false)
            OneTapeMemphisShell(size: size)
        case .bronze:
            OneTapeBronzeCassette(supplyAngle: supplyAngle, takeupAngle: takeupAngle,
                tapeProgress: tapeProgress, reelExposureDegrees: reelExposureDegrees,
                reelColor: appearance.reelColor)
        case .armature, .fieldNotes, .silverOval, .twinArc:
            OneTapeBespokeCassette(style: appearance.tapeStyle, supplyAngle: supplyAngle,
                takeupAngle: takeupAngle, tapeProgress: tapeProgress, reelExposureDegrees: reelExposureDegrees,
                reelColor: appearance.reelColor)
        case .strata, .facet, .islands, .ribs, .stream, .eclipse:
            OneTapeMouldedCassette(style: appearance.tapeStyle, supplyAngle: supplyAngle,
                takeupAngle: takeupAngle, tapeProgress: tapeProgress, reelExposureDegrees: reelExposureDegrees,
                showsFineTexture: showsFineTexture, reelColor: appearance.reelColor)
        }
    }

    private func plate(_ name: String) -> some View {
        Image(materialAsset(name))
            .resizable()
            .frame(width: size.width, height: size.height)
    }

    private func mechanisms(exposed: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            let radii = OneTapeTapeGeometry.radii(progress: tapeProgress)
            pack("OneTapeClassicPackSupply", radius: radii.supply, center: supply)
            pack("OneTapeClassicPackTakeup", radius: radii.takeup, center: takeup)
            if exposed {
                metalReel(center: supply)
                metalReel(center: takeup)
            }
            hub("OneTapeClassicSpinSupply", center: supply)
            hub("OneTapeClassicSpinTakeup", center: takeup)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func pack(_ name: String, radius: CGFloat, center: CGPoint) -> some View {
        // Asset pixels are resolved once by the catalog. The crop radius is a
        // physical tape-pack radius in logical points, independent of UI scale.
        Image(materialAsset(name))
            .resizable()
            .frame(width: 694 / 3, height: 694 / 3)
            .opacity(appearance.tapeStyle == .window ? 0.28 : 1)
            .mask(Circle().frame(width: radius * 2, height: radius * 2))
            .drawingGroup()
            .modifier(OneTapeReelExposure(angle: center == supply ? supplyAngle : takeupAngle,
                spread: reelExposureDegrees))
            .position(center)
    }

    private func hub(_ name: String, center: CGPoint) -> some View {
        let angle = center == supply ? supplyAngle : takeupAngle
        let diameter = OneTapeCassetteStandard.classicGearFrameDiameter
        return Group {
            if let reelColor = appearance.reelColor {
                OneTapeReelGearView(
                    color: reelColor,
                    diameter: diameter,
                    angle: angle,
                    reelExposureDegrees: reelExposureDegrees
                )
            } else {
                Image(materialAsset(name))
                    .resizable()
                    .frame(width: diameter, height: diameter)
                    .modifier(OneTapeReelExposure(angle: angle, spread: reelExposureDegrees))
            }
        }
        .position(center)
    }

    private func materialAsset(_ name: String) -> String {
        guard isFrosted, appearance.tapeStyle == .classic else { return name }
        switch name {
        case "OneTapeClassicStill": return "OneTapeCoverClassicStill"
        case "OneTapeClassicShell": return "OneTapeCoverClassicShell"
        case "OneTapeClassicSpinSupply": return "OneTapeCoverClassicSpinSupply"
        case "OneTapeClassicSpinTakeup": return "OneTapeCoverClassicSpinTakeup"
        case "OneTapeClassicPackSupply": return "OneTapeCoverClassicPackSupply"
        case "OneTapeClassicPackTakeup": return "OneTapeCoverClassicPackTakeup"
        default: return name
        }
    }

    private func metalReel(center: CGPoint) -> some View {
        let angle = center == supply ? supplyAngle : takeupAngle
        return OneTapeMetalReelView(
            diameter: 224,
            style: appearance.reelStyle,
            finish: appearance.reelFinish,
            angle: angle,
            reelExposureDegrees: reelExposureDegrees
        )
        .position(center)
    }
}

/// Photorealistic matte-black ABS cassette shell (经典黑) with studio rim
/// lighting, molded short-edge thumb grip lines, fine outer spine traction
/// ribs, chamfered label-well recess, and deterministic matte grain.
private struct OneTapeGraphiteShell: View {
    let size: CGSize
    let shellAssetName: String
    let showsFineTexture: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            Image(shellAssetName)
                .resizable()
                .frame(width: size.width, height: size.height)
                .saturation(0.08)
                .colorMultiply(Color(red: 0.215, green: 0.220, blue: 0.232))
                .contrast(1.18)

            shellReliefCanvas
                .mask {
                    Image(shellAssetName)
                        .resizable()
                        .frame(width: size.width, height: size.height)
                }
        }
        .frame(width: size.width, height: size.height)
        .drawingGroup()
    }

    private var shellReliefCanvas: some View {
        Canvas { context, _ in
            let shellRect = CGRect(x: 14, y: 13.7, width: 348, height: 548)
            let shellPath = Path(roundedRect: shellRect, cornerRadius: 15.5)

            // Overhead directional studio key-light falloff across matte black ABS.
            context.fill(
                shellPath,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: .white.opacity(0.095), location: 0.00),
                        .init(color: .white.opacity(0.025), location: 0.28),
                        .init(color: .clear, location: 0.56),
                        .init(color: .black.opacity(0.24), location: 1.00)
                    ]),
                    startPoint: CGPoint(x: 356, y: 24),
                    endPoint: CGPoint(x: 24, y: 556)
                )
            )

            // Crisp chamfered perimeter highlight along the molded casing edge.
            context.stroke(
                Path(roundedRect: shellRect.insetBy(dx: 1.0, dy: 1.0), cornerRadius: 14.8),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: .white.opacity(0.18), location: 0.0),
                        .init(color: .white.opacity(0.05), location: 0.5),
                        .init(color: .black.opacity(0.45), location: 1.0)
                    ]),
                    startPoint: CGPoint(x: 360, y: 20),
                    endPoint: CGPoint(x: 16, y: 560)
                ),
                lineWidth: 1.0
            )

            // Molded recessed label well: subtle satin inner pocket framed by bevels.
            let labelWell = CGRect(x: 112, y: 58, width: 224, height: 460)
            let labelPath = Path(roundedRect: labelWell, cornerRadius: 8)
            context.fill(labelPath, with: .color(.black.opacity(0.14)))
            context.stroke(labelPath, with: .color(.black.opacity(0.68)), lineWidth: 1.1)
            context.stroke(
                Path(roundedRect: labelWell.offsetBy(dx: 0.6, dy: 0.7), cornerRadius: 8),
                with: .color(.white.opacity(0.11)),
                lineWidth: 0.75
            )

            // Twin short-edge thumb grip line pads (top & bottom in portrait = left &
            // right grip edges in horizontal handhold) staying clear of corner screws.
            drawGripLines(in: CGRect(x: 84, y: 22, width: 208, height: 22), context: &context)
            drawGripLines(in: CGRect(x: 84, y: 532, width: 208, height: 22), context: &context)

            // Fine molded traction ribs along the outer top-spine bevel (portrait right).
            drawSpineRibs(context: &context)

            // Trapezoid head-bridge molded facet lighting & recessed step shadow.
            var bridgeSlope = Path()
            bridgeSlope.move(to: CGPoint(x: 15, y: 103))
            bridgeSlope.addLine(to: CGPoint(x: 101, y: 122))
            bridgeSlope.addLine(to: CGPoint(x: 101, y: 454))
            bridgeSlope.addLine(to: CGPoint(x: 15, y: 473))
            context.stroke(bridgeSlope, with: .color(.white.opacity(0.14)), lineWidth: 0.9)
            var bridgeShadow = Path()
            bridgeShadow.move(to: CGPoint(x: 102.3, y: 122))
            bridgeShadow.addLine(to: CGPoint(x: 102.3, y: 454))
            context.stroke(bridgeShadow, with: .color(.black.opacity(0.55)), lineWidth: 1.4)

            // Center tape-window recessed bezel rim & subtle top catchlight.
            let windowRect = CGRect(x: 193, y: 224, width: 22, height: 127)
            context.stroke(
                Path(roundedRect: windowRect, cornerRadius: 11),
                with: .color(.white.opacity(0.14)),
                lineWidth: 0.9
            )

            // Subtle machined collar highlight around supply and take-up hubs.
            for center in [OneTapeCassetteStandard.portraitSupplyCenter,
                           OneTapeCassetteStandard.portraitTakeupCenter] {
                let collar = CGRect(x: center.x - 38.5, y: center.y - 38.5, width: 77, height: 77)
                context.stroke(
                    Path(ellipseIn: collar),
                    with: .linearGradient(
                        Gradient(colors: [.white.opacity(0.18), .black.opacity(0.55)]),
                        startPoint: CGPoint(x: collar.maxX, y: collar.minY),
                        endPoint: CGPoint(x: collar.minX, y: collar.maxY)
                    ),
                    lineWidth: 1.0
                )
            }

            // Fine deterministic matte ABS micro-stipple texture on the outer frame.
            if showsFineTexture {
                drawMatteStipple(shellRect: shellRect, labelWell: labelWell, context: &context)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func drawGripLines(in rect: CGRect, context: inout GraphicsContext) {
        let grooveCount = 6
        let step = rect.height / CGFloat(grooveCount)
        for index in 0..<grooveCount {
            let y = rect.minY + (CGFloat(index) + 0.5) * step
            // Deep molded groove trough
            var trough = Path()
            trough.move(to: CGPoint(x: rect.minX, y: y))
            trough.addLine(to: CGPoint(x: rect.maxX, y: y))
            context.stroke(trough, with: .color(.black.opacity(0.66)), lineWidth: 1.45)

            // Specular catchlight riding the raised ridge shoulder beside each groove
            var ridge = Path()
            ridge.move(to: CGPoint(x: rect.minX + 0.5, y: y + 1.25))
            ridge.addLine(to: CGPoint(x: rect.maxX - 0.5, y: y + 1.25))
            context.stroke(ridge, with: .color(.white.opacity(0.145)), lineWidth: 0.7)
        }
    }

    private func drawSpineRibs(context: inout GraphicsContext) {
        let xStart: CGFloat = 345.5
        let xEnd: CGFloat = 356.5
        let yMin: CGFloat = 80
        let yMax: CGFloat = 496
        let spacing: CGFloat = 4.5
        var y = yMin
        while y <= yMax {
            var groove = Path()
            groove.move(to: CGPoint(x: xStart, y: y))
            groove.addLine(to: CGPoint(x: xEnd, y: y))
            context.stroke(groove, with: .color(.black.opacity(0.55)), lineWidth: 1.05)

            var highlight = Path()
            highlight.move(to: CGPoint(x: xStart, y: y + 1.15))
            highlight.addLine(to: CGPoint(x: xEnd, y: y + 1.15))
            context.stroke(highlight, with: .color(.white.opacity(0.12)), lineWidth: 0.55)
            y += spacing
        }
    }

    private func drawMatteStipple(shellRect: CGRect, labelWell: CGRect, context: inout GraphicsContext) {
        for i in 0..<420 {
            let hx = hashUnit(UInt64(i * 73 + 19))
            let hy = hashUnit(UInt64(i * 131 + 47))
            let x = shellRect.minX + 6 + hx * (shellRect.width - 12)
            let y = shellRect.minY + 6 + hy * (shellRect.height - 12)
            let insideLabel = labelWell.contains(CGPoint(x: x, y: y))
            let bright = hashUnit(UInt64(i * 211 + 7)) > 0.5
            let alpha = (insideLabel ? 0.022 : 0.048) * (0.5 + 0.5 * hashUnit(UInt64(i * 37 + 3)))
            context.fill(
                Path(ellipseIn: CGRect(x: x, y: y, width: 1.1, height: 1.1)),
                with: .color(bright ? .white.opacity(alpha) : .black.opacity(alpha * 1.4))
            )
        }
    }

    private func hashUnit(_ value: UInt64) -> CGFloat {
        let mixed = (value ^ (value >> 13)) &* 1274126177
        return CGFloat((mixed ^ (mixed >> 16)) & 0xFFFF) / 65535.0
    }
}

/// Restrained architectural woven-linen shell (亚麻) composited under
/// neutralized `OneTapeClassicShell` lighting so the warm oatmeal flax weave,
/// quiet sand head-bridge, real screws and 77pt hub collars keep authentic 3D depth.
private struct OneTapeMemphisShell: View {
    let size: CGSize

    // Pre-compensated bright warm linen tones so multiplying `OneTapeClassicShell`
    // (~0.84 midtone) yields a calm natural oatmeal fabric finish.
    private let linenBase = Color(red: 0.99, green: 0.96, blue: 0.90)
    private let bridgeSand = Color(red: 0.95, green: 0.92, blue: 0.85)

    var body: some View {
        ZStack(alignment: .topLeading) {
            linenArtwork
                .mask {
                    OneTapeLinenCutoutShape(
                        bounds: CGRect(x: 14, y: 13.7, width: 348, height: 548),
                        cornerRadius: 15.5
                    )
                    .fill(.white, style: FillStyle(eoFill: true))
                }
                .mask {
                    Image("OneTapeClassicShell")
                        .resizable()
                        .frame(width: size.width, height: size.height)
                }
            Image("OneTapeClassicShell")
                .resizable()
                .frame(width: size.width, height: size.height)
                .saturation(0.16)
                .blendMode(.multiply)
        }
        .frame(width: size.width, height: size.height)
        .drawingGroup()
    }

    private var linenArtwork: some View {
        ZStack(alignment: .topLeading) {
            linenBase
            Canvas { context, _ in
                // Fine tactile warp and weft linen threads with soft organic slub variation.
                for col in 0..<150 {
                    let x = 14 + CGFloat(col) * (348.0 / 150.0)
                    let n = hashUnit(UInt64(col * 37 + 11))
                    var warp = Path()
                    warp.move(to: CGPoint(x: x, y: 14))
                    warp.addLine(to: CGPoint(x: x, y: 562))
                    let tint: Color = n > 0.52
                        ? .white.opacity(0.14 * n)
                        : Color(red: 0.48, green: 0.41, blue: 0.31).opacity(0.055 + 0.05 * n)
                    context.stroke(warp, with: .color(tint), lineWidth: n > 0.86 ? 1.0 : 0.55)
                }
                for row in 0..<240 {
                    let y = 14 + CGFloat(row) * (548.0 / 240.0)
                    let n = hashUnit(UInt64(row * 53 + 29))
                    var weft = Path()
                    weft.move(to: CGPoint(x: 14, y: y))
                    weft.addLine(to: CGPoint(x: 362, y: y))
                    let tint: Color = n > 0.48
                        ? Color(red: 1.0, green: 0.99, blue: 0.95).opacity(0.14 * n)
                        : Color(red: 0.44, green: 0.37, blue: 0.27).opacity(0.05 + 0.05 * n)
                    context.stroke(weft, with: .color(tint), lineWidth: n > 0.88 ? 1.05 : 0.55)
                }
                // Subtle warm woven border accent around the main label plane.
                let labelBorder = Path(roundedRect: CGRect(x: 112, y: 42, width: 224, height: 492), cornerRadius: 5)
                context.stroke(labelBorder,
                               with: .color(Color(red: 0.50, green: 0.43, blue: 0.34).opacity(0.16)),
                               lineWidth: 0.9)
            }
            OneTapeLinenTrapezoid(inset: 0)
                .fill(bridgeSand.opacity(0.75))
            OneTapeLinenTrapezoid(inset: 0.5)
                .stroke(Color(red: 0.46, green: 0.40, blue: 0.32).opacity(0.18), lineWidth: 0.8)
        }
        .frame(width: size.width, height: size.height)
    }

    private func hashUnit(_ value: UInt64) -> CGFloat {
        let mixed = (value ^ (value >> 13)) &* 1274126177
        return CGFloat((mixed ^ (mixed >> 16)) & 0xFFFF) / 65535.0
    }
}

private struct OneTapeLinenCutoutShape: Shape {
    let bounds: CGRect
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(roundedRect: bounds, cornerRadius: cornerRadius)
        for y in [OneTapeCassetteStandard.portraitSupplyCenter.y,
                  OneTapeCassetteStandard.portraitTakeupCenter.y] {
            path.addEllipse(in: CGRect(
                x: OneTapeCassetteStandard.portraitSupplyCenter.x - 37,
                y: y - 37,
                width: 74,
                height: 74
            ))
        }
        path.addRoundedRect(in: CGRect(x: 193, y: 224, width: 22, height: 127),
                            cornerSize: CGSize(width: 11, height: 11))
        return path
    }
}

private struct OneTapeLinenTrapezoid: Shape {
    let inset: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 14 + inset, y: 102 + inset * 1.4))
        path.addLine(to: CGPoint(x: 102 - inset, y: 121 + inset * 1.2))
        path.addLine(to: CGPoint(x: 102 - inset, y: 455 - inset * 1.2))
        path.addLine(to: CGPoint(x: 14 + inset, y: 474 - inset * 1.4))
        path.closeSubpath()
        return path
    }
}
