import SwiftUI

/// High-craft FR-4 audio circuit board surface for the unfolded iPhone Duo deck.
/// Renders the cached offscreen-baked 3D PCB texture (upper 951×669 or lower
/// 669×475.5) with optional subtle 6pt optical softness and thermal-budgeted
/// additive current-pulse sparks travelling strictly along the copper traces.
struct OneTapeDuoCircuitBoardView: View {
    let color: OneTapeDuoBoardColor
    let isLower: Bool
    let isPlaying: Bool
    let lightsEnabled: Bool
    let blurred: Bool
    let reducedMotion: Bool

    @Environment(\.scenePhase) private var scenePhase

    private var shouldAnimateCurrent: Bool {
        lightsEnabled && isPlaying && !reducedMotion && scenePhase == .active
    }

    private var logicalSize: CGSize {
        isLower ? OneTapeDuoHardwareBaker.lowerBoardSize : OneTapeDuoHardwareBaker.upperBoardSize
    }

    var body: some View {
        let boardUIImage = OneTapeDuoHardwareBaker.boardImage(color: color, lower: isLower)

        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                Image(uiImage: boardUIImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size.width, height: size.height)
                    .clipped()

                if shouldAnimateCurrent {
                    currentPulseOverlay(in: size)
                }
            }
            .frame(width: size.width, height: size.height)
            // Subtle 6pt optical blur matching original DuoOpenBoardView soft mode,
            // with tiny overscan so blurred edges never reveal dark borders.
            .scaleEffect(blurred ? 1.03 : 1.0)
            .blur(radius: blurred ? 6.0 : 0)
            .brightness(blurred ? -0.05 : 0)
            .clipped()
        }
        .accessibilityHidden(true)
    }

    private func currentPulseOverlay(in viewSize: CGSize) -> some View {
        let fps = max(12.0, Double(OneTapeThermalPolicy.shared.metalBodyPreferredFPS.preferred))
        let routes = isLower
            ? OneTapeDuoHardwareBaker.lowerTraceRoutes()
            : OneTapeDuoHardwareBaker.upperTraceRoutes()
        let pulseColor = color == .white
            ? Color(red: 0.45, green: 0.72, blue: 1.0)
            : Color(red: 1.0, green: 0.76, blue: 0.36)

        return TimelineView(.periodic(from: .now, by: 1.0 / fps)) { timeline in
            Canvas(rendersAsynchronously: true) { context, canvasSize in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let base = logicalSize
                let scale = max(canvasSize.width / base.width, canvasSize.height / base.height)
                let ox = (canvasSize.width - base.width * scale) * 0.5
                let oy = (canvasSize.height - base.height * scale) * 0.5

                func map(_ pt: CGPoint) -> CGPoint {
                    CGPoint(x: ox + pt.x * scale, y: oy + pt.y * scale)
                }

                for (idx, route) in routes.enumerated() {
                    let mapped = route.points.map(map)
                    guard mapped.count >= 2 else { continue }
                    let speed = 0.20 + Double(idx % 4) * 0.055
                    let phase = (t * speed + Double(idx) * 0.27).truncatingRemainder(dividingBy: 1.0)
                    let head = CGFloat(phase)
                    let tail = max(0, head - 0.16)
                    let segPath = subPath(along: mapped, from: tail, to: head)
                    context.stroke(
                        segPath,
                        with: .color(pulseColor.opacity(0.32)),
                        style: StrokeStyle(lineWidth: route.width * scale * 2.6, lineCap: .round, lineJoin: .round)
                    )
                    context.stroke(
                        segPath,
                        with: .color(Color.white.opacity(0.75)),
                        style: StrokeStyle(lineWidth: route.width * scale * 0.9, lineCap: .round, lineJoin: .round)
                    )
                }
            }
            .blendMode(.plusLighter)
        }
        .frame(width: viewSize.width, height: viewSize.height)
        .allowsHitTesting(false)
    }

    private func subPath(along points: [CGPoint], from startFrac: CGFloat, to endFrac: CGFloat) -> Path {
        var lengths: [CGFloat] = [0]
        var total: CGFloat = 0
        for i in 1..<points.count {
            total += hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)
            lengths.append(total)
        }
        guard total > 1 else { return Path() }

        let sDist = startFrac * total
        let eDist = endFrac * total
        var path = Path()
        var started = false

        for i in 1..<points.count {
            let d0 = lengths[i - 1]
            let d1 = lengths[i]
            if d1 < sDist || d0 > eDist { continue }
            let segLen = max(0.001, d1 - d0)
            let t0 = max(0, min(1, (sDist - d0) / segLen))
            let t1 = max(0, min(1, (eDist - d0) / segLen))
            let p0 = CGPoint(
                x: points[i - 1].x + (points[i].x - points[i - 1].x) * t0,
                y: points[i - 1].y + (points[i].y - points[i - 1].y) * t0
            )
            let p1 = CGPoint(
                x: points[i - 1].x + (points[i].x - points[i - 1].x) * t1,
                y: points[i - 1].y + (points[i].y - points[i - 1].y) * t1
            )
            if !started {
                path.move(to: p0)
                started = true
            }
            path.addLine(to: p1)
        }
        return path
    }
}

/// Shared swatch preview palette for the Duo board menu and customiser carousel,
/// backed directly by `OneTapeDuoHardwareBaker.palette(for:)` so swatch chips match
/// the baked FR-4 circuit boards.
struct OneTapeDuoBoardPalette {
    let baseTop: Color
    let baseBottom: Color
    let traceHighlight: Color
    let pulseCore: Color

    init(_ color: OneTapeDuoBoardColor) {
        let p = OneTapeDuoHardwareBaker.palette(for: color)
        self.baseTop = Color(uiColor: p.boardLight)
        self.baseBottom = Color(uiColor: p.boardDark)
        self.traceHighlight = Color(uiColor: p.traceHighlight)
        self.pulseCore = color == .white
            ? Color(red: 0.45, green: 0.72, blue: 1.0)
            : Color(red: 1.0, green: 0.78, blue: 0.38)
    }
}
