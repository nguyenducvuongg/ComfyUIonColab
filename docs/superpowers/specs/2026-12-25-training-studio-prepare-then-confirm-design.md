# LoRA Training Studio — Allocate, Prepare, Then Choose (Auto / Manual)

**Status:** Approved (2026-12-25) — implemented in the same session.
**Target:** `ComfyColab_App/` (macOS SwiftUI `ComfyColabCore` + Python `comfycolab` engine + `scripts/remote_bootstrap.sh`)
**Supersedes:** §2 row *"Pre-Connect 2-Option Mode Choice"* of `2026-12-24-comfycolab-macos-v3-roadmap-design.md` — the training **mode** is still chosen pre-connect, but training **parameters and the training launch** move to after the runtime is prepared.

---

## 1. Intent & Why

Today the LoRA Training Studio asks for every training parameter **before** a GPU exists, then `serve-training` installs the engine and launches the trainer in one shot during bootstrap. The user cannot see whether the dataset is present, whether the Drive folders exist, or whether the environment installed correctly until a job is already burning GPU time. A wrong dataset path means a wasted run on paid Compute Units.

Wanted flow: **allocate GPU → mount Drive → scan/create the required folders → only when that succeeds, reveal the Training Studio**, offering:

- **Auto** — pick a built-in template (model family + objective preset), pick the dataset, one button to train.
- **Manual** — edit the parameters, then press **Confirm & Train**.

## 2. Goals

1. No trainer process starts until the user confirms in the studio (both modes).
2. The studio is shown only after: GPU allocated, Drive mounted, training folders scanned/created, engine environment installed, telemetry + sync daemon alive.
3. The setup step reports which folders were **created** vs **already existed**, and lists dataset candidates with image/caption counts.
4. Auto mode: choose template + dataset → `Train with template` (single action).
5. Manual mode: family, engine, objective, dataset folder, trigger word, run name, rank/alpha, LR, steps, resolution/frames, auto-stop + grace, HF cache → `Confirm & Train` disabled until valid.
6. Launch happens over the existing SSH `ControlMaster` socket — no tunnel restart, no re-provision, no second bootstrap.
7. Re-attach returns to the correct surface: prepared-but-not-started → studio (with restored config); training → progress; completed/failed → result.

## 3. Non-Goals

- No direct YAML/TOML editing in the app for this iteration (Drive Explorer already edits text files).
- No multi-job queue, no parallel runs, no hyper-parameter sweeps.
- No changes to ComfyUI Studio mode, model downloader, or Drive Explorer transport.
- No new GPU pricing/telemetry surfaces.

## 4. Anti-Goals (would count as failure even if it "works")

- Composer visible while the runtime is still provisioning or the folders are missing.
- Trainer auto-starting because the bootstrap kept its old behaviour.
- Losing the entered configuration on tunnel reconnect.
- Studio offering a dataset with 0 images as trainable.

## 5. Constraints

| Constraint | Consequence |
| :--- | :--- |
| Single `colab ssh --proxy-mode` tunnel, dual `-L` (8188 web + 8199 telemetry) | Launch must use `ControlMasterExecutor`, never a new tunnel |
| Readiness today = HTTP probe at `localURL` (8188) | After "prepare only" nothing serves 8188, so training readiness must probe **telemetry `/queue` on 8199** and/or the prepared marker |
| `[COMFYCOLAB_*:...]` marker regex stops at `]` | Prepared payload must be **base64url** (no `]`), decoded in Swift |
| Colab VM bills while idle | Studio shows an idle timer + `Free GPU` shortcut; `IdleWatchdog` remains the safety net |
| Design system | FLX components + `LiquidGlassPalette`; all copy through `AppStrings` (vi + en) |
| Session metadata is the re-attach contract | Add `state` = `prepared` \| `training` (absent ⇒ legacy `training`) |

## 6. Approaches Considered

| Approach | Trade-off | Verdict |
| :--- | :--- | :--- |
| **A. Prepare → Studio → Confirm** (chosen) | Bootstrap ends in an idle-prepared state; new `start-training` command launches on confirm. Adds one state to the phase machine, but matches the requirement exactly and keeps one VM/tunnel. | **Chosen** |
| B. Keep pre-connect config + confirmation sheet | Least code, but the studio is still reachable before folders/dataset are known, and parameters stay coupled to the pre-connect card. Fails goal 2/4. | Rejected |
| C. Two bootstraps (prepare, then re-run with `--launch-training`) | Re-scans, re-installs, re-auth risk, tunnel restart mid-session. | Rejected |

Within A, two secondary calls:

- **Auto template source**: built-in Swift preset registry (`LoRAModelFamily` + `LoRATrainingObjective` → `TrainingPresetSummary`). The generated starter YAML/JSON files in `training/configs/` remain reference material; the app does not parse them. *Reason: single source of truth for numbers, no YAML parser.*
- **Manual scope** (user-approved): base identity fields **plus** rank/alpha, LR, steps, resolution/frames, auto-stop/grace, HF cache.

## 7. The Flow

```mermaid
flowchart TD
    A["Start session (LoRA Training mode)"] --> B["Provision GPU"]
    B --> C["Mount Google Drive"]
    C --> D["prepare-training: scan/create folders, install env,<br/>start telemetry + sync daemon, state=prepared"]
    D --> E{"All steps OK?"}
    E -- "no" --> E1["AppError (stage + detail)"]
    E -- "yes" --> F["Studio unlocked:<br/>GPU ✓ Drive ✓ Folders ✓ Env ✓ Datasets N"]
    F --> G{"Auto or Manual?"}
    G -- "Auto" --> H["Template gallery + dataset picker"]
    H --> I["Train with template"]
    G -- "Manual" --> J["Parameter form"]
    J --> K{"Valid? (dataset has images, run name, numbers)"}
    K -- "no" --> J
    K -- "yes" --> L["Confirm & Train"]
    I --> M["start-training over ControlMaster:<br/>render run config → launch trainer"]
    L --> M
    M --> N["state=training, status=training<br/>UI switches to progress + auto-stop"]
```

### 7.1 Python engine

New/changed in `comfycolab/training.py`:

- `prepare_training_environment(drive_data_dir, engine, model_family, objective, dataset_rel_path, persist_hf_cache)` → `TrainingSetupReport` dict:
  `{drive_path, engine, venv_python, dirs: [{path, created}], datasets: [{path, image_count, caption_count}], templates: [{id, path, engine, model_family}], web_port, telemetry_port}`.
  Reuses `prepare_training_directories` (extended to return created/existing per path), `generate_training_preset`, and the engine setup helpers.
- `format_training_prepared_marker(report)` → `[COMFYCOLAB_TRAINING_PREPARED:<base64url(json)>]`.
- `render_training_job_config(engine, params, drive_data_dir, local_output_dir)` → writes `training/configs/<engine>/runs/<run_name>.<yaml|json>` and returns its path. `params` = `{model_family, objective, dataset_rel_path, trigger_word, run_name, rank, alpha, learning_rate, steps, resolution_or_frames, persist_hf_cache}`; this replaces ad-hoc text templates as the **launch source**.
- `launch_training_job(config, drive_data_dir, ...)`:
  1. validate `image_count > 0` for the dataset (recount on the VM, not trusting the app),
  2. refuse when a trainer PID is already alive,
  3. render config, `Popen` the trainer detached (same `build_training_launch_command`, log appended to `/tmp/comfycolab_training.log`),
  4. write trainer PID, `update_training_status(state="training", engine, total_steps)`,
  5. `write_session_metadata(mode="lora_training", state="training", training_config=...)`,
  6. ensure the training sync daemon is running,
  7. return `{ok, run_name, config_path, pid, log_file}`.
- `write_session_metadata` gains `state="training"` (default keeps legacy output).

CLI (`comfycolab/cli.py`):

- `serve-training --prepare-only` (plus existing flags): performs prepare, prints stage markers + prepared marker, exits 0. Without the flag, behaviour is unchanged (single-shot prepare+launch, for script compatibility).
- `prepare-training --print-marker`: idempotent rescan used by bootstrap re-attach.
- `start-training --stdin-json`: reads the job request as JSON from stdin (`{mode: "template"|"manual", template_id?, params}`), prints a one-line JSON result. Errors exit non-zero with a `error` field.

`comfycolab/telemetry_agent.py`: no behavioural change needed — `state=training` is already collected; the studio only reads it.

### 7.2 Bootstrap (`scripts/remote_bootstrap.sh`)

- Fresh training launch: call `serve-training ... --prepare-only`, then `touch` the log and `exec tail -F` it (keeps the tunnel; trainer output appears in the same stream once started).
- Re-attach: read `/tmp/comfycolab_session.json`; if `state == "prepared"` emit the regenerated prepared marker (via `prepare-training --print-marker`) instead of the session-meta marker, then keep tailing.
- No trainer launch from the bootstrap at all.

### 7.3 Swift core

- `TrainingSetupReport` (`Codable`, in `PTYOutputParser.swift` next to `PTYSessionMetadata`), decoded from `[COMFYCOLAB_TRAINING_PREPARED:...]` with base64url→Data→JSON.
- `PTYSignal` gains `case trainingPrepared(TrainingSetupReport)`.
- `TrainingStudioPhase` (in `Models/TrainingStudio.swift`): `.inactive, .preparing, .awaitingConfiguration(TrainingSetupReport), .launching, .running, .completed(String?), .failed(String)`.
- `ColabOrchestrator`:
  - training session start ⇒ `.preparing`;
  - prepared marker + tunnel ready ⇒ `.awaitingConfiguration(report)`;
  - `startTrainingJob(mode:templateId:params:)` ⇒ `.launching` → `.running` on success, `.failed` on error;
  - telemetry `completed` / `failed` ⇒ `.completed` / `.failed` (auto-stop countdown logic untouched);
  - reconnect restores the phase from the marker (prepared vs training).
- Readiness: in training mode probe `http://127.0.0.1:<telemetryLocalPort>/queue` (fallback to the prepared marker). `isWebSurfaceReady` stays for ComfyUI.
- `TrainingLauncher` (`Services/TrainingLauncher.swift`): builds `python3 -m comfycolab start-training --stdin-json` and runs it through `ControlMasterExecuting` with `PYTHONPATH=<engine dir>`, 60 s timeout, returning the decoded result. `activeControlPath` is already available to the orchestrator.

### 7.4 UI

`Views/Training/TrainingStudioView.swift` (container + setup checklist), `TrainingTemplateGallery.swift` (auto), `TrainingManualForm.swift` (manual); `TrainingJobDraft` model holds the editable values and validation.

```
┌ Training Studio ───────────────────────────────────────────┐
│ ✓ GPU A100   ✓ Drive mounted   ✓ Folders (3 new, 4 kept)   │
│ ✓ Env AI-Toolkit   Datasets: 2 found                        │
│                                              idle 04:12 ⏱  │
├────────────────────────────────────────────────────────────┤
│ [ Tự động ]  [ Thủ công ]                                  │
│                                                            │
│ Tự động:   ┌ FLUX · Character ┐ ┌ Krea2 · Realistic Skin ┐ │
│            │ rank 32 / alpha 16│ │ rank 32 / alpha 16     │ │
│            │ 1200 steps · LR 1e-4                        │ │
│            └───────────────────┘ └────────────────────────┘│
│            Dataset [ portrait_hd ▾ ] 12 ảnh · 12 caption    │
│            [ Train with template ]                          │
│                                                            │
│ Thủ công:  family · engine · objective · run name           │
│            dataset (+ New folder) · trigger                 │
│            rank/alpha · LR · steps · resolution             │
│            auto-stop + grace · HF cache                     │
│            [ Confirm & Train ]  (disabled until valid)       │
└────────────────────────────────────────────────────────────┘
```

Placement: the Workspace detail surface renders `TrainingStudioView` when `activeSessionMode.isTraining`, replacing `ComfyWebView` (which has no server to show before a trainer runs). After launch, the same view switches to a progress pane (steps, ETA, last exported LoRA, cancel auto-stop) reusing telemetry.

Dataset interactions: picker lists `report.datasets`; `New folder` calls the existing `DriveFileService.createFolder("training/datasets", name)` then rescans via `prepare-training --print-marker`; selecting a folder with `image_count == 0` blocks launch and explains what to upload.

## 8. Left to the Builder

- Exact FLX component composition and spacing inside the studio.
- Whether the setup checklist is a card row or a compact strip (both use existing FLX primitives).
- Wording of the new `AppStrings` keys (vi/en), as long as they say what happened: *created* vs *already present*, *no images yet*.
- Test fixture shapes for report JSON (any valid encoding of the schema above).

Shipped divergence from the first draft: training readiness is resolved by the prepared
marker short-circuit (`ReadinessModeBox.markPrepared()` → `.ready`) instead of probing a
telemetry HTTP URL, because a training runtime serves nothing on 8188 until
`start-training` launches the trainer. Reattach to an already-training runtime sets
`.running` directly from the tunnel-ready path.

## 9. Test Strategy

- **Python** (`tests/test_training.py`): prepared report reports created/existing correctly and is idempotent; base64 marker round-trip; `serve-training --prepare-only` launches **no** trainer; `start-training` rejects an empty dataset, renders overrides into the run config, refuses a second concurrent launch, writes `state=training`. Bootstrap syntax + `--prepare-only` assertions in the existing bootstrap test.
- **Swift** (`LoRATrainingTests` + `PTYOutputParserTests`): prepared marker decode; phase transitions `.preparing → .awaitingConfiguration → .launching → .running`; reattach restores studio vs progress; `start-training` command shape; manual draft validation (empty run name, 0 images, steps out of range).
