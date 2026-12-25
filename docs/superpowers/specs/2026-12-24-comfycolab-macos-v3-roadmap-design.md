# ComfyColab macOS App v3.0 — Maintenance, In-App Optimization, Drive Explorer & LoRA Training Studio

**Status:** Approved (2026-12-24)  
**Target:** `ComfyColab_App/` (macOS Native SwiftUI + `ComfyColabCore` + Python `comfycolab` headless engine)

---

## 1. Intent & Goals

Evolve the `ComfyColab_App` v2.5.0 macOS desktop orchestrator into a maintainable, observable, multi-workload Colab GPU studio supporting both **ComfyUI Studio** and **LoRA Training Studio** (`Ostris AI-Toolkit` + `Kohya_ss`), while keeping full adherence to [`.specify/memory/constitution.md`](../../../.specify/memory/constitution.md):

1. **Single Source of Truth (`MyDrive/ComfyUI_Data/`)**: All models (`models/loras/`, etc.), workflows, training datasets (`training/datasets/`), training configs (`training/configs/`), training runs (`training/runs/`), and optional HF cache (`training/hf_cache/`) reside under `MyDrive/ComfyUI_Data/`.
2. **Single SSH Tunnel (`colab ssh --proxy-mode`)**: At most one active `colab ssh` tunnel per runtime to prevent Colab `HTTP 429` concurrency limits, multiplexing:
   - `-L 127.0.0.1:<localWebPort>:127.0.0.1:8188` (ComfyUI, AI-Toolkit UI, or Kohya_ss GUI)
   - `-L 127.0.0.1:<localTelemetryPort>:127.0.0.1:8199` (Universal Telemetry Agent in training mode)
   - OpenSSH `ControlMaster` socket using a dedicated non-PTY `Process` executor (`ControlMasterExecutor`) for binary-safe Drive file transfers, cleanup, and model downloads.
3. **Pre-Connect 2-Option Mode Choice**: Before provisioning GPU, users choose either **ComfyUI Studio** or **LoRA Training Studio** (with model-family-aware recommendations between `Ostris AI-Toolkit` and `Kohya_ss`), giving training jobs 100% of GPU VRAM and fast boot without ComfyUI custom nodes.
   - *Superseded (2026-12-25)* by `2026-12-25-training-studio-prepare-then-confirm-design.md`: the **mode** is still chosen pre-connect, but training **parameters and launch** now happen only after the runtime is prepared (GPU + Drive + folders + env → Auto/Manual → Confirm & Train).
4. **Visible In-App Optimization**: Boot profiles, GPU-matched VRAM/precision presets, SageAttention control, per-stage boot timing profiler, Compute Units cost estimation, Optimization Advisor hints, and Drive/NVMe storage health + 1-click cleanup.
5. **Interactive Drive Explorer**: Lazy-loaded hierarchical folder tree, Finder drag-and-drop dataset uploads, image thumbnails, live caption/config text editing, downloads to Mac, and safe protected-directory guards.

## 2. Architecture & Approaches Considered

| Decision Area | Chosen Approach | Trade-offs & Why |
| :--- | :--- | :--- |
| **LoRA Training Mode Integration** | **Approach A+**: Pre-connect 2-option session mode (`ComfyUI Studio` vs `LoRA Training Studio`) supporting both `Ostris AI-Toolkit` & `Kohya_ss` inside isolated `uv venv --system-site-packages` environments. | Dedicates 100% VRAM to training (avoids OOM on T4/L4), avoids dependency clashes with ComfyUI custom nodes, and matches best engine per model family (`Flux`/`Wan`/`Qwen`/`SD3.5` -> `AI-Toolkit`; `SDXL`/`Pony`/`SD1.5` -> `Kohya_ss`). |
| **Remote Web Port & Re-attach** | Standardize `127.0.0.1:8188` across all 3 runtimes + `/tmp/comfycolab_session.json` + `[COMFYCOLAB_SESSION_META:mode=...;engine=...]` marker. | Tailscale Hybrid Serve (`https://*.ts.net`), `ComfyWebView`, and session Re-attach work uniformly without port guessing. |
| **Drive Explorer Transport** | Non-PTY `ControlMasterExecutor` invoking `python3 -m comfycolab drive-fs` over the existing SSH `ControlMaster` socket. | Zero extra SSH tunnels (`429`-safe), works as soon as Drive mounts, and keeps binary `tar`/raw streams free of PTY CRLF corruption. |
| **Training Watchdog & Storage Safety** | `telemetry_agent.py` on `127.0.0.1:8199` monitoring GPU util + trainer process + sync state; write checkpoints to NVMe `/tmp` and atomically sync/export `.safetensors` to `Drive/models/loras/`. | Prevents `IdleWatchdog` from killing active training jobs, avoids Drive FUSE write stalls, and enables safe Auto-Stop on completion. |

## 3. Non-Goals

- Running ComfyUI and LoRA training concurrently in the same GPU runtime (deferred to avoid OOM/dependency conflicts).
- Forking `comfyColab_Notebook` UI features into macOS-specific workflows (only SQLite `ResourceWarning` test hygiene is synced to Notebook tests).
- Replacing `google-colab-cli==0.8.1` PTY contract or enabling macOS App Sandbox.

## 4. Rollout Phases

1. **Phase 1 — Maintenance, Modularization & CI**: Split `ColabOrchestrator.swift`, `DashboardView.swift`, and `ComfyWebView.swift`; introduce `ControlMasterExecutor`; fix Python `sqlite3` `ResourceWarning`; add Swift/Python contract tests and macOS `swift test` CI job.
2. **Phase 2 — Visible In-App Optimization Suite**: `BootProfile`, `VRAMOptimizationPreset`, SageAttention flag routing, `BootStageProfiler`, `OptimizationAdvisor`, Python `doctor --storage` / `cleanup`, and UI controls/cards.
3. **Phase 3 — Interactive Drive Explorer**: `drive_fs.py` with path-traversal/zip-slip/protected-path guards, `DriveFileService` over `ControlMasterExecutor`, and `DriveExplorerView` sidebar section.
4. **Phase 4 — LoRA Training Studio**: `SessionMode` / `LoRATrainingConfig`, `telemetry_agent.py`, `training.py` (`AI-Toolkit` + `Kohya_ss`), dual `-L` SSH forwarding, Training Guard & Auto-Stop on Complete, and adapted workspace UI.
