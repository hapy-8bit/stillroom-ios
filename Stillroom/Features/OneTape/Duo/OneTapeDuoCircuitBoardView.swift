import SwiftUI

/// Procedural industrial PCB circuit board rendered behind the unfolded iPhone Duo
/// deck (`951×669` wide and `669×951` upright with upper/lower fold-join bridge).
/// All traces, SMD packages, silkscreen labels, and live current pulses are drawn
/// in logical design coordinates and scale crisply across unfolded orientations.
struct OneTapeDuoCircuitBoardView: View {
    let boardColor: OneTapeDuoBoardColor
    let upright: Bool
    let isBook: Bool
    let blurred: Bool
    let lightsEnabled: Bool
    let isPlaying: Bool
    var visualization: AudioVisualizationSignal? = nil
    var libraryDimmed: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var shouldAnimateLights: Bool {
        lightsEnabled && isPlaying && !reduceMotion && scenePhase == .active && !libraryDimmed
    }

    var body: some View {
        ZStack {
            OneTapeDuoStaticPCB(boardColor: boardColor, upright: upright, isBook: isBook)
                .equatable()

            if lightsEnabled && !libraryDimmed {
                if shouldAnimateLights {
                    OneTapeDuoLiveCurrentOverlay(
                        boardColor: boardColor,
                        upright: upright,
                        visualization: visualization
                    )
                } else {
                    OneTapeDuoCurrentTracesCanvas(
                        boardColor: boardColor,
                        upright: upright,
                        phase: 0.25,
                        energy: 0.18,
                        ambientOnly: true
                    )
                }
            }
        }
        .blur(radius: blurred || libraryDimmed ? (libraryDimmed ? 10 : 5) : 0)
        .overlay {
            if libraryDimmed {
                Color.black.opacity(boardColor.isLightBoard ? 0.62 : 0.48)
            } else if blurred {
                Color.black.opacity(boardColor.isLightBoard ? 0.12 : 0.18)
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Palette

struct OneTapeDuoBoardPalette {
    let baseTop: Color
    let baseBottom: Color
    let copperPlane: Color
    let trace: Color
    let traceHighlight: Color
    let silkscreen: Color
    let chipBody: Color
    let pinMetal: Color
    let pulseCore: Color
    let pulseGlow: Color

    init(_ style: OneTapeDuoBoardColor) {
        switch style {
        case .original:
            baseTop = Color(red: 0.082, green: 0.090, blue: 0.098)
            baseBottom = Color(red: 0.048, green: 0.053, blue: 0.059)
            copperPlane = Color(red: 0.125, green: 0.138, blue: 0.150)
            trace = Color(red: 0.22, green: 0.24, blue: 0.26)
            traceHighlight = Color(red: 0.44, green: 0.41, blue: 0.34)
            silkscreen = Color.white.opacity(0.24)
            chipBody = Color(red: 0.04, green: 0.045, blue: 0.05)
            pinMetal = Color(red: 0.72, green: 0.68, blue: 0.56)
            pulseCore = Color(red: 1.00, green: 0.72, blue: 0.34)
            pulseGlow = Color(red: 0.96, green: 0.48, blue: 0.14)
        case .navy:
            baseTop = Color(red: 0.078, green: 0.125, blue: 0.200)
            baseBottom = Color(red: 0.045, green: 0.075, blue: 0.130)
            copperPlane = Color(red: 0.115, green: 0.175, blue: 0.265)
            trace = Color(red: 0.20, green: 0.31, blue: 0.44)
            traceHighlight = Color(red: 0.48, green: 0.63, blue: 0.78)
            silkscreen = Color.white.opacity(0.28)
            chipBody = Color(red: 0.04, green: 0.06, blue: 0.10)
            pinMetal = Color(red: 0.78, green: 0.76, blue: 0.66)
            pulseCore = Color(red: 0.54, green: 0.88, blue: 1.00)
            pulseGlow = Color(red: 0.22, green: 0.64, blue: 0.98)
        case .green:
            baseTop = Color(red: 0.075, green: 0.185, blue: 0.138)
            baseBottom = Color(red: 0.045, green: 0.120, blue: 0.088)
            copperPlane = Color(red: 0.110, green: 0.245, blue: 0.185)
            trace = Color(red: 0.20, green: 0.38, blue: 0.29)
            traceHighlight = Color(red: 0.60, green: 0.56, blue: 0.36)
            silkscreen = Color.white.opacity(0.30)
            chipBody = Color(red: 0.05, green: 0.06, blue: 0.055)
            pinMetal = Color(red: 0.84, green: 0.74, blue: 0.46)
            pulseCore = Color(red: 1.00, green: 0.84, blue: 0.42)
            pulseGlow = Color(red: 0.94, green: 0.58, blue: 0.16)
        case .dove:
            baseTop = Color(red: 0.64, green: 0.66, blue: 0.65)
            baseBottom = Color(red: 0.54, green: 0.56, blue: 0.55)
            copperPlane = Color(red: 0.58, green: 0.60, blue: 0.59)
            trace = Color(red: 0.44, green: 0.46, blue: 0.45)
            traceHighlight = Color(red: 0.78, green: 0.79, blue: 0.77)
            silkscreen = Color.black.opacity(0.32)
            chipBody = Color(red: 0.16, green: 0.17, blue: 0.18)
            pinMetal = Color(red: 0.86, green: 0.84, blue: 0.78)
            pulseCore = Color(red: 0.98, green: 0.50, blue: 0.18)
            pulseGlow = Color(red: 0.92, green: 0.36, blue: 0.08)
        case .cognac:
            baseTop = Color(red: 0.33, green: 0.18, blue: 0.12)
            baseBottom = Color(red: 0.21, green: 0.11, blue: 0.075)
            copperPlane = Color(red: 0.40, green: 0.23, blue: 0.15)
            trace = Color(red: 0.55, green: 0.35, blue: 0.22)
            traceHighlight = Color(red: 0.82, green: 0.62, blue: 0.40)
            silkscreen = Color(red: 0.96, green: 0.88, blue: 0.76).opacity(0.32)
            chipBody = Color(red: 0.09, green: 0.06, blue: 0.05)
            pinMetal = Color(red: 0.88, green: 0.74, blue: 0.48)
            pulseCore = Color(red: 1.00, green: 0.80, blue: 0.44)
            pulseGlow = Color(red: 0.96, green: 0.48, blue: 0.16)
        case .white:
            baseTop = Color(red: 0.88, green: 0.88, blue: 0.85)
            baseBottom = Color(red: 0.80, green: 0.80, blue: 0.77)
            copperPlane = Color(red: 0.83, green: 0.83, blue: 0.80)
            trace = Color(red: 0.66, green: 0.66, blue: 0.63)
            traceHighlight = Color(red: 0.95, green: 0.95, blue: 0.93)
            silkscreen = Color.black.opacity(0.30)
            chipBody = Color(red: 0.16, green: 0.17, blue: 0.18)
            pinMetal = Color(red: 0.78, green: 0.70, blue: 0.46)
            pulseCore = Color(red: 0.96, green: 0.46, blue: 0.14)
            pulseGlow = Color(red: 0.92, green: 0.36, blue: 0.08)
        }
    }
}

// MARK: - Canonical Trace Geometry

enum OneTapeDuoTraceRoutes {
    /// Normalized 0...1 trace polylines fanning from the deck into power/audio banks.
    static func routes(upright: Bool) -> [[CGPoint]] {
        if upright {
            return [
                // 6 parallel FoldJoin bus traces crossing the horizontal fold crease at y = 0.50
                [CGPoint(x: 0.27, y: 0.36), CGPoint(x: 0.27, y: 0.56), CGPoint(x: 0.22, y: 0.60), CGPoint(x: 0.12, y: 0.60)],
                [CGPoint(x: 0.295, y: 0.36), CGPoint(x: 0.295, y: 0.575), CGPoint(x: 0.24, y: 0.625), CGPoint(x: 0.12, y: 0.625)],
                [CGPoint(x: 0.32, y: 0.36), CGPoint(x: 0.32, y: 0.59), CGPoint(x: 0.27, y: 0.65), CGPoint(x: 0.16, y: 0.65)],
                [CGPoint(x: 0.68, y: 0.36), CGPoint(x: 0.68, y: 0.59), CGPoint(x: 0.73, y: 0.65), CGPoint(x: 0.84, y: 0.65)],
                [CGPoint(x: 0.705, y: 0.36), CGPoint(x: 0.705, y: 0.575), CGPoint(x: 0.76, y: 0.625), CGPoint(x: 0.88, y: 0.625)],
                [CGPoint(x: 0.73, y: 0.36), CGPoint(x: 0.73, y: 0.56), CGPoint(x: 0.78, y: 0.60), CGPoint(x: 0.88, y: 0.60)],
                // Upper deck peripheral routes
                [CGPoint(x: 0.08, y: 0.12), CGPoint(x: 0.18, y: 0.12), CGPoint(x: 0.22, y: 0.16), CGPoint(x: 0.22, y: 0.26)],
                [CGPoint(x: 0.92, y: 0.12), CGPoint(x: 0.82, y: 0.12), CGPoint(x: 0.78, y: 0.16), CGPoint(x: 0.78, y: 0.26)],
                [CGPoint(x: 0.08, y: 0.42), CGPoint(x: 0.14, y: 0.42), CGPoint(x: 0.18, y: 0.38), CGPoint(x: 0.18, y: 0.30)],
                [CGPoint(x: 0.92, y: 0.42), CGPoint(x: 0.86, y: 0.42), CGPoint(x: 0.82, y: 0.38), CGPoint(x: 0.82, y: 0.30)],
                // Lower board regulator & audio stage bus
                [CGPoint(x: 0.10, y: 0.78), CGPoint(x: 0.20, y: 0.78), CGPoint(x: 0.24, y: 0.83), CGPoint(x: 0.44, y: 0.83)],
                [CGPoint(x: 0.90, y: 0.78), CGPoint(x: 0.80, y: 0.78), CGPoint(x: 0.76, y: 0.83), CGPoint(x: 0.56, y: 0.83)],
                [CGPoint(x: 0.12, y: 0.90), CGPoint(x: 0.38, y: 0.90), CGPoint(x: 0.42, y: 0.86)],
                [CGPoint(x: 0.88, y: 0.90), CGPoint(x: 0.62, y: 0.90), CGPoint(x: 0.58, y: 0.86)]
            ]
        } else {
            return [
                // Left deck harness traces (DeckLeft_0..3)
                [CGPoint(x: 0.07, y: 0.24), CGPoint(x: 0.16, y: 0.24), CGPoint(x: 0.21, y: 0.30), CGPoint(x: 0.27, y: 0.30)],
                [CGPoint(x: 0.07, y: 0.35), CGPoint(x: 0.15, y: 0.35), CGPoint(x: 0.19, y: 0.39), CGPoint(x: 0.27, y: 0.39)],
                [CGPoint(x: 0.07, y: 0.55), CGPoint(x: 0.15, y: 0.55), CGPoint(x: 0.19, y: 0.51), CGPoint(x: 0.27, y: 0.51)],
                [CGPoint(x: 0.09, y: 0.74), CGPoint(x: 0.19, y: 0.74), CGPoint(x: 0.24, y: 0.67), CGPoint(x: 0.32, y: 0.67)],
                // Right deck harness traces (DeckRight_0..3)
                [CGPoint(x: 0.93, y: 0.24), CGPoint(x: 0.84, y: 0.24), CGPoint(x: 0.79, y: 0.30), CGPoint(x: 0.73, y: 0.30)],
                [CGPoint(x: 0.93, y: 0.35), CGPoint(x: 0.85, y: 0.35), CGPoint(x: 0.81, y: 0.39), CGPoint(x: 0.73, y: 0.39)],
                [CGPoint(x: 0.93, y: 0.55), CGPoint(x: 0.85, y: 0.55), CGPoint(x: 0.81, y: 0.51), CGPoint(x: 0.73, y: 0.51)],
                [CGPoint(x: 0.91, y: 0.74), CGPoint(x: 0.81, y: 0.74), CGPoint(x: 0.76, y: 0.67), CGPoint(x: 0.68, y: 0.67)],
                // Cross-fold TopBus & LowerBus spanning the vertical hinge at x = 0.50
                [CGPoint(x: 0.14, y: 0.11), CGPoint(x: 0.46, y: 0.11), CGPoint(x: 0.54, y: 0.11), CGPoint(x: 0.86, y: 0.11)],
                [CGPoint(x: 0.18, y: 0.145), CGPoint(x: 0.46, y: 0.145), CGPoint(x: 0.54, y: 0.145), CGPoint(x: 0.82, y: 0.145)],
                [CGPoint(x: 0.16, y: 0.86), CGPoint(x: 0.45, y: 0.86), CGPoint(x: 0.55, y: 0.86), CGPoint(x: 0.84, y: 0.86)],
                [CGPoint(x: 0.22, y: 0.895), CGPoint(x: 0.45, y: 0.895), CGPoint(x: 0.55, y: 0.895), CGPoint(x: 0.78, y: 0.895)]
            ]
        }
    }
}

// MARK: - Static Cached PCB Layer

private struct OneTapeDuoStaticPCB: View, Equatable {
    let boardColor: OneTapeDuoBoardColor
    let upright: Bool
    let isBook: Bool

    var body: some View {
        let palette = OneTapeDuoBoardPalette(boardColor)
        Canvas { context, size in
            drawSubstrate(in: &context, size: size, palette: palette)
            drawGroundPlanes(in: &context, size: size, palette: palette)
            drawCopperTraces(in: &context, size: size, palette: palette)
            drawComponents(in: &context, size: size, palette: palette)
            drawHingeSeam(in: &context, size: size, palette: palette)
            drawCornerStandoffs(in: &context, size: size, palette: palette)
            drawSilkscreen(in: &context, size: size, palette: palette)
        }
        .drawingGroup()
    }

    private func drawSubstrate(in context: inout GraphicsContext, size: CGSize, palette: OneTapeDuoBoardPalette) {
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(colors: [palette.baseTop, palette.baseBottom]),
                startPoint: .zero,
                endPoint: CGPoint(x: size.width, y: size.height)
            )
        )
        // Subtle FR-4 micro weave dots spaced at 22pt.
        let step: CGFloat = 22
        var grid = Path()
        var y: CGFloat = 11
        while y < size.height {
            var x: CGFloat = 11
            while x < size.width {
                grid.addEllipse(in: CGRect(x: x - 0.6, y: y - 0.6, width: 1.2, height: 1.2))
                x += step
            }
            y += step
        }
        context.fill(grid, with: .color(palette.silkscreen.opacity(0.28)))
    }

    private func drawGroundPlanes(in context: inout GraphicsContext, size: CGSize, palette: OneTapeDuoBoardPalette) {
        let w = size.width
        let h = size.height
        let pads: [CGRect] = upright
            ? [
                CGRect(x: w * 0.05, y: h * 0.06, width: w * 0.16, height: h * 0.12),
                CGRect(x: w * 0.79, y: h * 0.06, width: w * 0.16, height: h * 0.12),
                CGRect(x: w * 0.05, y: h * 0.56, width: w * 0.18, height: h * 0.24),
                CGRect(x: w * 0.77, y: h * 0.56, width: w * 0.18, height: h * 0.24)
            ]
            : [
                CGRect(x: w * 0.04, y: h * 0.18, width: w * 0.12, height: h * 0.44),
                CGRect(x: w * 0.84, y: h * 0.18, width: w * 0.12, height: h * 0.44),
                CGRect(x: w * 0.06, y: h * 0.70, width: w * 0.14, height: h * 0.12),
                CGRect(x: w * 0.80, y: h * 0.70, width: w * 0.14, height: h * 0.12)
            ]
        for rect in pads {
            let p = Path(roundedRect: rect, cornerRadius: 8)
            context.fill(p, with: .color(palette.copperPlane.opacity(0.55)))
            context.stroke(p, with: .color(palette.trace.opacity(0.45)), lineWidth: 1)
        }
    }

    private func drawCopperTraces(in context: inout GraphicsContext, size: CGSize, palette: OneTapeDuoBoardPalette) {
        let routes = OneTapeDuoTraceRoutes.routes(upright: upright)
        for route in routes {
            guard let first = route.first else { continue }
            var path = Path()
            path.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
            for pt in route.dropFirst() {
                path.addLine(to: CGPoint(x: pt.x * size.width, y: pt.y * size.height))
            }
            context.stroke(
                path,
                with: .color(palette.trace),
                style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
            )
            // Gold-plated vias at route endpoints
            for endpoint in [route.first, route.last].compactMap({ $0 }) {
                let p = CGPoint(x: endpoint.x * size.width, y: endpoint.y * size.height)
                context.fill(Path(ellipseIn: CGRect(x: p.x - 3.6, y: p.y - 3.6, width: 7.2, height: 7.2)),
                             with: .color(palette.pinMetal.opacity(0.85)))
                context.fill(Path(ellipseIn: CGRect(x: p.x - 1.5, y: p.y - 1.5, width: 3.0, height: 3.0)),
                             with: .color(palette.baseBottom))
            }
        }
    }

    private func drawComponents(in context: inout GraphicsContext, size: CGSize, palette: OneTapeDuoBoardPalette) {
        let w = size.width
        let h = size.height
        // Two audio DAC / Servo IC packages with metallic gull-wing leads
        let chips: [CGRect] = upright
            ? [
                CGRect(x: w * 0.08, y: h * 0.66, width: 42, height: 42),
                CGRect(x: w * 0.85 - 42, y: h * 0.66, width: 42, height: 42)
            ]
            : [
                CGRect(x: w * 0.065, y: h * 0.28, width: 46, height: 46),
                CGRect(x: w * 0.935 - 46, y: h * 0.28, width: 46, height: 46)
            ]
        for chip in chips {
            // Gull-wing pins along all 4 sides
            for i in 0..<5 {
                let offset = 7 + CGFloat(i) * 7.5
                context.fill(Path(CGRect(x: chip.minX - 4, y: chip.minY + offset, width: 4, height: 2.4)), with: .color(palette.pinMetal))
                context.fill(Path(CGRect(x: chip.maxX, y: chip.minY + offset, width: 4, height: 2.4)), with: .color(palette.pinMetal))
                context.fill(Path(CGRect(x: chip.minX + offset, y: chip.minY - 4, width: 2.4, height: 4)), with: .color(palette.pinMetal))
                context.fill(Path(CGRect(x: chip.minX + offset, y: chip.maxY, width: 2.4, height: 4)), with: .color(palette.pinMetal))
            }
            let body = Path(roundedRect: chip, cornerRadius: 4)
            context.fill(body, with: .color(palette.chipBody))
            context.stroke(body, with: .color(.white.opacity(0.14)), lineWidth: 0.8)
            context.fill(Path(ellipseIn: CGRect(x: chip.minX + 6, y: chip.minY + 6, width: 4, height: 4)),
                         with: .color(palette.silkscreen))
        }

        // Electrolytic audio coupling capacitors
        let caps: [CGPoint] = upright
            ? [CGPoint(x: w * 0.11, y: h * 0.11), CGPoint(x: w * 0.89, y: h * 0.11),
               CGPoint(x: w * 0.11, y: h * 0.84), CGPoint(x: w * 0.89, y: h * 0.84)]
            : [CGPoint(x: w * 0.085, y: h * 0.48), CGPoint(x: w * 0.085, y: h * 0.56),
               CGPoint(x: w * 0.915, y: h * 0.48), CGPoint(x: w * 0.915, y: h * 0.56)]
        for c in caps {
            let outer = CGRect(x: c.x - 13, y: c.y - 13, width: 26, height: 26)
            context.fill(Path(ellipseIn: outer), with: .color(palette.chipBody.opacity(0.92)))
            context.stroke(Path(ellipseIn: outer.insetBy(dx: 1, dy: 1)), with: .color(palette.pinMetal.opacity(0.65)), lineWidth: 1.5)
            context.fill(Path(ellipseIn: outer.insetBy(dx: 5, dy: 5)), with: .color(palette.pinMetal.opacity(0.28)))
        }
    }

    private func drawHingeSeam(in context: inout GraphicsContext, size: CGSize, palette: OneTapeDuoBoardPalette) {
        // Subtle recessed crease indicator where the flex-PCB crosses the Duo hinge.
        if upright {
            let y = size.height * 0.5
            var line = Path()
            line.move(to: CGPoint(x: 24, y: y))
            line.addLine(to: CGPoint(x: size.width - 24, y: y))
            context.stroke(
                line,
                with: .color(palette.silkscreen.opacity(isBook ? 0.42 : 0.16)),
                style: StrokeStyle(lineWidth: 1, dash: [4, 6])
            )
        } else if isBook {
            let x = size.width * 0.5
            var line = Path()
            line.move(to: CGPoint(x: x, y: 24))
            line.addLine(to: CGPoint(x: x, y: size.height - 24))
            context.stroke(
                line,
                with: .color(palette.silkscreen.opacity(0.36)),
                style: StrokeStyle(lineWidth: 1, dash: [4, 6])
            )
        }
    }

    private func drawCornerStandoffs(in context: inout GraphicsContext, size: CGSize, palette: OneTapeDuoBoardPalette) {
        let inset: CGFloat = 28
        let corners = [
            CGPoint(x: inset, y: inset),
            CGPoint(x: size.width - inset, y: inset),
            CGPoint(x: inset, y: size.height - inset),
            CGPoint(x: size.width - inset, y: size.height - inset)
        ]
        for c in corners {
            let ring = CGRect(x: c.x - 8, y: c.y - 8, width: 16, height: 16)
            context.fill(Path(ellipseIn: ring), with: .color(palette.pinMetal.opacity(0.55)))
            context.fill(Path(ellipseIn: ring.insetBy(dx: 3.5, dy: 3.5)), with: .color(palette.baseBottom))
        }
    }

    private func drawSilkscreen(in context: inout GraphicsContext, size: CGSize, palette: OneTapeDuoBoardPalette) {
        let label = Text(upright ? "ONE CASSETTE · DUO UPRIGHT PCB" : "ONE CASSETTE · DUO WIDE PCB")
            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
            .foregroundColor(palette.silkscreen)
        context.draw(label, at: CGPoint(x: size.width * 0.5, y: upright ? 20 : 16), anchor: .center)

        if upright {
            let busLabel = Text("J1 · FOLD-JOIN FLEX BUS")
                .font(.system(size: 7.5, weight: .medium, design: .monospaced))
                .foregroundColor(palette.silkscreen.opacity(0.85))
            context.draw(busLabel, at: CGPoint(x: size.width * 0.5, y: size.height * 0.5 - 10), anchor: .center)
        }
    }
}

// MARK: - Live Animated Circuit Pulse Layer

private struct OneTapeDuoLiveCurrentOverlay: View {
    let boardColor: OneTapeDuoBoardColor
    let upright: Bool
    var visualization: AudioVisualizationSignal?

    var body: some View {
        let fps = Double(max(12, OneTapeThermalPolicy.shared.metalBodyPreferredFPS.preferred))
        TimelineView(.periodic(from: .now, by: 1.0 / fps)) { timeline in
            let phase = timeline.date.timeIntervalSinceReferenceDate * 0.42
            let energy = Double(max(visualization?.frame.rms ?? 0.25, (visualization?.frame.peak ?? 0.25) * 0.72))
            OneTapeDuoCurrentTracesCanvas(
                boardColor: boardColor,
                upright: upright,
                phase: phase,
                energy: max(0.24, min(1.0, energy)),
                ambientOnly: false
            )
        }
    }
}

private struct OneTapeDuoCurrentTracesCanvas: View {
    let boardColor: OneTapeDuoBoardColor
    let upright: Bool
    let phase: Double
    let energy: Double
    let ambientOnly: Bool

    var body: some View {
        let palette = OneTapeDuoBoardPalette(boardColor)
        let routes = OneTapeDuoTraceRoutes.routes(upright: upright)
        Canvas { context, size in
            for (index, route) in routes.enumerated() {
                guard let first = route.first else { continue }
                var path = Path()
                path.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
                for pt in route.dropFirst() {
                    path.addLine(to: CGPoint(x: pt.x * size.width, y: pt.y * size.height))
                }
                if ambientOnly {
                    context.stroke(
                        path,
                        with: .color(palette.pulseGlow.opacity(0.16)),
                        style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
                    )
                    continue
                }
                let speed = 0.58 + Double(index % 4) * 0.14
                let raw = (phase * speed + Double(index) * 0.27).truncatingRemainder(dividingBy: 1.0)
                let head = CGFloat(raw < 0 ? raw + 1 : raw)
                let tail = max(0, head - 0.26)
                let segment = path.trimmedPath(from: tail, to: head)
                context.stroke(
                    segment,
                    with: .color(palette.pulseGlow.opacity(0.32 + energy * 0.36)),
                    style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round)
                )
                context.stroke(
                    segment,
                    with: .color(palette.pulseCore.opacity(0.65 + energy * 0.32)),
                    style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
                )
            }
        }
        .blendMode(boardColor.isLightBoard ? .normal : .plusLighter)
    }
}
