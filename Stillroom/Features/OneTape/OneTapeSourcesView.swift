import SwiftUI

/// Unified bottom-right import hub combining 1-tap local folder/file pickers,
/// in-sheet preview navigation (no double-sheet bounce), and Navidrome sync.
struct OneTapeSourcesView: View {
    @ObservedObject var importCoordinator: MusicImportCoordinator
    let connection: NavidromeConnection?
    let localAlbumCount: Int
    let localTrackCount: Int
    let albumCount: Int
    let trackCount: Int
    var offlineCacheBytes: Int64 = 0
    let isLoading: Bool
    let isDisconnecting: Bool
    let progressText: String
    let message: String?
    let onConnect: (String, String, String) -> Void
    let onRefresh: () -> Void
    let onDisconnect: () -> Void
    let onCancel: () -> Void
    let onOpenLibrary: () -> Void
    var onPlayImported: ([String]) -> Void = { _ in }
    var onClearOfflineCache: () -> Void = {}
    var onExpandSheet: () -> Void = {}
    @Environment(\.dismiss) private var dismiss

    private enum Route: Hashable {
        case local(MusicImportLaunchAction?)
        case navidrome
    }

    @State private var path: [Route] = []

    private let accent = Color(red: 0.95, green: 0.49, blue: 0.20)
    private let ivory = Color(red: 0.94, green: 0.94, blue: 0.91)
    private let surface = Color(white: 0.105)
    private let hairline = Color.white.opacity(0.09)

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    heroHeader

                    if importCoordinator.phase == .preview && !importCoordinator.audioRows.isEmpty {
                        resumePreviewBanner
                    }

                    localImportSection

                    serverSection

                    librarySummaryFooter
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(Color(white: 0.055).ignoresSafeArea())
            .navigationTitle("添加音乐")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .disabled(isLoading || importCoordinator.busy)
                        .accessibilityIdentifier("sources.close")
                }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .local(let action):
                    MusicImportScreen(
                        coordinator: importCoordinator,
                        presentation: .oneTape,
                        embeddedInNavigationStack: true,
                        initialAction: action,
                        onPlayImported: { ids in
                            dismiss()
                            onPlayImported(ids)
                        },
                        onOpenLibrary: {
                            dismiss()
                            onOpenLibrary()
                        },
                        onFinish: { dismiss() }
                    )
                case .navidrome:
                    OneTapeServerForm(
                        connection: connection,
                        albumCount: albumCount,
                        trackCount: trackCount,
                        offlineCacheBytes: offlineCacheBytes,
                        isLoading: isLoading,
                        isDisconnecting: isDisconnecting,
                        progressText: progressText,
                        message: message,
                        onConnect: onConnect,
                        onRefresh: onRefresh,
                        onDisconnect: onDisconnect,
                        onCancel: onCancel,
                        onOpenLibrary: onOpenLibrary,
                        onClearOfflineCache: onClearOfflineCache
                    )
                }
            }
        }
        .onChange(of: path) { _, newPath in
            if !newPath.isEmpty { onExpandSheet() }
        }
        .interactiveDismissDisabled(isLoading || importCoordinator.busy)
        .preferredColorScheme(.dark)
    }

    // MARK: - Hub Sections

    private var heroHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("IMPORT · TAPE LIBRARY")
                .font(.custom("GeistMono-Regular", size: 9.5))
                .tracking(1.4)
                .foregroundStyle(accent)
            Text("把音乐装进磁带")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(ivory)
        }
    }

    private var resumePreviewBanner: some View {
        Button {
            push(.local(nil))
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "tray.full.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 34, height: 34)
                    .background(accent, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("继续上次导入预览")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ivory)
                    Text("\(importCoordinator.validAudioCount) 首曲目待确认保存")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.60))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accent)
            }
            .padding(14)
            .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(accent.opacity(0.45), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("source.resumePreview")
    }

    private var localImportSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("本机文件直导", trailing: "单批 200 项 · 4 GB")

            HStack(spacing: 11) {
                quickActionTile(
                    title: "整专文件夹",
                    subtitle: "自动匹配歌词与封面",
                    icon: "folder.badge.plus",
                    badge: "推荐",
                    highlighted: true,
                    id: "source.quickFolder"
                ) {
                    push(.local(.folder))
                }

                quickActionTile(
                    title: "多选文件",
                    subtitle: "音频 · LRC · 封面",
                    icon: "doc.badge.plus",
                    badge: nil,
                    highlighted: false,
                    id: "source.quickFiles"
                ) {
                    push(.local(.files))
                }
            }
            .disabled(isLoading)

            Button {
                push(.local(nil))
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                    Text("本地导入全部选项与配图说明")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.white.opacity(0.76))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.36))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(surface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(isLoading)
            .accessibilityIdentifier("source.local")
        }
    }

    private func quickActionTile(
        title: String,
        subtitle: String,
        icon: String,
        badge: String?,
        highlighted: Bool,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(highlighted ? accent : ivory)
                        .frame(width: 38, height: 38)
                        .background(
                            (highlighted ? accent.opacity(0.16) : Color.white.opacity(0.07)),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                    Spacer(minLength: 4)
                    if let badge {
                        Text(badge)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(accent, in: Capsule())
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundStyle(ivory)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.54))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(highlighted ? accent.opacity(0.42) : hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private var serverSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("自建音乐服务器", trailing: connection == nil ? "Subsonic API" : "已连接")

            VStack(spacing: 0) {
                Button {
                    push(.navidrome)
                } label: {
                    HStack(spacing: 13) {
                        ZStack(alignment: .bottomTrailing) {
                            Image(systemName: "server.rack")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(connection == nil ? .white.opacity(0.75) : Color.green)
                                .frame(width: 42, height: 42)
                                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(hairline, lineWidth: 1))
                            if connection != nil {
                                Circle()
                                    .fill(Color.green)
                                    .frame(width: 8, height: 8)
                                    .overlay(Circle().stroke(Color(white: 0.105), lineWidth: 1.5))
                                    .offset(x: 2, y: 2)
                            }
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Navidrome")
                                .font(.headline)
                                .foregroundStyle(ivory)
                            Text(connection?.baseURL.host ?? "连接你的自建音乐服务器")
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.60))
                                .lineLimit(1)
                            Text(navidromeMeta)
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.42))
                                .lineLimit(1)
                        }

                        Spacer(minLength: 6)

                        if connection != nil && !isLoading {
                            Button {
                                onRefresh()
                            } label: {
                                Text("刷新")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(ivory)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(Color.white.opacity(0.11), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("source.navidrome.quickRefresh")
                        }

                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.36))
                    }
                    .padding(14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("source.navidrome")

                if isLoading {
                    Divider().overlay(hairline).padding(.horizontal, 14)
                    HStack(spacing: 10) {
                        ProgressView().tint(accent)
                        Text(progressText.isEmpty ? "正在同步音乐库…" : progressText)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.76))
                            .lineLimit(1)
                        Spacer()
                        if !isDisconnecting {
                            Button("取消", action: onCancel)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(accent)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                }

                if let message, !message.isEmpty {
                    Divider().overlay(hairline).padding(.horizontal, 14)
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                }
            }
            .background(surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(hairline, lineWidth: 1))
        }
    }

    private var navidromeMeta: String {
        guard connection != nil else { return "自动同步远端专辑、封面与 LRC 歌词" }
        var text = "\(albumCount) 张专辑 · \(trackCount) 首音乐"
        if offlineCacheBytes > 0 {
            let size = ByteCountFormatter.string(fromByteCount: offlineCacheBytes, countStyle: .file)
            text += " · 离线 \(size)"
        }
        return text
    }

    private var librarySummaryFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "recordingtape")
                    .font(.system(size: 11))
                    .foregroundStyle(accent.opacity(0.85))
                Text("本机已有 \(localAlbumCount) 盘磁带 · \(localTrackCount) 首本地曲目")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.58))
            }
            Text("支持 MP3 / M4A / FLAC / ALAC / WAV / AIFF、内嵌与同名 LRC/TXT 歌词、目录及相册封面；预览页可将散歌一键合并为同一盘磁带。")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.38))
                .lineSpacing(3)
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    private func sectionLabel(_ title: String, trailing: String) -> some View {
        HStack {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.68))
            Spacer()
            Text(trailing)
                .font(.custom("GeistMono-Regular", size: 9.5))
                .foregroundStyle(.white.opacity(0.36))
        }
        .padding(.horizontal, 2)
    }

    private func push(_ route: Route) {
        onExpandSheet()
        path.append(route)
    }
}

private struct OneTapeServerForm: View {
    let connection: NavidromeConnection?
    let albumCount: Int
    let trackCount: Int
    var offlineCacheBytes: Int64 = 0
    let isLoading: Bool
    let isDisconnecting: Bool
    let progressText: String
    let message: String?
    let onConnect: (String, String, String) -> Void
    let onRefresh: () -> Void
    let onDisconnect: () -> Void
    let onCancel: () -> Void
    let onOpenLibrary: () -> Void
    var onClearOfflineCache: () -> Void = {}
    @State private var address = ""
    @State private var username = ""
    @State private var password = ""
    @State private var confirmingDisconnect = false
    @FocusState private var field: Field?
    private enum Field { case address, username, password }

    var body: some View {
        Form {
            if isLoading {
                Section {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text(progressText.isEmpty ? "正在读取音乐库…" : progressText)
                            .accessibilityIdentifier("navidrome.progress")
                    }
                    if !isDisconnecting {
                        Button("取消读取", role: .cancel, action: onCancel)
                            .accessibilityIdentifier("navidrome.cancel")
                    }
                }
            }
            if let message {
                Section {
                    Text(message).foregroundStyle(.orange)
                        .accessibilityIdentifier("navidrome.notice")
                }
            }
            if let connection {
                Section("已连接") {
                    Label(connection.baseURL.host ?? "Navidrome", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("\(albumCount) 张专辑 · \(trackCount) 首音乐")
                        .accessibilityIdentifier("navidrome.catalogSummary")
                    Button("查看音乐库", action: onOpenLibrary)
                        .disabled(isLoading)
                        .accessibilityIdentifier("navidrome.openLibrary")
                    Button("刷新音乐库", action: onRefresh).disabled(isLoading)
                        .accessibilityIdentifier("navidrome.refresh")
                    if offlineCacheBytes > 0 {
                        HStack {
                            Text("离线磁带缓存")
                            Spacer()
                            Text(ByteCountFormatter.string(fromByteCount: offlineCacheBytes, countStyle: .file))
                                .foregroundStyle(.secondary)
                        }
                        Button("清理全部离线缓存", role: .destructive, action: onClearOfflineCache)
                            .disabled(isLoading)
                            .accessibilityIdentifier("navidrome.clearOfflineCache")
                    }
                    Button("断开此设备的连接", role: .destructive) { confirmingDisconnect = true }
                        .disabled(isLoading)
                        .accessibilityIdentifier("navidrome.disconnect")
                }
            }
            Section {
                TextField("https://music.example.com", text: $address)
                    .keyboardType(.URL).textContentType(.URL)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .focused($field, equals: .address)
                    .accessibilityLabel("服务器地址")
                    .accessibilityIdentifier("navidrome.address")
                TextField("用户名", text: $username)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .focused($field, equals: .username)
                    .accessibilityIdentifier("navidrome.username")
                SecureField("密码", text: $password)
                    .textContentType(.password).focused($field, equals: .password)
                    .submitLabel(.done)
                    .onSubmit { field = nil }
                    .accessibilityIdentifier("navidrome.password")
                Button("连接并读取音乐库") {
                    field = nil
                    onConnect(address, username, password)
                    password = ""
                }
                .disabled(isLoading || address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                          || username.isEmpty || password.isEmpty)
                .buttonStyle(.borderless)
                .accessibilityIdentifier("navidrome.connect")
            } header: {
                Text(connection == nil ? "音乐服务器" : "连接另一台服务器")
            } footer: {
                Text("音乐保留在你的服务器，通过网络播放。密码保存在此设备的钥匙串中。")
            }
            .disabled(isLoading)
        }
        .navigationTitle("Navidrome").navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background(Color(white: 0.055))
        .preferredColorScheme(.dark)
        .confirmationDialog("断开 Navidrome？", isPresented: $confirmingDisconnect, titleVisibility: .visible) {
            Button("断开连接", role: .destructive, action: onDisconnect)
                .accessibilityIdentifier("navidrome.confirmDisconnect")
            Button("取消", role: .cancel) {}
        } message: {
            Text("只移除此设备上的服务器连接和远端目录；本地音乐保留，不会删除服务器音乐。")
        }
        .onAppear {
            address = connection?.baseURL.absoluteString ?? ""
            username = connection?.username ?? ""
        }
        .onDisappear { password = "" }
    }
}
