import CoreGraphics
import UIKit

extension OneTapeDuoHardwareBaker {
    // MARK: - Upper Wide PCB (951 × 669)

    static func drawUpperBoard(in ctx: CGContext, size: CGSize, palette: BoardPalette) {
        for i in 0..<4 {
            let y = 34.0 + CGFloat(i) * 7.0
            drawTrace(in: ctx, points: [CGPoint(x: 432, y: y), CGPoint(x: 862, y: y)], width: 1.7, palette: palette)
        }
        for i in 0..<2 {
            let y = 638.0 + CGFloat(i) * 8.0
            drawTrace(in: ctx, points: [CGPoint(x: 260, y: y), CGPoint(x: 752, y: y)], width: 1.8, palette: palette)
        }
        let auxRoutes: [[CGPoint]] = [
            [CGPoint(x: 118, y: 150), CGPoint(x: 118, y: 204), CGPoint(x: 176, y: 204), CGPoint(x: 205, y: 220)],
            [CGPoint(x: 486, y: 100), CGPoint(x: 778, y: 100)],
            [CGPoint(x: 882, y: 246), CGPoint(x: 834, y: 294), CGPoint(x: 834, y: 332)],
            [CGPoint(x: 834, y: 388), CGPoint(x: 834, y: 504)],
            [CGPoint(x: 886, y: 454), CGPoint(x: 886, y: 504)],
            [CGPoint(x: 526, y: 558), CGPoint(x: 794, y: 558), CGPoint(x: 826, y: 582)],
            [CGPoint(x: 526, y: 582), CGPoint(x: 794, y: 582), CGPoint(x: 826, y: 594)],
            [CGPoint(x: 526, y: 606), CGPoint(x: 794, y: 606), CGPoint(x: 826, y: 608)],
            [CGPoint(x: 526, y: 630), CGPoint(x: 794, y: 630), CGPoint(x: 826, y: 622)],
        ]
        for route in auxRoutes {
            drawTrace(in: ctx, points: route, width: 1.7, palette: palette)
        }
        for route in upperTraceRoutes() {
            drawTrace(in: ctx, points: route.points, width: route.width, palette: palette)
        }

        let vias: [CGPoint] = [
            CGPoint(x: 205, y: 220), CGPoint(x: 205, y: 244), CGPoint(x: 205, y: 296),
            CGPoint(x: 205, y: 344), CGPoint(x: 205, y: 376), CGPoint(x: 205, y: 416),
            CGPoint(x: 205, y: 444), CGPoint(x: 205, y: 476),
            CGPoint(x: 746, y: 220), CGPoint(x: 746, y: 296), CGPoint(x: 746, y: 344),
            CGPoint(x: 746, y: 416), CGPoint(x: 196, y: 198), CGPoint(x: 754, y: 208),
            CGPoint(x: 744, y: 124), CGPoint(x: 202, y: 452), CGPoint(x: 748, y: 452),
            CGPoint(x: 264, y: 560), CGPoint(x: 738, y: 600),
        ]
        for via in vias { drawVia(in: ctx, center: via, radius: 4.0) }

        for pt in [CGPoint(x: 40, y: 38), CGPoint(x: size.width - 40, y: 38),
                   CGPoint(x: 40, y: size.height - 38), CGPoint(x: size.width - 40, y: size.height - 38)] {
            drawMountingHole(in: ctx, center: pt)
        }

        drawHeatsink(in: ctx, rect: CGRect(x: 228, y: 24, width: 204, height: 100), fins: 14, palette: palette)
        drawSilkscreenText("CASSETTE / ANALOG AUDIO", at: CGPoint(x: 452, y: 114), size: 7.5, palette: palette)
        drawSilkscreenText("HS1 / CLASS D", at: CGPoint(x: 478, y: 124), size: 7.5, palette: palette)

        let topCaps: [(CGFloat, CGFloat, CGFloat, String)] = [
            (486, 82, 29, "C101"), (550, 82, 18, "C102"), (610, 82, 22, "C103"),
            (694, 82, 29, "C104"), (778, 82, 20, "C105"),
        ]
        for (x, y, r, label) in topCaps {
            drawElectrolyticCap(in: ctx, center: CGPoint(x: x, y: y), radius: r, palette: palette)
            drawSilkscreenText(label, at: CGPoint(x: x - 9, y: y - r - 12), size: 6.5, palette: palette)
        }

        drawElectrolyticCap(in: ctx, center: CGPoint(x: 840, y: 236), radius: 22, palette: palette)
        drawSilkscreenText("C301", at: CGPoint(x: 830, y: 200), size: 6.5, palette: palette)
        drawElectrolyticCap(in: ctx, center: CGPoint(x: 896, y: 236), radius: 22, palette: palette)
        drawSilkscreenText("C302", at: CGPoint(x: 886, y: 200), size: 6.5, palette: palette)

        drawElectrolyticCap(in: ctx, center: CGPoint(x: 114, y: 612), radius: 22, palette: palette)
        drawSilkscreenText("C211", at: CGPoint(x: 104, y: 576), size: 6.5, palette: palette)
        drawElectrolyticCap(in: ctx, center: CGPoint(x: 184, y: 612), radius: 22, palette: palette)
        drawSilkscreenText("C212", at: CGPoint(x: 174, y: 576), size: 6.5, palette: palette)

        drawDIPChip(in: ctx, rect: CGRect(x: 72, y: 94, width: 76, height: 56), pinsPerSide: 6, label: "AUDIO / U101", ref: "U101", palette: palette)
        drawDIPChip(in: ctx, rect: CGRect(x: 824, y: 332, width: 84, height: 58), pinsPerSide: 7, label: "AUDIO / U301", ref: "U301", palette: palette)
        drawDIPChip(in: ctx, rect: CGRect(x: 290, y: 556, width: 96, height: 54), pinsPerSide: 8, label: "AUDIO / U201", ref: "U201", palette: palette)
        drawDIPChip(in: ctx, rect: CGRect(x: 416, y: 556, width: 78, height: 54), pinsPerSide: 6, label: "AUDIO / U202", ref: "U202", palette: palette)
        drawSilkscreenText("SERVICE / DUO OPEN", at: CGPoint(x: 372, y: 536), size: 7.2, palette: palette)

        for (idx, y) in [202.0, 304.0, 404.0].enumerated() {
            drawTO220(in: ctx, origin: CGPoint(x: 46, y: y), label: "Q10\(idx + 1)", palette: palette)
        }
        drawSilkscreenText("L", at: CGPoint(x: 148, y: 266), size: 7.2, palette: palette)
        drawSilkscreenText("R", at: CGPoint(x: 798, y: 266), size: 7.2, palette: palette)
        drawSilkscreenText("PWR", at: CGPoint(x: 64, y: 508), size: 7.2, palette: palette)

        drawResistor(in: ctx, center: CGPoint(x: 70, y: 70), ref: "R111", palette: palette)
        drawResistor(in: ctx, center: CGPoint(x: 184, y: 94), ref: "R112", palette: palette)
        drawResistor(in: ctx, center: CGPoint(x: 118, y: 380), ref: "R101", palette: palette)
        drawResistor(in: ctx, center: CGPoint(x: 118, y: 480), ref: "R102", palette: palette)
        for i in 0..<4 {
            drawResistor(in: ctx, center: CGPoint(x: 564, y: 558 + CGFloat(i) * 24), ref: "R20\(i + 1)", palette: palette)
        }
        drawResistor(in: ctx, center: CGPoint(x: 864, y: 422), ref: "R301", palette: palette)
        drawResistor(in: ctx, center: CGPoint(x: 864, y: 454), ref: "R302", palette: palette)

        for (pt, ref) in [
            (CGPoint(x: 124, y: 192), "C121"), (CGPoint(x: 124, y: 294), "C122"),
            (CGPoint(x: 74, y: 540), "C111"), (CGPoint(x: 140, y: 540), "C112"), (CGPoint(x: 214, y: 572), "C113"),
            (CGPoint(x: 830, y: 506), "C311"), (CGPoint(x: 890, y: 506), "C312"),
        ] {
            drawCeramicCap(in: ctx, center: pt, ref: ref, palette: palette)
        }

        drawFilmCap(in: ctx, rect: CGRect(x: 658, y: 558, width: 40, height: 30), ref: "C201", palette: palette)
        drawFilmCap(in: ctx, rect: CGRect(x: 658, y: 604, width: 40, height: 30), ref: "C202", palette: palette)
        drawHeaderConnector(in: ctx, rect: CGRect(x: 828, y: 552, width: 44, height: 84), ref: "J201", palette: palette)
    }

    // MARK: - Lower Upright PCB (669 × 475.5)

    static func drawLowerBoard(in ctx: CGContext, size: CGSize, palette: BoardPalette) {
        let auxRoutes: [[CGPoint]] = [
            [CGPoint(x: 72, y: 86), CGPoint(x: 604, y: 86)],
            [CGPoint(x: 112, y: 108), CGPoint(x: 376, y: 108)],
            [CGPoint(x: 608, y: 192), CGPoint(x: 608, y: 398)],
            [CGPoint(x: 456, y: 86), CGPoint(x: 520, y: 104), CGPoint(x: 584, y: 104)],
        ]
        for route in auxRoutes {
            drawTrace(in: ctx, points: route, width: 1.6, palette: palette)
        }
        for route in lowerTraceRoutes() {
            drawTrace(in: ctx, points: route.points, width: route.width, palette: palette)
        }

        for via in [CGPoint(x: 201, y: 140), CGPoint(x: 210, y: 148), CGPoint(x: 219, y: 156),
                    CGPoint(x: 486, y: 162), CGPoint(x: 495, y: 170), CGPoint(x: 504, y: 178),
                    CGPoint(x: 465, y: 436), CGPoint(x: 493, y: 436), CGPoint(x: 521, y: 436)] {
            drawVia(in: ctx, center: via, radius: 3.6)
        }
        drawSilkscreenText("+5V", at: CGPoint(x: 457, y: 444), size: 6.2, palette: palette)
        drawSilkscreenText("GND", at: CGPoint(x: 484, y: 444), size: 6.2, palette: palette)
        drawSilkscreenText("OUT", at: CGPoint(x: 513, y: 444), size: 6.2, palette: palette)

        for pt in [CGPoint(x: 20, y: 20), CGPoint(x: size.width - 20, y: 20),
                   CGPoint(x: 20, y: size.height - 20), CGPoint(x: size.width - 20, y: size.height - 20)] {
            drawMountingHole(in: ctx, center: pt, scale: 0.78)
        }

        drawDIPChip(in: ctx, rect: CGRect(x: 98, y: 46, width: 54, height: 40), pinsPerSide: 6, label: "AUDIO / U401", ref: "U401 / BUFFER", palette: palette)
        drawDIPChip(in: ctx, rect: CGRect(x: 262, y: 46, width: 54, height: 40), pinsPerSide: 6, label: "AUDIO / U402", ref: "U402 / LINE AMP", palette: palette)
        for (pt, ref) in [(CGPoint(x: 70, y: 104), "C401"), (CGPoint(x: 184, y: 68), "C402"),
                          (CGPoint(x: 234, y: 68), "C403"), (CGPoint(x: 344, y: 68), "C404")] {
            drawCeramicCap(in: ctx, center: pt, ref: ref, palette: palette, radius: 8.5)
        }
        for (idx, x) in [126.0, 204.0, 286.0, 366.0].enumerated() {
            drawResistor(in: ctx, center: CGPoint(x: x, y: 106), ref: "R40\(idx + 1)", palette: palette, scale: 0.76)
        }

        drawElectrolyticCap(in: ctx, center: CGPoint(x: 404, y: 68), radius: 14.5, palette: palette)
        drawSilkscreenText("C411", at: CGPoint(x: 396, y: 44), size: 6.0, palette: palette)
        drawElectrolyticCap(in: ctx, center: CGPoint(x: 454, y: 68), radius: 14.5, palette: palette)
        drawSilkscreenText("C412", at: CGPoint(x: 446, y: 44), size: 6.0, palette: palette)

        drawHeatsink(in: ctx, rect: CGRect(x: 502, y: 46, width: 34, height: 42), fins: 5, palette: palette)
        drawSilkscreenText("REG / +5V", at: CGPoint(x: 500, y: 28), size: 6.2, palette: palette)
        drawCrystalOscillator(in: ctx, rect: CGRect(x: 572, y: 62, width: 36, height: 22), palette: palette)

        for i in 0..<5 {
            drawResistor(in: ctx, center: CGPoint(x: 64, y: 180 + CGFloat(i) * 50), ref: "R41\(i + 1)", palette: palette, scale: 0.76)
        }
        for i in 0..<3 {
            drawCeramicCap(in: ctx, center: CGPoint(x: 606, y: 192 + CGFloat(i) * 76), ref: "C43\(i + 1)", palette: palette, radius: 8.5)
        }

        drawDIPChip(in: ctx, rect: CGRect(x: 244, y: 410, width: 62, height: 42), pinsPerSide: 6, label: "AUDIO / U403", ref: "U403", palette: palette)
        drawSilkscreenText("OUTPUT / SERVICE", at: CGPoint(x: 274, y: 463), size: 6.2, palette: palette)
        drawCeramicCap(in: ctx, center: CGPoint(x: 332, y: 436), ref: "C422", palette: palette, radius: 8.5)
        drawFilmCap(in: ctx, rect: CGRect(x: 374, y: 424, width: 30, height: 24), ref: "C421", palette: palette)
        drawHeaderConnector(in: ctx, rect: CGRect(x: 590, y: 394, width: 34, height: 60), ref: "J401", palette: palette)
    }

    // MARK: - Component Primitives

    private static func drawTrace(in ctx: CGContext, points: [CGPoint], width: CGFloat, palette: BoardPalette) {
        guard points.count >= 2 else { return }
        let path = CGMutablePath()
        path.move(to: points[0])
        for pt in points.dropFirst() { path.addLine(to: pt) }

        ctx.saveGState()
        ctx.translateBy(x: 0.8, y: 1.2)
        ctx.addPath(path)
        ctx.setStrokeColor(UIColor.black.withAlphaComponent(palette.shadowAlpha * 0.65).cgColor)
        ctx.setLineWidth(width + 0.5)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.setStrokeColor(palette.traceBase.cgColor)
        ctx.setLineWidth(width)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.strokePath()

        ctx.addPath(path)
        ctx.setStrokeColor(palette.traceHighlight.withAlphaComponent(0.38).cgColor)
        ctx.setLineWidth(max(0.6, width * 0.32))
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawVia(in ctx: CGContext, center: CGPoint, radius: CGFloat) {
        ctx.saveGState()
        ctx.setFillColor(UIColor(white: 0.72, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        let inner = radius * 0.42
        ctx.setFillColor(UIColor(white: 0.14, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x - inner, y: center.y - inner, width: inner * 2, height: inner * 2))
        ctx.restoreGState()
    }

    private static func drawMountingHole(in ctx: CGContext, center: CGPoint, scale: CGFloat = 1.0) {
        let outerR = 13.5 * scale
        let innerR = 6.2 * scale
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 1, height: 2), blur: 3, color: UIColor.black.withAlphaComponent(0.55).cgColor)
        let padRect = CGRect(x: center.x - outerR, y: center.y - outerR, width: outerR * 2, height: outerR * 2)
        ctx.addEllipse(in: padRect)
        ctx.clip()
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                 colors: [UIColor(white: 0.94, alpha: 1).cgColor,
                                          UIColor(white: 0.62, alpha: 1).cgColor,
                                          UIColor(white: 0.84, alpha: 1).cgColor] as CFArray,
                                 locations: [0, 0.55, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: padRect.minX, y: padRect.minY),
                                   end: CGPoint(x: padRect.maxX, y: padRect.maxY), options: [])
        }
        ctx.restoreGState()

        ctx.saveGState()
        ctx.setFillColor(UIColor(white: 0.08, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2))
        ctx.restoreGState()
    }

    private static func drawHeatsink(in ctx: CGContext, rect: CGRect, fins: Int, palette: BoardPalette) {
        ctx.saveGState()
        ctx.setStrokeColor(palette.silkscreen.withAlphaComponent(0.62).cgColor)
        ctx.setLineWidth(0.9)
        ctx.stroke(rect.insetBy(dx: -5, dy: -5))
        ctx.restoreGState()

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 4, height: 7), blur: 10, color: UIColor.black.withAlphaComponent(palette.shadowAlpha).cgColor)
        UIBezierPath(roundedRect: rect, cornerRadius: 3).addClip()
        palette.heatsinkBody.setFill()
        ctx.fill(rect)
        ctx.restoreGState()

        let finStep = rect.width / CGFloat(fins)
        for i in 0..<fins {
            let finX = rect.minX + CGFloat(i) * finStep + 2.5
            let finRect = CGRect(x: finX, y: rect.minY + 3, width: max(2.2, finStep - 6.5), height: rect.height - 6)
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 2, height: 1), blur: 3, color: UIColor.black.withAlphaComponent(palette.shadowAlpha * 0.75).cgColor)
            palette.heatsinkFinTop.setFill()
            ctx.fill(finRect)
            ctx.restoreGState()
        }
    }

    private static func drawElectrolyticCap(in ctx: CGContext, center: CGPoint, radius: CGFloat, palette: BoardPalette) {
        let sleeveRect = CGRect(x: center.x - radius, y: center.y - radius - 3, width: radius * 2, height: radius * 2 + 4)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 5, height: 9), blur: 11, color: UIColor.black.withAlphaComponent(palette.shadowAlpha).cgColor)
        (palette.isWhiteMonochrome ? UIColor(white: 0.80, alpha: 1) : UIColor(white: 0.14, alpha: 1)).setFill()
        ctx.fillEllipse(in: sleeveRect)
        ctx.restoreGState()

        let topR = radius * 0.87
        let topRect = CGRect(x: center.x - topR, y: center.y - topR, width: topR * 2, height: topR * 2)
        ctx.saveGState()
        ctx.addEllipse(in: topRect)
        ctx.clip()
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                 colors: [UIColor(white: 0.90, alpha: 1).cgColor,
                                          UIColor(white: 0.68, alpha: 1).cgColor,
                                          UIColor(white: 0.78, alpha: 1).cgColor] as CFArray,
                                 locations: [0, 0.55, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: topRect.minX, y: topRect.minY),
                                   end: CGPoint(x: topRect.maxX, y: topRect.maxY), options: [])
        }
        ctx.restoreGState()

        let arm = topR * 0.54
        ctx.saveGState()
        ctx.setStrokeColor(UIColor.black.withAlphaComponent(palette.isWhiteMonochrome ? 0.16 : 0.34).cgColor)
        ctx.setLineWidth(1.1)
        ctx.move(to: CGPoint(x: center.x - arm, y: center.y - arm))
        ctx.addLine(to: CGPoint(x: center.x + arm, y: center.y + arm))
        ctx.move(to: CGPoint(x: center.x + arm, y: center.y - arm))
        ctx.addLine(to: CGPoint(x: center.x - arm, y: center.y + arm))
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawDIPChip(in ctx: CGContext, rect: CGRect, pinsPerSide: Int, label: String, ref: String, palette: BoardPalette) {
        drawSilkscreenText(ref, at: CGPoint(x: rect.minX + 4, y: rect.minY - 15), size: 6.4, palette: palette)
        ctx.saveGState()
        ctx.setStrokeColor(palette.silkscreen.withAlphaComponent(0.58).cgColor)
        ctx.setLineWidth(0.85)
        ctx.stroke(rect.insetBy(dx: -4, dy: -5))
        ctx.restoreGState()

        let step = rect.width / CGFloat(pinsPerSide + 1)
        for i in 1...pinsPerSide {
            let x = rect.minX + CGFloat(i) * step
            for y in [rect.minY - 4, rect.maxY + 4] {
                ctx.setFillColor(UIColor(white: 0.76, alpha: 1).cgColor)
                ctx.fill(CGRect(x: x - 1.5, y: y < rect.midY ? y : rect.maxY - 1, width: 3.0, height: 6.0))
                ctx.fillEllipse(in: CGRect(x: x - 3.2, y: y - 3.2, width: 6.4, height: 6.4))
            }
        }

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 3, height: 5), blur: 8, color: UIColor.black.withAlphaComponent(palette.shadowAlpha).cgColor)
        let bodyPath = UIBezierPath(roundedRect: rect, cornerRadius: 2.5)
        palette.icBody.setFill()
        bodyPath.fill()
        palette.icBorder.setStroke()
        bodyPath.lineWidth = 0.8
        bodyPath.stroke()
        ctx.restoreGState()

        ctx.setFillColor(palette.silkscreen.withAlphaComponent(0.65).cgColor)
        ctx.fillEllipse(in: CGRect(x: rect.minX + 7, y: rect.minY + 9, width: 4.5, height: 4.5))
        drawSilkscreenText(label, at: CGPoint(x: rect.minX + 10, y: rect.midY - 4), size: 6.6, palette: palette)
    }

    private static func drawTO220(in ctx: CGContext, origin: CGPoint, label: String, palette: BoardPalette) {
        let tabRect = CGRect(x: origin.x, y: origin.y, width: 38, height: 15)
        let bodyRect = CGRect(x: origin.x, y: origin.y + 14, width: 38, height: 42)
        for i in 0..<3 {
            let lx = origin.x + 8 + CGFloat(i) * 11
            ctx.setFillColor(UIColor(white: 0.72, alpha: 1).cgColor)
            ctx.fill(CGRect(x: lx - 1.3, y: bodyRect.maxY, width: 2.6, height: 18))
            drawVia(in: ctx, center: CGPoint(x: lx, y: bodyRect.maxY + 18), radius: 3.2)
        }
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 3, height: 5), blur: 7, color: UIColor.black.withAlphaComponent(palette.shadowAlpha).cgColor)
        UIColor(white: 0.78, alpha: 1).setFill()
        ctx.fill(tabRect)
        UIColor(white: 0.14, alpha: 1).setFill()
        ctx.fillEllipse(in: CGRect(x: tabRect.midX - 4, y: tabRect.midY - 4, width: 8, height: 8))
        palette.icBody.setFill()
        ctx.fill(bodyRect)
        ctx.restoreGState()
        drawSilkscreenText(label, at: CGPoint(x: bodyRect.minX + 8, y: bodyRect.midY - 4), size: 6.5, palette: palette)
    }

    private static func drawResistor(in ctx: CGContext, center: CGPoint, ref: String, palette: BoardPalette, scale: CGFloat = 1.0) {
        let w: CGFloat = 34 * scale
        let h: CGFloat = 12 * scale
        let leadHalf: CGFloat = 28 * scale

        ctx.setStrokeColor(UIColor(white: 0.74, alpha: 1).cgColor)
        ctx.setLineWidth(2.0 * scale)
        ctx.move(to: CGPoint(x: center.x - leadHalf, y: center.y))
        ctx.addLine(to: CGPoint(x: center.x + leadHalf, y: center.y))
        ctx.strokePath()
        drawVia(in: ctx, center: CGPoint(x: center.x - leadHalf, y: center.y), radius: 2.8 * scale)
        drawVia(in: ctx, center: CGPoint(x: center.x + leadHalf, y: center.y), radius: 2.8 * scale)

        let bodyRect = CGRect(x: center.x - w * 0.5, y: center.y - h * 0.5, width: w, height: h)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 2, height: 3), blur: 4, color: UIColor.black.withAlphaComponent(palette.shadowAlpha * 0.85).cgColor)
        let path = UIBezierPath(roundedRect: bodyRect, cornerRadius: h * 0.42)
        palette.resistorBody.setFill()
        path.fill()
        ctx.restoreGState()

        let bands: [UIColor] = palette.isWhiteMonochrome
            ? [UIColor(white: 0.56, alpha: 1), UIColor(white: 0.46, alpha: 1), UIColor(white: 0.62, alpha: 1), UIColor(white: 0.50, alpha: 1)]
            : [UIColor(red: 0.44, green: 0.22, blue: 0.10, alpha: 1),
               UIColor(red: 0.10, green: 0.10, blue: 0.10, alpha: 1),
               UIColor(red: 0.76, green: 0.16, blue: 0.12, alpha: 1),
               UIColor(red: 0.78, green: 0.60, blue: 0.24, alpha: 1)]
        for (i, band) in bands.enumerated() {
            let bx = bodyRect.minX + w * (0.18 + CGFloat(i) * 0.20)
            band.setFill()
            ctx.fill(CGRect(x: bx, y: bodyRect.minY + 0.5, width: 2.6 * scale, height: h - 1.0))
        }
        drawSilkscreenText(ref, at: CGPoint(x: center.x - leadHalf - 22 * scale, y: center.y - 4), size: 5.8, palette: palette)
    }

    private static func drawCeramicCap(in ctx: CGContext, center: CGPoint, ref: String, palette: BoardPalette, radius: CGFloat = 11.5) {
        drawSilkscreenText(ref, at: CGPoint(x: center.x - 8, y: center.y - radius - 11), size: 6.0, palette: palette)
        for dx in [-4.5, 4.5] {
            drawVia(in: ctx, center: CGPoint(x: center.x + dx, y: center.y + radius + 2), radius: 2.4)
        }
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 2, height: 4), blur: 6, color: UIColor.black.withAlphaComponent(palette.shadowAlpha).cgColor)
        palette.ceramicCap.setFill()
        ctx.fillEllipse(in: rect)
        UIColor.white.withAlphaComponent(0.26).setFill()
        ctx.fillEllipse(in: CGRect(x: center.x - radius * 0.55, y: center.y - radius * 0.55, width: radius * 0.75, height: radius * 0.55))
        ctx.restoreGState()
    }

    private static func drawFilmCap(in ctx: CGContext, rect: CGRect, ref: String, palette: BoardPalette) {
        drawSilkscreenText(ref, at: CGPoint(x: rect.minX + 8, y: rect.minY - 12), size: 6.0, palette: palette)
        ctx.saveGState()
        ctx.setStrokeColor(palette.silkscreen.withAlphaComponent(0.55).cgColor)
        ctx.setLineWidth(0.8)
        ctx.stroke(rect.insetBy(dx: -4, dy: -4))
        ctx.restoreGState()

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 3, height: 5), blur: 7, color: UIColor.black.withAlphaComponent(palette.shadowAlpha).cgColor)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 5)
        palette.filmCap.setFill()
        path.fill()
        ctx.restoreGState()
        drawSilkscreenText("220n", at: CGPoint(x: rect.minX + 8, y: rect.midY - 3.5), size: 6.2, palette: palette)
    }

    private static func drawHeaderConnector(in ctx: CGContext, rect: CGRect, ref: String, palette: BoardPalette) {
        drawSilkscreenText(ref, at: CGPoint(x: rect.midX - 8, y: rect.minY - 12), size: 6.4, palette: palette)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 3, height: 5), blur: 8, color: UIColor.black.withAlphaComponent(palette.shadowAlpha).cgColor)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 2.5)
        palette.headerPlastic.setFill()
        path.fill()
        ctx.restoreGState()

        let slotStep = rect.height / 5.0
        for i in 0..<5 {
            let sy = rect.minY + CGFloat(i) * slotStep + slotStep * 0.28
            let slot = CGRect(x: rect.minX + rect.width * 0.26, y: sy, width: rect.width * 0.52, height: slotStep * 0.44)
            UIColor(white: 0.14, alpha: 1).setFill()
            ctx.fill(slot)
            drawVia(in: ctx, center: CGPoint(x: rect.minX - 5, y: slot.midY), radius: 2.8)
        }
    }

    private static func drawCrystalOscillator(in ctx: CGContext, rect: CGRect, palette: BoardPalette) {
        ctx.saveGState()
        ctx.setStrokeColor(palette.silkscreen.withAlphaComponent(0.55).cgColor)
        ctx.setLineWidth(0.8)
        ctx.stroke(rect.insetBy(dx: -4, dy: -4))
        ctx.setShadow(offset: CGSize(width: 2, height: 4), blur: 6, color: UIColor.black.withAlphaComponent(palette.shadowAlpha).cgColor)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 5)
        UIColor(white: 0.78, alpha: 1).setFill()
        path.fill()
        ctx.restoreGState()
        drawSilkscreenText("12M / X401", at: CGPoint(x: rect.minX + 3, y: rect.midY - 3), size: 5.4, palette: palette)
    }

    private static func drawSilkscreenText(_ text: String, at point: CGPoint, size: CGFloat, palette: BoardPalette) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: size, weight: .semibold),
            .foregroundColor: palette.silkscreen.withAlphaComponent(0.78),
        ]
        (text as NSString).draw(at: point, withAttributes: attrs)
    }
}
