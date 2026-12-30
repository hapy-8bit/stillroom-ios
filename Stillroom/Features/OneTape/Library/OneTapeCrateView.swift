import SwiftUI

/// Vertical 3D cassette crate ("翻箱"). Each cell projects a rigid horizontal Norelco
/// jewel case whose focal tape fans open to expose ~95% of its front artwork while
/// neighboring cases tuck back along the rack with realistic depth, z-ordering, and shadows.
struct OneTapeCrateView: View {
    let collections: [MusicCollection]
    let artworks: [String: UIImage]
    let selectedID: String?
    let hidesSelected: Bool
    let selectedOriginY: CGFloat
    var currentCollectionID: String? = nil
    var isPlaying = false
    var activeProgress: Double? = nil
    var tapCoordinateSpace: String = "oneTapeLibrary"
    var duoUnibodyStyle: Bool = false
    let onSelect: (MusicCollection, CGRect, CGFloat) -> Void
    let onLoadArtwork: (MusicCollection) -> Void
    var onBrowse: (OneTapeLibraryBrowseEvent) -> Void = { _ in }
    var isReloadReady = true
    var isActive = true
    @Binding var scrollID: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBrowsing = false

    var body: some View {
        GeometryReader { viewport in
            let viewportWidth = max(0, viewport.size.width)
            let viewportHeight = max(0, viewport.size.height)
            let isCompactBay = !duoUnibodyStyle && viewportHeight > 0 && viewportHeight < 640
            let isDuoUprightTop = duoUnibodyStyle && viewportHeight > 0 && viewportHeight < 540
            // Calibrate 3D cassette scale & pitch across straight iPhone (393×852),
            // Scheme A full-height Duo unibody left pane (475.5×669, matching the
            // 353.9pt right cassette 1:1 in optical mass), and Upright top pane (669×475.5).
            let width: CGFloat = {
                if duoUnibodyStyle {
                    if isDuoUprightTop {
                        return min(max(0, viewportWidth - 110), viewportHeight * 0.72, 354)
                    }
                    return min(max(0, viewportWidth - 88), 366)
                }
                if isCompactBay {
                    return min(max(0, viewportWidth - 46), viewportHeight * (viewportWidth > viewportHeight ? 0.72 : 0.61))
                }
                return min(max(0, viewportWidth - 52), 440)
            }()
            let scale = max(0.01, width / 329.0)
            let slotHeight: CGFloat = {
                if duoUnibodyStyle { return (isDuoUprightTop ? 94.0 : 112.0) * scale }
                return (isCompactBay ? 100.0 : 136.0) * scale
            }()
            let caseHeight = width * OneTapeCaseGeometry.portraitAspectRatio
            let anchorIndex = collections.firstIndex { $0.id == scrollID } ?? 0
            let focalRatio: CGFloat = duoUnibodyStyle ? (isDuoUprightTop ? 0.40 : 0.41) : (isCompactBay ? 0.42 : 0.45)
            let pitchSpan: CGFloat = duoUnibodyStyle ? 0.41 : (isCompactBay ? 0.40 : 0.44)
            let topPad: CGFloat = {
                if duoUnibodyStyle {
                    return isDuoUprightTop ? max(46, viewportHeight * 0.11) : max(76, viewportHeight * 0.125)
                }
                return isCompactBay ? max(64, viewportHeight * 0.24) : max(130, viewportHeight * 0.25)
            }()
            let bottomPad: CGFloat = {
                if duoUnibodyStyle {
                    return isDuoUprightTop ? max(124, viewportHeight * 0.34) : max(150, viewportHeight * 0.30)
                }
                return isCompactBay ? max(116, viewportHeight * 0.36) : max(220, viewportHeight * 0.42)
            }()
            let clearanceFactor: CGFloat = duoUnibodyStyle ? 96.0 : (isCompactBay ? 104.0 : 82.0)

            ScrollView(.vertical) {
                LazyVStack(spacing: (isCompactBay ? 5.0 : 8.0) * scale) {
                    ForEach(Array(collections.enumerated()), id: \.element.id) { index, collection in
                        let isCurrent = currentCollectionID == collection.id
                        GeometryReader { geometry in
                            let center = geometry.frame(in: .named("oneTapeCrate")).midY
                            let focalY = viewportHeight * focalRatio
                            let relative = reduceMotion
                                ? CGFloat(0)
                                : min(1.0, max(-1.0, (center - focalY) / max(1, viewportHeight * pitchSpan)))
                            let focus = reduceMotion ? 1.0 : OneTapeCaseGeometry.crateFocus(for: relative)
                            let angle = reduceMotion ? -5.0 : OneTapeCaseGeometry.shelfAngle(pitch: relative)
                            // Upper cases subtly recede in scale; lower foreground cases stay full-width.
                            let cardScale: CGFloat = reduceMotion
                                ? 1.0
                                : (relative < 0 ? CGFloat(0.89 + 0.11 * focus) : CGFloat(0.95 + 0.05 * focus))
                            let depthDim = reduceMotion ? 0.0 : (1.0 - focus) * (relative < 0 ? 0.34 : 0.22)
                            let lowerClearance = reduceMotion
                                ? CGFloat(0)
                                : OneTapeCaseGeometry.crateClearanceFraction(for: relative) * (clearanceFactor * scale)
                            let visualOffsetY = -28 * scale + lowerClearance
                            let frame = geometry.frame(in: .named(tapCoordinateSpace))
                            let tapFrame = frame.offsetBy(dx: 0, dy: lowerClearance)

                            ZStack {
                                // Zero-blur soft elliptical contact shadow: single GPU quad per card,
                                // avoiding both offscreen shadow alpha passes and Gaussian blur passes.
                                RoundedRectangle(cornerRadius: 16 * scale, style: .continuous)
                                    .fill(
                                        EllipticalGradient(
                                            stops: [
                                                .init(color: .black.opacity((duoUnibodyStyle ? 0.44 : 0.36) * (0.45 + 0.55 * focus)), location: 0.0),
                                                .init(color: .black.opacity((duoUnibodyStyle ? 0.24 : 0.18) * (0.45 + 0.55 * focus)), location: 0.68),
                                                .init(color: .clear, location: 1.0)
                                            ],
                                            center: .center,
                                            startRadiusFraction: 0.0,
                                            endRadiusFraction: 0.54
                                        )
                                    )
                                    .frame(width: width * 1.06, height: caseHeight * 0.98)
                                    .scaleEffect(cardScale, anchor: .top)
                                    .offset(y: (visualOffsetY + (12 + 8 * focus) * scale))
                                    .allowsHitTesting(false)

                                OneTapeSpatialCase(
                                    collection: collection,
                                    artwork: artworks[collection.id],
                                    angle: angle,
                                    isCurrent: isCurrent,
                                    isPlaying: isPlaying && isCurrent,
                                    activeProgress: isCurrent ? activeProgress : nil,
                                    sheenShift: relative * 0.20,
                                    dimAmount: depthDim
                                )
                                .frame(width: width, height: caseHeight)
                                .scaleEffect(cardScale, anchor: .top)
                                .frame(width: width, height: slotHeight, alignment: .top)
                                .offset(y: visualOffsetY)
                                Color.clear
                            }
                            .frame(width: width, height: slotHeight)
                            .contentShape(Rectangle())
                            .onTapGesture { onSelect(collection, tapFrame, relative) }
                            .offset(y: selectedID != nil && selectedID != collection.id
                                ? (frame.midY < selectedOriginY ? -150 : 150) * scale : 0)
                            .opacity(selectedID == collection.id ? (hidesSelected ? 0 : 1)
                                : selectedID == nil ? 1 : (duoUnibodyStyle ? 0.0 : 0.18))
                            .accessibilityElement(children: .ignore)
                            .accessibilityAddTraits(.isButton)
                            .accessibilityLabel("\(collection.title) by \(collection.subtitle)")
                            .accessibilityValue("\(collection.songCount) 首")
                            .accessibilityIdentifier("crate.album.\(index)")
                            .accessibilityAction { onSelect(collection, tapFrame, relative) }
                        }
                        .frame(width: width, height: slotHeight)
                        .frame(width: viewportWidth, height: slotHeight, alignment: .center)
                        // Strictly monotonic physical layering: closer/lower cassettes always stay
                        // in front of cassettes further back so z-order never snaps mid-scroll.
                        .zIndex(Double(index))
                        .modifier(OneTapeLibraryReloadReveal(ready: isReloadReady,
                            order: min(abs(index - anchorIndex), 4)))
                        .id(collection.id)
                        // Stable cell identity lets media snapshots redraw freely without
                        // re-dispatching artwork network requests.
                        .task(id: collection.id) { onLoadArtwork(collection) }
                    }
                }
                .scrollTargetLayout()
                .frame(width: viewportWidth, alignment: .center)
                .padding(.top, topPad)
                .padding(.bottom, bottomPad)
            }
            .frame(width: viewportWidth, height: max(0, viewport.size.height), alignment: .top)
            .coordinateSpace(name: "oneTapeCrate")
            .scrollPosition(id: $scrollID, anchor: .center)
            .onScrollPhaseChange { _, phase in
                guard isActive else { isBrowsing = false; onBrowse(.ended); return }
                if phase == .interacting, !isBrowsing {
                    isBrowsing = true
                    onBrowse(.began(currentID: scrollID))
                } else if phase == .idle || phase == .animating {
                    isBrowsing = false
                    onBrowse(.ended)
                }
            }
            .onChange(of: scrollID) { _, id in
                if isBrowsing, let id { onBrowse(.crossed(id)) }
            }
            .onChange(of: isActive) { _, active in
                if !active { isBrowsing = false; onBrowse(.ended) }
            }
            .onDisappear { isBrowsing = false; onBrowse(.ended) }
            .scrollIndicators(.hidden)
            .accessibilityIdentifier("library.crate")
            .mask {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: duoUnibodyStyle ? 0.055 : 0.08),
                    .init(color: .black, location: duoUnibodyStyle ? 0.85 : 0.90),
                    .init(color: .clear, location: duoUnibodyStyle ? 0.985 : 1.0)
                ], startPoint: .top, endPoint: .bottom)
            }
        }
    }
}

/// The shelf and its floating selection render the same rigid 3D box. Interpolating
/// `angle` recomputes every projected face smoothly without flashing an unrotated plane.
struct OneTapeSpatialCase: View, Animatable {
    let collection: MusicCollection
    let artwork: UIImage?
    var angle: Double
    var isCurrent = false
    var isPlaying = false
    var activeProgress: Double? = nil
    var sheenShift: CGFloat = 0
    var dimAmount: Double = 0

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    private var palette: OneTapeCasePalette { OneTapeCasePalette.cached(for: artwork) }

    var body: some View {
        let resolvedPalette = palette
        return GeometryReader { geometry in
            let projection = OneTapeCaseProjection(width: geometry.size.width, angle: angle)
            let faceSize = CGSize(width: projection.width, height: projection.height)
            let spineSize = CGSize(width: projection.width, height: projection.thickness)
            let frontShade = min(0.55, dimAmount + abs(sin(angle * .pi / 180)) * 0.14)
            let spineShade = min(0.45, dimAmount * 0.72)

            ZStack(alignment: .topLeading) {
                side(projection.left, isLeading: true, palette: resolvedPalette)
                side(projection.right, isLeading: false, palette: resolvedPalette)
                OneTapeCaseArtwork(
                    collection: collection,
                    artwork: artwork,
                    showsFront: projection.showsFront,
                    layout: .shelf,
                    compact: false,
                    isCurrent: isCurrent,
                    isPlaying: isPlaying,
                    activeProgress: activeProgress,
                    sheenShift: sheenShift,
                    precomputedPalette: resolvedPalette
                )
                .frame(width: faceSize.width, height: faceSize.height)
                .overlay(.black.opacity(frontShade))
                .drawingGroup(opaque: false)
                .projectionEffect(OneTapeCaseProjection.transform(size: faceSize,
                    corners: projection.showsFront ? projection.front : projection.back))
                .opacity(min(1, abs(cos(angle * .pi / 180)) * 1_000))

                OneTapeCaseSpine(
                    collection: collection,
                    artwork: artwork,
                    width: projection.width,
                    isCurrent: isCurrent,
                    activeProgress: activeProgress,
                    precomputedPalette: resolvedPalette
                )
                .frame(width: spineSize.width, height: spineSize.height)
                .overlay(.black.opacity(spineShade))
                .drawingGroup(opaque: false)
                .projectionEffect(OneTapeCaseProjection.transform(size: spineSize, corners: projection.spine))
                // SwiftUI can draw a singular projection as identity. Hide
                // the zero-area face so no unrotated spine flashes at 0°.
                .opacity(min(1, abs(sin(angle * .pi / 180)) * 1_000))
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 3D two-piece acrylic side walls tinted dynamically by the album cover's dominant hue,
    /// showing clear outer lid refraction, tinted inner tray body, and crisp light-piped edge bevels.
    private func side(_ points: [CGPoint], isLeading: Bool, palette: OneTapeCasePalette) -> some View {
        let opacity = max(0.50, 1.0 - dimAmount * 0.50)
        return ZStack {
            Path { path in
                path.addLines(points)
                path.closeSubpath()
            }
            .fill(
                LinearGradient(
                    stops: isLeading
                        ? [
                            .init(color: palette.caseSideHighlight.opacity(opacity * 0.85), location: 0.0),
                            .init(color: palette.caseSide.opacity(opacity), location: 0.18),
                            .init(color: palette.caseSideDeep.opacity(opacity), location: 0.78),
                            .init(color: palette.caseSide.opacity(opacity * 0.82), location: 1.0)
                        ]
                        : [
                            .init(color: palette.caseSideHighlight.opacity(opacity * 0.68), location: 0.0),
                            .init(color: palette.caseSide.opacity(opacity * 0.90), location: 0.22),
                            .init(color: palette.caseSideDeep.opacity(opacity * 0.96), location: 0.84),
                            .init(color: palette.caseSide.opacity(opacity * 0.74), location: 1.0)
                        ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            // Crisp translucent light-piped refraction rim along the 3D polystyrene corner
            Path { path in path.addLines(points); path.closeSubpath() }
                .stroke(
                    LinearGradient(
                        colors: [
                            .white.opacity(max(0.28, 0.72 * (1 - dimAmount * 0.55))),
                            palette.caseSideHighlight.opacity(max(0.22, 0.58 * (1 - dimAmount * 0.55)))
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.15
                )
        }
    }
}

private struct OneTapeCaseSpine: View {
    let collection: MusicCollection
    let artwork: UIImage?
    let width: CGFloat
    var isCurrent = false
    var activeProgress: Double? = nil
    var precomputedPalette: OneTapeCasePalette? = nil

    private var scale: CGFloat { width / 329.0 }
    private var spineHeight: CGFloat { 51.1 * scale }
    private var palette: OneTapeCasePalette { precomputedPalette ?? OneTapeCasePalette.cached(for: artwork) }
    private let accent = Color(red: 0.96, green: 0.36, blue: 0.16)

    var body: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2.5 * scale, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.caseSide, palette.caseSideDeep],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // J-card paper spine strip with leading color index tab.
            HStack(spacing: 0) {
                Rectangle()
                    .fill(isCurrent ? Color(red: 0.87, green: 0.55, blue: 0.25) : palette.accentStrip)
                    .frame(width: 9 * scale)
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [palette.paper, palette.paperShadow],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
            .padding(.horizontal, 12 * scale)
            .padding(.vertical, 3.5 * scale)

            paperGrain
                .frame(width: width * 0.52, height: spineHeight - 8 * scale)
                .padding(.leading, 24 * scale)

            HStack(alignment: .center, spacing: 10 * scale) {
                Text(collection.title.uppercased())
                    .font(.system(size: 14 * scale, weight: .bold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4 * scale)
                Text(collection.subtitle.uppercased())
                    .font(.system(size: 11 * scale, weight: .medium))
                    .foregroundStyle(palette.ink.opacity(0.62))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(.leading, 28 * scale)
            .padding(.trailing, 22 * scale)

            // Clear album-tinted polystyrene spine wall edge highlights.
            RoundedRectangle(cornerRadius: 2.5 * scale, style: .continuous)
                .strokeBorder(
                    isCurrent ? accent.opacity(0.85) : palette.caseSideHighlight.opacity(0.55),
                    lineWidth: (isCurrent ? 1.35 : 0.95) * scale
                )
            Rectangle()
                .fill(.white.opacity(0.20))
                .frame(height: max(0.6, 1.1 * scale))
                .padding(.horizontal, 5 * scale)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 2.2 * scale)

            if isCurrent, let progress = activeProgress {
                let clamped = min(1.0, max(0.03, progress))
                let railW = max(24, width - 30 * scale)
                ZStack(alignment: .leading) {
                    Capsule().fill(.black.opacity(0.45)).frame(width: railW, height: max(2.2, 3.4 * scale))
                    Capsule().fill(accent).frame(width: railW * clamped, height: max(2.2, 3.4 * scale))
                    Circle()
                        .fill(Color(red: 1.0, green: 0.48, blue: 0.22))
                        .frame(width: max(5, 7.2 * scale), height: max(5, 7.2 * scale))
                        .overlay { Circle().strokeBorder(.white.opacity(0.8), lineWidth: 0.7) }
                        .offset(x: max(0, railW * clamped - max(2.5, 3.6 * scale)))
                }
                .padding(.leading, 15 * scale)
                .padding(.bottom, 4.5 * scale)
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .frame(width: width, height: spineHeight)
    }

    private var paperGrain: some View {
        // Lightweight multi-stop paper sheen replaces per-frame 42-rect Canvas tessellation.
        LinearGradient(
            stops: [
                .init(color: .white.opacity(0.05), location: 0.0),
                .init(color: .clear, location: 0.28),
                .init(color: .white.opacity(0.04), location: 0.56),
                .init(color: .clear, location: 0.82),
                .init(color: .white.opacity(0.03), location: 1.0)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}
