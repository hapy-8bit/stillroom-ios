import SwiftUI
import UIKit

/// Companion Display & Inline Synced Lyrics stage hosted inside the left pane
/// of unfolded iPhone Duo (`OneTapeDuoLeftMode.display` / `.lyrics`).
/// Brings Stillroom's entire screen ecosystem (Classic LCD, Lyrics LCD, 5 Obsidian
/// instruments, Companion Girl, and Pixel Cat) into the dual-screen layout.
struct OneTapeDuoDisplayStage: View {
    let mode: OneTapeDuoLeftMode
    let appearance: OneTapeAppearance
    let readout: OneTapePlaybackReadout
    let lyricsState: OneTapeLyricsState
    let artwork: UIImage?
    let artworkColor: OneTapeTransportMaterial.RGB?
    let visualization: AudioVisualizationSignal?
    let queueTracks: [Track]
    let onCycleScreen: () -> Void
    let onOpenScreenCustomise: () -> Void
    let onSelectQueueTrack: (Track) -> Void
    let onSeek: (TimeInterval) -> Void
    let onPinLyricsToLCD: () -> Void
    let onRequestLyrics: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var companionInteractionID = 0
    @State private var pendingCompanionCycleTask: Task<Void, Never>?
    @State private var userScrolledLyrics = false
    @State private var resumeLyricsScrollTask: Task<Void, Never>?

    private let accent = Color(red: 0.96, green: 0.38, blue: 0.16)

    var body: some View {
        Group {
            switch mode {
            case .display:
                companionDisplayBody
            case .lyrics:
                inlineLyricsBody
            case .shelf:
                EmptyView()
            }
        }
        .onChange(of: appearance.screenStyle) { _, _ in
            pendingCompanionCycleTask?.cancel()
            pendingCompanionCycleTask = nil
        }
        .onChange(of: mode) { _, newMode in
            if newMode == .lyrics { onRequestLyrics() }
        }
        .onChange(of: readout.trackID) { _, _ in
            if mode == .lyrics { onRequestLyrics() }
        }
        .onAppear {
            if mode == .lyrics { onRequestLyrics() }
        }
        .onDisappear {
            pendingCompanionCycleTask?.cancel()
            pendingCompanionCycleTask = nil
            resumeLyricsScrollTask?.cancel()
            resumeLyricsScrollTask = nil
        }
    }

    // MARK: - Precision Companion Display + Active Tape Queue

    private var companionDisplayBody: some View {
        VStack(spacing: 12) {
            // Precision recessed dark-glass bezel housing Stillroom's real OneTapeDisplay
            GeometryReader { geo in
                let maxW = max(180, geo.size.width)
                let maxH = max(110, geo.size.height)
                let scale = min(maxW / 264.39, maxH / 165.63)
                let renderW = 264.39 * scale
                let renderH = 165.63 * scale

                Button(action: handleDisplayTap) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(white: 0.045))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [.white.opacity(0.18), .white.opacity(0.05), .white.opacity(0.14)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 1.0
                                    )
                            }
                            .shadow(color: .black.opacity(0.62), radius: 14, y: 6)

                        OneTapeDisplay(
                            style: appearance.screenStyle,
                            readout: readout,
                            lyricsState: lyricsState,
                            visualization: visualization,
                            quarterTurns: 0,
                            lcdMaterial: OneTapeLCDMaterial(appearance: appearance, artworkColor: artworkColor),
                            companionInteractionID: companionInteractionID
                        )
                        .scaleEffect(scale * 0.93)
                        .frame(width: renderW * 0.93, height: renderH * 0.93)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .frame(width: renderW, height: renderH)
                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .accessibilityIdentifier("duoDisplay.screen")
                .accessibilityLabel("副屏：\(appearance.screenStyle.resolvedStyle.customizationTitle)")
                .accessibilityHint(
                    appearance.screenStyle.resolvedStyle.isCompanion
                        ? "轻点切换屏幕样式，双击与角色互动"
                        : "轻点切换副屏样式"
                )
            }
            .frame(maxHeight: 245)
            .padding(.horizontal, 14)

            // Style caption + quick Screen Customise chip
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(readout.isPlaying ? accent : Color(white: 0.35))
                        .frame(width: 6, height: 6)
                    Text(appearance.screenStyle.resolvedStyle.customizationTitle)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.86))
                    Text(appearance.screenStyle.resolvedStyle.isCompanion ? "· 双击互动 / 单击切屏" : "· 轻点切屏")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.42))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
                    onOpenScreenCustomise()
                } label: {
                    Text("自定义")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.86))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.white.opacity(0.10), in: Capsule())
                        .overlay { Capsule().strokeBorder(.white.opacity(0.10), lineWidth: 0.6) }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("duoDisplay.customiseScreen")
            }
            .padding(.horizontal, 16)

            // Active tape Side A / Side B track queue directly beneath the display
            activeQueuePanel
        }
        .padding(.top, 8)
    }

    private var activeQueuePanel: some View {
        let split = queueTracks.count >= 2 ? queueTracks.count / 2 : queueTracks.count
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("当前磁带曲目")
                    .font(.custom("GeistMono-Regular", size: 10))
                    .tracking(1.1)
                    .foregroundStyle(.white.opacity(0.44))
                Spacer()
                if readout.hasTrack {
                    Text("\(readout.trackIndex + 1)/\(max(1, readout.trackCount))")
                        .font(.custom("GeistMono-Regular", size: 10))
                        .foregroundStyle(.white.opacity(0.44))
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 6)

            Rectangle().fill(.white.opacity(0.08)).frame(height: 0.6).padding(.horizontal, 14)

            if queueTracks.isEmpty {
                VStack(spacing: 6) {
                    Text("尚未装入磁带")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.54))
                    Text("切回「磁带架」轻点任一磁带即可装入右侧卡座。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.36))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(16)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 3) {
                        ForEach(Array(queueTracks.enumerated()), id: \.element.id) { index, track in
                            if index == 0 {
                                queueSideDivider("SIDE A")
                            } else if index == split && queueTracks.count >= 2 {
                                queueSideDivider("SIDE B")
                            }
                            let isCurrent = track.id == readout.trackID
                            Button {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.68)
                                onSelectQueueTrack(track)
                            } label: {
                                HStack(spacing: 10) {
                                    Text(String(format: "%02d", index + 1))
                                        .font(.custom("GeistMono-Regular", size: 10.5))
                                        .foregroundStyle(isCurrent ? accent : .white.opacity(0.36))
                                        .frame(width: 20, alignment: .leading)

                                    VStack(alignment: .leading, spacing: 1.5) {
                                        Text(track.title)
                                            .font(.system(size: 13, weight: isCurrent ? .semibold : .regular))
                                            .foregroundStyle(isCurrent ? accent : .white.opacity(0.88))
                                            .lineLimit(1)
                                        Text(track.artist)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.white.opacity(0.42))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    Text(MediaTime.label(track.duration))
                                        .font(.custom("GeistMono-Regular", size: 10.5))
                                        .foregroundStyle(.white.opacity(0.40))
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(isCurrent ? accent.opacity(0.13) : .clear)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(white: 0.055).opacity(0.92))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.white.opacity(0.08), lineWidth: 0.8)
                }
        )
        .padding(.horizontal, 12)
        .padding(.bottom, 14)
    }

    private func queueSideDivider(_ label: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.custom("GeistMono-Regular", size: 9))
                .tracking(1.1)
                .foregroundStyle(.white.opacity(0.36))
            Rectangle().fill(.white.opacity(0.06)).frame(height: 0.5)
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 2)
    }

    private func handleDisplayTap() {
        guard appearance.screenStyle.resolvedStyle.isCompanion, readout.hasTrack else {
            pendingCompanionCycleTask?.cancel()
            pendingCompanionCycleTask = nil
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
            onCycleScreen()
            return
        }
        if let pending = pendingCompanionCycleTask {
            pending.cancel()
            pendingCompanionCycleTask = nil
            companionInteractionID &+= 1
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.72)
            return
        }
        pendingCompanionCycleTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(230))
            guard !Task.isCancelled else { return }
            pendingCompanionCycleTask = nil
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
            onCycleScreen()
        }
    }

    // MARK: - Inline Synced Lyrics Stage

    private var inlineLyricsBody: some View {
        VStack(spacing: 0) {
            // Compact current-track header + "钉到副屏 LCD" chip
            HStack(spacing: 10) {
                Group {
                    if let artwork {
                        Image(uiImage: artwork).resizable().scaledToFill()
                    } else {
                        Color.white.opacity(0.07)
                            .overlay(Image(systemName: "opticaldisc").foregroundStyle(.white.opacity(0.32)))
                    }
                }
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 0.7)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(readout.hasTrack ? readout.title : "暂无播放曲目")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                    Text(readout.hasTrack ? readout.artist : "请从磁带架选择磁带")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.48))
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if readout.hasTrack {
                    let lcdActive = appearance.screenStyle.resolvedStyle == .lyrics
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
                        onPinLyricsToLCD()
                    } label: {
                        Text(lcdActive ? "副屏已显" : "钉到副屏")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(lcdActive ? .black : .white.opacity(0.84))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(lcdActive ? accent : Color.white.opacity(0.11), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("duoLyrics.pinLCD")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Rectangle().fill(.white.opacity(0.08)).frame(height: 0.6).padding(.horizontal, 16)

            lyricsContent
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(white: 0.05).opacity(0.92))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.white.opacity(0.08), lineWidth: 0.8)
                }
        )
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 14)
        .accessibilityIdentifier("duoLyrics.stage")
    }

    @ViewBuilder
    private var lyricsContent: some View {
        switch lyricsState {
        case .idle, .empty:
            lyricsPlaceholder(
                title: "当前曲目暂无同步歌词",
                subtitle: "支持自动读取音频内嵌歌词、同行导入 .lrc / .txt 与 Navidrome 服务器歌词。"
            )
        case .loading:
            VStack(spacing: 10) {
                ProgressView().tint(accent)
                Text("正在读取歌词…")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.white.opacity(0.48))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            lyricsPlaceholder(title: message, subtitle: "检查网络后重新切入歌词页即可重试。")
        case .plain(let lines):
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(size: 15.5))
                            .foregroundStyle(.white.opacity(0.80))
                            .lineSpacing(4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.vertical, 20)
            }
        case .timed(let lines):
            timedLyricsList(lines)
        }
    }

    private func timedLyricsList(_ lines: [LyricLine]) -> some View {
        let activeIdx = Lyrics.activeIndex(in: lines, at: readout.positionSeconds)
        return ScrollViewReader { proxy in
            ZStack(alignment: .bottomTrailing) {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(lines.enumerated()), id: \.element.id) { index, line in
                            let isActive = index == activeIdx
                            let isPast = activeIdx.map { index < $0 } ?? false
                            Button {
                                userScrolledLyrics = false
                                onSeek(line.time)
                            } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 9) {
                                    Text(MediaTime.label(line.time))
                                        .font(.custom("GeistMono-Regular", size: 9.5))
                                        .foregroundStyle(isActive ? accent : .white.opacity(0.24))
                                        .frame(width: 34, alignment: .leading)
                                    Text(line.text.isEmpty ? "· · ·" : line.text)
                                        .font(.system(size: isActive ? 18.5 : 15, weight: isActive ? .semibold : .regular))
                                        .foregroundStyle(isActive ? .white.opacity(0.96) : .white.opacity(isPast ? 0.34 : 0.52))
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.vertical, 2)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .id(line.id)
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: isActive)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 26)
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 8).onChanged { _ in markManualLyricsScroll() }
                )
                .onChange(of: activeIdx) { _, nextIdx in
                    guard !userScrolledLyrics, let nextIdx, lines.indices.contains(nextIdx) else { return }
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.34)) {
                        proxy.scrollTo(lines[nextIdx].id, anchor: .center)
                    }
                }
                .onAppear {
                    if let activeIdx, lines.indices.contains(activeIdx) {
                        proxy.scrollTo(lines[activeIdx].id, anchor: .center)
                    }
                }

                if userScrolledLyrics, let activeIdx, lines.indices.contains(activeIdx) {
                    Button {
                        userScrolledLyrics = false
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.28)) {
                            proxy.scrollTo(lines[activeIdx].id, anchor: .center)
                        }
                    } label: {
                        Label("回到当前句", systemImage: "scope")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(14)
                }
            }
        }
    }

    private func markManualLyricsScroll() {
        userScrolledLyrics = true
        resumeLyricsScrollTask?.cancel()
        resumeLyricsScrollTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            userScrolledLyrics = false
        }
    }

    private func lyricsPlaceholder(title: String, subtitle: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "text.quote")
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(.white.opacity(0.28))
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white.opacity(0.76))
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.42))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 26)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
