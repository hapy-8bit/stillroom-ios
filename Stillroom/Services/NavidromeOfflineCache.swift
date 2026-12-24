import CryptoKit
import Foundation

enum NavidromeOfflineAlbumStatus: Equatable, Sendable {
    case notCached
    case downloading(completed: Int, total: Int)
    case partial(cached: Int, total: Int, bytes: Int64)
    case cached(count: Int, bytes: Int64)
}

/// Manages local offline audio copies of Navidrome albums ("离线录制成磁带").
/// Stored strictly inside an app-owned cache directory, independent of the user's
/// local music library index (`library.json`), so removing cache never affects local imports.
@MainActor
final class NavidromeOfflineCacheStore: ObservableObject {
    struct Entry: Codable, Equatable, Sendable {
        let cacheKey: String
        let connectionID: String
        let songID: String
        let fileName: String
        let bytes: Int64
    }

    @Published private(set) var entries: [String: Entry] = [:]
    @Published private(set) var totalBytes: Int64 = 0
    @Published private(set) var activeDownloadAlbumID: String?
    @Published private(set) var downloadCompleted = 0
    @Published private(set) var downloadTotal = 0
    @Published private(set) var lastError: String?

    private let directory: URL
    private let manifestURL: URL
    private var downloadTask: Task<Void, Never>?

    init(directory: URL? = nil) {
        let base = directory ?? FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Stillroom/NavidromeOfflineCache", isDirectory: true)
        self.directory = base
        self.manifestURL = base.appendingPathComponent("manifest.json")
        restoreManifest()
    }

    deinit {
        downloadTask?.cancel()
    }

    static func cacheKey(connectionID: String, songID: String) -> String {
        "\(connectionID):\(songID)"
    }

    /// O(1) synchronous lookup used by `PlayerStore`'s stream resolver so cached
    /// Navidrome tracks start immediately offline without touching the network.
    func cachedFileURL(connectionID: String, songID: String) -> URL? {
        let key = Self.cacheKey(connectionID: connectionID, songID: songID)
        guard let entry = entries[key] else { return nil }
        let fileURL = directory.appendingPathComponent(entry.fileName)
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        return fileURL
    }

    func albumStatus(for collection: MusicCollection, tracks: [Track]) -> NavidromeOfflineAlbumStatus {
        guard !collection.remoteID.isEmpty else { return .notCached }
        if activeDownloadAlbumID == collection.id {
            return .downloading(completed: downloadCompleted, total: max(1, downloadTotal))
        }
        let remoteTracks = tracks.compactMap(\.remote)
        guard !remoteTracks.isEmpty else { return .notCached }
        var count = 0
        var bytes: Int64 = 0
        for remote in remoteTracks {
            let key = Self.cacheKey(connectionID: remote.connectionID, songID: remote.songID)
            if let entry = entries[key],
               FileManager.default.fileExists(atPath: directory.appendingPathComponent(entry.fileName).path) {
                count += 1
                bytes += entry.bytes
            }
        }
        if count == 0 { return .notCached }
        if count >= remoteTracks.count { return .cached(count: count, bytes: bytes) }
        return .partial(cached: count, total: remoteTracks.count, bytes: bytes)
    }

    func cacheAlbum(_ collection: MusicCollection, tracks: [Track], client: NavidromeClient) {
        let remotePairs = tracks.compactMap { track -> (Track, RemoteTrackReference)? in
            guard let remote = track.remote else { return nil }
            return (track, remote)
        }
        guard !remotePairs.isEmpty else { return }
        downloadTask?.cancel()
        lastError = nil
        activeDownloadAlbumID = collection.id
        downloadTotal = remotePairs.count
        downloadCompleted = 0

        downloadTask = Task { [weak self] in
            guard let self else { return }
            defer {
                if self.activeDownloadAlbumID == collection.id {
                    self.activeDownloadAlbumID = nil
                    self.downloadTask = nil
                }
            }
            var failed = 0
            for (_, remote) in remotePairs {
                if Task.isCancelled { return }
                let key = Self.cacheKey(connectionID: remote.connectionID, songID: remote.songID)
                if self.cachedFileURL(connectionID: remote.connectionID, songID: remote.songID) != nil {
                    self.downloadCompleted += 1
                    continue
                }
                let fileName = Self.safeFileName(for: key)
                let destination = self.directory.appendingPathComponent(fileName)
                do {
                    let bytes = try await client.downloadStream(songID: remote.songID, to: destination)
                    try Task.checkCancellation()
                    let entry = Entry(
                        cacheKey: key,
                        connectionID: remote.connectionID,
                        songID: remote.songID,
                        fileName: fileName,
                        bytes: bytes
                    )
                    self.entries[key] = entry
                    self.recomputeTotalBytes()
                    self.persistManifest()
                    self.downloadCompleted += 1
                } catch is CancellationError {
                    try? FileManager.default.removeItem(at: destination)
                    return
                } catch {
                    try? FileManager.default.removeItem(at: destination)
                    failed += 1
                }
            }
            if failed > 0 {
                self.lastError = "有 \(failed) 首未能离线缓存，请检查网络后重试。"
            }
        }
    }

    func cancelDownload() {
        downloadTask?.cancel()
        downloadTask = nil
        activeDownloadAlbumID = nil
    }

    func removeAlbum(_ collection: MusicCollection, tracks: [Track]) {
        if activeDownloadAlbumID == collection.id { cancelDownload() }
        for remote in tracks.compactMap(\.remote) {
            let key = Self.cacheKey(connectionID: remote.connectionID, songID: remote.songID)
            if let entry = entries.removeValue(forKey: key) {
                try? FileManager.default.removeItem(at: directory.appendingPathComponent(entry.fileName))
            }
        }
        recomputeTotalBytes()
        persistManifest()
    }

    func clearAll() {
        cancelDownload()
        for entry in entries.values {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(entry.fileName))
        }
        entries = [:]
        totalBytes = 0
        lastError = nil
        persistManifest()
    }

    private func restoreManifest() {
        guard let data = try? Data(contentsOf: manifestURL),
              let decoded = try? JSONDecoder().decode([Entry].self, from: data) else { return }
        var valid: [String: Entry] = [:]
        for entry in decoded {
            let path = directory.appendingPathComponent(entry.fileName).path
            if FileManager.default.fileExists(atPath: path) {
                valid[entry.cacheKey] = entry
            }
        }
        entries = valid
        recomputeTotalBytes()
    }

    private func persistManifest() {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(Array(entries.values))
            try data.write(to: manifestURL, options: .atomic)
        } catch {
            lastError = "离线缓存索引未能保存。"
        }
    }

    private func recomputeTotalBytes() {
        totalBytes = entries.values.reduce(0) { $0 + $1.bytes }
    }

    private static func safeFileName(for key: String) -> String {
        let hash = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return hash + ".audio"
    }
}
