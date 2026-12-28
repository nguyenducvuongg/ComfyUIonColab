import CryptoKit
import Foundation
import XCTest
@testable import ComfyColabCore

final class AppUpdateServiceTests: XCTestCase {
    func testSemanticVersionParsingAndComparison() {
        let v1 = SemanticVersion(string: "v2.2.0")
        let v2 = SemanticVersion(string: "2.10.0")
        let v2Patch = SemanticVersion(string: "V2.10.1+build42")
        let v2Beta = SemanticVersion(string: "2.10.0-beta.1")
        let v2Beta2 = SemanticVersion(string: "2.10.0-beta.2")
        let twoPart = SemanticVersion(string: "2.2")

        XCTAssertNotNil(v1)
        XCTAssertNotNil(v2)
        XCTAssertNotNil(v2Patch)
        XCTAssertNotNil(v2Beta)
        XCTAssertNotNil(v2Beta2)
        XCTAssertEqual(twoPart, v1)

        if let v1, let v2, let v2Patch, let v2Beta, let v2Beta2 {
            XCTAssertTrue(v1 < v2)
            XCTAssertTrue(v2 < v2Patch)
            XCTAssertTrue(v2Beta < v2)
            XCTAssertTrue(v2Beta < v2Beta2)
            XCTAssertEqual(v1.description, "2.2.0")
            XCTAssertEqual(v2Beta.description, "2.10.0-beta.1")
        }

        XCTAssertNil(SemanticVersion(string: ""))
        XCTAssertNil(SemanticVersion(string: "2"))
        XCTAssertNil(SemanticVersion(string: "2.0.0.1"))
        XCTAssertNil(SemanticVersion(string: "2.0a"))
        XCTAssertNil(SemanticVersion(string: "3.0.1ab"))
        XCTAssertNil(SemanticVersion(string: "3.0.1A"))
        XCTAssertNil(SemanticVersion(string: "3.0.a"))
        XCTAssertNil(SemanticVersion(string: "2.0.0-"))

        let v301Pre = SemanticVersion(string: "3.0.1-beta.1")
        let v301 = SemanticVersion(string: "3.0.1")
        let v301aPre = SemanticVersion(string: "3.0.1a-beta.1")
        let v301a = SemanticVersion(string: "v3.0.1a")
        let v301aPlain = SemanticVersion(string: "3.0.1a")
        let v301b = SemanticVersion(string: "3.0.1b")
        let v302 = SemanticVersion(string: "3.0.2")

        XCTAssertEqual(v301a, v301aPlain)
        XCTAssertEqual(v301a?.patchLetter, "a")
        XCTAssertEqual(v301a?.description, "3.0.1a")
        XCTAssertEqual(v301aPre?.description, "3.0.1a-beta.1")
        if let v301Pre, let v301, let v301aPre, let v301a, let v301b, let v302 {
            XCTAssertTrue(v301Pre < v301)
            XCTAssertTrue(v301 < v301aPre)
            XCTAssertTrue(v301aPre < v301a)
            XCTAssertTrue(v301a < v301b)
            XCTAssertTrue(v301b < v302)
        } else {
            XCTFail("Expected patch-letter semantic versions to parse")
        }
    }

    func testTrustedGitHubDownloadURLAndParseLatestRelease() throws {
        XCTAssertTrue(AppUpdateService.isTrustedGitHubDownloadURL(URL(string: "https://github.com/nguyenducvuongg/ComfyUIonColab/releases")!))
        XCTAssertTrue(AppUpdateService.isTrustedGitHubDownloadURL(URL(string: "https://objects.githubusercontent.com/file.dmg")!))
        XCTAssertTrue(AppUpdateService.isTrustedGitHubDownloadURL(URL(string: "https://release-assets.githubusercontent.com/file.dmg")!))
        XCTAssertFalse(AppUpdateService.isTrustedGitHubDownloadURL(URL(string: "http://github.com/file.dmg")!))
        XCTAssertFalse(AppUpdateService.isTrustedGitHubDownloadURL(URL(string: "https://evilgithub.com/file.dmg")!))

        let validJSON = Data(#"""
        {
          "tag_name": "v2.3.0",
          "name": "ComfyColab v2.3.0",
          "body": "### Highlights\n- New UI",
          "html_url": "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/tag/v2.3.0",
          "draft": false,
          "prerelease": false,
          "published_at": "2026-12-08T10:00:00Z",
          "assets": [
            {
              "name": "SHA256SUMS.txt",
              "size": 95,
              "browser_download_url": "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/download/v2.3.0/SHA256SUMS.txt"
            },
            {
              "name": "ComfyColab-2.3.0-macOS.dmg",
              "size": 3145728,
              "browser_download_url": "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/download/v2.3.0/ComfyColab-2.3.0-macOS.dmg"
            }
          ]
        }
        """#.utf8)

        let parsed = try AppUpdateService.parseLatestRelease(from: validJSON)
        XCTAssertEqual(parsed.tagName, "v2.3.0")
        XCTAssertEqual(parsed.version, SemanticVersion(major: 2, minor: 3, patch: 0))
        XCTAssertEqual(parsed.dmgAssetName, "ComfyColab-2.3.0-macOS.dmg")
        XCTAssertEqual(parsed.dmgSizeBytes, 3_145_728)
        XCTAssertNotNil(parsed.checksumAssetURL)
        XCTAssertNotNil(parsed.publishedAt)

        let patchLetterJSON = Data(#"""
        {
          "tag_name": "v3.0.1a",
          "name": "ComfyColab v3.0.1a",
          "body": "### Highlights\n- New C3 app icon",
          "html_url": "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/tag/v3.0.1a",
          "draft": false,
          "prerelease": false,
          "assets": [
            {
              "name": "ComfyColab-3.0.1a-macOS.dmg",
              "size": 4362076,
              "browser_download_url": "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/download/v3.0.1a/ComfyColab-3.0.1a-macOS.dmg"
            }
          ]
        }
        """#.utf8)
        let parsedPatchLetter = try AppUpdateService.parseLatestRelease(from: patchLetterJSON)
        XCTAssertEqual(parsedPatchLetter.tagName, "v3.0.1a")
        XCTAssertEqual(parsedPatchLetter.version, SemanticVersion(major: 3, minor: 0, patch: 1, patchLetter: "a"))
        XCTAssertEqual(parsedPatchLetter.dmgAssetName, "ComfyColab-3.0.1a-macOS.dmg")

        let draftJSON = Data(#"{"tag_name":"v2.4.0","html_url":"https://github.com/a/b","draft":true,"prerelease":false,"assets":[{"name":"ComfyColab.dmg","size":1,"browser_download_url":"https://github.com/a/b.dmg"}]}"#.utf8)
        XCTAssertThrowsError(try AppUpdateService.parseLatestRelease(from: draftJSON)) { error in
            XCTAssertEqual(error as? AppUpdateError, .noPublishedRelease)
        }

        let noDMGJSON = Data(#"{"tag_name":"v2.4.0","html_url":"https://github.com/a/b","draft":false,"prerelease":false,"assets":[{"name":"notes.txt","size":1,"browser_download_url":"https://github.com/a/notes.txt"}]}"#.utf8)
        XCTAssertThrowsError(try AppUpdateService.parseLatestRelease(from: noDMGJSON)) { error in
            XCTAssertEqual(error as? AppUpdateError, .noCompatibleAsset)
        }

        let untrustedAssetJSON = Data(#"{"tag_name":"v2.4.0","html_url":"https://github.com/a/b","draft":false,"prerelease":false,"assets":[{"name":"ComfyColab.dmg","size":1,"browser_download_url":"https://evil.example.com/ComfyColab.dmg"}]}"#.utf8)
        XCTAssertThrowsError(try AppUpdateService.parseLatestRelease(from: untrustedAssetJSON)) { error in
            XCTAssertEqual(error as? AppUpdateError, .untrustedDownloadHost)
        }
    }

    func testSHA256ParsingHashingAndMismatchProtection() async throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("comfycolab-sha-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let fileURL = tmpDir.appendingPathComponent("ComfyColab-2.3.0-macOS.dmg")
        let payload = Data("fake-dmg-binary-payload-123".utf8)
        try payload.write(to: fileURL)

        let expectedDigest = SHA256.hash(data: payload).map { String(format: "%02x", $0) }.joined()
        let actualDigest = try AppUpdateService.sha256Hex(ofFileAt: fileURL)
        XCTAssertEqual(actualDigest, expectedDigest)

        let sumsText = """
        0000000000000000000000000000000000000000000000000000000000000000  other.zip
        \(expectedDigest.uppercased())  build/ComfyColab-2.3.0-macOS.dmg
        """
        XCTAssertEqual(
            AppUpdateService.parseSHA256(forAssetName: "ComfyColab-2.3.0-macOS.dmg", from: sumsText),
            expectedDigest
        )

        let mismatchedSums = "1111111111111111111111111111111111111111111111111111111111111111  ComfyColab-2.3.0-macOS.dmg\n"
        let release = AppReleaseInfo(
            tagName: "v2.3.0",
            version: SemanticVersion(major: 2, minor: 3, patch: 0),
            title: "v2.3.0",
            releaseNotes: "",
            htmlURL: URL(string: "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/tag/v2.3.0")!,
            dmgAssetName: "ComfyColab-2.3.0-macOS.dmg",
            dmgDownloadURL: URL(string: "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/download/v2.3.0/ComfyColab-2.3.0-macOS.dmg")!,
            dmgSizeBytes: Int64(payload.count),
            checksumAssetURL: URL(string: "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/download/v2.3.0/SHA256SUMS.txt")!
        )

        let installCalled = ManagedFlag()
        let badService = await MainActor.run {
            AppUpdateService(
                currentVersionProvider: { "2.2.0" },
                dataFetcher: { _ in (Data(mismatchedSums.utf8), 200) },
                fileDownloader: { _, dest, onProgress in
                    try payload.write(to: dest)
                    onProgress(1.0)
                    return dest
                },
                installer: { _, _ in
                    installCalled.setTrue()
                    return .willRelaunch
                }
            )
        }

        let terminateCalled = ManagedFlag()
        await badService.downloadAndInstall(release, language: .en) {
            terminateCalled.setTrue()
        }

        let badState = await MainActor.run { badService.state }
        XCTAssertEqual(badState, .failed(AppUpdateError.checksumMismatch.localizedMessage(language: .en)))
        XCTAssertFalse(installCalled.value)
        XCTAssertFalse(terminateCalled.value)

        let goodService = await MainActor.run {
            AppUpdateService(
                currentVersionProvider: { "2.2.0" },
                dataFetcher: { _ in (Data(sumsText.utf8), 200) },
                fileDownloader: { _, dest, onProgress in
                    try payload.write(to: dest)
                    onProgress(1.0)
                    return dest
                },
                installer: { _, _ in
                    installCalled.setTrue()
                    return .willRelaunch
                }
            )
        }

        await goodService.downloadAndInstall(release, language: .en) {
            terminateCalled.setTrue()
        }
        XCTAssertTrue(installCalled.value)
        XCTAssertTrue(terminateCalled.value)
    }

    func testCheckForUpdatesStateTransitionsAndRateLimitBehavior() async {
        let newerJSON = Data(#"""
        {
          "tag_name": "v2.5.0",
          "name": "v2.5.0",
          "body": "Release notes",
          "html_url": "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/tag/v2.5.0",
          "draft": false,
          "prerelease": false,
          "assets": [
            {
              "name": "ComfyColab-2.5.0-macOS.dmg",
              "size": 1234,
              "browser_download_url": "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/download/v2.5.0/ComfyColab-2.5.0-macOS.dmg"
            }
          ]
        }
        """#.utf8)

        let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

        let availableService = await MainActor.run {
            AppUpdateService(
                currentVersionProvider: { "2.2.0" },
                dataFetcher: { _ in (newerJSON, 200) },
                dateProvider: { fixedDate }
            )
        }
        await availableService.checkForUpdates(userInitiated: false, language: .en)
        let availableState = await MainActor.run { availableService.state }
        if case .available(let release) = availableState {
            XCTAssertEqual(release.version, SemanticVersion(major: 2, minor: 5, patch: 0))
        } else {
            XCTFail("Expected available release, got \(availableState)")
        }

        let upToDateService = await MainActor.run {
            AppUpdateService(
                currentVersionProvider: { "2.5.0" },
                dataFetcher: { _ in (newerJSON, 200) },
                dateProvider: { fixedDate }
            )
        }
        await upToDateService.checkForUpdates(userInitiated: true, language: .en)
        let upToDateState = await MainActor.run { upToDateService.state }
        XCTAssertEqual(upToDateState, .upToDate(currentVersion: "2.5.0", checkedAt: fixedDate))

        let rateLimitedService = await MainActor.run {
            AppUpdateService(
                currentVersionProvider: { "2.2.0" },
                dataFetcher: { _ in (Data(), 403) }
            )
        }
        await rateLimitedService.checkForUpdates(userInitiated: false, language: .en)
        let bgRateState = await MainActor.run { rateLimitedService.state }
        XCTAssertEqual(bgRateState, .idle)

        await rateLimitedService.checkForUpdates(userInitiated: true, language: .en)
        let userRateState = await MainActor.run { rateLimitedService.state }
        XCTAssertEqual(userRateState, .failed(AppUpdateError.rateLimited.localizedMessage(language: .en)))

        let notFoundService = await MainActor.run {
            AppUpdateService(
                currentVersionProvider: { "2.2.0" },
                dataFetcher: { _ in (Data(), 404) },
                dateProvider: { fixedDate }
            )
        }
        await notFoundService.checkForUpdates(userInitiated: true, language: .vi)
        let notFoundState = await MainActor.run { notFoundService.state }
        XCTAssertEqual(notFoundState, .upToDate(currentVersion: "2.2.0", checkedAt: fixedDate))
    }

    func testDownloadAndInstallFailsClosedWhenChecksumAssetMissing() async {
        let payload = Data("fake-dmg".utf8)
        let release = AppReleaseInfo(
            tagName: "v2.4.0",
            version: SemanticVersion(major: 2, minor: 4, patch: 0),
            title: "v2.4.0",
            releaseNotes: "",
            htmlURL: URL(string: "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/tag/v2.4.0")!,
            dmgAssetName: "ComfyColab-2.4.0-macOS.dmg",
            dmgDownloadURL: URL(string: "https://github.com/nguyenducvuongg/ComfyUIonColab/releases/download/v2.4.0/ComfyColab-2.4.0-macOS.dmg")!,
            dmgSizeBytes: Int64(payload.count),
            checksumAssetURL: nil
        )

        let installCalled = ManagedFlag()
        let service = await MainActor.run {
            AppUpdateService(
                currentVersionProvider: { "2.2.0" },
                dataFetcher: { _ in (Data(), 200) },
                fileDownloader: { _, dest, onProgress in
                    try payload.write(to: dest)
                    onProgress(1.0)
                    return dest
                },
                installer: { _, _ in
                    installCalled.setTrue()
                    return .willRelaunch
                }
            )
        }

        await service.downloadAndInstall(release, language: .en) {}
        XCTAssertFalse(installCalled.value)
        let state = await MainActor.run { service.state }
        XCTAssertEqual(state, .failed(AppUpdateError.checksumMismatch.localizedMessage(language: .en)))
    }

    func testSlowBackgroundCheckDoesNotClobberUserUpToDateState() async throws {
        let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)
        let requestCounter = ManagedCounter()

        let service = await MainActor.run {
            AppUpdateService(
                currentVersionProvider: { "2.2.0" },
                dataFetcher: { _ in
                    let callNumber = requestCounter.next()
                    if callNumber == 1 {
                        try await Task.sleep(nanoseconds: 200_000_000)
                    }
                    return (Data(), 404)
                },
                dateProvider: { fixedDate }
            )
        }

        let backgroundTask = Task {
            await service.checkForUpdates(userInitiated: false, language: .vi)
        }
        try await Task.sleep(nanoseconds: 40_000_000)
        await service.checkForUpdates(userInitiated: true, language: .vi)

        let afterManual = await MainActor.run { service.state }
        XCTAssertEqual(afterManual, .upToDate(currentVersion: "2.2.0", checkedAt: fixedDate))

        await backgroundTask.value
        let afterSlowBackground = await MainActor.run { service.state }
        XCTAssertEqual(afterSlowBackground, .upToDate(currentVersion: "2.2.0", checkedAt: fixedDate))

        await service.checkForUpdates(userInitiated: false, language: .vi)
        let afterSecondBackground = await MainActor.run { service.state }
        XCTAssertEqual(afterSecondBackground, .upToDate(currentVersion: "2.2.0", checkedAt: fixedDate))
    }

    func testCanReplaceInstalledAppAndAppSettingsAutoCheckDefault() throws {
        XCTAssertFalse(AppUpdateService.canReplaceInstalledApp(
            bundleURL: URL(fileURLWithPath: "/Volumes/ComfyColab/ComfyColab.app"),
            isWritable: { _ in true }
        ))
        XCTAssertFalse(AppUpdateService.canReplaceInstalledApp(
            bundleURL: URL(fileURLWithPath: "/Applications/ComfyColab"),
            isWritable: { _ in true }
        ))
        XCTAssertFalse(AppUpdateService.canReplaceInstalledApp(
            bundleURL: URL(fileURLWithPath: "/Applications/ComfyColab.app"),
            isWritable: { _ in false }
        ))
        XCTAssertTrue(AppUpdateService.canReplaceInstalledApp(
            bundleURL: URL(fileURLWithPath: "/Applications/ComfyColab.app"),
            isWritable: { _ in true }
        ))

        XCTAssertTrue(AppSettings.default.autoCheckForUpdates)
        let legacyJSON = Data(#"{"sessionName":"comfy-app","driveDataPath":"/content/drive/MyDrive/ComfyUI_Data","preferredLocalPort":8188,"idleStopMinutes":20,"updateNodes":true,"installVideoNodes":true,"useDriveBackup":true,"enableOutputToInputSync":true,"openMode":"externalBrowser","language":"vi"}"#.utf8)
        let decodedLegacy = try JSONDecoder().decode(AppSettings.self, from: legacyJSON)
        XCTAssertTrue(decodedLegacy.autoCheckForUpdates)
    }
}

private final class ManagedFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var flag = false

    var value: Bool {
        lock.withLock { flag }
    }

    func setTrue() {
        lock.withLock { flag = true }
    }
}

private final class ManagedCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    func next() -> Int {
        lock.withLock {
            count += 1
            return count
        }
    }
}
