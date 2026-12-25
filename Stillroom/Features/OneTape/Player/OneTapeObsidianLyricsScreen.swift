import SwiftUI

/// Obsidian dark-glass VFD/OLED synchronized lyrics display (`.lyrics`) fitted to
/// the physical 264.39×165.63pt (and rotated 165.63×264.39pt) deck LCD bezel.
/// Pure SwiftUI typography + Canvas progress rail; zero bitmap assets.
struct OneTapeObsidianLyricsScreen: View {
    let readout: OneTapePlaybackReadout
    let lyricsState: OneTapeLyricsState
    let state: OneTapeObsidianAudioState
    var isPreview: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var snapshot: OneTapeLCDLyricsSnapshot {
        OneTapeLCDLyricsProjection.project(
            state: lyricsState,
            position: readout.positionSeconds,
            duration: readout.durationSeconds,
            hasTrack: readout.hasTrack,
            isPreview: isPreview
        )
    }

    private var titleText: String {
        if readout.hasTrack {
            let trimmed = readout.title.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "未命名歌曲" : trimmed
        }
        return isPreview ? "One Cassette" : "还没有磁带"
    }

    private var artistText: String {
        if readout.hasTrack {
            let trimmed = readout.artist.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "未知艺人" : trimmed
        }
        return isPreview ? "STILLROOM AUDIO" : "在音乐库添加音乐"
    }

    private var elapsedLabel: String {
        readout.hasTrack ? readout.positionLabel : (isPreview ? "1:24" : "--:--")
    }

    private var remainingLabel: String {
        readout.hasTrack ? readout.screenRemainingLabel : (isPreview ? "-2:46" : "--:--")
    }

    private var trackNumber: String {
        readout.hasTrack ? readout.trackLabel : (isPreview ? "01/08" : "--/--")
    }

    private var sideCode: String {
        let sideA = readout.trackCount <= 1 || readout.trackIndex < readout.trackCount / 2
        return sideA ? "A" : "B"
    }

    private var progressFraction: Double {
        if readout.hasTrack { return min(1, max(0, readout.fraction)) }
        return isPreview ? 0.36 : 0
    }

    private var isLive: Bool { (readout.isPlaying && !readout.isPreparing) || isPreview }

    private var transitionKey: String {
        let indexTag = snapshot.lineIndex.map(String.init) ?? "intro"
        return "\(readout.trackID)|\(snapshot.mode)|\(indexTag)|\(snapshot.active?.primary ?? "")"
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let isTall = size.height > size.width
            ZStack {
                OneTapeObsidianGlassBackdrop(energy: state.rms * 0.65)

                VStack(alignment: .leading, spacing: 0) {
                    masthead(isTall: isTall)

                    Rectangle()
                        .fill(OneTapeObsidianPalette.ivory.opacity(0.11))
                        .frame(height: 0.6)
                        .padding(.top, 5)

                    lyricStage(isTall: isTall)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .clipped()

                    footer(isTall: isTall)
                }
                .padding(.horizontal, 12.5)
                .padding(.vertical, isTall ? 12 : 8.5)
            }
        }
    }

    // MARK: - Top Telemetry Masthead

    private func masthead(isTall: Bool) -> some View {
        let syncedBadge = (snapshot.mode == .timed || snapshot.mode == .preview) && isLive
        return HStack(spacing: 6) {
            Text(snapshot.badgeLabel)
                .font(.custom("GeistMono-Regular", size: 6.4))
                .tracking(0.85)
                .foregroundStyle(
                    syncedBadge
                        ? OneTapeObsidianPalette.amberCore
                        : OneTapeObsidianPalette.ivory.opacity(0.76)
                )
                .padding(.horizontal, 4.5)
                .padding(.vertical, 1.5)
                .overlay {
                    RoundedRectangle(cornerRadius: 1.5)
                        .strokeBorder(
                            syncedBadge
                                ? OneTapeObsidianPalette.amber.opacity(0.60)
                                : OneTapeObsidianPalette.ivory.opacity(0.28),
                            lineWidth: 0.65
                        )
                }

            Text(titleText)
                .font(.system(size: isTall ? 8.5 : 8.8, weight: .medium))
                .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.62))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 4)

            HStack(spacing: 4) {
                Circle()
                    .fill(isLive ? OneTapeObsidianPalette.amber : OneTapeObsidianPalette.ivory.opacity(0.26))
                    .frame(width: 3.8, height: 3.8)
                    .shadow(color: isLive ? OneTapeObsidianPalette.amber.opacity(0.72) : .clear, radius: 3)
                Text(elapsedLabel)
                    .font(.custom("GeistMono-Regular", size: 7.8))
                    .monospacedDigit()
                    .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.78))
            }
        }
    }

    // MARK: - Center Synchronized Lyric Stage

    @ViewBuilder
    private func lyricStage(isTall: Bool) -> some View {
        if let active = snapshot.active {
            VStack(alignment: .leading, spacing: isTall ? 8 : 5) {
                if isTall, let prevFar = snapshot.previousFar {
                    contextText(prevFar, size: 9.2, opacity: 0.16)
                }
                if let prev = snapshot.previous {
                    contextText(prev, size: isTall ? 10.0 : 9.8, opacity: 0.28)
                }

                activeCueView(active, isTall: isTall)

                if let next = snapshot.next {
                    contextText(next, size: isTall ? 10.2 : 10.0, opacity: 0.42)
                }
                if isTall, let nextFar = snapshot.nextFar {
                    contextText(nextFar, size: 9.2, opacity: 0.20)
                }
            }
            .id(transitionKey)
            .transition(
                reduceMotion
                    ? .identity
                    : .asymmetric(
                        insertion: .opacity.combined(with: .offset(y: 4)),
                        removal: .opacity.combined(with: .offset(y: -4))
                    )
            )
            .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: transitionKey)
            .padding(.vertical, 4)
        } else if snapshot.mode == .loading {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(OneTapeObsidianPalette.amber.opacity(0.85))
                        .frame(width: 4.5, height: 4.5)
                    Text(snapshot.statusMessage ?? "正在读取歌词…")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.76))
                }
                Text(artistText)
                    .font(.system(size: 9.2))
                    .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.38))
                    .lineLimit(1)
            }
        } else {
            // Graceful instrumental / no-lyrics fallback keeps the LCD handsome and legible.
            VStack(alignment: .leading, spacing: isTall ? 7 : 4) {
                Text(titleText)
                    .font(.system(size: isTall ? 13.5 : 14.5, weight: .semibold))
                    .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.88))
                    .lineLimit(isTall ? 3 : 2)
                    .minimumScaleFactor(0.8)
                Text(artistText)
                    .font(.system(size: 9.5))
                    .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.46))
                    .lineLimit(1)
                HStack(spacing: 4.5) {
                    Image(systemName: "text.quote")
                        .font(.system(size: 8.0, weight: .medium))
                        .foregroundStyle(OneTapeObsidianPalette.amber.opacity(0.70))
                    Text(snapshot.statusMessage ?? "暂无歌词")
                        .font(.system(size: 8.8, weight: .regular))
                        .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.38))
                        .lineLimit(1)
                }
                .padding(.top, 2)
            }
        }
    }

    private func contextText(_ text: String, size: CGFloat, opacity: Double) -> some View {
        Text(text)
            .font(.system(size: size, weight: .regular))
            .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(opacity))
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.leading, 8.5)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func activeCueView(_ entry: OneTapeLCDLyricEntry, isTall: Bool) -> some View {
        let primarySize: CGFloat = {
            if entry.isInterlude { return 11.5 }
            if entry.secondary != nil { return isTall ? 12.0 : 12.4 }
            if entry.primary.count > 26 { return isTall ? 11.6 : 12.2 }
            return isTall ? 12.8 : 13.6
        }()
        let barColor = entry.isInterlude
            ? OneTapeObsidianPalette.ivory.opacity(0.34)
            : (isLive ? OneTapeObsidianPalette.amber : OneTapeObsidianPalette.ivory.opacity(0.74))

        return VStack(alignment: .leading, spacing: 2.5) {
            Text(entry.primary)
                .font(.system(size: primarySize, weight: entry.isInterlude ? .medium : .semibold))
                .foregroundStyle(
                    entry.isInterlude
                        ? OneTapeObsidianPalette.ivory.opacity(0.56)
                        : OneTapeObsidianPalette.ivory.opacity(0.98)
                )
                .tracking(entry.isInterlude ? 2.0 : 0.1)
                .lineSpacing(1.4)
                .lineLimit(entry.secondary == nil ? (isTall ? 3 : 2) : (isTall ? 2 : 1))
                .minimumScaleFactor(0.84)
                .fixedSize(horizontal: false, vertical: true)

            if let secondary = entry.secondary {
                Text(secondary)
                    .font(.system(size: isTall ? 9.6 : 9.5, weight: .regular))
                    .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.62))
                    .lineLimit(isTall ? 2 : 1)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.leading, 8.5)
        .padding(.vertical, 3.5)
        .padding(.trailing, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            LinearGradient(
                colors: [
                    (entry.isInterlude ? OneTapeObsidianPalette.ivory : OneTapeObsidianPalette.amber)
                        .opacity(isLive ? 0.085 : 0.038),
                    .clear
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
        }
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 1.1)
                .fill(barColor)
                .frame(width: 2.2)
                .padding(.vertical, 3)
                .shadow(
                    color: (!entry.isInterlude && isLive) ? OneTapeObsidianPalette.amber.opacity(0.65) : .clear,
                    radius: 4
                )
        }
    }

    // MARK: - Bottom Telemetry & Illuminated Progress Rail

    private func footer(isTall: Bool) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                if let counter = snapshot.counterLabel {
                    Text(counter)
                        .font(.custom("GeistMono-Regular", size: 6.8))
                        .monospacedDigit()
                        .tracking(0.5)
                        .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.46))
                    if !isTall {
                        Text("·")
                            .font(.system(size: 7))
                            .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.24))
                        Text(artistText)
                            .font(.system(size: 7.8))
                            .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.38))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                } else {
                    Text("\(trackNumber) · SIDE \(sideCode)")
                        .font(.custom("GeistMono-Regular", size: 6.8))
                        .monospacedDigit()
                        .tracking(0.5)
                        .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.40))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                microEqualizer

                Text(remainingLabel)
                    .font(.custom("GeistMono-Regular", size: 7.6))
                    .monospacedDigit()
                    .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.44))
            }

            progressRail(isTall: isTall)
                .frame(height: 8)
        }
    }

    private var microEqualizer: some View {
        HStack(spacing: 1.8) {
            ForEach(0..<5, id: \.self) { idx in
                let band = state.bands[min(state.bands.count - 1, idx * 4 + 2)]
                let h = isLive ? max(2.0, min(7.5, 2.0 + band * 6.2)) : 2.0
                RoundedRectangle(cornerRadius: 0.6)
                    .fill(
                        idx == 4 && band > 0.55
                            ? OneTapeObsidianPalette.amber
                            : OneTapeObsidianPalette.ivory.opacity(isLive ? 0.68 : 0.20)
                    )
                    .frame(width: 1.4, height: h)
            }
        }
        .frame(height: 8, alignment: .center)
    }

    private func progressRail(isTall: Bool) -> some View {
        Canvas { context, size in
            let midY = size.height * 0.5
            let ticks = isTall ? 19 : 31
            let progressX = CGFloat(progressFraction) * size.width

            for idx in 0..<ticks {
                let u = Double(idx) / Double(ticks - 1)
                let x = CGFloat(u) * size.width
                let isMajor = idx % 5 == 0
                let halfH: CGFloat = isMajor ? 2.6 : 1.3
                let played = x <= progressX
                var tick = Path()
                tick.move(to: CGPoint(x: x, y: midY - halfH))
                tick.addLine(to: CGPoint(x: x, y: midY + halfH))
                context.stroke(
                    tick,
                    with: .color(OneTapeObsidianPalette.ivory.opacity(played ? 0.46 : 0.13)),
                    lineWidth: isMajor ? 0.8 : 0.55
                )
            }

            var playedLine = Path()
            playedLine.move(to: CGPoint(x: 0, y: midY))
            playedLine.addLine(to: CGPoint(x: progressX, y: midY))
            context.stroke(
                playedLine,
                with: .color(OneTapeObsidianPalette.ivory.opacity(0.84)),
                style: StrokeStyle(lineWidth: 1.2, lineCap: .round)
            )

            let cursorX = min(size.width - 1.5, max(1.5, progressX))
            let glowRect = CGRect(x: cursorX - 3.0, y: midY - 3.8, width: 6.0, height: 7.6)
            context.fill(
                Path(roundedRect: glowRect, cornerRadius: 2.0),
                with: .color(OneTapeObsidianPalette.amber.opacity(isLive ? 0.30 : 0.12))
            )
            let cursorRect = CGRect(x: cursorX - 1.0, y: midY - 3.4, width: 2.0, height: 6.8)
            context.fill(
                Path(roundedRect: cursorRect, cornerRadius: 0.9),
                with: .color(isLive ? OneTapeObsidianPalette.amberCore : OneTapeObsidianPalette.ivory.opacity(0.72))
            )
        }
    }
}
