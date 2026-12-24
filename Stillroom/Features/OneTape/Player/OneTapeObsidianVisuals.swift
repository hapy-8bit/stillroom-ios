import SwiftUI

/// Four zero-bitmap, razor-sharp vector dark-glass audio instruments rendered via
/// Metal-backed `SwiftUI Canvas`: VU Meter, Spectral Bars, Horizon Ridges, Studio Scope.
struct OneTapeObsidianInstrumentScreen: View {
    let style: OneTapeAppearance.ScreenStyle
    let readout: OneTapePlaybackReadout
    let state: OneTapeObsidianAudioState
    var isPreview: Bool = false

    private var titleText: String {
        if readout.hasTrack {
            let trimmed = readout.title.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "未命名歌曲" : trimmed
        }
        return isPreview ? "One Cassette" : "NO TAPE"
    }

    private var timeText: String {
        readout.hasTrack ? readout.positionLabel : (isPreview ? "1:24" : "--:--")
    }

    private var trackNumber: String {
        readout.hasTrack ? readout.trackLabel : (isPreview ? "01/08" : "--/--")
    }

    private var sideCode: String {
        let sideA = readout.trackCount <= 1 || readout.trackIndex < readout.trackCount / 2
        return sideA ? "A" : "B"
    }

    private var isLive: Bool { (readout.isPlaying && !readout.isPreparing) || isPreview }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let isTall = size.height > size.width
            ZStack {
                OneTapeObsidianGlassBackdrop(energy: state.rms)

                Canvas { context, canvasSize in
                    switch style {
                    case .meters:
                        drawVUMeter(context: &context, size: canvasSize, isTall: isTall)
                    case .waterfall:
                        drawSpectralBars(context: &context, size: canvasSize, isTall: isTall)
                    case .dunes:
                        drawHorizonRidges(context: &context, size: canvasSize, isTall: isTall)
                    case .oscilloscope:
                        drawStudioScope(context: &context, size: canvasSize, isTall: isTall)
                    default:
                        break
                    }
                }

                telemetryOverlay(size: size, isTall: isTall)
            }
        }
    }

    // MARK: - 1. Illuminated Analog VU Meter (.meters)

    private func drawVUMeter(context: inout GraphicsContext, size: CGSize, isTall: Bool) {
        let cx = size.width * 0.5
        let pivotY = isTall ? size.height * 0.65 : size.height * 0.895
        let radius = isTall ? size.width * 0.42 : min(size.width * 0.425, size.height * 0.665)
        let startDeg = isTall ? -49.0 : -52.0
        let endDeg = isTall ? 49.0 : 52.0
        let redStartDeg = startDeg + (endDeg - startDeg) * 0.69

        // Subtle warm dial spotlight behind the scale arc.
        let glowCenter = CGPoint(x: cx, y: pivotY - radius * 0.46)
        let glowRect = CGRect(x: glowCenter.x - radius, y: glowCenter.y - radius * 0.85,
                              width: radius * 2, height: radius * 1.7)
        context.fill(
            Path(ellipseIn: glowRect),
            with: .radialGradient(
                Gradient(colors: [
                    OneTapeObsidianPalette.ivory.opacity(0.055 + state.vuNeedle * 0.04),
                    OneTapeObsidianPalette.amber.opacity(0.025 + state.vuNeedle * 0.045),
                    .clear
                ]),
                center: glowCenter,
                startRadius: 4,
                endRadius: radius * 0.96
            )
        )

        // Inner reference hairline arc.
        var innerArc = Path()
        innerArc.addArc(center: CGPoint(x: cx, y: pivotY), radius: radius - 14.5,
                        startAngle: .degrees(startDeg - 90), endAngle: .degrees(endDeg - 90), clockwise: false)
        context.stroke(innerArc, with: .color(OneTapeObsidianPalette.ivory.opacity(0.11)),
                       style: StrokeStyle(lineWidth: 0.65, lineCap: .round))

        // Main calibration arc: ivory normal range + luminous amber overload zone.
        var normalArc = Path()
        normalArc.addArc(center: CGPoint(x: cx, y: pivotY), radius: radius,
                         startAngle: .degrees(startDeg - 90), endAngle: .degrees(redStartDeg - 90), clockwise: false)
        context.stroke(normalArc, with: .color(OneTapeObsidianPalette.ivory.opacity(0.32)),
                       style: StrokeStyle(lineWidth: 1.05, lineCap: .round))

        var hotArc = Path()
        hotArc.addArc(center: CGPoint(x: cx, y: pivotY), radius: radius,
                      startAngle: .degrees(redStartDeg - 90), endAngle: .degrees(endDeg - 90), clockwise: false)
        context.stroke(hotArc, with: .color(OneTapeObsidianPalette.amber.opacity(0.24)),
                       style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        context.stroke(hotArc, with: .color(OneTapeObsidianPalette.amber.opacity(0.92)),
                       style: StrokeStyle(lineWidth: 1.75, lineCap: .round))

        // 28 minor & major precision radial tick marks.
        let tickCount = 28
        for idx in 0...tickCount {
            let t = Double(idx) / Double(tickCount)
            let deg = startDeg + (endDeg - startDeg) * t
            let rad = (deg - 90) * .pi / 180
            let isMajor = idx % 4 == 0
            let isHot = deg >= redStartDeg - 0.5
            let innerR = radius - (isMajor ? 7.0 : 3.6)
            let outerR = radius + (isMajor ? 0.5 : 0.0)
            var tick = Path()
            tick.move(to: CGPoint(x: cx + cos(rad) * innerR, y: pivotY + sin(rad) * innerR))
            tick.addLine(to: CGPoint(x: cx + cos(rad) * outerR, y: pivotY + sin(rad) * outerR))
            let color = isHot
                ? OneTapeObsidianPalette.amber.opacity(isMajor ? 0.92 : 0.52)
                : OneTapeObsidianPalette.ivory.opacity(isMajor ? 0.58 : 0.24)
            context.stroke(tick, with: .color(color),
                           style: StrokeStyle(lineWidth: isMajor ? 1.0 : 0.65, lineCap: .round))
        }

        // Calibrated dB numerals tucked cleanly inside the arc.
        let landmarks: [(Double, String, Bool)] = [
            (0.00, "-20", false),
            (0.24, "-10", false),
            (0.47, "-5", false),
            (0.69, "0", true),
            (1.00, "+3", true)
        ]
        let labelRadius = radius - 18.5
        for (frac, label, isHot) in landmarks {
            let deg = startDeg + (endDeg - startDeg) * frac
            let rad = (deg - 90) * .pi / 180
            let point = CGPoint(x: cx + cos(rad) * labelRadius, y: pivotY + sin(rad) * labelRadius)
            let resolved = context.resolve(
                Text(label)
                    .font(.custom("GeistMono-Regular", size: isTall ? 6.4 : 7.0))
                    .foregroundStyle(isHot ? OneTapeObsidianPalette.amber.opacity(0.92) : OneTapeObsidianPalette.ivory.opacity(0.52))
            )
            context.draw(resolved, at: point, anchor: .center)
        }

        // Dial centerpiece crest ("V U").
        let crestY = pivotY - radius * 0.44
        let crest = context.resolve(
            Text("V U")
                .font(.custom("GeistMono-Regular", size: isTall ? 8.5 : 9.5))
                .tracking(2.4)
                .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.30))
        )
        context.draw(crest, at: CGPoint(x: cx, y: crestY), anchor: .center)

        // Peak-hold luminous amber marker riding outside the scale arc.
        if state.vuPeak > 0.02 {
            let peakDeg = startDeg + (endDeg - startDeg) * min(1, state.vuPeak)
            let peakRad = (peakDeg - 90) * .pi / 180
            let beadCenter = CGPoint(x: cx + cos(peakRad) * (radius + 4.5),
                                     y: pivotY + sin(peakRad) * (radius + 4.5))
            context.fill(Path(ellipseIn: CGRect(x: beadCenter.x - 4, y: beadCenter.y - 4, width: 8, height: 8)),
                         with: .color(OneTapeObsidianPalette.amber.opacity(0.28)))
            context.fill(Path(ellipseIn: CGRect(x: beadCenter.x - 1.6, y: beadCenter.y - 1.6, width: 3.2, height: 3.2)),
                         with: .color(OneTapeObsidianPalette.amberCore))
        }

        // Ballistic luminescent needle with cast shadow + soft phosphor bloom.
        let needleFrac = min(1.02, max(0, state.vuNeedle))
        let needleDeg = startDeg + (endDeg - startDeg) * needleFrac
        let needleRad = (needleDeg - 90) * .pi / 180
        let cosA = cos(needleRad)
        let sinA = sin(needleRad)
        let perpX = -sinA
        let perpY = cosA
        let tipR = radius + 2.5
        let basePoint = CGPoint(x: cx + cosA * 6, y: pivotY + sinA * 6)
        let tipPoint = CGPoint(x: cx + cosA * tipR, y: pivotY + sinA * tipR)

        var shadowLine = Path()
        shadowLine.move(to: CGPoint(x: basePoint.x + 1.4, y: basePoint.y + 1.8))
        shadowLine.addLine(to: CGPoint(x: tipPoint.x + 1.4, y: tipPoint.y + 1.8))
        context.stroke(shadowLine, with: .color(.black.opacity(0.58)),
                       style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

        var glowLine = Path()
        glowLine.move(to: basePoint)
        glowLine.addLine(to: tipPoint)
        context.stroke(glowLine, with: .color(OneTapeObsidianPalette.amber.opacity(0.26)),
                       style: StrokeStyle(lineWidth: 5.0, lineCap: .round))

        var tapered = Path()
        tapered.move(to: CGPoint(x: basePoint.x + perpX * 1.15, y: basePoint.y + perpY * 1.15))
        tapered.addLine(to: CGPoint(x: tipPoint.x + perpX * 0.42, y: tipPoint.y + perpY * 0.42))
        tapered.addLine(to: CGPoint(x: tipPoint.x - perpX * 0.42, y: tipPoint.y - perpY * 0.42))
        tapered.addLine(to: CGPoint(x: basePoint.x - perpX * 1.15, y: basePoint.y - perpY * 1.15))
        tapered.closeSubpath()
        context.fill(
            tapered,
            with: .linearGradient(
                Gradient(colors: [
                    OneTapeObsidianPalette.ivory.opacity(0.92),
                    OneTapeObsidianPalette.amber,
                    OneTapeObsidianPalette.amberCore
                ]),
                startPoint: basePoint,
                endPoint: tipPoint
            )
        )

        // Machined pivot jewel cap.
        let jewelR: CGFloat = isTall ? 7.5 : 8.5
        let jewelRect = CGRect(x: cx - jewelR, y: pivotY - jewelR, width: jewelR * 2, height: jewelR * 2)
        context.fill(Path(ellipseIn: jewelRect), with: .color(Color(red: 0.11, green: 0.12, blue: 0.115)))
        context.stroke(Path(ellipseIn: jewelRect), with: .color(OneTapeObsidianPalette.ivory.opacity(0.32)),
                       lineWidth: 0.8)
        context.fill(Path(ellipseIn: CGRect(x: cx - 2.0, y: pivotY - 2.0, width: 4.0, height: 4.0)),
                     with: .color(OneTapeObsidianPalette.amber))

        // Tall-mode auxiliary stereo peak bar beneath pivot.
        if isTall {
            let barY = size.height * 0.77
            let barX: CGFloat = 18
            let barW = size.width - 36
            let segs = 20
            let gap: CGFloat = 2.0
            let segW = (barW - gap * CGFloat(segs - 1)) / CGFloat(segs)
            let lit = Int((state.vuNeedle * Double(segs)).rounded())
            for s in 0..<segs {
                let rect = CGRect(x: barX + CGFloat(s) * (segW + gap), y: barY, width: segW, height: 3.5)
                let hot = s >= 15
                let color: Color = s < lit
                    ? (hot ? OneTapeObsidianPalette.amber : OneTapeObsidianPalette.ivory.opacity(0.86))
                    : OneTapeObsidianPalette.ivory.opacity(0.08)
                context.fill(Path(roundedRect: rect, cornerRadius: 0.7), with: .color(color))
            }
        }
    }

    // MARK: - 2. Architectural Segmented Spectrum (.waterfall)

    private func drawSpectralBars(context: inout GraphicsContext, size: CGSize, isTall: Bool) {
        let padX: CGFloat = 13
        let topY: CGFloat = isTall ? 40 : 34
        let bottomY: CGFloat = size.height - (isTall ? 32 : 24)
        let matrixW = size.width - padX * 2
        let matrixH = max(24, bottomY - topY)

        // Subtle Swiss header hairline divider.
        var divider = Path()
        divider.move(to: CGPoint(x: padX, y: topY - 7))
        divider.addLine(to: CGPoint(x: size.width - padX, y: topY - 7))
        context.stroke(divider, with: .color(OneTapeObsidianPalette.ivory.opacity(0.11)), lineWidth: 0.6)

        let cols = isTall ? 16 : 24
        let rows = isTall ? 18 : 13
        let colGap: CGFloat = isTall ? 2.4 : 2.2
        let rowGap: CGFloat = 2.0
        let colW = (matrixW - colGap * CGFloat(cols - 1)) / CGFloat(cols)
        let segH = (matrixH - rowGap * CGFloat(rows - 1)) / CGFloat(rows)

        for col in 0..<cols {
            let sourceIdx = cols == state.bands.count
                ? col
                : min(state.bands.count - 1, Int(Double(col) / Double(cols) * Double(state.bands.count)))
            let level = state.bands[sourceIdx]
            let peakLevel = state.heldPeaks[sourceIdx]
            let litRows = Int(floor(level * Double(rows) + 0.001))
            let peakRow = peakLevel > 0.04 ? min(rows - 1, Int(floor(peakLevel * Double(rows)))) : -1
            let x = padX + CGFloat(col) * (colW + colGap)

            if litRows > 0 {
                let glowTop = bottomY - CGFloat(litRows) * (segH + rowGap)
                let glowRect = CGRect(x: x - 1, y: glowTop, width: colW + 2, height: bottomY - glowTop)
                context.fill(
                    Path(roundedRect: glowRect, cornerRadius: 1.5),
                    with: .color(OneTapeObsidianPalette.ivory.opacity(0.055))
                )
            }

            for row in 0..<rows {
                let y = bottomY - CGFloat(row + 1) * segH - CGFloat(row) * rowGap
                let rect = CGRect(x: x, y: y, width: colW, height: segH)
                let isHotZone = Double(row) / Double(rows) >= 0.76

                if row < litRows {
                    let frac = Double(row + 1) / Double(rows)
                    let fillColor: Color = isHotZone
                        ? OneTapeObsidianPalette.amber.opacity(0.95)
                        : OneTapeObsidianPalette.ivory.opacity(0.56 + frac * 0.40)
                    context.fill(Path(roundedRect: rect, cornerRadius: 0.8), with: .color(fillColor))
                } else if row == peakRow {
                    let capRect = CGRect(x: x, y: y + segH * 0.25, width: colW, height: max(1.6, segH * 0.55))
                    context.fill(
                        Path(roundedRect: capRect.insetBy(dx: -1.0, dy: -1.0), cornerRadius: 1.2),
                        with: .color(OneTapeObsidianPalette.amber.opacity(0.28))
                    )
                    context.fill(Path(roundedRect: capRect, cornerRadius: 0.7),
                                 with: .color(OneTapeObsidianPalette.amberCore))
                } else {
                    let ghostOpacity = row == 0 ? 0.11 : 0.046
                    context.fill(Path(roundedRect: rect, cornerRadius: 0.8),
                                 with: .color(OneTapeObsidianPalette.ivory.opacity(ghostOpacity)))
                }
            }
        }

        // Calibrated acoustic frequency scale marks below the baseline.
        let hzMarks: [(Double, String)] = [(0.04, "60"), (0.28, "250"), (0.52, "1K"), (0.76, "4K"), (0.96, "16K")]
        let hzY = bottomY + (isTall ? 11 : 10)
        for (u, label) in hzMarks {
            let x = padX + CGFloat(u) * matrixW
            let text = context.resolve(
                Text(label)
                    .font(.custom("GeistMono-Regular", size: 6.2))
                    .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.30))
            )
            context.draw(text, at: CGPoint(x: x, y: hzY), anchor: .center)
        }
    }

    // MARK: - 3. Acoustic Horizon Ridges (.dunes)

    private func drawHorizonRidges(context: inout GraphicsContext, size: CGSize, isTall: Bool) {
        let padX: CGFloat = 14
        let topY: CGFloat = isTall ? 60 : 48
        let bottomY: CGFloat = size.height - (isTall ? 40 : 27)
        let spanW = size.width - padX * 2
        let rows = OneTapeObsidianAudioState.ridgeRows
        let cols = OneTapeObsidianAudioState.ridgeColumns
        let maxPeakH: CGFloat = isTall ? 56 : 54

        for row in 0..<rows {
            let depth = Double(row) / Double(rows - 1) // 0 = far horizon, 1 = foreground
            let perspective = pow(depth, 1.18)
            let baseY = topY + CGFloat(perspective) * (bottomY - topY)
            let samples = state.ridges[row]
            let rowLift = (0.58 + depth * 0.56) * Double(maxPeakH)

            var points: [CGPoint] = []
            points.reserveCapacity(cols)
            var peakAmplitude = 0.0
            for col in 0..<cols {
                let u = Double(col) / Double(cols - 1)
                let x = padX + CGFloat(u) * spanW
                // Delicate resting topographic relief keeps the paused print sculptural.
                let window = pow(sin(u * .pi), 1.6)
                let restSwell = (0.5 + 0.5 * sin(u * .pi * 3.0 + Double(row) * 0.72)) * 2.2 * window
                let dynamicH = samples[col] * rowLift
                peakAmplitude = max(peakAmplitude, samples[col])
                points.append(CGPoint(x: x, y: baseY - CGFloat(restSwell + dynamicH)))
            }

            let curve = smoothCurvePath(through: points)

            // Hidden-line occlusion: opaque dark-glass apron masks distant lines behind closer peaks.
            var occlusion = curve
            occlusion.addLine(to: CGPoint(x: padX + spanW, y: size.height))
            occlusion.addLine(to: CGPoint(x: padX, y: size.height))
            occlusion.closeSubpath()
            context.fill(
                occlusion,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color(red: 0.088, green: 0.095, blue: 0.092), location: 0.0),
                        .init(color: OneTapeObsidianPalette.occlusionFill, location: 0.24),
                        .init(color: OneTapeObsidianPalette.occlusionFill, location: 1.0)
                    ]),
                    startPoint: CGPoint(x: size.width * 0.5, y: baseY - maxPeakH * 0.75),
                    endPoint: CGPoint(x: size.width * 0.5, y: baseY + 12)
                )
            )

            // Subtle phosphor bloom on front 3 hero ridges.
            if row >= rows - 3, peakAmplitude > 0.12 {
                context.stroke(curve,
                               with: .color(OneTapeObsidianPalette.ivory.opacity(0.14 * depth)),
                               style: StrokeStyle(lineWidth: 3.6, lineCap: .round, lineJoin: .round))
            }

            let strokeWidth = 0.65 + depth * 0.75
            let strokeOpacity = 0.24 + depth * 0.72
            context.stroke(curve,
                           with: .color(OneTapeObsidianPalette.ivory.opacity(strokeOpacity)),
                           style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round))

            // Luminous signal-orange summit kiss when acoustic energy crests high.
            if peakAmplitude > 0.46 {
                var run: [CGPoint] = []
                let strength = min(1.0, (peakAmplitude - 0.46) * 2.2)
                for col in 0..<cols {
                    if samples[col] > 0.40 {
                        run.append(points[col])
                    } else if run.count >= 2 {
                        let crest = smoothCurvePath(through: run)
                        context.stroke(crest,
                                       with: .color(OneTapeObsidianPalette.amber.opacity(0.28 * strength)),
                                       style: StrokeStyle(lineWidth: 3.8, lineCap: .round))
                        context.stroke(crest,
                                       with: .color(OneTapeObsidianPalette.amber.opacity(0.92 * strength)),
                                       style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
                        run.removeAll(keepingCapacity: true)
                    } else {
                        run.removeAll(keepingCapacity: true)
                    }
                }
                if run.count >= 2 {
                    let crest = smoothCurvePath(through: run)
                    context.stroke(crest,
                                   with: .color(OneTapeObsidianPalette.amber.opacity(0.28 * strength)),
                                   style: StrokeStyle(lineWidth: 3.8, lineCap: .round))
                    context.stroke(crest,
                                   with: .color(OneTapeObsidianPalette.amber.opacity(0.92 * strength)),
                                   style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
                }
            }
        }
    }

    // MARK: - 4. Precision Phosphor Studio Scope (.oscilloscope)

    private func drawStudioScope(context: inout GraphicsContext, size: CGSize, isTall: Bool) {
        let insetX: CGFloat = 11
        let insetY: CGFloat = 11
        let frameRect = CGRect(x: insetX, y: insetY, width: size.width - insetX * 2, height: size.height - insetY * 2)
        let cx = frameRect.midX
        let cy = frameRect.midY

        // Subtle outer optical reticle frame + bright corner registration marks.
        context.stroke(Path(roundedRect: frameRect, cornerRadius: 1.5),
                       with: .color(OneTapeObsidianPalette.ivory.opacity(0.11)),
                       lineWidth: 0.6)
        drawCornerTicks(context: &context, rect: frameRect, length: 5.5,
                        color: OneTapeObsidianPalette.ivory.opacity(0.36))

        // Center crosshairs with precision calibration ruler ticks.
        var axes = Path()
        axes.move(to: CGPoint(x: frameRect.minX + 4, y: cy))
        axes.addLine(to: CGPoint(x: frameRect.maxX - 4, y: cy))
        axes.move(to: CGPoint(x: cx, y: frameRect.minY + 14))
        axes.addLine(to: CGPoint(x: cx, y: frameRect.maxY - 14))
        context.stroke(axes, with: .color(OneTapeObsidianPalette.ivory.opacity(0.11)), lineWidth: 0.6)

        var ticks = Path()
        let stepX: CGFloat = 18
        var xPos = cx + stepX
        while xPos < frameRect.maxX - 8 {
            let mirror = cx - (xPos - cx)
            ticks.move(to: CGPoint(x: xPos, y: cy - 2.2)); ticks.addLine(to: CGPoint(x: xPos, y: cy + 2.2))
            ticks.move(to: CGPoint(x: mirror, y: cy - 2.2)); ticks.addLine(to: CGPoint(x: mirror, y: cy + 2.2))
            xPos += stepX
        }
        let stepY: CGFloat = 18
        var yPos = cy + stepY
        while yPos < frameRect.maxY - 18 {
            let mirror = cy - (yPos - cy)
            ticks.move(to: CGPoint(x: cx - 2.2, y: yPos)); ticks.addLine(to: CGPoint(x: cx + 2.2, y: yPos))
            ticks.move(to: CGPoint(x: cx - 2.2, y: mirror)); ticks.addLine(to: CGPoint(x: cx + 2.2, y: mirror))
            yPos += stepY
        }
        context.stroke(ticks, with: .color(OneTapeObsidianPalette.ivory.opacity(0.20)), lineWidth: 0.65)

        // Subtle breathing center optical sight circle.
        let ringR = min(frameRect.width, frameRect.height) * (0.20 + CGFloat(state.rms) * 0.07)
        context.stroke(
            Path(ellipseIn: CGRect(x: cx - ringR, y: cy - ringR, width: ringR * 2, height: ringR * 2)),
            with: .color(OneTapeObsidianPalette.ivory.opacity(0.09 + state.rms * 0.08)),
            lineWidth: 0.65
        )

        let waveRect = frameRect.insetBy(dx: 6, dy: isTall ? 38 : 24)
        let amp = waveRect.height * 0.44

        func wavePoints(from samples: [Double]) -> [CGPoint] {
            let n = samples.count
            return (0..<n).map { idx in
                let u = Double(idx) / Double(n - 1)
                let edgeFade = sin(u * .pi)
                let envelope = min(1.0, edgeFade * 3.8)
                let x = waveRect.minX + CGFloat(u) * waveRect.width
                let y = cy - CGFloat(samples[idx] * envelope) * amp
                return CGPoint(x: x, y: y)
            }
        }

        // Phosphor persistence afterglow trails.
        if state.hasSignal || state.rms > 0.01 {
            let t2 = smoothCurvePath(through: wavePoints(from: state.trail2))
            let t1 = smoothCurvePath(through: wavePoints(from: state.trail1))
            context.stroke(t2, with: .color(OneTapeObsidianPalette.ivory.opacity(0.08)),
                           style: StrokeStyle(lineWidth: 0.75, lineCap: .round))
            context.stroke(t1, with: .color(OneTapeObsidianPalette.ivory.opacity(0.20)),
                           style: StrokeStyle(lineWidth: 1.0, lineCap: .round))
        }

        // Live primary phosphor trace (serene standby hairline when paused).
        let livePoints = wavePoints(from: state.waveform)
        let liveCurve = smoothCurvePath(through: livePoints)
        let activeTrace = isLive || state.rms > 0.01
        if activeTrace {
            context.stroke(liveCurve, with: .color(OneTapeObsidianPalette.ivory.opacity(0.18)),
                           style: StrokeStyle(lineWidth: 5.0, lineCap: .round, lineJoin: .round))
            context.stroke(liveCurve, with: .color(OneTapeObsidianPalette.ivory.opacity(0.42)),
                           style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            context.stroke(liveCurve, with: .color(OneTapeObsidianPalette.ivory.opacity(0.96)),
                           style: StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round))
        } else {
            context.stroke(liveCurve, with: .color(OneTapeObsidianPalette.ivory.opacity(0.42)),
                           style: StrokeStyle(lineWidth: 0.95, lineCap: .round))
        }

        // Luminous amber peak beacon + precision measurement drop-line.
        var peakIndex = livePoints.count / 2
        var bestDist: CGFloat = 0
        for (idx, pt) in livePoints.enumerated() {
            let d = abs(pt.y - cy)
            if d > bestDist {
                bestDist = d
                peakIndex = idx
            }
        }
        let beacon = bestDist > 1.5 ? livePoints[peakIndex] : CGPoint(x: cx, y: cy)
        if bestDist > 6 {
            var drop = Path()
            drop.move(to: CGPoint(x: beacon.x, y: cy))
            drop.addLine(to: beacon)
            context.stroke(drop, with: .color(OneTapeObsidianPalette.amber.opacity(0.32)),
                           style: StrokeStyle(lineWidth: 0.7, dash: [2, 2]))
        }
        context.fill(Path(ellipseIn: CGRect(x: beacon.x - 5.2, y: beacon.y - 5.2, width: 10.4, height: 10.4)),
                     with: .color(OneTapeObsidianPalette.amber.opacity(isLive ? 0.30 : 0.14)))
        context.fill(Path(ellipseIn: CGRect(x: beacon.x - 2.0, y: beacon.y - 2.0, width: 4.0, height: 4.0)),
                     with: .color(isLive ? OneTapeObsidianPalette.amberCore : OneTapeObsidianPalette.ivory.opacity(0.42)))
    }

    // MARK: - Shared Telemetry & Geometry Helpers

    @ViewBuilder
    private func telemetryOverlay(size: CGSize, isTall: Bool) -> some View {
        let headerLabel: String = {
            switch style {
            case .meters: "VU · dB"
            case .waterfall: "SPEC · 24CH"
            case .dunes: "HORIZON · \(trackNumber)"
            case .oscilloscope: "SCOPE · CH1"
            default: ""
            }
        }()

        VStack {
            HStack(spacing: 6) {
                if style == .waterfall {
                    Text(titleText)
                        .font(.system(size: 9.5, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.84))
                        .frame(maxWidth: size.width * 0.62, alignment: .leading)
                } else {
                    Text(headerLabel)
                        .font(.custom("GeistMono-Regular", size: 7.2))
                        .tracking(0.8)
                        .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.42))
                }
                Spacer(minLength: 4)
                HStack(spacing: 4.5) {
                    Circle()
                        .fill(isLive ? OneTapeObsidianPalette.amber : OneTapeObsidianPalette.ivory.opacity(0.28))
                        .frame(width: 4.0, height: 4.0)
                        .shadow(color: isLive ? OneTapeObsidianPalette.amber.opacity(0.7) : .clear, radius: 3)
                    Text(timeText)
                        .font(.custom("GeistMono-Regular", size: 8.2))
                        .monospacedDigit()
                        .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.76))
                }
            }

            Spacer()

            if style != .waterfall {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(titleText)
                        .font(.system(size: 9.2, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.72))
                        // On VU meter in wide layout, keep clear of the centered pivot jewel.
                        .frame(maxWidth: size.width * (style == .meters && !isTall ? 0.36 : 0.62), alignment: .leading)
                    Spacer(minLength: 4)
                    Text(style == .dunes ? "SIDE \(sideCode)" : "\(trackNumber) · \(sideCode)")
                        .font(.custom("GeistMono-Regular", size: 7.2))
                        .monospacedDigit()
                        .tracking(0.5)
                        .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.40))
                }
            }
        }
        .padding(.horizontal, style == .oscilloscope ? 16 : 13)
        .padding(.vertical, style == .oscilloscope ? 14 : 10)
        .allowsHitTesting(false)
    }

    private func drawCornerTicks(context: inout GraphicsContext, rect: CGRect, length: CGFloat, color: Color) {
        var path = Path()
        // Top-left
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.minY))
        // Top-right
        path.move(to: CGPoint(x: rect.maxX - length, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + length))
        // Bottom-left
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.maxY))
        // Bottom-right
        path.move(to: CGPoint(x: rect.maxX - length, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 0.95, lineCap: .square))
    }

    private func smoothCurvePath(through points: [CGPoint]) -> Path {
        var path = Path()
        guard points.count >= 2 else { return path }
        path.move(to: points[0])
        if points.count == 2 {
            path.addLine(to: points[1])
            return path
        }
        for i in 0..<(points.count - 1) {
            let p0 = points[max(0, i - 1)]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = points[min(points.count - 1, i + 2)]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6.0, y: p1.y + (p2.y - p0.y) / 6.0)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6.0, y: p2.y - (p3.y - p1.y) / 6.0)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
        return path
    }
}
