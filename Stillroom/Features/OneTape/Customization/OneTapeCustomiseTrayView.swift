import SwiftUI
import UIKit

/// Layer-1 Cassette 1.0.8 touch-to-customise overlay:
/// - Floating Liquid Glass `✓` Done button on the upper camera stage's trailing edge
/// - Pure-black studio tray at the bottom with Title + Counter + `全部` full-catalog trigger
/// - Centered snap-scrolling horizontal carousel (cards or circular swatches)
/// - Contextual sub-mode capsule (`表面效果 | 喷漆` on Body, `齿轮 | 盘型 | 盘色` on Clear Reel)
/// - Floating 5-icon Liquid Glass hardware switcher bar safely above the Home indicator.
struct OneTapeCustomiseTrayView: View {
    @Binding var appearance: OneTapeAppearance
    @Binding var tab: OneTapeCustomizationTab
    var drawings: [OneTapeCustomDrawing] = []
    var artworks: [OneTapeCustomArtwork] = []
    var thumbnailForDrawing: (OneTapeCustomDrawing) -> UIImage? = { _ in nil }
    var titleForDrawing: (OneTapeCustomDrawing) -> String = { _ in "画作" }
    var thumbnailForArtwork: (OneTapeCustomArtwork) -> UIImage? = { _ in nil }
    var titleForArtwork: (OneTapeCustomArtwork) -> String = { _ in "照片" }
    let safeAreaTop: CGFloat
    let safeAreaBottom: CGFloat
    var hasLCD: Bool = true
    var isDuoOpen: Bool = false
    var readout: OneTapePlaybackReadout = .empty
    var lyricsState: OneTapeLyricsState = .idle
    var visualization: AudioVisualizationSignal? = nil
    var artworkColor: OneTapeTransportMaterial.RGB? = nil
    let onOpenAll: () -> Void
    let onDone: () -> Void

    private typealias BodySubMode = OneTapeCustomiseCarouselCatalog.BodySubMode
    private typealias ReelSubMode = OneTapeCustomiseCarouselCatalog.ReelSubMode
    private typealias CarouselEntry = OneTapeCustomiseCarouselCatalog.Entry

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var switcherNS
    @Namespace private var subModeNS
    @State private var bodySubMode: BodySubMode = .surface
    @State private var reelSubMode: ReelSubMode = .teeth
    @State private var centeredID: String?
    @State private var suppressScrollApply = false
    @State private var scrollApplyTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { proxy in
            if isDuoOpen {
                duoLeftPaneBody(size: proxy.size)
            } else {
                let trayHeight = proxy.size.height * (1.0 - OneTapeCustomiseCameraPose.stageHeightFraction)
                ZStack(alignment: .bottom) {
                    // Pure-black bottom studio carousel tray + floating 5-icon switcher bar.
                    VStack(spacing: 0) {
                        headerRow
                            .padding(.horizontal, 22)
                            .padding(.top, 10)

                        Spacer(minLength: 6)

                        carouselStrip(containerWidth: proxy.size.width)
                            .frame(height: 82)

                        if showsSubModeBar {
                            subModeBar
                                .padding(.top, 10)
                        } else {
                            Spacer(minLength: 10)
                        }

                        Spacer(minLength: 8)

                        bottomSwitcherBar
                            .padding(.horizontal, 24)
                            .padding(.bottom, max(12, safeAreaBottom + 4))
                    }
                    .frame(width: proxy.size.width, height: max(254, trayHeight))
                    .background(Color.black)
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottom)
                .overlay(alignment: .topTrailing) {
                    doneButton
                        .padding(.trailing, 18)
                        .padding(.top, max(safeAreaTop + 48, 96))
                }
            }
        }
        .ignoresSafeArea(.container)
        .preferredColorScheme(.dark)
        .onAppear {
            syncSubModesFromAppearance()
            syncCarouselToAppearance(animated: false)
        }
        .onChange(of: tab) { _, _ in
            syncSubModesFromAppearance()
            syncCarouselToAppearance(animated: false)
        }
        .onChange(of: bodySubMode) { _, _ in
            syncCarouselToAppearance(animated: false)
        }
        .onChange(of: reelSubMode) { _, _ in
            syncCarouselToAppearance(animated: false)
        }
        .onChange(of: appearance) { _, _ in
            let expected = currentSelectedID
            if centeredID != expected, scrollApplyTask == nil {
                syncCarouselToAppearance(animated: !reduceMotion)
            }
        }
        .onDisappear {
            scrollApplyTask?.cancel()
            scrollApplyTask = nil
        }
    }

    // MARK: - Duo Left-Pane Studio Customiser

    private func duoLeftPaneBody(size: CGSize) -> some View {
        let items = activeEntries
        let selectedIndex = items.firstIndex(where: { $0.id == displaySelectedID }) ?? 0
        let activeTitle = items.indices.contains(selectedIndex) ? items[selectedIndex].title : ""
        let compactHeight = size.height < 430

        return VStack(spacing: 0) {
            // Top bar: tab title + All catalog pill + Done button
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("自定义 · \(tab.title)")
                        .font(.custom("GeistMono-Regular", size: 9.5))
                        .tracking(1.0)
                        .foregroundStyle(Color(red: 0.96, green: 0.44, blue: 0.18))
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(activeTitle)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white.opacity(0.95))
                            .lineLimit(1)
                        if !items.isEmpty {
                            Text("\(selectedIndex + 1)/\(items.count)")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white.opacity(0.42))
                        }
                    }
                }
                Spacer(minLength: 6)
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
                    onOpenAll()
                } label: {
                    Text("全部")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.90))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.11), in: Capsule())
                        .overlay { Capsule().strokeBorder(.white.opacity(0.10), lineWidth: 0.6) }
                }
                .buttonStyle(OneTapeDockPressStyle())
                .accessibilityIdentifier("customization.all")

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.72)
                    onDone()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Color(red: 0.95, green: 0.42, blue: 0.16), in: Circle())
                }
                .buttonStyle(OneTapeDockPressStyle())
                .accessibilityLabel("完成自定义")
                .accessibilityIdentifier("customization.done")
            }
            .padding(.horizontal, 16)
            .padding(.top, max(12, safeAreaTop))
            .padding(.bottom, compactHeight ? 4 : 8)

            // Live contextual preview stage (shows full OneTapeDisplay on Screen tab)
            Group {
                if tab == .screen {
                    GeometryReader { geo in
                        let scale = min((geo.size.width - 24) / 264.39, (geo.size.height - 12) / 165.63)
                        let w = max(120, 264.39 * scale)
                        let h = max(75, 165.63 * scale)
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color(white: 0.05))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(.white.opacity(0.15), lineWidth: 1)
                                }
                                .shadow(color: .black.opacity(0.55), radius: 14, y: 6)

                            OneTapeDisplay(
                                style: appearance.screenStyle,
                                readout: readout,
                                lyricsState: lyricsState,
                                visualization: visualization,
                                quarterTurns: 0,
                                lcdMaterial: OneTapeLCDMaterial(appearance: appearance, artworkColor: artworkColor),
                                isPreview: true
                            )
                            .scaleEffect(scale * 0.92)
                            .frame(width: w * 0.92, height: h * 0.92)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .frame(width: w, height: h)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(maxHeight: compactHeight ? 118 : 220)
                } else if !compactHeight {
                    VStack(spacing: 8) {
                        Image(systemName: iconName(for: tab))
                            .font(.system(size: 26, weight: .light))
                            .foregroundStyle(.white.opacity(0.72))
                        Text("整机外观实时预览中")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.88))
                        Text("直接轻点周围一体机身、右侧磁带仓或双滚轮，可随时切到对应自定义部位。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.46))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 22)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(white: 0.06).opacity(0.86))
                            .overlay {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(.white.opacity(0.08), lineWidth: 0.8)
                            }
                    )
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                } else {
                    Spacer(minLength: 4)
                }
            }
            .frame(maxHeight: .infinity)

            // Carousel + Sub-Mode bar + 5-Icon Hardware Switcher
            VStack(spacing: compactHeight ? 7 : 10) {
                carouselStrip(containerWidth: size.width)
                    .frame(height: 82)

                if showsSubModeBar {
                    subModeBar
                }

                bottomSwitcherBar
                    .padding(.horizontal, 14)
                    .padding(.bottom, max(12, safeAreaBottom + 4))
            }
            .padding(.top, compactHeight ? 4 : 8)
        }
        .frame(width: size.width, height: size.height)
        .background(Color.clear)
    }

    // MARK: - Top Floating Done Button

    private var doneButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.72)
            onDone()
        } label: {
            Image(systemName: "checkmark")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .frame(width: 44, height: 44)
                .modifier(OneTapeGlassSurface(shape: Circle()))
                .contentShape(Circle())
        }
        .buttonStyle(OneTapeDockPressStyle())
        .accessibilityLabel("完成自定义")
        .accessibilityIdentifier("customization.done")
    }

    // MARK: - Header (Active Title + Index Counter + 全部)

    private var displaySelectedID: String {
        centeredID ?? currentSelectedID
    }

    private var headerRow: some View {
        let items = activeEntries
        let selectedIndex = items.firstIndex(where: { $0.id == displaySelectedID }) ?? 0
        let activeTitle = items.indices.contains(selectedIndex) ? items[selectedIndex].title : ""

        return HStack(alignment: .center, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(activeTitle)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.95))
                    .lineLimit(1)
                if !items.isEmpty {
                    Text("\(selectedIndex + 1)/\(items.count)")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.42))
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: activeTitle)

            Spacer(minLength: 10)

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
                onOpenAll()
            } label: {
                Text("全部")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.88))
                    .padding(.horizontal, 15)
                    .padding(.vertical, 7)
                    .background(.white.opacity(0.11), in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(.white.opacity(0.08), lineWidth: 0.6)
                    }
                    .frame(minHeight: 34)
                    .contentShape(Capsule())
            }
            .buttonStyle(OneTapeDockPressStyle())
            .accessibilityLabel("查看全部自定义样式")
            .accessibilityIdentifier("customization.all")
        }
    }

    // MARK: - Centered Snap Horizontal Carousel

    private var isSwatchCarousel: Bool {
        (tab == .reel && (reelSubMode == .teeth || reelSubMode == .metalFinish))
            || (tab == .body && bodySubMode == .paint)
    }

    private func carouselStrip(containerWidth: CGFloat) -> some View {
        let items = activeEntries
        let itemWidth: CGFloat = isSwatchCarousel ? 62 : 116
        let sideMargin = max(16, (containerWidth - itemWidth) / 2)
        let selected = displaySelectedID

        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: isSwatchCarousel ? 8 : 10) {
                ForEach(items) { entry in
                    Button {
                        selectEntry(entry, scrollToCenter: true)
                    } label: {
                        carouselVisual(for: entry, isSelected: entry.id == selected)
                    }
                    .buttonStyle(.plain)
                    .id(entry.id)
                    .accessibilityLabel(entry.title)
                    .accessibilityAddTraits(entry.id == selected ? [.isSelected] : [])
                    .accessibilityIdentifier("customization.carousel.\(entry.id)")
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, sideMargin, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $centeredID, anchor: .center)
        .onChange(of: centeredID) { _, newID in
            guard !suppressScrollApply, let newID,
                  newID != currentSelectedID,
                  let match = activeEntries.first(where: { $0.id == newID }) else { return }
            // Keep flicking at full frame rate: haptic & white frame update immediately,
            // while heavy live Metal/shell swaps coalesce across rapid mid-flick ticks.
            UISelectionFeedbackGenerator().selectionChanged()
            scrollApplyTask?.cancel()
            scrollApplyTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(55))
                guard !Task.isCancelled else { return }
                scrollApplyTask = nil
                applyEntry(match, haptic: false)
            }
        }
    }

    @ViewBuilder
    private func carouselVisual(for entry: CarouselEntry, isSelected: Bool) -> some View {
        switch tab {
        case .tape:
            if let style = OneTapeAppearance.TapeStyle(rawValue: entry.id) {
                OneTapeCarouselCardFrame(selected: isSelected, studioMarker: entry.studioMarker, width: 108, height: 68) {
                    OneTapeCarouselTapeCard(
                        style: style,
                        reelColor: appearance.reelColor,
                        reelStyle: appearance.reelStyle,
                        reelFinish: appearance.reelFinish
                    )
                }
            }

        case .print:
            OneTapeCarouselCardFrame(selected: isSelected, studioMarker: entry.studioMarker, width: 108, height: 68) {
                printCardContent(for: entry.id)
            }

        case .reel:
            switch reelSubMode {
            case .teeth:
                if let color = OneTapeAppearance.ReelColor(rawValue: entry.id) {
                    OneTapeCarouselColorSwatch(
                        highlight: color.highlightColor,
                        fill: color.swatchColor,
                        shadow: color.shadowColor,
                        selected: isSelected,
                        studioMarker: false
                    )
                }
            case .metalStyle:
                if let style = OneTapeAppearance.ReelStyle(rawValue: entry.id) {
                    OneTapeCarouselCardFrame(selected: isSelected, studioMarker: entry.studioMarker, width: 108, height: 68) {
                        OneTapeCarouselMetalStyleCard(
                            style: style,
                            finish: appearance.reelFinish,
                            gearColor: appearance.reelColor
                        )
                    }
                }
            case .metalFinish:
                if let finish = OneTapeAppearance.ReelFinish(rawValue: entry.id) {
                    OneTapeCarouselColorSwatch(
                        highlight: finish.brightColor,
                        fill: finish.midColor,
                        shadow: finish.deepColor,
                        selected: isSelected,
                        studioMarker: entry.studioMarker
                    )
                }
            }

        case .body:
            if bodySubMode == .paint, let color = OneTapeAppearance.BodyColor(rawValue: entry.id) {
                let base = color.swiftUIColor
                OneTapeCarouselColorSwatch(
                    highlight: base.opacity(0.95),
                    fill: base,
                    shadow: .black.opacity(0.45),
                    selected: isSelected,
                    studioMarker: entry.studioMarker
                )
            } else {
                OneTapeCarouselCardFrame(selected: isSelected, studioMarker: entry.studioMarker, width: 108, height: 68) {
                    bodyDeckCardContent(for: entry.id)
                }
            }

        case .screen:
            if let style = OneTapeAppearance.ScreenStyle(rawValue: entry.id) {
                OneTapeCarouselCardFrame(selected: isSelected, studioMarker: entry.studioMarker, width: 108, height: 66) {
                    OneTapeCarouselScreenCard(style: style)
                }
            }
        }
    }

    // MARK: - Sub-Mode Capsule (Body: 表面效果 | 喷漆, Clear Reel: 齿轮 | 盘型 | 盘色)

    private var showsSubModeBar: Bool {
        tab == .body || (tab == .reel && appearance.tapeStyle.showsExposedMetalReels)
    }

    @ViewBuilder
    private var subModeBar: some View {
        if tab == .body {
            HStack(spacing: 2) {
                ForEach(BodySubMode.allCases, id: \.self) { mode in
                    subModeButton(title: mode.title, active: bodySubMode == mode) {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.84)) {
                            bodySubMode = mode
                        }
                    }
                }
            }
            .padding(3)
            .background(.white.opacity(0.10), in: Capsule())
            .overlay { Capsule().strokeBorder(.white.opacity(0.08), lineWidth: 0.6) }
        } else if tab == .reel, appearance.tapeStyle.showsExposedMetalReels {
            HStack(spacing: 2) {
                ForEach(ReelSubMode.allCases, id: \.self) { mode in
                    subModeButton(title: mode.title, active: reelSubMode == mode) {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.84)) {
                            reelSubMode = mode
                        }
                    }
                }
            }
            .padding(3)
            .background(.white.opacity(0.10), in: Capsule())
            .overlay { Capsule().strokeBorder(.white.opacity(0.08), lineWidth: 0.6) }
        }
    }

    private func subModeButton(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            action()
        } label: {
            Text(title)
                .font(.system(size: 12, weight: active ? .semibold : .medium))
                .foregroundStyle(.white.opacity(active ? 0.96 : 0.56))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background {
                    if active {
                        Capsule()
                            .fill(.white.opacity(0.18))
                            .matchedGeometryEffect(id: "subMode", in: subModeNS)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bottom 5-Icon Liquid Glass Hardware Switcher Bar

    private var visibleTabs: [OneTapeCustomizationTab] {
        hasLCD ? OneTapeCustomizationTab.allCases : OneTapeCustomizationTab.allCases.filter { $0 != .screen }
    }

    private var bottomSwitcherBar: some View {
        HStack(spacing: 0) {
            ForEach(visibleTabs) { item in
                let active = tab == item
                Button {
                    guard tab != item else { return }
                    UISelectionFeedbackGenerator().selectionChanged()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.84)) {
                        tab = item
                    }
                } label: {
                    Image(systemName: iconName(for: item))
                        .font(.system(size: 18, weight: active ? .semibold : .regular))
                        .foregroundStyle(.white.opacity(active ? 0.96 : 0.48))
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background {
                            if active {
                                Capsule()
                                    .fill(.white.opacity(0.18))
                                    .overlay {
                                        Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.6)
                                    }
                                    .matchedGeometryEffect(id: "switcherTab", in: switcherNS)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(active ? [.isSelected] : [])
                .accessibilityIdentifier("customization.tab.\(item.rawValue)")
            }
        }
        .padding(5)
        .frame(height: 50)
        .modifier(OneTapeGlassSurface(shape: Capsule()))
    }

    private func iconName(for tab: OneTapeCustomizationTab) -> String {
        switch tab {
        case .tape: "recordingtape"
        case .print: "scribble.variable"
        case .reel: "circle.circle"
        case .body: "rectangle"
        case .screen: "rectangle.inset.filled"
        }
    }

    // MARK: - Catalog Entries & Selection Sync

    private var activeEntries: [CarouselEntry] {
        OneTapeCustomiseCarouselCatalog.entries(
            for: tab,
            appearance: appearance,
            bodySubMode: bodySubMode,
            reelSubMode: reelSubMode,
            isDuoOpen: isDuoOpen,
            drawings: drawings,
            artworks: artworks,
            titleForDrawing: titleForDrawing,
            titleForArtwork: titleForArtwork
        )
    }

    private var currentSelectedID: String {
        OneTapeCustomiseCarouselCatalog.selectedID(
            for: tab,
            appearance: appearance,
            bodySubMode: bodySubMode,
            reelSubMode: reelSubMode,
            isDuoOpen: isDuoOpen
        )
    }

    private func selectEntry(_ entry: CarouselEntry, scrollToCenter: Bool) {
        scrollApplyTask?.cancel()
        scrollApplyTask = nil
        applyEntry(entry, haptic: true)
        if scrollToCenter {
            suppressScrollApply = true
            withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.84)) {
                centeredID = entry.id
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                suppressScrollApply = false
            }
        }
    }

    private func applyEntry(_ entry: CarouselEntry, haptic: Bool) {
        if haptic { UISelectionFeedbackGenerator().selectionChanged() }
        var next = appearance
        entry.apply(&next)
        if next != appearance {
            appearance = next
        }
    }

    private func syncSubModesFromAppearance() {
        scrollApplyTask?.cancel()
        scrollApplyTask = nil
        if tab == .body {
            bodySubMode = (appearance.bodyMaterial == nil && appearance.bodyStyle == .black && appearance.bodyColor != .black)
                ? .paint : .surface
        }
        if tab == .reel, !appearance.tapeStyle.showsExposedMetalReels {
            reelSubMode = .teeth
        }
    }

    private func syncCarouselToAppearance(animated: Bool) {
        scrollApplyTask?.cancel()
        scrollApplyTask = nil
        let target = currentSelectedID
        suppressScrollApply = true
        if animated {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                centeredID = target
            }
        } else {
            centeredID = target
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            suppressScrollApply = false
        }
    }

    @ViewBuilder
    private func printCardContent(for id: String) -> some View {
        if id == "print.brand" {
            OneTapeCarouselPrintCard(kind: .brand)
        } else if id == "print.blank" {
            OneTapeCarouselPrintCard(kind: .blank)
        } else if id == "print.trackList" {
            OneTapeCarouselPrintCard(kind: .trackList)
        } else if id.hasPrefix("doodle."),
                  let doodle = OneTapeAppearance.DoodleStyle(rawValue: String(id.dropFirst("doodle.".count))) {
            OneTapeCarouselPrintCard(kind: .doodle(doodle))
        } else if id.hasPrefix("drawing."),
                  let uuid = UUID(uuidString: String(id.dropFirst("drawing.".count))),
                  let drawing = drawings.first(where: { $0.id == uuid }) {
            OneTapeCarouselPrintCard(kind: .drawing(uuid), previewImage: thumbnailForDrawing(drawing))
        } else if id.hasPrefix("artwork."),
                  let uuid = UUID(uuidString: String(id.dropFirst("artwork.".count))),
                  let art = artworks.first(where: { $0.id == uuid }) {
            OneTapeCarouselPrintCard(kind: .artwork(uuid), previewImage: thumbnailForArtwork(art))
        } else {
            OneTapeCarouselPrintCard(kind: .blank)
        }
    }

    @ViewBuilder
    private func bodyDeckCardContent(for id: String) -> some View {
        if id.hasPrefix("mat."),
           let mat = OneTapeBodyMaterial(rawValue: String(id.dropFirst("mat.".count))) {
            OneTapeCarouselBodyDeckCard(bodyStyle: nil, material: mat)
        } else if id.hasPrefix("style."),
                  let style = OneTapeAppearance.BodyStyle(rawValue: String(id.dropFirst("style.".count))) {
            OneTapeCarouselBodyDeckCard(bodyStyle: style, material: nil)
        } else {
            OneTapeCarouselBodyDeckCard(bodyStyle: .black, material: nil)
        }
    }
}
