import Foundation

/// Resolved lyrics payload shared across the full J-Card liner sheet and the
/// compact physical LCD lyrics screen. Pure value state with no service coupling.
enum OneTapeLyricsState: Equatable, Sendable {
    case idle
    case loading
    case timed([LyricLine])
    case plain([String])
    case empty
    case failed(String)
}

/// One active cue formatted for the physical cassette LCD window.
/// Bilingual LRC lines joined by `\n` split cleanly into primary + secondary copy.
struct OneTapeLCDLyricEntry: Equatable, Sendable {
    let primary: String
    let secondary: String?
    let isInterlude: Bool
}

/// Pure, orientation-agnostic snapshot of visible context lines around the
/// current playback position for the physical LCD lyrics display.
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
        case .timed, .preview: "SYNC"
        case .plain: "TEXT"
        case .loading, .empty, .failed: "LYRICS"
        }
    }

    var counterLabel: String? {
        guard lineCount > 0 else { return nil }
        if let lineIndex {
            return String(format: "L%02d/%02d", lineIndex + 1, lineCount)
        }
        return String(format: "L--/%02d", lineCount)
    }
}

/// Pure domain rules mapping authoritative playback seconds and resolved lyrics
/// into a bounded 5-slot LCD window (far-prev, prev, active, next, far-next).
enum OneTapeLCDLyricsProjection {
    private static let previewLines: [LyricLine] = [
        LyricLine(id: 0, time: 0, text: "磁带缓慢转过深夜的窗"),
        LyricLine(id: 1, time: 4, text: "信号灯在黑曜石屏上轻闪"),
        LyricLine(id: 2, time: 8, text: "每段旋律都有自己的温度\nEvery tape holds a quiet light"),
        LyricLine(id: 3, time: 13, text: "留在此刻，不必快进"),
        LyricLine(id: 4, time: 18, text: "直到 A 面走到最后一行")
    ]

    static func project(
        state: OneTapeLyricsState,
        position: TimeInterval,
        duration: TimeInterval,
        hasTrack: Bool,
        isPreview: Bool = false
    ) -> OneTapeLCDLyricsSnapshot {
        // In customizer preview, display real current-track lyrics when ready;
        // otherwise render a curated timed showcase so the card is immediately legible.
        if isPreview {
            switch state {
            case .timed(let lines) where !lines.isEmpty:
                return projectTimed(lines, at: position, mode: .timed)
            case .plain(let lines) where !lines.isEmpty:
                return projectPlain(lines, position: position, duration: duration)
            default:
                return projectTimed(previewLines, at: 9.0, mode: .preview)
            }
        }

        guard hasTrack else {
            return OneTapeLCDLyricsSnapshot(
                mode: .empty,
                previousFar: nil, previous: nil, active: nil, next: nil, nextFar: nil,
                lineIndex: nil, lineCount: 0,
                statusMessage: "还没有磁带"
            )
        }

        switch state {
        case .loading:
            return OneTapeLCDLyricsSnapshot(
                mode: .loading,
                previousFar: nil, previous: nil, active: nil, next: nil, nextFar: nil,
                lineIndex: nil, lineCount: 0,
                statusMessage: "正在读取歌词…"
            )
        case .failed(let message):
            return OneTapeLCDLyricsSnapshot(
                mode: .failed,
                previousFar: nil, previous: nil, active: nil, next: nil, nextFar: nil,
                lineIndex: nil, lineCount: 0,
                statusMessage: message
            )
        case .idle, .empty:
            return OneTapeLCDLyricsSnapshot(
                mode: .empty,
                previousFar: nil, previous: nil, active: nil, next: nil, nextFar: nil,
                lineIndex: nil, lineCount: 0,
                statusMessage: "暂无歌词"
            )
        case .timed(let lines):
            guard !lines.isEmpty else {
                return OneTapeLCDLyricsSnapshot(
                    mode: .empty,
                    previousFar: nil, previous: nil, active: nil, next: nil, nextFar: nil,
                    lineIndex: nil, lineCount: 0,
                    statusMessage: "暂无歌词"
                )
            }
            return projectTimed(lines, at: position, mode: .timed)
        case .plain(let lines):
            guard !lines.isEmpty else {
                return OneTapeLCDLyricsSnapshot(
                    mode: .empty,
                    previousFar: nil, previous: nil, active: nil, next: nil, nextFar: nil,
                    lineIndex: nil, lineCount: 0,
                    statusMessage: "暂无歌词"
                )
            }
            return projectPlain(lines, position: position, duration: duration)
        }
    }

    private static func projectTimed(
        _ lines: [LyricLine],
        at position: TimeInterval,
        mode: OneTapeLCDLyricsSnapshot.Mode
    ) -> OneTapeLCDLyricsSnapshot {
        let activeIdx = Lyrics.activeIndex(in: lines, at: position)
        guard let idx = activeIdx else {
            // Before the first cue (intro), show an instrumental cue and preview upcoming lines.
            let upcoming = lines.compactMap { contextSummary(of: $0.text) }
            return OneTapeLCDLyricsSnapshot(
                mode: mode,
                previousFar: nil,
                previous: nil,
                active: OneTapeLCDLyricEntry(primary: "♪  ·  ·  ·", secondary: nil, isInterlude: true),
                next: upcoming.first,
                nextFar: upcoming.count > 1 ? upcoming[1] : nil,
                lineIndex: nil,
                lineCount: lines.count,
                statusMessage: nil
            )
        }

        return OneTapeLCDLyricsSnapshot(
            mode: mode,
            previousFar: idx > 1 ? contextLine(of: lines[idx - 2].text) : nil,
            previous: idx > 0 ? contextLine(of: lines[idx - 1].text) : nil,
            active: parseEntry(lines[idx].text),
            next: idx + 1 < lines.count ? contextLine(of: lines[idx + 1].text) : nil,
            nextFar: idx + 2 < lines.count ? contextLine(of: lines[idx + 2].text) : nil,
            lineIndex: idx,
            lineCount: lines.count,
            statusMessage: nil
        )
    }

    private static func projectPlain(
        _ lines: [String],
        position: TimeInterval,
        duration: TimeInterval
    ) -> OneTapeLCDLyricsSnapshot {
        let fraction: Double
        if duration.isFinite, duration > 0, position.isFinite, position >= 0 {
            fraction = min(1, max(0, position / duration))
        } else {
            fraction = 0
        }
        // Step through plain-text lines proportionally across the track duration
        // so untimed lyrics remain alive inside the compact physical LCD window.
        let idx = min(lines.count - 1, max(0, Int(floor(fraction * Double(lines.count)))))
        return OneTapeLCDLyricsSnapshot(
            mode: .plain,
            previousFar: idx > 1 ? contextLine(of: lines[idx - 2]) : nil,
            previous: idx > 0 ? contextLine(of: lines[idx - 1]) : nil,
            active: parseEntry(lines[idx]),
            next: idx + 1 < lines.count ? contextLine(of: lines[idx + 1]) : nil,
            nextFar: idx + 2 < lines.count ? contextLine(of: lines[idx + 2]) : nil,
            lineIndex: idx,
            lineCount: lines.count,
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

    private static func contextLine(of raw: String) -> String {
        contextSummary(of: raw) ?? "·  ·  ·"
    }

    private static func contextSummary(of raw: String) -> String? {
        raw.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty })
    }
}
