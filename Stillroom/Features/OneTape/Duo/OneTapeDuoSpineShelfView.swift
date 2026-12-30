import SwiftUI
import UIKit

/// Active content mode inside the left companion recessed bay on unfolded iPhone Duo.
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

/// Top navigation bar mounted directly on the unified unibody chassis shoulder
/// above the companion bay (`磁带架 | 副屏 | 歌词`, search, insights & import),
/// adapting its metallic fill and ink contrast automatically to light/dark finishes.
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

/// Hosts Stillroom's original 3D flipping Cassette Crate ("翻箱") inside the unfolded
/// iPhone Duo recessed companion bay:
/// - True 3D perspective `OneTapeSpatialCase` boxes whose focal case fans open upright
///   while upper cases recline and lower cases fold forward exposing crisp J-card spines
/// - Mechanical acoustic flip-through ticks & haptics via `onBrowse`
/// - Embedded Braun red-orange live playback progress bar on the currently loaded case
/// - Smooth lift-out into `OneTapeDuoCaseInspectorOverlay` in `"duoLeftStage"` coordinates.
struct OneTapeDuoSpineShelfView: View {
    let collections: [MusicCollection]
    let artworks: [String: UIImage]
    let currentCollectionID: String?
    let inspectedCollectionID: String?
    let inspectedOriginY: CGFloat
    let isPlaying: Bool
    let isActive: Bool
    let tapeProgress: Double
    let searchQuery: String
    let isEmptyLibrary: Bool
    @Binding var scrollID: String?
    let onInspect: (MusicCollection, CGRect, CGFloat) -> Void
    let onLoadArtwork: (MusicCollection) -> Void
    let onBrowse: (OneTapeLibraryBrowseEvent) -> Void
    let onImport: () -> Void

    var body: some View {
        if collections.isEmpty {
            emptyRack
        } else {
            OneTapeCrateView(
                collections: collections,
                artworks: artworks,
                selectedID: inspectedCollectionID,
                hidesSelected: true,
                selectedOriginY: inspectedOriginY,
                currentCollectionID: currentCollectionID,
                isPlaying: isPlaying,
                activeProgress: tapeProgress,
                tapCoordinateSpace: "duoLeftStage",
                onSelect: onInspect,
                onLoadArtwork: onLoadArtwork,
                onBrowse: onBrowse,
                isReloadReady: true,
                isActive: isActive,
                scrollID: $scrollID
            )
            .accessibilityIdentifier("duoShelf.list")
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
                 ? "导入本地音乐或连接 Navidrome，立体磁带盒会在这里排成一列。"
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
