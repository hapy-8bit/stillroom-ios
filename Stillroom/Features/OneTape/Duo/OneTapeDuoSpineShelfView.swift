import SwiftUI
import UIKit

/// Active content mode inside the left companion pane on unfolded iPhone Duo.
enum OneTapeDuoLeftMode: String, CaseIterable, Identifiable, Sendable {
    case shelf
    case display
    case lyrics

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shelf: "磁带架"
        case .display: "副屏"
        case .lyrics: "歌词"
        }
    }
}

/// Top navigation bar shared across the left companion stage on unfolded iPhone Duo.
/// Houses the segmented mode capsule (`磁带架 | 副屏 | 歌词`), inline search expansion
/// when browsing the spine shelf, and 1-tap Insights / Import micro controls.
struct OneTapeDuoLeftHeaderBar: View {
    @Binding var mode: OneTapeDuoLeftMode
    @Binding var isSearching: Bool
    @Binding var searchQuery: String
    let showPlaylistToggle: Bool
    @Binding var showPlaylists: Bool
    var isLightChassis: Bool = false
    let onInsights: () -> Void
    let onImport: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var modeNS
    @FocusState private var searchFocused: Bool

    private var primaryInk: Color {
        isLightChassis ? Color(white: 0.14) : Color(white: 0.94)
    }

    private var secondaryInk: Color {
        isLightChassis ? Color(white: 0.34) : Color.white.opacity(0.54)
    }

    private var hardwarePillFill: LinearGradient {
        LinearGradient(
            colors: isLightChassis
                ? [Color(white: 0.95).opacity(0.92), Color(white: 0.84).opacity(0.92)]
                : [Color(white: 0.16).opacity(0.92), Color(white: 0.09).opacity(0.94)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var hardwareBorderColor: Color {
        isLightChassis ? Color.black.opacity(0.16) : Color.white.opacity(0.15)
    }

    private var hardwareShadowColor: Color {
        Color.black.opacity(isLightChassis ? 0.16 : 0.44)
    }

    var body: some View {
        HStack(spacing: 8) {
            if isSearching && mode == .shelf {
                searchField
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            } else {
                modeSegmentedPill
                if mode == .shelf && showPlaylistToggle {
                    playlistToggleChip
                }
                Spacer(minLength: 4)
                if mode == .shelf {
                    circleButton(
                        systemName: "magnifyingglass",
                        label: "搜索磁带",
                        identifier: "duoShelf.search"
                    ) {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.86)) {
                            isSearching = true
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                            searchFocused = true
                        }
                    }
                }
                circleButton(
                    systemName: "chart.bar.fill",
                    label: "听歌洞察",
                    identifier: "duoShelf.insights",
                    action: onInsights
                )
                circleButton(
                    systemName: "plus",
                    label: "导入或连接音乐",
                    identifier: "duoShelf.import",
                    action: onImport
                )
            }
        }
        .frame(height: 40)
        .onChange(of: mode) { _, newMode in
            if newMode != .shelf && isSearching {
                searchFocused = false
                isSearching = false
                searchQuery = ""
            }
        }
    }

    private var modeSegmentedPill: some View {
        HStack(spacing: 2) {
            ForEach(OneTapeDuoLeftMode.allCases) { item in
                let selected = mode == item
                Button {
                    guard mode != item else { return }
                    UISelectionFeedbackGenerator().selectionChanged()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.84)) {
                        mode = item
                    }
                } label: {
                    Text(item.title)
                        .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? primaryInk : secondaryInk)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(isLightChassis ? Color.black.opacity(0.10) : Color.white.opacity(0.17))
                                    .overlay {
                                        Capsule().strokeBorder(
                                            isLightChassis ? Color.black.opacity(0.12) : Color.white.opacity(0.18),
                                            lineWidth: 0.65
                                        )
                                    }
                                    .matchedGeometryEffect(id: "duoLeftMode", in: modeNS)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("duoLeft.mode.\(item.rawValue)")
                .accessibilityAddTraits(selected ? [.isSelected] : [])
            }
        }
        .padding(3)
        .background(hardwarePillFill, in: Capsule())
        .overlay {
            Capsule().strokeBorder(hardwareBorderColor, lineWidth: 0.75)
        }
        .shadow(color: hardwareShadowColor, radius: 3, y: 1.5)
    }

    private var playlistToggleChip: some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                showPlaylists.toggle()
            }
        } label: {
            Text(showPlaylists ? "歌单" : "专辑")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(primaryInk.opacity(0.86))
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(hardwarePillFill, in: Capsule())
                .overlay {
                    Capsule().strokeBorder(hardwareBorderColor, lineWidth: 0.75)
                }
                .shadow(color: hardwareShadowColor, radius: 3, y: 1.5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(showPlaylists ? "切换回专辑磁带架" : "切换到播放列表")
        .accessibilityIdentifier("duoShelf.sectionToggle")
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(secondaryInk)
            TextField("搜索专辑或艺人", text: $searchQuery)
                .font(.system(size: 14))
                .foregroundStyle(primaryInk)
                .focused($searchFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit { searchFocused = false }
                .accessibilityIdentifier("duoShelf.searchField")
            Button {
                searchFocused = false
                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                    searchQuery = ""
                    isSearching = false
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(primaryInk.opacity(0.85))
                    .frame(width: 24, height: 24)
                    .background(isLightChassis ? Color.black.opacity(0.10) : Color.white.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭搜索")
            .accessibilityIdentifier("duoShelf.closeSearch")
        }
        .padding(.leading, 14)
        .padding(.trailing, 7)
        .frame(height: 36)
        .background(hardwarePillFill, in: Capsule())
        .overlay {
            Capsule().strokeBorder(hardwareBorderColor, lineWidth: 0.75)
        }
        .shadow(color: hardwareShadowColor, radius: 3, y: 1.5)
    }

    private func circleButton(
        systemName: String,
        label: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(primaryInk.opacity(0.86))
                .frame(width: 34, height: 34)
                .background(hardwarePillFill, in: Circle())
                .overlay {
                    Circle().strokeBorder(hardwareBorderColor, lineWidth: 0.75)
                }
                .shadow(color: hardwareShadowColor, radius: 3, y: 1.5)
                .contentShape(Circle())
        }
        .buttonStyle(OneTapeDockPressStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

/// Vertical rack of photorealistic horizontal cassette jewel-case spines inside
/// the left companion pane (`tape · tape` Surface Duo interaction blueprint):
/// - ~8-9 stacked horizontal acrylic spines per viewport
/// - Square cover art inset on left + `OneTapeCasePalette`-tinted J-card spine band
/// - Live Braun red-orange playback progress bar + playhead dot directly on the active spine
/// - Captures tapped spine geometry in `"duoLeftStage"` for 3D upright pop-out inspection.
struct OneTapeDuoSpineShelfView: View {
    let collections: [MusicCollection]
    let artworks: [String: UIImage]
    let currentCollectionID: String?
    let inspectedCollectionID: String?
    let isPlaying: Bool
    let tapeProgress: Double
    let searchQuery: String
    let isEmptyLibrary: Bool
    let onInspect: (MusicCollection, CGRect) -> Void
    let onLoadArtwork: (MusicCollection) -> Void
    let onImport: () -> Void

    private let spineHeight: CGFloat = 65

    var body: some View {
        if collections.isEmpty {
            emptyRack
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                Group {
                    if collections.count <= 24 {
                        VStack(spacing: 5.5) {
                            spineRows
                        }
                    } else {
                        LazyVStack(spacing: 5.5) {
                            spineRows
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.top, 10)
                .padding(.bottom, 14)
            }
            .accessibilityIdentifier("duoShelf.list")
        }
    }

    @ViewBuilder
    private var spineRows: some View {
        ForEach(collections) { collection in
            let isActive = collection.id == currentCollectionID
            let isPopped = collection.id == inspectedCollectionID
            OneTapeDuoSpineRow(
                collection: collection,
                artwork: artworks[collection.id],
                height: spineHeight,
                isCurrent: isActive,
                isPlaying: isActive && isPlaying,
                progress: isActive ? tapeProgress : 0,
                isPoppedOut: isPopped,
                onTap: { rect in onInspect(collection, rect) }
            )
            .onAppear { onLoadArtwork(collection) }
        }
    }

    private var emptyRack: some View {
        VStack(spacing: 14) {
            Image(systemName: searchQuery.isEmpty ? "recordingtape" : "magnifyingglass")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.white.opacity(0.32))
            Text(searchQuery.isEmpty ? "磁带架还是空的" : "没有找到匹配的磁带")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white.opacity(0.82))
            Text(searchQuery.isEmpty
                 ? "导入本地音乐或连接 Navidrome，磁带盒会在这里排成一列。"
                 : "试试换一个专辑或艺人关键词。")
                .font(.system(size: 12.5))
                .foregroundStyle(.white.opacity(0.45))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 34)

            if isEmptyLibrary {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.72)
                    onImport()
                } label: {
                    Label("导入或连接音乐", systemImage: "plus")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color(red: 0.96, green: 0.45, blue: 0.18), in: Capsule())
                }
                .buttonStyle(OneTapeDockPressStyle())
                .padding(.top, 4)
                .accessibilityIdentifier("duoShelf.emptyImport")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Single horizontal cassette jewel-case spine with realistic polystyrene bevels,
/// J-card fold tint, and an embedded active Braun red-orange playback progress bar.
private struct OneTapeDuoSpineRow: View {
    let collection: MusicCollection
    let artwork: UIImage?
    let height: CGFloat
    let isCurrent: Bool
    let isPlaying: Bool
    let progress: Double
    let isPoppedOut: Bool
    let onTap: (CGRect) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let accent = Color(red: 0.96, green: 0.34, blue: 0.16)

    private var palette: OneTapeCasePalette {
        OneTapeCasePalette(artwork: artwork)
    }

    private var formatBadge: String {
        let mins = collection.duration / 60.0
        if mins <= 0 { return "C60" }
        if mins <= 46 { return "C46" }
        if mins <= 62 { return "C60" }
        if mins <= 92 { return "C90" }
        return "C120"
    }

    var body: some View {
        GeometryReader { geo in
            let rect = geo.frame(in: .named("duoLeftStage"))
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.72)
                onTap(rect)
            } label: {
                spineBody(width: geo.size.width)
            }
            .buttonStyle(SpinePressStyle())
            .accessibilityLabel("\(collection.title)，\(collection.subtitle)\(isCurrent ? "，当前在播磁带" : "")")
            .accessibilityHint("轻点取出磁带盒查看封面与曲目")
            .accessibilityIdentifier("duoShelf.spine.\(collection.id)")
        }
        .frame(height: height)
        .opacity(isPoppedOut ? 0.20 : 1.0)
        .scaleEffect(isPoppedOut ? 0.97 : 1.0)
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84), value: isPoppedOut)
    }

    private func spineBody(width: CGFloat) -> some View {
        let artSide = height - 8
        let cornerRadius: CGFloat = 6.5

        return ZStack(alignment: .bottomLeading) {
            // Base jewel-case plastic shell + J-card spine band
            HStack(spacing: 0) {
                // Left molded acrylic lip + square album art window
                ZStack {
                    if let artwork {
                        Image(uiImage: artwork)
                            .resizable()
                            .scaledToFill()
                    } else {
                        palette.paperShadow
                        Image(systemName: "recordingtape")
                            .font(.system(size: 18, weight: .regular))
                            .foregroundStyle(palette.ink.opacity(0.36))
                    }
                }
                .frame(width: artSide, height: artSide)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
                .padding(.leading, 5)
                .padding(.vertical, 4)

                // J-card fold crease shadow/highlight
                HStack(spacing: 0) {
                    Rectangle().fill(.black.opacity(0.28)).frame(width: 1)
                    Rectangle().fill(.white.opacity(0.18)).frame(width: 0.8)
                }
                .padding(.vertical, 4)
                .padding(.leading, 4)

                // Main horizontal spine paper strip
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(collection.title)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(palette.ink)
                            .lineLimit(1)

                        Text(collection.subtitle.isEmpty ? "未知艺人" : collection.subtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.ink.opacity(0.66))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 3) {
                        if isCurrent {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(accent)
                                    .frame(width: 6, height: 6)
                                    .shadow(color: accent.opacity(isPlaying ? 0.8 : 0.2), radius: 4)
                                Text(isPlaying ? "PLAY" : "DECK")
                                    .font(.custom("GeistMono-Regular", size: 9))
                                    .foregroundStyle(accent)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.black.opacity(0.32), in: Capsule())
                        } else {
                            Text(formatBadge)
                                .font(.custom("GeistMono-Regular", size: 9.5))
                                .foregroundStyle(palette.ink.opacity(0.56))
                        }

                        Text("\(max(1, collection.songCount)) 首")
                            .font(.custom("GeistMono-Regular", size: 9))
                            .foregroundStyle(palette.ink.opacity(0.46))
                    }
                }
                .padding(.leading, 10)
                .padding(.trailing, 12)
                .padding(.bottom, isCurrent ? 5 : 0)
            }
            .frame(width: width, height: height)
            .background {
                ZStack {
                    LinearGradient(
                        stops: [
                            .init(color: palette.paper.opacity(0.96), location: 0.0),
                            .init(color: palette.paperShadow.opacity(0.98), location: 0.72),
                            .init(color: palette.paperShadow.opacity(0.90), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    if let artwork {
                        Image(uiImage: artwork)
                            .resizable()
                            .scaledToFill()
                            .frame(width: width, height: height)
                            .blur(radius: 22)
                            .saturation(1.22)
                            .opacity(0.38)
                            .clipped()
                    }
                    LinearGradient(
                        colors: [.black.opacity(0.18), .black.opacity(0.06), .black.opacity(0.24)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
            }
            .overlay {
                acrylicPlasticSheen(cornerRadius: cornerRadius)
            }

            // Active Braun red-orange playback progress rail embedded directly on the playing spine
            if isCurrent {
                let clamped = min(1, max(0.02, progress))
                let trackWidth = max(40, width - 20)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.black.opacity(0.34))
                        .frame(width: trackWidth, height: 3)

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [accent.opacity(0.92), Color(red: 1.0, green: 0.44, blue: 0.20)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: trackWidth * clamped, height: 3)

                    Circle()
                        .fill(Color(red: 1.0, green: 0.44, blue: 0.22))
                        .frame(width: 7, height: 7)
                        .overlay {
                            Circle().strokeBorder(.white.opacity(0.75), lineWidth: 0.8)
                        }
                        .shadow(color: accent.opacity(0.9), radius: 4)
                        .offset(x: max(0, trackWidth * clamped - 3.5))
                }
                .padding(.leading, 10)
                .padding(.bottom, 5)
                .allowsHitTesting(false)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    isCurrent
                        ? accent.opacity(0.55)
                        : .white.opacity(0.18),
                    lineWidth: isCurrent ? 1.1 : 0.75
                )
        }
        .shadow(color: .black.opacity(0.55), radius: 6, y: 3)
    }

    private func acrylicPlasticSheen(cornerRadius: CGFloat) -> some View {
        ZStack {
            // Top sharp clear polystyrene rib highlight
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [.white.opacity(0.34), .white.opacity(0.06), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 11)
                Spacer(minLength: 0)
                LinearGradient(
                    colors: [.clear, .black.opacity(0.28)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 10)
            }

            // Diagonal glass reflection stripe across the case spine
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.16),
                    .init(color: .white.opacity(0.10), location: 0.30),
                    .init(color: .white.opacity(0.02), location: 0.42),
                    .init(color: .clear, location: 0.54)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .allowsHitTesting(false)
    }
}

private struct SpinePressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.975 : 1.0)
            .brightness(configuration.isPressed ? 0.05 : 0)
            .animation(reduceMotion ? nil : .spring(response: 0.18, dampingFraction: 0.78), value: configuration.isPressed)
    }
}
