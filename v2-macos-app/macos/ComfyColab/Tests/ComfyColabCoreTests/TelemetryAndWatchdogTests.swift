import Foundation
import XCTest
@testable import ComfyColabCore

private final class MockTelemetryHTTPFetcher: TelemetryHTTPFetching, @unchecked Sendable {
    private let lock = NSLock()
    private var _requestedURLs: [URL] = []
    private var handler: @Sendable (URL) async throws -> TelemetryHTTPResponse

    var requestedURLs: [URL] {
        lock.lock()
        defer { lock.unlock() }
        return _requestedURLs
    }

    init(handler: @escaping @Sendable (URL) async throws -> TelemetryHTTPResponse) {
        self.handler = handler
    }

    func setHandler(_ newHandler: @escaping @Sendable (URL) async throws -> TelemetryHTTPResponse) {
        lock.lock()
        handler = newHandler
        lock.unlock()
    }

    func fetch(url: URL) async throws -> TelemetryHTTPResponse {
        let currentHandler: @Sendable (URL) async throws -> TelemetryHTTPResponse = lock.withLock {
            _requestedURLs.append(url)
            return handler
        }
        return try await currentHandler(url)
    }
}

private enum MockFetcherError: Error {
    case connectionRefused
}

final class TelemetryAndWatchdogTests: XCTestCase {
    @MainActor
    private func waitUntil(
        timeoutSeconds: TimeInterval = 2.0,
        condition: () -> Bool
    ) async -> Bool {
        let deadline = Date().addingTimeInterval(timeoutSeconds)
        while Date() < deadline {
            if condition() {
                return true
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        return condition()
    }

    func testDecodeComfySystemStatsAndQueuePayloads() throws {
        let statsJSON = Data(#"{"system":{"ram_total":1000,"ram_free":400},"devices":[{"name":"cuda:0 Tesla T4","vram_total":16000,"vram_free":12000}]}"#.utf8)
        let queueJSON = Data(#"{"queue_running":[["id1"]],"queue_pending":[["id2"],["id3"]]}"#.utf8)
        let snap = try TelemetryService.decode(systemStatsData: statsJSON, queueData: queueJSON, idleSeconds: 15)
        XCTAssertEqual(snap.gpuName, "cuda:0 Tesla T4")
        XCTAssertEqual(snap.vramTotalBytes, 16000)
        XCTAssertEqual(snap.vramUsedBytes, 4000)
        XCTAssertEqual(snap.ramTotalBytes, 1000)
        XCTAssertEqual(snap.ramUsedBytes, 600)
        XCTAssertEqual(snap.queueRunningCount, 1)
        XCTAssertEqual(snap.queuePendingCount, 2)
        // Because queue has active work, TelemetrySnapshot normalizes idleSeconds to 0.
        XCTAssertEqual(snap.idleSeconds, 0)
    }

    func testDecodeMultiDeviceAndEmptyDevicePayloadsWithMBAndGB() throws {
        let mib: Int64 = 1024 * 1024
        let gib: Int64 = 1024 * mib
        let statsJSON = Data(#"""
        {
          "system": {"ram_total": \#(32 * gib), "ram_free": \#(20 * gib)},
          "devices": [
            {"name": "cpu", "type": "cpu", "vram_total": 0, "vram_free": 0},
            {"name": "cuda:0 NVIDIA A100-SXM4-40GB", "type": "cuda", "vram_total": \#(40 * gib), "vram_free": \#(30 * gib + 512 * mib)}
          ]
        }
        """#.utf8)
        let queueJSON = Data(#"{"queue_running":[],"queue_pending":[]}"#.utf8)

        let snap = try TelemetryService.decode(systemStatsData: statsJSON, queueData: queueJSON, idleSeconds: 45)
        XCTAssertEqual(snap.gpuName, "cuda:0 NVIDIA A100-SXM4-40GB")
        XCTAssertEqual(snap.vramTotalGB, 40.0, accuracy: 0.01)
        XCTAssertEqual(snap.vramUsedGB, 9.5, accuracy: 0.01)
        XCTAssertEqual(snap.vramTotalMB, 40.0 * 1024.0, accuracy: 0.1)
        XCTAssertEqual(snap.vramUsedMB, 9.5 * 1024.0, accuracy: 0.1)
        XCTAssertEqual(snap.ramTotalGB, 32.0, accuracy: 0.01)
        XCTAssertEqual(snap.ramUsedGB, 12.0, accuracy: 0.01)
        XCTAssertEqual(snap.idleSeconds, 45, accuracy: 0.01)

        let emptyDeviceStats = Data(#"{"system":{"ram_total":8000,"ram_free":2000},"devices":[]}"#.utf8)
        let heterogeneousQueue = Data(#"{"queue_running":[[1,"prompt-1",{"1":{}},{},["9"]]],"queue_pending":[]}"#.utf8)
        let fallbackSnap = try TelemetryService.decode(systemStatsData: emptyDeviceStats, queueData: heterogeneousQueue)
        XCTAssertEqual(fallbackSnap.gpuName, "Colab GPU")
        XCTAssertEqual(fallbackSnap.vramTotalBytes, 0)
        XCTAssertEqual(fallbackSnap.vramUsedBytes, 0)
        XCTAssertEqual(fallbackSnap.queueRunningCount, 1)
        XCTAssertEqual(fallbackSnap.queuePendingCount, 0)

        XCTAssertThrowsError(try TelemetryService.decode(systemStatsData: Data("not-json".utf8), queueData: queueJSON))
    }

    @MainActor
    func testFetchSnapshotUsesInjectableHTTPFetcherAndRejectsNon200() async throws {
        let statsJSON = Data(#"{"system":{"ram_total":16000,"ram_free":6000},"devices":[{"name":"cuda:0 L4","vram_total":24000,"vram_free":18000}]}"#.utf8)
        let queueJSON = Data(#"{"queue_running":[],"queue_pending":[["p1"]]}"#.utf8)

        let fetcher = MockTelemetryHTTPFetcher { url in
            if url.lastPathComponent == "system_stats" {
                return TelemetryHTTPResponse(statusCode: 200, data: statsJSON)
            }
            if url.lastPathComponent == "queue" {
                return TelemetryHTTPResponse(statusCode: 200, data: queueJSON)
            }
            return TelemetryHTTPResponse(statusCode: 404, data: Data())
        }

        let service = TelemetryService(fetcher: fetcher, pollIntervalSeconds: 0.05)
        let baseURL = URL(string: "http://127.0.0.1:8188")!
        let snap = try await service.fetchSnapshot(baseURL: baseURL, idleSeconds: 10)

        XCTAssertEqual(snap.gpuName, "cuda:0 L4")
        XCTAssertEqual(snap.vramUsedBytes, 6000)
        XCTAssertEqual(snap.vramTotalBytes, 24000)
        XCTAssertEqual(snap.ramUsedBytes, 10000)
        XCTAssertEqual(snap.queuePendingCount, 1)
        XCTAssertEqual(Set(fetcher.requestedURLs.map(\.path)), ["/system_stats", "/queue"])

        fetcher.setHandler { _ in
            TelemetryHTTPResponse(statusCode: 503, data: Data())
        }
        do {
            _ = try await service.fetchSnapshot(baseURL: baseURL)
            XCTFail("Expected non-200 HTTP response to throw")
        } catch {
            // Expected error
        }
    }

    @MainActor
    func testTelemetryServiceConsecutiveFailuresTriggerReconnectAndResetOnSuccess() async {
        let statsJSON = Data(#"{"system":{"ram_total":1000,"ram_free":500},"devices":[{"name":"cuda:0 Tesla T4","vram_total":16000,"vram_free":14000}]}"#.utf8)
        let queueJSON = Data(#"{"queue_running":[],"queue_pending":[]}"#.utf8)

        final class CycleState: @unchecked Sendable {
            private let lock = NSLock()
            private var _cycle = 0
            var cycle: Int {
                lock.lock()
                defer { lock.unlock() }
                return _cycle
            }
            func advance() {
                lock.lock()
                _cycle += 1
                lock.unlock()
            }
        }
        let cycleState = CycleState()

        let fetcher = MockTelemetryHTTPFetcher { url in
            // Cycle 0 & 1 fail; Cycle 2 succeeds (resets failures); Cycles 3, 4, 5 fail (reaches 3).
            if cycleState.cycle == 2 {
                if url.lastPathComponent == "system_stats" {
                    return TelemetryHTTPResponse(statusCode: 200, data: statsJSON)
                }
                return TelemetryHTTPResponse(statusCode: 200, data: queueJSON)
            }
            throw MockFetcherError.connectionRefused
        }

        let service = TelemetryService(fetcher: fetcher, pollIntervalSeconds: 0.015)
        var snapshots: [TelemetrySnapshot] = []
        var failureCounts: [Int] = []
        var reconnectTriggerCount = 0

        service.startMonitoring(
            baseURL: URL(string: "http://127.0.0.1:8188")!,
            onSnapshot: { snap in
                snapshots.append(snap)
                cycleState.advance()
            },
            onConsecutiveFailures: { count in
                failureCounts.append(count)
                cycleState.advance()
                if count >= 3 {
                    reconnectTriggerCount += 1
                    service.stopMonitoring()
                }
            }
        )

        let triggered = await waitUntil(timeoutSeconds: 2.0) {
            reconnectTriggerCount >= 1
        }
        XCTAssertTrue(triggered)
        XCTAssertEqual(snapshots.count, 1)
        XCTAssertEqual(reconnectTriggerCount, 1)
        // Expected pattern: 2 failures (1, 2), then 1 success (resets), then 3 consecutive failures (1, 2, 3).
        XCTAssertEqual(failureCounts, [1, 2, 1, 2, 3])
    }

    @MainActor
    func testTelemetryServiceStopMonitoringCancelsTimerTaskCleanly() async {
        let statsJSON = Data(#"{"system":{"ram_total":1000,"ram_free":500},"devices":[{"name":"cuda:0 Tesla T4","vram_total":16000,"vram_free":14000}]}"#.utf8)
        let queueJSON = Data(#"{"queue_running":[],"queue_pending":[]}"#.utf8)

        let fetcher = MockTelemetryHTTPFetcher { url in
            if url.lastPathComponent == "system_stats" {
                return TelemetryHTTPResponse(statusCode: 200, data: statsJSON)
            }
            return TelemetryHTTPResponse(statusCode: 200, data: queueJSON)
        }

        let service = TelemetryService(fetcher: fetcher, pollIntervalSeconds: 0.02)
        var snapshotCount = 0
        service.startMonitoring(
            baseURL: URL(string: "http://127.0.0.1:8188")!,
            onSnapshot: { _ in snapshotCount += 1 },
            onConsecutiveFailures: { _ in }
        )

        let gotInitial = await waitUntil(timeoutSeconds: 2.0) { snapshotCount >= 1 }
        XCTAssertTrue(gotInitial)

        service.stopMonitoring()
        service.stopMonitoring()
        let countAtStop = snapshotCount
        let requestsAtStop = fetcher.requestedURLs.count

        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(snapshotCount, countAtStop)
        XCTAssertEqual(fetcher.requestedURLs.count, requestsAtStop)
    }

    @MainActor
    func testWatchdogPausesIdleDuringReconnectingAndResetsOnQueue() {
        let watchdog = IdleWatchdog()
        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: true, deltaSeconds: 600, limitMinutes: 20), .none)
        XCTAssertEqual(watchdog.idleSeconds, 600, accuracy: 0.1)

        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: false, deltaSeconds: 900, limitMinutes: 20), .none)
        XCTAssertEqual(watchdog.idleSeconds, 600, accuracy: 0.1)

        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: true, deltaSeconds: 480, limitMinutes: 20), .sendPreStopWarning(remainingSeconds: 120))

        XCTAssertEqual(watchdog.step(queueActive: true, isConnected: true, deltaSeconds: 5, limitMinutes: 20), .none)
        XCTAssertEqual(watchdog.idleSeconds, 0, accuracy: 0.1)
    }

    @MainActor
    func testWatchdogZeroMinuteDisabledThresholdNeverWarnsOrStops() {
        let watchdog = IdleWatchdog()
        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: true, deltaSeconds: 3600, limitMinutes: 0), .none)
        XCTAssertEqual(watchdog.idleSeconds, 0, accuracy: 0.1)
        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: true, deltaSeconds: 7200, limitMinutes: 0), .none)
        XCTAssertEqual(watchdog.idleSeconds, 0, accuracy: 0.1)
    }

    @MainActor
    func testWatchdogReachingThresholdFiresStopOnceAndResetsOnActiveQueue() {
        let watchdog = IdleWatchdog()
        var warnings: [TimeInterval] = []
        var timeoutCount = 0

        watchdog.configure(
            idleStopMinutes: 10,
            onWarning: { remaining in warnings.append(remaining) },
            onTimeout: { timeoutCount += 1 }
        )

        let t0 = Date(timeIntervalSince1970: 1000)
        func snapshot(at offset: TimeInterval, running: Int = 0, pending: Int = 0) -> TelemetrySnapshot {
            TelemetrySnapshot(
                gpuName: "Tesla T4",
                vramUsedBytes: 4000,
                vramTotalBytes: 16000,
                ramUsedBytes: 2000,
                ramTotalBytes: 16000,
                queueRunningCount: running,
                queuePendingCount: pending,
                idleSeconds: 0,
                fetchedAt: t0.addingTimeInterval(offset)
            )
        }

        // Anchor timestamp at t=0
        watchdog.recordSnapshot(snapshot(at: 0), isReconnecting: false)
        XCTAssertEqual(watchdog.idleSeconds, 0, accuracy: 0.1)

        // Advance to 490s -> remaining 110s -> triggers pre-stop warning once
        watchdog.recordSnapshot(snapshot(at: 490), isReconnecting: false)
        XCTAssertEqual(warnings, [110])
        XCTAssertEqual(timeoutCount, 0)

        // Advance to 540s -> still in warning window, must not warn again
        watchdog.recordSnapshot(snapshot(at: 540), isReconnecting: false)
        XCTAssertEqual(warnings, [110])
        XCTAssertEqual(timeoutCount, 0)

        // Advance to 610s -> crosses 10 min (600s) -> fires stop callback once
        watchdog.recordSnapshot(snapshot(at: 610), isReconnecting: false)
        XCTAssertEqual(timeoutCount, 1)

        // Further idle ticks must not re-fire stop callback
        watchdog.recordSnapshot(snapshot(at: 650), isReconnecting: false)
        XCTAssertEqual(timeoutCount, 1)

        // Pending queue work resets idle clock so a future idle cycle can warn/stop again
        watchdog.recordSnapshot(snapshot(at: 660, running: 0, pending: 1), isReconnecting: false)
        XCTAssertEqual(watchdog.idleSeconds, 0, accuracy: 0.1)
    }

    @MainActor
    func testWatchdogPauseAndResumeBehaviorDuringDisconnectAndReconnect() {
        let watchdog = IdleWatchdog()
        XCTAssertFalse(watchdog.isPaused)

        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: true, deltaSeconds: 300, limitMinutes: 20), .none)
        XCTAssertEqual(watchdog.idleSeconds, 300, accuracy: 0.1)

        watchdog.pause()
        XCTAssertTrue(watchdog.isPaused)
        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: true, deltaSeconds: 500, limitMinutes: 20), .none)
        XCTAssertEqual(watchdog.idleSeconds, 300, accuracy: 0.1)

        watchdog.resume()
        XCTAssertFalse(watchdog.isPaused)
        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: true, deltaSeconds: 780, limitMinutes: 20), .sendPreStopWarning(remainingSeconds: 120))
        XCTAssertEqual(watchdog.idleSeconds, 1080, accuracy: 0.1)

        // While reconnecting via Monitoring API, gap time must not accumulate when reconnected.
        var warningCount = 0
        var stopCount = 0
        watchdog.configure(
            idleStopMinutes: 20,
            onWarning: { _ in warningCount += 1 },
            onTimeout: { stopCount += 1 }
        )
        let base = Date(timeIntervalSince1970: 5000)
        watchdog.recordSnapshot(
            TelemetrySnapshot(gpuName: "T4", vramUsedBytes: 0, vramTotalBytes: 16, ramUsedBytes: 0, ramTotalBytes: 16, queueRunningCount: 0, queuePendingCount: 0, idleSeconds: 0, fetchedAt: base),
            isReconnecting: false
        )
        watchdog.recordSnapshot(
            TelemetrySnapshot(gpuName: "T4", vramUsedBytes: 0, vramTotalBytes: 16, ramUsedBytes: 0, ramTotalBytes: 16, queueRunningCount: 0, queuePendingCount: 0, idleSeconds: 0, fetchedAt: base.addingTimeInterval(300)),
            isReconnecting: false
        )
        XCTAssertEqual(watchdog.idleSeconds, 300, accuracy: 0.1)

        // Disconnected/reconnecting gap of 1000s is paused.
        watchdog.recordSnapshot(
            TelemetrySnapshot(gpuName: "T4", vramUsedBytes: 0, vramTotalBytes: 16, ramUsedBytes: 0, ramTotalBytes: 16, queueRunningCount: 0, queuePendingCount: 0, idleSeconds: 0, fetchedAt: base.addingTimeInterval(1300)),
            isReconnecting: true
        )
        XCTAssertEqual(watchdog.idleSeconds, 300, accuracy: 0.1)

        // Resuming after reconnect advances only by the connected delta (100s), not the gap.
        watchdog.recordSnapshot(
            TelemetrySnapshot(gpuName: "T4", vramUsedBytes: 0, vramTotalBytes: 16, ramUsedBytes: 0, ramTotalBytes: 16, queueRunningCount: 0, queuePendingCount: 0, idleSeconds: 0, fetchedAt: base.addingTimeInterval(1400)),
            isReconnecting: false
        )
        XCTAssertEqual(watchdog.idleSeconds, 400, accuracy: 0.1)
        XCTAssertEqual(warningCount, 0)
        XCTAssertEqual(stopCount, 0)
    }

    @MainActor
    func testWatchdogPauseGapExcludedOnResumeAndUpdateLimitMinutesPreservesIdle() {
        let watchdog = IdleWatchdog()
        var warnings: [TimeInterval] = []
        var timeoutCount = 0

        watchdog.configure(
            idleStopMinutes: 20,
            onWarning: { remaining in warnings.append(remaining) },
            onTimeout: { timeoutCount += 1 }
        )

        func snapshot(at offset: TimeInterval) -> TelemetrySnapshot {
            TelemetrySnapshot(
                gpuName: "Tesla T4",
                vramUsedBytes: 100,
                vramTotalBytes: 16000,
                ramUsedBytes: 100,
                ramTotalBytes: 16000,
                queueRunningCount: 0,
                queuePendingCount: 0,
                idleSeconds: 0,
                fetchedAt: Date(timeIntervalSince1970: 10_000).addingTimeInterval(offset)
            )
        }

        watchdog.recordSnapshot(snapshot(at: 0), isReconnecting: false)
        watchdog.recordSnapshot(snapshot(at: 420), isReconnecting: false)
        XCTAssertEqual(watchdog.idleSeconds, 420, accuracy: 0.1)

        // Simulate disconnect/Sleep gap where no snapshots arrive while paused.
        watchdog.pause()
        XCTAssertTrue(watchdog.isPaused)

        watchdog.resume()
        XCTAssertFalse(watchdog.isPaused)

        // First post-resume snapshot re-anchors timestamp without adding the 3600s offline gap.
        watchdog.recordSnapshot(snapshot(at: 4020), isReconnecting: false)
        XCTAssertEqual(watchdog.idleSeconds, 420, accuracy: 0.1)

        // Subsequent snapshot advances by connected delta (100s).
        watchdog.recordSnapshot(snapshot(at: 4120), isReconnecting: false)
        XCTAssertEqual(watchdog.idleSeconds, 520, accuracy: 0.1)

        // Raising limit preserves idleSeconds and emits no false warning.
        watchdog.updateLimitMinutes(30)
        XCTAssertEqual(watchdog.idleSeconds, 520, accuracy: 0.1)
        XCTAssertTrue(warnings.isEmpty)
        XCTAssertEqual(timeoutCount, 0)

        // Lowering limit into warning window preserves idleSeconds and fires warning once.
        watchdog.updateLimitMinutes(10)
        XCTAssertEqual(watchdog.idleSeconds, 520, accuracy: 0.1)
        XCTAssertEqual(warnings.count, 1)
        XCTAssertEqual(warnings[0], 80, accuracy: 0.1)
        XCTAssertEqual(timeoutCount, 0)

        // Raising limit back outside warning window re-arms warning latch while preserving idleSeconds.
        watchdog.updateLimitMinutes(15)
        XCTAssertEqual(watchdog.idleSeconds, 520, accuracy: 0.1)

        watchdog.recordSnapshot(snapshot(at: 4420), isReconnecting: false)
        XCTAssertEqual(watchdog.idleSeconds, 820, accuracy: 0.1)
        XCTAssertEqual(warnings.count, 2)
        XCTAssertEqual(warnings[1], 80, accuracy: 0.1)

        // Lowering limit below accumulated idleSeconds triggers auto-stop once without resetting idleSeconds.
        watchdog.updateLimitMinutes(10)
        XCTAssertEqual(watchdog.idleSeconds, 820, accuracy: 0.1)
        XCTAssertEqual(timeoutCount, 1)
    }
}
