import SwiftUI

/// Two-layer Cassette 1.0.8 customisation overlay:
/// - Layer 1: Live pure-black touch-to-customise carousel tray + right-edge `✓`
/// - Layer 2: Full-grid `OneTapeCustomizationView` presented when tapping `全部`
struct OneTapeCustomiseOverlay: View {
    @Binding var appearance: OneTapeAppearance
    @Binding var tab: OneTapeCustomizationTab
    let geometry: GeometryProxy
    let readout: OneTapePlaybackReadout
    var lyricsState: OneTapeLyricsState = .idle
    let cassetteReadout: OneTapeCassetteReadout
    let customPrint: OneTapeResolvedPrint?
    let drawings: [OneTapeCustomDrawing]
    let artworks: [OneTapeCustomArtwork]
    let thumbnailForDrawing: (OneTapeCustomDrawing) -> UIImage?
    let titleForDrawing: (OneTapeCustomDrawing) -> String
    let thumbnailForArtwork: (OneTapeCustomArtwork) -> UIImage?
    let titleForArtwork: (OneTapeCustomArtwork) -> String
    let visualization: AudioVisualizationSignal?
    let reducedMotion: Bool
    var hasLCD: Bool = true
    var isDuoOpen: Bool = false
    let onDone: () -> Void
    let onStudio: () -> Void
    let onStartNewDrawing: () -> Void
    let onStartHalftone: () -> Void
    let onEditDrawing: (OneTapeCustomDrawing) -> Void
    let onToggleInkMode: (OneTapeCustomDrawing) -> Void
    let onDeleteDrawing: (OneTapeCustomDrawing) -> Void
    let onEditArtwork: (OneTapeCustomArtwork) -> Void
    let onReprintArtwork: (OneTapeCustomArtwork) -> Void
    let onDeleteArtwork: (OneTapeCustomArtwork) -> Void
    let onGetPaper: () -> Void
    let onImportFromPhotos: () -> Void
    let onImportFromFiles: () -> Void

    @State private var showFullGrid = false

    private var sheetAnimation: Animation? {
        reducedMotion ? nil : .spring(response: 0.34, dampingFraction: 0.86)
    }

    var body: some View {
        ZStack {
            OneTapeCustomiseTrayView(
                appearance: $appearance,
                tab: $tab,
                drawings: drawings,
                artworks: artworks,
                thumbnailForDrawing: thumbnailForDrawing,
                titleForDrawing: titleForDrawing,
                thumbnailForArtwork: thumbnailForArtwork,
                titleForArtwork: titleForArtwork,
                safeAreaTop: geometry.safeAreaInsets.top,
                safeAreaBottom: geometry.safeAreaInsets.bottom,
                hasLCD: hasLCD,
                isDuoOpen: isDuoOpen,
                onOpenAll: { withAnimation(sheetAnimation) { showFullGrid = true } },
                onDone: {
                    showFullGrid = false
                    onDone()
                }
            )
            .zIndex(1)

            if showFullGrid {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(sheetAnimation) { showFullGrid = false }
                    }
                    .transition(.opacity)
                    .zIndex(1.5)

                fullGridSheet
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(2)
            }
        }
    }

    private var fullGridSheet: some View {
        let fullHeight = geometry.size.height + geometry.safeAreaInsets.top + geometry.safeAreaInsets.bottom
        let scale = min(geometry.size.width / 393, fullHeight / 852)
        let width = isDuoOpen
            ? min(geometry.size.width - 36, 460)
            : min(geometry.size.width - 20, 372 * scale)
        let top = isDuoOpen
            ? max(24, (geometry.size.height - min(geometry.size.height - 56, 620)) / 2)
            : max(0, (fullHeight - 852 * scale) / 2 + 84 * scale - geometry.safeAreaInsets.top)
        let height = isDuoOpen
            ? min(geometry.size.height - 56, 620)
            : min(690 * scale, geometry.size.height - top - 6)

        return OneTapeCustomizationView(
            appearance: $appearance,
            tab: $tab,
            readout: readout,
            lyricsState: lyricsState,
            cassetteReadout: cassetteReadout,
            customPrint: customPrint,
            drawings: drawings,
            artworks: artworks,
            thumbnailForDrawing: thumbnailForDrawing,
            titleForDrawing: titleForDrawing,
            thumbnailForArtwork: thumbnailForArtwork,
            titleForArtwork: titleForArtwork,
            visualization: visualization,
            onClose: { withAnimation(sheetAnimation) { showFullGrid = false } },
            onStudio: onStudio,
            onStartNewDrawing: onStartNewDrawing,
            onStartHalftone: onStartHalftone,
            onEditDrawing: onEditDrawing,
            onToggleInkMode: onToggleInkMode,
            onDeleteDrawing: onDeleteDrawing,
            onEditArtwork: onEditArtwork,
            onReprintArtwork: onReprintArtwork,
            onDeleteArtwork: onDeleteArtwork,
            onGetPaper: onGetPaper,
            onImportFromPhotos: onImportFromPhotos,
            onImportFromFiles: onImportFromFiles
        )
        .frame(width: width, height: height)
        .position(x: geometry.size.width / 2, y: top + height / 2)
    }
}

/// Pure catalog model building the ordered carousel entries and active ID for
/// each tab and contextual sub-mode of `OneTapeCustomiseTrayView`.
enum OneTapeCustomiseCarouselCatalog {
    enum BodySubMode: String, CaseIterable {
        case surface, paint
        var title: String { self == .surface ? "表面效果" : "喷漆" }
    }

    enum ReelSubMode: String, CaseIterable {
        case teeth, metalStyle, metalFinish
        var title: String {
            switch self {
            case .teeth: "齿轮"
            case .metalStyle: "盘型"
            case .metalFinish: "盘色"
            }
        }
    }

    struct Entry: Identifiable {
        let id: String
        let title: String
        let studioMarker: Bool
        let apply: (inout OneTapeAppearance) -> Void
    }

    static func entries(
        for tab: OneTapeCustomizationTab,
        appearance: OneTapeAppearance,
        bodySubMode: BodySubMode,
        reelSubMode: ReelSubMode,
        isDuoOpen: Bool = false,
        drawings: [OneTapeCustomDrawing],
        artworks: [OneTapeCustomArtwork],
        titleForDrawing: (OneTapeCustomDrawing) -> String,
        titleForArtwork: (OneTapeCustomArtwork) -> String
    ) -> [Entry] {
        switch tab {
        case .tape:
            let styles = OneTapeAppearance.TapeStyle.classicGroup
                + OneTapeAppearance.TapeStyle.bespoke
                + OneTapeAppearance.TapeStyle.retroGroup
            return styles.map { style in
                Entry(id: style.rawValue, title: style.customizationTitle, studioMarker: style != .classic) {
                    $0.selectTapeStyle(style)
                }
            }

        case .print:
            var list: [Entry] = [
                Entry(id: "print.brand", title: "品牌字", studioMarker: false) { $0.setBrandPrintVisible(true) },
                Entry(id: "print.blank", title: "无", studioMarker: false) {
                    $0.setBrandPrintVisible(false)
                    $0.doodleStyle = .none
                    $0.trackListEnabled = false
                },
                Entry(id: "print.trackList", title: "曲目表", studioMarker: true) { $0.setTrackListEnabled(true) }
            ]
            for drawing in drawings {
                list.append(Entry(
                    id: "drawing.\(drawing.id.uuidString)",
                    title: titleForDrawing(drawing),
                    studioMarker: true
                ) { $0.selectCustomDrawing(drawing.id) })
            }
            for art in artworks {
                list.append(Entry(
                    id: "artwork.\(art.id.uuidString)",
                    title: titleForArtwork(art),
                    studioMarker: true
                ) { $0.selectCustomArtwork(art.id) })
            }
            for doodle in OneTapeDoodleCatalog.supportedStyles(for: appearance.tapeStyle) where doodle != .none {
                list.append(Entry(
                    id: "doodle.\(doodle.rawValue)",
                    title: doodle.customizationTitle,
                    studioMarker: true
                ) { $0.selectIllustration(doodle) })
            }
            return list

        case .reel:
            switch reelSubMode {
            case .teeth:
                return OneTapeAppearance.ReelColor.allCases.map { color in
                    Entry(id: color.rawValue, title: color.accessibilityName, studioMarker: false) {
                        $0.reelColor = color
                    }
                }
            case .metalStyle:
                return OneTapeAppearance.ReelStyle.allCases.map { style in
                    Entry(id: style.rawValue, title: style.customizationTitle, studioMarker: style != .classic) {
                        $0.reelStyle = style
                    }
                }
            case .metalFinish:
                return OneTapeAppearance.ReelFinish.allCases.map { finish in
                    Entry(id: finish.rawValue, title: finish.customizationTitle, studioMarker: finish != .silver) {
                        $0.reelFinish = finish
                    }
                }
            }

        case .body:
            if isDuoOpen {
                return OneTapeDuoBoardColor.allCases.map { board in
                    Entry(id: "board.\(board.rawValue)", title: board.title, studioMarker: board != .original) {
                        $0.duoBoardColor = board
                    }
                }
            }
            if bodySubMode == .paint {
                return OneTapeAppearance.BodyColor.allCases.map { color in
                    Entry(id: color.rawValue, title: color.customizationTitle, studioMarker: color != .black) {
                        $0.selectBodyColor(color)
                    }
                }
            }
            let classics: [Entry] = [
                Entry(id: "style.black", title: "经典黑", studioMarker: false) { $0.selectBodyStyle(.black) },
                Entry(id: "style.graphite", title: "石墨钛灰", studioMarker: true) { $0.selectBodyStyle(.graphite) },
                Entry(id: "style.adaptive", title: "随曲配色", studioMarker: true) { $0.selectBodyStyle(.adaptive) },
                Entry(id: "style.cover", title: "专辑封面", studioMarker: true) { $0.selectBodyStyle(.cover) }
            ]
            let materials = OneTapeBodyMaterial.cassetteOriginals.map { mat in
                Entry(id: "mat.\(mat.rawValue)", title: mat.title, studioMarker: true) {
                    $0.selectBodyMaterial(mat)
                }
            }
            return classics + materials

        case .screen:
            return OneTapeScreenAvailability.selectableStyles.map { style in
                Entry(id: style.rawValue, title: style.customizationTitle,
                      studioMarker: style.requiresStudioPass) {
                    $0.screenStyle = style
                }
            }
        }
    }

    static func selectedID(
        for tab: OneTapeCustomizationTab,
        appearance: OneTapeAppearance,
        bodySubMode: BodySubMode,
        reelSubMode: ReelSubMode,
        isDuoOpen: Bool = false
    ) -> String {
        switch tab {
        case .tape:
            return appearance.tapeStyle.rawValue
        case .print:
            if let id = appearance.customDrawingID { return "drawing.\(id.uuidString)" }
            if let id = appearance.customArtworkID { return "artwork.\(id.uuidString)" }
            if appearance.trackListEnabled { return "print.trackList" }
            if appearance.doodleStyle != .none { return "doodle.\(appearance.doodleStyle.rawValue)" }
            return appearance.printStyle == .brand ? "print.brand" : "print.blank"
        case .reel:
            switch reelSubMode {
            case .teeth: return (appearance.reelColor ?? .white).rawValue
            case .metalStyle: return appearance.reelStyle.rawValue
            case .metalFinish: return appearance.reelFinish.rawValue
            }
        case .body:
            if isDuoOpen { return "board.\(appearance.duoBoardColor.rawValue)" }
            if bodySubMode == .paint { return appearance.bodyColor.rawValue }
            if let mat = appearance.bodyMaterial { return "mat.\(mat.rawValue)" }
            return "style.\(appearance.bodyStyle.rawValue)"
        case .screen:
            return appearance.screenStyle.resolvedStyle.rawValue
        }
    }
}
