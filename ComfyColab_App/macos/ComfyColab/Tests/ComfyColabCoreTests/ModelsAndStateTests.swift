import XCTest
@testable import ComfyColabCore

final class ModelsAndStateTests: XCTestCase {
    func testAppSettingsDefaultsAndValidation() throws {
        let settings = AppSettings.default
        XCTAssertEqual(settings.sessionName, "comfy-app")
        XCTAssertEqual(settings.driveDataPath, "/content/drive/MyDrive/ComfyUI_Data")
        XCTAssertEqual(settings.preferredLocalPort, 8188)
        XCTAssertEqual(settings.idleStopMinutes, 20)
        XCTAssertTrue(settings.updateNodes)
        XCTAssertTrue(settings.installVideoNodes)
        XCTAssertTrue(settings.useDriveBackup)
        XCTAssertTrue(settings.enableOutputToInputSync)
        XCTAssertFalse(settings.installComfyReel)
        XCTAssertFalse(settings.enableTailscaleHybrid)
        XCTAssertEqual(settings.tailscaleHostname, "colab-comfy")
        XCTAssertTrue(settings.preferTailscaleWorkspaceURL)
        XCTAssertEqual(settings.openMode, .externalBrowser)
        XCTAssertEqual(settings.language, .vi)
        XCTAssertEqual(settings.extraArgs, "")

        let legacyJSON = Data(#"{"sessionName":"comfy-app","driveDataPath":"/content/drive/MyDrive/ComfyUI_Data","preferredLocalPort":8188,"idleStopMinutes":20,"updateNodes":true,"installVideoNodes":true,"useDriveBackup":true,"enableOutputToInputSync":true,"openMode":"externalBrowser","language":"vi"}"#.utf8)
        let decodedLegacy = try JSONDecoder().decode(AppSettings.self, from: legacyJSON)
        XCTAssertEqual(decodedLegacy.extraArgs, "")
        XCTAssertFalse(decodedLegacy.installComfyReel)
        XCTAssertFalse(decodedLegacy.enableTailscaleHybrid)
        XCTAssertEqual(decodedLegacy.tailscaleHostname, "colab-comfy")
        XCTAssertTrue(decodedLegacy.preferTailscaleWorkspaceURL)

        XCTAssertTrue(AppSettings.isValidSessionName("comfy-app"))
        XCTAssertTrue(AppSettings.isValidSessionName("a1"))
        XCTAssertFalse(AppSettings.isValidSessionName("a"))
        XCTAssertFalse(AppSettings.isValidSessionName("-bad"))
        XCTAssertFalse(AppSettings.isValidSessionName("bad session!"))
        XCTAssertFalse(AppSettings.isValidSessionName(String(repeating: "a", count: 33)))
        XCTAssertTrue(AppSettings.isValidTailscaleHostname("studio-gpu"))
        XCTAssertFalse(AppSettings.isValidTailscaleHostname("-bad-host"))

        let keyStore = InMemoryTailscaleAuthKeyStore()
        XCTAssertFalse(keyStore.hasAuthKey())
        try keyStore.saveAuthKey("  tskey-auth-demo-123  ")
        XCTAssertTrue(keyStore.hasAuthKey())
        XCTAssertEqual(keyStore.loadAuthKey(), "tskey-auth-demo-123")
        try keyStore.deleteAuthKey()
        XCTAssertFalse(keyStore.hasAuthKey())
        XCTAssertNil(keyStore.loadAuthKey())

        XCTAssertTrue(AppSettings.isValidDriveDataPath("/content/drive/MyDrive/ComfyUI_Data"))
        XCTAssertFalse(AppSettings.isValidDriveDataPath("relative/path"))
        XCTAssertFalse(AppSettings.isValidDriveDataPath("/"))

        XCTAssertTrue(AppSettings.isValidLocalPort(8188))
        XCTAssertFalse(AppSettings.isValidLocalPort(80))
        XCTAssertFalse(AppSettings.isValidLocalPort(70000))
        XCTAssertEqual(settings.localPortProbeRange, 8188...8199)

        XCTAssertTrue(AppSettings.isValidIdleStopMinutes(0))
        XCTAssertTrue(AppSettings.isValidIdleStopMinutes(5))
        XCTAssertTrue(AppSettings.isValidIdleStopMinutes(240))
        XCTAssertFalse(AppSettings.isValidIdleStopMinutes(3))
        XCTAssertFalse(AppSettings.isValidIdleStopMinutes(241))
    }

    func testGPUConfigColabArgumentsAndLocalizationParity() {
        let defaultConfig = GPUConfig.default
        XCTAssertEqual(defaultConfig.gpuType, .t4)
        XCTAssertFalse(defaultConfig.highMem)
        XCTAssertEqual(defaultConfig.newCommandArguments(sessionName: "comfy-app"), ["new", "-s", "comfy-app", "--gpu", "T4"])

        let config = GPUConfig(gpuType: .a100, highMem: true)
        XCTAssertEqual(config.newCommandArguments(sessionName: "comfy-app"), ["new", "-s", "comfy-app", "--gpu", "A100", "--high-mem"])
        XCTAssertTrue(config.effectiveHighMem)
        XCTAssertEqual(GPUType.allCases.map(\.rawValue), ["T4", "L4", "G4", "A100", "H100"])

        // Single-shape GPUs omit `--high-mem` and do not inflate CU estimates when highMem is toggled.
        XCTAssertTrue(GPUType.t4.supportsHighMem)
        XCTAssertTrue(GPUType.a100.supportsHighMem)
        XCTAssertFalse(GPUType.l4.supportsHighMem)
        XCTAssertFalse(GPUType.g4.supportsHighMem)
        XCTAssertFalse(GPUType.h100.supportsHighMem)

        XCTAssertEqual(GPUType.h100.fallbackGPU, .a100)
        XCTAssertEqual(GPUType.a100.fallbackGPU, .l4)
        XCTAssertEqual(GPUType.l4.fallbackGPU, .t4)
        XCTAssertEqual(GPUType.g4.fallbackGPU, .t4)
        XCTAssertNil(GPUType.t4.fallbackGPU)

        let l4HighMem = GPUConfig(gpuType: .l4, highMem: true)
        XCTAssertFalse(l4HighMem.effectiveHighMem)
        XCTAssertEqual(l4HighMem.newCommandArguments(sessionName: "comfy-app"), ["new", "-s", "comfy-app", "--gpu", "L4"])

        let h100HighMem = GPUConfig(gpuType: .h100, highMem: true)
        XCTAssertFalse(h100HighMem.effectiveHighMem)
        XCTAssertEqual(h100HighMem.newCommandArguments(sessionName: "comfy-app"), ["new", "-s", "comfy-app", "--gpu", "H100"])

        XCTAssertEqual(
            GPUType.l4.estimatedComputeUnitsPerHour(highMem: true),
            GPUType.l4.estimatedComputeUnitsPerHour(highMem: false),
            accuracy: 0.0001
        )
        XCTAssertEqual(
            GPUType.h100.estimatedComputeUnitsPerHour(highMem: true),
            GPUType.h100.estimatedComputeUnitsPerHour(highMem: false),
            accuracy: 0.0001
        )

        XCTAssertEqual(BootstrapStage.REPO_SYNC.progress, 0.10, accuracy: 0.001)
        XCTAssertEqual(BootstrapStage.DRIVE_CHECK.progress, 0.20, accuracy: 0.001)
        XCTAssertEqual(BootstrapStage.COMFY_CORE.progress, 0.35, accuracy: 0.001)
        XCTAssertEqual(BootstrapStage.SYMLINKS.progress, 0.50, accuracy: 0.001)
        XCTAssertEqual(BootstrapStage.PATCHES.progress, 0.60, accuracy: 0.001)
        XCTAssertEqual(BootstrapStage.CUSTOM_NODES.progress, 0.75, accuracy: 0.001)
        XCTAssertEqual(BootstrapStage.LAUNCHING.progress, 0.90, accuracy: 0.001)
        XCTAssertEqual(BootstrapStage.READY.progress, 1.00, accuracy: 0.001)

        for key in AppStringKey.allCases {
            XCTAssertFalse(AppStrings.text(key, language: .vi).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(AppStrings.text(key, language: .en).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    func testAppStateAndErrors() {
        let state: AppState = .waitingForDriveAuth(
            authURL: URL(string: "https://accounts.google.com/o/oauth2/auth"),
            promptKind: .pressEnter,
            deadline: Date(timeIntervalSince1970: 1000)
        )
        XCTAssertEqual(
            state,
            .waitingForDriveAuth(
                authURL: URL(string: "https://accounts.google.com/o/oauth2/auth"),
                promptKind: .pressEnter,
                deadline: Date(timeIntervalSince1970: 1000)
            )
        )

        let errors: [AppError] = [
            .cliMissing,
            .sshKeyGenerationFailed(detail: "permission denied"),
            .colabAuthFailed(detail: "invalid code"),
            .driveMountTimeout,
            .gpuUnavailable(gpu: .h100, detail: "no capacity"),
            .freeTierRestricted(detail: "paid tier required"),
            .sshConcurrencyLimit429,
            .localPortBusy(range: 8188...8199),
            .bootstrapFailed(detail: "exit 1"),
            .unknown(detail: "boom")
        ]
        for err in errors {
            XCTAssertFalse(err.localizedMessage(language: .vi).isEmpty)
            XCTAssertFalse(err.localizedMessage(language: .en).isEmpty)
            XCTAssertNotNil(err.errorDescription)
        }

        let noRemoteRuntimeStates: [AppState] = [
            .idle,
            .preFlight,
            .waitingForColabAuth(authURL: nil),
            .provisioning(gpu: .default),
            .stopping,
            .error(.cliMissing)
        ]
        for s in noRemoteRuntimeStates {
            XCTAssertFalse(s.hasRemoteRuntime, "Expected hasRemoteRuntime == false for \(s)")
        }

        let activeRemoteRuntimeStates: [AppState] = [
            .waitingForDriveAuth(authURL: nil, promptKind: .pressEnter, deadline: Date()),
            .bootstrapping(stage: .REPO_SYNC, progress: 0.25),
            .ready(localURL: URL(string: "http://127.0.0.1:8188")!),
            .reconnecting(attempt: 1, maxAttempts: 5)
        ]
        for s in activeRemoteRuntimeStates {
            XCTAssertTrue(s.hasRemoteRuntime, "Expected hasRemoteRuntime == true for \(s)")
        }
    }

    func testAllLocalizedAppStringsNonEmpty() {
        for key in AppStringKey.allCases {
            XCTAssertFalse(
                AppStrings.text(key, language: .vi).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                "Missing Vietnamese string for \(key)"
            )
            XCTAssertFalse(
                AppStrings.text(key, language: .en).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                "Missing English string for \(key)"
            )
        }
    }

    func testTelemetryAndDownloadRequestValidation() {
        let activeSnapshot = TelemetrySnapshot(
            gpuName: "",
            vramUsedBytes: -10,
            vramTotalBytes: 16_000,
            ramUsedBytes: 4_000,
            ramTotalBytes: 32_000,
            queueRunningCount: 1,
            queuePendingCount: 2,
            idleSeconds: 120,
            fetchedAt: Date(timeIntervalSince1970: 2000)
        )
        XCTAssertEqual(activeSnapshot.gpuName, "Colab GPU")
        XCTAssertEqual(activeSnapshot.vramUsedBytes, 0)
        XCTAssertEqual(activeSnapshot.idleSeconds, 0)
        XCTAssertTrue(activeSnapshot.hasActiveQueueWork)

        let record = ColabSessionRecord(id: "comfy-app", gpu: "T4", status: "running", source: .cli)
        XCTAssertEqual(record.name, "comfy-app")

        let validSingle = ModelDownloadRequest(
            mode: .single,
            url: "https://huggingface.co/model/resolve/main/model.safetensors",
            folder: "checkpoints",
            customFilename: "my_model.safetensors",
            skipExisting: true
        )
        XCTAssertTrue(validSingle.isValid)

        let invalidFilename = ModelDownloadRequest(
            mode: .single,
            url: "https://example.com/model.safetensors",
            folder: "checkpoints",
            customFilename: "sub/dir.safetensors"
        )
        XCTAssertFalse(invalidFilename.isValid)

        let invalidUrl = ModelDownloadRequest(
            mode: .single,
            url: "ftp://example.com/model.safetensors",
            folder: "checkpoints"
        )
        XCTAssertFalse(invalidUrl.isValid)

        let validBatch = ModelDownloadRequest(
            mode: .batch,
            batchText: "[loras]\nhttps://example.com/a.safetensors"
        )
        XCTAssertTrue(validBatch.isValid)

        XCTAssertEqual(ModelDownloadRequest.canonicalFolders.count, 37)
        XCTAssertTrue(ModelDownloadRequest.canonicalFolders.contains("checkpoints"))
        XCTAssertTrue(ModelDownloadRequest.canonicalFolders.contains("SEEDVR2"))
        XCTAssertTrue(ModelDownloadRequest.canonicalFolders.contains("ltx_video"))

        let pipeBatch = """
        loras | https://example.com/a.safetensors | my_lora.safetensors
        models/vae | https://example.com/ae.safetensors
        """
        XCTAssertEqual(ModelDownloadRequest.validBatchEntryCount(in: pipeBatch), 2)
        let normalizedPipe = ModelDownloadRequest.normalizedBatchText(pipeBatch)
        XCTAssertEqual(
            normalizedPipe,
            "[loras]\nhttps://example.com/a.safetensors | my_lora.safetensors\n[models/vae]\nhttps://example.com/ae.safetensors"
        )

        let downloadErrors: [ModelDownloadError] = [
            .sessionNotReady,
            .controlSocketUnavailable,
            .downloadAlreadyInProgress,
            .invalidRequest,
            .cancelled,
            .commandFailed(exitCode: 1, detail: "aria2c error")
        ]
        for err in downloadErrors {
            XCTAssertFalse(err.localizedMessage(language: .vi).isEmpty)
            XCTAssertFalse(err.localizedMessage(language: .en).isEmpty)
            XCTAssertNotNil(err.errorDescription)
        }
    }
}
