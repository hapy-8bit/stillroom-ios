import SwiftUI

/// The shell restores the old photographed keys before applying its finish;
/// each visible transport key is drawn by OneTapeTransportKeyVisual instead.
/// Empty-library adaptive/cover modes use fixed fallback colors, never artwork
/// presented as if it came from a user's music library.
struct OneTapeBodySurface: View {
    let appearance: OneTapeAppearance
    var artworkColor: OneTapeTransportMaterial.RGB? = nil
    var artwork: UIImage? = nil
    var tilt: CGSize = OneTapeTiltMonitor.restingTilt
    var energy: Double = 0
    var animatePulse: Bool = false
    var form: OneTapePlayerForm = .phone

    private var finish: OneTapeBodyFinish {
        OneTapeBodyFinish(appearance: appearance, artworkColor: artworkColor)
    }

    private var isGraphiteMetal: Bool {
        appearance.bodyMaterial == nil && appearance.bodyStyle == .graphite && appearance.bodyColor == .black
    }

    private var chassisClip: UnevenRoundedRectangle {
        let r = form.cornerRadii
        return UnevenRoundedRectangle(
            topLeadingRadius: r.topLeading,
            bottomLeadingRadius: r.bottomLeading,
            bottomTrailingRadius: r.bottomTrailing,
            topTrailingRadius: r.topTrailing,
            style: .continuous
        )
    }

    var body: some View {
        ZStack {
            if form.isDuoFront {
                OneTapeDuoFrontBodyBase(tilt: tilt, isDarkShell: true, form: form)
            } else {
                OneTapeCleanBodyBase().equatable()
            }

            if let material = appearance.bodyMaterial {
                OneTapeMaterialShell(
                    material: material,
                    color: appearance.bodyColor,
                    tilt: tilt,
                    energy: energy,
                    animatePulse: animatePulse,
                    form: form
                )
                .mask {
                    OneTapeBodyShellMask(form: form)
                        .fill(.white, style: FillStyle(eoFill: true))
                }
            } else if isGraphiteMetal {
                // Rebuilt Cassette 1.0.5 Graphite: GPU satin brushed titanium shell
                // + shared 3D chassis molding instead of over-brightened black photo.
                ZStack {
                    OneTapeMetalBodyView(program: .graphite, tilt: tilt, designSize: form.canvas)
                        .frame(width: form.canvas.width, height: form.canvas.height)
                    OneTapeBodyMoldOverlay(isDarkShell: false, tilt: tilt, form: form)
                }
                .mask {
                    OneTapeBodyShellMask(form: form)
                        .fill(.white, style: FillStyle(eoFill: true))
                }
            } else if !finish.isOriginalBlack {
                Group {
                    if form.isDuoFront {
                        ZStack {
                            LinearGradient(
                                colors: [
                                    finish.tint.opacity(0.96),
                                    finish.tint.opacity(0.84)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            if appearance.bodyStyle == .cover, appearance.bodyColor == .black,
                               let artwork {
                                Image(uiImage: artwork).resizable().scaledToFill()
                                    .frame(width: form.canvas.width, height: form.canvas.height).clipped()
                                    .blur(radius: 8)
                                    .opacity(0.40).blendMode(.softLight)
                            }
                            OneTapeBodyMoldOverlay(
                                isDarkShell: !finish.isLightChassis,
                                tilt: tilt,
                                form: form
                            )
                        }
                    } else {
                        OneTapeCleanBodyBase().equatable()
                            .saturation(0)
                            .contrast(0.88)
                            .brightness(finish.brightness)
                            .overlay {
                                finish.tint.opacity(0.72).blendMode(.color)
                            }
                            .overlay {
                                finish.tint.opacity(0.18).blendMode(.multiply)
                            }
                            .overlay {
                                if appearance.bodyStyle == .cover, appearance.bodyColor == .black,
                                   let artwork {
                                    Image(uiImage: artwork).resizable().scaledToFill()
                                        .frame(width: form.canvas.width, height: form.canvas.height).clipped()
                                        .blur(radius: 8)
                                        .opacity(0.40).blendMode(.softLight)
                                }
                            }
                    }
                }
                .mask {
                    OneTapeBodyShellMask(form: form)
                        .fill(.white, style: FillStyle(eoFill: true))
                }
            }
        }
        .frame(width: form.canvas.width, height: form.canvas.height)
        .clipShape(chassisClip)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// Matte anodized obsidian chassis built natively for the 466×678 iPhone Duo
/// cover screen so no stretched 393×852 LCD cutout photo ever bleeds onto Duo Front.
private struct OneTapeDuoFrontBodyBase: View {
    let tilt: CGSize
    let isDarkShell: Bool
    let form: OneTapePlayerForm

    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Color(red: 0.145, green: 0.148, blue: 0.154), location: 0.0),
                    .init(color: Color(red: 0.108, green: 0.111, blue: 0.116), location: 0.45),
                    .init(color: Color(red: 0.085, green: 0.087, blue: 0.092), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [.white.opacity(0.055), .clear],
                center: UnitPoint(x: 0.28 + tilt.width * 0.15, y: 0.16 + tilt.height * 0.12),
                startRadius: 12,
                endRadius: 340
            )
            OneTapeBodyMoldOverlay(isDarkShell: isDarkShell, tilt: tilt, form: form)
        }
        .frame(width: form.canvas.width,
               height: form.canvas.height)
    }
}

/// Static GPU-cached photographed chassis shell with original keys cleanly
/// patched out. Isolated as an Equatable leaf so 30Hz tilt/audio updates never
/// re-execute the 393×852 Canvas.
private struct OneTapeCleanBodyBase: View, Equatable {
    static func == (lhs: Self, rhs: Self) -> Bool { true }

    var body: some View {
        Canvas { context, size in
            let source = context.resolve(Image("OneTapeBody"))
            let bounds = CGRect(origin: .zero, size: size)
            context.draw(source, in: bounds)

            // The original photograph contains all three round keys. Restore
            // only those old circles from the adjacent unoccupied shell strip.
            // Key visuals are separate so body, rim, glyph and lamp all follow
            // one finish without retaining a black photographed patch below.
            var oldCircles = Path()
            for y in OneTapeTransportGeometry.sourceCentersY {
                oldCircles.addEllipse(in: OneTapeTransportGeometry.sourceFrame(centerY: y)
                    .insetBy(dx: -2, dy: -2))
            }
            var shell = context
            shell.clip(to: oldCircles)
            let targetX = OneTapeTransportGeometry.centerX
                - OneTapeTransportGeometry.sourceDiameter / 2 - 2
            let targetWidth = OneTapeTransportGeometry.sourceDiameter + 4
            let horizontalScale = targetWidth / 7.5
            shell.translateBy(x: targetX - 83.5 * horizontalScale, y: 0)
            shell.scaleBy(x: horizontalScale, y: 1)
            shell.draw(source, in: bounds)
        }
        .frame(width: 393, height: 852)
        .drawingGroup()
    }
}

/// Shared only by drawing layers; changing a finish never touches media state.
struct OneTapeBodyFinish {
    let appearance: OneTapeAppearance
    var artworkColor: OneTapeTransportMaterial.RGB? = nil

    var isOriginalBlack: Bool {
        appearance.bodyMaterial == nil && appearance.bodyStyle == .black && appearance.bodyColor == .black
    }

    var backdrop: Color {
        guard !isOriginalBlack else { return Color(white: 0.66) }
        if let material = appearance.bodyMaterial {
            return material.palette(color: appearance.bodyColor).shell.materialColor
        }
        if appearance.bodyStyle == .graphite && appearance.bodyColor == .black {
            return Color(red: 0.54, green: 0.555, blue: 0.565)
        }
        if appearance.bodyStyle == .graphite { return tint }
        let rgb = OneTapeTransportMaterial(appearance: appearance, artworkColor: artworkColor).face
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    var tint: Color {
        if let material = appearance.bodyMaterial {
            return material.palette(color: appearance.bodyColor).shell.materialColor
        }
        if appearance.bodyColor != .black {
            return appearance.bodyColor.swiftUIColor
        }
        switch appearance.bodyStyle {
        case .black: return .black
        case .graphite: return Color(red: 0.56, green: 0.57, blue: 0.58)
        case .adaptive, .cover:
            let rgb = OneTapeTransportMaterial(appearance: appearance, artworkColor: artworkColor).face
            return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
        }
    }

    /// Authoritative light/dark chassis classification so top-rail hardware keys
    /// and segmented controls maintain crisp contrast across all 27 body finishes.
    var isLightChassis: Bool {
        if let material = appearance.bodyMaterial {
            return !material.isDarkShell
        }
        switch appearance.bodyColor {
        case .white, .dove:
            return true
        case .navy, .green, .slate, .cognac, .garden:
            return false
        case .black:
            switch appearance.bodyStyle {
            case .black: return false
            case .graphite: return true
            case .adaptive, .cover:
                let rgb = OneTapeTransportMaterial(appearance: appearance, artworkColor: artworkColor).face
                let luma = 0.2126 * rgb.red + 0.7152 * rgb.green + 0.0722 * rgb.blue
                return luma > 0.52
            }
        }
    }

    var brightness: Double {
        switch appearance.bodyColor {
        case .white, .dove: return 0.64
        case .navy, .green: return 0.27
        case .slate, .cognac, .garden: return 0.38
        case .black:
            switch appearance.bodyStyle {
            case .black: return 0
            case .graphite: return 0.39
            case .adaptive: return 0.31
            case .cover: return 0.63
            }
        }
    }
}

extension OneTapeAppearance.BodyColor {
    var swiftUIColor: Color {
        switch self {
        case .black: return Color(red: 0.09, green: 0.10, blue: 0.10)
        case .navy: return Color(red: 0.16, green: 0.24, blue: 0.31)
        case .green: return Color(red: 0.17, green: 0.35, blue: 0.29)
        case .slate: return Color(red: 0.40, green: 0.47, blue: 0.52)
        case .dove: return Color(red: 0.69, green: 0.72, blue: 0.71)
        case .cognac: return Color(red: 0.57, green: 0.34, blue: 0.23)
        case .white: return Color(red: 0.91, green: 0.91, blue: 0.87)
        case .garden: return Color(red: 0.48, green: 0.59, blue: 0.40)
        }
    }
}

private struct OneTapeBodyShellMask: Shape {
    var form: OneTapePlayerForm = .phone

    func path(in rect: CGRect) -> Path {
        // The cassette module owns its complete fixed frame, including the lip
        // and dark backing. A body finish stops at that boundary regardless of
        // the selected tape's silhouette or the sliding glass position.
        var path = Path(rect)
        path.addRoundedRect(in: form.pocketFrame,
                            cornerSize: CGSize(width: 19.12, height: 19.12))
        if let companionBay = form.companionBayFrame {
            path.addRoundedRect(in: companionBay,
                                cornerSize: CGSize(width: 19.12, height: 19.12))
        }
        if let lcd = form.lcdFrame {
            path.addRoundedRect(in: lcd,
                                cornerSize: CGSize(width: 2.5, height: 2.5))
        }
        return path
    }
}

/// Fluid edge-to-edge unibody surface rendering any of Stillroom's 27 body finishes
/// (15 Metal/GPU materials, 8 paints, classic black, satin graphite, adaptive tint,
/// and album-cover blend) across arbitrary container sizes without fixed pocket masks.
/// Used behind Apple's `ArrangementView` so the chassis flows seamlessly across the fold.
struct OneTapeFluidUnibodySurface: View {
    let appearance: OneTapeAppearance
    var artworkColor: OneTapeTransportMaterial.RGB? = nil
    var artwork: UIImage? = nil
    var tiltMonitor: OneTapeTiltMonitor? = nil
    var visualization: AudioVisualizationSignal? = nil
    var isPlaying: Bool = false
    var size: CGSize
    var cornerRadius: CGFloat = 55
    var hingeTiltBoost: CGSize = .zero

    var body: some View {
        let isDarkShell = !OneTapeBodyFinish(appearance: appearance, artworkColor: artworkColor).isLightChassis
        ZStack {
            if let tiltMonitor, appearance.needsMotionTilt {
                OneTapeFluidLiveUnibodyBridge(
                    appearance: appearance,
                    artworkColor: artworkColor,
                    artwork: artwork,
                    tiltMonitor: tiltMonitor,
                    visualization: visualization,
                    isPlaying: isPlaying,
                    size: size,
                    cornerRadius: cornerRadius,
                    hingeTiltBoost: hingeTiltBoost
                )
            } else {
                OneTapeFluidUnibodyStaticSurface(
                    appearance: appearance,
                    artworkColor: artworkColor,
                    artwork: artwork,
                    tilt: CGSize(
                        width: OneTapeTiltMonitor.restingTilt.width + hingeTiltBoost.width,
                        height: OneTapeTiltMonitor.restingTilt.height + hingeTiltBoost.height
                    ),
                    energy: 0,
                    animatePulse: false,
                    size: size,
                    cornerRadius: cornerRadius
                )
            }

            // Static studio rim overlay stays outside tilt observation so GeometryReader
            // and perimeter strokes never re-evaluate 30×/sec during tilt updates.
            OneTapeFluidChassisRimOverlay(
                cornerRadius: cornerRadius,
                isDarkShell: isDarkShell
            )
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct OneTapeFluidLiveUnibodyBridge: View {
    let appearance: OneTapeAppearance
    var artworkColor: OneTapeTransportMaterial.RGB?
    var artwork: UIImage?
    @ObservedObject var tiltMonitor: OneTapeTiltMonitor
    var visualization: AudioVisualizationSignal?
    let isPlaying: Bool
    let size: CGSize
    let cornerRadius: CGFloat
    let hingeTiltBoost: CGSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var combinedTilt: CGSize {
        CGSize(
            width: min(1, max(-1, tiltMonitor.tilt.width + hingeTiltBoost.width)),
            height: min(1, max(-1, tiltMonitor.tilt.height + hingeTiltBoost.height))
        )
    }

    var body: some View {
        let shouldAnimate = appearance.bodyMaterial?.usesLiveAnimation == true
            && !reduceMotion && scenePhase == .active && isPlaying
        if let visualization, shouldAnimate {
            OneTapeFluidAudioSignalBridge(
                appearance: appearance,
                artworkColor: artworkColor,
                artwork: artwork,
                tilt: combinedTilt,
                visualization: visualization,
                size: size,
                cornerRadius: cornerRadius
            )
        } else {
            OneTapeFluidUnibodyStaticSurface(
                appearance: appearance,
                artworkColor: artworkColor,
                artwork: artwork,
                tilt: combinedTilt,
                energy: 0,
                animatePulse: false,
                size: size,
                cornerRadius: cornerRadius
            )
        }
    }
}

private struct OneTapeFluidAudioSignalBridge: View {
    let appearance: OneTapeAppearance
    var artworkColor: OneTapeTransportMaterial.RGB?
    var artwork: UIImage?
    let tilt: CGSize
    @ObservedObject var visualization: AudioVisualizationSignal
    let size: CGSize
    let cornerRadius: CGFloat

    var body: some View {
        let energy = Double(max(visualization.frame.rms, visualization.frame.peak * 0.72))
        OneTapeFluidUnibodyStaticSurface(
            appearance: appearance,
            artworkColor: artworkColor,
            artwork: artwork,
            tilt: tilt,
            energy: energy,
            animatePulse: true,
            size: size,
            cornerRadius: cornerRadius
        )
    }
}

private struct OneTapeFluidUnibodyStaticSurface: View {
    let appearance: OneTapeAppearance
    var artworkColor: OneTapeTransportMaterial.RGB?
    var artwork: UIImage?
    let tilt: CGSize
    let energy: Double
    let animatePulse: Bool
    let size: CGSize
    let cornerRadius: CGFloat

    private var finish: OneTapeBodyFinish {
        OneTapeBodyFinish(appearance: appearance, artworkColor: artworkColor)
    }

    private var isGraphiteMetal: Bool {
        appearance.bodyMaterial == nil && appearance.bodyStyle == .graphite && appearance.bodyColor == .black
    }

    var body: some View {
        ZStack {
            if let material = appearance.bodyMaterial {
                materialSurface(material)
            } else if isGraphiteMetal {
                OneTapeMetalBodyView(program: .graphite, tilt: tilt, designSize: size)
                    .frame(width: size.width, height: size.height)
            } else if finish.isOriginalBlack {
                LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.145, green: 0.148, blue: 0.154), location: 0.0),
                        .init(color: Color(red: 0.108, green: 0.111, blue: 0.116), location: 0.45),
                        .init(color: Color(red: 0.085, green: 0.087, blue: 0.092), location: 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [.white.opacity(0.055), .clear],
                    center: UnitPoint(x: 0.28 + tilt.width * 0.15, y: 0.16 + tilt.height * 0.12),
                    startRadius: 12,
                    endRadius: max(size.width, size.height) * 0.65
                )
            } else {
                LinearGradient(
                    colors: [finish.tint.opacity(0.96), finish.tint.opacity(0.84)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                if appearance.bodyStyle == .cover, appearance.bodyColor == .black, let artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size.width, height: size.height)
                        .clipped()
                        .blur(radius: 10)
                        .opacity(0.40)
                        .blendMode(.softLight)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func materialSurface(_ material: OneTapeBodyMaterial) -> some View {
        switch material {
        case .holoFoil, .silverFoil, .circuitGlow, .disco, .seeThrough,
             .copper, .copperDark, .darkGlow, .mintGlow:
            OneTapeFoilAndOpticBodyRenderer.view(
                for: material,
                tilt: tilt,
                energy: energy,
                animatePulse: animatePulse,
                canvasSize: size
            )
        case .greyTracks, .cleanPlates, .camoStealth, .camoDigital, .linen, .stickerBomb:
            OneTapeTactileBodyRenderer.view(
                for: material,
                tilt: tilt,
                canvasSize: size
            )
        case .frostedGlass, .smokedGlass, .brushedAluminum, .darkTitanium:
            material.palette(color: appearance.bodyColor).shell.materialColor
                .frame(width: size.width, height: size.height)
        }
    }
}

/// Leaf observer so tilt and audio-energy updates only redraw dynamic body shells
/// without rebuilding root chrome or affecting playback time.
struct OneTapeLiveBodySurface: View {
    let appearance: OneTapeAppearance
    var artworkColor: OneTapeTransportMaterial.RGB? = nil
    var artwork: UIImage? = nil
    @ObservedObject var tiltMonitor: OneTapeTiltMonitor
    var visualization: AudioVisualizationSignal? = nil
    var isPlaying: Bool = true
    var form: OneTapePlayerForm = .phone

    var body: some View {
        if appearance.bodyMaterial?.usesLiveAnimation == true {
            OneTapeAudioReactiveBodySurface(
                appearance: appearance,
                artworkColor: artworkColor,
                artwork: artwork,
                tilt: tiltMonitor.tilt,
                visualization: visualization,
                isPlaying: isPlaying,
                form: form
            )
        } else {
            OneTapeBodySurface(
                appearance: appearance,
                artworkColor: artworkColor,
                artwork: artwork,
                tilt: tiltMonitor.tilt,
                form: form
            )
        }
    }
}

private struct OneTapeAudioReactiveBodySurface: View {
    let appearance: OneTapeAppearance
    var artworkColor: OneTapeTransportMaterial.RGB? = nil
    var artwork: UIImage? = nil
    let tilt: CGSize
    var visualization: AudioVisualizationSignal?
    var isPlaying: Bool = true
    var form: OneTapePlayerForm = .phone
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        // Pause GPU shader pulse loops when playback is paused so an idle
        // player burns zero Metal display-link frames; tilt redraws stay live.
        let shouldAnimate = !reduceMotion && scenePhase == .active && isPlaying
        if let visualization, shouldAnimate {
            OneTapeAudioSignalBodyBridge(
                appearance: appearance,
                artworkColor: artworkColor,
                artwork: artwork,
                tilt: tilt,
                visualization: visualization,
                animatePulse: true,
                form: form
            )
        } else {
            OneTapeBodySurface(
                appearance: appearance,
                artworkColor: artworkColor,
                artwork: artwork,
                tilt: tilt,
                animatePulse: false,
                form: form
            )
        }
    }
}

/// Feeds audio energy into the GPU circuit surface while the Metal host view runs
/// its own `CADisplayLink` pulse phase — zero per-frame SwiftUI view rebuilds.
private struct OneTapeAudioSignalBodyBridge: View {
    let appearance: OneTapeAppearance
    var artworkColor: OneTapeTransportMaterial.RGB?
    var artwork: UIImage?
    let tilt: CGSize
    @ObservedObject var visualization: AudioVisualizationSignal
    let animatePulse: Bool
    var form: OneTapePlayerForm = .phone

    var body: some View {
        let energy = Double(max(visualization.frame.rms, visualization.frame.peak * 0.72))
        OneTapeBodySurface(
            appearance: appearance,
            artworkColor: artworkColor,
            artwork: artwork,
            tilt: tilt,
            energy: energy,
            animatePulse: animatePulse,
            form: form
        )
    }
}
