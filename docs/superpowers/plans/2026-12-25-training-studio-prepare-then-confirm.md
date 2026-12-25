# Training Studio: Allocate → Prepare → Choose Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Ship a LoRA training flow where the GPU, Drive mount, training folders, and engine environment are prepared first, and the trainer only starts after the user picks an auto template or confirms manual parameters in a new Training Studio surface.

**Architecture:** `serve-training --prepare-only` ends bootstrap in an idle-prepared state (folders scanned/created, engine venv ready, telemetry + training sync daemon up, `session.json` state `prepared`) and prints a base64 `[COMFYCOLAB_TRAINING_PREPARED:…]` marker. Swift decodes it into a `TrainingSetupReport`, unlocks `TrainingStudioView`, and a new `start-training` engine command (run over the existing SSH `ControlMaster`) renders the run config and launches the trainer.

**Tech Stack:** Python 3 `comfycolab` CLI, Bash bootstrap, Swift 5 `ComfyColabCore` + SwiftUI (FLX design system), XCTest, `python3 -m unittest`.

**Spec:** `docs/superpowers/specs/2026-12-25-training-studio-prepare-then-confirm-design.md`

## Global Constraints

- Single tunnel only: launch goes through `ControlMasterExecuting`, never a new `colab ssh` call (HTTP 429 safety).
- Marker regexes stop at `]`: prepared payload is base64url of compact JSON (no padding issues, no `]`).
- Training readiness must not depend on port 8188 responding; probe telemetry `/queue` on the forwarded telemetry port.
- All user-facing copy goes through `AppStrings` with `vi` and `en`; use FLX components + `LiquidGlassPalette`.
- `python3 -m pytest` is unavailable: use `python3 -m unittest`.
- Swift builds must run unsandboxed (`swift build` / `swift test` fail on the clang module cache inside the sandbox).
- Commits: the branch already carries uncommitted work from the prepare/confirm plumbing; do not commit unless the user asks. Each task's final step is a diff checkpoint instead of a commit.
- Dataset paths stay inside `MyDrive/ComfyUI_Data/training/datasets`; never write into central libraries outside `drive_data_dir`.

## Review Focus

- **Empty or caption-less dataset:** a folder with 0 images must block launch with a message naming the folder, not start a trainer that fails minutes later.
- **Double confirm:** pressing `Confirm & Train` twice (or after a tunnel hiccup) must not spawn a second trainer; the engine rejects when the trainer PID is alive.
- **Non-ASCII names:** dataset folder names and trigger words with Vietnamese diacritics/emoji must render and launch correctly (YAML/JSON written UTF-8, marker base64-encoded).
- **Reconnect while composing:** a tunnel drop between prepare and confirm must return the user to the studio with the same report/config, never to an empty workspace.
- **Port 8188 dead before training:** purely preparing must still reach `.ready` in the app (no timeout, no `error`).

---

### Task 1: Setup report and dataset scan

**Files:**
- Modify: `ComfyColab_App/comfycolab/training.py` (`prepare_training_directories`, ~L519-660)
- Test: `ComfyColab_App/tests/test_training.py`

**Interfaces:**
- Consumes: `DEFAULT_TRAINING_LOCAL_OUTPUT`, existing template dictionary.
- Produces:
  - `_count_dataset_files(dir_path) -> {"image_count": int, "caption_count": int}` (images: `.jpg .jpeg .png .webp .bmp`; captions: same stem `.txt`).
  - `prepare_training_directories(drive_data_dir=DEFAULT_DRIVE_DATA_DIR, dataset_rel_path="training/datasets") -> dict` keeping today's keys (`datasets` **stays the absolute datasets path**, plus `ai_toolkit_configs`, `kohya_ss_configs`, `hf_cache`, `loras`) and adding `dirs: [{"path": rel, "created": bool}]` + `dataset_sets: [{"path": rel, "image_count": int, "caption_count": int}]`. Do **not** reuse the `datasets` key for the list: `tests/test_training.py:42` and the `prepare_training_directories(active_dir)` caller in `training.py:1222` expect a path string. Task 2's new report renames `dataset_sets` → `datasets` (its dict has no legacy consumers, so no collision).

- [x] **Step 1: Write the failing test**

```python
def test_prepare_training_directories_reports_created_and_existing(self):
    ds_root = os.path.join(self.drive_dir, "training", "datasets")
    os.makedirs(os.path.join(ds_root, "portrait_hd"), exist_ok=True)
    with open(os.path.join(ds_root, "portrait_hd", "a.png"), "wb") as f:
        f.write(b"png")
    with open(os.path.join(ds_root, "portrait_hd", "a.txt"), "w", encoding="utf-8") as f:
        f.write("sks hero")
    os.makedirs(os.path.join(ds_root, "empty_set"), exist_ok=True)

    first = prepare_training_directories(self.drive_dir)
    second = prepare_training_directories(self.drive_dir)

    self.assertTrue(os.path.isdir(first["datasets"]))
    created = {d["path"]: d["created"] for d in first["dirs"]}
    self.assertTrue(created["training/configs/ai_toolkit"])
    self.assertFalse(created["training/datasets"])  # created by this test above
    self.assertEqual([d["path"] for d in second["dirs"] if d["created"]], [])
    self.assertEqual(
        {(d["path"], d["image_count"], d["caption_count"]) for d in first["dataset_sets"]},
        {("portrait_hd", 1, 1), ("empty_set", 0, 0)},
    )
```

- [x] **Step 2: Run the test to verify it fails**

Run: `cd ComfyColab_App && python3 -m unittest tests.test_training.TestLoRATraining.test_prepare_training_directories_reports_created_and_existing -v`
Expected: FAIL — `dirs` key missing.

- [x] **Step 3: Implement**

`_ensure_dir` returns `True` when it created the folder (`not os.path.isdir(path)` before `os.makedirs`). Build `dirs` in the same `subdirs` order already used, with rel paths. `dataset_sets` lists only *child folders of `training/datasets`*, sorted, with the rel name (not absolute path) as `path`; counts come from `_count_dataset_files`. Leave the existing return dict keys (`datasets` path string, `loras`, `hf_cache`, …) untouched, and keep template writing unchanged and only-if-missing.

- [x] **Step 4: Run the tests to verify they pass**

Run: `cd ComfyColab_App && python3 -m unittest tests.test_training -v`
Expected: PASS (8 + new tests), including the pre-existing `test_prepare_training_directories_and_launch_commands`.

- [x] **Step 5: Checkpoint**

Run: `git -C ComfyColab_App diff --stat -- comfycolab/training.py tests/test_training.py`

---

### Task 2: Prepared environment, marker, `--prepare-only`

**Files:**
- Modify: `ComfyColab_App/comfycolab/training.py`, `ComfyColab_App/comfycolab/cli.py`
- Test: `ComfyColab_App/tests/test_training.py`

**Interfaces:**
- Consumes: Task 1's `prepare_training_directories`, `generate_training_preset`, `setup_ai_toolkit` / `setup_kohya_ss`, `update_training_status`, `write_session_metadata`, `start_telemetry_agent_detached`, `start_training_sync_daemon_detached`.
- Produces:
  - `prepare_training_environment(engine="ai_toolkit", drive_data_dir=DEFAULT_DRIVE_DATA_DIR, model_family="flux", objective="character_consistency", dataset_rel_path="training/datasets", persist_hf_cache=True, web_port=8188, telemetry_port=8199, meta_file=None) -> dict` (keys: `drive_path`, `engine`, `venv_python`, `dirs`, `datasets`, `templates: [{"id","path","engine","model_family"}]`, `web_port`, `telemetry_port`). Here `datasets` is copied from Task 1's `dataset_sets`. `meta_file` defaults to `DEFAULT_SESSION_META_FILE` **read at call time** so tests can patch the module constant — and it must be passed explicitly (`write_session_metadata(..., meta_file=meta_file)`) because that function's own default is bound at definition time. Report JSON uses snake_case keys to match the Swift `CodingKeys`.
  - `format_training_prepared_marker(report) -> str` → `[COMFYCOLAB_TRAINING_PREPARED:<base64url>]`.
  - `run_prepare_training(parsed)` CLI handler; `serve-training --prepare-only` routes to it. It must never call `subprocess.Popen` for the trainer.
  - `write_session_metadata(..., state="training")` writes `state` into the payload (default keeps legacy).

- [x] **Step 1: Write the failing test**

```python
def test_prepare_only_reports_and_does_not_launch_trainer(self):
    meta_file = os.path.join(self.tmp_root, "session.json")
    with patch("comfycolab.training.mount_google_drive", return_value=self.drive_dir), \
         patch("comfycolab.training.install_system_dependencies"), \
         patch("comfycolab.training.setup_ai_toolkit", return_value="/venv/ai-toolkit/bin/python"), \
         patch("comfycolab.training.start_telemetry_agent_detached"), \
         patch("comfycolab.training.start_training_sync_daemon_detached"), \
         patch("comfycolab.training.subprocess.Popen") as popen, \
         patch("comfycolab.training.DEFAULT_SESSION_META_FILE", meta_file), \
         redirect_stdout(io.StringIO()) as out:
        rc = cli.main([
            "serve-training", "--prepare-only", "--engine", "ai_toolkit",
            "--model-family", "flux", "--objective", "character_consistency",
            "--dataset-rel-path", "training/datasets", "--drive-path", self.drive_dir,
            "--detach",
        ])
    self.assertEqual(rc, 0)
    popen.assert_not_called()
    marker = [l for l in out.getvalue().splitlines() if l.startswith("[COMFYCOLAB_TRAINING_PREPARED:")][0]
    payload = json.loads(base64.urlsafe_b64decode(marker.split(":", 1)[1].rstrip("]") + "=="))
    self.assertEqual(payload["engine"], "ai_toolkit")
    self.assertIn("dirs", payload)
    self.assertEqual(read_session_metadata(meta_file)["state"], "prepared")
```

- [x] **Step 2: Run it to verify it fails**
Run: `cd ComfyColab_App && python3 -m unittest tests.test_training.TestLoRATraining.test_prepare_only_reports_and_does_not_launch_trainer -v`
Expected: FAIL — unknown argument `--prepare-only`.

- [x] **Step 3: Implement**
Add `--prepare-only` (`store_true`, `dest="prepare_only"`) to the `serve-training` parser and dispatch in `run_serve_training` to `prepare_training_environment`, then: `update_training_status(state="idle", engine=...)`, `write_session_metadata(mode="lora_training", state="prepared", training_config={...defaults...})`, print `[COMFYCOLAB_STAGE:TRAINING_SYNC]`, print the prepared marker, start telemetry + training sync daemon detached, return 0. Marker encodes the report with `base64.urlsafe_b64encode(json.dumps(report, separators=(",", ":")).encode()).decode().rstrip("=")`.

- [x] **Step 4: Run the suite**
Run: `cd ComfyColab_App && python3 -m unittest tests.test_training -v`
Expected: PASS.

- [x] **Step 5: Checkpoint**
Run: `git -C ComfyColab_App diff --stat -- comfycolab/cli.py comfycolab/training.py`

---

### Task 3: `start-training` render + launch

**Files:**
- Modify: `ComfyColab_App/comfycolab/training.py`, `ComfyColab_App/comfycolab/cli.py`, `ComfyColab_App/comfycolab/config.py` (add `DEFAULT_TRAINING_PID_FILE = "/tmp/comfycolab_trainer.pid"`; no such constant exists today)
- Test: `ComfyColab_App/tests/test_training.py`

**Interfaces:**
- Consumes: `build_training_launch_command`, `setup_ai_toolkit` returned `venv_python` from the prepared report, `_is_pid_alive`/`_read_pid_file`, `update_training_status`, `write_session_metadata`, `start_training_sync_daemon_detached`.
- Produces:
  - `class TrainingJobError(Exception)` with `.code` (`"dataset_empty"`, `"trainer_already_running"`, `"invalid_config"`) and `.message`.
  - `render_training_job_config(engine, params, drive_data_dir, local_output_dir, config_path=None) -> str` — params: `model_family`, `objective`, `dataset_rel_path`, `trigger_word`, `run_name`, `rank`, `alpha`, `learning_rate`, `steps`, `resolution_or_frames` (ai_toolkit: `[w,h]` or `[w,h,num_frames]` text; kohya: string), `persist_hf_cache`. Writes `training/configs/<engine>/runs/<run_name>.<yaml|json>` and returns the path.
  - `launch_training_job(request, drive_data_dir, engine, venv_python, port, pid_file=DEFAULT_TRAINING_PID_FILE, log_file=DEFAULT_TRAINING_LOG_FILE, status_file=DEFAULT_TRAINING_STATUS_FILE) -> dict` — request `{"mode": "template"|"manual", "template_id": str|None, "params": {...}}`; validates dataset image count > 0, rejects an alive trainer PID via `_is_pid_alive`/`_read_pid_file` (import from `.sync_daemon`), renders config, `Popen(..., start_new_session=True)`, writes PID, sets `state="training"` metadata + `update_training_status(state="training", total_steps=params["steps"])`, starts the sync daemon, returns `{"ok": True, "run_name", "config_path", "pid", "log_file"}`. The CLI handler prints `{"ok": False, "error", "code"}` and exits `2` on `TrainingJobError`.
  - `comfycolab start-training --stdin-json` → prints one JSON line; exit `2` on `TrainingJobError`.

- [x] **Step 1: Write the failing tests**

Add `TrainingJobError` and `launch_training_job` to the `from comfycolab.training import (...)` block first; set `popen.return_value.pid = 4242` inside the `with patch(...)` block so the written PID file holds an int.

```python
def test_start_training_renders_manual_overrides_and_blocks_second_run(self):
    ds = os.path.join(self.drive_dir, "training", "datasets", "portrait_hd")
    os.makedirs(ds, exist_ok=True)
    for i in range(3):
        with open(os.path.join(ds, f"{i}.png"), "wb") as f:
            f.write(b"png")
    trainer_cmd = [os.sys.executable, "-c", "import time; time.sleep(0.5)"]
    trainer = subprocess.Popen(trainer_cmd)
    pid_file = os.path.join(self.tmp_root, "trainer.pid")
    with open(pid_file, "w", encoding="utf-8") as f:
        f.write(f"{trainer.pid}\n")
    try:
        base = {"model_family": "flux", "objective": "character_consistency",
                "dataset_rel_path": "training/datasets/portrait_hd", "trigger_word": "sks hero",
                "run_name": "portrait_v1", "rank": 16, "alpha": 8, "learning_rate": "5e-5",
                "steps": 800, "resolution_or_frames": "768,1024", "persist_hf_cache": True}
        with patch("comfycolab.training.subprocess.Popen") as popen, \
             patch("comfycolab.training.start_training_sync_daemon_detached"):
            result = launch_training_job(
                {"mode": "manual", "template_id": None, "params": base},
                drive_data_dir=self.drive_dir, engine="ai_toolkit",
                venv_python="/venv/ai-toolkit/bin/python", port=8188,
                pid_file=os.path.join(self.tmp_root, "new.pid"),
                log_file=os.path.join(self.tmp_root, "train.log"),
                status_file=os.path.join(self.tmp_root, "status.json"),
            )
        config_text = open(result["config_path"], encoding="utf-8").read()
        self.assertIn("rank: 16", config_text)
        self.assertIn("alpha: 8", config_text)
        self.assertIn("lr: 5e-5", config_text)
        self.assertIn("steps: 800", config_text)
        self.assertIn("portrait_hd", config_text)
        with self.assertRaises(TrainingJobError) as ctx:
            launch_training_job(
                {"mode": "manual", "params": base}, drive_data_dir=self.drive_dir,
                engine="ai_toolkit", venv_python="/venv/ai-toolkit/bin/python", port=8188,
                pid_file=pid_file, log_file=os.path.join(self.tmp_root, "train.log"),
                status_file=os.path.join(self.tmp_root, "status.json"),
            )
        self.assertEqual(ctx.exception.code, "trainer_already_running")
    finally:
        trainer.kill()
        trainer.wait(timeout=2)
```

```python
def test_start_training_rejects_empty_dataset(self):
    os.makedirs(os.path.join(self.drive_dir, "training", "datasets", "empty_set"), exist_ok=True)
    params = {"model_family": "sdxl", "objective": "realistic_skin_detail",
              "dataset_rel_path": "training/datasets/empty_set", "run_name": "empty_run",
              "rank": 8, "alpha": 4, "learning_rate": "1e-4", "steps": 100,
              "resolution_or_frames": "1024,1024", "persist_hf_cache": False, "trigger_word": ""}
    with self.assertRaises(TrainingJobError) as ctx:
        launch_training_job({"mode": "manual", "params": params},
                            drive_data_dir=self.drive_dir, engine="kohya_ss",
                            venv_python="/venv/kohya/bin/python", port=8188,
                            pid_file=os.path.join(self.tmp_root, "k.pid"),
                            log_file=os.path.join(self.tmp_root, "k.log"),
                            status_file=os.path.join(self.tmp_root, "k.json"))
    self.assertEqual(ctx.exception.code, "dataset_empty")
```

- [x] **Step 2: Run them to verify they fail**
Run: `cd ComfyColab_App && python3 -m unittest tests.test_training.TestLoRATraining.test_start_training_renders_manual_overrides_and_blocks_second_run tests.test_training.TestLoRATraining.test_start_training_rejects_empty_dataset -v`
Expected: FAIL — `launch_training_job` / `TrainingJobError` not defined.

- [x] **Step 3: Implement**
ai_toolkit YAML keys: `config.name`, `datasets[0].folder_path` (absolute `drive_data_dir/training/datasets/<folder>`), `caption_ext: txt`, `resolution: [w, h]` (append `num_frames`/`fps` when the objective is video/music), `train.steps`, `train.lr` (**write `learning_rate` verbatim as the string from the request**, e.g. `5e-5`; do not float-cast or the test's `lr: 5e-5` becomes `5e-05`), `train.dtype: bf16`, `model.name_or_path` (from `MODEL_PRESET_REGISTRY`), `network.rank/alpha`. kohya JSON keys: `pretrained_model_name_or_path`, `train_data_dir`, `output_name`, `network_dim`, `network_alpha`, `learning_rate` (float), `max_train_steps`, plus `output_dir`. `template` mode reuses `params` produced by the Swift preset registry (same code path; no YAML parsing). CLI reads stdin JSON and prints `json.dumps(result)`.

- [x] **Step 4: Run the suite**
Run: `cd ComfyColab_App && python3 -m unittest tests.test_training -v`
Expected: PASS.

- [x] **Step 5: Checkpoint**
Run: `git -C ComfyColab_App diff --stat -- comfycolab/training.py comfycolab/cli.py`

---

### Task 4: Bootstrap prepare-only + re-attach

**Files:**
- Modify: `ComfyColab_App/scripts/remote_bootstrap.sh:293-306` (fresh training launch), `:237-246` (re-attach), helper block after `emit_training_session_meta_marker`
- Modify: `ComfyColab_App/comfycolab/cli.py` (add `prepare-training --print-marker`)
- Test: `ComfyColab_App/tests/test_training.py` (`test_cli_serve_training_and_bootstrap_syntax`)

**Interfaces:**
- Consumes: Task 2's `prepare_training_environment` + marker.
- Produces: `comfycolab prepare-training --drive-path … --engine … --print-marker` → prints the prepared marker from the **current disk state** (used on re-attach); bootstrap calls `serve-training … --prepare-only` and keeps the tunnel by tailing `${TRAINING_LOG_FILE}`; re-attach with `state == "prepared"` emits the regenerated marker instead of the session-meta marker.

- [x] **Step 1: Extend the bootstrap assertions (failing)**

```python
self.assertIn("--prepare-only", text)
self.assertIn("prepare-training", text)
self.assertIn("--print-marker", text)
```

- [x] **Step 2: Run to verify failure**
Run: `cd ComfyColab_App && python3 -m unittest tests.test_training.TestLoRATraining.test_cli_serve_training_and_bootstrap_syntax -v`
Expected: FAIL on `--prepare-only`.

- [x] **Step 3: Implement**
Fresh branch: pass `--prepare-only` after `--detach` args; keep `touch` + `exec tail -n 100 -F`. Re-attach branch: `emit_training_prepared_marker` helper → `python3 -m comfycolab prepare-training --print-marker --drive-path "${DRIVE_PATH}" --engine "${ACTIVE_ENGINE:-${TRAINING_ENGINE}}"` (falls back to the existing session-meta marker on failure). `prepare-training` handler: prepare env, write metadata `state="prepared"`, print marker only.

- [x] **Step 4: Verify syntax + tests**
Run: `cd ComfyColab_App && bash -n scripts/remote_bootstrap.sh && python3 -m unittest tests.test_training -v`
Expected: syntax OK, suite PASS.

- [x] **Step 5: Checkpoint**
Run: `git -C ComfyColab_App diff --stat -- scripts/remote_bootstrap.sh comfycolab/cli.py`

---

### Task 5: Swift prepared report, signal, readiness

**Files:**
- Create: `ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Models/TrainingStudio.swift`
- Modify: `.../Services/PTYOutputParser.swift`, `.../Services/ColabOrchestrator.swift` (`raceTunnelReadinessOrExit`, training probe URL)
- Test: `.../Tests/ComfyColabCoreTests/LoRATrainingTests.swift`

**Interfaces:**
- Produces:
  - `public struct TrainingSetupReport: Codable, Equatable, Hashable, Sendable` with `drivePath: String`, `engine: LoRATrainingEngine`, `venvPython: String`, `dirs: [DirectoryEntry]` (`path`, `created`), `datasets: [DatasetEntry]` (`path`, `imageCount`, `captionCount`), `templates: [TemplateEntry]` (`id`, `path`, `engine`, `modelFamily`), `webPort: Int`, `telemetryPort: Int`; snake_case `CodingKeys`.
  - `public static func decodePreparedMarker(_ body: String) -> TrainingSetupReport?` (base64url pad to 4 chars, UTF-8 JSON decode).
  - Test-only helpers in `LoRATrainingTests.swift` (Task 5, used by Tasks 6–8): `extension TrainingSetupReport { static func fixture(engine: LoRATrainingEngine = .aiToolkit, datasets: [DatasetEntry]? = nil) -> TrainingSetupReport; func jsonString() -> String }` plus the private `base64url(_:)` helper.
  - `PTYSignal.trainingPrepared(TrainingSetupReport)`; parser regex `\[COMFYCOLAB_TRAINING_PREPARED:([^\]]+)\]`.
  - `ReadinessModeBox.markPrepared()` + `raceTunnelReadinessOrExit` short-circuit: when the box is `.loraTraining` and `prepared()` is true, resume with `.ready` immediately. Training sessions serve nothing on 8188 before a trainer runs, so a URL probe is unnecessary (no `readinessOverrideURL` threading).

- [x] **Step 1: Write the failing parser test**

```swift
func testParsesTrainingPreparedMarkerReport() {
    let json = #"{"drive_path":"/content/drive/MyDrive/ComfyUI_Data","engine":"ai_toolkit","venv_python":"/venv/bin/python","dirs":[{"path":"training/datasets","created":true}],"datasets":[{"path":"portrait_hd","image_count":12,"caption_count":12}],"templates":[{"id":"flux_lora_starter","path":"training/configs/ai_toolkit/flux_lora_starter.yaml","engine":"ai_toolkit","model_family":"flux"}],"web_port":8188,"telemetry_port":8199}"#
    var parser = PTYOutputParser()
    let signals = parser.feed("[COMFYCOLAB_TRAINING_PREPARED:\(Self.base64url(json))]\n", phase: .bootstrapping)
    guard case .trainingPrepared(let report)? = signals.first else { return XCTFail("expected prepared signal") }
    XCTAssertEqual(report.datasets.first?.imageCount, 12)
    XCTAssertTrue(report.dirs.first?.created ?? false)
    XCTAssertEqual(report.telemetryPort, 8199)
}

private static func base64url(_ text: String) -> String {
    Data(text.utf8).base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
}
```

- [x] **Step 2: Run to verify failure**
Run: `cd ComfyColab_App/macos/ComfyColab && swift test --filter LoRATrainingTests.testParsesTrainingPreparedMarkerReport`
(unsandboxed) Expected: FAIL — no `trainingPrepared` case.

- [x] **Step 3: Implement** the model, the decode helper, the signal case, the parser branch, and the `ReadinessModeBox.markPrepared()` short-circuit inside `raceTunnelReadinessOrExit` (training readiness = prepared marker, not `/system_stats` — nothing serves 8188 before launch, so no `readinessOverrideURL` probe was threaded).

- [x] **Step 4: Run the tests**
Run: `cd ComfyColab_App/macos/ComfyColab && swift test --filter LoRATrainingTests`
Expected: PASS.

- [x] **Step 5: Checkpoint**
Run: `git -C ComfyColab_App diff --stat -- macos/ComfyColab/Sources/ComfyColabCore`

---

### Task 6: Studio phase machine and launcher

**Files:**
- Modify: `.../Models/TrainingStudio.swift`, `.../Services/ColabOrchestrator.swift`, `.../Services/ColabOrchestrator+Training.swift`
- Creates: `.../Services/TrainingLauncher.swift`
- Modify: `.../Services/SSHCommandBuilder.swift` (`buildStartTrainingPayload`)
- Test: `.../Tests/ComfyColabCoreTests/LoRATrainingTests.swift`

**Interfaces:**
- Consumes: Task 5's `TrainingSetupReport` + its test fixtures; `ControlMasterExecuting`; `activeControlPath`.
- Test-only stub to add in `LoRATrainingTests.swift`: `final class StubTrainingControlMaster: ControlMasterExecuting` recording `lastCommand` and returning the canned `outputJSON` for `run`.
- Produces:
  - `public enum TrainingStudioPhase: Equatable, Sendable { case inactive, preparing, awaitingConfiguration(TrainingSetupReport), launching, running, completed(String?), failed(String) }` with `var canCompose: Bool`.
  - `public struct TrainingJobParams: Codable, Equatable, Sendable` (`modelFamily`, `objective`, `datasetRelativePath`, `triggerWord`, `runName`, `rank`, `alpha`, `learningRate`, `steps`, `resolutionOrFrames`, `persistHuggingFaceCache`) + `func jsonObject() -> [String: Any]` (snake_case keys).
  - `public struct TrainingJobRequest: Codable, Equatable, Sendable { let mode: String; let templateID: String?; let params: TrainingJobParams }`.
  - `public struct TrainingJobResult: Codable, Equatable, Sendable { let ok: Bool; let runName: String?; let pid: Int?; let error: String? }`.
  - `public protocol TrainingLaunching: Sendable { func launch(_ request: TrainingJobRequest, controlPath: String) async throws -> TrainingJobResult }`; `ControlMasterTrainingLauncher` holds `any ControlMasterExecuting` (the orchestrator already receives one as `controlMasterExecutor`) and passes the request JSON through `stdinData`.
  - `SSHCommandBuilder.buildStartTrainingPayload(driveDataPath: String) -> String` — reuses the existing `engineResolve` idiom (`ENGINE_DIR='/content/ComfyUIonColab/ComfyColab_App' …`) followed by `python3 -u -m comfycolab start-training --stdin-json`.
  - `ColabOrchestrator.trainingStudioPhase: TrainingStudioPhase`, `trainingStudioEnteredAt: Date?` (set when entering `.awaitingConfiguration`, cleared on launch — drives the idle timer), `startTrainingJob(_:) async`, `rescanTrainingSetup()` (runs `prepare-training --print-marker` over the control socket, updates the report).

- [x] **Step 1: Write the failing test**

```swift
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
        mode: "manual", templateID: nil,
        params: .init(modelFamily: .flux, objective: .characterConsistency,
                      datasetRelativePath: "training/datasets/portrait_hd", triggerWord: "sks hero",
                      runName: "portrait_v1", rank: 16, alpha: 8, learningRate: "5e-5",
                      steps: 800, resolutionOrFrames: "768,1024", persistHuggingFaceCache: true)))
    let phase = await orchestrator.trainingStudioPhase
    guard case .running = phase else { return XCTFail("expected running") }
    XCTAssertTrue(executor.lastCommand.contains("start-training --stdin-json"))
    XCTAssertTrue(executor.lastCommand.contains("PYTHONPATH=\"$ENGINE_DIR\""))
}
```

`setTrainingStudioPhaseForTesting` is an `internal` helper in `ColabOrchestrator` (guarded by `#if DEBUG` or plain internal) so tests can start from a prepared state without a full tunnel.

- [x] **Step 2: Run to verify failure**
Run: `cd ComfyColab_App/macos/ComfyColab && swift test --filter LoRATrainingTests.testStartTrainingJobMovesPhaseToRunning`
Expected: FAIL — no such API.

- [x] **Step 3: Implement**
Phase assignments: training `startSession` → `.preparing`; prepared marker on `.ready` → `.awaitingConfiguration(report)`; `startTrainingJob` → `.launching` then `.running` / `.failed(message)`; telemetry `completed`/`failed` in `processTrainingGuardTelemetry` → `.completed(lora)` / `.failed(...)`. Keep the auto-stop countdown rules unchanged (only on prev-active → completed).

- [x] **Step 4: Run the tests**
Run: `cd ComfyColab_App/macos/ComfyColab && swift test --filter LoRATrainingTests`
Expected: PASS.

- [x] **Step 5: Checkpoint**
Run: `git -C ComfyColab_App diff --stat -- macos/ComfyColab/Sources/ComfyColabCore/Services`

---

### Task 7: Training Studio UI

**Files:**
- Create: `.../Views/Training/TrainingStudioView.swift`, `.../Views/Training/TrainingTemplateGallery.swift`, `.../Views/Training/TrainingManualForm.swift`
- Modify: `.../Views/DashboardView.swift` (workspace routing), `.../Models/AppStrings.swift`, `.../Models/TrainingStudio.swift` (`TrainingJobDraft` validation)
- Test: `.../Tests/ComfyColabCoreTests/LoRATrainingTests.swift`

**Interfaces:**
- Consumes: `TrainingStudioPhase`, `TrainingSetupReport`, `LoRAModelFamily`, `LoRATrainingObjective`, `AppStrings`.
- Produces:
  - `public struct TrainingJobDraft: Equatable, Sendable` with `init(config: LoRATrainingConfig, report: TrainingSetupReport)`; `var validation: TrainingDraftValidation` (`.valid(TrainingJobParams)` / `.invalid(reason: TrainingDraftIssue)` with issues `missingRunName`, `emptyDataset`, `invalidSteps`, `invalidNumbers`); `mutating func selectDataset(_ path: String)`.
  - AppStrings keys: `trainingStudioTitle`, `trainingStudioSetupGpu`, `trainingStudioSetupDrive`, `trainingStudioSetupFolders` (format `%d new · %d kept`), `trainingStudioSetupEnv`, `trainingStudioSetupDatasets`, `trainingStudioModeAuto`, `trainingStudioModeManual`, `trainingStudioTrainWithTemplate`, `trainingStudioConfirmAndTrain`, `trainingStudioIdleTimer`, `trainingStudioEmptyDataset`, `trainingStudioRunNameLabel`, `trainingStudioLaunching`, `trainingStudioRunning`.
  - Idle timer reads `orchestrator.trainingStudioEnteredAt`; the `Free GPU` action calls the existing `stopSession()`.
  - `TrainingStudioView(controller:orchestrator:language:selectedGPU:)` shown when `orchestrator.activeSessionMode.isTraining`; progress pane when `.running`/`.completed`/`.failed`.

- [x] **Step 1: Write the failing validation tests**

```swift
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
}
```

- [x] **Step 2: Run to verify failure**
Run: `cd ComfyColab_App/macos/ComfyColab && swift test --filter LoRATrainingTests.testTrainingJobDraftValidationBlocksEmptyDatasetAndBadNumbers`
Expected: FAIL — `TrainingJobDraft` not defined.

- [x] **Step 3: Implement** the draft + validation, the three views (FLX cards, two-column auto gallery, manual grid, idle timer + `Free GPU` shortcut), the strings, and Dashboard routing (`case .workspace` → studio for training sessions; keep `ComfyWebView` for ComfyUI).

- [x] **Step 4: Run the tests**
Run: `cd ComfyColab_App/macos/ComfyColab && swift test --filter LoRATrainingTests`
Expected: PASS.

- [x] **Step 5: Checkpoint**
Run: `git -C ComfyColab_App diff --stat -- macos/ComfyColab/Sources/ComfyColabApp`

---

### Task 8: Re-attach, docs, full verification

**Files:**
- Modify: `.../Services/ColabOrchestrator.swift` (reconnect consumer), `ComfyColab_App/comfycolab/training.py` (metadata `state` read on re-attach path if needed), `docs/superpowers/specs/2026-12-24-comfycolab-macos-v3-roadmap-design.md` (superseded note)
- Test: `.../Tests/ComfyColabCoreTests/LoRATrainingTests.swift`

**Interfaces:**
- Consumes: everything above.
- Produces: re-attach restores `.awaitingConfiguration(report)` when the marker is prepared, `.running` when the session metadata says `state=training`; the v3 roadmap spec points at the new design doc.

- [x] **Step 1: Write the failing reattach test**

Mirror the existing `testReattachSessionRestoresLoRATrainingModeAndDualForward` setup, but emit a prepared marker and assert the studio phase:

```swift
func testReattachPreparedSessionUnlocksStudio() async throws {
    let fixture = try makePreFlightFixture()
    defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }
    let report = TrainingSetupReport.fixture()
    let reportJSON = report.jsonString()
    let marker = "[COMFYCOLAB_TRAINING_PREPARED:\(Self.base64url(reportJSON))]"
    let ptyRunner = TrainingMockPTYRunner { handle in
        DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(10)) {
            handle.emitOutput("[COMFYCOLAB_STAGE:REPO_SYNC]\n\(marker)\n[COMFYCOLAB_STAGE:REATTACHED]\n[COMFYCOLAB_STAGE:READY]\n")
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
    let phase = await orchestrator.trainingStudioPhase
    guard case .awaitingConfiguration(let restored) = phase else {
        return XCTFail("expected studio after reattach")
    }
    XCTAssertEqual(restored.datasets.count, report.datasets.count)
    await orchestrator.stopSession()
}
```

- [x] **Step 2: Run to verify failure**
Run: `cd ComfyColab_App/macos/ComfyColab && swift test --filter LoRATrainingTests.testReattachPreparedSessionUnlocksStudio`
Expected: FAIL.

- [x] **Step 3: Implement** the reconnect handling (marker path + `state=training` fallback), add the superseded line to the v3 spec.

- [x] **Step 4: Full verification**
Run, in order:
1. `cd ComfyColab_App && python3 -m unittest tests.test_training -v`
2. `cd ComfyColab_App && python3 -m unittest tests.test_comfycolab -v`
3. `cd ComfyColab_App && bash -n scripts/remote_bootstrap.sh`
4. `cd ComfyColab_App/macos/ComfyColab && swift build` (unsandboxed)
5. `cd ComfyColab_App/macos/ComfyColab && swift test` (unsandboxed)
Expected: 0 failures everywhere.

- [x] **Step 5: Final review**
Run: `git -C ComfyColab_App status --short && git -C ComfyColab_App diff --stat`
Report the file list and test counts; do not commit unless asked.
