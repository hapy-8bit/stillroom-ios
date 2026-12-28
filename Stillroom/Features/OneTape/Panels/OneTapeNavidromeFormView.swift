import SwiftUI

/// Navidrome connection, catalog management, and guided setup form presented inside the import hub.
struct OneTapeServerForm: View {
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
    @State private var guideVisible = false
    @FocusState private var field: Field?

    private enum Field { case address, username, password }

    private let guideURL = OneTapeSupportConfiguration.bundled().resolvedNavidromeGuideURL

    private var trimmedAddress: String {
        address.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var cleanedAddress: String {
        NavidromeClient.sanitizedUserInputAddress(address)
    }

    private var showsLoopbackWarning: Bool {
        NavidromeClient.isLoopbackAddress(cleanedAddress)
    }

    private var showsAutoCleanHint: Bool {
        !trimmedAddress.isEmpty && !showsLoopbackWarning && cleanedAddress != trimmedAddress
    }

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
            if connection == nil {
                guideCardSection(isConnected: false)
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
                TextField("http://192.168.1.10:4533 或域名", text: $address)
                    .keyboardType(.URL).textContentType(.URL)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .focused($field, equals: .address)
                    .accessibilityLabel("服务器地址")
                    .accessibilityIdentifier("navidrome.address")
                if showsLoopbackWarning {
                    Label("localhost / 127.0.0.1 指向手机本机，连电脑或 NAS 请填局域网 IP（如 192.168.1.10:4533）。",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .accessibilityIdentifier("navidrome.localhostWarning")
                } else if showsAutoCleanHint {
                    Label("连接时自动整理为：\(cleanedAddress)", systemImage: "wand.and.stars")
                        .font(.caption)
                        .foregroundStyle(Color(red: 0.95, green: 0.49, blue: 0.20))
                        .lineLimit(2)
                        .accessibilityIdentifier("navidrome.cleanHint")
                }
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
                    let submitted = NavidromeClient.sanitizedUserInputAddress(address)
                    address = submitted
                    onConnect(submitted, username, password)
                    password = ""
                }
                .disabled(isLoading || trimmedAddress.isEmpty || username.isEmpty || password.isEmpty)
                .buttonStyle(.borderless)
                .accessibilityIdentifier("navidrome.connect")
            } header: {
                Text(connection == nil ? "音乐服务器" : "连接另一台服务器")
            } footer: {
                Text("直接粘贴浏览器地址栏也能自动整理。音乐保留在你的服务器，密码仅保存在本机钥匙串。")
            }
            .disabled(isLoading)

            if connection != nil {
                guideCardSection(isConnected: true)
            }
        }
        .navigationTitle("Navidrome").navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background(Color(white: 0.055))
        .preferredColorScheme(.dark)
        .sheet(isPresented: $guideVisible) {
            OneTapeSafariSheet(url: guideURL)
                .ignoresSafeArea()
        }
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

    private func guideCardSection(isConnected: Bool) -> some View {
        Section {
            OneTapeNavidromeGuideCard(
                guideURL: guideURL,
                isConnected: isConnected,
                onOpenGuide: {
                    field = nil
                    guideVisible = true
                }
            )
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }
}

/// Compact industrial-style setup guide card with in-app Safari preview and ShareLink to computer.
struct OneTapeNavidromeGuideCard: View {
    let guideURL: URL
    let isConnected: Bool
    let onOpenGuide: () -> Void

    private let accent = Color(red: 0.95, green: 0.49, blue: 0.20)
    private let ivory = Color(red: 0.94, green: 0.94, blue: 0.91)
    private let surface = Color(white: 0.105)
    private let hairline = Color.white.opacity(0.09)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 11) {
                Image(systemName: "book.pages.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 36, height: 36)
                    .background(accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(isConnected ? "出门 5G 听歌与排错指南" : "不会搭建 Navidrome？")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ivory)
                    Text("Win / Mac / NAS 5 分钟图文教程 · 含 Tailscale 5G 方案")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.56))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 10) {
                Button(action: onOpenGuide) {
                    Label("查看图文指南", systemImage: "doc.text.magnifyingglass")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("navidrome.guide.open")

                ShareLink(
                    item: guideURL,
                    subject: Text("One Cassette × Navidrome 私人曲库指南"),
                    message: Text("在电脑上打开这份 5 分钟搭建图文指南，照着装好 Navidrome 后用 One Cassette 扫码或填 IP 连接：")
                ) {
                    Label("发到电脑", systemImage: "laptopcomputer.and.arrow.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(ivory)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(hairline, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("navidrome.guide.share")
            }
        }
        .padding(14)
        .background(surface, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(accent.opacity(isConnected ? 0.22 : 0.38), lineWidth: 1)
        )
    }
}
