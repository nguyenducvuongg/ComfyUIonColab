import Foundation

extension ColabOrchestrator {
    /// Updates the dataset folder used when launching LoRA Training Studio.
    public func updateTrainingDatasetPath(_ relPath: String) {
        let trimmed = relPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var config = selectedSessionMode.trainingConfig ?? LoRATrainingConfig()
        config.datasetRelativePath = trimmed
        selectedSessionMode = .loraTraining(config)
    }

    /// Cancels any active post-training auto-stop countdown without terminating the runtime.
    public func cancelTrainingAutoStop() {
        taskBag.cancel(trainingAutoStopTaskID)
        trainingAutoStopTaskID = nil
        if trainingCompletionCountdownSeconds != nil {
            trainingCompletionCountdownSeconds = nil
            appendLog("[TrainingGuard] Post-training Auto-Stop cancelled by user.")
        }
    }

    func resetTrainingGuardState() {
        taskBag.cancel(trainingAutoStopTaskID)
        trainingAutoStopTaskID = nil
        trainingCompletionCountdownSeconds = nil
        lastCompletedTrainingLora = nil
        previousTrainingJobState = .idle
    }

    func processTrainingGuardTelemetry(_ snapshot: TelemetrySnapshot) {
        if let storage = snapshot.storageHealth {
            storageHealth = storage
        }

        guard activeSessionMode.isTraining, let tStatus = snapshot.trainingStatus else {
            return
        }

        let prev = previousTrainingJobState
        previousTrainingJobState = tStatus.state

        if tStatus.state.isActiveWork {
            if trainingCompletionCountdownSeconds != nil {
                cancelTrainingAutoStop()
            }
            return
        }

        if prev.isActiveWork && tStatus.state == .completed {
            lastCompletedTrainingLora = tStatus.lastExportedLora
            onTrainingCompleted?(tStatus.lastExportedLora)
            appendLog("[TrainingGuard] LoRA training completed\(tStatus.lastExportedLora.map { " (\($0))" } ?? "").")

            if let cfg = activeSessionMode.trainingConfig, cfg.autoStopOnComplete {
                let graceSeconds = trainingGraceSecondsOverride ?? (cfg.postCompleteGraceMinutes * 60)
                startTrainingAutoStopCountdown(graceSeconds: graceSeconds)
            }
        }
    }

    private func startTrainingAutoStopCountdown(graceSeconds: Int) {
        taskBag.cancel(trainingAutoStopTaskID)
        let clamped = max(1, graceSeconds)
        trainingCompletionCountdownSeconds = clamped
        appendLog("[TrainingGuard] Auto-stopping GPU in \(clamped)s unless cancelled...")

        let expectedGeneration = sessionGeneration
        let task = Task { @MainActor [weak self] in
            var remaining = clamped
            while remaining > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled,
                      let self,
                      self.sessionGeneration == expectedGeneration,
                      case .ready = self.state else {
                    return
                }
                remaining -= 1
                self.trainingCompletionCountdownSeconds = remaining
            }
            guard !Task.isCancelled,
                  let self,
                  self.sessionGeneration == expectedGeneration,
                  case .ready = self.state else {
                return
            }
            self.trainingCompletionCountdownSeconds = nil
            await self.stopSession()
        }
        trainingAutoStopTaskID = taskBag.insert(task)
    }
}
