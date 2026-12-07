import Foundation

/// Action emitted by `IdleWatchdog` after advancing the idle timer.
public enum WatchdogAction: Equatable, Sendable {
    case none
    case sendPreStopWarning(remainingSeconds: TimeInterval)
    case triggerAutoStop
}

/// Tracks idle GPU duration when ComfyUI has no active/queued prompts, pausing during reconnects.
@MainActor
public final class IdleWatchdog: IdleWatchdogMonitoring {
    nonisolated public static let defaultWarningLeadSeconds: TimeInterval = 120

    public let warningLeadSeconds: TimeInterval

    public private(set) var idleSeconds: TimeInterval = 0
    public private(set) var isPaused: Bool = false

    private var configuredLimitMinutes: Int = AppSettings.defaultIdleStopMinutes
    private var onWarning: (@MainActor (TimeInterval) -> Void)?
    private var onTimeout: (@MainActor () -> Void)?
    private var lastSnapshotTimestamp: Date?
    private var didSendWarning: Bool = false
    private var didTriggerStop: Bool = false

    public init(warningLeadSeconds: TimeInterval = IdleWatchdog.defaultWarningLeadSeconds) {
        self.warningLeadSeconds = max(0, warningLeadSeconds)
    }

    public func configure(
        idleStopMinutes: Int,
        onWarning: @escaping @MainActor (TimeInterval) -> Void,
        onTimeout: @escaping @MainActor () -> Void
    ) {
        configuredLimitMinutes = max(0, idleStopMinutes)
        self.onWarning = onWarning
        self.onTimeout = onTimeout
        reset()
    }

    /// Updates the idle stop threshold without clearing accumulated idle time.
    public func updateLimitMinutes(_ minutes: Int) {
        let clamped = max(0, minutes)
        configuredLimitMinutes = clamped
        guard clamped > 0 else {
            clearIdleProgress()
            return
        }

        guard !isPaused else {
            let limitSeconds = TimeInterval(clamped) * 60.0
            if idleSeconds < limitSeconds {
                didTriggerStop = false
                if (limitSeconds - idleSeconds) > warningLeadSeconds {
                    didSendWarning = false
                }
            }
            return
        }

        dispatchAction(evaluateCurrentThreshold(limitMinutes: clamped))
    }

    /// Pauses idle accumulation (e.g. during tunnel disconnect/reconnect).
    public func pause() {
        isPaused = true
    }

    /// Resumes idle accumulation after reconnect completes without counting the offline gap.
    public func resume() {
        isPaused = false
        lastSnapshotTimestamp = nil
    }

    /// Resets accumulated idle time and one-shot warning/stop latches.
    public func reset() {
        idleSeconds = 0
        isPaused = false
        lastSnapshotTimestamp = nil
        didSendWarning = false
        didTriggerStop = false
    }

    /// Consumes a live `TelemetrySnapshot` from `ColabOrchestrator`, pausing when reconnecting.
    public func recordSnapshot(_ snapshot: TelemetrySnapshot, isReconnecting: Bool) {
        let now = snapshot.fetchedAt
        let delta: TimeInterval
        if let previous = lastSnapshotTimestamp {
            delta = max(0, now.timeIntervalSince(previous))
        } else {
            delta = 0
        }
        lastSnapshotTimestamp = now

        let action = step(
            queueActive: snapshot.hasActiveQueueWork,
            isConnected: !isReconnecting,
            deltaSeconds: delta,
            limitMinutes: configuredLimitMinutes
        )

        dispatchAction(action)
    }

    /// Pure step transition advancing idle state for `deltaSeconds`.
    @discardableResult
    public func step(
        queueActive: Bool,
        isConnected: Bool,
        deltaSeconds: TimeInterval,
        limitMinutes: Int
    ) -> WatchdogAction {
        guard limitMinutes > 0 else {
            clearIdleProgress()
            return .none
        }

        if queueActive {
            clearIdleProgress()
            return .none
        }

        guard isConnected, !isPaused else {
            return .none
        }

        idleSeconds += max(0, deltaSeconds)
        return evaluateCurrentThreshold(limitMinutes: limitMinutes)
    }

    private func evaluateCurrentThreshold(limitMinutes: Int) -> WatchdogAction {
        let limitSeconds = TimeInterval(limitMinutes) * 60.0

        if idleSeconds >= limitSeconds {
            guard !didTriggerStop else {
                return .none
            }
            didTriggerStop = true
            return .triggerAutoStop
        }

        didTriggerStop = false
        let remaining = limitSeconds - idleSeconds
        if remaining <= warningLeadSeconds {
            guard !didSendWarning else {
                return .none
            }
            didSendWarning = true
            return .sendPreStopWarning(remainingSeconds: remaining)
        }

        didSendWarning = false
        return .none
    }

    private func dispatchAction(_ action: WatchdogAction) {
        switch action {
        case .none:
            break
        case .sendPreStopWarning(let remainingSeconds):
            onWarning?(remainingSeconds)
        case .triggerAutoStop:
            onTimeout?()
        }
    }

    private func clearIdleProgress() {
        idleSeconds = 0
        didSendWarning = false
        didTriggerStop = false
    }
}
