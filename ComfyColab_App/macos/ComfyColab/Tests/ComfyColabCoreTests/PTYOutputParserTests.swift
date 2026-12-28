import Foundation
import XCTest
@testable import ComfyColabCore

private final class LockedCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var chunks: [String] = []
    private var waiters: [(substring: String, continuation: CheckedContinuation<Void, Never>)] = []

    func append(_ chunk: String) {
        lock.lock()
        chunks.append(chunk)
        let combined = chunks.joined()
        var remaining: [(substring: String, continuation: CheckedContinuation<Void, Never>)] = []
        var ready: [CheckedContinuation<Void, Never>] = []
        for waiter in waiters {
            if combined.contains(waiter.substring) {
                ready.append(waiter.continuation)
            } else {
                remaining.append(waiter)
            }
        }
        waiters = remaining
        lock.unlock()

        for cont in ready {
            cont.resume()
        }
    }

    var text: String {
        lock.lock()
        defer { lock.unlock() }
        return chunks.joined()
    }

    func waitForSubstring(_ substring: String, timeoutSeconds: TimeInterval = 5.0) async -> Bool {
        let alreadyPresent: Bool = {
            lock.lock()
            defer { lock.unlock() }
            return chunks.joined().contains(substring)
        }()
        if alreadyPresent {
            return true
        }

        return await withTaskGroup(of: Bool.self) { group in
            group.addTask {
                await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                    self.lock.lock()
                    if self.chunks.joined().contains(substring) {
                        self.lock.unlock()
                        continuation.resume()
                    } else {
                        self.waiters.append((substring, continuation))
                        self.lock.unlock()
                    }
                }
                return true
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(timeoutSeconds * 1_000_000_000))
                return false
            }
            let first = await group.next() ?? false
            group.cancelAll()
            if !first {
                self.cancelWaiter(for: substring)
            }
            return first
        }
    }

    private func cancelWaiter(for substring: String) {
        lock.lock()
        var cancelled: [CheckedContinuation<Void, Never>] = []
        waiters.removeAll { entry in
            if entry.substring == substring {
                cancelled.append(entry.continuation)
                return true
            }
            return false
        }
        lock.unlock()

        for cont in cancelled {
            cont.resume()
        }
    }
}

final class PTYOutputParserTests: XCTestCase {
    func testColabRemoteOAuthVsDriveMountEnterAndTimeout() {
        var parser = PTYOutputParser()
        let signals = parser.feed(
            "To authorize colab-cli, visit this URL in any browser:\n\n  https://accounts.google.com/o/oauth2/auth?client_id=764&token_usage=remote\n\nAfter approving, Google will display an authorization code.\nEnter the authorization code: ",
            phase: .provisioning
        )
        XCTAssertTrue(signals.contains {
            if case .colabAuthRequired(let u) = $0 {
                return u.absoluteString.contains("token_usage=remote")
            }
            return false
        })

        var driveParser = PTYOutputParser()
        let driveSignals = driveParser.feed(
            "[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\n\nhttps://accounts.google.com/o/oauth2/v2/auth?scope=drive\n\n[colab] Opened the authorization page in your default browser.\nPress Enter after you have granted access... ",
            phase: .driveMount
        )
        XCTAssertTrue(driveSignals.contains {
            if case .driveAuthRequired(_, .pressEnter) = $0 {
                return true
            }
            return false
        })

        let errSignals = driveParser.feed("ValueError: mount failed", phase: .driveMount)
        XCTAssertTrue(errSignals.contains(.errorDetected(.driveMountTimeout)))
    }

    func testColabRemoteOAuthSplitURLAcrossChunksEmitsCompleteURLOnce() throws {
        let fullURLString = "https://accounts.google.com/o/oauth2/auth?response_type=code&client_id=764086051850-6qr9p6gndo6g6k4m1234567890abcdef.apps.googleusercontent.com&redirect_uri=urn%3Aietf%3Awg%3Aoauth%3A2.0%3Aoob&scope=https%3A%2F%2Fwww.googleapis.com%2Fauth%2Fcolaboratory+https%3A%2F%2Fwww.googleapis.com%2Fauth%2Fuserinfo.email&state=AbCdEfGhIjKlMnOpQrStUvWxYz0123456789&code_challenge=0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ&code_challenge_method=S256&access_type=offline&token_usage=remote"
        XCTAssertGreaterThan(fullURLString.count, 440)
        let expectedURL = try XCTUnwrap(URL(string: fullURLString))

        let firstCut = fullURLString.index(fullURLString.startIndex, offsetBy: 135)
        let secondCut = fullURLString.index(firstCut, offsetBy: 185)
        let part1 = String(fullURLString[..<firstCut])
        let part2 = String(fullURLString[firstCut..<secondCut])
        let part3 = String(fullURLString[secondCut...])

        // 1. Mid-URL split terminated by newline emits the full URL once.
        var newlineParser = PTYOutputParser()
        XCTAssertEqual(
            newlineParser.feed("To authorize colab-cli, visit this URL in any browser:\n\n  " + part1, phase: .provisioning),
            []
        )
        XCTAssertEqual(newlineParser.feed(part2, phase: .provisioning), [])
        XCTAssertEqual(newlineParser.feed(part3 + "\n", phase: .provisioning), [.colabAuthRequired(expectedURL)])
        XCTAssertEqual(
            newlineParser.feed("\nAfter approving, Google will display an authorization code.\nEnter the authorization code: ", phase: .provisioning),
            []
        )

        // 2. Mid-URL split terminated by trailing whitespace before newline emits the full URL once.
        var whitespaceParser = PTYOutputParser()
        XCTAssertEqual(
            whitespaceParser.feed("To authorize colab-cli, visit this URL in any browser:\n\n  " + part1, phase: .provisioning),
            []
        )
        XCTAssertEqual(whitespaceParser.feed(part2, phase: .provisioning), [])
        XCTAssertEqual(whitespaceParser.feed(part3 + " ", phase: .provisioning), [.colabAuthRequired(expectedURL)])
        XCTAssertEqual(
            whitespaceParser.feed("\n\nAfter approving, Google will display an authorization code.\nEnter the authorization code: ", phase: .provisioning),
            []
        )

        // 3. OAuth URL without header or token_usage=remote during bootstrapping waits for explicit prompt before emitting.
        let bareOAuthURLString = "https://accounts.google.com/o/oauth2/auth?response_type=code&client_id=764086051850-6qr9p6gndo6g6k4m1234567890abcdef.apps.googleusercontent.com&redirect_uri=urn%3Aietf%3Awg%3Aoauth%3A2.0%3Aoob"
        let bareExpectedURL = try XCTUnwrap(URL(string: bareOAuthURLString))
        let bareSplit = bareOAuthURLString.index(bareOAuthURLString.startIndex, offsetBy: 90)
        var promptParser = PTYOutputParser()
        XCTAssertEqual(promptParser.feed("  " + String(bareOAuthURLString[..<bareSplit]), phase: .bootstrapping), [])
        XCTAssertEqual(promptParser.feed(String(bareOAuthURLString[bareSplit...]) + "\n", phase: .bootstrapping), [])
        XCTAssertEqual(
            promptParser.feed("\nAfter approving, Google will display an authorization code.\n", phase: .bootstrapping),
            [.colabAuthRequired(bareExpectedURL)]
        )
        XCTAssertEqual(promptParser.feed("Enter the authorization code: ", phase: .bootstrapping), [])
    }

    func testDoesNotDuplicateBrowserOpenWhenCLIAutoOpens() {
        let driveOutput = "[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\nhttps://accounts.google.com/o/oauth2/auth?x=1\n[colab] Opened the authorization page in your default browser.\nPress Enter after you have granted access... "
        var parser = PTYOutputParser()
        let signals = parser.feed(driveOutput, phase: .driveMount)
        XCTAssertEqual(signals.count, 1)
        XCTAssertFalse(PTYOutputParser.shouldAutoOpenBrowser(for: .driveMount, output: driveOutput))

        let colabOutput = "To authorize colab-cli, visit this URL in any browser:\n  https://accounts.google.com/o/oauth2/auth?token_usage=remote"
        XCTAssertTrue(PTYOutputParser.shouldAutoOpenBrowser(for: .provisioning, output: colabOutput))
    }

    func testShouldAutoOpenBrowserFallbackWhenDriveMountDidNotOpenBrowser() {
        let driveWithoutOpen = "[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\nhttps://accounts.google.com/o/oauth2/v2/auth?scope=drive\nPress Enter after you have granted access... "
        XCTAssertTrue(PTYOutputParser.shouldAutoOpenBrowser(for: .driveMount, output: driveWithoutOpen))
        XCTAssertFalse(PTYOutputParser.shouldAutoOpenBrowser(for: .provisioning, output: "Allocating runtime..."))
    }

    func testDriveAuthCredentialsPropagatedMismatchAndPasteCodeFallback() {
        var successParser = PTYOutputParser()
        let promptSignals = successParser.feed(
            "[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\nhttps://accounts.google.com/o/oauth2/v2/auth?scope=drive\n",
            phase: .driveMount
        )
        XCTAssertTrue(promptSignals.isEmpty)

        let enterSignals = successParser.feed("Press Enter after you have granted access... ", phase: .driveMount)
        XCTAssertEqual(
            enterSignals,
            [.driveAuthRequired(URL(string: "https://accounts.google.com/o/oauth2/v2/auth?scope=drive")!, .pressEnter)]
        )

        let propagated = successParser.feed("\n[colab] Credentials propagated. Resuming mount...\n", phase: .driveMount)
        XCTAssertEqual(propagated, [.driveAuthPropagated])

        var pasteParser = PTYOutputParser()
        let pasteSignals = pasteParser.feed(
            "[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\nhttps://accounts.google.com/o/oauth2/v2/auth?scope=drive\nEnter authorization code: ",
            phase: .driveMount
        )
        XCTAssertEqual(
            pasteSignals,
            [.driveAuthRequired(URL(string: "https://accounts.google.com/o/oauth2/v2/auth?scope=drive")!, .pasteCode)]
        )

        let mismatchSignals = pasteParser.feed("\n[colab] Drive credentials could not be propagated\n", phase: .driveMount)
        XCTAssertEqual(
            mismatchSignals,
            [.errorDetected(.colabAuthFailed(detail: "[colab] Drive credentials could not be propagated"))]
        )

        var timeoutParser = PTYOutputParser()
        let timeoutSignals = timeoutParser.feed("Drive mount timed out after 120s\n", phase: .driveMount)
        XCTAssertEqual(timeoutSignals, [.errorDetected(.driveMountTimeout)])
    }

    func testErrorClassificationForHTTP429_403_502_503_504AndAllocationRefused() {
        var parser429a = PTYOutputParser()
        XCTAssertEqual(
            parser429a.feed("SSH session limit reached (HTTP 429): max sessions active\n", phase: .bootstrapping),
            [.errorDetected(.sshConcurrencyLimit429)]
        )

        var parser429b = PTYOutputParser()
        XCTAssertEqual(
            parser429b.feed("[colab] Already-active SSH session (HTTP 429): pass --force\n", phase: .bootstrapping),
            [.errorDetected(.sshConcurrencyLimit429)]
        )

        var parser403 = PTYOutputParser()
        XCTAssertEqual(
            parser403.feed("Backend rejected accelerator A100 for free tier\n", phase: .provisioning),
            [.errorDetected(.freeTierRestricted(detail: "Backend rejected accelerator A100 for free tier"))]
        )

        var parserForbidden = PTYOutputParser()
        XCTAssertEqual(
            parserForbidden.feed("Forbidden (HTTP 403): quota or entitlement missing\n", phase: .provisioning),
            [.errorDetected(.freeTierRestricted(detail: "Forbidden (HTTP 403): quota or entitlement missing"))]
        )

        var parser503 = PTYOutputParser(gpuType: .a100)
        XCTAssertEqual(
            parser503.feed("Allocation refused (precondition failed)\n", phase: .provisioning),
            [.errorDetected(.gpuUnavailable(gpu: .a100, detail: "Allocation refused (precondition failed)"))]
        )

        for code in ["502", "503", "504"] {
            var httpParser = PTYOutputParser(gpuType: .l4)
            let line = "Backend returned HTTP \(code) while creating runtime"
            XCTAssertEqual(
                httpParser.feed(line + "\n", phase: .provisioning),
                [.errorDetected(.gpuUnavailable(gpu: .l4, detail: line))]
            )
        }

        var provTimeoutParser = PTYOutputParser(gpuType: .h100)
        XCTAssertEqual(
            provTimeoutParser.feed("Request timed out while waiting for assignment\n", phase: .provisioning),
            [.errorDetected(.gpuUnavailable(gpu: .h100, detail: "Request timed out while waiting for assignment"))]
        )

        // Normal bootstrap logs mentioning "timed out" during node fetch should not misclassify as provisioning/drive timeout.
        var bootstrapParser = PTYOutputParser()
        XCTAssertEqual(
            bootstrapParser.feed("pip retry: connection timed out, retrying...\n", phase: .bootstrapping),
            []
        )
    }

    func testTransientHTTP502_503_504DuringBootstrappingDoesNotTriggerError() {
        var bootstrapParser = PTYOutputParser(gpuType: .a100)
        let transientLines = [
            "WARNING: Retrying (Retry(total=4, connect=None, read=None, redirect=None, status=None)) after connection broken by 'HTTPError': /simple/torch/ HTTP 503 Service Unavailable\n",
            "curl: (22) The requested URL returned error: HTTP 502 Bad Gateway\n",
            "uv: error: Request failed with HTTP 504 Gateway Timeout, retrying in 2s...\n",
            "git: fatal: unable to access 'https://github.com/comfyanonymous/ComfyUI.git/': The requested URL returned error: HTTP 503\n"
        ]
        for line in transientLines {
            XCTAssertEqual(
                bootstrapParser.feed(line, phase: .bootstrapping),
                [],
                "Transient bootstrap retry log must not trigger errorDetected: \(line)"
            )
        }

        var driveMountParser = PTYOutputParser(gpuType: .t4)
        XCTAssertEqual(
            driveMountParser.feed("curl retry after HTTP 503 Service Unavailable\n", phase: .driveMount),
            []
        )

        // Explicit Colab backend/gateway errors remain recognized even outside .provisioning.
        var explicitColabParser = PTYOutputParser(gpuType: .a100)
        XCTAssertEqual(
            explicitColabParser.feed("[colab] Bad gateway (HTTP 502)\n", phase: .bootstrapping),
            [.errorDetected(.gpuUnavailable(gpu: .a100, detail: "[colab] Bad gateway (HTTP 502)"))]
        )
        XCTAssertEqual(
            explicitColabParser.feed("Backend returned HTTP 503\n", phase: .bootstrapping),
            [.errorDetected(.gpuUnavailable(gpu: .a100, detail: "Backend returned HTTP 503"))]
        )
        XCTAssertEqual(
            explicitColabParser.feed("Allocation refused (precondition failed)\n", phase: .bootstrapping),
            [.errorDetected(.gpuUnavailable(gpu: .a100, detail: "Allocation refused (precondition failed)"))]
        )

        // Generic HTTP 502/503/504 continues to trigger gpuUnavailable during .provisioning.
        for code in ["502", "503", "504"] {
            var provParser = PTYOutputParser(gpuType: .l4)
            let line = "Unexpected proxy error HTTP \(code) while creating runtime"
            XCTAssertEqual(
                provParser.feed(line + "\n", phase: .provisioning),
                [.errorDetected(.gpuUnavailable(gpu: .l4, detail: line))]
            )
        }
    }

    func testBootstrapStageMarkersAndSplitChunkStreaming() {
        var parser = PTYOutputParser()

        let chunk1 = "[COMFYCOLAB_STAGE:REPO_SYNC]\n[COMFYCOLAB_STAGE:DRIVE_"
        let signals1 = parser.feed(chunk1, phase: .bootstrapping)
        XCTAssertEqual(signals1, [.bootstrapStage(.REPO_SYNC)])

        let chunk2 = "CHECK]\n[COMFYCOLAB_STAGE:COMFY_CORE]\n[COMFYCOLAB_STAGE:SYMLINKS]\n"
        let signals2 = parser.feed(chunk2, phase: .bootstrapping)
        XCTAssertEqual(
            signals2,
            [
                .bootstrapStage(.DRIVE_CHECK),
                .bootstrapStage(.COMFY_CORE),
                .bootstrapStage(.SYMLINKS)
            ]
        )

        let chunk3 = "[COMFYCOLAB_STAGE:PATCHES][COMFYCOLAB_STAGE:CUSTOM_NODES]\n[COMFYCOLAB_STAGE:LAUNCHING]\n[COMFYCOLAB_STAGE:REATTACHED]\n[COMFYCOLAB_STAGE:READY]"
        let signals3 = parser.feed(chunk3, phase: .bootstrapping)
        XCTAssertEqual(
            signals3,
            [
                .bootstrapStage(.PATCHES),
                .bootstrapStage(.CUSTOM_NODES),
                .bootstrapStage(.LAUNCHING),
                .bootstrapStage(.READY)
            ]
        )

        // Trailing newline arriving later must not duplicate READY emitted before newline.
        let signals4 = parser.feed("\n", phase: .bootstrapping)
        XCTAssertEqual(signals4, [])
    }

    func testTailscaleURLMarkerParsingAndHostValidation() {
        var parser = PTYOutputParser()
        let signals1 = parser.feed("[COMFYCOLAB_TAILSCALE_URL:https://colab-comfy.tail12", phase: .bootstrapping)
        XCTAssertEqual(signals1, [])

        let signals2 = parser.feed("3.ts.net]\n[COMFYCOLAB_TAILSCALE_URL:https://evil.example.com]\n", phase: .bootstrapping)
        XCTAssertEqual(
            signals2,
            [.tailscaleURLDetected(URL(string: "https://colab-comfy.tail123.ts.net")!)]
        )
    }

    func testANSIAndOSCStrippingAcrossChunks() {
        let raw = "\u{1B}]0;colab-cli\u{07}\u{1B}[1;32m[COMFYCOLAB_STAGE:LAUNCHING]\u{1B}[0m\r\n\u{1B}]8;;https://example.com\u{07}link\u{1B}]8;;\u{1B}\\\r\n"
        let cleaned = PTYOutputParser.stripANSI(raw)
        XCTAssertEqual(cleaned, "[COMFYCOLAB_STAGE:LAUNCHING]\nlink\n")

        var parser = PTYOutputParser()
        let first = parser.feed("\u{1B}[3", phase: .bootstrapping)
        XCTAssertEqual(first, [])

        let second = parser.feed("1mAlready-active SSH session (HTTP 429)\u{1B}[0m\r\n", phase: .bootstrapping)
        XCTAssertEqual(second, [.errorDetected(.sshConcurrencyLimit429)])
    }

    func testColabSessionsLineParsing() {
        let output = """
        \u{1B}[36m[comfy-app]\u{1B}[0m https://colab-1.example | Hardware: T4 | Shape: standard | Variant: GPU
        [custom-a100] https://colab-2.example | Hardware: A100 | Shape: highmem | Variant: GPU | Status: active
        [cpu-box] https://colab-3.example | Hardware: None | Shape: standard | Variant: CPU
        [colab] No active sessions found on server.
        """

        let parsed = PTYOutputParser.parseSessionsList(output)
        XCTAssertEqual(
            parsed,
            [
                ColabSessionRecord(id: "comfy-app", endpoint: "https://colab-1.example", gpu: "T4", status: "running", source: .cli),
                ColabSessionRecord(id: "custom-a100", endpoint: "https://colab-2.example", gpu: "A100", status: "active", source: .cli),
                ColabSessionRecord(id: "cpu-box", endpoint: "https://colab-3.example", gpu: nil, status: "running", source: .cli)
            ]
        )

        XCTAssertEqual(
            PTYOutputParser.parseSessionsList("[colab] No active sessions found on server.\n"),
            []
        )
    }

    func testPTYProcessRunnerSmokeSendInputReceiveOutputAndCleanExit() async throws {
        let runner = PTYProcessRunner()
        let collector = LockedCollector()

        let handle = try runner.spawn(
            executableURL: URL(fileURLWithPath: "/bin/sh"),
            arguments: ["-c", "printf 'PTY_READY\\n'; IFS= read -r line; printf 'REPLY:%s\\n' \"$line\"; exit 0"],
            environment: nil
        ) { chunk in
            collector.append(chunk)
        }

        let ready = await collector.waitForSubstring("PTY_READY", timeoutSeconds: 5.0)
        XCTAssertTrue(ready, "Expected PTY_READY in output, got: \(collector.text)")

        try handle.sendInput("XinChao_TiếngViệt_Comfy\n")
        let exitCode = await handle.waitUntilExit()

        XCTAssertEqual(exitCode, 0)
        let cleaned = PTYOutputParser.stripANSI(collector.text)
        XCTAssertTrue(cleaned.contains("REPLY:XinChao_TiếngViệt_Comfy"), "Expected echoed reply in output: \(cleaned)")

        // Calling waitUntilExit again returns the cached exit code without hanging.
        let repeatedExitCode = await handle.waitUntilExit()
        XCTAssertEqual(repeatedExitCode, 0)
    }

    func testPTYProcessRunnerGracefulTerminationSigtermFallbackToSigkillAndInvalidExecutable() async throws {
        let runner = PTYProcessRunner()

        XCTAssertThrowsError(
            try runner.spawn(
                executableURL: URL(fileURLWithPath: "/nonexistent/comfycolab/binary"),
                arguments: [],
                environment: nil,
                onOutput: { _ in }
            )
        )

        let collector = LockedCollector()
        let handle = try runner.spawn(
            executableURL: URL(fileURLWithPath: "/bin/sh"),
            arguments: ["-c", "trap '' TERM; printf 'TRAPPED_READY\\n'; while true; do sleep 1; done"],
            environment: nil
        ) { chunk in
            collector.append(chunk)
        }

        let ready = await collector.waitForSubstring("TRAPPED_READY", timeoutSeconds: 5.0)
        XCTAssertTrue(ready)

        let start = Date()
        let exitCode = await handle.terminateGracefully(timeout: 0.2)
        let elapsed = Date().timeIntervalSince(start)

        XCTAssertLessThan(elapsed, 3.0)
        XCTAssertEqual(exitCode, 128 + SIGKILL)
    }

    func testPTYProcessRunnerPassesEnvironmentHandlesCleanSigtermAndClosesInputAfterExit() async throws {
        let runner = PTYProcessRunner()
        let envCollector = LockedCollector()

        let envHandle = try runner.spawn(
            executableURL: URL(fileURLWithPath: "/bin/sh"),
            arguments: ["-c", "printf 'ENV:%s\\n' \"$COMFYCOLAB_TEST_ENV\""],
            environment: ["COMFYCOLAB_TEST_ENV": "v2_pty_ok", "PATH": "/bin:/usr/bin"]
        ) { chunk in
            envCollector.append(chunk)
        }

        let envExit = await envHandle.waitUntilExit()
        XCTAssertEqual(envExit, 0)
        XCTAssertTrue(PTYOutputParser.stripANSI(envCollector.text).contains("ENV:v2_pty_ok"))

        XCTAssertThrowsError(try envHandle.sendInput("late-input\n")) { error in
            XCTAssertEqual(error as? PTYProcessError, .inputStreamClosed)
        }

        // Verify graceful SIGTERM returns promptly without waiting for a long SIGKILL fallback timeout.
        let termCollector = LockedCollector()
        let termHandle = try runner.spawn(
            executableURL: URL(fileURLWithPath: "/bin/sh"),
            arguments: ["-c", "printf 'LIVE\\n'; sleep 30"],
            environment: nil
        ) { chunk in
            termCollector.append(chunk)
        }

        let live = await termCollector.waitForSubstring("LIVE", timeoutSeconds: 5.0)
        XCTAssertTrue(live)

        let termStart = Date()
        let termExit = await termHandle.terminateGracefully(timeout: 5.0)
        let termElapsed = Date().timeIntervalSince(termStart)
        XCTAssertLessThan(termElapsed, 2.0)
        XCTAssertEqual(termExit, 128 + SIGTERM)
    }

    func testPTYProcessRunnerHandleDeinitTerminatesAbandonedChild() async throws {
        let runner = PTYProcessRunner()
        let collector = LockedCollector()

        let pid: pid_t = try await {
            let handle = try runner.spawn(
                executableURL: URL(fileURLWithPath: "/bin/sh"),
                arguments: ["-c", "printf 'ABANDON_READY\\n'; sleep 30"],
                environment: nil
            ) { chunk in
                collector.append(chunk)
            }
            let ready = await collector.waitForSubstring("ABANDON_READY", timeoutSeconds: 5.0)
            XCTAssertTrue(ready)
            return handle.processIdentifier
        }()

        // Wait up to 2s for deinit SIGTERM + reaper to terminate and reap the abandoned child.
        var reaped = false
        for _ in 0..<40 {
            if Darwin.kill(pid, 0) != 0 && errno == ESRCH {
                reaped = true
                break
            }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(reaped, "Expected abandoned PTY child PID \(pid) to terminate and be reaped on handle deinit")
    }

    func testParseSessionsListCapturesEndpointsAndOrphanedServerAssignments() {
        let output = """
        [comfy-app] m-s-abc123def | Hardware: T4 | Shape: Standard | Variant: GPU
        [?] m-s-orphan999 | Hardware: A100 | Shape: High Memory | Variant: GPU
        [cpu-only] m-s-cpu777 | Hardware: CPU | Shape: Standard | Variant: DEFAULT | Status: IDLE
        [colab] Ignored diagnostic header without hardware
        """

        let parsed = PTYOutputParser.parseSessionsList(output)
        XCTAssertEqual(parsed.count, 3)

        XCTAssertEqual(parsed[0].id, "comfy-app")
        XCTAssertEqual(parsed[0].endpoint, "m-s-abc123def")
        XCTAssertEqual(parsed[0].gpu, "T4")
        XCTAssertFalse(parsed[0].isOrphaned)
        XCTAssertTrue(parsed[0].canReattach)
        XCTAssertEqual(parsed[0].stopIdentifier, "comfy-app")

        XCTAssertEqual(parsed[1].id, "m-s-orphan999")
        XCTAssertEqual(parsed[1].endpoint, "m-s-orphan999")
        XCTAssertEqual(parsed[1].gpu, "A100")
        XCTAssertTrue(parsed[1].isOrphaned)
        XCTAssertFalse(parsed[1].canReattach)
        XCTAssertEqual(parsed[1].stopIdentifier, "m-s-orphan999")

        XCTAssertEqual(parsed[2].id, "cpu-only")
        XCTAssertEqual(parsed[2].endpoint, "m-s-cpu777")
        XCTAssertEqual(parsed[2].gpu, "CPU")
        XCTAssertEqual(parsed[2].status, "IDLE")
        XCTAssertFalse(parsed[2].isOrphaned)
    }

    func testProvisioningErrorsForHighTierGPUs() {
        var readTimeoutParser = PTYOutputParser(gpuType: .a100)
        XCTAssertEqual(
            readTimeoutParser.feed("requests.exceptions.ReadTimeout: POST /tun/m/assign\n", phase: .provisioning),
            [.errorDetected(.gpuUnavailable(gpu: .a100, detail: "requests.exceptions.ReadTimeout: POST /tun/m/assign"))]
        )

        var disconnectedParser = PTYOutputParser(gpuType: .l4)
        XCTAssertEqual(
            disconnectedParser.feed("http.client.RemoteDisconnected: Remote end closed connection\n", phase: .provisioning),
            [.errorDetected(.gpuUnavailable(gpu: .l4, detail: "http.client.RemoteDisconnected: Remote end closed connection"))]
        )

        var http412Parser = PTYOutputParser(gpuType: .a100)
        XCTAssertEqual(
            http412Parser.feed("HTTP 412 Precondition Failed\n", phase: .provisioning),
            [.errorDetected(.gpuUnavailable(gpu: .a100, detail: "HTTP 412 Precondition Failed"))]
        )

        var outcome5Parser = PTYOutputParser(gpuType: .h100)
        XCTAssertEqual(
            outcome5Parser.feed("Allocation failed (outcome: 5)\n", phase: .provisioning),
            [.errorDetected(.gpuUnavailable(gpu: .h100, detail: "Allocation failed (outcome: 5)"))]
        )

        var busyPoolParser = PTYOutputParser(gpuType: .a100)
        XCTAssertEqual(
            busyPoolParser.feed("Backend rejected accelerator A100: pool busy\n", phase: .provisioning),
            [.errorDetected(.gpuUnavailable(gpu: .a100, detail: "Backend rejected accelerator A100: pool busy"))]
        )

        var freeTierParser = PTYOutputParser(gpuType: .a100)
        XCTAssertEqual(
            freeTierParser.feed("Backend rejected accelerator A100 for free tier\n", phase: .provisioning),
            [.errorDetected(.freeTierRestricted(detail: "Backend rejected accelerator A100 for free tier"))]
        )
    }
}
