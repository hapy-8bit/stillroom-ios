import SwiftUI

/// High-reflectivity mirror-chrome plated cassette shell driven by the device's
/// gyroscope tilt (zero camera access, zero thermal overhead). Uses the exact
/// `376.33 × 576` classic silhouette so all brand prints, doodles, drawings,
/// and halftone photo prints register cleanly on the polished metal face.
struct OneTapeChromeShellOverlay: View {
    let size: CGSize
    var tiltMonitor: OneTapeTiltMonitor? = nil

    var body: some View {
        if let tiltMonitor {
            OneTapeLiveChromeShell(size: size, tiltMonitor: tiltMonitor)
        } else {
            OneTapeChromeShellCanvas(size: size, tilt: CGSize(width: 0.26, height: -0.18))
        }
    }
}

/// Leaf observer so 30Hz tilt updates only re-render the mirror reflection layer
/// without invalidating reel motion or parent glass controls.
private struct OneTapeLiveChromeShell: View {
    let size: CGSize
    @ObservedObject var tiltMonitor: OneTapeTiltMonitor

    var body: some View {
        OneTapeChromeShellCanvas(size: size, tilt: tiltMonitor.tilt)
    }
}

private struct OneTapeChromeShellCanvas: View {
    let size: CGSize
    let tilt: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            chromeReflectionSurface
                .mask {
                    OneTapeChromeCutoutShape(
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

            // Neutralized physical shell shading restores machined screw wells,
            // perimeter bevels, and 77pt hub collar depth over the chrome mirror.
            Image("OneTapeClassicShell")
                .resizable()
                .frame(width: size.width, height: size.height)
                .saturation(0.0)
                .contrast(1.18)
                .brightness(0.10)
                .blendMode(.multiply)
                .opacity(0.56)

            chromeHardwareHighlights
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var chromeReflectionSurface: some View {
        Canvas { context, canvasSize in
            let rect = CGRect(origin: .zero, size: canvasSize)
            let tx = max(-1.0, min(1.0, Double(tilt.width)))
            let ty = max(-1.0, min(1.0, Double(tilt.height)))

            // 1. Authentic liquid-chrome horizon reflection gradient:
            // real polished chrome shows a sharp dark horizon seam separating
            // bright studio skylight from deep architectural floor bounce.
            let horizonShift = ty * 0.16 + tx * 0.11
            let h0 = max(0.08, min(0.86, 0.44 + horizonShift))
            let start = CGPoint(
                x: canvasSize.width * (0.14 - tx * 0.22),
                y: canvasSize.height * (0.04 - ty * 0.12)
            )
            let end = CGPoint(
                x: canvasSize.width * (0.86 - tx * 0.18),
                y: canvasSize.height * (0.96 - ty * 0.10)
            )
            let envGradient = Gradient(stops: [
                .init(color: Color(red: 0.72, green: 0.75, blue: 0.79), location: 0.00),
                .init(color: Color(red: 0.96, green: 0.98, blue: 1.00), location: max(0.05, h0 - 0.24)),
                .init(color: Color(red: 0.80, green: 0.84, blue: 0.89), location: max(0.06, h0 - 0.07)),
                // Sharp dark horizon reflection band characteristic of mirror chrome
                .init(color: Color(red: 0.15, green: 0.17, blue: 0.20), location: h0),
                .init(color: Color(red: 0.28, green: 0.30, blue: 0.34), location: min(0.92, h0 + 0.06)),
                // Warm studio bounce below horizon
                .init(color: Color(red: 0.84, green: 0.82, blue: 0.80), location: min(0.95, h0 + 0.18)),
                .init(color: Color(red: 0.98, green: 0.99, blue: 1.00), location: min(0.98, h0 + 0.30)),
                .init(color: Color(red: 0.56, green: 0.59, blue: 0.64), location: 1.00)
            ])
            context.fill(
                Path(rect),
                with: .linearGradient(envGradient, startPoint: start, endPoint: end)
            )

            // 2. Primary gliding diagonal specular softbox ribbon.
            let ribbonCenterX = canvasSize.width * (0.50 + tx * 0.36)
            let ribbonCenterY = canvasSize.height * (0.48 + ty * 0.30)
            let ribbonStart = CGPoint(x: ribbonCenterX - 190, y: ribbonCenterY - 220)
            let ribbonEnd = CGPoint(x: ribbonCenterX + 190, y: ribbonCenterY + 220)
            let specular = Gradient(stops: [
                .init(color: .clear, location: 0.00),
                .init(color: Color(red: 0.90, green: 0.95, blue: 1.00).opacity(0.24), location: 0.36),
                .init(color: .white.opacity(0.66), location: 0.49),
                .init(color: Color(red: 1.00, green: 0.97, blue: 0.93).opacity(0.20), location: 0.60),
                .init(color: .clear, location: 1.00)
            ])
            context.fill(
                Path(rect),
                with: .linearGradient(specular, startPoint: ribbonStart, endPoint: ribbonEnd)
            )

            // 3. Secondary counter-glint catching the opposite bevel as you rock the phone.
            let glintCenter = CGPoint(
                x: canvasSize.width * (0.76 - tx * 0.28),
                y: canvasSize.height * (0.24 - ty * 0.24)
            )
            context.fill(
                Path(rect),
                with: .radialGradient(
                    Gradient(colors: [
                        Color.white.opacity(0.42),
                        Color(red: 0.78, green: 0.86, blue: 0.96).opacity(0.14),
                        .clear
                    ]),
                    center: glintCenter,
                    startRadius: 4,
                    endRadius: 210
                )
            )

            // 4. Elevated trapezoid head-bridge plane with subtly offset reflection angle.
            let bridge = chromeTrapezoidPath(inset: 0)
            context.fill(
                bridge,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color(red: 0.92, green: 0.94, blue: 0.97).opacity(0.55), location: 0.0),
                        .init(color: Color(red: 0.22, green: 0.24, blue: 0.28).opacity(0.32), location: 0.52),
                        .init(color: Color(red: 0.85, green: 0.87, blue: 0.90).opacity(0.42), location: 1.0)
                    ]),
                    startPoint: CGPoint(x: 14, y: 102 + ty * 36),
                    endPoint: CGPoint(x: 102, y: 474 + ty * 36)
                )
            )
        }
        .frame(width: size.width, height: size.height)
    }

    private var chromeHardwareHighlights: some View {
        Canvas { context, _ in
            let tx = max(-1.0, min(1.0, Double(tilt.width)))
            let ty = max(-1.0, min(1.0, Double(tilt.height)))

            // Chamfered perimeter rim catchlight.
            let outerRim = Path(
                roundedRect: CGRect(x: 15.2, y: 14.9, width: 345.6, height: 545.6),
                cornerRadius: 14.8
            )
            context.stroke(
                outerRim,
                with: .linearGradient(
                    Gradient(colors: [
                        .white.opacity(0.82),
                        Color(white: 0.35).opacity(0.35),
                        .white.opacity(0.68),
                        .black.opacity(0.35)
                    ]),
                    startPoint: CGPoint(x: 15 - tx * 45, y: 15 - ty * 45),
                    endPoint: CGPoint(x: 360 - tx * 45, y: 560 - ty * 45)
                ),
                lineWidth: 1.15
            )

            // Subtle milled label-recess hairline frame.
            let labelFrame = Path(roundedRect: CGRect(x: 112, y: 42, width: 224, height: 492), cornerRadius: 6)
            context.stroke(labelFrame, with: .color(.black.opacity(0.20)), lineWidth: 0.85)
            let labelInner = Path(roundedRect: CGRect(x: 113, y: 43, width: 222, height: 490), cornerRadius: 5.5)
            context.stroke(labelInner, with: .color(.white.opacity(0.45)), lineWidth: 0.6)

            // Head-bridge machined bevel edge.
            context.stroke(chromeTrapezoidPath(inset: 0.5), with: .color(.white.opacity(0.55)), lineWidth: 0.8)
            context.stroke(chromeTrapezoidPath(inset: 1.5), with: .color(.black.opacity(0.26)), lineWidth: 0.7)

            // Center window recessed metallic collar.
            let windowRect = CGRect(x: 193, y: 224, width: 22, height: 127)
            let windowPath = Path(roundedRect: windowRect, cornerSize: CGSize(width: 11, height: 11))
            context.stroke(windowPath, with: .color(.black.opacity(0.42)), lineWidth: 1.4)
            context.stroke(
                Path(roundedRect: windowRect.insetBy(dx: -1.1, dy: -1.1), cornerSize: CGSize(width: 12, height: 12)),
                with: .color(.white.opacity(0.62)),
                lineWidth: 0.75
            )

            // Twin spindle collar bevels.
            for center in [OneTapeCassetteStandard.portraitSupplyCenter, OneTapeCassetteStandard.portraitTakeupCenter] {
                let ring = Path(ellipseIn: CGRect(x: center.x - 37.5, y: center.y - 37.5, width: 75, height: 75))
                context.stroke(ring, with: .color(.black.opacity(0.45)), lineWidth: 1.5)
                let outer = Path(ellipseIn: CGRect(x: center.x - 38.8, y: center.y - 38.8, width: 77.6, height: 77.6))
                context.stroke(outer, with: .color(.white.opacity(0.58)), lineWidth: 0.75)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func chromeTrapezoidPath(inset: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 14 + inset, y: 102 + inset * 1.4))
        path.addLine(to: CGPoint(x: 102 - inset, y: 121 + inset * 1.2))
        path.addLine(to: CGPoint(x: 102 - inset, y: 455 - inset * 1.2))
        path.addLine(to: CGPoint(x: 14 + inset, y: 474 - inset * 1.4))
        path.closeSubpath()
        return path
    }
}

private struct OneTapeChromeCutoutShape: Shape {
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
