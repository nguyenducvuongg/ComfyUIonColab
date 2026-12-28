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
        autoCaptionError = nil
        autoCaptionNotice = nil
        previousCaptionJobState = .idle
        autoCaptionExpectingCompletion = false
    }

    /// True while `comfycolab auto-caption` is writing captions on the remote dataset.
    public var isAutoCaptionRunning: Bool {
        (telemetry?.captionStatus?.state.isActive ?? false) || autoCaptionExpectingCompletion
    }

    /// Starts Florence-2 (or trigger-only) captioning for the studio's selected dataset.
    public func startAutoCaption(_ request: AutoCaptionRequest) async {
        guard case .awaitingConfiguration = trainingStudioPhase else {
            appendLog("[AutoCaption] Bỏ qua vì studio chưa ở bước cấu hình.")
            return
        }
        guard !isAutoCaptionRunning else {
            appendLog("[AutoCaption] Đang có job caption chạy sẵn.")
            return
        }
        guard let controlPath = activeControlPath else {
            autoCaptionError = AppStrings.text(.trainingCaptionNoTunnelError, language: settings.language)
            return
        }

        let engine = activeSessionMode.trainingConfig?.engine ?? .aiToolkit
        let launcher = ControlMasterAutoCaptionLauncher(
            executor: controlMasterExecutor,
            driveDataPath: settings.driveDataPath
        )
        autoCaptionError = nil
        autoCaptionNotice = nil
        appendLog("[AutoCaption] Bắt đầu caption '\(request.datasetRelPath)' với \(request.model.rawValue)...")

        do {
            let result = try await launcher.start(request, engine: engine, controlPath: controlPath)
            guard result.ok else {
                autoCaptionError = result.error ?? "Không bắt đầu được job caption."
                appendLog("[AutoCaption] Thất bại: \(autoCaptionError ?? "")")
                return
            }
            if let pending = result.pending, pending == 0 {
                autoCaptionNotice = AppStrings.text(.trainingCaptionNonePending, language: settings.language)
                await rescanTrainingSetup()
            } else {
                autoCaptionExpectingCompletion = true
                previousCaptionJobState = .running
                appendLog("[AutoCaption] \(result.pending ?? 0)/\(result.total ?? 0) ảnh cần caption (PID \(result.pid.map(String.init) ?? "?")).")
            }
        } catch {
            autoCaptionError = error.localizedDescription
            appendLog("[AutoCaption] Lỗi: \(error.localizedDescription)")
        }
    }

    /// Launches the trainer configured in the studio over the existing SSH `ControlMaster` socket.
    public func startTrainingJob(_ request: TrainingJobRequest) async {
        guard trainingStudioPhase.canCompose else {
            appendLog("[TrainingStudio] Bỏ qua yêu cầu train vì studio chưa sẵn sàng.")
            return
        }
        guard !isAutoCaptionRunning else {
            appendLog("[TrainingStudio] Bỏ qua yêu cầu train vì job caption đang chạy.")
            return
        }

        let engine = activeSessionMode.trainingConfig?.engine ?? .aiToolkit
        let resolvedEngine = request.engine ?? engine
        let controlPath = activeControlPath
            ?? SSHCommandBuilder.defaultControlPath(sessionName: validatedSessionName())
        let launcher = ControlMasterTrainingLauncher(
            executor: controlMasterExecutor,
            driveDataPath: settings.driveDataPath
        )

        trainingStudioPhase = .launching
        trainingStudioEnteredAt = nil
        previousTrainingJobState = .idle
        appendLog("[TrainingStudio] Khởi chạy training '\(request.params.runName)' qua ControlMaster...")

        do {
            let result = try await launcher.launch(request, engine: resolvedEngine, controlPath: controlPath)
            if result.ok {
                let syncedConfig = LoRATrainingConfig(
                    modelFamily: request.params.modelFamily,
                    engine: resolvedEngine,
                    datasetRelativePath: request.params.datasetRelativePath,
                    autoStopOnComplete: request.params.autoStopOnComplete,
                    postCompleteGraceMinutes: request.params.postCompleteGraceMinutes,
                    persistHuggingFaceCache: request.params.persistHuggingFaceCache,
                    objective: request.params.objective,
                    triggerWord: request.params.triggerWord
                )
                activeSessionMode = .loraTraining(syncedConfig)
                if case .loraTraining = selectedSessionMode {
                    selectedSessionMode = .loraTraining(syncedConfig)
                }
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

        if let caption = snapshot.captionStatus {
            let previousCaption = previousCaptionJobState
            previousCaptionJobState = caption.state
            if caption.state == .completed, previousCaption != .completed {
                autoCaptionError = caption.failed > 0 ? caption.error : nil
                if autoCaptionExpectingCompletion {
                    autoCaptionExpectingCompletion = false
                    autoCaptionNotice = String(
                        format: AppStrings.text(.trainingCaptionDoneFormat, language: settings.language),
                        caption.done
                    )
                    appendLog("[AutoCaption] Hoàn tất \(caption.done) caption (\(caption.failed) lỗi, \(caption.skipped) bỏ qua).")
                    Task { await rescanTrainingSetup() }
                }
            } else if caption.state == .failed, previousCaption != .failed, let message = caption.error {
                autoCaptionError = message
                autoCaptionExpectingCompletion = false
                appendLog("[AutoCaption] Thất bại: \(message)")
            }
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
