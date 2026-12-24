import Foundation
import XCTest
@testable import ComfyColabCore

final class OptimizationAdvisorTests: XCTestCase {
    func testBootProfilesAndVRAMPresetsAndStorageHealthDecoding() throws {
        let fast = BootProfile.fast.applying(to: .default)
        XCTAssertFalse(fast.updateNodes)
        XCTAssertFalse(fast.installVideoNodes)
        XCTAssertTrue(fast.useDriveBackup)
        XCTAssertFalse(fast.installComfyReel)
        XCTAssertEqual(BootProfile.inferred(from: fast), .fast)

        let full = BootProfile.full.applying(to: .default)
        XCTAssertTrue(full.installComfyReel)
        XCTAssertEqual(BootProfile.inferred(from: full), .full)

        XCTAssertEqual(VRAMOptimizationPreset.auto.resolvedComfyArgs(for: .t4), ["--lowvram"])
        XCTAssertEqual(VRAMOptimizationPreset.auto.resolvedComfyArgs(for: .l4), ["--normalvram"])
        XCTAssertEqual(VRAMOptimizationPreset.auto.resolvedComfyArgs(for: .a100), ["--highvram", "--bf16-unet"])
        XCTAssertEqual(VRAMOptimizationPreset.manual.resolvedComfyArgs(for: .a100), [])

        XCTAssertFalse(GPUType.t4.supportsSageAttention)
        XCTAssertTrue(GPUType.l4.supportsSageAttention)
        XCTAssertTrue(GPUType.a100.supportsSageAttention)
        XCTAssertGreaterThan(GPUType.a100.estimatedComputeUnitsPerHour(highMem: true), GPUType.a100.estimatedComputeUnitsPerHour(highMem: false))

        let storageJSON = Data(#"{"storage":{"drive_free_bytes":1000000000,"drive_total_bytes":15000000000,"nvme_free_bytes":40000000000,"nvme_total_bytes":100000000000,"reclaimable_junk_count":7,"reclaimable_junk_bytes":80000000}}"#.utf8)
        let decodedStorage = ColabOrchestrator.decodeStorageHealth(from: storageJSON)
        XCTAssertNotNil(decodedStorage)
        XCTAssertEqual(decodedStorage?.reclaimableJunkCount, 7)
        XCTAssertEqual(decodedStorage?.reclaimableJunkBytes, 80_000_000)
    }

    func testAdvisorPrioritizesHighImpactWarningsAndCapsAtThreeHints() {
        var settings = AppSettings.default
        settings.idleStopMinutes = 0
        settings.bootProfile = .balanced
        settings.vramPreset = .auto

        let usage = ColabComputeUsage(balance: 4.5, usageRatePerHour: 11.77, activeAssignments: 1)
        let telemetry = TelemetrySnapshot(
            gpuName: "NVIDIA A100-SXM4-40GB",
            vramUsedBytes: 38_000_000_000,
            vramTotalBytes: 40_000_000_000,
            ramUsedBytes: 10_000_000_000,
            ramTotalBytes: 80_000_000_000,
            queueRunningCount: 1,
            queuePendingCount: 0,
            idleSeconds: 0
        )
        let storage = StorageHealthSnapshot(
            driveFreeBytes: 2_000_000_000,
            driveTotalBytes: 15_000_000_000,
            nvmeFreeBytes: 20_000_000_000,
            nvmeTotalBytes: 100_000_000_000,
            reclaimableJunkCount: 10,
            reclaimableJunkBytes: 120_000_000
        )
        let timings = [BootStageTiming(stage: .CUSTOM_NODES, durationSeconds: 65)]

        let hints = OptimizationAdvisor.evaluate(
            gpu: GPUConfig(gpuType: .a100, highMem: false),
            settings: settings,
            computeUsage: usage,
            telemetry: telemetry,
            storage: storage,
            bootTimings: timings,
            isSessionReady: true,
            language: .en
        )

        XCTAssertEqual(hints.count, 3)
        XCTAssertEqual(hints[0].id, "low-cu-balance")
        XCTAssertEqual(hints[0].action, .switchGPUType(.t4))
        XCTAssertEqual(hints[1].id, "high-burn-watchdog-off")
        XCTAssertEqual(hints[1].action, .enableIdleWatchdog(minutes: 15))
        XCTAssertEqual(hints[2].id, "high-vram-pressure")
        XCTAssertEqual(hints[2].action, .applyVRAMPreset(.lowVRAM))
    }

    func testSSHCommandBuilderMergesVRAMPresetWithoutDuplicatingExplicitFlags() {
        var settings = AppSettings.default
        settings.extraArgs = "--preview-method auto --highvram"
        settings.vramPreset = .auto
        settings.enableSageAttention = true

        // T4 auto would normally inject --lowvram, but explicit --highvram must take precedence without duplication.
        let mergedT4 = SSHCommandBuilder.mergedExtraArgs(settings: settings, gpuType: .t4)
        XCTAssertEqual(mergedT4, "--preview-method auto --highvram")

        let a100Cmd = SSHCommandBuilder.buildRemoteBootstrapShellCommand(
            settings: AppSettings.default,
            gpuType: .a100
        )
        XCTAssertTrue(a100Cmd.contains("--enable-sageattention 1"))
        XCTAssertTrue(a100Cmd.contains("--highvram"))
        XCTAssertTrue(a100Cmd.contains("--bf16-unet"))

        let t4Cmd = SSHCommandBuilder.buildRemoteBootstrapShellCommand(
            settings: AppSettings.default,
            gpuType: .t4
        )
        XCTAssertTrue(t4Cmd.contains("--enable-sageattention 0"))
        XCTAssertTrue(t4Cmd.contains("--lowvram"))
    }
}
