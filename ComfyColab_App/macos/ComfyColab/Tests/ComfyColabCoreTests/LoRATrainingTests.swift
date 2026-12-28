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
        XCTAssertTrue(bootstrapCmd.contains("--training-autostop 1"))
        XCTAssertTrue(bootstrapCmd.contains("--training-grace 5"))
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

        XCTAssertTrue(signals.contains(.sessionMetadataDetected(PTYSessionMetadata(mode: .loraTraining, engine: .kohyaSS))))
        XCTAssertTrue(signals.contains(.bootstrapStage(.TRAINING_ENV)))
        XCTAssertTrue(signals.contains(.bootstrapStage(.TRAINING_SYNC)))
        XCTAssertEqual(BootstrapStage.TRAINING_ENV.progress, 0.45, accuracy: 0.001)
        XCTAssertEqual(BootstrapStage.TRAINING_SYNC.progress, 0.70, accuracy: 0.001)

        // Extended marker with training config fields (URL-encoded dataset/trigger, empty trigger)
        let extendedSignals = parser.feed(
            "[COMFYCOLAB_SESSION_META:mode=lora_training;engine=ai_toolkit;model_family=krea2;objective=realistic_skin_detail;dataset=training%2Fdatasets%2Fportrait_hd;trigger=sks_hero%20v1;autostop=0;grace=12;persist_hf=0]\n",
            phase: .bootstrapping
        )
        XCTAssertTrue(extendedSignals.contains(.sessionMetadataDetected(PTYSessionMetadata(
            mode: .loraTraining,
            engine: .aiToolkit,
            modelFamily: .krea2,
            objective: .realisticSkinDetail,
            datasetRelativePath: "training/datasets/portrait_hd",
            triggerWord: "sks_hero v1",
            autoStopOnComplete: false,
            postCompleteGraceMinutes: 12,
            persistHuggingFaceCache: false
        ))))

        let emptyTriggerSignals = parser.feed(
            "[COMFYCOLAB_SESSION_META:mode=lora_training;engine=kohya_ss;trigger=;autostop=1;grace=5;persist_hf=1]\n",
            phase: .bootstrapping
        )
        XCTAssertTrue(emptyTriggerSignals.contains(.sessionMetadataDetected(PTYSessionMetadata(
            mode: .loraTraining,
            engine: .kohyaSS,
            triggerWord: "",
            autoStopOnComplete: true,
            postCompleteGraceMinutes: 5,
            persistHuggingFaceCache: true
        ))))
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

    func testParsesTrainingPreparedMarkerReport() {
        let json = #"{"drive_path":"/content/drive/MyDrive/ComfyUI_Data","engine":"ai_toolkit","venv_python":"/venv/bin/python","dirs":[{"path":"training/datasets","created":true}],"datasets":[{"path":"portrait_hd","image_count":12,"caption_count":12}],"templates":[{"id":"flux_lora_starter","path":"training/configs/ai_toolkit/flux_lora_starter.yaml","engine":"ai_toolkit","model_family":"flux"}],"web_port":8188,"telemetry_port":8199}"#
        var parser = PTYOutputParser()
        let signals = parser.feed("[COMFYCOLAB_TRAINING_PREPARED:\(Self.base64url(json))]\n", phase: .bootstrapping)
        guard case .trainingPrepared(let report)? = signals.first else { return XCTFail("expected prepared signal") }
        XCTAssertEqual(report.datasets.first?.imageCount, 12)
        XCTAssertEqual(report.datasets.first?.captionCount, 12)
        XCTAssertTrue(report.dirs.first?.created ?? false)
        XCTAssertEqual(report.templates.first?.modelFamily, "flux")
        XCTAssertEqual(report.telemetryPort, 8199)
        XCTAssertEqual(TrainingSetupReport.decodePreparedMarker(Self.base64url(json))?.engine, .aiToolkit)
    }

    func testTrainingJobDraftValidationBlocksEmptyDatasetAndBadNumbers() {
        let report = TrainingSetupReport.fixture(datasets: [
            .init(path: "portrait_hd", imageCount: 12, captionCount: 12),
            .init(path: "empty_set", imageCount: 0, captionCount: 0),
        ])
        var draft = TrainingJobDraft(config: LoRATrainingConfig(), report: report)

        draft.selectDataset("empty_set")
        guard case .invalid(.emptyDataset) = draft.validation else { return XCTFail("expected emptyDataset") }

        draft.selectDataset("portrait_hd")
        draft.runName = "  "
        guard case .invalid(.missingRunName) = draft.validation else { return XCTFail("expected missingRunName") }

        draft.runName = "portrait_v1"
        draft.steps = 0
        guard case .invalid(.invalidSteps) = draft.validation else { return XCTFail("expected invalidSteps") }

        draft.steps = 800
        guard case .valid(let params) = draft.validation else { return XCTFail("expected valid") }
        XCTAssertEqual(params.rank, 32)
        XCTAssertEqual(params.learningRate, draft.learningRate)
        XCTAssertEqual(params.datasetRelativePath, "training/datasets/portrait_hd")
    }

    func testTrainingSetupReportCreatedAndKeptCounts() {
        let report = TrainingSetupReport.fixture()
        XCTAssertEqual(report.createdDirectoryCount, 1)
        XCTAssertEqual(report.keptDirectoryCount, 1)
        XCTAssertEqual(report.datasets.first(where: { $0.path == "empty_set" })?.isEmpty, true)
    }

    private static func base64url(_ text: String) -> String {
        Data(text.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    func testStartTrainingJobMovesPhaseToRunning() async throws {
        let report = TrainingSetupReport.fixture(engine: .aiToolkit)
        let executor = StubTrainingControlMaster(outputJSON: #"{"ok":true,"run_name":"portrait_v1","pid":4242}"#)
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlight,
            ptyRunner: TrainingMockPTYRunner { _ in },
            commandRunner: TrainingMockCommandRunner(),
            portProbe: TrainingMockPortProber(availablePorts: [8188, 8199]),
            sessionDiscovery: TrainingMockSessionDiscovery(sessions: [
                ColabSessionRecord(id: "comfy-app", gpu: "L4", status: "running", source: .cli)
            ]),
            healthProbe: TrainingMockHealthProbe(comfyReady: false, webReady: true),
            browserOpener: TrainingMockBrowserOpener(),
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false,
            controlMasterExecutor: executor
        )

        await orchestrator.setTrainingStudioPhaseForTesting(.awaitingConfiguration(report))
        await orchestrator.startTrainingJob(TrainingJobRequest(
            mode: "manual",
            templateID: nil,
            params: .init(
                modelFamily: .flux,
                objective: .characterConsistency,
                datasetRelativePath: "training/datasets/portrait_hd",
                triggerWord: "sks hero",
                runName: "portrait_v1",
                rank: 16,
                alpha: 8,
                learningRate: "5e-5",
                steps: 800,
                resolutionOrFrames: "768,1024",
                persistHuggingFaceCache: true
            )
        ))

        let phase = await orchestrator.trainingStudioPhase
        guard case .running = phase else { return XCTFail("expected running") }
        XCTAssertTrue(executor.lastCommand.contains("start-training --stdin-json"))
        XCTAssertTrue(executor.lastCommand.contains("PYTHONPATH=\"$ENGINE_DIR\""))
    }

    func testReattachPreparedSessionRestoresStudioNotProgress() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let report = TrainingSetupReport.fixture(engine: .aiToolkit)
        let marker = "[COMFYCOLAB_TRAINING_PREPARED:\(Self.base64url(report.jsonString()))]"
        let ptyRunner = TrainingMockPTYRunner { handle in
            DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(10)) {
                handle.emitOutput(
                    "[COMFYCOLAB_STAGE:REPO_SYNC]\n"
                        + "[COMFYCOLAB_SESSION_META:mode=lora_training;engine=ai_toolkit;model_family=flux;objective=character_consistency;dataset=training%2Fdatasets%2Fportrait_hd]\n"
                        + marker
                        + "\n[COMFYCOLAB_STAGE:REATTACHED]\n[COMFYCOLAB_STAGE:READY]\n"
                )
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
            healthProbe: TrainingMockHealthProbe(comfyReady: false, webReady: false),
            browserOpener: TrainingMockBrowserOpener(),
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.reattachSession(
            ColabSessionRecord(id: "comfy-app", gpu: "L4", status: "running", source: .cli)
        )

        let currentState = await orchestrator.state
        let phase = await orchestrator.trainingStudioPhase

        XCTAssertEqual(currentState, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
        guard case .awaitingConfiguration(let restored) = phase else {
            return XCTFail("expected studio waiting for configuration, got \(phase)")
        }
        XCTAssertEqual(restored.datasets.first?.imageCount, 12)
        let enteredAt = await orchestrator.trainingStudioEnteredAt
        XCTAssertNotNil(enteredAt)

        await orchestrator.stopSession()
        let stoppedPhase = await orchestrator.trainingStudioPhase
        XCTAssertEqual(stoppedPhase, .inactive)
    }

    func testReattachSessionRestoresLoRATrainingModeAndDualForward() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let ptyRunner = TrainingMockPTYRunner { handle in
            DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(10)) {
                handle.emitOutput("[COMFYCOLAB_STAGE:REPO_SYNC]\n[COMFYCOLAB_SESSION_META:mode=lora_training;engine=ai_toolkit;model_family=krea2;objective=realistic_skin_detail;dataset=training%2Fdatasets%2Fportrait_hd;trigger=sks_hero;autostop=0;grace=12;persist_hf=0]\n[COMFYCOLAB_STAGE:REATTACHED]\n[COMFYCOLAB_STAGE:READY]\n")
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
        XCTAssertEqual(activeMode.trainingConfig?.modelFamily, .krea2)
        XCTAssertEqual(activeMode.trainingConfig?.objective, .realisticSkinDetail)
        XCTAssertEqual(activeMode.trainingConfig?.datasetRelativePath, "training/datasets/portrait_hd")
        XCTAssertEqual(activeMode.trainingConfig?.triggerWord, "sks_hero")
        XCTAssertEqual(activeMode.trainingConfig?.autoStopOnComplete, false)
        XCTAssertEqual(activeMode.trainingConfig?.postCompleteGraceMinutes, 12)
        XCTAssertEqual(activeMode.trainingConfig?.persistHuggingFaceCache, false)
        XCTAssertEqual(telemetryPort, 8199)

        let sshArgs = ptyRunner.spawnedCommands.first?.arguments ?? []
        XCTAssertTrue(sshArgs.contains("127.0.0.1:8188:127.0.0.1:8188"))
        XCTAssertTrue(sshArgs.contains("127.0.0.1:8199:127.0.0.1:8199"))

        await orchestrator.stopSession()
    }

    // MARK: Auto caption

    func testAutoCaptionRequestEncodesSnakeCasePayload() throws {
        let request = AutoCaptionRequest(
            datasetRelPath: "training/datasets/portrait_hd",
            triggerWord: "sks hero",
            model: .florence2,
            overwrite: true
        )
        let data = try XCTUnwrap(request.encodedJSONString().data(using: .utf8))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["dataset_rel_path"] as? String, "training/datasets/portrait_hd")
        XCTAssertEqual(object["trigger_word"] as? String, "sks hero")
        XCTAssertEqual(object["model"] as? String, "florence2")
        XCTAssertEqual(object["overwrite"] as? Bool, true)
    }

    func testAutoCaptionJobResultParsesLastJSONLineAndReportsFailures() {
        let stdout = """
        INFO loading engine
        {"ok":true,"pid":4242,"model":"florence2","dataset_rel_path":"training/datasets/portrait_hd","total":12,"pending":8,"skipped":4,"status_file":"/tmp/comfycolab_caption_status.json"}
        """
        let result = AutoCaptionJobResult.parse(stdout: stdout)
        XCTAssertTrue(result.ok)
        XCTAssertEqual(result.pid, 4242)
        XCTAssertEqual(result.model, "florence2")
        XCTAssertEqual(result.datasetRelPath, "training/datasets/portrait_hd")
        XCTAssertEqual(result.total, 12)
        XCTAssertEqual(result.pending, 8)
        XCTAssertEqual(result.skipped, 4)
        XCTAssertEqual(result.statusFile, "/tmp/comfycolab_caption_status.json")

        let failure = AutoCaptionJobResult.parse(
            stdout: "noise\n{\"ok\":false,\"error\":\"Thư mục dataset chưa có ảnh.\",\"code\":\"dataset_empty\"}",
            stderr: ""
        )
        XCTAssertFalse(failure.ok)
        XCTAssertEqual(failure.code, "dataset_empty")
        XCTAssertEqual(failure.error, "Thư mục dataset chưa có ảnh.")

        let unparseable = AutoCaptionJobResult.parse(stdout: "", stderr: "ssh: connect failed")
        XCTAssertFalse(unparseable.ok)
        XCTAssertEqual(unparseable.error, "ssh: connect failed")
    }

    func testAutoCaptionCommandUsesStdinJSONAndDrivePath() {
        let command = SSHCommandBuilder.buildAutoCaptionPayload(
            driveDataPath: "/content/drive/MyDrive/ComfyUI_Data",
            engine: .aiToolkit
        )
        XCTAssertTrue(command.contains("comfycolab auto-caption --stdin-json"))
        XCTAssertTrue(command.contains("PYTHONPATH=\"$ENGINE_DIR\""))
        XCTAssertTrue(command.contains("/content/drive/MyDrive/ComfyUI_Data"))
        XCTAssertTrue(command.contains("--engine ai_toolkit"))
    }

    func testTelemetryServiceDecodesCaptionStatus() throws {
        let queueJSON = Data(#"""
        {
          "queue_running": [],
          "queue_pending": [],
          "training_status": {"state": "idle", "engine": "ai_toolkit", "active_job": null, "step": 0, "total_steps": 0, "last_exported_lora": null, "gpu_util_percent": 40.0},
          "caption_status": {"state": "running", "model": "florence2", "dataset_rel_path": "training/datasets/portrait_hd", "total": 10, "done": 4, "skipped": 1, "failed": 0, "current": "img_05.png"}
        }
        """#.utf8)

        let snap = try TelemetryService.decode(
            systemStatsData: Data("{\"system\":{},\"devices\":[]}".utf8),
            queueData: queueJSON,
            idleSeconds: 30
        )
        XCTAssertEqual(snap.trainingStatus?.state, .idle)
        XCTAssertEqual(snap.captionStatus?.state, .running)
        XCTAssertEqual(snap.captionStatus?.model, "florence2")
        XCTAssertEqual(snap.captionStatus?.datasetRelPath, "training/datasets/portrait_hd")
        XCTAssertEqual(snap.captionStatus?.done, 4)
        XCTAssertEqual(snap.captionStatus?.skipped, 1)
        XCTAssertEqual(snap.captionStatus?.total, 10)
        XCTAssertEqual(snap.captionStatus?.current, "img_05.png")
        XCTAssertEqual(snap.captionStatus?.progressRatio ?? 0, 0.4, accuracy: 0.0001)
        XCTAssertTrue(snap.hasActiveQueueWork)
    }

    @MainActor
    func testStartAutoCaptionWaitsForCompletionTelemetry() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let report = TrainingSetupReport.fixture(engine: .aiToolkit)
        let executor = StubTrainingControlMaster(outputJSON: #"{"ok":true,"pid":4242,"model":"florence2","dataset_rel_path":"training/datasets/portrait_hd","total":12,"pending":8,"skipped":4}"#)
        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlight,
            ptyRunner: TrainingMockPTYRunner { _ in },
            commandRunner: TrainingMockCommandRunner(),
            portProbe: TrainingMockPortProber(availablePorts: [8188, 8199]),
            sessionDiscovery: TrainingMockSessionDiscovery(sessions: []),
            healthProbe: TrainingMockHealthProbe(comfyReady: false, webReady: true),
            browserOpener: TrainingMockBrowserOpener(),
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false,
            controlMasterExecutor: executor
        )

        orchestrator.seedReadyStateForTesting(
            localPort: 8188,
            sessionMode: .loraTraining(LoRATrainingConfig(engine: .aiToolkit))
        )
        await orchestrator.setTrainingStudioPhaseForTesting(.awaitingConfiguration(report))
        await orchestrator.startAutoCaption(
            AutoCaptionRequest(
                datasetRelPath: "training/datasets/portrait_hd",
                triggerWord: "sks hero",
                model: .florence2
            )
        )

        XCTAssertTrue(
            executor.commands.contains { $0.contains("auto-caption --stdin-json") },
            executor.commands.joined(separator: "\n")
        )
        XCTAssertTrue(orchestrator.isAutoCaptionRunning)
        XCTAssertNil(orchestrator.autoCaptionError)

        let completed = TelemetrySnapshot(
            gpuName: "NVIDIA L4",
            vramUsedBytes: 1_000,
            vramTotalBytes: 24_000,
            ramUsedBytes: 8_000,
            ramTotalBytes: 32_000,
            queueRunningCount: 0,
            queuePendingCount: 0,
            idleSeconds: 5,
            captionStatus: CaptionStatusSnapshot(
                state: .completed,
                model: "florence2",
                datasetRelPath: "training/datasets/portrait_hd",
                total: 8,
                done: 8,
                skipped: 4,
                failed: 0
            )
        )
        orchestrator.applyTelemetrySnapshot(completed)

        XCTAssertFalse(orchestrator.isAutoCaptionRunning)
        XCTAssertEqual(
            orchestrator.autoCaptionNotice,
            String(format: AppStrings.text(.trainingCaptionDoneFormat, language: .vi), 8)
        )
    }

    @MainActor
    func testStartAutoCaptionSkipsWhenNothingPendingAndSurfacesErrors() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let report = TrainingSetupReport.fixture(engine: .aiToolkit)
        func makeOrchestrator(_ executor: StubTrainingControlMaster) async -> ColabOrchestrator {
            let orchestrator = await ColabOrchestrator(
                preFlightService: fixture.preFlight,
                ptyRunner: TrainingMockPTYRunner { _ in },
                commandRunner: TrainingMockCommandRunner(),
                portProbe: TrainingMockPortProber(availablePorts: [8188, 8199]),
                sessionDiscovery: TrainingMockSessionDiscovery(sessions: []),
                healthProbe: TrainingMockHealthProbe(comfyReady: false, webReady: true),
                browserOpener: TrainingMockBrowserOpener(),
                readinessPollIntervalSeconds: 0.01,
                autoOpenBrowserOnReady: false,
                controlMasterExecutor: executor
            )
            orchestrator.seedReadyStateForTesting(
                localPort: 8188,
                sessionMode: .loraTraining(LoRATrainingConfig(engine: .aiToolkit))
            )
            await orchestrator.setTrainingStudioPhaseForTesting(.awaitingConfiguration(report))
            return orchestrator
        }

        let noPending = await makeOrchestrator(
            StubTrainingControlMaster(outputJSON: #"{"ok":true,"pending":0,"total":12,"skipped":12,"message":"Tất cả ảnh đã có caption .txt (bật ghi đè để tạo lại)."}"#)
        )
        await noPending.startAutoCaption(
            AutoCaptionRequest(datasetRelPath: "training/datasets/portrait_hd", triggerWord: "sks hero", model: .trigger)
        )
        XCTAssertFalse(noPending.isAutoCaptionRunning)
        XCTAssertNil(noPending.autoCaptionError)
        XCTAssertEqual(noPending.autoCaptionNotice, AppStrings.text(.trainingCaptionNonePending, language: .vi))

        let failing = await makeOrchestrator(
            StubTrainingControlMaster(outputJSON: #"{"ok":false,"error":"Thư mục dataset chưa có ảnh.","code":"dataset_empty"}"#)
        )
        await failing.startAutoCaption(
            AutoCaptionRequest(datasetRelPath: "training/datasets/portrait_hd", triggerWord: "sks hero", model: .trigger)
        )
        XCTAssertEqual(failing.autoCaptionError, "Thư mục dataset chưa có ảnh.")
        XCTAssertFalse(failing.isAutoCaptionRunning)
    }

    func testTrainingJobDraftUpdateReportPreservesManualEditsAndUnlocksValidation() {
        let initial = TrainingSetupReport.fixture(datasets: [
            .init(path: "empty_set", imageCount: 0, captionCount: 0),
        ])
        var draft = TrainingJobDraft(config: LoRATrainingConfig(), report: initial)
        draft.runName = "custom_run"
        draft.rank = 64
        draft.alpha = 32
        draft.steps = 2000
        draft.triggerWord = "sks_custom"
        draft.autoStopOnComplete = false
        draft.postCompleteGraceMinutes = 15

        guard case .invalid(.emptyDataset) = draft.validation else {
            return XCTFail("expected emptyDataset before upload")
        }

        let refreshed = TrainingSetupReport.fixture(datasets: [
            .init(path: "empty_set", imageCount: 6, captionCount: 6),
        ])
        draft.updateReport(refreshed)

        XCTAssertEqual(draft.runName, "custom_run")
        XCTAssertEqual(draft.rank, 64)
        XCTAssertEqual(draft.alpha, 32)
        XCTAssertEqual(draft.steps, 2000)
        XCTAssertEqual(draft.triggerWord, "sks_custom")
        XCTAssertFalse(draft.autoStopOnComplete)
        XCTAssertEqual(draft.postCompleteGraceMinutes, 15)

        guard case .valid(let params) = draft.validation else {
            return XCTFail("expected valid after dataset populated")
        }
        XCTAssertFalse(params.autoStopOnComplete)
        XCTAssertEqual(params.postCompleteGraceMinutes, 15)
    }

    func testTrainingJobDraftValidatesAutoStopGraceMinutesAndEncodesParams() {
        let report = TrainingSetupReport.fixture(datasets: [
            .init(path: "portrait_hd", imageCount: 8, captionCount: 8),
        ])
        var draft = TrainingJobDraft(config: LoRATrainingConfig(), report: report)
        draft.runName = "grace_test"
        draft.autoStopOnComplete = true
        draft.postCompleteGraceMinutes = 0
        guard case .invalid(.invalidNumbers) = draft.validation else {
            return XCTFail("expected invalidNumbers when grace <= 0 and autoStop enabled")
        }

        draft.postCompleteGraceMinutes = 12
        guard case .valid(let params) = draft.validation else {
            return XCTFail("expected valid params")
        }
        let jsonObj = params.jsonObject()
        XCTAssertEqual(jsonObj["auto_stop_on_complete"] as? Bool, true)
        XCTAssertEqual(jsonObj["post_complete_grace_minutes"] as? Int, 12)
    }

    @MainActor
    func testStartTrainingJobPropagatesAutoStopAndGraceToActiveSessionMode() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let report = TrainingSetupReport.fixture(engine: .aiToolkit)
        let executor = StubTrainingControlMaster(outputJSON: #"{"ok":true,"run_name":"manual_auto","pid":5151}"#)
        let orchestrator = ColabOrchestrator(
            preFlightService: fixture.preFlight,
            ptyRunner: TrainingMockPTYRunner { _ in },
            commandRunner: TrainingMockCommandRunner(),
            portProbe: TrainingMockPortProber(availablePorts: [8188, 8199]),
            sessionDiscovery: TrainingMockSessionDiscovery(sessions: []),
            healthProbe: TrainingMockHealthProbe(comfyReady: false, webReady: true),
            browserOpener: TrainingMockBrowserOpener(),
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false,
            controlMasterExecutor: executor
        )

        orchestrator.seedReadyStateForTesting(
            localPort: 8188,
            sessionMode: .loraTraining(LoRATrainingConfig(engine: .aiToolkit, autoStopOnComplete: true, postCompleteGraceMinutes: 5))
        )
        orchestrator.setTrainingStudioPhaseForTesting(.awaitingConfiguration(report))

        await orchestrator.startTrainingJob(TrainingJobRequest(
            mode: "manual",
            templateID: nil,
            engine: .kohyaSS,
            params: .init(
                modelFamily: .sdxl,
                objective: .characterConsistency,
                datasetRelativePath: "training/datasets/portrait_hd",
                triggerWord: "sks_hero",
                runName: "manual_auto",
                rank: 16,
                alpha: 8,
                learningRate: "1e-4",
                steps: 600,
                resolutionOrFrames: "1024",
                persistHuggingFaceCache: true,
                autoStopOnComplete: false,
                postCompleteGraceMinutes: 18
            )
        ))

        let cfg = orchestrator.activeSessionMode.trainingConfig
        XCTAssertEqual(cfg?.engine, .kohyaSS)
        XCTAssertEqual(cfg?.modelFamily, .sdxl)
        XCTAssertEqual(cfg?.autoStopOnComplete, false)
        XCTAssertEqual(cfg?.postCompleteGraceMinutes, 18)
    }

    @MainActor
    func testProcessTrainingGuardTelemetryPreservesPartialCaptionError() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let report = TrainingSetupReport.fixture(engine: .aiToolkit)
        let executor = StubTrainingControlMaster(outputJSON: #"{"ok":true,"pid":4242,"model":"florence2","dataset_rel_path":"training/datasets/portrait_hd","total":2,"pending":2,"skipped":0}"#)
        let orchestrator = ColabOrchestrator(
            preFlightService: fixture.preFlight,
            ptyRunner: TrainingMockPTYRunner { _ in },
            commandRunner: TrainingMockCommandRunner(),
            portProbe: TrainingMockPortProber(availablePorts: [8188, 8199]),
            sessionDiscovery: TrainingMockSessionDiscovery(sessions: []),
            healthProbe: TrainingMockHealthProbe(comfyReady: false, webReady: true),
            browserOpener: TrainingMockBrowserOpener(),
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false,
            controlMasterExecutor: executor
        )
        orchestrator.seedReadyStateForTesting(
            localPort: 8188,
            sessionMode: .loraTraining(LoRATrainingConfig(engine: .aiToolkit))
        )
        orchestrator.setTrainingStudioPhaseForTesting(.awaitingConfiguration(report))
        await orchestrator.startAutoCaption(
            AutoCaptionRequest(datasetRelPath: "training/datasets/portrait_hd", triggerWord: "sks", model: .florence2)
        )

        let partial = TelemetrySnapshot(
            gpuName: "NVIDIA L4",
            vramUsedBytes: 1_000,
            vramTotalBytes: 24_000,
            ramUsedBytes: 8_000,
            ramTotalBytes: 32_000,
            queueRunningCount: 0,
            queuePendingCount: 0,
            idleSeconds: 5,
            captionStatus: CaptionStatusSnapshot(
                state: .completed,
                model: "florence2",
                datasetRelPath: "training/datasets/portrait_hd",
                total: 2,
                done: 1,
                skipped: 0,
                failed: 1,
                error: "bad.png: corrupt image"
            )
        )
        orchestrator.applyTelemetrySnapshot(partial)
        XCTAssertEqual(orchestrator.autoCaptionError, "bad.png: corrupt image")
    }
}
