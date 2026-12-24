import SwiftUI

/// Automatic ~1.9s cold-launch splash showcasing a CNC-milled obsidian-titanium
/// pocket cassette deck that shares the main player's spun-aluminum metal reels,
/// illuminated obsidian VU glass, and Braun signal-orange Play latch.
struct OneTapeLaunchSplashView: View {
    @ObservedObject var opening: OneTapeOpeningStore
    let reducedMotion: Bool

    private let signalOrange = Color(red: 0.945, green: 0.415, blue: 0.145)
    private let alabaster = Color(red: 0.945, green: 0.950, blue: 0.930)

    var body: some View {
        ZStack {
            // Deep studio obsidian canvas.
            Color(red: 0.042, green: 0.045, blue: 0.048)
                .ignoresSafeArea()

            // Subtle overhead studio spotlight + warm signal lift on Play latch.
            RadialGradient(
                stops: [
                    .init(color: Color.white.opacity(opening.splashPlayPressed ? 0.085 : 0.055), location: 0.0),
                    .init(color: signalOrange.opacity(opening.splashPlayPressed ? 0.055 : 0.0), location: 0.42),
                    .init(color: .clear, location: 1.0)
                ],
                center: UnitPoint(x: 0.5, y: 0.44),
                startRadius: 12,
                endRadius: 230
            )
            .ignoresSafeArea()
            .animation(.easeOut(duration: 0.42), value: opening.splashPlayPressed)

            VStack(spacing: 24) {
                titaniumMiniDeck
                    .scaleEffect(deckScale)
                    .offset(y: opening.splashRecoilY)

                VStack(spacing: 5) {
                    Text("One Cassette")
                        .font(.custom("InstrumentSerif-Italic", size: 22))
                        .tracking(-0.3)
                        .foregroundStyle(alabaster.opacity(opening.splashAppeared ? 0.92 : 0))
                    Text("STILLROOM AUDIO · HI-FI")
                        .font(.custom("GeistMono-Regular", fixedSize: 8.5))
                        .tracking(3.2)
                        .foregroundStyle(.white.opacity(opening.splashAppeared ? 0.32 : 0))
                }
                .offset(y: opening.splashAppeared ? 0 : 6)
            }
            .offset(y: -12)
        }
        .opacity(opening.splashDissolving ? 0 : 1)
        .allowsHitTesting(!opening.splashDissolving)
        .onAppear {
            opening.startSplashIfNeeded(reducedMotion: reducedMotion)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("One Cassette 启动动画")
        .accessibilityIdentifier("opening.splash")
    }

    private var deckScale: CGFloat {
        if reducedMotion { return 1 }
        if opening.splashDissolving { return 1.045 }
        return opening.splashAppeared ? 1.0 : 0.94
    }

    // MARK: - CNC Obsidian-Titanium Pocket Deck

    private var titaniumMiniDeck: some View {
        VStack(spacing: 0) {
            topTransportKeys
                .padding(.trailing, 18)
                .frame(width: 246, height: 15, alignment: .bottom)
                .offset(y: 2)

            ZStack {
                chassisShell
                cornerMicroScrews

                VStack(spacing: 10) {
                    deckHeader

                    HStack(alignment: .top, spacing: 11) {
                        VStack(spacing: 9) {
                            SplashObsidianVUMeter(
                                level: opening.splashMeterLevel,
                                powered: opening.splashPlayPressed
                            )
                            .frame(width: 68, height: 50)

                            speakerMatrixGrille
                                .frame(width: 62, height: 32)
                        }

                        SplashTitaniumCassetteBay(
                            spinStart: opening.splashSpinStart,
                            isPowered: opening.splashPlayPressed,
                            reducedMotion: reducedMotion
                        )
                        .frame(width: 140, height: 92)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 11)
                .padding(.bottom, 13)
            }
            .frame(width: 246, height: 142)
        }
        .opacity(opening.splashAppeared ? 1 : 0)
    }

    private var topTransportKeys: some View {
        HStack(alignment: .bottom, spacing: 5) {
            Spacer(minLength: 0)

            // Hero Braun signal-orange machined Play key.
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.96, green: 0.45, blue: 0.18),
                                Color(red: 0.78, green: 0.27, blue: 0.09)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 48, height: 15)
                    .overlay {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.42), .black.opacity(0.32)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.65
                            )
                    }
                    .overlay {
                        Image(systemName: "play.fill")
                            .font(.system(size: 6.2, weight: .bold))
                            .foregroundStyle(.white.opacity(0.92))
                            .offset(y: -1)
                    }
                    .offset(y: opening.splashPlayPressed ? 6.5 : 0)
            }
            .frame(height: 15, alignment: .bottom)
            .clipped()

            // Three anodized dark-titanium mechanical sibling keys.
            let symbols = ["stop.fill", "backward.fill", "forward.fill"]
            ForEach(symbols, id: \.self) { symbol in
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.25, green: 0.26, blue: 0.27),
                                     Color(red: 0.13, green: 0.14, blue: 0.15)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 24, height: 11)
                    .overlay {
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .strokeBorder(.white.opacity(0.16), lineWidth: 0.55)
                    }
                    .overlay {
                        Image(systemName: symbol)
                            .font(.system(size: 4.8, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.34))
                            .offset(y: -0.5)
                    }
            }
        }
    }

    private var chassisShell: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color(red: 0.215, green: 0.222, blue: 0.230), location: 0.0),
                            .init(color: Color(red: 0.145, green: 0.150, blue: 0.156), location: 0.45),
                            .init(color: Color(red: 0.095, green: 0.100, blue: 0.105), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Overhead anodized chamfer sheen.
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.085), location: 0.0),
                    .init(color: .clear, location: 0.30)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            // Fine horizontal CNC brushed aluminum grain.
            Canvas { context, size in
                var grain = Path()
                var y: CGFloat = 2
                while y < size.height {
                    grain.move(to: CGPoint(x: 0, y: y))
                    grain.addLine(to: CGPoint(x: size.width, y: y))
                    y += 3.0
                }
                context.stroke(grain, with: .color(.white.opacity(0.022)), lineWidth: 0.5)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.32), location: 0.0),
                            .init(color: .white.opacity(0.10), location: 0.42),
                            .init(color: .black.opacity(0.55), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.9
                )
        }
        .shadow(color: .black.opacity(0.78), radius: 30, x: 0, y: 18)
        .shadow(color: .black.opacity(0.45), radius: 7, x: 0, y: 4)
    }

    private var cornerMicroScrews: some View {
        GeometryReader { proxy in
            let inset: CGFloat = 7.5
            let points = [
                CGPoint(x: inset, y: inset),
                CGPoint(x: proxy.size.width - inset, y: inset),
                CGPoint(x: inset, y: proxy.size.height - inset),
                CGPoint(x: proxy.size.width - inset, y: proxy.size.height - inset)
            ]
            ForEach(0..<points.count, id: \.self) { idx in
                Circle()
                    .fill(Color(white: 0.06))
                    .frame(width: 3.2, height: 3.2)
                    .overlay {
                        Circle().strokeBorder(.white.opacity(0.20), lineWidth: 0.5)
                    }
                    .position(points[idx])
            }
        }
        .allowsHitTesting(false)
    }

    private var deckHeader: some View {
        HStack(alignment: .center) {
            HStack(spacing: 6) {
                Circle()
                    .fill(opening.splashPlayPressed ? signalOrange : Color(white: 0.28))
                    .frame(width: 5.0, height: 5.0)
                    .shadow(
                        color: opening.splashPlayPressed ? signalOrange.opacity(0.90) : .clear,
                        radius: 4.5
                    )
                Text("DECK · 01")
                    .font(.custom("GeistMono-Regular", fixedSize: 7.4))
                    .tracking(1.6)
                    .foregroundStyle(alabaster.opacity(0.58))
            }
            Spacer()
            Text("TYPE IV · METAL")
                .font(.custom("GeistMono-Regular", fixedSize: 6.8))
                .tracking(1.3)
                .foregroundStyle(.white.opacity(0.32))
        }
        .padding(.horizontal, 2)
    }

    /// Dieter Rams inspired precision CNC-drilled 4×9 micro-perforation speaker matrix.
    private var speakerMatrixGrille: some View {
        Canvas { context, size in
            let cols = 9
            let rows = 4
            let stepX = size.width / CGFloat(cols - 1)
            let stepY = size.height / CGFloat(rows - 1)
            let holeR: CGFloat = 1.25
            for r in 0..<rows {
                for c in 0..<cols {
                    let x = CGFloat(c) * stepX
                    let y = CGFloat(r) * stepY
                    let rect = CGRect(x: x - holeR, y: y - holeR, width: holeR * 2, height: holeR * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(.black.opacity(0.68)))
                    context.stroke(
                        Path(ellipseIn: rect.offsetBy(dx: 0, dy: 0.4)),
                        with: .color(.white.opacity(0.12)),
                        lineWidth: 0.45
                    )
                }
            }
        }
    }
}

// MARK: - Illuminated Obsidian Mini VU Meter

private struct SplashObsidianVUMeter: View {
    let level: CGFloat
    let powered: Bool

    private let ivory = Color(red: 0.935, green: 0.942, blue: 0.912)
    private let amber = Color(red: 0.965, green: 0.435, blue: 0.145)

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.082, green: 0.088, blue: 0.086),
                            Color(red: 0.032, green: 0.036, blue: 0.035)
                        ],
                        center: UnitPoint(x: 0.5, y: 0.38),
                        startRadius: 2,
                        endRadius: 44
                    )
                )

            if powered {
                RadialGradient(
                    colors: [amber.opacity(0.14), .clear],
                    center: UnitPoint(x: 0.5, y: 0.72),
                    startRadius: 2,
                    endRadius: 36
                )
                .transition(.opacity)
            }

            Canvas { context, size in
                let cx = size.width * 0.5
                let pivotY = size.height * 0.96
                let radius = size.height * 0.72
                let startDeg = -50.0
                let redStartDeg = 14.0
                let endDeg = 50.0

                var normalArc = Path()
                normalArc.addArc(center: CGPoint(x: cx, y: pivotY), radius: radius,
                                 startAngle: .degrees(startDeg - 90), endAngle: .degrees(redStartDeg - 90), clockwise: false)
                context.stroke(normalArc, with: .color(ivory.opacity(powered ? 0.36 : 0.18)), lineWidth: 0.85)

                var hotArc = Path()
                hotArc.addArc(center: CGPoint(x: cx, y: pivotY), radius: radius,
                              startAngle: .degrees(redStartDeg - 90), endAngle: .degrees(endDeg - 90), clockwise: false)
                context.stroke(hotArc, with: .color(amber.opacity(powered ? 0.92 : 0.35)), lineWidth: 1.45)

                var ticks = Path()
                for idx in 0...8 {
                    let deg = startDeg + (endDeg - startDeg) * Double(idx) / 8.0
                    let rad = (deg - 90) * .pi / 180
                    let major = idx % 2 == 0
                    let r0 = radius - (major ? 4.2 : 2.2)
                    ticks.move(to: CGPoint(x: cx + cos(rad) * r0, y: pivotY + sin(rad) * r0))
                    ticks.addLine(to: CGPoint(x: cx + cos(rad) * radius, y: pivotY + sin(rad) * radius))
                }
                context.stroke(ticks, with: .color(ivory.opacity(powered ? 0.42 : 0.18)), lineWidth: 0.6)
            }

            Text("VU")
                .font(.custom("GeistMono-Regular", fixedSize: 6.2))
                .tracking(1.6)
                .foregroundStyle(ivory.opacity(powered ? 0.34 : 0.16))
                .offset(y: 6)

            // Glowing amber needle pivoting cleanly from lower bezel.
            let needleAngle = -46.0 + Double(min(1, max(0, level))) * 88.0
            ZStack {
                if powered {
                    Rectangle()
                        .fill(amber.opacity(0.32))
                        .frame(width: 3.4, height: 33)
                        .blur(radius: 1.5)
                        .offset(y: -16.5)
                }
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.99, green: 0.68, blue: 0.34), amber, ivory.opacity(0.9)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 1.15, height: 33)
                    .offset(y: -16.5)
            }
            .rotationEffect(.degrees(needleAngle), anchor: .bottom)
            .offset(y: 23)

            // Center pivot jewel.
            Circle()
                .fill(Color(white: 0.14))
                .frame(width: 7.5, height: 7.5)
                .overlay { Circle().strokeBorder(ivory.opacity(0.28), lineWidth: 0.6) }
                .overlay { Circle().fill(amber.opacity(powered ? 0.95 : 0.35)).frame(width: 2.2, height: 2.2) }
                .offset(y: 23)

            // Sapphire glass diagonal reflection.
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.09), location: 0.0),
                    .init(color: .clear, location: 0.44)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.black.opacity(0.75), .white.opacity(0.16)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.85
                )
        }
    }
}

// MARK: - Smoked Sapphire Cassette Bay with Spun-Aluminum Metal Reels

private struct SplashTitaniumCassetteBay: View {
    let spinStart: Date?
    let isPowered: Bool
    let reducedMotion: Bool

    private let signalOrange = Color(red: 0.945, green: 0.415, blue: 0.145)

    var body: some View {
        TimelineView(.animation(paused: spinStart == nil || reducedMotion)) { timeline in
            let degrees = hubRotationDegrees(at: timeline.date)
            ZStack {
                // Deep recessed obsidian deck cavity.
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.036, green: 0.040, blue: 0.044),
                                     Color(red: 0.068, green: 0.072, blue: 0.078)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                // Sculpted miniature smoked-metal C60 cassette inside the bay.
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.14, green: 0.148, blue: 0.158),
                                         Color(red: 0.095, green: 0.100, blue: 0.108)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(.white.opacity(0.12), lineWidth: 0.55)
                        }

                    VStack(spacing: 5) {
                        // Precision metallic-ivory J-label band with crisp Braun orange stripe.
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                                .fill(Color(red: 0.91, green: 0.915, blue: 0.895))
                            HStack {
                                Text("C60")
                                    .font(.custom("GeistMono-Regular", fixedSize: 5.8))
                                    .foregroundStyle(.black.opacity(0.55))
                                Spacer()
                                Text("SIDE A")
                                    .font(.custom("GeistMono-Regular", fixedSize: 5.5))
                                    .tracking(0.6)
                                    .foregroundStyle(.black.opacity(0.45))
                            }
                            .padding(.horizontal, 5)
                            .padding(.bottom, 4.2)

                            Rectangle()
                                .fill(signalOrange)
                                .frame(height: 2.4)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 2.2, style: .continuous))
                        .frame(height: 14.5)
                        .padding(.horizontal, 8)
                        .padding(.top, 7)

                        // Smoked tape window with asymmetric magnetic tape packs & twin metal reels.
                        ZStack {
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(Color(red: 0.032, green: 0.035, blue: 0.038))
                                .frame(width: 102, height: 38)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                                        .strokeBorder(.white.opacity(0.11), lineWidth: 0.55)
                                }

                            // Subtle oxide tape pack silhouettes behind left/right reels.
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(Color(red: 0.11, green: 0.095, blue: 0.088))
                                    .frame(width: 34, height: 34)
                                Circle()
                                    .fill(Color(red: 0.11, green: 0.095, blue: 0.088))
                                    .frame(width: 28, height: 28)
                            }
                            .mask {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .frame(width: 100, height: 36)
                            }

                            // Twin brushed spun-aluminum cassette reels!
                            HStack(spacing: 18) {
                                SplashSpunAluminumReel(rotation: degrees, accent: signalOrange, powered: isPowered)
                                SplashSpunAluminumReel(rotation: degrees * 1.12 + 24, accent: signalOrange, powered: isPowered)
                            }
                        }

                        // Machined capstan & pinch-roller guide trough.
                        HStack(spacing: 14) {
                            Circle()
                                .fill(Color(white: 0.04))
                                .frame(width: 4.5, height: 4.5)
                                .overlay { Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.45) }
                            RoundedRectangle(cornerRadius: 1.5)
                                .fill(Color(white: 0.04))
                                .frame(width: 28, height: 4.0)
                                .overlay { RoundedRectangle(cornerRadius: 1.5).strokeBorder(.white.opacity(0.10), lineWidth: 0.4) }
                            Circle()
                                .fill(Color(white: 0.04))
                                .frame(width: 4.5, height: 4.5)
                                .overlay { Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.45) }
                        }
                        .padding(.bottom, 5)
                    }
                }
                .padding(6.5)

                // Smoked sapphire cover glass diagonal glare.
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(isPowered ? 0.13 : 0.08), location: 0.0),
                        .init(color: .white.opacity(0.02), location: 0.26),
                        .init(color: .clear, location: 0.46),
                        .init(color: .white.opacity(0.035), location: 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .allowsHitTesting(false)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.black.opacity(0.85), .white.opacity(0.15)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.9
                    )
            }
        }
    }

    /// Quadratic motor torque spin-up for the first `0.36s`, then steady transport speed.
    private func hubRotationDegrees(at date: Date) -> Double {
        guard let spinStart, !reducedMotion else { return 0 }
        let t = max(0, date.timeIntervalSince(spinStart))
        let ramp: Double = 0.36
        let steadySpeed: Double = 360
        if t <= ramp {
            return 0.5 * (steadySpeed / ramp) * t * t
        }
        return 0.5 * steadySpeed * ramp + steadySpeed * (t - ramp)
    }
}

private struct SplashSpunAluminumReel: View {
    let rotation: Double
    let accent: Color
    let powered: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    AngularGradient(
                        stops: [
                            .init(color: Color(white: 0.86), location: 0.00),
                            .init(color: Color(white: 0.44), location: 0.15),
                            .init(color: Color(white: 0.26), location: 0.28),
                            .init(color: Color(white: 0.72), location: 0.44),
                            .init(color: Color(white: 0.90), location: 0.54),
                            .init(color: Color(white: 0.46), location: 0.68),
                            .init(color: Color(white: 0.28), location: 0.80),
                            .init(color: Color(white: 0.74), location: 0.93),
                            .init(color: Color(white: 0.86), location: 1.00)
                        ],
                        center: .center,
                        angle: .degrees(20)
                    )
                )
                .overlay {
                    Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.5)
                }

            Canvas { context, size in
                let cx = size.width * 0.5
                let cy = size.height * 0.5
                let outerR = size.width * 0.5
                let hubR = outerR * 0.48
                let boreR = outerR * 0.26
                let base = rotation * .pi / 180.0

                // 3 rotating Nab-style sector cutouts.
                for idx in 0..<3 {
                    let start = base + Double(idx) * (2.0 * .pi / 3.0)
                    let span = 0.56
                    var cutout = Path()
                    cutout.addArc(center: CGPoint(x: cx, y: cy), radius: outerR * 0.84,
                                  startAngle: .radians(start), endAngle: .radians(start + span), clockwise: false)
                    cutout.addArc(center: CGPoint(x: cx, y: cy), radius: outerR * 0.54,
                                  startAngle: .radians(start + span), endAngle: .radians(start), clockwise: true)
                    cutout.closeSubpath()
                    context.fill(cutout, with: .color(Color(red: 0.04, green: 0.044, blue: 0.048)))

                    if idx == 0 {
                        let pinAngle = start + span + 0.74
                        let px = cx + CGFloat(cos(pinAngle)) * (outerR * 0.68)
                        let py = cy + CGFloat(sin(pinAngle)) * (outerR * 0.68)
                        context.fill(
                            Path(ellipseIn: CGRect(x: px - 1.0, y: py - 1.0, width: 2.0, height: 2.0)),
                            with: .color(powered ? accent : Color(white: 0.22))
                        )
                    }
                }

                // Dark hub collar + 6 sprocket teeth.
                context.fill(
                    Path(ellipseIn: CGRect(x: cx - hubR, y: cy - hubR, width: hubR * 2, height: hubR * 2)),
                    with: .color(Color(red: 0.10, green: 0.105, blue: 0.112))
                )
                for tooth in 0..<6 {
                    let rad = base + Double(tooth) * (.pi / 3.0)
                    var line = Path()
                    line.move(to: CGPoint(x: cx + CGFloat(cos(rad)) * boreR, y: cy + CGFloat(sin(rad)) * boreR))
                    line.addLine(to: CGPoint(x: cx + CGFloat(cos(rad)) * (hubR - 1.0), y: cy + CGFloat(sin(rad)) * (hubR - 1.0)))
                    context.stroke(line, with: .color(.white.opacity(0.82)),
                                   style: StrokeStyle(lineWidth: 1.15, lineCap: .round))
                }
                context.fill(
                    Path(ellipseIn: CGRect(x: cx - boreR, y: cy - boreR, width: boreR * 2, height: boreR * 2)),
                    with: .color(Color(red: 0.03, green: 0.034, blue: 0.038))
                )
            }
        }
        .frame(width: 29, height: 29)
    }
}
