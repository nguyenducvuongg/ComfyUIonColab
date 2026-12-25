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
        trainingStudioPhase = .inactive
        trainingStudioEnteredAt = nil
    }

    /// Launches the trainer configured in the studio over the existing SSH `ControlMaster` socket.
    public func startTrainingJob(_ request: TrainingJobRequest) async {
        guard trainingStudioPhase.canCompose else {
            appendLog("[TrainingStudio] Bỏ qua yêu cầu train vì studio chưa sẵn sàng.")
            return
        }

        let controlPath = activeControlPath
            ?? SSHCommandBuilder.defaultControlPath(sessionName: validatedSessionName())
        let engine = activeSessionMode.trainingConfig?.engine ?? .aiToolkit
        let launcher = ControlMasterTrainingLauncher(
            executor: controlMasterExecutor,
            driveDataPath: settings.driveDataPath
        )

        trainingStudioPhase = .launching
        trainingStudioEnteredAt = nil
        previousTrainingJobState = .idle
        appendLog("[TrainingStudio] Khởi chạy training '\(request.params.runName)' qua ControlMaster...")

        do {
            let result = try await launcher.launch(request, engine: engine, controlPath: controlPath)
            if result.ok {
                trainingStudioPhase = .running
                appendLog("[TrainingStudio] Trainer đang chạy (PID \(result.pid.map(String.init) ?? "?")).")
            } else {
                let message = result.error ?? "Không khởi chạy được trainer."
                trainingStudioPhase = .failed(message)
                appendLog("[TrainingStudio] start-training thất bại: \(message)")
            }
        } catch {
            trainingStudioPhase = .failed(error.localizedDescription)
            appendLog("[TrainingStudio] start-training lỗi: \(error.localizedDescription)")
        }
    }

    /// Re-runs `prepare-training --print-marker` to refresh folders/datasets without restarting the runtime.
    public func rescanTrainingSetup() async {
        guard case .awaitingConfiguration = trainingStudioPhase,
              let controlPath = activeControlPath else {
            return
        }

        let engine = activeSessionMode.trainingConfig?.engine ?? .aiToolkit
        let command = SSHCommandBuilder.buildPrepareTrainingPayload(
            driveDataPath: settings.driveDataPath,
            engine: engine
        )
        guard let result = try? await controlMasterExecutor.run(
            controlPath: controlPath,
            remoteCommand: command,
            stdinData: nil,
            timeoutSeconds: 180
        ), let report = TrainingSetupReport.decodeLatestPreparedMarker(in: result.stdoutString) else {
            appendLog("[TrainingStudio] Quét lại thư mục training không trả về marker hợp lệ.")
            return
        }

        trainingStudioPhase = .awaitingConfiguration(report)
        trainingStudioEnteredAt = Date()
    }

    /// Seeds the studio phase for tests that start from a prepared runtime without a live tunnel.
    func setTrainingStudioPhaseForTesting(_ phase: TrainingStudioPhase) {
        trainingStudioPhase = phase
        trainingStudioEnteredAt = phase.canCompose ? Date() : nil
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

        if tStatus.state == .completed, trainingStudioPhase.isProgress {
            trainingStudioPhase = .completed(tStatus.lastExportedLora)
        } else if tStatus.state == .failed, trainingStudioPhase.isProgress {
            trainingStudioPhase = .failed("Training thất bại — xem log phiên.")
        }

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
