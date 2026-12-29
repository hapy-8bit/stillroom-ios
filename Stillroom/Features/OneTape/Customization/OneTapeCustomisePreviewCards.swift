import SwiftUI

/// Lightweight in-memory bitmap cache for `108×68` horizontal carousel tape cards.
/// Rasterizes each `(tapeStyle, reelColor, reelStyle, reelFinish)` once via
/// `ImageRenderer` so horizontal scrolling composites pure flat textures at 60–120fps
/// instead of re-evaluating live `376×576` cassette canvases every frame.
@MainActor
final class OneTapeCarouselThumbCache {
    static let shared = OneTapeCarouselThumbCache()
    private var images: [String: UIImage] = [:]

    func tapeImage(for appearance: OneTapeAppearance) -> UIImage? {
        let key = [
            appearance.tapeStyle.rawValue,
            appearance.reelColor?.rawValue ?? "none",
            appearance.tapeStyle.showsExposedMetalReels ? appearance.reelStyle.rawValue : "-",
            appearance.tapeStyle.showsExposedMetalReels ? appearance.reelFinish.rawValue : "-"
        ].joined(separator: "|")
        if let cached = images[key] { return cached }

        var preview = OneTapeAppearance()
        preview.tapeStyle = appearance.tapeStyle
        preview.printStyle = .blank
        preview.reelColor = appearance.reelColor
        preview.reelStyle = appearance.reelStyle
        preview.reelFinish = appearance.reelFinish

        let cardSize = CGSize(width: 108, height: 68)
        let portraitWidth = min(cardSize.height, cardSize.width / (1728.0 / 1129.0))
        let content = OneTapeCassetteArtwork(
            appearance: preview,
            showsPrint: false,
            showsFineTexture: false
        )
        .frame(width: 376.33, height: 576)
        .scaleEffect(portraitWidth / 376.33)
        .rotationEffect(.degrees(-90))
        .frame(width: cardSize.width, height: cardSize.height)
        .clipped()

        let renderer = ImageRenderer(content: content)
        renderer.scale = 2.0
        guard let uiImage = renderer.uiImage else { return nil }
        if images.count > 48 { images.removeAll(keepingCapacity: true) }
        images[key] = uiImage
        return uiImage
    }
}

/// Cached bitmap tape card for the Layer-1 horizontal carousel.
struct OneTapeCarouselTapeCard: View {
    let style: OneTapeAppearance.TapeStyle
    let reelColor: OneTapeAppearance.ReelColor?
    let reelStyle: OneTapeAppearance.ReelStyle
    let reelFinish: OneTapeAppearance.ReelFinish

    private var previewAppearance: OneTapeAppearance {
        var value = OneTapeAppearance()
        value.tapeStyle = style
        value.printStyle = .blank
        value.reelColor = reelColor
        value.reelStyle = reelStyle
        value.reelFinish = reelFinish
        return value
    }

    var body: some View {
        ZStack {
            Color(white: 0.08)
            if let img = OneTapeCarouselThumbCache.shared.tapeImage(for: previewAppearance) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            }
        }
        .allowsHitTesting(false)
    }
}

/// Shared Cassette 1.0.8 horizontal carousel selection card frame:
/// dark rounded tile with optional Studio indicator dot and a crisp 2pt white
/// outline ring separated by a pure-black gap when centered/selected.
struct OneTapeCarouselCardFrame<Content: View>: View {
    let selected: Bool
    let studioMarker: Bool
    let width: CGFloat
    let height: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(.white.opacity(selected ? 0.14 : 0.08), lineWidth: 0.7)
            }
            .overlay(alignment: .topTrailing) {
                if studioMarker {
                    Circle()
                        .fill(Color(red: 0.90, green: 0.56, blue: 0.25))
                        .frame(width: 5.5, height: 5.5)
                        .overlay { Circle().stroke(.black.opacity(0.35), lineWidth: 0.5) }
                        .padding(6)
                        .allowsHitTesting(false)
                }
            }
            .padding(4)
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(.white, lineWidth: 2.0)
                }
            }
            .scaleEffect(selected ? 1.0 : 0.90)
            .opacity(selected ? 1.0 : 0.72)
            .contentShape(Rectangle())
    }
}

/// Large circular 3D color swatch matching Cassette 1.0.8's Reel & Paint carousels.
struct OneTapeCarouselColorSwatch: View {
    let highlight: Color
    let fill: Color
    let shadow: Color
    let selected: Bool
    let studioMarker: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [highlight, fill, shadow],
                        center: .init(x: 0.34, y: 0.28),
                        startRadius: 2,
                        endRadius: 28
                    )
                )
                .frame(width: 48, height: 48)
                .overlay {
                    Circle().strokeBorder(.white.opacity(0.16), lineWidth: 0.8)
                }

            if selected {
                Circle()
                    .strokeBorder(.white, lineWidth: 2.0)
                    .frame(width: 58, height: 58)
            }
        }
        .overlay(alignment: .topTrailing) {
            if studioMarker {
                Circle()
                    .fill(Color(red: 0.90, green: 0.56, blue: 0.25))
                    .frame(width: 5.5, height: 5.5)
                    .overlay { Circle().stroke(.black.opacity(0.35), lineWidth: 0.5) }
                    .offset(x: -1, y: 2)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: 62, height: 62)
        .scaleEffect(selected ? 1.0 : 0.88)
        .opacity(selected ? 1.0 : 0.78)
        .contentShape(Circle())
    }
}

/// Zero-blocking pure-SwiftUI miniature deck preview card for the Body surface
/// carousel. Avoids synchronous Metal `waitUntilCompleted()` and `786×1704`
/// CoreGraphics texture baking during horizontal swipes, keeping 60–120fps smooth.
struct OneTapeCarouselBodyDeckCard: View {
    let bodyStyle: OneTapeAppearance.BodyStyle?
    let material: OneTapeBodyMaterial?

    var body: some View {
        ZStack {
            surfaceBackground
            HStack(spacing: 6) {
                VStack(spacing: 4) {
                    miniKey(symbol: "backward.end.fill", accent: false)
                    miniKey(symbol: "play.fill", accent: isWarmAccentKey)
                    miniKey(symbol: "forward.end.fill", accent: false)
                }
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .fill(lcdFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .strokeBorder(.black.opacity(0.55), lineWidth: 1.2)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
        }
        .drawingGroup()
    }

    private var isWarmAccentKey: Bool {
        bodyStyle == .graphite || material == .copper || material == .darkGlow
    }

    @ViewBuilder
    private var surfaceBackground: some View {
        if let material {
            materialSwatch(material)
        } else if let bodyStyle {
            switch bodyStyle {
            case .black:
                LinearGradient(
                    colors: [Color(white: 0.14), Color(white: 0.075)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .graphite:
                LinearGradient(
                    colors: [Color(white: 0.54), Color(white: 0.36), Color(white: 0.46)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .adaptive:
                LinearGradient(
                    colors: [Color(red: 0.31, green: 0.43, blue: 0.44), Color(red: 0.20, green: 0.29, blue: 0.31)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .cover:
                LinearGradient(
                    colors: [Color(white: 0.44), Color(white: 0.25), Color(white: 0.36)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            }
        } else {
            Color(white: 0.12)
        }
    }

    @ViewBuilder
    private func materialSwatch(_ material: OneTapeBodyMaterial) -> some View {
        switch material {
        case .holoFoil:
            LinearGradient(
                colors: [
                    Color(red: 0.62, green: 0.82, blue: 0.94),
                    Color(red: 0.86, green: 0.70, blue: 0.92),
                    Color(red: 0.94, green: 0.86, blue: 0.64),
                    Color(red: 0.62, green: 0.88, blue: 0.82)
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .silverFoil:
            LinearGradient(
                colors: [Color(white: 0.88), Color(white: 0.62), Color(white: 0.90), Color(white: 0.54)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .disco:
            LinearGradient(
                colors: [Color(white: 0.14), Color(white: 0.34), Color(white: 0.10), Color(white: 0.28)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .overlay {
                HStack(spacing: 5) {
                    ForEach(0..<8, id: \.self) { _ in
                        Rectangle().fill(.white.opacity(0.08)).frame(width: 1)
                    }
                }
            }
        case .circuitGlow:
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.08, blue: 0.07), Color(red: 0.04, green: 0.14, blue: 0.10)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .overlay(alignment: .topTrailing) {
                Circle().fill(Color(red: 0.22, green: 0.92, blue: 0.56).opacity(0.65))
                    .frame(width: 24, height: 24).blur(radius: 8)
            }
        case .darkGlow:
            LinearGradient(
                colors: [Color(white: 0.06), Color(red: 0.16, green: 0.09, blue: 0.05)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .overlay(alignment: .bottomTrailing) {
                Circle().fill(Color(red: 0.96, green: 0.48, blue: 0.18).opacity(0.65))
                    .frame(width: 28, height: 28).blur(radius: 9)
            }
        case .mintGlow:
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.10, blue: 0.09), Color(red: 0.08, green: 0.22, blue: 0.19)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .overlay(alignment: .topLeading) {
                Circle().fill(Color(red: 0.30, green: 0.94, blue: 0.72).opacity(0.55))
                    .frame(width: 26, height: 26).blur(radius: 9)
            }
        case .seeThrough:
            LinearGradient(
                colors: [Color(white: 0.22), Color(white: 0.12), Color(white: 0.18)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .copper:
            LinearGradient(
                colors: [
                    Color(red: 0.84, green: 0.54, blue: 0.36),
                    Color(red: 0.58, green: 0.33, blue: 0.20),
                    Color(red: 0.74, green: 0.45, blue: 0.28)
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .copperDark:
            LinearGradient(
                colors: [
                    Color(red: 0.34, green: 0.20, blue: 0.13),
                    Color(red: 0.14, green: 0.08, blue: 0.06),
                    Color(red: 0.26, green: 0.15, blue: 0.10)
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .greyTracks:
            LinearGradient(
                colors: [Color(white: 0.86), Color(white: 0.74)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .cleanPlates:
            LinearGradient(
                colors: [Color(white: 0.52), Color(white: 0.38)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .camoStealth:
            LinearGradient(
                colors: [Color(white: 0.16), Color(white: 0.08), Color(white: 0.19)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .camoDigital:
            LinearGradient(
                colors: [
                    Color(red: 0.44, green: 0.49, blue: 0.45),
                    Color(red: 0.30, green: 0.34, blue: 0.33),
                    Color(red: 0.54, green: 0.57, blue: 0.52)
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .linen:
            LinearGradient(
                colors: [Color(red: 0.82, green: 0.76, blue: 0.66), Color(red: 0.70, green: 0.63, blue: 0.53)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .stickerBomb:
            LinearGradient(
                colors: [
                    Color(red: 0.88, green: 0.34, blue: 0.26),
                    Color(red: 0.94, green: 0.76, blue: 0.24),
                    Color(red: 0.24, green: 0.58, blue: 0.84)
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        default:
            Color(white: 0.14)
        }
    }

    private var lcdFill: Color {
        if let material {
            let rgb = material.palette().lcd
            return Color(red: rgb.red * 0.68, green: rgb.green * 0.68, blue: rgb.blue * 0.68)
        }
        switch bodyStyle {
        case .graphite: return Color(white: 0.84)
        case .adaptive: return Color(red: 0.56, green: 0.65, blue: 0.66)
        case .cover: return Color(white: 0.72)
        default: return Color(white: 0.52)
        }
    }

    private func miniKey(symbol: String, accent: Bool) -> some View {
        Circle()
            .fill(Color(white: 0.13))
            .frame(width: 14, height: 14)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: 5.5, weight: .bold))
                    .foregroundStyle(accent ? Color(red: 0.94, green: 0.42, blue: 0.16) : .white.opacity(0.68))
            }
            .overlay {
                Circle().strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
            }
    }
}

/// Compact screen-style card matching Cassette 1.0.8's Screen carousel (`读数` /
/// `像素歌词` / `陪伴角色` light reflective cards + obsidian dark-glass instrument cards).
struct OneTapeCarouselScreenCard: View {
    let style: OneTapeAppearance.ScreenStyle

    private var isLightLCD: Bool { style.isReflectiveLCD }

    private var symbolName: String {
        switch style {
        case .lcd: "waveform"
        case .meters: "gauge.with.needle"
        case .waterfall: "chart.bar.fill"
        case .dunes: "water.waves"
        case .oscilloscope: "waveform.path.ecg"
        case .name: "text.alignleft"
        case .lyrics: "text.quote"
        case .listener: "eyeglasses"
        case .cat: "cat.fill"
        default: "waveform"
        }
    }

    var body: some View {
        ZStack {
            if isLightLCD {
                LinearGradient(
                    colors: [
                        Color(red: 0.87, green: 0.88, blue: 0.86),
                        Color(red: 0.80, green: 0.81, blue: 0.79)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: [Color(white: 0.14), Color(white: 0.08)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            if style.isCompanion {
                companionThumbnail
            } else {
                VStack(spacing: 6) {
                    Image(systemName: symbolName)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(
                            isLightLCD
                                ? Color(white: 0.12)
                                : Color(red: 0.95, green: 0.54, blue: 0.22).opacity(0.92)
                        )
                    Text(style.customizationTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isLightLCD ? Color(white: 0.12) : .white.opacity(0.88))
                        .lineLimit(1)
                }
                .padding(.horizontal, 6)
            }
        }
        .drawingGroup()
    }

    private var companionThumbnail: some View {
        ZStack(alignment: .bottomLeading) {
            if style == .cat {
                ZStack {
                    Image("OneTapeCompanionCatBody")
                        .resizable()
                        .interpolation(.none)
                        .scaledToFit()
                    Image("OneTapeCompanionCatDeck")
                        .resizable()
                        .interpolation(.none)
                        .scaledToFit()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            } else {
                Image("OneTapeCompanionGirlBase")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }

            Text(style.customizationTitle)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(Color(white: 0.12))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Color(red: 0.86, green: 0.88, blue: 0.88).opacity(0.88),
                    in: Capsule()
                )
                .padding(5)
        }
    }
}

/// Miniature metal flange geometry card for the Clear-tape Reel style carousel.
struct OneTapeCarouselMetalStyleCard: View {
    let style: OneTapeAppearance.ReelStyle
    let finish: OneTapeAppearance.ReelFinish
    let gearColor: OneTapeAppearance.ReelColor?

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(white: 0.13), Color(white: 0.07)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Color(red: 0.14, green: 0.10, blue: 0.08))
                .frame(width: 46, height: 46)
            OneTapeMetalReelView(diameter: 52, style: style, finish: finish, angle: .degrees(14))
            OneTapeReelGearView(
                color: gearColor ?? .white,
                diameter: 19,
                angle: .degrees(14),
                showsOuterBezel: false,
                showsAxlePin: true
            )
        }
        .drawingGroup()
        .allowsHitTesting(false)
    }
}

/// Miniature print card supporting Blank, Brand, TrackList, Doodles, Drawings, and Halftone Photos.
struct OneTapeCarouselPrintCard: View {
    enum Kind: Equatable {
        case blank
        case brand
        case trackList
        case doodle(OneTapeAppearance.DoodleStyle)
        case drawing(UUID)
        case artwork(UUID)
    }

    let kind: Kind
    var previewImage: UIImage? = nil

    var body: some View {
        ZStack {
            Color(white: 0.12)
            switch kind {
            case .blank:
                Image(systemName: "circle.slash")
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(.white.opacity(0.62))
            case .brand:
                VStack(spacing: 3) {
                    Text("One Cassette")
                        .font(.custom("RacingSansOne-Regular", fixedSize: 13))
                        .foregroundStyle(.white.opacity(0.88))
                    Text("A · C60")
                        .font(.custom("GeistMono-Regular", fixedSize: 8))
                        .foregroundStyle(.white.opacity(0.45))
                }
            case .trackList:
                VStack(alignment: .leading, spacing: 3) {
                    Text("SIDE A · INDEX")
                        .font(.custom("GeistMono-Regular", fixedSize: 7))
                        .foregroundStyle(Color(red: 0.95, green: 0.54, blue: 0.22))
                    ForEach(0..<3, id: \.self) { idx in
                        RoundedRectangle(cornerRadius: 1)
                            .fill(.white.opacity(idx == 0 ? 0.65 : 0.28))
                            .frame(width: idx == 2 ? 52 : 76, height: 2.5)
                    }
                }
                .padding(.horizontal, 12)
            case .doodle(let style):
                Image(style.customizationThumbnailAsset)
                    .resizable()
                    .scaledToFit()
                    .padding(6)
            case .drawing, .artwork:
                if let previewImage {
                    Image(uiImage: previewImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "photo")
                        .font(.system(size: 18))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
        }
        .drawingGroup()
    }
}
