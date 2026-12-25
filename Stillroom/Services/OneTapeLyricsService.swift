import AVFoundation
import Foundation

/// Resolves synced LRC or plain-text lyrics for the active track from:
/// 1) Local track overrides (`Track.lyrics`, imported `.lrc` / `.txt`),
/// 2) Navidrome OpenSubsonic/Subsonic API (`getLyricsBySongId` -> `getLyrics`),
/// 3) Embedded audio tags (`AVURLAsset.load(.lyrics)` + FLAC/WAV/AIFF fallback).
@MainActor
final class OneTapeLyricsService: ObservableObject {
    typealias State = OneTapeLyricsState

    @Published private(set) var trackID: String?
    @Published private(set) var state: State = .idle

    private var loadedLocalRaw: String?
    private var remoteCache: [String: State] = [:]
    private var embeddedCache: [String: State] = [:]
    private var fetchTask: Task<Void, Never>?

    deinit {
        fetchTask?.cancel()
    }

    func load(for track: Track?, localAudioURL: URL? = nil, client: NavidromeClient?) {
        guard let track else {
            fetchTask?.cancel()
            fetchTask = nil
            trackID = nil
            loadedLocalRaw = nil
            state = .idle
            return
        }

        let localRaw = track.lyrics.trimmingCharacters(in: .whitespacesAndNewlines)
        if !localRaw.isEmpty {
            if trackID == track.id, loadedLocalRaw == localRaw { return }
            fetchTask?.cancel()
            fetchTask = nil
            trackID = track.id
            loadedLocalRaw = localRaw
            state = Self.parseState(from: localRaw)
            return
        }

        // Local override cleared or absent; check remote or embedded audio tags.
        if let remote = track.remote {
            if let cached = remoteCache[track.id] {
                fetchTask?.cancel()
                fetchTask = nil
                trackID = track.id
                loadedLocalRaw = nil
                state = cached
                return
            }
            if let client {
                if trackID == track.id, loadedLocalRaw == nil, state == .loading, fetchTask != nil {
                    return
                }
                fetchTask?.cancel()
                trackID = track.id
                loadedLocalRaw = nil
                state = .loading
                let targetID = track.id
                let artist = track.artist
                let title = track.title
                fetchTask = Task { [weak self] in
                    do {
                        let raw = try await client.fetchLyrics(songID: remote.songID, artist: artist, title: title)
                        try Task.checkCancellation()
                        var resolved = raw.map(Self.parseState(from:)) ?? .empty
                        if resolved == .empty, let localAudioURL {
                            let embedded = await Self.readEmbeddedLyrics(at: localAudioURL)
                            try Task.checkCancellation()
                            if let embedded { resolved = Self.parseState(from: embedded) }
                        }
                        guard let self, self.trackID == targetID else { return }
                        self.remoteCache[targetID] = resolved
                        self.state = resolved
                        self.fetchTask = nil
                    } catch is CancellationError {
                        return
                    } catch {
                        if let localAudioURL, let embedded = await Self.readEmbeddedLyrics(at: localAudioURL) {
                            guard !Task.isCancelled, let self, self.trackID == targetID else { return }
                            self.state = Self.parseState(from: embedded)
                            self.fetchTask = nil
                            return
                        }
                        guard let self, self.trackID == targetID else { return }
                        self.state = .failed("暂时无法从服务器获取歌词。")
                        self.fetchTask = nil
                    }
                }
                return
            }
            // Remote track while offline / before client restores: check offline cached file tags.
            if let localAudioURL {
                loadEmbedded(trackID: track.id, url: localAudioURL)
            } else {
                fetchTask?.cancel()
                fetchTask = nil
                trackID = track.id
                loadedLocalRaw = nil
                state = .empty
            }
            return
        }

        // Local track without sidecar override: extract embedded tags once and cache in memory.
        guard let localAudioURL else {
            fetchTask?.cancel()
            fetchTask = nil
            trackID = track.id
            loadedLocalRaw = nil
            state = .empty
            return
        }
        loadEmbedded(trackID: track.id, url: localAudioURL)
    }

    func clearRemoteCache() {
        fetchTask?.cancel()
        fetchTask = nil
        remoteCache = [:]
    }

    private func loadEmbedded(trackID targetID: String, url: URL) {
        if let cached = embeddedCache[targetID] {
            fetchTask?.cancel()
            fetchTask = nil
            trackID = targetID
            loadedLocalRaw = nil
            state = cached
            return
        }
        if trackID == targetID, loadedLocalRaw == nil, state == .loading, fetchTask != nil {
            return
        }
        fetchTask?.cancel()
        trackID = targetID
        loadedLocalRaw = nil
        state = .loading
        fetchTask = Task { [weak self] in
            let raw = await Self.readEmbeddedLyrics(at: url)
            guard !Task.isCancelled, let self, self.trackID == targetID else { return }
            let resolved = raw.map(Self.parseState(from:)) ?? .empty
            self.embeddedCache[targetID] = resolved
            self.state = resolved
            self.fetchTask = nil
        }
    }

    private nonisolated static func readEmbeddedLyrics(at url: URL) async -> String? {
        let asset = AVURLAsset(url: url)
        if let avLyrics = try? await asset.load(.lyrics),
           !avLyrics.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return avLyrics
        }
        guard !Task.isCancelled else { return nil }
        return await Task.detached(priority: .utility) {
            LosslessMetadataFallback.read(url: url)?.lyrics
        }.value
    }

    static func parseState(from raw: String) -> State {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }
        let timed = Lyrics.parse(trimmed)
        if !timed.isEmpty {
            return .timed(timed)
        }
        let lines = trimmed
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.isEmpty ? .empty : .plain(lines)
    }
}
