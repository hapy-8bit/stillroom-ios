import SwiftUI

/// Choreographed 1.5-second physical 3D cassette flip driven by an exact
/// wall-clock kinematics curve (paused at 0fps whenever seated at rest):
/// 1. Eject lift (0.00–0.22): cassette rises out of the pocket revealing the
///    machined metallic drive spindles, magnetic tape head, and pinch roller.
/// 2. Mid-air 3D turnover (0.14–0.86): smooth 180° Y-axis rotation with a
///    beveled 3D shell spine edge and sweeping overhead studio softbox glare.
/// 3. Mechanical drop-in seat (0.76–1.00): cassette settles firmly back onto
///    the twin spindles with a subtle damped micro-bounce.
struct OneTapeCassette3DFlip<Front: View, Back: View>: View {
    let isFlipped: Bool
    let isDarkShell: Bool
    let reducedMotion: Bool
    @ViewBuilder let front: () -> Front
    @ViewBuilder let back: () -> Back

    @State private var currentProgress: Double
    @State private var animStartProgress: Double
    @State private var animTargetProgress: Double
    @State private var animStartUptime: TimeInterval = 0
    @State private var isAnimating = false

    private static var flipDuration: TimeInterval { 1.50 }

    init(
        isFlipped: Bool,
        isDarkShell: Bool,
        reducedMotion: Bool,
        @ViewBuilder front: @escaping () -> Front,
        @ViewBuilder back: @escaping () -> Back
    ) {
        self.isFlipped = isFlipped
        self.isDarkShell = isDarkShell
        self.reducedMotion = reducedMotion
        self.front = front
        self.back = back
        let initial: Double = isFlipped ? 1.0 : 0.0
        _currentProgress = State(initialValue: initial)
        _animStartProgress = State(initialValue: initial)
        _animTargetProgress = State(initialValue: initial)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isAnimating)) { _ in
            let p = evaluatedProgress(at: ProcessInfo.processInfo.systemUptime)
            stage(progress: p)
        }
        .onChange(of: isFlipped) { _, flipped in
            let now = ProcessInfo.processInfo.systemUptime
            let live = evaluatedProgress(at: now)
            let target: Double = flipped ? 1.0 : 0.0
            if reducedMotion {
                currentProgress = target
                animStartProgress = target
                animTargetProgress = target
                isAnimating = false
                return
            }
            animStartProgress = live
            animTargetProgress = target
            animStartUptime = now
            isAnimating = true
            let token = now
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(Int((Self.flipDuration + 0.05) * 1_000)))
                guard animStartUptime == token else { return }
                currentProgress = target
                isAnimating = false
            }
        }
    }

    private func evaluatedProgress(at uptime: TimeInterval) -> Double {
        guard isAnimating else { return currentProgress }
        let elapsed = max(0, uptime - animStartUptime)
        let u = min(1.0, elapsed / Self.flipDuration)
        // Smooth S-curve easing matching a deliberate hand-turned cassette flip.
        let eased = u < 0.5 ? 2.0 * u * u : 1.0 - pow(-2.0 * u + 2.0, 2.0) / 2.0
        return animStartProgress + (animTargetProgress - animStartProgress) * eased
    }

    private func stage(progress p: Double) -> some View {
        let clamped = min(1.0, max(0.0, p))
        // Lift envelope rises early (0->0.22), hovers during turnover, drops at 0.76->0.94,
        // followed by a tiny damped seat micro-bounce at 0.94->1.00.
        let liftUp = smoothstep(0.0, 0.22, clamped)
        let seatDown = 1.0 - smoothstep(0.76, 0.96, clamped)
        let lift = reducedMotion ? 0.0 : (liftUp * seatDown)
        let seatBounce: Double = {
            guard !reducedMotion, isAnimating else { return 0 }
            let u = min(1.0, max(0.0, (ProcessInfo.processInfo.systemUptime - animStartUptime) / Self.flipDuration))
            guard u > 0.88 && u < 1.0 else { return 0 }
            let b = (u - 0.88) / 0.12
            return -sin(b * .pi) * 0.008
        }()

        let rotU = smoothstep(0.14, 0.86, clamped)
        let angle = rotU * 180.0
        let showingBack = angle >= 90.0
        let sinAngle = sin(angle * .pi / 180.0)
        let edgeFactor = reducedMotion ? 0.0 : pow(max(0, sinAngle), 3.2)
        let tiltX = reducedMotion ? 0.0 : -7.0 * sin(rotU * .pi)
        let scale = 1.0 + lift * 0.092 + seatBounce
        let yLift = -lift * 16.0

        return ZStack {
            // Exposed mechanical cassette bay visible beneath the lifted tape.
            if lift > 0.003 || isAnimating {
                OneTapeEmptyDeckBayView()
                    .frame(width: 353.91, height: 553.8)
                    .allowsHitTesting(false)
            }

            // Physical cassette body (Front Side A / Reverse Side B).
            // Mount only the seated face at rest so playback never runs two
            // `OneTapeReelMotion` timelines; keep both warm during the 1.5s turn.
            ZStack {
                if !showingBack || isAnimating {
                    front()
                        .opacity(showingBack ? 0 : 1)
                        .allowsHitTesting(!isFlipped && !showingBack && !isAnimating)
                        .accessibilityHidden(isFlipped)
                        .rotation3DEffect(
                            .degrees(reducedMotion ? 0 : angle),
                            axis: (x: 0, y: 1, z: 0),
                            perspective: 0.44
                        )
                }

                if showingBack || isAnimating {
                    back()
                        .opacity(showingBack ? 1 : 0)
                        .allowsHitTesting(isFlipped && showingBack && !isAnimating)
                        .accessibilityHidden(!isFlipped)
                        .rotation3DEffect(
                            .degrees(reducedMotion ? 0 : angle - 180.0),
                            axis: (x: 0, y: 1, z: 0),
                            perspective: 0.44
                        )
                }

                // Overhead studio key-light sweep gliding across the turning shell.
                if !reducedMotion, lift > 0.02 {
                    let sweep = (rotU - 0.5) * 1.7
                    RoundedRectangle(cornerRadius: 19.12, style: .continuous)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: max(0.0, 0.30 + sweep * 0.45)),
                                    .init(color: .white.opacity(0.32 * lift), location: max(0.01, min(0.99, 0.50 + sweep * 0.45))),
                                    .init(color: .clear, location: min(1.0, 0.70 + sweep * 0.45))
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .rotation3DEffect(
                            .degrees(showingBack ? angle - 180.0 : angle),
                            axis: (x: 0, y: 1, z: 0),
                            perspective: 0.44
                        )
                        .allowsHitTesting(false)
                }

                // Beveled 3D cassette shell thickness edge glimpsed around 90°.
                if edgeFactor > 0.03 {
                    let spineWidth = max(2.0, 18.0 * edgeFactor)
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(
                            LinearGradient(
                                stops: isDarkShell
                                    ? [
                                        .init(color: Color(white: 0.14), location: 0.0),
                                        .init(color: Color(white: 0.34), location: 0.32),
                                        .init(color: Color(white: 0.08), location: 0.50),
                                        .init(color: Color(white: 0.28), location: 0.72),
                                        .init(color: Color(white: 0.12), location: 1.0)
                                    ]
                                    : [
                                        .init(color: Color(white: 0.70), location: 0.0),
                                        .init(color: Color(white: 0.96), location: 0.30),
                                        .init(color: Color(white: 0.54), location: 0.50),
                                        .init(color: Color(white: 0.88), location: 0.72),
                                        .init(color: Color(white: 0.62), location: 1.0)
                                    ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .overlay {
                            // Molded two-half cassette shell seam line running down the spine.
                            Rectangle()
                                .fill(.black.opacity(0.42))
                                .frame(width: 1.0)
                        }
                        .frame(width: spineWidth, height: 544)
                        .opacity(min(1.0, edgeFactor * 1.25))
                        .allowsHitTesting(false)
                }
            }
            .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.52)
            .scaleEffect(scale)
            .offset(y: yLift)
            .shadow(
                color: lift > 0.003 ? .black.opacity(lift * 0.70) : .clear,
                radius: lift > 0.003 ? 4 + lift * 32 : 0,
                x: lift > 0.003 ? sin(rotU * .pi) * 14 : 0,
                y: lift > 0.003 ? 4 + lift * 26 : 0
            )
        }
    }

    private func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
        let t = min(1.0, max(0.0, (x - edge0) / max(0.0001, edge1 - edge0)))
        return t * t * (3.0 - 2.0 * t)
    }
}

/// Recessed interior of the cassette deck bay revealed while the cassette lifts
/// out and turns over in 3D space: anodized steel chassis floor, twin toothed
/// drive spindles, electromagnetic read head, brass capstan, and pinch roller.
private struct OneTapeEmptyDeckBayView: View {
    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let pocket = Path(roundedRect: rect, cornerRadius: 19.12)

            // Deep brushed anodized bay floor.
            context.fill(
                pocket,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color(white: 0.032), location: 0.0),
                        .init(color: Color(white: 0.058), location: 0.45),
                        .init(color: Color(white: 0.028), location: 1.0)
                    ]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: size.width, y: size.height)
                )
            )

            // Machined inner deck plate frame.
            let innerPlate = Path(roundedRect: rect.insetBy(dx: 16, dy: 16), cornerRadius: 12)
            context.fill(innerPlate, with: .color(Color(white: 0.048)))
            context.stroke(innerPlate, with: .color(.white.opacity(0.06)), lineWidth: 0.8)

            // Twin toothed drive spindles aligned to portrait supply/takeup centers.
            let supply = CGPoint(
                x: OneTapeCassetteStandard.portraitSupplyCenter.x - 11.22,
                y: OneTapeCassetteStandard.portraitSupplyCenter.y - 10.97
            )
            let takeup = CGPoint(
                x: OneTapeCassetteStandard.portraitTakeupCenter.x - 11.22,
                y: OneTapeCassetteStandard.portraitTakeupCenter.y - 10.97
            )
            for center in [supply, takeup] {
                drawSpindle(context: &context, center: center)
            }

            // Left-side tape transport head block, pinch roller, and brass capstan.
            let headBlock = Path(roundedRect: CGRect(x: 18, y: 238, width: 32, height: 78), cornerRadius: 5)
            context.fill(
                headBlock,
                with: .linearGradient(
                    Gradient(colors: [Color(white: 0.24), Color(white: 0.14), Color(white: 0.08)]),
                    startPoint: CGPoint(x: 18, y: 277), endPoint: CGPoint(x: 50, y: 277)
                )
            )
            context.stroke(headBlock, with: .color(.white.opacity(0.16)), lineWidth: 0.8)
            // Polished magnetic head gap strip
            context.fill(
                Path(roundedRect: CGRect(x: 42, y: 254, width: 5, height: 46), cornerRadius: 2),
                with: .color(Color(white: 0.62))
            )

            // Rubber pinch roller + brass capstan shaft
            let roller = Path(ellipseIn: CGRect(x: 24, y: 374, width: 26, height: 26))
            context.fill(roller, with: .color(Color(white: 0.09)))
            context.stroke(roller, with: .color(.white.opacity(0.10)), lineWidth: 1)
            context.fill(
                Path(ellipseIn: CGRect(x: 33, y: 383, width: 8, height: 8)),
                with: .color(Color(red: 0.72, green: 0.58, blue: 0.34))
            )
            // Secondary upper guide post
            context.fill(
                Path(ellipseIn: CGRect(x: 31, y: 158, width: 12, height: 12)),
                with: .color(Color(white: 0.42))
            )
            context.fill(
                Path(ellipseIn: CGRect(x: 34.5, y: 161.5, width: 5, height: 5)),
                with: .color(Color(white: 0.12))
            )

            // Recessed bay perimeter shadow lip.
            context.stroke(pocket, with: .color(.black.opacity(0.85)), lineWidth: 3)
        }
        .clipShape(RoundedRectangle(cornerRadius: 19.12, style: .continuous))
    }

    private func drawSpindle(context: inout GraphicsContext, center: CGPoint) {
        let well = Path(ellipseIn: CGRect(x: center.x - 42, y: center.y - 42, width: 84, height: 84))
        context.fill(well, with: .color(Color(white: 0.022)))
        context.stroke(well, with: .color(.white.opacity(0.08)), lineWidth: 0.9)

        let flange = Path(ellipseIn: CGRect(x: center.x - 24, y: center.y - 24, width: 48, height: 48))
        context.fill(
            flange,
            with: .radialGradient(
                Gradient(colors: [Color(white: 0.24), Color(white: 0.11), Color(white: 0.06)]),
                center: center, startRadius: 2, endRadius: 24
            )
        )
        // 6 machined drive teeth
        for i in 0..<6 {
            let rad = Double(i) * .pi / 3.0
            let tx = center.x + cos(rad) * 14.5
            let ty = center.y + sin(rad) * 14.5
            context.fill(
                Path(ellipseIn: CGRect(x: tx - 3.2, y: ty - 3.2, width: 6.4, height: 6.4)),
                with: .color(Color(white: 0.62))
            )
        }
        // Central steel shaft
        let shaft = Path(ellipseIn: CGRect(x: center.x - 7.5, y: center.y - 7.5, width: 15, height: 15))
        context.fill(shaft, with: .color(Color(white: 0.48)))
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - 3.2, y: center.y - 3.2, width: 6.4, height: 6.4)),
            with: .color(Color(white: 0.14))
        )
    }
}
