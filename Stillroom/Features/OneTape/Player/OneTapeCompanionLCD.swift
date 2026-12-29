import SwiftUI

/// Pure, text-free reflective-LCD companion display hosting `.listener` (youthful
/// glasses girl) and `.cat` (1-bit pixel black cat). Shares shell-linked
/// `OneTapeLCDMaterial`, responds to real 24-band PCM kicks, winding, dozing,
/// double-tap interactions, 90-degree landscape rotation, and reduced motion.
struct OneTapeCompanionLCD: View {
    let style: OneTapeAppearance.ScreenStyle
    let readout: OneTapePlaybackReadout
    var visualization: AudioVisualizationSignal? = nil
    var windingDirection: Int = 0
    var interactionID: Int = 0
    var material: OneTapeLCDMaterial = .original
    var isPreview: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var thermalPolicy = OneTapeThermalPolicy.shared
    @State private var driver = OneTapeCompanionDriver()

    private var activelyPlaying: Bool { readout.isPlaying && !readout.isPreparing }

    private var runsTimeline: Bool {
        !reduceMotion && scenePhase == .active
    }

    private var frameInterval: TimeInterval {
        if !activelyPlaying && windingDirection == 0 && !isPreview && driver.state.reactionRemaining <= 0 {
            // Low-power cadence when paused (still crisp enough for natural blinking and Zzz drift).
            return driver.state.mood == .dozing ? (1.0 / 12.0) : (1.0 / 20.0)
        }
        return thermalPolicy.screenFrameInterval(for: style)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: frameInterval, paused: !runsTimeline)) { timeline in
            let _ = step(at: timeline.date)
            companionStage(state: driver.state)
        }
        .onAppear {
            if reduceMotion {
                driver.state.snapStatic(isPlaying: activelyPlaying || isPreview)
            } else {
                driver.resetClock()
                driver.state.snapStatic(isPlaying: activelyPlaying || isPreview)
            }
        }
        .onChange(of: readout.trackID) { _, _ in
            driver.state.resetForTrackChange(isPlaying: activelyPlaying)
        }
        .onChange(of: interactionID) { oldValue, newValue in
            guard newValue != oldValue else { return }
            driver.state.triggerInteraction()
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                driver.state.snapStatic(isPlaying: activelyPlaying || isPreview)
            } else {
                driver.resetClock()
            }
        }
        .accessibilityHidden(true)
    }

    private func step(at date: Date) {
        guard !reduceMotion, scenePhase == .active else { return }
        let dt = driver.consumeDelta(at: date)
        driver.state.advance(
            dt: dt,
            isPlaying: readout.isPlaying,
            isPreparing: readout.isPreparing,
            windingDirection: windingDirection,
            frame: visualization?.frame,
            isPreview: isPreview
        )
    }

    @ViewBuilder
    private func companionStage(state: OneTapeCompanionMotionState) -> some View {
        GeometryReader { proxy in
            let size = proxy.size
            let artAspect: CGFloat = 264.39 / 165.63
            let artWidth = min(size.width, size.height * artAspect)
            let artHeight = artWidth / artAspect
            let artOriginX = (size.width - artWidth) * 0.5
            let artOriginY = size.height - artHeight

            ZStack(alignment: .topLeading) {
                Color(
                    red: material.background.red,
                    green: material.background.green,
                    blue: material.background.blue
                )

                // Subtle physical LCD matrix micro-texture + dynamic audio/reaction vectors
                Canvas { context, canvasSize in
                    drawLCDMatrix(in: &context, size: canvasSize)
                    let artRect = CGRect(x: artOriginX, y: artOriginY, width: artWidth, height: artHeight)
                    if style == .cat {
                        drawCatMotifs(in: &context, rect: artRect, state: state)
                    } else {
                        drawListenerBackMotifs(in: &context, rect: artRect, state: state)
                    }
                }

                if style == .cat {
                    catSprites(width: artWidth, height: artHeight, state: state)
                        .frame(width: artWidth, height: artHeight)
                        .offset(x: artOriginX, y: artOriginY)
                } else {
                    listenerSprites(width: artWidth, height: artHeight, state: state)
                        .frame(width: artWidth, height: artHeight)
                        .offset(x: artOriginX, y: artOriginY)
                }

                if style != .cat {
                    Canvas { context, _ in
                        let artRect = CGRect(x: artOriginX, y: artOriginY, width: artWidth, height: artHeight)
                        drawListenerFrontMotifs(in: &context, rect: artRect, state: state)
                    }
                    .allowsHitTesting(false)
                }
            }
            .clipped()
        }
    }

    // MARK: - Glasses Girl Sprites

    private func listenerSprites(width: CGFloat, height: CGFloat, state: OneTapeCompanionMotionState) -> some View {
        let scaleRatio = width / 264.39
        let nod = CGFloat(state.nodOffsetPoints) * scaleRatio
        let sway = Angle(radians: state.swayAngleRadians)
        let scale = CGFloat(state.breatheScale)

        return ZStack {
            Image("OneTapeCompanionGirlBase")
                .resizable()
                .interpolation(.high)
                .frame(width: width, height: height)

            if state.awakeWeight > 0.01 {
                Image("OneTapeCompanionGirlAwake")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: width, height: height)
                    .opacity(min(1, state.awakeWeight))
            }

            if state.blushOpacity > 0.01 {
                Canvas { context, canvasSize in
                    let sx = canvasSize.width / 264.39
                    let sy = canvasSize.height / 165.63
                    let color = Color(red: 0.949, green: 0.416, blue: 0.055).opacity(state.blushOpacity)
                    let marks: [(CGFloat, CGFloat)] = [
                        (102, 78), (105, 78.5), (108, 79), (131, 77), (133.5, 77.5)
                    ]
                    for (bx, by) in marks {
                        var path = Path()
                        path.move(to: CGPoint(x: bx * sx, y: (by + 2.4) * sy))
                        path.addLine(to: CGPoint(x: (bx + 1.4) * sx, y: by * sy))
                        context.stroke(
                            path,
                            with: .color(color),
                            style: StrokeStyle(lineWidth: 1.05 * sx, lineCap: .round)
                        )
                    }
                }
                .frame(width: width, height: height)
            }
        }
        .scaleEffect(scale, anchor: UnitPoint(x: 0.41, y: 1.03))
        .rotationEffect(sway, anchor: UnitPoint(x: 0.41, y: 1.03))
        .offset(y: nod)
    }

    // MARK: - 1-Bit Pixel Black Cat Sprites

    private func catSprites(width: CGFloat, height: CGFloat, state: OneTapeCompanionMotionState) -> some View {
        let scaleRatio = width / 264.39
        let nod = CGFloat(state.nodOffsetPoints) * scaleRatio * 0.85
        let sway = Angle(radians: state.swayAngleRadians * 0.95)
        let scaleY = CGFloat(1.0 - state.nodOffsetPoints * 0.005)
        let scaleX = CGFloat(1.0 + state.nodOffsetPoints * 0.003)

        return ZStack {
            // Cat body pivots cleanly on her tucked paws at the cassette top edge (~85.5% Y).
            Image("OneTapeCompanionCatBody")
                .resizable()
                .interpolation(.none)
                .frame(width: width, height: height)
                .scaleEffect(x: scaleX, y: scaleY, anchor: UnitPoint(x: 0.62, y: 0.855))
                .rotationEffect(sway, anchor: UnitPoint(x: 0.62, y: 0.855))
                .offset(y: nod * 0.55)

            // Anchored pixel cassette deck base remains rock-solid along the bottom edge.
            Image("OneTapeCompanionCatDeck")
                .resizable()
                .interpolation(.none)
                .frame(width: width, height: height)
        }
    }

    // MARK: - Procedural Reflective LCD Motifs

    private var inkColor: Color {
        Color(red: material.ink.red, green: material.ink.green, blue: material.ink.blue)
    }

    private var orangeAccent: Color {
        Color(red: 0.949, green: 0.416, blue: 0.055)
    }

    private func drawLCDMatrix(in context: inout GraphicsContext, size: CGSize) {
        let gridColor = inkColor.opacity(0.028)
        let step: CGFloat = 3.0
        var path = Path()
        var y: CGFloat = 0
        while y < size.height {
            path.addRect(CGRect(x: 0, y: y, width: size.width, height: 0.45))
            y += step
        }
        var x: CGFloat = 0
        while x < size.width {
            path.addRect(CGRect(x: x, y: 0, width: 0.45, height: size.height))
            x += step
        }
        context.fill(path, with: .color(gridColor))
    }

    private func drawListenerBackMotifs(
        in context: inout GraphicsContext,
        rect: CGRect,
        state: OneTapeCompanionMotionState
    ) {
        let sx = rect.width / 264.39
        let sy = rect.height / 165.63

        if state.isActivelyPlaying || state.reactionRemaining > 0 {
            let isReacting = state.reactionRemaining > 0
            let rate = state.mood == .grooving ? 0.86 : 0.48
            let basePhase = isReacting ? state.reactionProgress : (state.phase * rate).truncatingRemainder(dividingBy: 1.0)
            let center = CGPoint(x: rect.minX + rect.width * 0.45, y: rect.minY + rect.height * 0.42)
            for idx in 0..<2 {
                let p = (basePhase + Double(idx) * 0.5).truncatingRemainder(dividingBy: 1.0)
                let alpha = sin(p * .pi) * (isReacting ? 0.62 : (0.14 + state.kickImpulse * 0.30))
                let radius = (42.0 + p * 68.0) * sx
                var arc = Path()
                arc.addArc(
                    center: center,
                    radius: radius,
                    startAngle: .radians(-0.45),
                    endAngle: .radians(0.28),
                    clockwise: false
                )
                let strokeColor = idx == 0 ? orangeAccent.opacity(alpha) : inkColor.opacity(alpha * 0.28)
                context.stroke(arc, with: .color(strokeColor), lineWidth: (idx == 0 ? 1.25 : 0.9) * sx)
            }
        }

        if state.windingDirection != 0 {
            let dir: CGFloat = state.windingDirection > 0 ? 1 : -1
            for i in 0..<6 {
                let travel = (state.phase * 310.0 + Double(i) * 56.0).truncatingRemainder(dividingBy: 334.0)
                let rawX = dir > 0 ? (264.39 - travel) : (travel - 70.0)
                let y = 20.0 + Double(i) * 24.0
                let len = 26.0 + Double(i % 3) * 14.0
                var line = Path()
                line.move(to: CGPoint(x: rect.minX + rawX * sx, y: rect.minY + y * sy))
                line.addLine(to: CGPoint(x: rect.minX + (rawX + len) * sx, y: rect.minY + y * sy))
                let color = i % 3 == 0 ? orangeAccent.opacity(0.45) : inkColor.opacity(0.22)
                context.stroke(line, with: .color(color), lineWidth: 1.15 * sx)
            }
        }
    }

    private func drawListenerFrontMotifs(
        in context: inout GraphicsContext,
        rect: CGRect,
        state: OneTapeCompanionMotionState
    ) {
        let sx = rect.width / 264.39
        let sy = rect.height / 165.63

        if state.reactionRemaining > 0 {
            let p = state.reactionProgress
            let alpha = sin(p * .pi) * 0.85
            drawFourPointStar(
                in: &context,
                center: CGPoint(x: rect.minX + 194 * sx, y: rect.minY + (46 - p * 12) * sy),
                radius: 4.5 * sx,
                color: orangeAccent.opacity(alpha)
            )
            drawFourPointStar(
                in: &context,
                center: CGPoint(x: rect.minX + 214 * sx, y: rect.minY + (66 - p * 8) * sy),
                radius: 2.8 * sx,
                color: inkColor.opacity(alpha * 0.72)
            )
        } else if state.mood == .dozing {
            let zp = (state.phase * 0.52).truncatingRemainder(dividingBy: 1.0)
            let alpha = sin(zp * .pi) * 0.68
            drawPixelZ(
                in: &context,
                origin: CGPoint(x: rect.minX + (178 + zp * 14) * sx, y: rect.minY + (48 - zp * 18) * sy),
                unit: 1.8 * sx,
                color: inkColor.opacity(alpha)
            )
        }
    }

    private func drawCatMotifs(
        in context: inout GraphicsContext,
        rect: CGRect,
        state: OneTapeCompanionMotionState
    ) {
        let sx = rect.width / 264.39
        let sy = rect.height / 165.63

        if state.reactionRemaining > 0 {
            let p = state.reactionProgress
            drawPixelHeart(
                in: &context,
                center: CGPoint(x: rect.minX + 114 * sx, y: rect.minY + (44 - p * 18) * sy),
                unit: 2.2 * sx,
                color: inkColor.opacity((1 - p) * 0.92)
            )
            drawPixelHeart(
                in: &context,
                center: CGPoint(x: rect.minX + 90 * sx, y: rect.minY + (58 - p * 12) * sy),
                unit: 1.8 * sx,
                color: inkColor.opacity((1 - p) * 0.70)
            )
        } else if state.windingDirection != 0 {
            let dir: CGFloat = state.windingDirection > 0 ? 1 : -1
            for i in 0..<5 {
                let travel = (state.phase * 220.0 + Double(i) * 56.0).truncatingRemainder(dividingBy: 304.0)
                let rawX = dir > 0 ? (264.39 - travel) : (travel - 40.0)
                let w = 18.0 + Double(i % 3) * 8.0
                let box = CGRect(
                    x: rect.minX + rawX * sx,
                    y: rect.minY + (26.0 + Double(i) * 24.0) * sy,
                    width: w * sx,
                    height: 2.0 * sy
                )
                context.fill(Path(box), with: .color(inkColor.opacity(0.45)))
            }
        } else if state.mood == .dozing {
            let zp = (state.phase * 0.58).truncatingRemainder(dividingBy: 1.0)
            drawPixelZ(
                in: &context,
                origin: CGPoint(x: rect.minX + (116 - zp * 14) * sx, y: rect.minY + (48 - zp * 20) * sy),
                unit: 2.0 * sx,
                color: inkColor.opacity(sin(zp * .pi) * 0.85)
            )
        } else if state.isActivelyPlaying {
            let rate = state.mood == .grooving ? 0.72 : 0.44
            let np = (state.phase * rate).truncatingRemainder(dividingBy: 1.0)
            let nx = 62.0 + sin(np * .pi * 2.0) * 5.0
            let ny = 88.0 - np * 36.0
            drawPixelNote(
                in: &context,
                origin: CGPoint(x: rect.minX + nx * sx, y: rect.minY + ny * sy),
                unit: 2.1 * sx,
                color: inkColor.opacity(sin(np * .pi) * 0.82)
            )
            if state.kickImpulse > 0.36 {
                let alpha = min(0.75, state.kickImpulse * 0.65)
                var leftArc = Path()
                leftArc.addArc(
                    center: CGPoint(x: rect.minX + 132 * sx, y: rect.minY + 48 * sy),
                    radius: 8 * sx,
                    startAngle: .radians(.pi * 0.75),
                    endAngle: .radians(.pi * 1.25),
                    clockwise: false
                )
                var rightArc = Path()
                rightArc.addArc(
                    center: CGPoint(x: rect.minX + 190 * sx, y: rect.minY + 48 * sy),
                    radius: 8 * sx,
                    startAngle: .radians(-.pi * 0.25),
                    endAngle: .radians(.pi * 0.25),
                    clockwise: false
                )
                context.stroke(leftArc, with: .color(inkColor.opacity(alpha)), lineWidth: 1.6 * sx)
                context.stroke(rightArc, with: .color(inkColor.opacity(alpha)), lineWidth: 1.6 * sx)
            }
        }
    }

    private func drawFourPointStar(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius r: CGFloat,
        color: Color
    ) {
        var path = Path()
        path.move(to: CGPoint(x: center.x, y: center.y - r))
        path.addQuadCurve(to: CGPoint(x: center.x + r, y: center.y), control: center)
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y + r), control: center)
        path.addQuadCurve(to: CGPoint(x: center.x - r, y: center.y), control: center)
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y - r), control: center)
        context.fill(path, with: .color(color))
    }

    private func drawPixelHeart(in context: inout GraphicsContext, center: CGPoint, unit s: CGFloat, color: Color) {
        let offsets: [(CGFloat, CGFloat)] = [
            (-1, -1), (1, -1), (-2, 0), (-1, 0), (0, 0), (1, 0), (2, 0), (-1, 1), (0, 1), (1, 1), (0, 2)
        ]
        var path = Path()
        for (dx, dy) in offsets {
            path.addRect(CGRect(x: center.x + dx * s, y: center.y + dy * s, width: s, height: s))
        }
        context.fill(path, with: .color(color))
    }

    private func drawPixelNote(in context: inout GraphicsContext, origin: CGPoint, unit s: CGFloat, color: Color) {
        let offsets: [(CGFloat, CGFloat)] = [
            (0, 0), (1, 0), (1, -1), (1, -2), (1, -3), (1, -4), (2, -4), (3, -3)
        ]
        var path = Path()
        for (dx, dy) in offsets {
            path.addRect(CGRect(x: origin.x + dx * s, y: origin.y + dy * s, width: s, height: s))
        }
        context.fill(path, with: .color(color))
    }

    private func drawPixelZ(in context: inout GraphicsContext, origin: CGPoint, unit s: CGFloat, color: Color) {
        let offsets: [(CGFloat, CGFloat)] = [
            (0, 0), (1, 0), (2, 0), (3, 0), (2, 1), (1, 2), (0, 3), (1, 3), (2, 3), (3, 3)
        ]
        var path = Path()
        for (dx, dy) in offsets {
            path.addRect(CGRect(x: origin.x + dx * s, y: origin.y + dy * s, width: s, height: s))
        }
        context.fill(path, with: .color(color))
    }
}

/// Non-`@Published` mutable frame clock holder so 30fps `TimelineView` steps
/// update companion kinematics without invalidating ancestor SwiftUI views.
private final class OneTapeCompanionDriver {
    var state = OneTapeCompanionMotionState()
    private var lastDate: Date?

    func resetClock() {
        lastDate = nil
    }

    func consumeDelta(at date: Date) -> Double {
        defer { lastDate = date }
        guard let lastDate else { return 1.0 / 30.0 }
        return date.timeIntervalSince(lastDate)
    }
}
