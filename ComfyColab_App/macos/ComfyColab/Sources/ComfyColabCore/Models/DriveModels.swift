import Foundation

/// Semantic entry type returned by `comfycolab drive-fs list`.
public enum DriveEntryKind: String, Codable, Equatable, Hashable, Sendable {
    case folder
    case model
    case image
    case video
    case audio
    case text
    case archive
    case other

    public var systemImage: String {
        switch self {
        case .folder:
            return "folder.fill"
        case .model:
            return "cube.box.fill"
        case .image:
            return "photo"
        case .video:
            return "film"
        case .audio:
            return "waveform"
        case .text:
            return "doc.text"
        case .archive:
            return "archivebox"
        case .other:
            return "doc"
        }
    }
}

/// Single file or directory node inside `MyDrive/ComfyUI_Data/`.
public struct DriveNode: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let name: String
    public let relPath: String
    public let isDir: Bool
    public let sizeBytes: Int64
    public let modifiedTs: TimeInterval
    public let kind: DriveEntryKind
    public let isProtected: Bool

    public var id: String { relPath }

    public var parentRelPath: String {
        let components = relPath.split(separator: "/").dropLast()
        return components.joined(separator: "/")
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case relPath = "rel_path"
        case isDir = "is_dir"
        case sizeBytes = "size_bytes"
        case modifiedTs = "modified_ts"
        case kind
        case isProtected = "is_protected"
    }

    public init(
        name: String,
        relPath: String,
        isDir: Bool,
        sizeBytes: Int64 = 0,
        modifiedTs: TimeInterval = 0,
        kind: DriveEntryKind? = nil,
        isProtected: Bool = false
    ) {
        self.name = name
        self.relPath = relPath
        self.isDir = isDir
        self.sizeBytes = max(0, sizeBytes)
        self.modifiedTs = modifiedTs
        self.kind = kind ?? (isDir ? .folder : .other)
        self.isProtected = isProtected
    }
}

/// Disk capacity statistics returned alongside directory listings.
public struct DriveDiskStats: Codable, Equatable, Sendable {
    public let driveFreeBytes: Int64
    public let driveTotalBytes: Int64
    public let nvmeFreeBytes: Int64
    public let nvmeTotalBytes: Int64

    private enum CodingKeys: String, CodingKey {
        case driveFreeBytes = "drive_free_bytes"
        case driveTotalBytes = "drive_total_bytes"
        case nvmeFreeBytes = "nvme_free_bytes"
        case nvmeTotalBytes = "nvme_total_bytes"
    }

    public init(
        driveFreeBytes: Int64 = 0,
        driveTotalBytes: Int64 = 0,
        nvmeFreeBytes: Int64 = 0,
        nvmeTotalBytes: Int64 = 0
    ) {
        self.driveFreeBytes = max(0, driveFreeBytes)
        self.driveTotalBytes = max(0, driveTotalBytes)
        self.nvmeFreeBytes = max(0, nvmeFreeBytes)
        self.nvmeTotalBytes = max(0, nvmeTotalBytes)
    }
}

/// Response returned by `comfycolab drive-fs list`.
public struct DriveListResponse: Codable, Equatable, Sendable {
    public let path: String
    public let parent: String?
    public let entries: [DriveNode]
    public let disk: DriveDiskStats?

    public init(
        path: String,
        parent: String? = nil,
        entries: [DriveNode],
        disk: DriveDiskStats? = nil
    ) {
        self.path = path
        self.parent = parent
        self.entries = entries
        self.disk = disk
    }
}

/// Preview payload returned by `comfycolab drive-fs preview`.
public struct DrivePreviewPayload: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Equatable, Sendable {
        case text
        case image
        case binary
    }

    public let kind: Kind
    public let relPath: String
    public let text: String?
    public let truncated: Bool?
    public let mimeType: String?
    public let base64: String?
    public let width: Int?
    public let height: Int?
    public let sizeBytes: Int64

    private enum CodingKeys: String, CodingKey {
        case kind
        case relPath = "rel_path"
        case text
        case truncated
        case mimeType = "mime_type"
        case base64
        case width
        case height
        case sizeBytes = "size_bytes"
    }

    public init(
        kind: Kind,
        relPath: String,
        text: String? = nil,
        truncated: Bool? = nil,
        mimeType: String? = nil,
        base64: String? = nil,
        width: Int? = nil,
        height: Int? = nil,
        sizeBytes: Int64 = 0
    ) {
        self.kind = kind
        self.relPath = relPath
        self.text = text
        self.truncated = truncated
        self.mimeType = mimeType
        self.base64 = base64
        self.width = width
        self.height = height
        self.sizeBytes = max(0, sizeBytes)
    }

    public var decodedImageData: Data? {
        guard kind == .image, let base64 else { return nil }
        return Data(base64Encoded: base64)
    }
}

/// Active upload/download progress state for Drive Explorer UI.
public enum DriveTransferState: Equatable, Sendable {
    case idle
    case uploading(name: String, bytes: Int64)
    case downloading(name: String, bytes: Int64)
    case completed(message: String)
    case failed(message: String)

    public var isBusy: Bool {
        switch self {
        case .uploading, .downloading:
            return true
        case .idle, .completed, .failed:
            return false
        }
    }
}

/// Errors emitted by `DriveFileService`.
public enum DriveFileError: Error, Equatable, LocalizedError, Sendable {
    case notConnected
    case invalidPath(String)
    case protectedItem(String)
    case commandFailed(String)
    case invalidPayload(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .notConnected:
            return "Chưa kết nối tới phiên GPU Colab / Google Drive."
        case .invalidPath(let path):
            return "Đường dẫn Drive không hợp lệ: \(path)"
        case .protectedItem(let path):
            return "Thư mục hệ thống được bảo vệ, không thể thay đổi: \(path)"
        case .commandFailed(let detail):
            return detail
        case .invalidPayload(let detail):
            return "Dữ liệu phản hồi Drive không hợp lệ: \(detail)"
        case .cancelled:
            return "Đã hủy tác vụ truyền tệp."
        }
    }
}
