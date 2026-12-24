import Foundation

/// Resolves synced LRC or plain-text lyrics for the active track from either
/// local track overrides (`Track.lyrics`) or Navidrome's Subsonic/OpenSubsonic API.
@MainActor
final class OneTapeLyricsService: ObservableObject {
    enum State: Equatable {
        case idle
        case loading
        case timed([LyricLine])
        case plain([String])
        case empty
        case failed(String)
    }

    @Published private(set) var trackID: String?
    @Published private(set) var state: State = .idle

    private var remoteCache: [String: State] = [:]
    private var fetchTask: Task<Void, Never>?

    deinit {
        fetchTask?.cancel()
    }

    func load(for track: Track?, client: NavidromeClient?) {
        fetchTask?.cancel()
        fetchTask = nil
        guard let track else {
            trackID = nil
            state = .idle
            return
        }
        trackID = track.id

        let localRaw = track.lyrics.trimmingCharacters(in: .whitespacesAndNewlines)
        if !localRaw.isEmpty {
            state = Self.parseState(from: localRaw)
            return
        }

        guard let remote = track.remote else {
            state = .empty
            return
        }
        if let cached = remoteCache[track.id] {
            state = cached
            return
        }
        guard let client else {
            state = .empty
            return
        }

        state = .loading
        let targetID = track.id
        let artist = track.artist
        let title = track.title
        fetchTask = Task { [weak self] in
            do {
                let raw = try await client.fetchLyrics(songID: remote.songID, artist: artist, title: title)
                try Task.checkCancellation()
                guard let self, self.trackID == targetID else { return }
                let resolved = raw.map(Self.parseState(from:)) ?? .empty
                self.remoteCache[targetID] = resolved
                self.state = resolved
            } catch is CancellationError {
                return
            } catch {
                guard let self, self.trackID == targetID else { return }
                self.state = .failed("暂时无法从服务器获取歌词。")
            }
        }
    }

    func clearRemoteCache() {
        fetchTask?.cancel()
        fetchTask = nil
        remoteCache = [:]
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
