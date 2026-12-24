import Foundation
import XCTest
@testable import ComfyColabCore

final class BootStageProfilerTests: XCTestCase {
    func testRecordsPerStageDurationsAndTotalBootSeconds() {
        var profiler = BootStageProfiler()
        let t0 = Date(timeIntervalSince1970: 1_000)
        profiler.beginSession(initialStage: .REPO_SYNC, at: t0)
        profiler.recordStage(.DRIVE_CHECK, at: t0.addingTimeInterval(4.5))
        profiler.recordStage(.CUSTOM_NODES, at: t0.addingTimeInterval(12.0))
        profiler.recordStage(.CUSTOM_NODES, at: t0.addingTimeInterval(15.0)) // Duplicate signal ignored
        profiler.recordStage(.LAUNCHING, at: t0.addingTimeInterval(32.0))
        profiler.complete(at: t0.addingTimeInterval(40.0))

        XCTAssertEqual(profiler.timings.map(\.stage), [.REPO_SYNC, .DRIVE_CHECK, .CUSTOM_NODES, .LAUNCHING])
        XCTAssertEqual(profiler.timings[0].durationSeconds, 4.5, accuracy: 0.001)
        XCTAssertEqual(profiler.timings[1].durationSeconds, 7.5, accuracy: 0.001)
        XCTAssertEqual(profiler.timings[2].durationSeconds, 20.0, accuracy: 0.001)
        XCTAssertEqual(profiler.timings[3].durationSeconds, 8.0, accuracy: 0.001)
        XCTAssertEqual(profiler.totalBootSeconds ?? 0, 40.0, accuracy: 0.001)

        profiler.reset()
        XCTAssertTrue(profiler.timings.isEmpty)
        XCTAssertNil(profiler.totalBootSeconds)
    }
}
