import Foundation
import XCTest
@testable import ComfyColabCore

private final class TrainingMockPTYHandle: PTYHandleProtocol, @unchecked Sendable {
    let processIdentifier: pid_t = 42_001
    private let lock = NSLock()
    private var exited = false
    private var exitCode: Int32 = 0
    private var exitContinuations: [CheckedContinuation<Int32, Never>] = []
    private let onOutput: @Sendable (String) -> Void

    init(onOutput: @escaping @Sendable (String) -> Void) {
        self.onOutput = onOutput
    }

    func emitOutput(_ text: String) {
        onOutput(text)
    }

    func sendInput(_ input: String) throws {}

    @discardableResult
    func terminateGracefully(timeout: TimeInterval) async -> Int32 {
        finish(exitCode: 0)
        return 0
    }

    func finish(exitCode: Int32) {
        let pending: [CheckedContinuation<Int32, Never>] = lock.withLock {
            guard !exited else { return [] }
            exited = true
            self.exitCode = exitCode
            let list = exitContinuations
            exitContinuations.removeAll()
            return list
        }
        for continuation in pending {
            continuation.resume(returning: exitCode)
        }
    }

    func waitUntilExit() async -> Int32 {
        await withCheckedContinuation { continuation in
            let codeIfExited: Int32? = lock.withLock {
                if exited {
                    return exitCode
                }
                exitContinuations.append(continuation)
                return nil
            }
            if let codeIfExited {
                continuation.resume(returning: codeIfExited)
            }
        }
    }
}

private final class TrainingMockPTYRunner: PTYRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var _spawnedCommands: [(executable: String, arguments: [String])] = []
    private let onSpawn: @Sendable (TrainingMockPTYHandle) -> Void

    var spawnedCommands: [(executable: String, arguments: [String])] {
        lock.lock()
        defer { lock.unlock() }
        return _spawnedCommands
    }

    init(onSpawn: @escaping @Sendable (TrainingMockPTYHandle) -> Void = { _ in }) {
        self.onSpawn = onSpawn
    }

    func spawn(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]?,
        onOutput: @escaping @Sendable (String) -> Void
    ) throws -> any PTYHandleProtocol {
        lock.lock()
        _spawnedCommands.append((executableURL.path, arguments))
        lock.unlock()
        let handle = TrainingMockPTYHandle(onOutput: onOutput)
        onSpawn(handle)
        return handle
    }
}

private final class TrainingMockCommandRunner: PreFlightCommandRunning, @unchecked Sendable {
    func run(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]?
    ) throws -> PreFlightCommandResult {
        PreFlightCommandResult(exitCode: 0, stdout: "", stderr: "")
    }
}

private struct TrainingMockSessionDiscovery: SessionDiscovering {
    let sessions: [ColabSessionRecord]
    func discoverSessions(colabBinaryURL: URL?) async throws -> [ColabSessionRecord] { sessions }
    func verifySessionAlive(sessionName: String, colabBinaryURL: URL) async -> Bool { !sessions.isEmpty }
}

private struct TrainingMockPortProber: PortProbing {
    let availablePorts: Set<Int>
    func isPortAvailable(_ port: Int) -> Bool { availablePorts.contains(port) }
}

private struct TrainingMockHealthProbe: LocalHealthProbing {
    let comfyReady: Bool
    let webReady: Bool
    func isComfyUIReady(at baseURL: URL) async -> Bool { comfyReady }
    func isWebSurfaceReady(at baseURL: URL) async -> Bool { webReady }
}

private struct TrainingMockBrowserOpener: BrowserOpening {
    @MainActor @discardableResult
    func open(_ url: URL) -> Bool { true }
}

final class LoRATrainingTests: XCTestCase {
    private func makePreFlightFixture() throws -> (tmpDir: URL, preFlight: PreFlightService) {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LoRATrainingTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

        let binDir = tmpDir.appendingPathComponent(".local/bin", isDirectory: true)
        try FileManager.default.createDirectory(at: binDir, withIntermediateDirectories: true)
        let colabURL = binDir.appendingPathComponent("colab", isDirectory: false)
        FileManager.default.createFile(
            atPath: colabURL.path,
            contents: Data("#!/bin/sh\nexit 0\n".utf8),
            attributes: [.posixPermissions: 0o755]
        )

        let sshDir = tmpDir.appendingPathComponent(".ssh", isDirectory: true)
        try FileManager.default.createDirectory(at: sshDir, withIntermediateDirectories: true)
        try Data("PRIVATE_KEY".utf8).write(to: sshDir.appendingPathComponent("id_ed25519"))
        try Data("ssh-ed25519 AAAA test@mac".utf8).write(to: sshDir.appendingPathComponent("id_ed25519.pub"))

        let preFlight = PreFlightService(
            homeDirectory: tmpDir,
            extraSearchDirectories: [binDir],
            standardSearchDirectories: [],
            environmentPath: nil
        )
        try preFlight.ensureSettingsDisableUpdateCheck()
        return (tmpDir, preFlight)
    }

    func testModelFamilyRecommendationsAndVRAMWarnings() {
        XCTAssertEqual(LoRAModelFamily.krea2.recommendedEngine, .aiToolkit)
        XCTAssertEqual(LoRAModelFamily.flux2.recommendedEngine, .aiToolkit)
        XCTAssertEqual(LoRAModelFamily.flux.recommendedEngine, .aiToolkit)
        XCTAssertEqual(LoRAModelFamily.zImage.recommendedEngine, .aiToolkit)
        XCTAssertEqual(LoRAModelFamily.minimaxH3.recommendedEngine, .aiToolkit)
        XCTAssertEqual(LoRAModelFamily.ltx2.recommendedEngine, .aiToolkit)
        XCTAssertEqual(LoRAModelFamily.wanVideo.recommendedEngine, .aiToolkit)
        XCTAssertEqual(LoRAModelFamily.qwenImage.recommendedEngine, .aiToolkit)
        XCTAssertEqual(LoRAModelFamily.sd35AndLtx.recommendedEngine, .aiToolkit)
        XCTAssertEqual(LoRAModelFamily.aceStep15.recommendedEngine, .aiToolkit)
        XCTAssertEqual(LoRAModelFamily.aceStep15XL.recommendedEngine, .aiToolkit)
        XCTAssertEqual(LoRAModelFamily.musicSongCustom.recommendedEngine, .aiToolkit)

        XCTAssertEqual(LoRAModelFamily.sdxl.recommendedEngine, .kohyaSS)
        XCTAssertEqual(LoRAModelFamily.ponyIllustrious.recommendedEngine, .kohyaSS)
        XCTAssertEqual(LoRAModelFamily.sd15.recommendedEngine, .kohyaSS)

        XCTAssertEqual(LoRAModelFamily.krea2.modality, .image)
        XCTAssertEqual(LoRAModelFamily.minimaxH3.modality, .video)
        XCTAssertEqual(LoRAModelFamily.aceStep15.modality, .audioMusic)

        XCTAssertNotNil(LoRAModelFamily.flux.vramWarningIfAny(for: .t4, language: .en))
        XCTAssertNil(LoRAModelFamily.flux.vramWarningIfAny(for: .l4, language: .en))
        XCTAssertNotNil(LoRAModelFamily.krea2.vramWarningIfAny(for: .t4, language: .vi))
        XCTAssertNil(LoRAModelFamily.krea2.vramWarningIfAny(for: .l4, language: .vi))
        XCTAssertNotNil(LoRAModelFamily.minimaxH3.vramWarningIfAny(for: .l4, language: .vi))
        XCTAssertNil(LoRAModelFamily.minimaxH3.vramWarningIfAny(for: .a100, language: .vi))
        XCTAssertNotNil(LoRAModelFamily.wanVideo.vramWarningIfAny(for: .l4, language: .vi))
        XCTAssertNil(LoRAModelFamily.wanVideo.vramWarningIfAny(for: .a100, language: .vi))
        XCTAssertNil(LoRAModelFamily.sdxl.vramWarningIfAny(for: .t4, language: .en))
        XCTAssertNil(LoRAModelFamily.aceStep15.vramWarningIfAny(for: .t4, language: .vi))
    }

    func testTrainingObjectivesPresetsAndBackwardCompatibleDecoding() throws {
        let imageObjectives = LoRATrainingObjective.compatibleObjectives(for: .image)
        XCTAssertTrue(imageObjectives.contains(.facePortrait))
        XCTAssertTrue(imageObjectives.contains(.characterConsistency))
        XCTAssertTrue(imageObjectives.contains(.realisticSkinDetail))
        XCTAssertTrue(imageObjectives.contains(.bodyAnatomy))
        XCTAssertTrue(imageObjectives.contains(.artStyle))
        XCTAssertFalse(imageObjectives.contains(.musicVocalStyle))

        let musicObjectives = LoRATrainingObjective.compatibleObjectives(for: .audioMusic)
        XCTAssertEqual(musicObjectives, [.musicVocalStyle, .musicGenreInstrument])

        let skinPreset = LoRATrainingObjective.realisticSkinDetail.recommendedPreset(
            for: .krea2,
            gpu: .l4,
            language: .vi
        )
        XCTAssertEqual(skinPreset.learningRate, "5e-5")
        XCTAssertEqual(skinPreset.rank, 32)
        XCTAssertEqual(skinPreset.alpha, 32)

        let h3Preset = LoRATrainingObjective.videoMotion.recommendedPreset(
            for: .minimaxH3,
            gpu: .a100,
            language: .en
        )
        XCTAssertTrue(h3Preset.resolutionOrFrames.contains("17n+5"))

        // Verify legacy LoRATrainingConfig JSON without objective/triggerWord decodes cleanly
        let legacyJSON = Data(#"""
        {
          "modelFamily": "sdxl",
          "engine": "kohya_ss",
          "datasetRelativePath": "training/datasets/old_run",
          "autoStopOnComplete": false,
          "postCompleteGraceMinutes": 10,
          "persistHuggingFaceCache": true
        }
        """#.utf8)
        let decoded = try JSONDecoder().decode(LoRATrainingConfig.self, from: legacyJSON)
        XCTAssertEqual(decoded.modelFamily, .sdxl)
        XCTAssertEqual(decoded.objective, .characterConsistency)
        XCTAssertEqual(decoded.triggerWord, "")
        XCTAssertEqual(decoded.datasetRelativePath, "training/datasets/old_run")

        // Verify music model auto-normalizes incompatible image objective
        let autoMusicConfig = LoRATrainingConfig(modelFamily: .aceStep15, objective: .facePortrait)
        XCTAssertEqual(autoMusicConfig.objective, .musicVocalStyle)
    }

    func testSSHCommandBuilderDualForwardAndServeTrainingFlags() {
        let tunnelArgs = SSHCommandBuilder.buildTunnelArguments(
            colabBinaryPath: "/usr/local/bin/colab",
            sessionName: "comfy-app",
            localPort: 8188,
            telemetryLocalPort: 8199,
            telemetryRemotePort: 8199
        )
        XCTAssertTrue(tunnelArgs.contains("127.0.0.1:8188:127.0.0.1:8188"))
        XCTAssertTrue(tunnelArgs.contains("127.0.0.1:8199:127.0.0.1:8199"))

        let cfg = LoRATrainingConfig(
            modelFamily: .krea2,
            engine: .aiToolkit,
            datasetRelativePath: "training/datasets/portrait_hd",
            persistHuggingFaceCache: false,
            objective: .realisticSkinDetail,
            triggerWord: "sks_skin"
        )
        let bootstrapCmd = SSHCommandBuilder.buildRemoteBootstrapShellCommand(
            settings: AppSettings(),
            gpuType: .l4,
            sessionMode: .loraTraining(cfg),
            telemetryRemotePort: 8199
        )
        XCTAssertTrue(bootstrapCmd.contains("--session-mode '\\''lora_training'\\''"))
        XCTAssertTrue(bootstrapCmd.contains("--training-engine '\\''ai_toolkit'\\''"))
        XCTAssertTrue(bootstrapCmd.contains("--training-model-family '\\''krea2'\\''"))
        XCTAssertTrue(bootstrapCmd.contains("--training-objective '\\''realistic_skin_detail'\\''"))
        XCTAssertTrue(bootstrapCmd.contains("--training-dataset '\\''training/datasets/portrait_hd'\\''"))
        XCTAssertTrue(bootstrapCmd.contains("--training-trigger '\\''sks_skin'\\''"))
        XCTAssertTrue(bootstrapCmd.contains("--telemetry-port 8199"))
        XCTAssertTrue(bootstrapCmd.contains("--persist-hf-cache 0"))
    }

    func testPTYParserRecognizesTrainingStagesAndSessionMeta() {
        var parser = PTYOutputParser(gpuType: .l4)
        let signals = parser.feed(
            """
            [COMFYCOLAB_SESSION_META:mode=lora_training;engine=kohya_ss]
            [COMFYCOLAB_STAGE:TRAINING_ENV]
            [COMFYCOLAB_STAGE:TRAINING_SYNC]
            """,
            phase: .bootstrapping
        )

        XCTAssertTrue(signals.contains(.sessionMetadataDetected(mode: .loraTraining, engine: .kohyaSS)))
        XCTAssertTrue(signals.contains(.bootstrapStage(.TRAINING_ENV)))
        XCTAssertTrue(signals.contains(.bootstrapStage(.TRAINING_SYNC)))
        XCTAssertEqual(BootstrapStage.TRAINING_ENV.progress, 0.45, accuracy: 0.001)
        XCTAssertEqual(BootstrapStage.TRAINING_SYNC.progress, 0.70, accuracy: 0.001)
    }

    func testTelemetryServiceDecodesTrainingStatusAndStorageHealth() throws {
        let statsJSON = Data(#"""
        {
          "system": {"ram_total": 32000, "ram_free": 12000},
          "devices": [{"name": "cuda:0 NVIDIA L4", "type": "cuda", "vram_total": 24000, "vram_free": 6000}],
          "storage": {
            "drive_free_bytes": 5000000000,
            "drive_total_bytes": 15000000000,
            "nvme_free_bytes": 40000000000,
            "nvme_total_bytes": 100000000000,
            "reclaimable_junk_count": 3,
            "reclaimable_junk_bytes": 104857600
          }
        }
        """#.utf8)
        let queueJSON = Data(#"""
        {
          "queue_running": [],
          "queue_pending": [],
          "training_status": {
            "state": "training",
            "engine": "ai_toolkit",
            "active_job": "flux_char",
            "step": 250,
            "total_steps": 1000,
            "last_exported_lora": "flux_v1.safetensors",
            "gpu_util_percent": 98.5
          }
        }
        """#.utf8)

        let snap = try TelemetryService.decode(systemStatsData: statsJSON, queueData: queueJSON, idleSeconds: 120)
        XCTAssertEqual(snap.trainingStatus?.state, .training)
        XCTAssertEqual(snap.trainingStatus?.engine, .aiToolkit)
        XCTAssertEqual(snap.trainingStatus?.activeJobName, "flux_char")
        XCTAssertEqual(snap.trainingStatus?.progressRatio ?? 0, 0.25, accuracy: 0.001)
        XCTAssertEqual(snap.trainingStatus?.lastExportedLora, "flux_v1.safetensors")
        XCTAssertTrue(snap.hasActiveQueueWork)
        XCTAssertEqual(snap.idleSeconds, 0)
        XCTAssertEqual(snap.storageHealth?.reclaimableJunkCount, 3)
        XCTAssertEqual(snap.storageHealth?.reclaimableJunkBytes, 104_857_600)
    }

    @MainActor
    func testTrainingGuardPreventsIdleStopTriggersAutoStopAndSupportsCancel() async {
        let watchdog = IdleWatchdog()
        watchdog.configure(idleStopMinutes: 1, onWarning: { _ in }, onTimeout: {})

        let orchestrator = ColabOrchestrator(
            ptyRunner: TrainingMockPTYRunner(),
            commandRunner: TrainingMockCommandRunner(),
            sessionDiscovery: TrainingMockSessionDiscovery(sessions: []),
            idleWatchdog: watchdog,
            autoOpenBrowserOnReady: false
        )
        orchestrator.trainingGraceSecondsOverride = 1

        var completedNotifications: [String?] = []
        orchestrator.onTrainingCompleted = { lora in
            completedNotifications.append(lora)
        }

        let trainingMode = SessionMode.loraTraining(
            LoRATrainingConfig(
                modelFamily: .flux,
                engine: .aiToolkit,
                autoStopOnComplete: true,
                postCompleteGraceMinutes: 5
            )
        )
        orchestrator.seedReadyStateForTesting(localPort: 8188, sessionMode: trainingMode)

        let activeSnapshot = TelemetrySnapshot(
            gpuName: "NVIDIA L4",
            vramUsedBytes: 18_000,
            vramTotalBytes: 24_000,
            ramUsedBytes: 8_000,
            ramTotalBytes: 32_000,
            queueRunningCount: 0,
            queuePendingCount: 0,
            idleSeconds: 999,
            trainingStatus: TrainingStatusSnapshot(
                state: .training,
                engine: .aiToolkit,
                activeJobName: "flux_style",
                currentStep: 100,
                totalSteps: 1000
            )
        )
        orchestrator.applyTelemetrySnapshot(activeSnapshot)
        XCTAssertEqual(watchdog.idleSeconds, 0)
        XCTAssertNil(orchestrator.trainingCompletionCountdownSeconds)

        let completedSnapshot = TelemetrySnapshot(
            gpuName: "NVIDIA L4",
            vramUsedBytes: 2_000,
            vramTotalBytes: 24_000,
            ramUsedBytes: 8_000,
            ramTotalBytes: 32_000,
            queueRunningCount: 0,
            queuePendingCount: 0,
            idleSeconds: 0,
            trainingStatus: TrainingStatusSnapshot(
                state: .completed,
                engine: .aiToolkit,
                activeJobName: "flux_style",
                currentStep: 1000,
                totalSteps: 1000,
                lastExportedLora: "flux_style_final.safetensors"
            )
        )
        orchestrator.applyTelemetrySnapshot(completedSnapshot)
        XCTAssertEqual(completedNotifications, ["flux_style_final.safetensors"])
        XCTAssertEqual(orchestrator.lastCompletedTrainingLora, "flux_style_final.safetensors")
        XCTAssertNotNil(orchestrator.trainingCompletionCountdownSeconds)

        orchestrator.cancelTrainingAutoStop()
        XCTAssertNil(orchestrator.trainingCompletionCountdownSeconds)
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        if case .ready = orchestrator.state {
            // Expected to remain ready after cancel.
        } else {
            XCTFail("Expected session to stay .ready after cancelTrainingAutoStop()")
        }

        // Trigger another training -> completed cycle without cancelling to verify automatic shutdown.
        orchestrator.applyTelemetrySnapshot(activeSnapshot)
        orchestrator.applyTelemetrySnapshot(completedSnapshot)
        XCTAssertNotNil(orchestrator.trainingCompletionCountdownSeconds)

        let deadline = Date().addingTimeInterval(3.0)
        while Date() < deadline, orchestrator.state != .idle {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(orchestrator.state, .idle)
    }

    func testReattachSessionRestoresLoRATrainingModeAndDualForward() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let ptyRunner = TrainingMockPTYRunner { handle in
            DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(10)) {
                handle.emitOutput("[COMFYCOLAB_STAGE:REPO_SYNC]\n[COMFYCOLAB_SESSION_META:mode=lora_training;engine=ai_toolkit]\n[COMFYCOLAB_STAGE:REATTACHED]\n[COMFYCOLAB_STAGE:READY]\n")
            }
        }

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlight,
            ptyRunner: ptyRunner,
            commandRunner: TrainingMockCommandRunner(),
            portProbe: TrainingMockPortProber(availablePorts: [8188, 8199]),
            sessionDiscovery: TrainingMockSessionDiscovery(sessions: [
                ColabSessionRecord(id: "comfy-app", gpu: "L4", status: "running", source: .cli)
            ]),
            healthProbe: TrainingMockHealthProbe(comfyReady: false, webReady: true),
            browserOpener: TrainingMockBrowserOpener(),
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.reattachSession(
            ColabSessionRecord(id: "comfy-app", gpu: "L4", status: "running", source: .cli)
        )

        let currentState = await orchestrator.state
        let activeMode = await orchestrator.activeSessionMode
        let telemetryPort = await orchestrator.activeTelemetryLocalPort

        XCTAssertEqual(currentState, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
        XCTAssertTrue(activeMode.isTraining)
        XCTAssertEqual(activeMode.trainingConfig?.engine, .aiToolkit)
        XCTAssertEqual(telemetryPort, 8199)

        let sshArgs = ptyRunner.spawnedCommands.first?.arguments ?? []
        XCTAssertTrue(sshArgs.contains("127.0.0.1:8188:127.0.0.1:8188"))
        XCTAssertTrue(sshArgs.contains("127.0.0.1:8199:127.0.0.1:8199"))

        await orchestrator.stopSession()
    }
}
