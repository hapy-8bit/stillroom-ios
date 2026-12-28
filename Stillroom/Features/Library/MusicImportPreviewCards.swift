import SwiftUI

/// Optional auto-launch target when pushing `MusicImportScreen` from the unified import hub.
enum MusicImportLaunchAction: Hashable, Sendable {
    case folder
    case files
}

/// Shared visual tokens passed from `MusicImportScreen` into extracted preview subviews.
struct MusicImportPalette {
    let text: Color
    let secondary: Color
    let muted: Color
    let warning: Color
    let accent: Color
    let surface: Color
    let hairline: Color
}

/// Inline cassette grouping & batch album/artist merge editor in the import preview.
/// Lets users unify loose MP3/FLAC files into one clean cassette album before commit.
struct MusicImportAlbumMergeCard: View {
    @ObservedObject var coordinator: MusicImportCoordinator
    let palette: MusicImportPalette

    @State private var expanded = false
    @State private var albumInput = ""
    @State private var artistInput = ""

    private var groups: [ImportAlbumGroupSummary] { coordinator.previewAlbumSummaries }
    private var suggestsMerge: Bool { groups.count > 1 && coordinator.newAudioCount > 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.20)) { expanded.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: suggestsMerge ? "rectangle.stack.badge.plus" : "recordingtape")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(suggestsMerge || coordinator.hasBatchMetadataOverride ? palette.accent : palette.text)
                        .frame(width: 30, height: 30)
                        .background(
                            (suggestsMerge || coordinator.hasBatchMetadataOverride
                                ? palette.accent.opacity(0.16)
                                : Color.white.opacity(0.06)),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(headerTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.text)
                        Text(headerSubtitle)
                            .font(.caption)
                            .foregroundStyle(suggestsMerge ? palette.warning : palette.secondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 6)
                    Text(expanded ? "收起" : (suggestsMerge ? "合并磁带" : "修改信息"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.accent)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("import.batchMergeToggle")

            if !expanded && !groups.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(groups.prefix(6)) { group in
                            HStack(spacing: 4) {
                                Text(group.albumTitle)
                                    .lineLimit(1)
                                Text("· \(group.trackCount)首")
                                    .foregroundStyle(palette.muted)
                            }
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(palette.secondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.05), in: Capsule())
                        }
                        if groups.count > 6 {
                            Text("+\(groups.count - 6) 盘")
                                .font(.caption2)
                                .foregroundStyle(palette.muted)
                                .padding(.horizontal, 6)
                        }
                    }
                }
            }

            if expanded {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("统一专辑名（留空保留原标签）", text: $albumInput)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(palette.hairline, lineWidth: 1))
                        .foregroundStyle(palette.text)
                        .accessibilityIdentifier("import.batchAlbumField")

                    TextField("统一艺人名（留空保留原标签）", text: $artistInput)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(palette.hairline, lineWidth: 1))
                        .foregroundStyle(palette.text)
                        .accessibilityIdentifier("import.batchArtistField")

                    HStack(spacing: 10) {
                        Button {
                            coordinator.applyBatchMetadata(albumTitle: albumInput, artistName: artistInput)
                            withAnimation(.easeInOut(duration: 0.18)) { expanded = false }
                        } label: {
                            Text("应用到本批新曲")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(palette.accent, in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .disabled(
                            albumInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                && artistInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        )
                        .accessibilityIdentifier("import.applyBatchMetadata")

                        if coordinator.hasBatchMetadataOverride {
                            Button {
                                albumInput = ""
                                artistInput = ""
                                coordinator.clearBatchMetadataOverrides()
                            } label: {
                                Text("恢复原标签")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(palette.secondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("import.clearBatchMetadata")
                        }
                    }

                    Text("仅作用于本次待导入的新音频，不会修改原文件；合并后从相册选封面会自动套用到整盘磁带。")
                        .font(.caption2)
                        .foregroundStyle(palette.muted)
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    suggestsMerge ? palette.accent.opacity(0.38) : palette.hairline,
                    lineWidth: 1
                )
        )
        .onAppear {
            if albumInput.isEmpty { albumInput = coordinator.batchAlbumOverride }
            if artistInput.isEmpty { artistInput = coordinator.batchArtistOverride }
        }
    }

    private var headerTitle: String {
        if groups.count == 1, let only = groups.first {
            return "将装入 1 盘磁带 · \(only.albumTitle)"
        }
        return "当前将分成 \(groups.count) 盘磁带"
    }

    private var headerSubtitle: String {
        if coordinator.hasBatchMetadataOverride {
            return "已应用统一磁带信息 · 共 \(coordinator.validAudioCount) 首曲目"
        }
        if suggestsMerge {
            return "零散曲目可一键合并为同一张专辑并共用封面"
        }
        return "点右侧可统一修改本批新曲的专辑名或艺人"
    }
}

/// Prominent 1-tap explicit skip banner when unmatched/ambiguous/conflicting companions
/// (such as folder README.txt or extra booklet images) block confirmation.
struct MusicImportUnresolvedBanner: View {
    let count: Int
    let palette: MusicImportPalette
    let onSkipAll: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14))
                .foregroundStyle(palette.warning)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(count) 项配套文件未自动匹配")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.text)
                Text("可逐项指定歌曲，或一键跳过无关说明/附图")
                    .font(.caption2)
                    .foregroundStyle(palette.secondary)
            }
            Spacer(minLength: 6)
            Button(action: onSkipAll) {
                Text("全部跳过")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(palette.warning, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("import.skipUnresolved")
        }
        .padding(12)
        .background(palette.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.warning.opacity(0.35), lineWidth: 1)
        )
    }
}
