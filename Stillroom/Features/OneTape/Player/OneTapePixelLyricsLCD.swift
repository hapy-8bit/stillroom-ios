import SwiftUI

/// Standalone reflective monochrome pixel-LCD lyrics display (`.lyrics`).
/// Shares the exact `OneTapeLCDMaterial` surface, blinking paused clock, pixel
/// transport glyphs, `GeistPixel-Square` typography, and dot-matrix progress bar
/// of classic `.lcd` ("读数"), paired with smooth progress-synced lyric scrolling.
struct OneTapePixelLyricsLCD: View {
    var readout: OneTapePlaybackReadout = .empty
    var lyricsState: OneTapeLyricsState = .idle
    var quarterTurns: Int = 0
    var material: OneTapeLCDMaterial = .original
    var isPreview: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var bright = true
    @State private var anchorPosition: TimeInterval = 0
    @State private var anchorDate = Date()

    private var surface: Color {
        Color(red: material.background.red, green: material.background.green, blue: material.background.blue)
    }

    private var ink: Color {
        Color(red: material.ink.red, green: material.ink.green, blue: material.ink.blue)
    }

    private var activelyPlaying: Bool {
        readout.isPlaying && !readout.isPreparing && !isPreview
    }

    private var runsSmoothScroll: Bool {
        activelyPlaying && !reduceMotion && scenePhase == .active
    }

    private var blinks: Bool {
        !isPreview && !reduceMotion && scenePhase == .active && !readout.isPlaying
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !runsSmoothScroll)) { timeline in
            let livePos = resolvedPosition(at: timeline.date)
            GeometryReader { proxy in
                let geometry = OneTapeScreenLayoutGeometry(size: proxy.size)
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 2.5)
                        .fill(surface)
                    OneTapeLCDPixelMatrixGrid(color: ink)
                        .allowsHitTesting(false)
                    content(geometry: geometry, livePosition: livePos)
                }
            }
        }
        .foregroundStyle(ink)
        .clipped()
        .accessibilityHidden(true)
        .onAppear {
            anchorPosition = readout.positionSeconds
            anchorDate = Date()
        }
        .onChange(of: readout.positionSeconds) { _, next in
            anchorPosition = next
            anchorDate = Date()
        }
        .onChange(of: readout.trackID) { _, _ in
            anchorPosition = readout.positionSeconds
            anchorDate = Date()
        }
        .onChange(of: readout.isPlaying) { _, _ in
            anchorPosition = readout.positionSeconds
            anchorDate = Date()
        }
        .task(id: blinks) {
            bright = true
            guard blinks else { return }
            // Pure visual pause blink matching classic `.lcd`, never touches playback clock.
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .milliseconds(600))
                    guard !Task.isCancelled else { return }
                    bright.toggle()
                } catch { return }
            }
        }
    }

    /// Interpolates smoothly between 4Hz authoritative media snapshots while playing,
    /// capped to +0.38s ahead of the last snapshot so visual scroll never runs away.
    private func resolvedPosition(at date: Date) -> TimeInterval {
        guard runsSmoothScroll else { return readout.positionSeconds }
        let delta = min(0.38, max(0, date.timeIntervalSince(anchorDate)))
        let estimated = anchorPosition + delta
        return readout.durationSeconds > 0 ? min(readout.durationSeconds, estimated) : estimated
    }

    private func content(geometry: OneTapeScreenLayoutGeometry, livePosition: TimeInterval) -> some View {
        let unit = geometry.unit
        let isTall = geometry.tallFraction > 0.5
        let padX = 11 * unit
        let padTop = geometry.mix(9, 11) * unit
        let padBottom = geometry.mix(9, 11) * unit

        let reel = OneTapeLCDLyricsProjection.projectReel(
            state: lyricsState,
            position: livePosition,
            duration: readout.durationSeconds,
            hasTrack: readout.hasTrack,
            isPreview: isPreview
        )
        let liveFraction: Double = {
            if isPreview && !readout.hasTrack { return 0.42 }
            guard readout.durationSeconds > 0 else { return 0 }
            return min(1, max(0, livePosition / readout.durationSeconds))
        }()

        return VStack(spacing: 0) {
            header(reel: reel, livePosition: livePosition, unit: unit)
                .padding(.horizontal, padX)
                .padding(.top, padTop)

            OneTapeLCDPixelDivider(color: ink)
                .frame(height: 2 * unit)
                .padding(.horizontal, padX)
                .padding(.top, 5 * unit)

            lyricViewport(reel: reel, unit: unit, isTall: isTall, padX: padX)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            footer(reel: reel, livePosition: livePosition, liveFraction: liveFraction, unit: unit, isTall: isTall)
                .padding(.horizontal, padX)
                .padding(.bottom, padBottom)
        }
        .frame(width: geometry.size.width, height: geometry.size.height)
    }

    // MARK: - Top Pixel Header

    private func header(reel: OneTapeLCDLyricsReelState, livePosition: TimeInterval, unit: CGFloat) -> some View {
        let title: String = {
            if readout.hasTrack {
                let trimmed = readout.title.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? "未命名歌曲" : trimmed
            }
            return isPreview ? "ONE CASSETTE" : "还没有磁带"
        }()
        let clockText: String = {
            if isPreview && !readout.hasTrack { return "1:24" }
            guard readout.hasTrack else { return "0:00" }
            let secs = Int(max(0, livePosition))
            return String(format: "%d:%02d", secs / 60, secs % 60)
        }()

        return HStack(spacing: 5.5 * unit) {
            Text(reel.badgeLabel)
                .font(.custom("GeistPixel-Square", size: 8.0 * unit))
                .foregroundStyle(surface)
                .padding(.horizontal, 4 * unit)
                .padding(.vertical, 1.5 * unit)
                .background(ink.opacity(0.90), in: RoundedRectangle(cornerRadius: 1.5 * unit))

            Text(title)
                .font(.custom("GeistPixel-Square", size: 10.5 * unit))
                .foregroundStyle(ink.opacity(0.86))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 4 * unit)

            HStack(spacing: 5 * unit) {
                OneTapeLyricsPlaybackPixels(color: ink.opacity(0.90), playing: readout.isPlaying || isPreview)
                    .frame(width: 7.5 * unit, height: 10 * unit)
                OneTapeLyricsPixelClock(
                    text: clockText,
                    cell: 1.75 * unit,
                    color: ink.opacity(bright ? 0.94 : 0.14)
                )
            }
        }
    }

    // MARK: - Center Progress-Synced Scrolling Lyric Reel

    private func lyricViewport(
        reel: OneTapeLCDLyricsReelState,
        unit: CGFloat,
        isTall: Bool,
        padX: CGFloat
    ) -> some View {
        GeometryReader { box in
            let height = box.size.height
            let width = box.size.width

            ZStack {
                if reel.rows.isEmpty {
                    emptyOrLoadingView(reel: reel, unit: unit, isTall: isTall)
                        .padding(.horizontal, padX)
                } else {
                    scrollingReel(
                        reel: reel,
                        viewportWidth: width,
                        viewportHeight: height,
                        unit: unit,
                        isTall: isTall,
                        padX: padX
                    )
                }
            }
            .frame(width: width, height: height)
            .clipped()
            .overlay(alignment: .top) {
                if !reel.rows.isEmpty {
                    LinearGradient(
                        colors: [surface, surface.opacity(0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 11 * unit)
                    .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .bottom) {
                if !reel.rows.isEmpty {
                    LinearGradient(
                        colors: [surface.opacity(0), surface],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 11 * unit)
                    .allowsHitTesting(false)
                }
            }
        }
    }

    private func scrollingReel(
        reel: OneTapeLCDLyricsReelState,
        viewportWidth: CGFloat,
        viewportHeight: CGFloat,
        unit: CGFloat,
        isTall: Bool,
        padX: CGFloat
    ) -> some View {
        let isTimed = reel.mode == .timed || reel.mode == .preview
        let rowPitch = (isTall ? 30.0 : 28.0) * unit
        let centerIdx = Int(reel.scrollPosition.rounded())
        let radius = isTall ? 4 : 3
        let lower = max(0, centerIdx - radius)
        let upper = min(reel.rows.count - 1, centerIdx + radius)
        let activeRowHasSecondary = reel.activeIndex.flatMap { idx in
            reel.rows.indices.contains(idx) ? (reel.rows[idx].secondary != nil) : false
        } ?? false
        let extraSpread = activeRowHasSecondary && isTimed ? 6.5 * unit : 0
        let contentWidth = max(40, viewportWidth - padX * 2 - 12 * unit)

        return ZStack {
            // Fixed center reading guide frame for continuous plain-text scrolling.
            if !isTimed {
                VStack(spacing: 0) {
                    OneTapeLCDPixelDivider(color: ink.opacity(0.55))
                        .frame(height: 1.4 * unit)
                    Rectangle()
                        .fill(ink.opacity(0.085))
                        .frame(height: 24 * unit)
                    OneTapeLCDPixelDivider(color: ink.opacity(0.55))
                        .frame(height: 1.4 * unit)
                }
                .padding(.horizontal, padX)
                .allowsHitTesting(false)
            }

            // Fixed left pixel reading pointer `▸` anchored on the center line.
            HStack {
                OneTapePixelCursorArrow(color: ink.opacity(0.92))
                    .frame(width: 6.5 * unit, height: 8.5 * unit)
                Spacer(minLength: 0)
            }
            .padding(.leading, padX)
            .allowsHitTesting(false)

            // Intro cue before first timestamp in timed LRC.
            if isTimed, reel.activeIndex == nil {
                HStack(spacing: 6 * unit) {
                    Text("♪  ·  ·  ·")
                        .font(.custom("GeistPixel-Square", size: 12.5 * unit))
                        .tracking(1.6 * unit)
                        .foregroundStyle(ink.opacity(0.76))
                    Spacer(minLength: 0)
                }
                .padding(.leading, padX + 12 * unit)
                .padding(.trailing, padX)
            }

            // Virtualized scrolling rows around the current scroll cursor.
            if lower <= upper {
                ForEach(lower...upper, id: \.self) { idx in
                    let row = reel.rows[idx]
                    let delta = Double(idx) - reel.scrollPosition
                    let absDelta = abs(delta)
                    let spreadOffset: CGFloat = {
                        guard extraSpread > 0, let activeIdx = reel.activeIndex else { return 0 }
                        if idx < activeIdx { return -extraSpread }
                        if idx > activeIdx { return extraSpread }
                        return 0
                    }()
                    let yOffset = CGFloat(delta) * rowPitch + spreadOffset
                    let isTimedActive = isTimed && reel.activeIndex == idx
                    let rowOpacity = isTimedActive ? 1.0 : max(0.0, min(0.96, 0.96 - absDelta * 0.44))

                    lyricRowView(
                        row: row,
                        isTimed: isTimed,
                        isTimedActive: isTimedActive,
                        absDelta: absDelta,
                        lineProgress: isTimedActive ? reel.activeLineProgress : 0,
                        unit: unit,
                        isTall: isTall
                    )
                    .frame(width: contentWidth, alignment: .leading)
                    .padding(.leading, padX + 12 * unit)
                    .padding(.trailing, padX)
                    .opacity(rowOpacity)
                    .offset(y: yOffset)
                }
            }
        }
        // Smooth spring roll when timed LRC cues step; plain text glides continuously frame-by-frame.
        .animation(
            (isTimed && !reduceMotion) ? .spring(response: 0.34, dampingFraction: 0.88) : nil,
            value: reel.activeIndex
        )
    }

    @ViewBuilder
    private func lyricRowView(
        row: OneTapeLCDLyricRow,
        isTimed: Bool,
        isTimedActive: Bool,
        absDelta: Double,
        lineProgress: Double,
        unit: CGFloat,
        isTall: Bool
    ) -> some View {
        if isTimedActive {
            // Iconic inverted monochrome reflective-LCD focus strip with live line-progress sweep.
            VStack(alignment: .leading, spacing: 2 * unit) {
                Text(row.primary)
                    .font(.custom("GeistPixel-Square", size: activeFontSize(for: row, isTall: isTall) * unit))
                    .foregroundStyle(surface)
                    .lineLimit(row.secondary == nil ? (isTall ? 2 : 2) : 1)
                    .minimumScaleFactor(0.78)
                    .fixedSize(horizontal: false, vertical: true)

                if let secondary = row.secondary {
                    Text(secondary)
                        .font(.custom("GeistPixel-Square", size: 9.5 * unit))
                        .foregroundStyle(surface.opacity(0.80))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }

                // Live pixel sweep bar advancing left-to-right across the active cue duration.
                OneTapeLCDLineSweepBar(
                    fraction: lineProgress,
                    filledColor: surface.opacity(0.82),
                    trackColor: surface.opacity(0.22)
                )
                .frame(height: 2.2 * unit)
                .padding(.top, 1.5 * unit)
            }
            .padding(.horizontal, 6 * unit)
            .padding(.vertical, 3.5 * unit)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ink.opacity(0.91), in: RoundedRectangle(cornerRadius: 2.0 * unit))
            .overlay {
                OneTapeLCDSubpixelMask(color: surface.opacity(0.13))
                    .clipShape(RoundedRectangle(cornerRadius: 2.0 * unit))
                    .allowsHitTesting(false)
            }
        } else {
            let nearCenter = !isTimed && absDelta < 0.48
            let fontSize: CGFloat = nearCenter ? (isTall ? 13.0 : 14.0) : (isTall ? 10.4 : 11.0)
            Text(row.primary)
                .font(.custom("GeistPixel-Square", size: fontSize * unit))
                .foregroundStyle(ink.opacity(nearCenter ? 0.96 : 0.78))
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.horizontal, 4 * unit)
                .scaleEffect(nearCenter ? 1.0 : 0.96, anchor: .leading)
                .overlay {
                    if nearCenter {
                        OneTapeLCDSubpixelMask(color: surface.opacity(0.14))
                            .allowsHitTesting(false)
                    }
                }
        }
    }

    private func activeFontSize(for row: OneTapeLCDLyricRow, isTall: Bool) -> CGFloat {
        if row.isInterlude { return 12.0 }
        if row.secondary != nil { return isTall ? 12.2 : 13.0 }
        if row.primary.count > 24 { return isTall ? 12.0 : 12.8 }
        return isTall ? 13.6 : 14.5
    }

    private func emptyOrLoadingView(reel: OneTapeLCDLyricsReelState, unit: CGFloat, isTall: Bool) -> some View {
        let title: String = {
            if readout.hasTrack {
                let trimmed = readout.title.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? "未命名歌曲" : trimmed
            }
            return "还没有磁带"
        }()
        let artist: String = readout.hasTrack
            ? (readout.artist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "未知艺人" : readout.artist)
            : "在音乐库添加音乐"

        return VStack(alignment: .leading, spacing: (isTall ? 7 : 4.5) * unit) {
            Text(title)
                .font(.custom("GeistPixel-Square", size: (isTall ? 13.0 : 14.0) * unit))
                .foregroundStyle(ink.opacity(0.92))
                .lineLimit(isTall ? 3 : 2)
                .minimumScaleFactor(0.8)

            Text(artist)
                .font(.custom("GeistPixel-Square", size: 10.0 * unit))
                .foregroundStyle(ink.opacity(0.62))
                .lineLimit(1)

            HStack(spacing: 4.5 * unit) {
                OneTapePixelCursorArrow(color: ink.opacity(0.72))
                    .frame(width: 5.5 * unit, height: 7 * unit)
                Text(reel.statusMessage ?? "暂无歌词")
                    .font(.custom("GeistPixel-Square", size: 9.5 * unit))
                    .foregroundStyle(ink.opacity(0.56))
                    .lineLimit(1)
            }
            .padding(.top, 2 * unit)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Bottom Counter & Dot-Matrix Progress Bar

    private func footer(
        reel: OneTapeLCDLyricsReelState,
        livePosition: TimeInterval,
        liveFraction: Double,
        unit: CGFloat,
        isTall: Bool
    ) -> some View {
        let leftText = reel.counterLabel ?? (readout.hasTrack ? readout.trackLabel : "--/--")
        let rightText: String = {
            if isPreview && !readout.hasTrack { return "-2:46" }
            guard readout.hasTrack, readout.durationSeconds > 0 else { return "--:--" }
            let rem = max(0, floor(readout.durationSeconds) - floor(livePosition))
            let secs = Int(rem)
            return String(format: "-%d:%02d", secs / 60, secs % 60)
        }()

        return HStack(spacing: 6 * unit) {
            Text(leftText)
                .font(.custom("GeistPixel-Square", size: 8.8 * unit))
                .monospacedDigit()
                .foregroundStyle(ink.opacity(0.76))
                .fixedSize()

            OneTapeLyricsDotProgress(color: ink, fraction: liveFraction)
                .frame(maxWidth: .infinity)
                .frame(height: 11 * unit)

            if !isTall {
                Text(rightText)
                    .font(.custom("GeistPixel-Square", size: 8.8 * unit))
                    .monospacedDigit()
                    .foregroundStyle(ink.opacity(0.76))
                    .fixedSize()
            }
        }
    }
}

// MARK: - Pixel LCD Primitives (Zero Bitmap, Pure Canvas)

/// Faint unlit dot-matrix subpixel grid echoing physical reflective monochrome LCD glass.
private struct OneTapeLCDPixelMatrixGrid: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            let pitch: CGFloat = 3.2
            let dot: CGFloat = 1.25
            let fill = color.opacity(0.036)
            var y: CGFloat = 2
            while y < size.height - 1 {
                var x: CGFloat = 2
                while x < size.width - 1 {
                    context.fill(Path(CGRect(x: x, y: y, width: dot, height: dot)), with: .color(fill))
                    x += pitch
                }
                y += pitch
            }
        }
    }
}

/// Square-pixel dotted divider matching classic reflective dot-matrix instrumentation.
private struct OneTapeLCDPixelDivider: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            let dot = min(1.5, size.height)
            let pitch: CGFloat = 3.4
            let y = (size.height - dot) * 0.5
            let fill = color.opacity(0.30)
            var x: CGFloat = 0
            while x + dot <= size.width {
                context.fill(Path(CGRect(x: x, y: y, width: dot, height: dot)), with: .color(fill))
                x += pitch
            }
        }
    }
}

/// 5-row dot-matrix right cursor arrow (`▸`) pinned beside the LCD reading band.
private struct OneTapePixelCursorArrow: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            let rows = [1, 3, 7, 3, 1]
            let cols = 3
            let cell = min(size.width / CGFloat(cols), size.height / CGFloat(rows.count))
            let dot = cell * 0.84
            let offsetY = (size.height - cell * CGFloat(rows.count)) * 0.5
            for (r, mask) in rows.enumerated() {
                for c in 0..<cols where (mask & (1 << c)) != 0 {
                    let rect = CGRect(x: CGFloat(c) * cell, y: offsetY + CGFloat(r) * cell, width: dot, height: dot)
                    context.fill(Path(rect), with: .color(color))
                }
            }
        }
    }
}

/// Pixel play triangle / 7-row double-bar pause glyph matching `OneTapeEmptyLCD`.
private struct OneTapeLyricsPlaybackPixels: View {
    let color: Color
    let playing: Bool

    var body: some View {
        Canvas { context, size in
            if playing {
                var tri = Path()
                tri.move(to: .zero)
                tri.addLine(to: CGPoint(x: size.width, y: size.height * 0.5))
                tri.addLine(to: CGPoint(x: 0, y: size.height))
                tri.closeSubpath()
                context.fill(tri, with: .color(color))
                return
            }
            let w = size.width * 0.34
            let stepY = size.height / 7
            let dotH = stepY * 0.72
            for barX in [0, size.width - w] {
                for row in 0..<7 {
                    let rect = CGRect(x: barX, y: CGFloat(row) * stepY, width: w, height: dotH)
                    context.fill(Path(rect), with: .color(color))
                }
            }
        }
    }
}

/// 5x7 dot-matrix pixel clock matching classic `.lcd` ("读数") numerals.
private struct OneTapeLyricsPixelClock: View {
    let text: String
    let cell: CGFloat
    let color: Color

    private var positions: (offsets: [CGFloat], width: CGFloat) {
        var next: CGFloat = 0
        var out: [CGFloat] = []
        for ch in text {
            out.append(next)
            next += (ch == ":" ? 3.2 : 6.0) * cell
        }
        return (out, max(cell, next - cell))
    }

    var body: some View {
        let layout = positions
        Canvas { context, _ in
            for (index, ch) in text.enumerated() {
                let x = layout.offsets[index]
                let glyph = Self.glyph(ch)
                for (row, bits) in glyph.rows.enumerated() {
                    for col in 0..<glyph.width where (bits & (1 << (glyph.width - 1 - col))) != 0 {
                        let rect = CGRect(
                            x: x + CGFloat(col) * cell,
                            y: CGFloat(row) * cell,
                            width: cell * 0.86,
                            height: cell * 0.86
                        )
                        context.fill(Path(rect), with: .color(color))
                    }
                }
            }
        }
        .frame(width: layout.width, height: 7 * cell)
    }

    private static func glyph(_ ch: Character) -> (width: Int, rows: [Int]) {
        switch ch {
        case "0": return (5, [14, 17, 17, 17, 17, 17, 14])
        case "1": return (5, [4, 12, 4, 4, 4, 4, 14])
        case "2": return (5, [14, 17, 1, 2, 4, 8, 31])
        case "3": return (5, [30, 1, 1, 14, 1, 1, 30])
        case "4": return (5, [2, 6, 10, 18, 31, 2, 2])
        case "5": return (5, [31, 16, 16, 30, 1, 1, 30])
        case "6": return (5, [14, 16, 16, 30, 17, 17, 14])
        case "7": return (5, [31, 1, 2, 4, 8, 8, 8])
        case "8": return (5, [14, 17, 17, 14, 17, 17, 14])
        case "9": return (5, [14, 17, 17, 15, 1, 1, 14])
        case ":": return (2, [0, 3, 3, 0, 3, 3, 0])
        case "-": return (5, [0, 0, 0, 31, 0, 0, 0])
        default: return (1, [0, 0, 0, 0, 0, 0, 0])
        }
    }
}

/// Delicate liquid-crystal subpixel matrix seams giving both Latin and CJK lyrics
/// the tactile dot-matrix grain of a physical monochrome LCD panel.
private struct OneTapeLCDSubpixelMask: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            let pitch: CGFloat = 1.9
            let seam: CGFloat = 0.45
            var y: CGFloat = pitch
            while y < size.height {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: seam)), with: .color(color))
                y += pitch
            }
            var x: CGFloat = pitch
            while x < size.width {
                context.fill(Path(CGRect(x: x, y: 0, width: seam, height: size.height)), with: .color(color))
                x += pitch
            }
        }
    }
}

/// Left-to-right segmented pixel progress sweep inside the active timed-LRC highlight bar.
private struct OneTapeLCDLineSweepBar: View {
    let fraction: Double
    let filledColor: Color
    let trackColor: Color

    var body: some View {
        Canvas { context, size in
            guard size.width > 6, size.height > 1 else { return }
            let clamped = fraction.isFinite ? min(1, max(0, fraction)) : 0
            let step: CGFloat = 3.2
            let dotW: CGFloat = 2.0
            let count = max(2, Int(size.width / step))
            let lit = Int((Double(count) * clamped).rounded())
            for i in 0..<count {
                let x = CGFloat(i) * step
                let rect = CGRect(x: x, y: 0, width: dotW, height: size.height)
                context.fill(Path(rect), with: .color(i < lit ? filledColor : trackColor))
            }
        }
    }
}

/// 7-row dot-matrix bordered progress bar matching `OneTapeEmptyLCD`'s signature readout bar.
private struct OneTapeLyricsDotProgress: View {
    let color: Color
    var fraction = 0.0

    var body: some View {
        Canvas { context, size in
            guard size.width > 10, size.height > 6 else { return }
            let rows = 7
            let clamped = fraction.isFinite ? min(1, max(0, fraction)) : 0
            let unit = size.height / 14
            let targetDot = 1.36 * unit
            let stepY = max(0.5, (size.height - targetDot) / CGFloat(rows - 1))
            let cols = max(4, Int(((size.width - targetDot) / stepY).rounded()))
            let stepX = (size.width - targetDot) / CGFloat(cols)
            let dotW = min(targetDot, stepX * 0.68)
            let dotH = min(targetDot, stepY * 0.68)
            let insetX = (targetDot - dotW) * 0.5
            let insetY = (targetDot - dotH) * 0.5
            let dotColor = color.opacity(0.90)

            func fillDot(col: Int, row: Int) {
                let x = CGFloat(col) * stepX + insetX
                let y = CGFloat(row) * stepY + insetY
                context.fill(Path(CGRect(x: x, y: y, width: dotW, height: dotH)), with: .color(dotColor))
            }

            for col in 0...cols {
                fillDot(col: col, row: 0)
                fillDot(col: col, row: rows - 1)
            }
            for row in 1..<(rows - 1) {
                fillDot(col: 0, row: row)
                fillDot(col: cols, row: row)
            }

            let innerColumns = max(0, cols - 3)
            let filled = clamped <= 0 || innerColumns == 0
                ? 0
                : min(innerColumns, max(1, Int((Double(innerColumns) * clamped).rounded())))
            for offset in 0..<filled {
                let col = 2 + offset
                for row in 2...4 {
                    fillDot(col: col, row: row)
                }
            }
        }
    }
}
