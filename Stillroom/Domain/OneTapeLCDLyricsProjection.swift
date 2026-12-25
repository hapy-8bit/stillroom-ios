import Foundation

/// Resolved lyrics payload shared across the full J-Card liner sheet and the
/// standalone reflective pixel-LCD lyrics screen. Pure value state with no service coupling.
enum OneTapeLyricsState: Equatable, Sendable {
    case idle
    case loading
    case timed([LyricLine])
    case plain([String])
    case empty
    case failed(String)
}

/// One parsed lyric cue or plain-text line formatted for the physical LCD reel.
/// Bilingual LRC lines joined by `\n` split cleanly into primary + secondary copy.
struct OneTapeLCDLyricEntry: Equatable, Sendable {
    let primary: String
    let secondary: String?
    let isInterlude: Bool
}

/// Indexed row inside the continuous scrolling LCD lyrics reel.
struct OneTapeLCDLyricRow: Identifiable, Equatable, Sendable {
    let id: Int
    let primary: String
    let secondary: String?
    let isInterlude: Bool
}

/// Continuous scrolling reel state consumed by the reflective pixel-LCD lyrics screen.
/// - Timed LRC snaps `scrollPosition` cleanly per cue while advancing `activeLineProgress` (0...1).
/// - Plain text advances `scrollPosition` continuously across `0...(rows.count - 1)` with playback progress.
struct OneTapeLCDLyricsReelState: Equatable, Sendable {
    let mode: OneTapeLCDLyricsSnapshot.Mode
    let rows: [OneTapeLCDLyricRow]
    let activeIndex: Int?
    let scrollPosition: Double
    let activeLineProgress: Double
    let statusMessage: String?

    var badgeLabel: String {
        switch mode {
        case .timed, .preview: "LRC"
        case .plain: "TXT"
        case .loading, .empty, .failed: "LYR"
        }
    }

    var counterLabel: String? {
        guard !rows.isEmpty else { return nil }
        if let activeIndex {
            return String(format: "%02d/%02d", activeIndex + 1, rows.count)
        }
        return String(format: "--/%02d", rows.count)
    }
}

/// Pure, orientation-agnostic 5-slot snapshot retained for lightweight summary queries and tests.
struct OneTapeLCDLyricsSnapshot: Equatable, Sendable {
    enum Mode: Equatable, Sendable {
        case timed
        case plain
        case loading
        case empty
        case failed
        case preview
    }

    let mode: Mode
    let previousFar: String?
    let previous: String?
    let active: OneTapeLCDLyricEntry?
    let next: String?
    let nextFar: String?
    let lineIndex: Int?
    let lineCount: Int
    let statusMessage: String?

    var badgeLabel: String {
        switch mode {
        case .timed, .preview: "LRC"
        case .plain: "TXT"
        case .loading, .empty, .failed: "LYR"
        }
    }

    var counterLabel: String? {
        guard lineCount > 0 else { return nil }
        if let lineIndex {
            return String(format: "%02d/%02d", lineIndex + 1, lineCount)
        }
        return String(format: "--/%02d", lineCount)
    }
}

/// Pure domain rules mapping authoritative playback seconds and resolved lyrics
/// into both continuous scrolling reel coordinates and bounded context snapshots.
enum OneTapeLCDLyricsProjection {
    private static let previewLines: [LyricLine] = [
        LyricLine(id: 0, time: 0, text: "TAPE ROLLING SLOW IN NIGHT LIGHT"),
        LyricLine(id: 1, time: 4, text: "磁带缓慢转过深夜的窗"),
        LyricLine(id: 2, time: 8, text: "EVERY REEL HOLDS A QUIET PULSE\n每圈磁带都有自己的温度"),
        LyricLine(id: 3, time: 13, text: "留在此刻，不必快进"),
        LyricLine(id: 4, time: 18, text: "SIDE A · UNTIL THE FINAL LINE")
    ]

    static func projectReel(
        state: OneTapeLyricsState,
        position: TimeInterval,
        duration: TimeInterval,
        hasTrack: Bool,
        isPreview: Bool = false
    ) -> OneTapeLCDLyricsReelState {
        if isPreview {
            switch state {
            case .timed(let lines) where !lines.isEmpty:
                return buildTimedReel(lines, at: position, duration: duration, mode: .timed)
            case .plain(let lines) where !lines.isEmpty:
                return buildPlainReel(lines, position: position, duration: duration)
            default:
                return buildTimedReel(previewLines, at: 10.2, duration: 24, mode: .preview)
            }
        }

        guard hasTrack else {
            return OneTapeLCDLyricsReelState(
                mode: .empty, rows: [], activeIndex: nil, scrollPosition: 0,
                activeLineProgress: 0, statusMessage: "还没有磁带"
            )
        }

        switch state {
        case .loading:
            return OneTapeLCDLyricsReelState(
                mode: .loading, rows: [], activeIndex: nil, scrollPosition: 0,
                activeLineProgress: 0, statusMessage: "正在读取歌词…"
            )
        case .failed(let message):
            return OneTapeLCDLyricsReelState(
                mode: .failed, rows: [], activeIndex: nil, scrollPosition: 0,
                activeLineProgress: 0, statusMessage: message
            )
        case .idle, .empty:
            return OneTapeLCDLyricsReelState(
                mode: .empty, rows: [], activeIndex: nil, scrollPosition: 0,
                activeLineProgress: 0, statusMessage: "暂无歌词"
            )
        case .timed(let lines):
            guard !lines.isEmpty else {
                return OneTapeLCDLyricsReelState(
                    mode: .empty, rows: [], activeIndex: nil, scrollPosition: 0,
                    activeLineProgress: 0, statusMessage: "暂无歌词"
                )
            }
            return buildTimedReel(lines, at: position, duration: duration, mode: .timed)
        case .plain(let lines):
            guard !lines.isEmpty else {
                return OneTapeLCDLyricsReelState(
                    mode: .empty, rows: [], activeIndex: nil, scrollPosition: 0,
                    activeLineProgress: 0, statusMessage: "暂无歌词"
                )
            }
            return buildPlainReel(lines, position: position, duration: duration)
        }
    }

    static func project(
        state: OneTapeLyricsState,
        position: TimeInterval,
        duration: TimeInterval,
        hasTrack: Bool,
        isPreview: Bool = false
    ) -> OneTapeLCDLyricsSnapshot {
        let reel = projectReel(
            state: state, position: position, duration: duration,
            hasTrack: hasTrack, isPreview: isPreview
        )
        guard !reel.rows.isEmpty else {
            return OneTapeLCDLyricsSnapshot(
                mode: reel.mode,
                previousFar: nil, previous: nil, active: nil, next: nil, nextFar: nil,
                lineIndex: nil, lineCount: 0, statusMessage: reel.statusMessage
            )
        }
        guard let idx = reel.activeIndex, reel.rows.indices.contains(idx) else {
            let upcoming = reel.rows.filter { !$0.isInterlude }.map(\.primary)
            return OneTapeLCDLyricsSnapshot(
                mode: reel.mode,
                previousFar: nil,
                previous: nil,
                active: OneTapeLCDLyricEntry(primary: "♪  ·  ·  ·", secondary: nil, isInterlude: true),
                next: upcoming.first,
                nextFar: upcoming.count > 1 ? upcoming[1] : nil,
                lineIndex: nil,
                lineCount: reel.rows.count,
                statusMessage: nil
            )
        }
        let current = reel.rows[idx]
        return OneTapeLCDLyricsSnapshot(
            mode: reel.mode,
            previousFar: idx > 1 ? reel.rows[idx - 2].primary : nil,
            previous: idx > 0 ? reel.rows[idx - 1].primary : nil,
            active: OneTapeLCDLyricEntry(
                primary: current.primary,
                secondary: current.secondary,
                isInterlude: current.isInterlude
            ),
            next: idx + 1 < reel.rows.count ? reel.rows[idx + 1].primary : nil,
            nextFar: idx + 2 < reel.rows.count ? reel.rows[idx + 2].primary : nil,
            lineIndex: idx,
            lineCount: reel.rows.count,
            statusMessage: nil
        )
    }

    private static func buildTimedReel(
        _ lines: [LyricLine],
        at position: TimeInterval,
        duration: TimeInterval,
        mode: OneTapeLCDLyricsSnapshot.Mode
    ) -> OneTapeLCDLyricsReelState {
        let safePos = position.isFinite ? max(0, position) : 0
        let rows = lines.enumerated().map { idx, line -> OneTapeLCDLyricRow in
            let parsed = parseEntry(line.text)
            return OneTapeLCDLyricRow(
                id: idx, primary: parsed.primary,
                secondary: parsed.secondary, isInterlude: parsed.isInterlude
            )
        }
        guard let idx = Lyrics.activeIndex(in: lines, at: safePos) else {
            let firstTime = lines[0].time
            let introProgress = firstTime > 0 ? min(1, max(0, safePos / firstTime)) : 0
            // Glide line 0 gently upward toward the reading band during the intro.
            let introScroll = -0.85 + introProgress * 0.35
            return OneTapeLCDLyricsReelState(
                mode: mode, rows: rows, activeIndex: nil,
                scrollPosition: introScroll, activeLineProgress: introProgress,
                statusMessage: nil
            )
        }

        let start = lines[idx].time
        let end: TimeInterval
        if idx + 1 < lines.count {
            end = max(start + 0.25, lines[idx + 1].time)
        } else if duration.isFinite, duration > start + 0.25 {
            end = duration
        } else {
            end = start + 5.0
        }
        let lineProgress = min(1, max(0, (safePos - start) / (end - start)))
        return OneTapeLCDLyricsReelState(
            mode: mode, rows: rows, activeIndex: idx,
            scrollPosition: Double(idx), activeLineProgress: lineProgress,
            statusMessage: nil
        )
    }

    private static func buildPlainReel(
        _ lines: [String],
        position: TimeInterval,
        duration: TimeInterval
    ) -> OneTapeLCDLyricsReelState {
        let rows = lines.enumerated().map { idx, line -> OneTapeLCDLyricRow in
            let parsed = parseEntry(line)
            return OneTapeLCDLyricRow(
                id: idx, primary: parsed.primary,
                secondary: parsed.secondary, isInterlude: parsed.isInterlude
            )
        }
        let fraction: Double
        if duration.isFinite, duration > 0, position.isFinite, position >= 0 {
            fraction = min(1, max(0, position / duration))
        } else {
            fraction = 0
        }
        let maxIdx = Double(max(0, rows.count - 1))
        let continuous = fraction * maxIdx
        let activeIdx = min(rows.count - 1, max(0, Int(continuous.rounded())))
        let intraLine = continuous - floor(continuous)
        return OneTapeLCDLyricsReelState(
            mode: .plain, rows: rows, activeIndex: activeIdx,
            scrollPosition: continuous, activeLineProgress: intraLine,
            statusMessage: nil
        )
    }

    private static func parseEntry(_ raw: String) -> OneTapeLCDLyricEntry {
        let parts = raw
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard let first = parts.first else {
            return OneTapeLCDLyricEntry(primary: "·  ·  ·", secondary: nil, isInterlude: true)
        }
        let secondary = parts.count > 1 ? parts.dropFirst().joined(separator: " ") : nil
        return OneTapeLCDLyricEntry(primary: first, secondary: secondary, isInterlude: false)
    }
}
