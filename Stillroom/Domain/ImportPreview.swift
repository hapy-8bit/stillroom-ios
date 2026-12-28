import Foundation

/// Bounded single-batch import quotas. Streaming SHA-256 hashing and ImageIO
/// downsampled thumbnails keep memory flat even across full multi-album folders.
enum ImportBatchLimits {
    static let maxFilesPerBatch = 200
    static let maxBatchBytes: Int64 = 4 * 1_073_741_824 // 4 GB
    static let maxAudioFileBytes: Int64 = 512 * 1_048_576 // 512 MB
    static let maxCoverFileBytes: Int64 = 16 * 1_048_576 // 16 MB
    static let maxLyricFileBytes: Int64 = 1_048_576 // 1 MB
}

enum ImportMediaKind: String, Sendable {
    case audio, lyrics, cover, unsupported

    static func classify(_ name: String) -> Self {
        guard !name.isEmpty, name != ".", name != "..", !name.contains("/"),
              !name.contains("\\"), !name.contains("\0") else { return .unsupported }
        switch URL(fileURLWithPath: name).pathExtension.lowercased() {
        case "mp3", "m4a", "aac", "wav", "flac", "aif", "aiff", "caf", "alac": return .audio
        case "lrc", "txt": return .lyrics
        case "jpg", "jpeg", "png", "heic", "heif", "webp": return .cover
        default: return .unsupported
        }
    }

    static func nameKey(_ name: String) -> String {
        URL(fileURLWithPath: name).deletingPathExtension().lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

enum MusicImportPhase: Sendable { case choice, preparing, preview, importing, result }
enum ImportCompanionState: Sendable { case target, unmatched, ambiguous, conflict, failed, skipped }
enum ImportResultState: Sendable { case success, skipped, failed }

struct ImportExistingChoice: Identifiable, Sendable {
    let id: String
    let title: String
}

struct ImportAudioPreview: Identifiable, Sendable {
    let id: UUID
    let name: String
    let bytes: Int64
    var detail: String
    var albumTitle = ""
    var artistName = ""
    var albumKey = ""
    var embeddedArtworkData: Data? = nil
    var existingChoices: [ImportExistingChoice] = []
    var targetTrackID: String?
    var ownerID: UUID
    var valid = false
    var requiresCopy = false
}

struct ImportAudioTarget: Identifiable, Sendable {
    let id: UUID
    let title: String
}

/// Grouped cassette album summary shown in the import preview before commit.
struct ImportAlbumGroupSummary: Identifiable, Equatable, Sendable {
    let id: String
    let albumTitle: String
    let artistName: String
    let trackCount: Int
    let coverReadyCount: Int
}

struct ImportCompanionPreview: Identifiable, Sendable {
    let id: UUID
    let name: String
    let kind: ImportMediaKind
    var state: ImportCompanionState
    var selectedAudioID: UUID?
    var choices: [ImportAudioTarget] = []
    var detail = ""
    var error = ""
    var preview = ""
    /// App-generated JPEG bytes only; views never receive a picker URL or security scope.
    var imageData: Data?
    var appliesToAlbum = false
    var canChooseAlbumScope = false
}

struct MusicImportResult: Identifiable, Sendable {
    let id: UUID
    let name: String
    let state: ImportResultState
    let message: String
}

struct LibraryAppendResult: Sendable {
    let track: Track
    let tracks: [Track]
    let reused: Bool
}

enum ImportPreviewError: LocalizedError {
    case invalidType, emptyOrLarge, targetChanged, unresolved, tooManyFiles, batchTooLarge
    var errorDescription: String? {
        switch self {
        case .invalidType: return "请选择音乐、LRC／TXT 歌词，或 JPEG／PNG／HEIC／WebP 封面。"
        case .emptyOrLarge: return "文件为空或过大，请分批添加；单曲限 512 MB、歌词 1 MB、封面 16 MB。"
        case .targetChanged: return "目标歌曲已变化，请重新确认预览。"
        case .unresolved: return "请确认重复歌曲与配套目标，或明确跳过配套。"
        case .tooManyFiles: return "单次最多支持导入 \(ImportBatchLimits.maxFilesPerBatch) 个文件；已选内容保留，请分批添加。"
        case .batchTooLarge: return "单次导入原文件合计限 4 GB，请分批添加；已有音乐保留。"
        }
    }
}
