import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

enum MusicImportPresentation { case stillroom, oneTape }

/// Only snapshots and intentions cross this view; picker scopes and persistence stay in adapters.
struct MusicImportScreen: View {
    @ObservedObject var coordinator: MusicImportCoordinator
    var presentation: MusicImportPresentation = .stillroom
    @Environment(\.dismiss) private var dismiss
    @State private var pickerVisible = false
    @State private var folders = false
    @State private var bundle = false
    @State private var append = false
    @State private var pickerError: String?
    @State private var pickedPhotoItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            ZStack {
                importBackground
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if coordinator.phase == .choice { sourceChoices }
                        if coordinator.busy { progress }
                        if coordinator.phase == .preview { preview }
                        if coordinator.phase == .result { results }
                        if !coordinator.error.isEmpty {
                            Text(coordinator.error).font(.footnote).foregroundStyle(importWarning)
                        }
                        if let pickerError {
                            Text(pickerError).font(.footnote).foregroundStyle(importWarning)
                        }
                    }.font(.subheadline).padding(20)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if coordinator.phase == .preview { confirmDock }
            }
            .navigationTitle(coordinator.title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { Task { await coordinator.reset(); dismiss() } }
                        .disabled(coordinator.busy).accessibilityIdentifier("import.close")
                }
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
    }

    @ViewBuilder
    private var importBackground: some View {
        if presentation == .oneTape { Color(white: 0.065).ignoresSafeArea() }
        else { RoomBackground() }
    }

    private var importText: Color { presentation == .oneTape ? .white : RoomStyle.paper }
    private var importSecondary: Color { presentation == .oneTape ? .white.opacity(0.62) : RoomStyle.secondary }
    private var importMuted: Color { presentation == .oneTape ? .white.opacity(0.42) : RoomStyle.muted }
    private var importWarning: Color { presentation == .oneTape ? Color(red: 0.96, green: 0.56, blue: 0.24) : RoomStyle.copper }
    private var importAccent: Color { presentation == .oneTape ? Color(red: 0.94, green: 0.48, blue: 0.20) : RoomStyle.accent }
    private var importSurface: Color { presentation == .oneTape ? Color(white: 0.115) : RoomStyle.surface }
    private var importHairline: Color { presentation == .oneTape ? .white.opacity(0.09) : .white.opacity(0.08) }

    private var contentTypes: [UTType] {
        if folders { return [.folder] }
        if !bundle { return [.audio] }
        return [.audio, .plainText, .text, .jpeg, .png, .heic, .heif, .webP,
                UTType(filenameExtension: "lrc") ?? .text]
    }

    private var sourceChoices: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("YOUR OWN COLLECTION").font(RoomStyle.caption(9)).tracking(2).foregroundStyle(importMuted)
            Text(presentation == .oneTape ? "把自己的音乐，\n装进一盘磁带。" : "先放入音乐，\n再确认自己的唱片。")
                .font(.system(.largeTitle, design: .serif)).foregroundStyle(importText)

            HStack(spacing: 8) {
                quotaBadge("单批最多 \(ImportBatchLimits.maxFilesPerBatch) 项", symbol: "square.stack.3d.up")
                quotaBadge("合计 4 GB", symbol: "internaldrive")
                quotaBadge("含专辑封面", symbol: "photo.on.rectangle")
            }

            sourceButton(
                "选择音乐文件夹",
                detail: "推荐整张专辑：自动匹配音频、歌词与 cover／folder／front／封面 图",
                symbol: "folder.badge.plus",
                badge: "推荐",
                id: "import.folder"
            ) {
                openPicker(folder: true, bundle: true)
            }
            sourceButton(
                "音乐与歌词、封面",
                detail: "同时多选音频、LRC／TXT 与 JPEG／PNG／HEIC／WebP 封面",
                symbol: "square.stack.3d.up",
                id: "import.bundle"
            ) {
                openPicker(folder: false, bundle: true)
            }
            sourceButton(
                "选择音乐文件",
                detail: "自动读取内嵌专辑封面；预览页也可直接从相册选封面",
                symbol: "doc.badge.plus",
                id: "import.files"
            ) {
                openPicker(folder: false, bundle: false)
            }

            if presentation == .oneTape {
                coverGuideCard
                    .accessibilityIdentifier("import.coverHelp")
            }

            Text("文件复制到 \(presentation == .oneTape ? "One Cassette" : "Stillroom")，原件保留；单曲限 512 MB、封面限 16 MB，不会从商业订阅曲库下载或自动播放。")
                .font(.caption).foregroundStyle(importMuted).lineSpacing(4)
        }
    }

    private var coverGuideCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("专辑封面导入方式", systemImage: "opticaldisc")
                .font(.caption.weight(.semibold)).foregroundStyle(importText)
            VStack(alignment: .leading, spacing: 5) {
                Text("• 内嵌封面：MP3／M4A／FLAC／ALAC 自带封面自动提取。")
                Text("• 目录封面：导入文件夹时，同目录 cover／folder／front／album／封面 图（支持 JPG／PNG／HEIC／WebP）自动建议用于整张专辑。")
                Text("• 相册配图：在下一步预览页可直接点「从相册选专辑封面」；入库后长按专辑封套也能随时更换。")
            }
            .font(.caption).foregroundStyle(importSecondary).lineSpacing(3)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(importSurface.opacity(0.85), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(importHairline, lineWidth: 1))
    }

    private func quotaBadge(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption2.weight(.medium))
            .foregroundStyle(importSecondary)
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background(importSurface, in: Capsule())
            .overlay(Capsule().strokeBorder(importHairline, lineWidth: 1))
    }

    private func sourceButton(_ title: String, detail: String, symbol: String, badge: String? = nil,
                              id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(badge != nil ? importAccent : importText)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(presentation == .oneTape ? 0.06 : 0.08),
                                in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(title).font(.headline).foregroundStyle(importText)
                        if let badge {
                            Text(badge)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(importAccent, in: Capsule())
                        }
                    }
                    Text(detail).font(.caption).foregroundStyle(importSecondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(importMuted)
            }
            .padding(16)
            .background(importSurface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(importHairline, lineWidth: 1))
        }.buttonStyle(.plain).accessibilityIdentifier(id)
    }

    private func openPicker(folder: Bool, bundle: Bool, append: Bool = false) {
        folders = folder; self.bundle = bundle; self.append = append; pickerError = nil; pickerVisible = true
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(coordinator.phase == .importing ? "保存已确认项目" : "读取与校验所选文件").font(.headline)
                Spacer()
                Button("停止") { coordinator.cancel() }.accessibilityIdentifier("import.cancel")
            }
            ProgressView(value: Double(coordinator.completed), total: Double(max(1, coordinator.total)))
            Text("已处理 \(coordinator.completed) / \(coordinator.total)").font(.caption.monospacedDigit())
            Text(coordinator.activeName).font(.caption).foregroundStyle(importSecondary).lineLimit(2)
            Text("停止会保留已经成功保存的项目。读取与确认均不会启动播放。")
                .font(.caption2).foregroundStyle(importMuted)
        }.foregroundStyle(importText).padding(16)
            .background(importSurface, in: RoundedRectangle(cornerRadius: 14))
            .accessibilityIdentifier("import.progress")
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("确认音乐与资料目标").font(.title2.weight(.semibold)).foregroundStyle(importText)
            previewSummaryCard
            if coordinator.canAddFiles { previewActionBar }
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
                .font(.caption2).foregroundStyle(importMuted).padding(.top, 2)
        }
    }

    private var previewSummaryCard: some View {
        let missingCovers = max(0, coordinator.validAudioCount - coordinator.coverReadyAudioCount)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                summaryChip(
                    title: "可入库",
                    value: "\(coordinator.validAudioCount) 首",
                    tint: importText
                )
                if !coordinator.isReplacementMode {
                    summaryChip(
                        title: "专辑封面",
                        value: "\(coordinator.coverReadyAudioCount)/\(coordinator.validAudioCount)",
                        tint: missingCovers == 0 && coordinator.validAudioCount > 0 ? Color.green : importWarning
                    )
                }
                summaryChip(
                    title: "本批配额",
                    value: "\(coordinator.stagedItemCount)/\(ImportBatchLimits.maxFilesPerBatch)",
                    tint: importText
                )
            }
            Text("预计新增音频 \(ByteCountFormatter.string(fromByteCount: coordinator.addedBytes, countStyle: .file))；配套资料另存。相同音频复用原歌曲，新歌词与封面继续关联。")
                .font(.caption).foregroundStyle(importSecondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(importSurface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(importHairline, lineWidth: 1))
    }

    private func summaryChip(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(importMuted)
            Text(value).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
    }

    private var previewActionBar: some View {
        let needsCover = coordinator.validAudioCount > coordinator.coverReadyAudioCount
        return HStack(spacing: 10) {
            PhotosPicker(selection: $pickedPhotoItem, matching: .images) {
                Label("从相册选专辑封面", systemImage: "photo.badge.plus")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(needsCover ? importAccent : importText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12).padding(.horizontal, 10)
                    .background(importSurface, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(needsCover ? importAccent.opacity(0.55) : importHairline, lineWidth: 1)
                    )
            }
            .accessibilityIdentifier("import.pickPhotoCover")

            Button {
                openPicker(folder: false, bundle: true, append: true)
            } label: {
                Label("继续添加文件", systemImage: "plus.circle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(importText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12).padding(.horizontal, 10)
                    .background(importSurface, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(importHairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("import.add-files")
        }
    }

    private var confirmDock: some View {
        VStack(spacing: 8) {
            if !coordinator.canConfirm && !coordinator.busy {
                Text("请先为上方未匹配或冲突的封面／歌词选择目标或跳过")
                    .font(.caption2).foregroundStyle(importWarning)
            }
            Button {
                Task { await coordinator.confirm() }
            } label: {
                Text("确认保存")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(presentation == .oneTape ? importAccent : RoomStyle.accent)
            .disabled(!coordinator.canConfirm)
            .accessibilityIdentifier("import.confirm")
        }
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 10)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) { Divider().overlay(importHairline) }
    }

    private func sectionHeader(_ title: String, count: Int) -> some View {
        HStack {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(importSecondary)
            Text("\(count)").font(.caption2.monospacedDigit()).foregroundStyle(importMuted)
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(importSurface, in: Capsule())
            Spacer()
        }
    }

    private func audioRow(_ row: ImportAudioPreview) -> some View {
        let artwork = coordinator.effectiveArtworkData(for: row)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                coverThumb(data: artwork?.data)
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.name).font(.headline).lineLimit(1)
                    if !row.artistName.isEmpty || !row.albumTitle.isEmpty {
                        let meta = [row.artistName, row.albumTitle].filter { !$0.isEmpty }.joined(separator: " · ")
                        Text(meta).font(.caption).foregroundStyle(importSecondary).lineLimit(1)
                    }
                    HStack(spacing: 6) {
                        if let label = artwork?.sourceLabel {
                            Text(label)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(Color.green)
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Color.green.opacity(0.14), in: Capsule())
                        } else if row.valid && !coordinator.isReplacementMode {
                            Text("待补封面")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(importMuted)
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Color.white.opacity(0.06), in: Capsule())
                        }
                        Text(row.detail)
                            .font(.caption2)
                            .foregroundStyle(row.valid ? importMuted : importWarning)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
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
        .foregroundStyle(importText).frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).background(importSurface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(importHairline, lineWidth: 1))
    }

    @ViewBuilder
    private func coverThumb(data: Data?) -> some View {
        if let data, let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill()
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(importHairline, lineWidth: 1))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.05))
                Image(systemName: "opticaldisc").font(.system(size: 18)).foregroundStyle(importMuted)
            }
            .frame(width: 48, height: 48)
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(importHairline, lineWidth: 1))
        }
    }

    private func companionRow(_ row: ImportCompanionPreview) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                if let data = row.imageData, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: 82, height: 82)
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(importHairline, lineWidth: 1))
                        .accessibilityLabel("本次裁切后的封面预览")
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text(row.name).font(.headline).lineLimit(2)
                    if !row.detail.isEmpty {
                        Text(row.detail).font(.caption).foregroundStyle(importSecondary)
                    }
                    if !row.error.isEmpty {
                        Text(row.error).font(.caption).foregroundStyle(importWarning)
                    }
                }
                Spacer(minLength: 0)
            }
            if !row.preview.isEmpty {
                Text(row.preview).font(.caption.monospaced()).lineLimit(8).textSelection(.enabled)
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
        .foregroundStyle(importText).frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).background(importSurface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(row.state == .target ? importHairline : importWarning.opacity(0.45), lineWidth: 1)
        )
    }

    private func selectionLabel(_ row: ImportCompanionPreview) -> String {
        if row.state == .skipped { return "已选择跳过" }
        if row.state == .target, let id = row.selectedAudioID,
           let target = row.choices.first(where: { $0.id == id }) { return "关联到：" + target.title }
        return "请选择资料目标或跳过"
    }

    private var results: some View {
        let successCount = coordinator.results.filter { $0.state == .success }.count
        let skippedCount = coordinator.results.filter { $0.state == .skipped }.count
        let failedCount = coordinator.results.filter { $0.state == .failed }.count
        return VStack(alignment: .leading, spacing: 14) {
            Text("本次处理结果").font(.title2.weight(.semibold)).foregroundStyle(importText)
            HStack(spacing: 8) {
                summaryChip(title: "已保存", value: "\(successCount)", tint: Color.green)
                summaryChip(title: "复用/跳过", value: "\(skippedCount)", tint: importSecondary)
                summaryChip(title: "未通过", value: "\(failedCount)", tint: failedCount > 0 ? importWarning : importMuted)
            }
            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(coordinator.results) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        Label(row.name, systemImage: row.state == .success ? "checkmark.circle" : row.state == .failed ? "exclamationmark.circle" : "minus.circle")
                        Text(row.message).font(.caption).foregroundStyle(importSecondary)
                    }
                    .foregroundStyle(row.state == .failed ? importWarning : importText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12).background(importSurface, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            Button("再添加一批") { Task { await coordinator.reset() } }
                .buttonStyle(.borderedProminent)
                .tint(presentation == .oneTape ? importAccent : RoomStyle.accent)
                .accessibilityIdentifier("import.another-batch")
        }.accessibilityIdentifier("import.summary")
    }
}
