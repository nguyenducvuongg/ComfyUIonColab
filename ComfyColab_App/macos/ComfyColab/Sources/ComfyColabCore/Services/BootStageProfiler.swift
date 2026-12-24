import Foundation

/// Elapsed duration captured for a single remote bootstrap stage.
public struct BootStageTiming: Equatable, Identifiable, Codable, Sendable {
    public let stage: BootstrapStage
    public let durationSeconds: TimeInterval

    public var id: String { stage.rawValue }

    public init(stage: BootstrapStage, durationSeconds: TimeInterval) {
        self.stage = stage
        self.durationSeconds = max(0, durationSeconds)
    }
}

/// Records real-time stage transitions during remote bootstrap to surface bottleneck durations in UI.
public struct BootStageProfiler: Sendable {
    private var sessionStart: Date?
    private var currentStage: BootstrapStage?
    private var currentStageStart: Date?
    private var completedTimings: [BootStageTiming] = []
    public private(set) var totalBootSeconds: TimeInterval?

    public init() {}

    public var timings: [BootStageTiming] {
        completedTimings
    }

    public mutating func reset() {
        sessionStart = nil
        currentStage = nil
        currentStageStart = nil
        completedTimings.removeAll()
        totalBootSeconds = nil
    }

    public mutating func beginSession(initialStage: BootstrapStage = .REPO_SYNC, at now: Date = Date()) {
        reset()
        sessionStart = now
        currentStage = initialStage
        currentStageStart = now
    }

    public mutating func recordStage(_ stage: BootstrapStage, at now: Date = Date()) {
        if sessionStart == nil {
            beginSession(initialStage: stage, at: now)
            return
        }
        guard currentStage != stage else { return }
        closeCurrentStage(at: now)
        currentStage = stage
        currentStageStart = now
    }

    public mutating func complete(at now: Date = Date()) {
        closeCurrentStage(at: now)
        if let start = sessionStart {
            totalBootSeconds = max(0, now.timeIntervalSince(start))
        }
        currentStage = nil
        currentStageStart = nil
    }

    private mutating func closeCurrentStage(at now: Date) {
        guard let stage = currentStage, let stageStart = currentStageStart else { return }
        let elapsed = max(0, now.timeIntervalSince(stageStart))
        if let existingIndex = completedTimings.firstIndex(where: { $0.stage == stage }) {
            let combined = completedTimings[existingIndex].durationSeconds + elapsed
            completedTimings[existingIndex] = BootStageTiming(stage: stage, durationSeconds: combined)
        } else {
            completedTimings.append(BootStageTiming(stage: stage, durationSeconds: elapsed))
        }
    }
}
