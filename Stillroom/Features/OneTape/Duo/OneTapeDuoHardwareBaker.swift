import CoreGraphics
import SwiftUI
import UIKit

/// Offscreen CoreGraphics hardware texture baker for the unfolded iPhone Duo deck.
/// Bakes high-resolution, 3D-shaded FR-4 audio PCBs (upper wide 951×669 and lower
/// upright 669×475.5), the recessed pebbled-matte cassette deck housing with metal
/// spindles and head block, the 3-wire cable harness, and the metallic fold hinge.
/// Results are cached in memory so live playback runs at a steady 60 FPS.
enum OneTapeDuoHardwareBaker {
    struct TraceSegment {
        let points: [CGPoint]
        let width: CGFloat
    }

    struct BoardPalette {
        let isWhiteMonochrome: Bool
        let boardLight: UIColor
        let boardDark: UIColor
        let traceBase: UIColor
        let traceHighlight: UIColor
        let silkscreen: UIColor
        let icBody: UIColor
        let icBorder: UIColor
        let heatsinkBody: UIColor
        let heatsinkFinTop: UIColor
        let resistorBody: UIColor
        let ceramicCap: UIColor
        let filmCap: UIColor
        let headerPlastic: UIColor
        let shadowAlpha: CGFloat
    }

    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 24
        return c
    }()

    static let upperBoardSize = CGSize(width: 951, height: 669)
    static let lowerBoardSize = CGSize(width: 669, height: 475.5)
    static let deckLogicalSize = CGSize(width: 607.5, height: 369)

    // MARK: - Public Cached Texture Accessors

    static func boardImage(color: OneTapeDuoBoardColor, lower: Bool) -> UIImage {
        let key = "duo.pcb.\(color.rawValue).\(lower ? "lower" : "upper").v1" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let size = lower ? lowerBoardSize : upperBoardSize
        let image = renderImage(logicalSize: size, scale: 2.0) { ctx in
            let palette = palette(for: color)
            drawBoardSubstrate(in: ctx, size: size, palette: palette)
            if lower {
                drawLowerBoard(in: ctx, size: size, palette: palette)
            } else {
                drawUpperBoard(in: ctx, size: size, palette: palette)
            }
        }
        cache.setObject(image, forKey: key)
        return image
    }

    static func deckHousingImage(withSidePlug: Bool) -> UIImage {
        let key = "duo.deck.\(withSidePlug ? "wide" : "upright").v1" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let canvas = CGSize(width: deckLogicalSize.width + (withSidePlug ? 42 : 0),
                            height: deckLogicalSize.height)
        let image = renderImage(logicalSize: canvas, scale: 2.0) { ctx in
            let deckOriginX: CGFloat = withSidePlug ? 42 : 0
            if withSidePlug {
                drawSidePowerPlug(in: ctx, deckOriginX: deckOriginX, deckHeight: deckLogicalSize.height)
            }
            drawRecessedDeck(in: ctx, rect: CGRect(origin: CGPoint(x: deckOriginX, y: 0), size: deckLogicalSize))
        }
        cache.setObject(image, forKey: key)
        return image
    }

    static func cablesImage(upright: Bool) -> UIImage {
        let key = "duo.cables.\(upright ? "upright" : "wide").v1" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let size = CGSize(width: 140, height: upright ? 220 : 280)
        let image = renderImage(logicalSize: size, scale: 2.0) { ctx in
            drawThreeWireHarness(in: ctx, size: size)
        }
        cache.setObject(image, forKey: key)
        return image
    }

    static func hingeBarImage() -> UIImage {
        let key = "duo.hinge.bar.v1" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let size = CGSize(width: 669, height: 36)
        let image = renderImage(logicalSize: size, scale: 2.0) { ctx in
            drawHingeStrip(in: ctx, size: size)
        }
        cache.setObject(image, forKey: key)
        return image
    }

    /// Trace geometry shared with the live current-pulse overlay so glowing pulses
    /// travel strictly along the actual baked copper traces.
    static func upperTraceRoutes() -> [TraceSegment] {
        [
            TraceSegment(points: [CGPoint(x: 65, y: 274), CGPoint(x: 174, y: 274), CGPoint(x: 205, y: 244), CGPoint(x: 205, y: 220), CGPoint(x: 746, y: 220)], width: 2.1),
            TraceSegment(points: [CGPoint(x: 65, y: 374), CGPoint(x: 174, y: 374), CGPoint(x: 205, y: 344), CGPoint(x: 746, y: 344), CGPoint(x: 786, y: 344)], width: 2.0),
            TraceSegment(points: [CGPoint(x: 65, y: 474), CGPoint(x: 174, y: 474), CGPoint(x: 205, y: 444), CGPoint(x: 560, y: 444), CGPoint(x: 760, y: 246), CGPoint(x: 840, y: 246)], width: 2.0),
            TraceSegment(points: [CGPoint(x: 486, y: 108), CGPoint(x: 486, y: 186), CGPoint(x: 382, y: 280), CGPoint(x: 176, y: 280)], width: 2.2),
            TraceSegment(points: [CGPoint(x: 612, y: 104), CGPoint(x: 612, y: 220), CGPoint(x: 446, y: 376), CGPoint(x: 205, y: 376)], width: 2.2),
            TraceSegment(points: [CGPoint(x: 778, y: 104), CGPoint(x: 778, y: 266), CGPoint(x: 560, y: 476), CGPoint(x: 205, y: 476)], width: 2.2),
            TraceSegment(points: [CGPoint(x: 205, y: 296), CGPoint(x: 746, y: 296), CGPoint(x: 776, y: 332), CGPoint(x: 830, y: 332)], width: 1.8),
            TraceSegment(points: [CGPoint(x: 205, y: 416), CGPoint(x: 746, y: 416), CGPoint(x: 776, y: 454), CGPoint(x: 830, y: 454)], width: 1.8),
            TraceSegment(points: [CGPoint(x: 120, y: 616), CGPoint(x: 376, y: 616), CGPoint(x: 492, y: 616), CGPoint(x: 526, y: 584), CGPoint(x: 822, y: 584)], width: 2.0),
        ]
    }

    static func lowerTraceRoutes() -> [TraceSegment] {
        [
            TraceSegment(points: [CGPoint(x: 183, y: 0), CGPoint(x: 183, y: 46), CGPoint(x: 201, y: 64), CGPoint(x: 201, y: 368), CGPoint(x: 244, y: 408)], width: 1.9),
            TraceSegment(points: [CGPoint(x: 192, y: 0), CGPoint(x: 192, y: 49), CGPoint(x: 210, y: 67), CGPoint(x: 210, y: 378), CGPoint(x: 252, y: 416)], width: 1.9),
            TraceSegment(points: [CGPoint(x: 201, y: 0), CGPoint(x: 201, y: 52), CGPoint(x: 219, y: 70), CGPoint(x: 219, y: 386), CGPoint(x: 262, y: 422)], width: 1.9),
            TraceSegment(points: [CGPoint(x: 468, y: 0), CGPoint(x: 468, y: 46), CGPoint(x: 486, y: 64), CGPoint(x: 486, y: 162)], width: 1.9),
            TraceSegment(points: [CGPoint(x: 477, y: 0), CGPoint(x: 477, y: 50), CGPoint(x: 495, y: 68), CGPoint(x: 495, y: 170)], width: 1.9),
            TraceSegment(points: [CGPoint(x: 486, y: 0), CGPoint(x: 486, y: 54), CGPoint(x: 504, y: 72), CGPoint(x: 504, y: 178)], width: 1.9),
            TraceSegment(points: [CGPoint(x: 88, y: 180), CGPoint(x: 88, y: 200), CGPoint(x: 68, y: 222), CGPoint(x: 88, y: 230), CGPoint(x: 88, y: 250), CGPoint(x: 68, y: 274), CGPoint(x: 88, y: 282), CGPoint(x: 88, y: 380), CGPoint(x: 108, y: 406), CGPoint(x: 244, y: 406)], width: 1.7),
            TraceSegment(points: [CGPoint(x: 312, y: 448), CGPoint(x: 562, y: 448), CGPoint(x: 588, y: 426)], width: 1.9),
        ]
    }

    // MARK: - Recessed Matte-Black Cassette Deck

    private static func drawRecessedDeck(in ctx: CGContext, rect: CGRect) {
        let outerPath = UIBezierPath(roundedRect: rect, cornerRadius: 22)

        ctx.saveGState()
        outerPath.addClip()
        let baseColors = [
            UIColor(red: 0.175, green: 0.178, blue: 0.176, alpha: 1).cgColor,
            UIColor(red: 0.132, green: 0.135, blue: 0.133, alpha: 1).cgColor,
            UIColor(red: 0.105, green: 0.108, blue: 0.106, alpha: 1).cgColor,
        ]
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: baseColors as CFArray, locations: [0, 0.55, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: rect.minX, y: rect.minY),
                                   end: CGPoint(x: rect.maxX, y: rect.maxY), options: [])
        }
        drawSurfaceGrain(in: ctx, rect: rect, count: 4200, alpha: 0.042)
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(outerPath.cgPath)
        ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.09).cgColor)
        ctx.setLineWidth(1.2)
        ctx.strokePath()
        ctx.restoreGState()

        let cavityRect = rect.insetBy(dx: 24, dy: 16)
        let cavityPath = UIBezierPath(roundedRect: cavityRect, cornerRadius: 15)

        ctx.saveGState()
        cavityPath.addClip()
        let wellColors = [
            UIColor(red: 0.065, green: 0.068, blue: 0.066, alpha: 1).cgColor,
            UIColor(red: 0.128, green: 0.131, blue: 0.129, alpha: 1).cgColor,
            UIColor(red: 0.155, green: 0.158, blue: 0.156, alpha: 1).cgColor,
        ]
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: wellColors as CFArray, locations: [0, 0.35, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: cavityRect.minX, y: cavityRect.minY),
                                   end: CGPoint(x: cavityRect.maxX, y: cavityRect.maxY), options: [])
        }
        drawSurfaceGrain(in: ctx, rect: cavityRect, count: 3200, alpha: 0.036)

        if let topShadow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                      colors: [UIColor.black.withAlphaComponent(0.86).cgColor,
                                               UIColor.black.withAlphaComponent(0.32).cgColor,
                                               UIColor.clear.cgColor] as CFArray,
                                      locations: [0, 0.45, 1]) {
            ctx.drawLinearGradient(topShadow,
                                   start: CGPoint(x: cavityRect.midX, y: cavityRect.minY),
                                   end: CGPoint(x: cavityRect.midX, y: cavityRect.minY + 38), options: [])
            ctx.drawLinearGradient(topShadow,
                                   start: CGPoint(x: cavityRect.minX, y: cavityRect.midY),
                                   end: CGPoint(x: cavityRect.minX + 32, y: cavityRect.midY), options: [])
        }

        let spindleY = cavityRect.minY + cavityRect.height * 0.46
        drawDeckSpindle(in: ctx, center: CGPoint(x: cavityRect.minX + cavityRect.width * 0.31, y: spindleY), radius: 13.5)
        drawDeckSpindle(in: ctx, center: CGPoint(x: cavityRect.minX + cavityRect.width * 0.69, y: spindleY), radius: 13.5)

        let pinY = cavityRect.maxY - 26
        let outerPinY = cavityRect.maxY - 12
        let centerX = cavityRect.midX
        drawDeckPin(in: ctx, center: CGPoint(x: centerX - 126, y: outerPinY), radius: 5.5)
        drawDeckPin(in: ctx, center: CGPoint(x: centerX - 112, y: pinY), radius: 7.0)
        drawDeckPin(in: ctx, center: CGPoint(x: centerX - 64, y: pinY - 6), radius: 5.8)
        drawDeckPin(in: ctx, center: CGPoint(x: centerX + 64, y: pinY - 6), radius: 5.8)
        drawDeckPin(in: ctx, center: CGPoint(x: centerX + 112, y: pinY), radius: 7.0)
        drawDeckPin(in: ctx, center: CGPoint(x: centerX + 126, y: outerPinY), radius: 5.5)

        let headRect = CGRect(x: centerX - 28, y: cavityRect.maxY - 15, width: 56, height: 7.5)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 2, height: 3), blur: 5, color: UIColor.black.withAlphaComponent(0.75).cgColor)
        let headPath = UIBezierPath(roundedRect: headRect, cornerRadius: 1.5)
        UIColor(white: 0.24, alpha: 1).setFill()
        headPath.fill()
        UIColor.white.withAlphaComponent(0.18).setStroke()
        headPath.lineWidth = 0.7
        headPath.stroke()
        ctx.restoreGState()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(cavityPath.cgPath)
        ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.7).cgColor)
        ctx.setLineWidth(1.4)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawSidePowerPlug(in ctx: CGContext, deckOriginX: CGFloat, deckHeight: CGFloat) {
        let plugY = deckHeight * 0.80
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 5), blur: 8, color: UIColor.black.withAlphaComponent(0.55).cgColor)
        let cordRect = CGRect(x: 0, y: plugY - 11, width: 24, height: 22)
        let bootRect = CGRect(x: 18, y: plugY - 15, width: deckOriginX - 16, height: 30)
        let gradColors = [
            UIColor(white: 0.24, alpha: 1).cgColor,
            UIColor(white: 0.12, alpha: 1).cgColor,
            UIColor(white: 0.05, alpha: 1).cgColor,
        ]
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: gradColors as CFArray, locations: [0, 0.45, 1]) {
            ctx.saveGState()
            UIBezierPath(roundedRect: cordRect, cornerRadius: 6).addClip()
            ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: cordRect.minY), end: CGPoint(x: 0, y: cordRect.maxY), options: [])
            ctx.restoreGState()
            ctx.saveGState()
            UIBezierPath(roundedRect: bootRect, cornerRadius: 4).addClip()
            ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: bootRect.minY), end: CGPoint(x: 0, y: bootRect.maxY), options: [])
            ctx.restoreGState()
        }
        ctx.restoreGState()
    }

    private static func drawThreeWireHarness(in ctx: CGContext, size: CGSize) {
        let centerX = size.width * 0.5
        let clampY: CGFloat = 34
        let wires: [(CGFloat, UIColor, UIColor)] = [
            (-11, UIColor(red: 0.62, green: 0.14, blue: 0.09, alpha: 1), UIColor(red: 0.86, green: 0.28, blue: 0.20, alpha: 1)),
            (0,   UIColor(red: 0.11, green: 0.11, blue: 0.11, alpha: 1), UIColor(red: 0.28, green: 0.28, blue: 0.28, alpha: 1)),
            (11,  UIColor(red: 0.56, green: 0.55, blue: 0.52, alpha: 1), UIColor(red: 0.78, green: 0.77, blue: 0.74, alpha: 1)),
        ]
        for (dx, base, spec) in wires {
            let path = UIBezierPath()
            path.move(to: CGPoint(x: centerX + dx - 10, y: 0))
            path.addCurve(to: CGPoint(x: centerX + dx, y: clampY),
                          controlPoint1: CGPoint(x: centerX + dx - 8, y: clampY * 0.48),
                          controlPoint2: CGPoint(x: centerX + dx - 1, y: clampY * 0.65))
            path.addLine(to: CGPoint(x: centerX + dx + 4, y: size.height))

            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 4, height: 3), blur: 6, color: UIColor.black.withAlphaComponent(0.55).cgColor)
            ctx.addPath(path.cgPath)
            ctx.setStrokeColor(base.cgColor)
            ctx.setLineWidth(6.2)
            ctx.setLineCap(.round)
            ctx.strokePath()
            ctx.restoreGState()

            ctx.saveGState()
            ctx.translateBy(x: -1.2, y: 0)
            ctx.addPath(path.cgPath)
            ctx.setStrokeColor(spec.withAlphaComponent(0.75).cgColor)
            ctx.setLineWidth(1.6)
            ctx.strokePath()
            ctx.restoreGState()
        }

        let clampRect = CGRect(x: centerX - 21, y: clampY - 9, width: 42, height: 18)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 3, height: 5), blur: 7, color: UIColor.black.withAlphaComponent(0.65).cgColor)
        let clampPath = UIBezierPath(roundedRect: clampRect, cornerRadius: 4.5)
        UIColor(red: 0.08, green: 0.085, blue: 0.085, alpha: 1).setFill()
        clampPath.fill()
        UIColor.white.withAlphaComponent(0.14).setStroke()
        clampPath.lineWidth = 0.8
        clampPath.stroke()
        ctx.restoreGState()
    }

    private static func drawHingeStrip(in ctx: CGContext, size: CGSize) {
        let colors = [
            UIColor.clear.cgColor,
            UIColor.black.withAlphaComponent(0.32).cgColor,
            UIColor(white: 0.34, alpha: 0.86).cgColor,
            UIColor(white: 0.16, alpha: 0.94).cgColor,
            UIColor(white: 0.04, alpha: 0.96).cgColor,
            UIColor.black.withAlphaComponent(0.45).cgColor,
            UIColor.clear.cgColor,
        ]
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                 colors: colors as CFArray,
                                 locations: [0.0, 0.18, 0.34, 0.52, 0.72, 0.88, 1.0]) {
            ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        }
    }

    private static func drawDeckSpindle(in ctx: CGContext, center: CGPoint, radius: CGFloat) {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 5, height: 9), blur: 10, color: UIColor.black.withAlphaComponent(0.75).cgColor)
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        UIColor(white: 0.24, alpha: 1).setFill()
        ctx.fillEllipse(in: rect)
        ctx.restoreGState()

        let capRect = rect.insetBy(dx: 2.2, dy: 2.2)
        ctx.saveGState()
        ctx.addEllipse(in: capRect)
        ctx.clip()
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                 colors: [UIColor(white: 0.48, alpha: 1).cgColor,
                                          UIColor(white: 0.22, alpha: 1).cgColor] as CFArray,
                                 locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: capRect.minX, y: capRect.minY),
                                   end: CGPoint(x: capRect.maxX, y: capRect.maxY), options: [])
        }
        ctx.restoreGState()
    }

    private static func drawDeckPin(in ctx: CGContext, center: CGPoint, radius: CGFloat) {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 2, height: 4), blur: 5, color: UIColor.black.withAlphaComponent(0.7).cgColor)
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        UIColor(white: 0.28, alpha: 1).setFill()
        ctx.fillEllipse(in: rect)
        UIColor(white: 0.10, alpha: 1).setFill()
        ctx.fillEllipse(in: rect.insetBy(dx: radius * 0.36, dy: radius * 0.36))
        ctx.restoreGState()
    }

    static func drawBoardSubstrate(in ctx: CGContext, size: CGSize, palette: BoardPalette) {
        let rect = CGRect(origin: .zero, size: size)
        if let grad = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [palette.boardLight.cgColor, palette.boardDark.cgColor] as CFArray,
            locations: [0, 1]
        ) {
            ctx.drawRadialGradient(
                grad,
                startCenter: CGPoint(x: size.width * 0.44, y: size.height * 0.36),
                startRadius: 20,
                endCenter: CGPoint(x: size.width * 0.5, y: size.height * 0.5),
                endRadius: max(size.width, size.height) * 0.78,
                options: [.drawsAfterEndLocation]
            )
        }
        drawSurfaceGrain(in: ctx, rect: rect, count: 4800, alpha: palette.isWhiteMonochrome ? 0.024 : 0.032)
    }

    static func drawSurfaceGrain(in ctx: CGContext, rect: CGRect, count: Int, alpha: CGFloat) {
        var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
        func nextUnit() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((seed >> 33) & 0xFFFF) / 65535.0
        }
        ctx.saveGState()
        for i in 0..<count {
            let x = rect.minX + nextUnit() * rect.width
            let y = rect.minY + nextUnit() * rect.height
            let bright = (i & 1) == 0
            ctx.setFillColor((bright ? UIColor.white : UIColor.black).withAlphaComponent(alpha).cgColor)
            ctx.fill(CGRect(x: x, y: y, width: 1.2, height: 1.2))
        }
        ctx.restoreGState()
    }

    private static func renderImage(logicalSize: CGSize, scale: CGFloat, draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: logicalSize, format: format).image { rendererContext in
            draw(rendererContext.cgContext)
        }
    }

    static func palette(for color: OneTapeDuoBoardColor) -> BoardPalette {
        switch color {
        case .original:
            return BoardPalette(
                isWhiteMonochrome: false,
                boardLight: UIColor(red: 0.165, green: 0.172, blue: 0.164, alpha: 1),
                boardDark: UIColor(red: 0.105, green: 0.110, blue: 0.104, alpha: 1),
                traceBase: UIColor(red: 0.72, green: 0.48, blue: 0.24, alpha: 1),
                traceHighlight: UIColor(red: 0.94, green: 0.74, blue: 0.46, alpha: 1),
                silkscreen: UIColor(white: 0.88, alpha: 1),
                icBody: UIColor(white: 0.17, alpha: 1), icBorder: UIColor(white: 0.30, alpha: 1),
                heatsinkBody: UIColor(white: 0.10, alpha: 1), heatsinkFinTop: UIColor(white: 0.22, alpha: 1),
                resistorBody: UIColor(red: 0.80, green: 0.75, blue: 0.66, alpha: 1),
                ceramicCap: UIColor(red: 0.76, green: 0.50, blue: 0.22, alpha: 1),
                filmCap: UIColor(red: 0.78, green: 0.52, blue: 0.26, alpha: 1),
                headerPlastic: UIColor(red: 0.84, green: 0.83, blue: 0.80, alpha: 1),
                shadowAlpha: 0.62
            )
        case .green:
            return BoardPalette(
                isWhiteMonochrome: false,
                boardLight: UIColor(red: 0.088, green: 0.300, blue: 0.176, alpha: 1),
                boardDark: UIColor(red: 0.052, green: 0.205, blue: 0.118, alpha: 1),
                traceBase: UIColor(red: 0.74, green: 0.50, blue: 0.25, alpha: 1),
                traceHighlight: UIColor(red: 0.95, green: 0.76, blue: 0.46, alpha: 1),
                silkscreen: UIColor(white: 0.92, alpha: 1),
                icBody: UIColor(white: 0.17, alpha: 1), icBorder: UIColor(white: 0.30, alpha: 1),
                heatsinkBody: UIColor(white: 0.10, alpha: 1), heatsinkFinTop: UIColor(white: 0.23, alpha: 1),
                resistorBody: UIColor(red: 0.82, green: 0.76, blue: 0.67, alpha: 1),
                ceramicCap: UIColor(red: 0.78, green: 0.52, blue: 0.22, alpha: 1),
                filmCap: UIColor(red: 0.80, green: 0.53, blue: 0.26, alpha: 1),
                headerPlastic: UIColor(red: 0.86, green: 0.85, blue: 0.82, alpha: 1),
                shadowAlpha: 0.60
            )
        case .navy:
            return BoardPalette(
                isWhiteMonochrome: false,
                boardLight: UIColor(red: 0.115, green: 0.190, blue: 0.315, alpha: 1),
                boardDark: UIColor(red: 0.072, green: 0.125, blue: 0.220, alpha: 1),
                traceBase: UIColor(red: 0.74, green: 0.50, blue: 0.25, alpha: 1),
                traceHighlight: UIColor(red: 0.94, green: 0.75, blue: 0.48, alpha: 1),
                silkscreen: UIColor(white: 0.92, alpha: 1),
                icBody: UIColor(white: 0.17, alpha: 1), icBorder: UIColor(white: 0.30, alpha: 1),
                heatsinkBody: UIColor(white: 0.10, alpha: 1), heatsinkFinTop: UIColor(white: 0.22, alpha: 1),
                resistorBody: UIColor(red: 0.82, green: 0.76, blue: 0.67, alpha: 1),
                ceramicCap: UIColor(red: 0.78, green: 0.52, blue: 0.22, alpha: 1),
                filmCap: UIColor(red: 0.80, green: 0.53, blue: 0.26, alpha: 1),
                headerPlastic: UIColor(red: 0.86, green: 0.85, blue: 0.82, alpha: 1),
                shadowAlpha: 0.60
            )
        case .cognac:
            return BoardPalette(
                isWhiteMonochrome: false,
                boardLight: UIColor(red: 0.445, green: 0.265, blue: 0.145, alpha: 1),
                boardDark: UIColor(red: 0.310, green: 0.175, blue: 0.090, alpha: 1),
                traceBase: UIColor(red: 0.78, green: 0.57, blue: 0.32, alpha: 1),
                traceHighlight: UIColor(red: 0.96, green: 0.82, blue: 0.56, alpha: 1),
                silkscreen: UIColor(red: 0.96, green: 0.92, blue: 0.86, alpha: 1),
                icBody: UIColor(white: 0.17, alpha: 1), icBorder: UIColor(white: 0.30, alpha: 1),
                heatsinkBody: UIColor(white: 0.11, alpha: 1), heatsinkFinTop: UIColor(white: 0.23, alpha: 1),
                resistorBody: UIColor(red: 0.82, green: 0.76, blue: 0.67, alpha: 1),
                ceramicCap: UIColor(red: 0.80, green: 0.54, blue: 0.24, alpha: 1),
                filmCap: UIColor(red: 0.82, green: 0.56, blue: 0.28, alpha: 1),
                headerPlastic: UIColor(red: 0.86, green: 0.85, blue: 0.82, alpha: 1),
                shadowAlpha: 0.56
            )
        case .dove:
            return BoardPalette(
                isWhiteMonochrome: false,
                boardLight: UIColor(red: 0.785, green: 0.765, blue: 0.735, alpha: 1),
                boardDark: UIColor(red: 0.665, green: 0.642, blue: 0.608, alpha: 1),
                traceBase: UIColor(red: 0.56, green: 0.37, blue: 0.19, alpha: 1),
                traceHighlight: UIColor(red: 0.78, green: 0.58, blue: 0.34, alpha: 1),
                silkscreen: UIColor(white: 0.24, alpha: 1),
                icBody: UIColor(white: 0.22, alpha: 1), icBorder: UIColor(white: 0.36, alpha: 1),
                heatsinkBody: UIColor(white: 0.16, alpha: 1), heatsinkFinTop: UIColor(white: 0.29, alpha: 1),
                resistorBody: UIColor(red: 0.80, green: 0.75, blue: 0.67, alpha: 1),
                ceramicCap: UIColor(red: 0.76, green: 0.51, blue: 0.22, alpha: 1),
                filmCap: UIColor(red: 0.78, green: 0.53, blue: 0.25, alpha: 1),
                headerPlastic: UIColor(red: 0.86, green: 0.85, blue: 0.83, alpha: 1),
                shadowAlpha: 0.42
            )
        case .white:
            return BoardPalette(
                isWhiteMonochrome: true,
                boardLight: UIColor(red: 0.895, green: 0.900, blue: 0.892, alpha: 1),
                boardDark: UIColor(red: 0.805, green: 0.812, blue: 0.802, alpha: 1),
                traceBase: UIColor(white: 0.46, alpha: 1),
                traceHighlight: UIColor(white: 0.72, alpha: 1),
                silkscreen: UIColor(white: 0.38, alpha: 1),
                icBody: UIColor(white: 0.88, alpha: 1), icBorder: UIColor(white: 0.72, alpha: 1),
                heatsinkBody: UIColor(white: 0.78, alpha: 1), heatsinkFinTop: UIColor(white: 0.90, alpha: 1),
                resistorBody: UIColor(white: 0.87, alpha: 1),
                ceramicCap: UIColor(white: 0.85, alpha: 1),
                filmCap: UIColor(white: 0.87, alpha: 1),
                headerPlastic: UIColor(white: 0.91, alpha: 1),
                shadowAlpha: 0.26
            )
        }
    }
}
