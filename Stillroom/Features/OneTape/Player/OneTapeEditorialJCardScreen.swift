import SwiftUI

/// Luxury dark-glass Swiss / Japanese Cassette J-Card editorial screen (`.name`).
/// Replaces noisy dot-matrix sand text with museum-grade typography, a machined
/// rotating reel emblem, and a precision illuminated tape progress rail.
struct OneTapeEditorialJCardScreen: View {
    let readout: OneTapePlaybackReadout
    let state: OneTapeObsidianAudioState
    var isPreview: Bool = false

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

    private var isCJK: Bool {
        titleText.unicodeScalars.contains { scalar in
            (0x4E00...0x9FFF).contains(scalar.value) || (0x3040...0x30FF).contains(scalar.value)
        }
    }

    private var trackLabel: String {
        readout.hasTrack ? readout.trackLabel : (isPreview ? "01/08" : "--/--")
    }

    private var sideCode: String {
        let sideA = readout.trackCount <= 1 || readout.trackIndex < readout.trackCount / 2
        return sideA ? "A" : "B"
    }

    private var elapsedLabel: String {
        readout.hasTrack ? readout.positionLabel : (isPreview ? "1:24" : "--:--")
    }

    private var remainingLabel: String {
        readout.hasTrack ? readout.remainingLabel : (isPreview ? "-3:12" : "--:--")
    }

    private var progressFraction: Double {
        if readout.hasTrack { return min(1, max(0, readout.fraction)) }
        return isPreview ? 0.34 : 0
    }

    private var isLive: Bool { (readout.isPlaying && !readout.isPreparing) || isPreview }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let isTall = size.height > size.width
            ZStack {
                OneTapeObsidianGlassBackdrop(energy: state.rms * 0.85)

                VStack(alignment: .leading, spacing: 0) {
                    masthead(isTall: isTall)

                    Rectangle()
                        .fill(OneTapeObsidianPalette.ivory.opacity(0.12))
                        .frame(height: 0.6)
                        .padding(.top, 7)

                    Spacer(minLength: 6)

                    heroTypography(isTall: isTall)

                    Spacer(minLength: 8)

                    progressFooter(isTall: isTall)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, isTall ? 14 : 11)
            }
        }
    }

    private func masthead(isTall: Bool) -> some View {
        HStack(spacing: 7) {
            Text("SIDE \(sideCode)")
                .font(.custom("GeistMono-Regular", size: 6.8))
                .tracking(0.9)
                .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.84))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .overlay {
                    RoundedRectangle(cornerRadius: 1.5)
                        .strokeBorder(OneTapeObsidianPalette.ivory.opacity(0.32), lineWidth: 0.65)
                }

            Text("NO. \(trackLabel)")
                .font(.custom("GeistMono-Regular", size: 7.4))
                .monospacedDigit()
                .tracking(0.6)
                .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.46))

            Spacer(minLength: 4)

            if !isTall {
                microEqualizer
            }

            reelEmblem
                .frame(width: 17, height: 17)
        }
    }

    private func heroTypography(isTall: Bool) -> some View {
        VStack(alignment: .leading, spacing: isTall ? 8 : 4) {
            Text(titleText)
                .font(titleFont(isTall: isTall))
                .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.96))
                .lineLimit(isTall ? 3 : 2)
                .minimumScaleFactor(0.68)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                if isLive {
                    Circle()
                        .fill(OneTapeObsidianPalette.amber)
                        .frame(width: 3.8, height: 3.8)
                        .shadow(color: OneTapeObsidianPalette.amber.opacity(0.75), radius: 3)
                }
                Text(artistText)
                    .font(.system(size: isTall ? 10.5 : 9.6, weight: .regular))
                    .tracking(0.4)
                    .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.52))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func progressFooter(isTall: Bool) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(elapsedLabel)
                    .font(.custom("GeistMono-Regular", size: 8.2))
                    .monospacedDigit()
                    .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.84))
                Spacer()
                if isTall {
                    microEqualizer
                    Spacer()
                }
                Text(remainingLabel)
                    .font(.custom("GeistMono-Regular", size: 8.2))
                    .monospacedDigit()
                    .foregroundStyle(OneTapeObsidianPalette.ivory.opacity(0.42))
            }

            Canvas { context, size in
                let midY = size.height * 0.5
                let ticks = isTall ? 21 : 33
                let progressX = CGFloat(progressFraction) * size.width

                // Subtle acoustic ruler ticks along the tape rail.
                for idx in 0..<ticks {
                    let u = Double(idx) / Double(ticks - 1)
                    let x = CGFloat(u) * size.width
                    let isMajor = idx % 4 == 0
                    let halfH: CGFloat = isMajor ? 3.2 : 1.7
                    let played = x <= progressX
                    var tick = Path()
                    tick.move(to: CGPoint(x: x, y: midY - halfH))
                    tick.addLine(to: CGPoint(x: x, y: midY + halfH))
                    context.stroke(
                        tick,
                        with: .color(OneTapeObsidianPalette.ivory.opacity(played ? 0.50 : 0.14)),
                        lineWidth: isMajor ? 0.85 : 0.6
                    )
                }

                // Luminous played track bar.
                var playedLine = Path()
                playedLine.move(to: CGPoint(x: 0, y: midY))
                playedLine.addLine(to: CGPoint(x: progressX, y: midY))
                context.stroke(playedLine, with: .color(OneTapeObsidianPalette.ivory.opacity(0.88)),
                               style: StrokeStyle(lineWidth: 1.3, lineCap: .round))

                // Braun signal-orange playhead cursor.
                let cursorX = min(size.width - 1.5, max(1.5, progressX))
                let glowRect = CGRect(x: cursorX - 3.5, y: midY - 5.2, width: 7.0, height: 10.4)
                context.fill(Path(roundedRect: glowRect, cornerRadius: 2.5),
                             with: .color(OneTapeObsidianPalette.amber.opacity(isLive ? 0.32 : 0.14)))
                let cursorRect = CGRect(x: cursorX - 1.15, y: midY - 4.4, width: 2.3, height: 8.8)
                context.fill(Path(roundedRect: cursorRect, cornerRadius: 1.0),
                             with: .color(isLive ? OneTapeObsidianPalette.amberCore : OneTapeObsidianPalette.ivory.opacity(0.75)))
            }
            .frame(height: 11)
        }
    }

    private var microEqualizer: some View {
        HStack(spacing: 2.2) {
            ForEach(0..<5, id: \.self) { idx in
                let band = state.bands[min(state.bands.count - 1, idx * 4 + 2)]
                let h = isLive ? max(2.2, min(9.0, 2.2 + band * 7.5)) : 2.2
                RoundedRectangle(cornerRadius: 0.7)
                    .fill(idx == 4 && band > 0.55
                        ? OneTapeObsidianPalette.amber
                        : OneTapeObsidianPalette.ivory.opacity(isLive ? 0.72 : 0.22))
                    .frame(width: 1.6, height: h)
            }
        }
        .frame(height: 10, alignment: .center)
    }

    private var reelEmblem: some View {
        Canvas { context, size in
            let cx = size.width * 0.5
            let cy = size.height * 0.5
            let outerR = min(cx, cy) - 1.0
            let innerR = outerR * 0.42
            let angle = state.phase * 1.45

            context.stroke(
                Path(ellipseIn: CGRect(x: cx - outerR, y: cy - outerR, width: outerR * 2, height: outerR * 2)),
                with: .color(OneTapeObsidianPalette.ivory.opacity(0.42)),
                lineWidth: 0.85
            )
            context.stroke(
                Path(ellipseIn: CGRect(x: cx - innerR, y: cy - innerR, width: innerR * 2, height: innerR * 2)),
                with: .color(OneTapeObsidianPalette.ivory.opacity(0.28)),
                lineWidth: 0.7
            )

            // 3 rotating machined cassette hub spokes (one highlighted in signal orange).
            for spoke in 0..<3 {
                let rad = angle + Double(spoke) * (2.0 * .pi / 3.0)
                var line = Path()
                line.move(to: CGPoint(x: cx + cos(rad) * innerR, y: cy + sin(rad) * innerR))
                line.addLine(to: CGPoint(x: cx + cos(rad) * (outerR - 0.8), y: cy + sin(rad) * (outerR - 0.8)))
                let color = spoke == 0
                    ? OneTapeObsidianPalette.amber.opacity(isLive ? 0.96 : 0.55)
                    : OneTapeObsidianPalette.ivory.opacity(0.62)
                context.stroke(line, with: .color(color),
                               style: StrokeStyle(lineWidth: spoke == 0 ? 1.25 : 0.9, lineCap: .round))
            }
        }
    }

    private func titleFont(isTall: Bool) -> Font {
        if isCJK {
            return .custom("STSongti-SC-Bold", size: isTall ? 17.5 : 19.5)
        }
        return .custom("InstrumentSerif-Italic", size: isTall ? 23.0 : 27.0)
    }
}
