import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

enum MusicImportPresentation { case stillroom, oneTape }

/// Only snapshots and intentions cross this view; picker scopes and persistence stay in adapters.
struct MusicImportScreen: View {
    @ObservedObject var coordinator: MusicImportCoordinator
    var presentation: MusicImportPresentation = .stillroom
    var embeddedInNavigationStack: Bool = false
    var initialAction: MusicImportLaunchAction? = nil
    var onPlayImported: (([String]) -> Void)? = nil
    var onOpenLibrary: (() -> Void)? = nil
    var onFinish: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var pickerVisible = false
    @State private var folders = false
    @State private var bundle = false
    @State private var append = false
    @State private var pickerError: String?
    @State private var pickedPhotoItem: PhotosPickerItem?
    @State private var didRunInitialAction = false
    @State private var coverGuideExpanded = false

    var body: some View {
        Group {
            if embeddedInNavigationStack {
                mainContent
            } else {
                NavigationStack { mainContent }
            }
        }
        .tint(presentation == .oneTape ? .white : RoomStyle.accent)
        .interactiveDismissDisabled(coordinator.busy)
        .fileImporter(isPresented: $pickerVisible, allowedContentTypes: contentTypes,
                      allowsMultipleSelection: !folders) { result in
            switch result {
            case .success(let urls):
                let isFolder = folders
                let shouldAppend = append
                Task { await coordinator.prepare(urls: urls, folders: isFolder, append: shouldAppend) }
            case .failure(let error):
                if (error as NSError).code != NSUserCancelledError { pickerError = error.localizedDescription }
            }
        }
        .onChange(of: pickedPhotoItem) { _, newItem in
            guard let newItem else { return }
            pickedPhotoItem = nil
            pickerError = nil
            Task {
                do {
                    if let data = try await newItem.loadTransferable(type: Data.self) {
                        await coordinator.attachPhotoCover(data: data)
                    } else {
                        pickerError = "未能读取所选相册图片，请换一张重试。"
                    }
                } catch {
                    pickerError = "读取相册封面失败：\(error.localizedDescription)"
                }
            }
        }
        .task {
            guard !didRunInitialAction, let action = initialAction, coordinator.phase == .choice, !coordinator.busy else {
                return
            }
            didRunInitialAction = true
            // Let the navigation push finish before presenting the system file importer.
            try? await Task.sleep(for: .milliseconds(160))
            guard !Task.isCancelled, coordinator.phase == .choice, !coordinator.busy else { return }
            openPicker(folder: action == .folder, bundle: true)
        }
    }

    private var mainContent: some View {
        ZStack {
            importBackground
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if coordinator.phase == .choice { sourceChoices }
                    if coordinator.busy { progress }
                    if coordinator.phase == .preview { preview }
                    if coordinator.phase == .result { results }
                    if !coordinator.error.isEmpty {
                        Text(coordinator.error).font(.footnote).foregroundStyle(palette.warning)
                    }
                    if let pickerError {
                        Text(pickerError).font(.footnote).foregroundStyle(palette.warning)
                    }
                }.font(.subheadline).padding(20)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom) {
            if coordinator.phase == .preview { confirmDock }
        }
        .navigationTitle(coordinator.title).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("完成") { finishAndClose() }
                    .disabled(coordinator.busy).accessibilityIdentifier("import.close")
            }
        }
    }

    private func finishAndClose() {
        Task {
            await coordinator.reset()
            if let onFinish { onFinish() } else { dismiss() }
        }
    }

    @ViewBuilder
    private var importBackground: some View {
        if presentation == .oneTape { Color(white: 0.055).ignoresSafeArea() }
        else { RoomBackground() }
    }

    private var palette: MusicImportPalette {
        MusicImportPalette(
            text: presentation == .oneTape ? .white : RoomStyle.paper,
            secondary: presentation == .oneTape ? .white.opacity(0.62) : RoomStyle.secondary,
            muted: presentation == .oneTape ? .white.opacity(0.42) : RoomStyle.muted,
            warning: presentation == .oneTape ? Color(red: 0.96, green: 0.56, blue: 0.24) : RoomStyle.copper,
            accent: presentation == .oneTape ? Color(red: 0.94, green: 0.48, blue: 0.20) : RoomStyle.accent,
            surface: presentation == .oneTape ? Color(white: 0.105) : RoomStyle.surface,
            hairline: presentation == .oneTape ? .white.opacity(0.09) : .white.opacity(0.08)
        )
    }

    private var contentTypes: [UTType] {
        if folders { return [.folder] }
        if !bundle { return [.audio] }
        return [.audio, .plainText, .text, .jpeg, .png, .heic, .heif, .webP,
                UTType(filenameExtension: "lrc") ?? .text]
    }

    // MARK: - Source Choice Stage

    private var sourceChoices: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("YOUR OWN COLLECTION").font(RoomStyle.caption(9)).tracking(2).foregroundStyle(palette.muted)
            Text(presentation == .oneTape ? "把自己的音乐，\n装进一盘磁带。" : "先放入音乐，\n再确认自己的唱片。")
                .font(.system(.largeTitle, design: .serif)).foregroundStyle(palette.text)

            HStack(spacing: 8) {
                quotaBadge("单批 \(ImportBatchLimits.maxFilesPerBatch) 项", symbol: "square.stack.3d.up")
                quotaBadge("合计 4 GB", symbol: "internaldrive")
                quotaBadge("含歌词与封面", symbol: "photo.on.rectangle")
            }

            sourceButton(
                "选择音乐文件夹",
                detail: "推荐整张专辑：自动识别音频、LRC/TXT 歌词与目录封面图",
                symbol: "folder.badge.plus",
                badge: "推荐",
                id: "import.folder"
            ) {
                openPicker(folder: true, bundle: true)
            }
            sourceButton(
                "选择音频、歌词或封面",
                detail: "支持多选音频并同行带入 LRC/TXT 歌词与专辑封面，预览页可一键合并磁带",
                symbol: "doc.badge.plus",
                id: "import.files"
            ) {
                openPicker(folder: false, bundle: true)
            }

            if presentation == .oneTape {
                coverGuideDisclosure
                    .accessibilityIdentifier("import.coverHelp")
            }

            Text("文件复制到 \(presentation == .oneTape ? "One Tape" : "Stillroom")，原件保留；单曲限 512 MB、封面限 16 MB，不会从商业订阅曲库下载或自动播放。")
                .font(.caption).foregroundStyle(palette.muted).lineSpacing(4)
        }
    }

    private var coverGuideDisclosure: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) { coverGuideExpanded.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "opticaldisc").foregroundStyle(palette.accent)
                    Text("封面与歌词自动匹配规则")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.text)
                    Spacer()
                    Image(systemName: coverGuideExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.muted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if coverGuideExpanded {
                VStack(alignment: .leading, spacing: 5) {
                    Text("• 内嵌封面与歌词：MP3／M4A／FLAC／ALAC／WAV／AIFF 自动提取内嵌封面，播放时自动读取内嵌歌词。")
                    Text("• 目录封面：导入文件夹时，同目录 cover／folder／front／album／封面 图自动用于整张专辑。")
                    Text("• 相册配图与合并：下一步预览页可直接从相册挑封面，也能把零散曲目一键合并为一盘磁带。")
                }
                .font(.caption).foregroundStyle(palette.secondary).lineSpacing(3)
                .padding(.top, 2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface.opacity(0.85), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(palette.hairline, lineWidth: 1))
    }

    private func quotaBadge(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption2.weight(.medium))
            .foregroundStyle(palette.secondary)
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background(palette.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(palette.hairline, lineWidth: 1))
    }

    private func sourceButton(_ title: String, detail: String, symbol: String, badge: String? = nil,
                              id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(badge != nil ? palette.accent : palette.text)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(presentation == .oneTape ? 0.06 : 0.08),
                                in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(title).font(.headline).foregroundStyle(palette.text)
                        if let badge {
                            Text(badge)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(palette.accent, in: Capsule())
                        }
                    }
                    Text(detail).font(.caption).foregroundStyle(palette.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(palette.muted)
            }
            .padding(16)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(palette.hairline, lineWidth: 1))
        }.buttonStyle(.plain).accessibilityIdentifier(id)
    }

    private func openPicker(folder: Bool, bundle: Bool, append: Bool = false) {
        folders = folder; self.bundle = bundle; self.append = append; pickerError = nil; pickerVisible = true
    }

    // MARK: - Progress Stage

    private var progress: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(coordinator.phase == .importing ? "正在装入磁带库" : "读取与校验所选文件").font(.headline)
                Spacer()
                Button("停止") { coordinator.cancel() }
                    .foregroundStyle(palette.accent)
                    .accessibilityIdentifier("import.cancel")
            }
            ProgressView(value: Double(coordinator.completed), total: Double(max(1, coordinator.total)))
                .tint(palette.accent)
            Text("已处理 \(coordinator.completed) / \(coordinator.total)").font(.caption.monospacedDigit())
            Text(coordinator.activeName).font(.caption).foregroundStyle(palette.secondary).lineLimit(2)
            Text("停止会保留已经成功保存的项目。读取与确认均不会启动播放。")
                .font(.caption2).foregroundStyle(palette.muted)
        }.foregroundStyle(palette.text).padding(16)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
            .accessibilityIdentifier("import.progress")
    }

    // MARK: - Preview Stage

    private var preview: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("确认音乐与资料目标").font(.title2.weight(.semibold)).foregroundStyle(palette.text)
            previewSummaryCard
            if !coordinator.isReplacementMode && coordinator.newAudioCount > 0 {
                MusicImportAlbumMergeCard(coordinator: coordinator, palette: palette)
            }
            if coordinator.canAddFiles { previewActionBar }
            if coordinator.unresolvedCompanionCount > 0 {
                MusicImportUnresolvedBanner(
                    count: coordinator.unresolvedCompanionCount,
                    palette: palette,
                    onSkipAll: coordinator.skipUnresolvedCompanions
                )
            }
            if !coordinator.companions.isEmpty {
                sectionHeader("配套封面与歌词", count: coordinator.companions.count)
                ForEach(coordinator.companions) { row in companionRow(row) }
            }
            if !coordinator.audioRows.isEmpty {
                sectionHeader("音频曲目", count: coordinator.audioRows.count)
                LazyVStack(spacing: 10) {
                    ForEach(coordinator.audioRows) { row in audioRow(row) }
                }
            }
            Text("歌词／封面只写入上方确认的目标。整张专辑换封面会保留单曲例外；图片按方向校正并居中裁为方形，原文件不变。")
                .font(.caption2).foregroundStyle(palette.muted).padding(.top, 2)
        }
    }

    private var previewSummaryCard: some View {
        let missingCovers = max(0, coordinator.validAudioCount - coordinator.coverReadyAudioCount)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                summaryChip(title: "可入库", value: "\(coordinator.validAudioCount) 首", tint: palette.text)
                if !coordinator.isReplacementMode {
                    summaryChip(
                        title: "专辑封面",
                        value: "\(coordinator.coverReadyAudioCount)/\(coordinator.validAudioCount)",
                        tint: missingCovers == 0 && coordinator.validAudioCount > 0 ? Color.green : palette.warning
                    )
                }
                summaryChip(
                    title: "预计占用",
                    value: ByteCountFormatter.string(fromByteCount: coordinator.addedBytes, countStyle: .file),
                    tint: palette.text
                )
            }
            Text("本批 \(coordinator.stagedItemCount)/\(ImportBatchLimits.maxFilesPerBatch) 项 · 相同音频自动复用原歌曲，新歌词与封面继续关联。")
                .font(.caption).foregroundStyle(palette.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(palette.hairline, lineWidth: 1))
    }

    private func summaryChip(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(palette.muted)
            Text(value).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
    }

    private var previewActionBar: some View {
        let needsCover = coordinator.validAudioCount > coordinator.coverReadyAudioCount
        return HStack(spacing: 8) {
            PhotosPicker(selection: $pickedPhotoItem, matching: .images) {
                Label("相册封面", systemImage: "photo.badge.plus")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(needsCover ? palette.accent : palette.text)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11).padding(.horizontal, 8)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(needsCover ? palette.accent.opacity(0.55) : palette.hairline, lineWidth: 1)
                    )
            }
            .accessibilityIdentifier("import.pickPhotoCover")

            Button {
                openPicker(folder: false, bundle: true, append: true)
            } label: {
                Label("加文件", systemImage: "plus.circle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.text)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11).padding(.horizontal, 8)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(palette.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("import.add-files")

            Button {
                openPicker(folder: true, bundle: true, append: true)
            } label: {
                Label("加文件夹", systemImage: "folder.badge.plus")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.text)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11).padding(.horizontal, 8)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(palette.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("import.add-folder")
        }
    }

    private var confirmDock: some View {
        VStack(spacing: 8) {
            if !coordinator.canConfirm && !coordinator.busy {
                HStack(spacing: 8) {
                    Text("有未匹配或冲突的封面／歌词需先处理")
                        .font(.caption2).foregroundStyle(palette.warning)
                    Spacer()
                    if coordinator.unresolvedCompanionCount > 0 {
                        Button("一键跳过") { coordinator.skipUnresolvedCompanions() }
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(palette.accent)
                    }
                }
            }
            Button {
                Task { await coordinator.confirm() }
            } label: {
                Text(coordinator.isReplacementMode ? "确认保存" : "确认装入 \(coordinator.validAudioCount) 首曲目")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(presentation == .oneTape ? palette.accent : RoomStyle.accent)
            .disabled(!coordinator.canConfirm)
            .accessibilityIdentifier("import.confirm")
        }
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 10)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) { Divider().overlay(palette.hairline) }
    }

    private func sectionHeader(_ title: String, count: Int) -> some View {
        HStack {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(palette.secondary)
            Text("\(count)").font(.caption2.monospacedDigit()).foregroundStyle(palette.muted)
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(palette.surface, in: Capsule())
            Spacer()
        }
    }

    private func audioRow(_ row: ImportAudioPreview) -> some View {
        let artwork = coordinator.effectiveArtworkData(for: row)
        let ext = URL(fileURLWithPath: row.name).pathExtension.uppercased()
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                coverThumb(data: artwork?.data)
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.name).font(.headline).lineLimit(1)
                    if !row.artistName.isEmpty || !row.albumTitle.isEmpty {
                        let meta = [row.artistName, row.albumTitle].filter { !$0.isEmpty }.joined(separator: " · ")
                        Text(meta).font(.caption).foregroundStyle(palette.secondary).lineLimit(1)
                    }
                    HStack(spacing: 6) {
                        if !ext.isEmpty {
                            Text(ext)
                                .font(.custom("GeistMono-Regular", size: 9))
                                .foregroundStyle(palette.secondary)
                                .padding(.horizontal, 5).padding(.vertical, 1.5)
                                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 4))
                        }
                        if let label = artwork?.sourceLabel {
                            Text(label)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(Color.green)
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Color.green.opacity(0.14), in: Capsule())
                        } else if row.valid && !coordinator.isReplacementMode {
                            Text("待补封面")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(palette.muted)
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Color.white.opacity(0.06), in: Capsule())
                        }
                        Text(row.detail)
                            .font(.caption2)
                            .foregroundStyle(row.valid ? palette.muted : palette.warning)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 4)
                if !coordinator.isReplacementMode {
                    Button {
                        coordinator.removeAudioItem(id: row.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(palette.muted)
                            .frame(width: 26, height: 26)
                            .background(Color.white.opacity(0.06), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("从本批移除 \(row.name)")
                    .accessibilityIdentifier("import.remove.\(row.id.uuidString)")
                }
            }
            if row.existingChoices.count > 1 {
                Picker("保留哪首已有歌曲", selection: Binding(get: { row.targetTrackID ?? "" }, set: {
                    coordinator.chooseAudio(itemID: row.id, trackID: $0)
                })) {
                    Text("请选择").tag("")
                    ForEach(row.existingChoices) { Text($0.title).tag($0.id) }
                }.pickerStyle(.menu)
            }
        }
        .foregroundStyle(palette.text).frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(palette.hairline, lineWidth: 1))
    }

    @ViewBuilder
    private func coverThumb(data: Data?) -> some View {
        if let data, let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill()
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(palette.hairline, lineWidth: 1))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.05))
                Image(systemName: "opticaldisc").font(.system(size: 18)).foregroundStyle(palette.muted)
            }
            .frame(width: 48, height: 48)
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(palette.hairline, lineWidth: 1))
        }
    }

    private func companionRow(_ row: ImportCompanionPreview) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                if let data = row.imageData, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: 78, height: 78)
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(palette.hairline, lineWidth: 1))
                        .accessibilityLabel("本次裁切后的封面预览")
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text(row.name).font(.headline).lineLimit(2)
                    if !row.detail.isEmpty { Text(row.detail).font(.caption).foregroundStyle(palette.secondary) }
                    if !row.error.isEmpty { Text(row.error).font(.caption).foregroundStyle(palette.warning) }
                }
                Spacer(minLength: 0)
            }
            if !row.preview.isEmpty {
                Text(row.preview).font(.caption.monospaced()).lineLimit(6).textSelection(.enabled)
            }
            if row.kind == .cover && row.canChooseAlbumScope {
                Toggle("应用到整张专辑", isOn: Binding(get: { row.appliesToAlbum }, set: {
                    coordinator.chooseCoverScope(itemID: row.id, album: $0)
                }))
                .accessibilityIdentifier("import.coverScope.\(row.id.uuidString)")
            }
            if row.state != .failed {
                Menu {
                    ForEach(row.choices) { target in
                        Button(target.title) { coordinator.chooseCompanion(itemID: row.id, audioID: target.id) }
                    }
                    Button("跳过此配套，保留旧资料") { coordinator.chooseCompanion(itemID: row.id, audioID: nil) }
                } label: {
                    Label(selectionLabel(row), systemImage: row.state == .target ? "checkmark.circle" : "arrow.triangle.branch")
                        .font(.caption.weight(.medium))
                }.accessibilityIdentifier("import.target.\(row.id.uuidString)")
            }
        }
        .foregroundStyle(palette.text).frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(row.state == .target ? palette.hairline : palette.warning.opacity(0.45), lineWidth: 1)
        )
    }

    private func selectionLabel(_ row: ImportCompanionPreview) -> String {
        if row.state == .skipped { return "已选择跳过" }
        if row.state == .target, let id = row.selectedAudioID,
           let target = row.choices.first(where: { $0.id == id }) { return "关联到：" + target.title }
        return "请选择资料目标或跳过"
    }

    // MARK: - Result Stage

    private var results: some View {
        let successCount = coordinator.results.filter { $0.state == .success }.count
        let skippedCount = coordinator.results.filter { $0.state == .skipped }.count
        let failedCount = coordinator.results.filter { $0.state == .failed }.count
        let committedIDs = coordinator.lastCommittedTrackIDs
        return VStack(alignment: .leading, spacing: 14) {
            Text("本次处理结果").font(.title2.weight(.semibold)).foregroundStyle(palette.text)
            HStack(spacing: 8) {
                summaryChip(title: "已保存", value: "\(successCount)", tint: Color.green)
                summaryChip(title: "复用/跳过", value: "\(skippedCount)", tint: palette.secondary)
                summaryChip(title: "未通过", value: "\(failedCount)", tint: failedCount > 0 ? palette.warning : palette.muted)
            }
            if !committedIDs.isEmpty, let onPlayImported {
                Button {
                    let ids = committedIDs
                    Task {
                        await coordinator.reset()
                        onPlayImported(ids)
                    }
                } label: {
                    Label("立即装入播放", systemImage: "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(presentation == .oneTape ? palette.accent : RoomStyle.accent)
                .accessibilityIdentifier("import.playNow")
            }
            HStack(spacing: 10) {
                if let onOpenLibrary {
                    Button {
                        Task {
                            await coordinator.reset()
                            onOpenLibrary()
                        }
                    } label: {
                        Label("查看磁带架", systemImage: "rectangle.stack")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.text)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(palette.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("import.openLibrary")
                }
                Button {
                    Task { await coordinator.reset() }
                } label: {
                    Label("再添加一批", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.text)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(palette.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("import.another-batch")
            }
            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(coordinator.results) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        Label(row.name, systemImage: row.state == .success ? "checkmark.circle" : row.state == .failed ? "exclamationmark.circle" : "minus.circle")
                        Text(row.message).font(.caption).foregroundStyle(palette.secondary)
                    }
                    .foregroundStyle(row.state == .failed ? palette.warning : palette.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12).background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }.accessibilityIdentifier("import.summary")
    }
}
