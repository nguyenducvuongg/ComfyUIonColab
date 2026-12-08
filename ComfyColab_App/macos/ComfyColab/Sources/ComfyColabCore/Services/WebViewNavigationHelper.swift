import Foundation

/// Navigation routing decision for requests initiated inside the embedded ComfyUI `WKWebView`.
public enum WebViewNavigationDecision: Equatable, Hashable, Sendable {
    case allow
    case download
    case openExternally
    case cancel
}

/// Pure, testable URL navigation, download, and filename collision policies for `ComfyWebView`.
public enum WebViewNavigationHelper {
    private static let fallbackFilename = "download"
    private static let maxStemCharacterCount = 180

    /// Returns `true` when a navigation action should be routed to `WKDownload` (attachments, `blob:`, or `data:`).
    public static func shouldDownload(shouldPerformDownload: Bool, scheme: String?) -> Bool {
        if shouldPerformDownload {
            return true
        }
        guard let normalizedScheme = scheme?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !normalizedScheme.isEmpty else {
            return false
        }
        return normalizedScheme == "blob" || normalizedScheme == "data"
    }

    /// Returns `true` when an HTTP/navigation response should download instead of rendering inline.
    public static func shouldDownloadResponse(
        canShowMIMEType: Bool,
        contentDisposition: String?,
        isForMainFrame: Bool = true
    ) -> Bool {
        if isAttachmentContentDisposition(contentDisposition) {
            return true
        }
        return !canShowMIMEType && isForMainFrame
    }

    /// Returns `true` when a `Content-Disposition` header specifies the `attachment` disposition type.
    public static func isAttachmentContentDisposition(_ header: String?) -> Bool {
        guard let header else { return false }
        let disposition = header
            .split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return disposition == "attachment"
    }

    /// Extracts a `filename*=` or `filename=` parameter from a `Content-Disposition` header if present.
    public static func filenameFromContentDisposition(_ header: String?) -> String? {
        guard let header, !header.isEmpty else { return nil }

        let parts = header.split(separator: ";").dropFirst()
        var extendedFilename: String?
        var basicFilename: String?

        for rawPart in parts {
            let trimmed = rawPart.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let equalsIndex = trimmed.firstIndex(of: "=") else { continue }
            let key = trimmed[..<equalsIndex].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let rawValue = String(trimmed[trimmed.index(after: equalsIndex)...])
                .trimmingCharacters(in: .whitespacesAndNewlines)

            if key == "filename*" {
                let unquoted = stripSurroundingQuotes(rawValue)
                let encodedValue: String
                if let range = unquoted.range(of: "''") {
                    encodedValue = String(unquoted[range.upperBound...])
                } else {
                    encodedValue = unquoted
                }
                let decoded = encodedValue.removingPercentEncoding ?? encodedValue
                if !decoded.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    extendedFilename = decoded
                }
            } else if key == "filename" {
                let unquoted = stripSurroundingQuotes(rawValue)
                if !unquoted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    basicFilename = unquoted
                }
            }
        }

        return extendedFilename ?? basicFilename
    }

    /// Resolves a sensible filename from `Content-Disposition`, WebKit's `suggestedFilename`, and `mimeType`.
    public static func preferredDownloadFilename(
        suggestedFilename: String?,
        mimeType: String?,
        contentDisposition: String?
    ) -> String {
        if let headerName = filenameFromContentDisposition(contentDisposition) {
            let sanitized = sanitizeFilename(headerName)
            if sanitized != fallbackFilename || isExplicitFallbackName(headerName) {
                return sanitized
            }
        }

        if let suggestedFilename {
            let trimmed = suggestedFilename.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, trimmed.caseInsensitiveCompare("unknown") != .orderedSame {
                let sanitized = sanitizeFilename(trimmed)
                if sanitized != fallbackFilename || isExplicitFallbackName(trimmed) {
                    return sanitized
                }
            }
        }

        return fallbackFilenameForMIMEType(mimeType) ?? fallbackFilename
    }

    /// Returns `true` only for loopback hostnames (`localhost`, `127.0.0.1`, `::1`).
    public static func isLoopbackHost(_ host: String?) -> Bool {
        guard let rawHost = host?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !rawHost.isEmpty else {
            return false
        }
        let normalized = rawHost.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        return normalized == "localhost"
            || normalized == "127.0.0.1"
            || normalized == "::1"
    }

    /// Returns `true` when `host` is a valid Tailscale MagicDNS (`*.ts.net`) hostname or CGNAT IP (`100.64.0.0/10`).
    public static func isTailscaleHost(_ host: String?) -> Bool {
        guard let rawHost = host?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !rawHost.isEmpty else {
            return false
        }
        let normalized = rawHost.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        if normalized.hasSuffix(".ts.net") {
            let prefix = String(normalized.dropLast(".ts.net".count))
            return !prefix.isEmpty
                && !prefix.hasPrefix(".")
                && !prefix.hasSuffix(".")
                && !prefix.contains("..")
        }

        let octets = normalized.split(separator: ".", omittingEmptySubsequences: false)
        guard octets.count == 4 else { return false }
        let nums = octets.compactMap { Int($0) }
        guard nums.count == 4 else { return false }
        return nums[0] == 100
            && (64...127).contains(nums[1])
            && (0...255).contains(nums[2])
            && (0...255).contains(nums[3])
    }

    /// Determines whether a navigation action stays inside the embedded `WKWebView`, downloads, opens externally, or cancels.
    public static func navigationDecision(
        for url: URL?,
        shouldPerformDownload: Bool,
        isMainFrame: Bool = true,
        isLinkActivated: Bool = false,
        allowedHost: String? = nil
    ) -> WebViewNavigationDecision {
        if shouldDownload(shouldPerformDownload: shouldPerformDownload, scheme: url?.scheme) {
            return .download
        }

        guard let url,
              let scheme = url.scheme?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !scheme.isEmpty else {
            return .cancel
        }

        switch scheme {
        case "about":
            return .allow
        case "http", "https":
            if isLoopbackHost(url.host) {
                return .allow
            }
            if let allowedHost,
               isTailscaleHost(allowedHost),
               let urlHost = url.host?.trimmingCharacters(in: .whitespacesAndNewlines),
               urlHost.caseInsensitiveCompare(allowedHost.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame {
                return .allow
            }
            if isMainFrame || isLinkActivated {
                return .openExternally
            }
            return .allow
        case "mailto":
            return .openExternally
        default:
            return .cancel
        }
    }

    /// Strips directory traversal, illegal path characters, control chars, and dot-only names.
    public static func sanitizeFilename(_ rawFilename: String?) -> String {
        guard let rawFilename else {
            return fallbackFilename
        }

        let trimmedInput = rawFilename.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedInput.isEmpty else {
            return fallbackFilename
        }

        let pathSegments = trimmedInput.components(separatedBy: CharacterSet(charactersIn: "/\\"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard let lastSegment = pathSegments.last else {
            return fallbackFilename
        }

        var cleanedScalars: [UnicodeScalar] = []
        cleanedScalars.reserveCapacity(lastSegment.unicodeScalars.count)
        for scalar in lastSegment.unicodeScalars {
            if CharacterSet.controlCharacters.contains(scalar) || scalar == ":" || scalar == "\0" {
                cleanedScalars.append("_")
            } else {
                cleanedScalars.append(scalar)
            }
        }

        var cleaned = String(String.UnicodeScalarView(cleanedScalars))
            .trimmingCharacters(in: .whitespacesAndNewlines)

        while cleaned.hasPrefix(".") {
            cleaned.removeFirst()
        }
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleaned.isEmpty, cleaned != ".", cleaned != ".." else {
            return fallbackFilename
        }

        return truncateFilenamePreservingExtension(cleaned)
    }

    /// Builds a collision-safe file URL inside `directory` using `_1`, `_2`, ... suffixes when files already exist.
    public static func uniqueDestinationURL(
        in directory: URL,
        suggestedFilename: String?,
        fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
    ) -> URL {
        let sanitized = sanitizeFilename(suggestedFilename)
        let initialURL = directory.appendingPathComponent(sanitized, isDirectory: false)
        if !fileExists(initialURL) {
            return initialURL
        }

        let nsName = sanitized as NSString
        let stem = nsName.deletingPathExtension
        let ext = nsName.pathExtension

        var index = 1
        while true {
            let candidateName = ext.isEmpty ? "\(stem)_\(index)" : "\(stem)_\(index).\(ext)"
            let candidateURL = directory.appendingPathComponent(candidateName, isDirectory: false)
            if !fileExists(candidateURL) {
                return candidateURL
            }
            index += 1
        }
    }

    /// Resolves the user's `~/Downloads` directory URL.
    public static func defaultDownloadsDirectory(fileManager: FileManager = .default) -> URL {
        fileManager.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Downloads", isDirectory: true)
    }

    /// Resolves the ComfyReel studio URL (`/comfyreel/`) from a base ComfyUI loopback server URL.
    public static func comfyReelURL(from baseURL: URL) -> URL {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return baseURL.appendingPathComponent("comfyreel", isDirectory: true)
        }
        components.path = "/comfyreel/"
        components.query = nil
        components.fragment = nil
        return components.url ?? baseURL.appendingPathComponent("comfyreel", isDirectory: true)
    }

    private static func stripSurroundingQuotes(_ value: String) -> String {
        guard value.count >= 2 else { return value }
        if (value.hasPrefix("\"") && value.hasSuffix("\""))
            || (value.hasPrefix("'") && value.hasSuffix("'")) {
            return String(value.dropFirst().dropLast())
        }
        return value
    }

    private static func isExplicitFallbackName(_ raw: String) -> Bool {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .caseInsensitiveCompare(fallbackFilename) == .orderedSame
    }

    private static func fallbackFilenameForMIMEType(_ mimeType: String?) -> String? {
        guard let normalized = mimeType?.split(separator: ";").first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(),
              !normalized.isEmpty else {
            return nil
        }

        switch normalized {
        case "application/json", "text/json":
            return "comfyui-workflow.json"
        case "image/png":
            return "comfyui-image.png"
        case "image/jpeg":
            return "comfyui-image.jpg"
        case "image/webp":
            return "comfyui-image.webp"
        case "video/mp4":
            return "comfyui-video.mp4"
        case "video/webm":
            return "comfyui-video.webm"
        default:
            return nil
        }
    }

    private static func truncateFilenamePreservingExtension(_ filename: String) -> String {
        let nsName = filename as NSString
        let stem = nsName.deletingPathExtension
        let ext = nsName.pathExtension

        guard stem.count > maxStemCharacterCount else {
            return filename
        }

        let truncatedStem = String(stem.prefix(maxStemCharacterCount))
        return ext.isEmpty ? truncatedStem : "\(truncatedStem).\(ext)"
    }
}
