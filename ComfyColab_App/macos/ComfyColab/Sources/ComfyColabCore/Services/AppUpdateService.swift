import AppKit
import CryptoKit
import Foundation

/// Parsed Semantic Version (`major.minor.patch[letter][-prerelease]`) with SemVer precedence ordering.
public struct SemanticVersion: Comparable, Equatable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let patchLetter: String?
    public let prerelease: String?

    public init(major: Int, minor: Int, patch: Int, patchLetter: String? = nil, prerelease: String? = nil) {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.patchLetter = patchLetter
        self.prerelease = prerelease
    }

    public init?(string raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let withoutPrefix: Substring = {
            if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
                return trimmed.dropFirst()
            }
            return Substring(trimmed)
        }()

        let withoutBuild = withoutPrefix.split(separator: "+", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
        let dashParts = withoutBuild.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let core = String(dashParts[0])
        let prerelease: String?
        if dashParts.count == 2 {
            let pre = String(dashParts[1])
            guard !pre.isEmpty else { return nil }
            prerelease = pre
        } else {
            prerelease = nil
        }

        let components = core.split(separator: ".", omittingEmptySubsequences: false)
        guard (2...3).contains(components.count) else { return nil }

        var parsedNumbers: [Int] = []
        parsedNumbers.reserveCapacity(3)
        var parsedPatchLetter: String?

        for (index, part) in components.enumerated() {
            if index == 2,
               let lastChar = part.last,
               lastChar.isASCII,
               lastChar >= "a",
               lastChar <= "z" {
                let digitsPart = part.dropLast()
                guard !digitsPart.isEmpty,
                      digitsPart.allSatisfy(\.isASCII),
                      digitsPart.allSatisfy(\.isNumber),
                      let number = Int(digitsPart),
                      number >= 0 else {
                    return nil
                }
                parsedNumbers.append(number)
                parsedPatchLetter = String(lastChar)
                continue
            }

            guard !part.isEmpty, part.allSatisfy(\.isASCII), part.allSatisfy(\.isNumber),
                  let number = Int(part), number >= 0 else {
                return nil
            }
            parsedNumbers.append(number)
        }

        self.major = parsedNumbers[0]
        self.minor = parsedNumbers[1]
        self.patch = parsedNumbers.count == 3 ? parsedNumbers[2] : 0
        self.patchLetter = parsedPatchLetter
        self.prerelease = prerelease
    }

    public var description: String {
        let base = "\(major).\(minor).\(patch)\(patchLetter ?? "")"
        if let prerelease {
            return "\(base)-\(prerelease)"
        }
        return base
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }

        switch (lhs.patchLetter, rhs.patchLetter) {
        case (nil, nil):
            break
        case (nil, .some):
            return true
        case (.some, nil):
            return false
        case let (.some(lLetter), .some(rLetter)):
            if lLetter != rLetter {
                return lLetter < rLetter
            }
        }

        switch (lhs.prerelease, rhs.prerelease) {
        case (nil, nil):
            return false
        case (.some, nil):
            return true
        case (nil, .some):
            return false
        case let (.some(lPre), .some(rPre)):
            return comparePrerelease(lPre, rPre)
        }
    }

    private static func comparePrerelease(_ lhs: String, _ rhs: String) -> Bool {
        let leftParts = lhs.split(separator: ".", omittingEmptySubsequences: false)
        let rightParts = rhs.split(separator: ".", omittingEmptySubsequences: false)
        for (l, r) in zip(leftParts, rightParts) {
            let lInt = Int(l)
            let rInt = Int(r)
            switch (lInt, rInt) {
            case let (li?, ri?) where li != ri:
                return li < ri
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            case (.some, .some):
                continue
            default:
                let cmp = l.compare(r, options: .literal)
                if cmp != .orderedSame {
                    return cmp == .orderedAscending
                }
            }
        }
        return leftParts.count < rightParts.count
    }
}

/// Metadata describing an official GitHub Release containing a macOS `.dmg` installer.
public struct AppReleaseInfo: Equatable, Sendable {
    public let tagName: String
    public let version: SemanticVersion
    public let title: String
    public let releaseNotes: String
    public let htmlURL: URL
    public let dmgAssetName: String
    public let dmgDownloadURL: URL
    public let dmgSizeBytes: Int64
    public let checksumAssetURL: URL?
    public let publishedAt: Date?

    public init(
        tagName: String,
        version: SemanticVersion,
        title: String,
        releaseNotes: String,
        htmlURL: URL,
        dmgAssetName: String,
        dmgDownloadURL: URL,
        dmgSizeBytes: Int64,
        checksumAssetURL: URL? = nil,
        publishedAt: Date? = nil
    ) {
        self.tagName = tagName
        self.version = version
        self.title = title
        self.releaseNotes = releaseNotes
        self.htmlURL = htmlURL
        self.dmgAssetName = dmgAssetName
        self.dmgDownloadURL = dmgDownloadURL
        self.dmgSizeBytes = dmgSizeBytes
        self.checksumAssetURL = checksumAssetURL
        self.publishedAt = publishedAt
    }
}

/// Observable lifecycle state of the in-app GitHub Releases updater.
public enum AppUpdateState: Equatable, Sendable {
    case idle
    case checking
    case upToDate(currentVersion: String, checkedAt: Date)
    case available(AppReleaseInfo)
    case downloading(release: AppReleaseInfo, progress: Double)
    case installing(release: AppReleaseInfo)
    case openedInstaller(release: AppReleaseInfo, dmgURL: URL)
    case failed(String)
}

/// Outcome of installing a verified downloaded `.dmg`.
public enum AppUpdateInstallOutcome: Equatable, Sendable {
    case willRelaunch
    case openedDMG(URL)
}

/// Errors surfaced during update discovery, checksum verification, or installation.
public enum AppUpdateError: Error, Equatable, Sendable {
    case invalidResponse
    case rateLimited
    case noPublishedRelease
    case noCompatibleAsset
    case untrustedDownloadHost
    case checksumMismatch
    case invalidBundle(String)
    case installFailed(String)
    case network(String)

    public func localizedMessage(language: AppLanguage) -> String {
        switch self {
        case .rateLimited:
            return AppStrings.text(.updateErrorRateLimited, language: language)
        case .noPublishedRelease, .noCompatibleAsset:
            return AppStrings.text(.updateErrorNoDMGAsset, language: language)
        case .checksumMismatch:
            return AppStrings.text(.updateErrorChecksumMismatch, language: language)
        case .untrustedDownloadHost:
            return "\(AppStrings.text(.updateErrorNetwork, language: language)) (Untrusted host)"
        case .invalidResponse:
            return AppStrings.text(.updateErrorNetwork, language: language)
        case .invalidBundle(let detail), .installFailed(let detail):
            return "\(AppStrings.text(.updateErrorInstallFailed, language: language)) (\(detail))"
        case .network(let detail):
            if detail.isEmpty {
                return AppStrings.text(.updateErrorNetwork, language: language)
            }
            return "\(AppStrings.text(.updateErrorNetwork, language: language)) (\(detail))"
        }
    }
}

public typealias UpdateDataFetcher = @Sendable (URL) async throws -> (Data, Int)
public typealias UpdateProgressHandler = @Sendable (Double) -> Void
public typealias UpdateFileDownloader = @Sendable (URL, URL, @escaping UpdateProgressHandler) async throws -> URL
public typealias UpdateInstaller = @Sendable (URL, AppReleaseInfo) async throws -> AppUpdateInstallOutcome

private struct GitHubReleasePayload: Decodable {
    struct Asset: Decodable {
        let name: String
        let size: Int64
        let browserDownloadURL: String

        enum CodingKeys: String, CodingKey {
            case name
            case size
            case browserDownloadURL = "browser_download_url"
        }
    }

    let tagName: String
    let name: String?
    let body: String?
    let htmlURL: String
    let draft: Bool
    let prerelease: Bool
    let publishedAt: String?
    let assets: [Asset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlURL = "html_url"
        case draft
        case prerelease
        case publishedAt = "published_at"
        case assets
    }
}

/// Checks GitHub Releases, verifies SHA-256 & code signature, and installs `.dmg` updates in-place.
@MainActor
public final class AppUpdateService: ObservableObject {
    public nonisolated static let repositoryOwner = "nguyenducvuongg"
    public nonisolated static let repositoryName = "ComfyUIonColab"
    public nonisolated static let expectedBundleIdentifier = "com.comfycolab.macos"

    public nonisolated static let latestReleaseAPIURL = URL(
        string: "https://api.github.com/repos/\(repositoryOwner)/\(repositoryName)/releases/latest"
    )!
    public nonisolated static let releasesPageURL = URL(
        string: "https://github.com/\(repositoryOwner)/\(repositoryName)/releases"
    )!

    @Published public private(set) var state: AppUpdateState = .idle
    @Published public private(set) var availableRelease: AppReleaseInfo?

    private let currentVersionProvider: @Sendable () -> String
    private var checkGeneration: UInt64 = 0
    private let dataFetcher: UpdateDataFetcher
    private let fileDownloader: UpdateFileDownloader
    private let installer: UpdateInstaller
    private let dateProvider: @Sendable () -> Date

    public init(
        currentVersionProvider: @escaping @Sendable () -> String = { AppUpdateService.currentBundleVersionString },
        dataFetcher: @escaping UpdateDataFetcher = { url in try await AppUpdateService.liveFetchData(url: url) },
        fileDownloader: @escaping UpdateFileDownloader = { src, dst, progress in try await AppUpdateService.liveDownloadFile(from: src, to: dst, onProgress: progress) },
        installer: @escaping UpdateInstaller = { dmg, release in try await AppUpdateService.liveInstallDMG(downloadedDMG: dmg, release: release) },
        dateProvider: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.currentVersionProvider = currentVersionProvider
        self.dataFetcher = dataFetcher
        self.fileDownloader = fileDownloader
        self.installer = installer
        self.dateProvider = dateProvider
    }

    public nonisolated static var currentBundleVersionString: String {
        if let raw = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return trimmed
            }
        }
        return "2.4.0"
    }

    public nonisolated static func isTrustedGitHubDownloadURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              !host.isEmpty else {
            return false
        }
        return host == "github.com"
            || host == "api.github.com"
            || host.hasSuffix(".githubusercontent.com")
    }

    public nonisolated static func parseLatestRelease(from data: Data) throws -> AppReleaseInfo {
        let payload: GitHubReleasePayload
        do {
            payload = try JSONDecoder().decode(GitHubReleasePayload.self, from: data)
        } catch {
            throw AppUpdateError.invalidResponse
        }

        guard !payload.draft, !payload.prerelease else {
            throw AppUpdateError.noPublishedRelease
        }
        guard let version = SemanticVersion(string: payload.tagName),
              let htmlURL = URL(string: payload.htmlURL),
              isTrustedGitHubDownloadURL(htmlURL) else {
            throw AppUpdateError.invalidResponse
        }

        let dmgCandidates = payload.assets.filter { $0.name.lowercased().hasSuffix(".dmg") }
        let selectedDMG = dmgCandidates.first { $0.name.localizedCaseInsensitiveContains("comfycolab") }
            ?? dmgCandidates.first
        guard let dmgAsset = selectedDMG else {
            throw AppUpdateError.noCompatibleAsset
        }
        guard let dmgURL = URL(string: dmgAsset.browserDownloadURL),
              isTrustedGitHubDownloadURL(dmgURL) else {
            throw AppUpdateError.untrustedDownloadHost
        }

        let checksumCandidate = payload.assets.first { asset in
            let lower = asset.name.lowercased()
            return lower == "sha256sums.txt" || lower == "\(dmgAsset.name.lowercased()).sha256"
        }
        var checksumURL: URL?
        if let checksumCandidate {
            guard let parsed = URL(string: checksumCandidate.browserDownloadURL),
                  isTrustedGitHubDownloadURL(parsed) else {
                throw AppUpdateError.untrustedDownloadHost
            }
            checksumURL = parsed
        }

        let publishedDate: Date? = {
            guard let rawDate = payload.publishedAt else { return nil }
            return ISO8601DateFormatter().date(from: rawDate)
        }()

        let releaseTitle = payload.name?.trimmingCharacters(in: .whitespacesAndNewlines)
        return AppReleaseInfo(
            tagName: payload.tagName,
            version: version,
            title: (releaseTitle?.isEmpty == false ? releaseTitle! : payload.tagName),
            releaseNotes: (payload.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            htmlURL: htmlURL,
            dmgAssetName: dmgAsset.name,
            dmgDownloadURL: dmgURL,
            dmgSizeBytes: dmgAsset.size,
            checksumAssetURL: checksumURL,
            publishedAt: publishedDate
        )
    }

    public nonisolated static func parseSHA256(forAssetName assetName: String, from content: String) -> String? {
        let targetName = (assetName as NSString).lastPathComponent.lowercased()
        let lines = content.split(whereSeparator: \.isNewline)

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let parts = line.split(maxSplits: 1, whereSeparator: \.isWhitespace)
            guard parts.count >= 1 else { continue }

            let hashCandidate = String(parts[0]).lowercased()
            guard hashCandidate.count == 64,
                  hashCandidate.allSatisfy({ ("0"..."9").contains($0) || ("a"..."f").contains($0) }) else {
                continue
            }

            if parts.count == 1 && lines.count == 1 {
                return hashCandidate
            }

            if parts.count == 2 {
                var fileToken = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
                if fileToken.hasPrefix("*") {
                    fileToken.removeFirst()
                }
                let baseToken = (fileToken as NSString).lastPathComponent.lowercased()
                if baseToken == targetName {
                    return hashCandidate
                }
            }
        }

        return nil
    }

    public nonisolated static func sha256Hex(ofFileAt url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()
        while autoreleasepool(invoking: {
            let chunk = handle.readData(ofLength: 65_536)
            if chunk.isEmpty {
                return false
            }
            hasher.update(data: chunk)
            return true
        }) {}

        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    public nonisolated static func canReplaceInstalledApp(
        bundleURL: URL,
        isWritable: (String) -> Bool = { FileManager.default.isWritableFile(atPath: $0) }
    ) -> Bool {
        let standardized = bundleURL.standardizedFileURL.path
        guard standardized.hasSuffix(".app"), !standardized.hasPrefix("/Volumes/") else {
            return false
        }
        let parentPath = bundleURL.deletingLastPathComponent().standardizedFileURL.path
        return isWritable(parentPath)
    }

    private func applyNoUpdateState(userInitiated: Bool, currentVersion: SemanticVersion) {
        if userInitiated {
            availableRelease = nil
            state = .upToDate(currentVersion: currentVersion.description, checkedAt: dateProvider())
            return
        }
        switch state {
        case .idle, .checking:
            availableRelease = nil
            state = .idle
        case .upToDate, .failed, .available, .downloading, .installing, .openedInstaller:
            break
        }
    }

    public func checkForUpdates(userInitiated: Bool, language: AppLanguage = .vi) async {
        if case .downloading = state { return }
        if case .installing = state { return }
        if !userInitiated {
            if case .checking = state { return }
        }

        checkGeneration &+= 1
        let generation = checkGeneration

        if userInitiated {
            state = .checking
        }

        let currentString = currentVersionProvider()
        guard let currentSemVer = SemanticVersion(string: currentString) else {
            if userInitiated {
                state = .failed(AppUpdateError.invalidResponse.localizedMessage(language: language))
            }
            return
        }

        do {
            let (data, statusCode) = try await dataFetcher(Self.latestReleaseAPIURL)
            guard generation == checkGeneration else { return }
            if statusCode == 404 {
                applyNoUpdateState(userInitiated: userInitiated, currentVersion: currentSemVer)
                return
            }
            if statusCode == 403 || statusCode == 429 {
                throw AppUpdateError.rateLimited
            }
            guard (200..<300).contains(statusCode) else {
                throw AppUpdateError.network("HTTP \(statusCode)")
            }

            let release = try Self.parseLatestRelease(from: data)
            if release.version > currentSemVer {
                availableRelease = release
                state = .available(release)
            } else {
                applyNoUpdateState(userInitiated: userInitiated, currentVersion: currentSemVer)
            }
        } catch AppUpdateError.noPublishedRelease {
            guard generation == checkGeneration else { return }
            applyNoUpdateState(userInitiated: userInitiated, currentVersion: currentSemVer)
        } catch let error as AppUpdateError {
            guard generation == checkGeneration else { return }
            if userInitiated {
                state = .failed(error.localizedMessage(language: language))
            }
        } catch {
            guard generation == checkGeneration else { return }
            if userInitiated {
                state = .failed(AppUpdateError.network(error.localizedDescription).localizedMessage(language: language))
            }
        }
    }

    public func downloadAndInstall(
        _ release: AppReleaseInfo,
        language: AppLanguage = .vi,
        onReadyToTerminate: @escaping @MainActor () -> Void
    ) async {
        if case .downloading = state { return }
        if case .installing = state { return }

        guard Self.isTrustedGitHubDownloadURL(release.dmgDownloadURL) else {
            state = .failed(AppUpdateError.untrustedDownloadHost.localizedMessage(language: language))
            return
        }

        let downloadDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("comfycolab-dmg-\(UUID().uuidString)", isDirectory: true)
        let dmgDestination = downloadDir.appendingPathComponent(release.dmgAssetName, isDirectory: false)
        var shouldCleanupDownloadDir = true
        defer {
            if shouldCleanupDownloadDir {
                try? FileManager.default.removeItem(at: downloadDir)
            }
        }

        do {
            try FileManager.default.createDirectory(at: downloadDir, withIntermediateDirectories: true)
            state = .downloading(release: release, progress: 0)

            let downloadedURL = try await fileDownloader(release.dmgDownloadURL, dmgDestination) { [weak self] progress in
                Task { @MainActor [weak self] in
                    guard let self, case .downloading = self.state else { return }
                    self.state = .downloading(release: release, progress: max(0, min(1, progress)))
                }
            }

            guard let checksumURL = release.checksumAssetURL else {
                throw AppUpdateError.checksumMismatch
            }
            guard Self.isTrustedGitHubDownloadURL(checksumURL) else {
                throw AppUpdateError.untrustedDownloadHost
            }
            let (checksumData, checksumStatus) = try await dataFetcher(checksumURL)
            guard (200..<300).contains(checksumStatus),
                  let checksumText = String(data: checksumData, encoding: .utf8),
                  let expectedHash = Self.parseSHA256(forAssetName: release.dmgAssetName, from: checksumText) else {
                throw AppUpdateError.checksumMismatch
            }
            let actualHash = try Self.sha256Hex(ofFileAt: downloadedURL)
            guard actualHash.caseInsensitiveCompare(expectedHash) == .orderedSame else {
                throw AppUpdateError.checksumMismatch
            }

            state = .installing(release: release)
            let outcome = try await installer(downloadedURL, release)
            switch outcome {
            case .willRelaunch:
                onReadyToTerminate()
            case .openedDMG(let openedURL):
                if openedURL.standardizedFileURL.path.hasPrefix(downloadDir.standardizedFileURL.path) {
                    shouldCleanupDownloadDir = false
                }
                state = .openedInstaller(release: release, dmgURL: openedURL)
            }
        } catch let error as AppUpdateError {
            state = .failed(error.localizedMessage(language: language))
        } catch {
            state = .failed(AppUpdateError.installFailed(error.localizedDescription).localizedMessage(language: language))
        }
    }

    // MARK: - Live URLSession & Disk Installation Helpers

    public nonisolated static func liveFetchData(url: URL) async throws -> (Data, Int) {
        guard isTrustedGitHubDownloadURL(url) else {
            throw AppUpdateError.untrustedDownloadHost
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("ComfyColab/\(currentBundleVersionString)", forHTTPHeaderField: "User-Agent")

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 30
        let redirectGuard = TrustedRedirectSessionDelegate()
        let session = URLSession(configuration: config, delegate: redirectGuard, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AppUpdateError.invalidResponse
        }
        if let resolvedURL = http.url, !isTrustedGitHubDownloadURL(resolvedURL) {
            throw AppUpdateError.untrustedDownloadHost
        }
        return (data, http.statusCode)
    }

    public nonisolated static func liveDownloadFile(
        from sourceURL: URL,
        to destinationURL: URL,
        onProgress: @escaping UpdateProgressHandler
    ) async throws -> URL {
        guard isTrustedGitHubDownloadURL(sourceURL) else {
            throw AppUpdateError.untrustedDownloadHost
        }

        return try await withCheckedThrowingContinuation { continuation in
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 30
            config.timeoutIntervalForResource = 600
            let delegate = LiveDownloadDelegate(
                destinationURL: destinationURL,
                onProgress: onProgress,
                continuation: continuation
            )
            let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
            delegate.attach(session: session)

            var request = URLRequest(url: sourceURL)
            request.httpMethod = "GET"
            request.setValue("ComfyColab/\(currentBundleVersionString)", forHTTPHeaderField: "User-Agent")
            session.downloadTask(with: request).resume()
        }
    }

    public nonisolated static func liveInstallDMG(downloadedDMG: URL, release: AppReleaseInfo) async throws -> AppUpdateInstallOutcome {
        let currentBundleURL = Bundle.main.bundleURL.standardizedFileURL
        guard canReplaceInstalledApp(bundleURL: currentBundleURL) else {
            let savedURL = try saveVerifiedDMGForManualInstall(downloadedDMG, assetName: release.dmgAssetName)
            await MainActor.run {
                _ = NSWorkspace.shared.open(savedURL)
            }
            return .openedDMG(savedURL)
        }

        let stageDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("comfycolab-stage-\(UUID().uuidString)", isDirectory: true)
        let mountDir = stageDir.appendingPathComponent("mount", isDirectory: true)
        let stagedAppURL = stageDir.appendingPathComponent("ComfyColab.app", isDirectory: true)
        var didAttachDMG = false
        var handoffToUpdaterHelper = false

        defer {
            if didAttachDMG {
                _ = try? runSyncCommand("/usr/bin/hdiutil", arguments: ["detach", mountDir.path, "-quiet"])
            }
            if !handoffToUpdaterHelper {
                try? FileManager.default.removeItem(at: stageDir)
            }
        }

        try FileManager.default.createDirectory(at: mountDir, withIntermediateDirectories: true)
        let attachResult = try runSyncCommand(
            "/usr/bin/hdiutil",
            arguments: ["attach", downloadedDMG.path, "-nobrowse", "-readonly", "-mountpoint", mountDir.path, "-quiet"]
        )
        guard attachResult.exitCode == 0 else {
            throw AppUpdateError.installFailed("hdiutil attach failed (\(attachResult.exitCode))")
        }
        didAttachDMG = true

        let mountedAppURL = mountDir.appendingPathComponent("ComfyColab.app", isDirectory: true)
        guard FileManager.default.fileExists(atPath: mountedAppURL.path) else {
            throw AppUpdateError.invalidBundle("ComfyColab.app missing in DMG")
        }

        let plistURL = mountedAppURL.appendingPathComponent("Contents/Info.plist", isDirectory: false)
        guard let plistData = try? Data(contentsOf: plistURL),
              let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any],
              let bundleID = plist["CFBundleIdentifier"] as? String,
              bundleID == expectedBundleIdentifier else {
            throw AppUpdateError.invalidBundle("Unexpected bundle identifier")
        }

        let codesignResult = try runSyncCommand(
            "/usr/bin/codesign",
            arguments: ["--verify", "--deep", "--strict", mountedAppURL.path]
        )
        guard codesignResult.exitCode == 0 else {
            throw AppUpdateError.invalidBundle("Code signature verification failed")
        }

        let dittoResult = try runSyncCommand(
            "/usr/bin/ditto",
            arguments: [mountedAppURL.path, stagedAppURL.path]
        )
        guard dittoResult.exitCode == 0 else {
            throw AppUpdateError.installFailed("ditto failed (\(dittoResult.exitCode))")
        }

        _ = try? runSyncCommand("/usr/bin/hdiutil", arguments: ["detach", mountDir.path, "-quiet"])
        didAttachDMG = false

        _ = try? runSyncCommand("/usr/bin/xattr", arguments: ["-dr", "com.apple.quarantine", stagedAppURL.path])

        let helperScript = """
        PID="$1"
        STAGED_APP="$2"
        TARGET_APP="$3"
        STAGE_DIR="$4"
        BACKUP_APP="${STAGE_DIR}/backup.app"

        i=0
        while /bin/kill -0 "$PID" 2>/dev/null && [ "$i" -lt 150 ]; do
            /bin/sleep 0.1
            i=$((i + 1))
        done

        if /bin/kill -0 "$PID" 2>/dev/null; then
            /bin/rm -rf "$STAGE_DIR" 2>/dev/null || true
            exit 1
        fi

        if [ -e "$TARGET_APP" ]; then
            /bin/mv "$TARGET_APP" "$BACKUP_APP" || { /bin/rm -rf "$STAGE_DIR" 2>/dev/null || true; exit 1; }
        fi

        if ! /bin/mv "$STAGED_APP" "$TARGET_APP"; then
            if [ -e "$BACKUP_APP" ] && [ ! -e "$TARGET_APP" ]; then
                /bin/mv "$BACKUP_APP" "$TARGET_APP" 2>/dev/null || true
            fi
            /bin/rm -rf "$STAGE_DIR" 2>/dev/null || true
            exit 1
        fi

        /usr/bin/open -n "$TARGET_APP" >/dev/null 2>&1 || true
        /bin/rm -rf "$STAGE_DIR" 2>/dev/null || true
        """

        let helperProcess = Process()
        helperProcess.executableURL = URL(fileURLWithPath: "/bin/sh")
        helperProcess.arguments = [
            "-c",
            helperScript,
            "comfycolab-updater",
            String(ProcessInfo.processInfo.processIdentifier),
            stagedAppURL.path,
            currentBundleURL.path,
            stageDir.path
        ]
        helperProcess.standardInput = FileHandle.nullDevice
        helperProcess.standardOutput = FileHandle.nullDevice
        helperProcess.standardError = FileHandle.nullDevice
        try helperProcess.run()

        handoffToUpdaterHelper = true
        return .willRelaunch
    }

    private nonisolated static func saveVerifiedDMGForManualInstall(_ sourceDMG: URL, assetName: String) throws -> URL {
        let downloadsDir = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads", isDirectory: true)
        try FileManager.default.createDirectory(at: downloadsDir, withIntermediateDirectories: true)

        let candidate = WebViewNavigationHelper.uniqueDestinationURL(in: downloadsDir, suggestedFilename: assetName)
        try FileManager.default.copyItem(at: sourceDMG, to: candidate)
        return candidate
    }

    private nonisolated static func runSyncCommand(_ executablePath: String, arguments: [String]) throws -> (exitCode: Int32, stderr: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments

        let errPipe = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errPipe
        try process.run()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(data: errData, encoding: .utf8) ?? "")
    }
}

private final class TrustedRedirectSessionDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        if let nextURL = request.url, AppUpdateService.isTrustedGitHubDownloadURL(nextURL) {
            completionHandler(request)
        } else {
            completionHandler(nil)
        }
    }
}

private final class LiveDownloadDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let destinationURL: URL
    private let onProgress: UpdateProgressHandler
    private let lock = NSLock()
    private var continuation: CheckedContinuation<URL, Error>?
    private var session: URLSession?
    private var lastReportedFraction: Double = -1

    init(
        destinationURL: URL,
        onProgress: @escaping UpdateProgressHandler,
        continuation: CheckedContinuation<URL, Error>
    ) {
        self.destinationURL = destinationURL
        self.onProgress = onProgress
        self.continuation = continuation
    }

    func attach(session: URLSession) {
        lock.withLock { self.session = session }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        if let nextURL = request.url, AppUpdateService.isTrustedGitHubDownloadURL(nextURL) {
            completionHandler(request)
        } else {
            completionHandler(nil)
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let fraction = max(0, min(1, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
        let shouldReport: Bool = lock.withLock {
            if fraction - lastReportedFraction >= 0.02 || fraction >= 1.0 {
                lastReportedFraction = fraction
                return true
            }
            return false
        }
        if shouldReport {
            onProgress(fraction)
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        if let http = downloadTask.response as? HTTPURLResponse {
            if let finalURL = http.url, !AppUpdateService.isTrustedGitHubDownloadURL(finalURL) {
                finish(with: .failure(AppUpdateError.untrustedDownloadHost))
                return
            }
            guard (200..<300).contains(http.statusCode) else {
                let err: AppUpdateError = (http.statusCode == 403 || http.statusCode == 429)
                    ? .rateLimited
                    : .network("HTTP \(http.statusCode)")
                finish(with: .failure(err))
                return
            }
        }

        do {
            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            try FileManager.default.moveItem(at: location, to: destinationURL)
            onProgress(1.0)
            finish(with: .success(destinationURL))
        } catch {
            finish(with: .failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            finish(with: .failure(AppUpdateError.network(error.localizedDescription)))
        } else {
            finish(with: .failure(AppUpdateError.invalidResponse))
        }
    }

    private func finish(with result: Result<URL, Error>) {
        let (cont, activeSession) = lock.withLock { () -> (CheckedContinuation<URL, Error>?, URLSession?) in
            let c = self.continuation
            self.continuation = nil
            let s = self.session
            self.session = nil
            return (c, s)
        }
        activeSession?.finishTasksAndInvalidate()
        cont?.resume(with: result)
    }
}
