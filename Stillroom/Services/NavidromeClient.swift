import Foundation
import CryptoKit

enum NavidromeError: LocalizedError, Equatable {
    case invalidAddress, localhostAddress, missingAccount, missingPassword, notConnected
    case network, insecurePublicHTTP, untrustedCertificate, hostNotFound, unreachableHost
    case rejected, server(Int), invalidResponse, tooLarge, corruptCatalog, credentials

    var errorDescription: String? {
        switch self {
        case .invalidAddress: "请填写有效的音乐服务器根地址（如 192.168.1.10:4533 或域名）。"
        case .localhostAddress: "localhost 或 127.0.0.1 指向手机本机，无法连接到电脑或 NAS。请改填局域网 IP（如 192.168.1.10:4533）或 Tailscale 域名。"
        case .missingAccount: "请填写服务器用户名。"
        case .missingPassword: "请填写服务器密码。"
        case .notConnected: "请先连接这首音乐所属的服务器。"
        case .network: "无法连接音乐服务器，请检查网络、地址和 HTTPS 证书后重试。"
        case .insecurePublicHTTP: "iOS 要求公网连接使用 HTTPS。若在家里 Wi-Fi，请使用局域网 IP（如 192.168.1.10:4533）；出门 5G 建议使用 Tailscale HTTPS 或自有域名。"
        case .untrustedCertificate: "服务器的 HTTPS 证书不受信任或已过期，请使用受信任的证书（如 Tailscale HTTPS 或 Let's Encrypt）。"
        case .hostNotFound: "找不到该服务器地址，请检查拼写、端口号与当前网络（出门 5G 请确认 Tailscale 已开启）。"
        case .unreachableHost: "无法连接到服务器，请确认电脑或 NAS 已启动 Navidrome、防火墙已放行 4533 端口，并允许「本地网络」权限。"
        case .rejected: "服务器拒绝访问，请检查登录信息和权限。"
        case .server(let code): "服务器未完成请求（代码 \(code)），原曲库已保留。"
        case .invalidResponse: "服务器返回的曲库不完整或格式不正确，原曲库已保留。"
        case .tooLarge: "服务器返回的数据过大，请缩小曲库范围后重试。"
        case .corruptCatalog: "服务器曲库索引无法读取，原文件已保留。"
        case .credentials: "服务器登录信息暂不可用，请重新填写密码连接。"
        }
    }
}

actor NavidromeClient {
    let connection: NavidromeConnection
    private let password: String
    private let session: URLSession

    init(connection: NavidromeConnection, password: String, session: URLSession? = nil) {
        self.connection = connection
        self.password = password
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 60
        configuration.urlCache = nil
        self.session = session ?? URLSession(configuration: configuration)
    }

    static func normalizedAddress(_ address: String) throws -> URL {
        guard var parts = URLComponents(string: address.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme),
              parts.host?.isEmpty == false, parts.user == nil, parts.password == nil,
              parts.query == nil, parts.fragment == nil else { throw NavidromeError.invalidAddress }
        parts.scheme = scheme
        while parts.path.hasSuffix("/") { parts.path.removeLast() }
        guard let url = parts.url else { throw NavidromeError.invalidAddress }
        return url
    }

    /// Cleans common browser-copied Navidrome URLs entered in the UI form:
    /// trims whitespace, prepends an appropriate scheme (`http://` for private LAN/local hosts
    /// or `https://` for public domains) when omitted, and strips Navidrome's web-UI SPA
    /// suffix (`/app`, `/app/...`, `#/...`) while preserving reverse-proxy subpaths.
    /// Credentials, query strings, and non-HTTP schemes are kept intact so `normalizedAddress(_:)`
    /// continues to reject unsafe inputs.
    nonisolated static func sanitizedUserInputAddress(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        var candidate = trimmed
        if !hasExplicitScheme(candidate) {
            let hostPart = candidate.split(separator: "/", maxSplits: 1).first.map(String.init) ?? candidate
            let bareHost = hostWithoutPort(hostPart).lowercased()
            let defaultScheme = isPrivateOrLocalHost(bareHost) ? "http" : "https"
            candidate = "\(defaultScheme)://\(candidate)"
        }

        guard var parts = URLComponents(string: candidate),
              let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme),
              parts.host?.isEmpty == false,
              parts.user == nil, parts.password == nil, parts.query == nil else {
            return trimmed
        }

        parts.scheme = scheme
        if let fragment = parts.fragment, fragment.isEmpty || fragment.hasPrefix("/") {
            parts.fragment = nil
        }
        if parts.fragment == nil {
            var path = parts.path
            while path.hasSuffix("/") { path.removeLast() }
            if path == "/app" {
                path = ""
            } else if path.hasSuffix("/app") {
                path.removeLast(4)
            } else if let range = path.range(of: "/app/") {
                path = String(path[..<range.lowerBound])
            }
            while path.hasSuffix("/") { path.removeLast() }
            parts.path = path
        }
        return parts.url?.absoluteString ?? trimmed
    }

    nonisolated static func isLoopbackAddress(_ address: String) -> Bool {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let candidate = hasExplicitScheme(trimmed) ? trimmed : "http://\(trimmed)"
        guard let host = URLComponents(string: candidate)?.host?.lowercased() else { return false }
        return isLoopbackHost(host)
    }

    nonisolated static func isLoopbackHost(_ host: String?) -> Bool {
        guard let host = host?.lowercased() else { return false }
        return host == "localhost" || host == "127.0.0.1" || host == "::1" || host == "[::1]"
    }

    nonisolated static func mapTransportError(_ error: Error, host: String?) -> NavidromeError {
        // Never interpolate NSError descriptions or userInfo: they can contain signed request URLs.
        let nsError = error as NSError
        guard nsError.domain == NSURLErrorDomain else { return .network }
        switch URLError.Code(rawValue: nsError.code) {
        case .appTransportSecurityRequiresSecureConnection:
            return .insecurePublicHTTP
        case .serverCertificateUntrusted, .serverCertificateHasBadDate,
             .serverCertificateNotYetValid, .serverCertificateHasUnknownRoot,
             .secureConnectionFailed, .clientCertificateRejected, .clientCertificateRequired:
            return .untrustedCertificate
        case .cannotFindHost, .dnsLookupFailed:
            return .hostNotFound
        case .cannotConnectToHost, .timedOut, .networkConnectionLost, .notConnectedToInternet:
            return isLoopbackHost(host) ? .localhostAddress : .unreachableHost
        default:
            return .network
        }
    }

    private nonisolated static func hasExplicitScheme(_ value: String) -> Bool {
        if value.contains("://") { return true }
        guard let colon = value.firstIndex(of: ":") else { return false }
        let before = value[..<colon]
        let after = value[value.index(after: colon)...]
        if let firstAfter = after.first, firstAfter.isNumber { return false }
        guard let firstBefore = before.first, firstBefore.isLetter else { return false }
        return before.allSatisfy { $0.isLetter || $0.isNumber || "+-.".contains($0) }
    }

    private nonisolated static func hostWithoutPort(_ authority: String) -> String {
        if authority.hasPrefix("["), let closing = authority.firstIndex(of: "]") {
            return String(authority[...closing])
        }
        return authority.split(separator: ":", maxSplits: 1).first.map(String.init) ?? authority
    }

    private nonisolated static func isPrivateOrLocalHost(_ host: String) -> Bool {
        guard !host.isEmpty else { return false }
        if isLoopbackHost(host) || host.hasSuffix(".local") || host.hasSuffix(".lan") {
            return true
        }
        if !host.contains(".") {
            return true
        }
        let octets = host.split(separator: ".").compactMap { Int($0) }
        guard octets.count == 4, octets.allSatisfy({ (0...255).contains($0) }) else {
            return false
        }
        if octets[0] == 10 || octets[0] == 127 { return true }
        if octets[0] == 192 && octets[1] == 168 { return true }
        if octets[0] == 172 && (16...31).contains(octets[1]) { return true }
        if octets[0] == 100 && (64...127).contains(octets[1]) { return true }
        return false
    }

    /// Tokens belong to one request URL, not the catalog. Never log this URL:
    /// URLSession errors can contain its authentication query in their userInfo.
    nonisolated func url(_ endpoint: String, parameters: [String: String] = [:], salt: String? = nil) throws -> URL {
        guard endpoint.range(of: "^[A-Za-z][A-Za-z0-9]*$", options: .regularExpression) != nil,
              var parts = URLComponents(url: connection.baseURL, resolvingAgainstBaseURL: false) else {
            throw NavidromeError.invalidAddress
        }
        let salt = salt ?? UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let token = Insecure.MD5.hash(data: Data((password + salt).utf8))
            .map { String(format: "%02x", $0) }.joined()
        parts.path += "/rest/\(endpoint).view"
        var fields = parameters
        fields["u"] = connection.username
        fields["t"] = token
        fields["s"] = salt
        fields["v"] = "1.16.1"
        fields["c"] = "OneCassette"
        fields["f"] = "json"
        parts.queryItems = fields.keys.sorted().map { URLQueryItem(name: $0, value: fields[$0]) }
        guard let url = parts.url else { throw NavidromeError.invalidAddress }
        return url
    }

    nonisolated func streamURL(songID: String) throws -> URL {
        // Preserve the original MP3/AAC/FLAC byte stream and its byte ranges.
        // A server-side transcode fallback can be negotiated separately later.
        try url("stream", parameters: ["id": songID, "format": "raw"])
    }

    func ping() async throws { _ = try await json("ping") }

    func fetchCatalog(onProgress: @escaping @MainActor (String) -> Void = { _ in }) async throws -> NavidromeCatalog {
        var albums: [MusicCollection] = []
        var tracks: [Track] = []
        var albumIDs = Set<String>()
        var trackIDs = Set<String>()
        var offset = 0
        while true {
            try Task.checkCancellation()
            let response = try await json("getAlbumList2", parameters: [
                "type": "newest", "size": "100", "offset": String(offset)
            ])
            guard let list = response.albumList2 else { throw NavidromeError.invalidResponse }
            let batch = list.album ?? []
            if batch.isEmpty { break }
            for entry in batch {
                guard !entry.id.isEmpty, albumIDs.insert(entry.id).inserted,
                      albumIDs.count <= 5_000 else { throw NavidromeError.invalidResponse }
            }
            let details = try await Self.boundedMap(batch) { entry in
                let detail = try await self.json("getAlbum", parameters: ["id": entry.id])
                guard let album = detail.album, album.id == entry.id else { throw NavidromeError.invalidResponse }
                return album
            }
            for (index, album) in details.enumerated() {
                let songs = try album.musicTracks(connectionID: connection.id)
                for track in songs {
                    guard trackIDs.insert(track.id).inserted else { throw NavidromeError.invalidResponse }
                    tracks.append(track)
                }
                guard tracks.count <= 20_000 else { throw NavidromeError.tooLarge }
                albums.append(album.collection(connectionID: connection.id, songs: songs,
                                               fallbackCreated: batch[index].created))
                await onProgress("正在整理 \(albums.count) 张专辑 · \(tracks.count) 首音乐")
            }
            // Servers may impose a smaller page size. Only an empty page ends
            // scanning; offset advances by the number actually received.
            offset += batch.count
        }
        let response = try await json("getPlaylists")
        guard let list = response.playlists else { throw NavidromeError.invalidResponse }
        var playlists: [MusicCollection] = []
        let summaries = list.playlist ?? []
        guard summaries.count <= 2_000, Set(summaries.map(\.id)).count == summaries.count else {
            throw NavidromeError.invalidResponse
        }
        // Four simultaneous detail reads bound memory and server load. A batch
        // completes before publication, preserving the server's playlist order.
        for start in stride(from: 0, to: summaries.count, by: 4) {
            try Task.checkCancellation()
            let batch = Array(summaries[start..<min(start + 4, summaries.count)])
            let details = try await Self.boundedMap(batch) { summary in
                let detail = try await self.json("getPlaylist", parameters: ["id": summary.id])
                guard let playlist = detail.playlist, playlist.id == summary.id else { throw NavidromeError.invalidResponse }
                return playlist
            }
            for (index, playlist) in details.enumerated() {
                let entries = try playlist.musicTracks(connectionID: connection.id)
                for track in entries where trackIDs.insert(track.id).inserted { tracks.append(track) }
                playlists.append(playlist.collection(connectionID: connection.id, songs: entries,
                                                     fallbackCreated: batch[index].created))
            }
            guard playlists.count <= 2_000, tracks.count <= 20_000 else { throw NavidromeError.tooLarge }
            await onProgress("已整理 \(albums.count) 张专辑 · 播放列表 \(playlists.count)/\(summaries.count)")
        }
        return NavidromeCatalog(connection: connection, tracks: tracks, albums: albums,
                                playlists: playlists, updatedAt: Date())
    }

    private nonisolated static func boundedMap<Input: Sendable, Output: Sendable>(
        _ inputs: [Input], transform: @escaping @Sendable (Input) async throws -> Output
    ) async throws -> [Output] {
        var output: [Output] = []
        for start in stride(from: 0, to: inputs.count, by: 4) {
            try Task.checkCancellation()
            let end = min(start + 4, inputs.count)
            let batch = try await withThrowingTaskGroup(of: (Int, Output).self) { group in
                for index in start..<end {
                    group.addTask { (index, try await transform(inputs[index])) }
                }
                var results: [(Int, Output)] = []
                for try await result in group { results.append(result) }
                return results.sorted { $0.0 < $1.0 }.map(\.1)
            }
            output.append(contentsOf: batch)
        }
        return output
    }

    /// Returns cover image bytes, or `nil` when the server reports that the
    /// collection simply has no artwork (HTTP 404 or Subsonic code 70).
    func coverArt(id: String) async throws -> Data? {
        do {
            let (data, response) = try await request("getCoverArt", parameters: ["id": id, "size": "512"], limit: 4 * 1_024 * 1_024)
            if response.mimeType?.hasPrefix("image/") == true {
                return data
            }
            if let envelope = try? JSONDecoder().decode(SubsonicEnvelope.self, from: data) {
                let code = envelope.response.error?.code ?? 0
                if [40, 41, 42, 43, 44].contains(code) { throw NavidromeError.rejected }
                if code == 70 { return nil }
            }
            return nil
        } catch NavidromeError.server(404) {
            return nil
        }
    }

    /// Downloads a single remote audio stream directly to disk with bounded memory.
    func downloadStream(songID: String, to destination: URL) async throws -> Int64 {
        let address = try url("stream", parameters: ["id": songID, "format": "raw"])
        let (tempURL, response): (URL, URLResponse)
        do {
            (tempURL, response) = try await session.download(for: URLRequest(url: address))
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if Task.isCancelled { throw CancellationError() }
            throw Self.mapTransportError(error, host: connection.baseURL.host)
        }
        defer { try? FileManager.default.removeItem(at: tempURL) }
        guard let http = response as? HTTPURLResponse else { throw NavidromeError.invalidResponse }
        guard http.statusCode != 401, http.statusCode != 403 else { throw NavidromeError.rejected }
        guard http.statusCode == 200 else { throw NavidromeError.server(http.statusCode) }
        let fileSize = (try? tempURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard fileSize > 0, Int64(fileSize) <= ImportBatchLimits.maxAudioFileBytes else {
            throw NavidromeError.tooLarge
        }
        let fm = FileManager.default
        try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        if fm.fileExists(atPath: destination.path) {
            try fm.removeItem(at: destination)
        }
        try fm.moveItem(at: tempURL, to: destination)
        return Int64(fileSize)
    }

    /// Fetches OpenSubsonic synced/unsynced lyrics first, falling back to classic `getLyrics`.
    func fetchLyrics(songID: String, artist: String, title: String) async throws -> String? {
        if let response = try? await json("getLyricsBySongId", parameters: ["id": songID]),
           let list = response.lyricsList?.structuredLyrics, !list.isEmpty {
            if let synced = list.first(where: { $0.synced == true && !($0.line?.isEmpty ?? true) }),
               let lines = synced.line {
                let lrc = lines.compactMap { entry -> String? in
                    guard let startMs = entry.start else { return nil }
                    let text = (entry.value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let totalCs = max(0, startMs / 10)
                    let mins = totalCs / 6000
                    let secs = (totalCs % 6000) / 100
                    let cs = totalCs % 100
                    return String(format: "[%02d:%02d.%02d]%@", mins, secs, cs, text)
                }.joined(separator: "\n")
                if !lrc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return lrc }
            }
            if let plain = list.first(where: { !($0.line?.isEmpty ?? true) }), let lines = plain.line {
                let text = lines.compactMap(\.value).joined(separator: "\n")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty { return text }
            }
        }
        let response = try await json("getLyrics", parameters: ["artist": artist, "title": title])
        let raw = response.lyrics?.value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? nil : raw
    }

    func star(songID: String) async throws {
        _ = try await json("star", parameters: ["id": songID])
    }

    func unstar(songID: String) async throws {
        _ = try await json("unstar", parameters: ["id": songID])
    }

    func scrobble(songID: String, submission: Bool = true) async throws {
        _ = try await json("scrobble", parameters: [
            "id": songID,
            "submission": submission ? "true" : "false"
        ])
    }

    private func json(_ endpoint: String, parameters: [String: String] = [:]) async throws -> SubsonicResponse {
        let (data, _) = try await request(endpoint, parameters: parameters, limit: 8 * 1_024 * 1_024)
        let envelope: SubsonicEnvelope
        do { envelope = try JSONDecoder().decode(SubsonicEnvelope.self, from: data) }
        catch { throw NavidromeError.invalidResponse }
        guard envelope.response.status == "ok" else {
            if [40, 41, 42, 43, 44].contains(envelope.response.error?.code ?? 0) { throw NavidromeError.rejected }
            throw NavidromeError.server(envelope.response.error?.code ?? 0)
        }
        return envelope.response
    }

    private func request(_ endpoint: String, parameters: [String: String], limit: Int) async throws -> (Data, HTTPURLResponse) {
        let address = try url(endpoint, parameters: parameters)
        do {
            let (bytes, response) = try await session.bytes(for: URLRequest(url: address))
            guard let http = response as? HTTPURLResponse else { throw NavidromeError.invalidResponse }
            guard http.statusCode != 401, http.statusCode != 403 else { throw NavidromeError.rejected }
            guard http.statusCode == 200 else { throw NavidromeError.server(http.statusCode) }
            guard response.expectedContentLength <= Int64(limit) else { throw NavidromeError.tooLarge }
            var data = Data()
            for try await byte in bytes {
                if data.count >= limit { throw NavidromeError.tooLarge }
                data.append(byte)
            }
            try Task.checkCancellation()
            guard !data.isEmpty else { throw NavidromeError.invalidResponse }
            return (data, http)
        } catch is CancellationError { throw CancellationError() }
        catch let error as NavidromeError { throw error }
        catch {
            if Task.isCancelled { throw CancellationError() }
            // Do not propagate NSError descriptions containing signed URLs.
            throw Self.mapTransportError(error, host: connection.baseURL.host)
        }
    }
}
