import SwiftUI

/// Physical horizontal Norelco polystyrene cassette jewel case (`329 : 211.7`).
/// Preserves the album artwork's full 1:1 square composition on the left while
/// pairing it with a color-matched J-card fold panel and clear acrylic optics.
struct OneTapeCaseArtwork: View {
    let collection: MusicCollection
    let artwork: UIImage?
    var showsFront = true
    var layout: OneTapeLibraryLayout = .shelf
    var compact = false
    var isCurrent = false
    var isPlaying = false
    var activeProgress: Double? = nil
    /// Shifts the subtle diagonal acrylic glass reflection as a crate case tilts.
    var sheenShift: CGFloat = 0
    /// Optional pre-resolved palette to avoid repeated lookup inside crate frames.
    var precomputedPalette: OneTapeCasePalette? = nil

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / 329.0
            let radius = max(2.2, 4.5 * scale)
            ZStack(alignment: .topLeading) {
                // Thick translucent album-tinted polystyrene rear tray shell
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [palette.caseSide.opacity(0.90), palette.caseShellTint, palette.caseSideDeep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                if showsFront {
                    landscapeFront(scale: scale)
                } else {
                    OneTapeCaseBack().padding(9 * scale)
                }
                plasticShellOverlay(scale: scale, radius: radius)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
        .aspectRatio(OneTapeCaseGeometry.landscapeAspectRatio, contentMode: .fit)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var palette: OneTapeCasePalette {
        precomputedPalette ?? OneTapeCasePalette.cached(for: artwork)
    }

    private var tapeFormatBadge: String {
        let minutes = collection.duration / 60.0
        if minutes <= 0 { return "C60" }
        if minutes <= 46 { return "C46" }
        if minutes <= 62 { return "C60" }
        if minutes <= 92 { return "C90" }
        return "C120"
    }

    private func landscapeFront(scale: CGFloat) -> some View {
        let innerHeight = 195.7 * scale
        let coverSide = innerHeight
        let jCardWidth = 109.3 * scale

        return HStack(spacing: 0) {
            ZStack {
                if let artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                } else {
                    palette.paper.opacity(0.92)
                    OneTapeCassetteIcon()
                        .foregroundStyle(palette.ink.opacity(0.32))
                        .frame(width: 78 * scale, height: 62 * scale)
                }
            }
            .frame(width: coverSide, height: innerHeight)
            .clipped()

            jCardPanel(scale: scale, width: jCardWidth, height: innerHeight)
        }
        .clipShape(RoundedRectangle(cornerRadius: max(1.0, 2.0 * scale), style: .continuous))
        // Subtle inner paper cavity shadow so the J-card sits physically recessed beneath the clear lid
        .overlay {
            RoundedRectangle(cornerRadius: max(1.0, 2.0 * scale), style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.black.opacity(0.42), .clear, .white.opacity(0.14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(0.8, 1.4 * scale)
                )
        }
        .overlay(alignment: .leading) {
            // Physical J-card vertical fold score between square art and paper spine flap.
            HStack(spacing: 0) {
                Color.clear.frame(width: coverSide - 0.5 * scale)
                Rectangle()
                    .fill(.black.opacity(0.28))
                    .frame(width: max(0.6, 1.0 * scale))
                Rectangle()
                    .fill(.white.opacity(0.24))
                    .frame(width: max(0.5, 0.8 * scale))
            }
            .frame(height: innerHeight)
        }
        .offset(x: 13 * scale, y: 8 * scale)
    }

    @ViewBuilder
    private func jCardPanel(scale: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [palette.paper, palette.paperShadow],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if compact {
                // Miniature 3-column grid J-card: refined index stripes + cassette grade mark
                // without illegible sub-5pt text.
                VStack(alignment: .leading, spacing: 5 * scale) {
                    HStack {
                        Capsule()
                            .fill(isCurrent ? Color(red: 0.87, green: 0.55, blue: 0.25) : palette.accentStrip)
                            .frame(width: 24 * scale, height: max(2.0, 5.5 * scale))
                        Spacer(minLength: 0)
                        if isCurrent {
                            Circle()
                                .fill(Color(red: 0.87, green: 0.55, blue: 0.25))
                                .frame(width: max(4.2, 10 * scale), height: max(4.2, 10 * scale))
                        }
                    }

                    VStack(alignment: .leading, spacing: 4.5 * scale) {
                        Capsule().fill(palette.ink.opacity(0.46)).frame(width: width * 0.68, height: max(1.4, 3.8 * scale))
                        Capsule().fill(palette.ink.opacity(0.28)).frame(width: width * 0.50, height: max(1.2, 3.0 * scale))
                        Capsule().fill(palette.ink.opacity(0.18)).frame(width: width * 0.60, height: max(1.0, 2.5 * scale))
                    }
                    .padding(.top, 6 * scale)

                    Spacer(minLength: 0)

                    Rectangle()
                        .fill(palette.ink.opacity(0.16))
                        .frame(height: max(0.5, 1.0 * scale))

                    Text(tapeFormatBadge)
                        .font(.custom("GeistMono-Regular", size: max(6.5, 13.5 * scale)))
                        .foregroundStyle(palette.ink.opacity(0.68))
                        .lineLimit(1)
                }
                .padding(.horizontal, 12 * scale)
                .padding(.vertical, 14 * scale)
            } else {
                VStack(alignment: .leading, spacing: 6 * scale) {
                    HStack(alignment: .center, spacing: 5 * scale) {
                        Capsule()
                            .fill(isCurrent ? Color(red: 0.87, green: 0.55, blue: 0.25) : palette.accentStrip)
                            .frame(width: 18 * scale, height: 3.2 * scale)
                        Spacer(minLength: 0)
                        if isCurrent {
                            HStack(spacing: 3 * scale) {
                                Circle()
                                    .fill(Color(red: 0.87, green: 0.55, blue: 0.25))
                                    .frame(width: 5.5 * scale, height: 5.5 * scale)
                                Text(isPlaying ? "PLAY" : "DECK")
                                    .font(.custom("GeistMono-Regular", size: 6.2 * scale))
                                    .foregroundStyle(Color(red: 0.87, green: 0.55, blue: 0.25))
                            }
                        }
                    }

                    Text(collection.title)
                        .font(.system(size: 10.8 * scale, weight: .bold))
                        .foregroundStyle(palette.ink)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2 * scale)

                    Text(collection.subtitle)
                        .font(.system(size: 7.2 * scale, weight: .medium))
                        .foregroundStyle(palette.ink.opacity(0.64))
                        .lineLimit(2)

                    if isCurrent, let progress = activeProgress {
                        let clamped = min(1.0, max(0.04, progress))
                        let railW = max(32, width - 21 * scale)
                        let accent = Color(red: 0.96, green: 0.36, blue: 0.16)
                        ZStack(alignment: .leading) {
                            Capsule().fill(palette.ink.opacity(0.22)).frame(width: railW, height: max(2.0, 2.8 * scale))
                            Capsule().fill(accent).frame(width: railW * clamped, height: max(2.0, 2.8 * scale))
                            Circle()
                                .fill(Color(red: 1.0, green: 0.46, blue: 0.20))
                                .frame(width: max(4.5, 6.2 * scale), height: max(4.5, 6.2 * scale))
                                .overlay { Circle().strokeBorder(.white.opacity(0.85), lineWidth: 0.6) }
                                .offset(x: max(0, railW * clamped - max(2.2, 3.1 * scale)))
                        }
                        .padding(.top, 5 * scale)
                    }

                    Spacer(minLength: 0)

                    Rectangle()
                        .fill(palette.ink.opacity(0.16))
                        .frame(height: max(0.5, 0.7 * scale))

                    HStack(alignment: .firstTextBaseline) {
                        Text("A 面 · \(tapeFormatBadge)")
                            .font(.custom("GeistMono-Regular", size: 6.2 * scale))
                        Spacer(minLength: 2 * scale)
                        if let year = collection.year, (1920...2099).contains(year) {
                            Text(String(year))
                                .font(.custom("GeistMono-Regular", size: 6.0 * scale))
                        }
                    }
                    .foregroundStyle(palette.ink.opacity(0.54))
                    .lineLimit(1)
                }
                .padding(.horizontal, 10.5 * scale)
                .padding(.vertical, 12 * scale)
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
    }

    private func plasticShellOverlay(scale: CGFloat, radius: CGFloat) -> some View {
        let shift = min(0.28, max(-0.28, sheenShift))
        return ZStack {
            // 1. High-clarity injection-molded clear acrylic diagonal softbox reflection + sharp gloss streak
            LinearGradient(
                stops: [
                    .init(color: .clear, location: max(0.0, 0.07 + shift)),
                    .init(color: .white.opacity(0.09), location: max(0.02, 0.16 + shift)),
                    .init(color: .white.opacity(0.28), location: max(0.05, 0.21 + shift)),
                    .init(color: .white.opacity(0.09), location: max(0.09, 0.28 + shift)),
                    .init(color: .clear, location: min(1.0, 0.40 + shift)),
                    .init(color: .white.opacity(0.11), location: min(1.0, 0.77 + shift)),
                    .init(color: .white.opacity(0.03), location: min(1.0, 0.88 + shift)),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // 2. Subtle vertical acrylic edge glare along the left hinge channel
            HStack(spacing: 0) {
                LinearGradient(
                    colors: [
                        palette.caseSideHighlight.opacity(0.42),
                        palette.caseSide.opacity(0.22),
                        .black.opacity(0.38),
                        .white.opacity(0.26)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: max(6.0, 12.5 * scale))
                Spacer(minLength: 0)
            }

            // 3. Outer thick light-piped polystyrene bezel + recessed inner bevel wall
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.76), location: 0.0),
                            .init(color: palette.caseSideHighlight.opacity(0.72), location: 0.28),
                            .init(color: palette.caseSide.opacity(0.42), location: 0.62),
                            .init(color: .white.opacity(0.48), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(1.1, 1.8 * scale)
                )

            RoundedRectangle(cornerRadius: max(1.5, radius - 1.6 * scale), style: .continuous)
                .inset(by: max(2.2, 4.2 * scale))
                .strokeBorder(
                    LinearGradient(
                        colors: [.black.opacity(0.42), .white.opacity(0.24), .black.opacity(0.28)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(0.7, 1.2 * scale)
                )

            // 4. Razor-sharp top & bottom refractive acrylic edge catch-lights
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, .white.opacity(0.58), .white.opacity(0.24), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: max(0.65, 1.25 * scale))
                .padding(.horizontal, 8 * scale)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, max(1.0, 2.0 * scale))

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, palette.caseSideHighlight.opacity(0.36), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: max(0.55, 1.0 * scale))
                .padding(.horizontal, 12 * scale)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, max(1.0, 2.0 * scale))

            // 5. Molded clear hinge pin lugs (top & bottom on left acrylic channel)
            VStack {
                hingeLug(scale: scale)
                Spacer()
                hingeLug(scale: scale)
            }
            .padding(.vertical, 22 * scale)
            .padding(.leading, max(1.5, 3.0 * scale))
            .frame(maxWidth: .infinity, alignment: .leading)

            // 6. Molded clear J-card retainer clips & right clamshell snap recess
            VStack {
                retainerTab(scale: scale)
                Spacer()
                retainerTab(scale: scale)
            }
            .padding(.vertical, 34 * scale)
            .padding(.trailing, max(2.2, 4.6 * scale))
            .frame(maxWidth: .infinity, alignment: .trailing)

            Rectangle()
                .fill(.black.opacity(0.46))
                .frame(width: max(1.1, 2.2 * scale))
                .padding(.vertical, 7 * scale)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, max(1.5, 3.2 * scale))

            RoundedRectangle(cornerRadius: max(0.8, 1.5 * scale))
                .fill(.white.opacity(0.32))
                .frame(width: max(1.2, 2.2 * scale), height: 28 * scale)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, max(1.2, 2.4 * scale))
        }
    }

    private func retainerTab(scale: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: max(0.6, 1.1 * scale))
            .fill(.white.opacity(0.26))
            .frame(width: max(2.4, 5.2 * scale), height: max(3.6, 8.5 * scale))
            .overlay {
                RoundedRectangle(cornerRadius: max(0.6, 1.1 * scale))
                    .stroke(.black.opacity(0.30), lineWidth: max(0.35, 0.5 * scale))
            }
    }

    private func hingeLug(scale: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: max(0.7, 1.4 * scale))
            .fill(
                LinearGradient(
                    colors: [.white.opacity(0.55), palette.caseSideHighlight.opacity(0.35)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: max(1.6, 3.4 * scale), height: max(6.0, 20 * scale))
            .overlay {
                RoundedRectangle(cornerRadius: max(0.7, 1.4 * scale))
                    .stroke(.black.opacity(0.38), lineWidth: max(0.35, 0.55 * scale))
            }
    }
}

struct OneTapeCasePalette {
    let paper: Color
    let paperShadow: Color
    let accentStrip: Color
    let ink: Color
    let atmosphere: Color
    /// Translucent acrylic side-wall & spine body color derived from the album cover.
    let caseSide: Color
    /// Deeper shadow tone for the lower edge of 3D jewel-case side walls.
    let caseSideDeep: Color
    /// Refracted specular highlight along molded acrylic corners & hinge ridges.
    let caseSideHighlight: Color
    /// Cover-tinted dark polystyrene outer frame around the J-card insert.
    let caseShellTint: Color

    /// Thread-safe bounded cache preventing redundant 8×8 CGContext bitmap rasterizations
    /// on every 60fps scroll or playback frame across the 3D crate and inspector.
    private final class PaletteCacheBox: NSObject {
        let palette: OneTapeCasePalette
        init(_ palette: OneTapeCasePalette) { self.palette = palette }
    }

    private nonisolated(unsafe) static let cache: NSCache<UIImage, PaletteCacheBox> = {
        let store = NSCache<UIImage, PaletteCacheBox>()
        store.countLimit = 256
        return store
    }()

    private static let placeholderPalette = OneTapeCasePalette(computingFrom: nil)

    static func cached(for artwork: UIImage?) -> OneTapeCasePalette {
        guard let artwork else { return placeholderPalette }
        if let hit = cache.object(forKey: artwork) {
            return hit.palette
        }
        let computed = OneTapeCasePalette(computingFrom: artwork)
        cache.setObject(PaletteCacheBox(computed), forKey: artwork)
        return computed
    }

    init(artwork: UIImage?) {
        self = Self.cached(for: artwork)
    }

    private init(computingFrom artwork: UIImage?) {
        var avgR: CGFloat = 0.48, avgG: CGFloat = 0.52, avgB: CGFloat = 0.53
        var domR: CGFloat = 0.48, domG: CGFloat = 0.52, domB: CGFloat = 0.53

        if let image = artwork?.cgImage {
            // Sample an 8×8 thumbnail to extract BOTH a balanced average color (for paper
            // legibility) AND a vibrant chroma-weighted cover color (for acrylic case sides).
            let grid = 8
            var pixels = [UInt8](repeating: 0, count: grid * grid * 4)
            pixels.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
                guard let base = bytes.baseAddress,
                      let context = CGContext(data: base, width: grid, height: grid, bitsPerComponent: 8,
                                              bytesPerRow: grid * 4, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
                context.interpolationQuality = .medium
                context.draw(image, in: CGRect(x: 0, y: 0, width: grid, height: grid))
            }

            var sumR: CGFloat = 0, sumG: CGFloat = 0, sumB: CGFloat = 0
            var wSumR: CGFloat = 0, wSumG: CGFloat = 0, wSumB: CGFloat = 0, wTotal: CGFloat = 0
            let count = grid * grid
            for idx in 0..<count {
                let offset = idx * 4
                let r = CGFloat(pixels[offset]) / 255.0
                let g = CGFloat(pixels[offset + 1]) / 255.0
                let b = CGFloat(pixels[offset + 2]) / 255.0
                sumR += r; sumG += g; sumB += b

                let maxC = max(r, max(g, b))
                let minC = min(r, min(g, b))
                let chroma = maxC - minC
                let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
                // Favor saturated mid-tone cover pigments over pure black/white borders
                let midWeight = 1.0 - min(1.0, abs(luma - 0.52) * 1.45)
                let weight = 0.08 + chroma * chroma * 3.8 * max(0.25, midWeight)
                wSumR += r * weight
                wSumG += g * weight
                wSumB += b * weight
                wTotal += weight
            }
            avgR = sumR / CGFloat(count)
            avgG = sumG / CGFloat(count)
            avgB = sumB / CGFloat(count)
            if wTotal > 0.001 {
                domR = wSumR / wTotal
                domG = wSumG / wTotal
                domB = wSumB / wTotal
            } else {
                domR = avgR; domG = avgG; domB = avgB
            }
        }

        let luma = 0.2126 * avgR + 0.7152 * avgG + 0.0722 * avgB
        let pr = avgR * 0.62 + 0.16
        let pg = avgG * 0.62 + 0.16
        let pb = avgB * 0.62 + 0.16
        paper = Color(red: pr, green: pg, blue: pb)
        paperShadow = Color(red: max(0, pr - 0.055), green: max(0, pg - 0.055), blue: max(0, pb - 0.055))
        accentStrip = Color(
            red: min(1, domR * 0.88 + 0.12),
            green: min(1, domG * 0.88 + 0.10),
            blue: min(1, domB * 0.88 + 0.08)
        )
        ink = luma > 0.55 ? Color(white: 0.07) : Color(white: 0.94)
        atmosphere = Color(red: domR * 0.28, green: domG * 0.28, blue: domB * 0.28)

        // Jewel-case translucent acrylic side-wall colors derived from dominant cover hue:
        // clearly chromatic and legible as colored acrylic on both light & dark unibody finishes.
        let sideR = min(1, max(0.08, domR * 0.74 + 0.07))
        let sideG = min(1, max(0.08, domG * 0.74 + 0.07))
        let sideB = min(1, max(0.08, domB * 0.74 + 0.07))
        caseSide = Color(red: sideR, green: sideG, blue: sideB)
        caseSideDeep = Color(red: sideR * 0.54, green: sideG * 0.54, blue: sideB * 0.54)
        caseSideHighlight = Color(
            red: min(1, domR * 0.62 + 0.42),
            green: min(1, domG * 0.62 + 0.42),
            blue: min(1, domB * 0.62 + 0.42)
        )
        caseShellTint = Color(
            red: min(1, domR * 0.30 + 0.045),
            green: min(1, domG * 0.30 + 0.045),
            blue: min(1, domB * 0.30 + 0.045)
        )
    }
}

private struct OneTapeCaseBack: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.20)))
            let inner = CGRect(
                x: size.width * 0.04, y: size.height * 0.08,
                width: size.width * 0.92, height: size.height * 0.72
            )
            context.fill(Path(inner), with: .color(Color(white: 0.035)))
            for fraction in [0.32, 0.68] {
                let center = CGPoint(x: size.width * fraction, y: size.height * 0.43)
                let radius = min(size.width, size.height) * 0.085
                let ring = CGRect(x: center.x - radius, y: center.y - radius,
                                  width: radius * 2, height: radius * 2)
                context.stroke(Path(ellipseIn: ring), with: .color(.white.opacity(0.13)), lineWidth: 2)
                context.fill(Path(ellipseIn: ring.insetBy(dx: radius / 2, dy: radius / 2)), with: .color(.black))
            }
            context.stroke(Path(CGRect(x: 1, y: 1, width: size.width - 2, height: size.height - 2)),
                           with: .color(.white.opacity(0.22)), lineWidth: 2)
        }
    }
}
