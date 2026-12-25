import SwiftUI
import UIKit

/// Obsidian Cassette J-Card scrolling lyrics liner sheet.
/// Supports local imported LRC/TXT and Navidrome OpenSubsonic synced/plain lyrics
/// without altering any of the 6 physical deck LCD styles.
struct OneTapeJCardLyricsView: View {
    let track: Track?
    let artwork: UIImage?
    let position: TimeInterval
    let duration: TimeInterval
    let isPlaying: Bool
    let trackIndex: Int
    let trackCount: Int
    @ObservedObject var lyricsService: OneTapeLyricsService
    var isLCDLyricsActive: Bool = false
    var onPinToLCD: (() -> Void)? = nil
    let onSeek: (TimeInterval) -> Void
    let onTogglePlayback: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var userScrolled = false
    @State private var resumeScrollTask: Task<Void, Never>?

    private let accent = Color(red: 0.95, green: 0.49, blue: 0.20)
    private let ivory = Color(red: 0.94, green: 0.94, blue: 0.91)

    private var sideCode: String {
        trackCount <= 1 || trackIndex < trackCount / 2 ? "SIDE A" : "SIDE B"
    }

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 22)
                    .padding(.top, 20)
                    .padding(.bottom, 14)

                Rectangle()
                    .fill(.white.opacity(0.08))
                    .frame(height: 0.6)
                    .padding(.horizontal, 22)

                contentBody

                miniTransportFooter
                    .padding(.horizontal, 22)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
            }
        }
        .preferredColorScheme(.dark)
        .onDisappear {
            resumeScrollTask?.cancel()
            resumeScrollTask = nil
        }
    }

    private var backdrop: some View {
        ZStack {
            Color(white: 0.055).ignoresSafeArea()
            if let artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
                    .blur(radius: 72)
                    .opacity(0.22)
                    .ignoresSafeArea()
            }
            LinearGradient(
                colors: [.black.opacity(0.28), Color(white: 0.05).opacity(0.92)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Group {
                if let artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Color.white.opacity(0.06)
                        Image(systemName: "opticaldisc")
                            .font(.system(size: 18))
                            .foregroundStyle(.white.opacity(0.35))
                    }
                }
            }
            .frame(width: 46, height: 46)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 0.8))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("J-CARD LINER · \(sideCode)")
                        .font(.custom("GeistMono-Regular", size: 9.5))
                        .tracking(1.4)
                        .foregroundStyle(accent)
                    if trackCount > 0 {
                        Text(String(format: "%02d/%02d", trackIndex + 1, max(1, trackCount)))
                            .font(.custom("GeistMono-Regular", size: 9.5))
                            .foregroundStyle(.white.opacity(0.38))
                    }
                }
                Text(track?.title ?? "未选择磁带")
                    .font(.system(size: 16.5, weight: .semibold))
                    .foregroundStyle(ivory)
                    .lineLimit(1)
                if let track {
                    Text("\(track.artist) · \(track.album)")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.48))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let onPinToLCD {
                Button {
                    onPinToLCD()
                    dismiss()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "rectangle.inset.filled")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(isLCDLyricsActive ? "LCD 显示中" : "LCD 显示")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .foregroundStyle(isLCDLyricsActive ? .black : ivory.opacity(0.88))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        isLCDLyricsActive ? accent : Color.white.opacity(0.11),
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isLCDLyricsActive ? "LCD 屏幕已开启歌词显示" : "切换 LCD 屏幕显示同步歌词")
                .accessibilityIdentifier("lyrics.pinLCD")
            }
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(width: 32, height: 32)
                    .background(.white.opacity(0.10), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭歌词")
            .accessibilityIdentifier("lyrics.close")
        }
    }

    @ViewBuilder
    private var contentBody: some View {
        switch lyricsService.state {
        case .idle, .empty:
            emptyPlaceholder(
                title: "这首曲目暂无内页歌词",
                subtitle: "本地曲目支持自动读取 MP3/M4A/FLAC/WAV/AIFF 内嵌歌词，也可同行导入 .lrc / .txt；Navidrome 曲目会自动拉取服务器同步或纯文本歌词。"
            )
        case .loading:
            VStack(spacing: 12) {
                ProgressView().tint(accent)
                Text("正在读取内页歌词…")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            emptyPlaceholder(title: message, subtitle: "检查网络连接后重新打开歌词页即可重试。")
        case .plain(let lines):
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("纯文本歌词")
                        .font(.custom("GeistMono-Regular", size: 10))
                        .tracking(1.2)
                        .foregroundStyle(.white.opacity(0.36))
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(size: 17, weight: .regular))
                            .foregroundStyle(ivory.opacity(0.82))
                            .lineSpacing(5)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
            }
            .scrollIndicators(.hidden)
        case .timed(let lines):
            timedLyricsList(lines)
        }
    }

    private func timedLyricsList(_ lines: [LyricLine]) -> some View {
        let activeIdx = Lyrics.activeIndex(in: lines, at: position)
        return ScrollViewReader { proxy in
            ZStack(alignment: .bottomTrailing) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(Array(lines.enumerated()), id: \.element.id) { index, line in
                            let isActive = index == activeIdx
                            let isPast = activeIdx.map { index < $0 } ?? false
                            Button {
                                userScrolled = false
                                onSeek(line.time)
                            } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Text(MediaTime.label(line.time))
                                        .font(.custom("GeistMono-Regular", size: 10.5))
                                        .foregroundStyle(isActive ? accent : .white.opacity(0.24))
                                        .frame(width: 36, alignment: .leading)
                                    Text(line.text.isEmpty ? "· · ·" : line.text)
                                        .font(.system(size: isActive ? 21 : 17, weight: isActive ? .semibold : .regular))
                                        .foregroundStyle(isActive ? ivory : ivory.opacity(isPast ? 0.34 : 0.50))
                                        .lineSpacing(4)
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .id(line.id)
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: isActive)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 36)
                }
                .scrollIndicators(.hidden)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 8).onChanged { _ in
                        markManualScroll()
                    }
                )
                .onChange(of: activeIdx) { _, nextIndex in
                    guard !userScrolled, let nextIndex, lines.indices.contains(nextIndex) else { return }
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.36)) {
                        proxy.scrollTo(lines[nextIndex].id, anchor: .center)
                    }
                }
                .onAppear {
                    if let activeIdx, lines.indices.contains(activeIdx) {
                        proxy.scrollTo(lines[activeIdx].id, anchor: .center)
                    }
                }

                if userScrolled, let activeIdx, lines.indices.contains(activeIdx) {
                    Button {
                        userScrolled = false
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
                            proxy.scrollTo(lines[activeIdx].id, anchor: .center)
                        }
                    } label: {
                        Label("回到当前句", systemImage: "scope")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 20)
                    .padding(.bottom, 12)
                }
            }
        }
    }

    private func markManualScroll() {
        userScrolled = true
        resumeScrollTask?.cancel()
        resumeScrollTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            userScrolled = false
        }
    }

    private func emptyPlaceholder(title: String, subtitle: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "text.quote")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(.white.opacity(0.28))
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white.opacity(0.76))
            Text(subtitle)
                .font(.system(size: 12.5))
                .foregroundStyle(.white.opacity(0.42))
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.horizontal, 36)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var miniTransportFooter: some View {
        HStack(spacing: 12) {
            Text(MediaTime.label(position))
                .font(.custom("GeistMono-Regular", size: 11))
                .foregroundStyle(.white.opacity(0.46))
                .frame(width: 38, alignment: .leading)
            GeometryReader { geo in
                let fraction = duration > 0 ? min(1, max(0, position / duration)) : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.10)).frame(height: 3)
                    Capsule().fill(accent).frame(width: geo.size.width * fraction, height: 3)
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 20)
            Text(MediaTime.label(duration))
                .font(.custom("GeistMono-Regular", size: 11))
                .foregroundStyle(.white.opacity(0.46))
                .frame(width: 38, alignment: .trailing)
            Button(action: onTogglePlayback) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 32, height: 32)
                    .background(ivory, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlaying ? "暂停" : "播放")
        }
    }
}
