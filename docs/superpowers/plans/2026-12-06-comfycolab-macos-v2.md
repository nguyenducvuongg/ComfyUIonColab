# ComfyColab macOS Native (v2) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Xây dựng ứng dụng desktop native cho macOS (`ComfyColab.app`) điều phối GPU Google Colab qua `google-colab-cli` và một kết nối SSH duy nhất trong thư mục phiên bản `v2-macos-app/`, tái sử dụng 100% engine Python `comfycolab` và kho Google Drive `MyDrive/ComfyUI_Data/`, đồng thời giữ nguyên toàn vẹn mã nguồn `v1-colab-notebook/`.

**Architecture:** Kho lưu trữ được tách thành 2 thư mục song song: `v1-colab-notebook/` (giữ nguyên) và `v2-macos-app/` (chứa engine `comfycolab` mở rộng + ứng dụng SwiftUI macOS native). Ứng dụng macOS đóng vai trò Control Plane mỏng (Pre-flight, PTY cho 2 luồng OAuth, giám sát 1 kết nối OpenSSH `ProxyCommand` duy nhất, Telemetry HTTP cục bộ mỗi 5s, Idle Auto-Stop, chặn Quit/Sleep). Giao diện được thiết kế chuẩn **Apple HIG / SwiftUI**, **Dark Mode Only**, **Tiếng Việt chính / Tiếng Anh phụ**, tích hợp **Apple Liquid Glass** (`#available(macOS 26.0, *)` `.glassEffect(...)`, `GlassEffectContainer`, `.buttonStyle(.glass)` và fallback `.ultraThinMaterial` tối cho macOS 14–15). Trên Colab VM, `v2-macos-app/scripts/remote_bootstrap.sh` gọi `python3 -m comfycolab serve-headless --detach` để ComfyUI sống sót qua rớt Wi-Fi / macOS Sleep và hỗ trợ Re-attach.

**Tech Stack:** Swift 5.9+ (SDK 27.2 / Swift 6.4.2), SwiftPM (`ComfyColabCore` + `XCTest`), SwiftUI & AppKit (macOS 14.0+ với Liquid Glass macOS 26.0+), WebKit (`WKWebView`), Darwin POSIX (`forkpty`), Python `>=3.10` (`comfycolab` + `unittest`), `google-colab-cli==0.8.1`, OpenSSH, `uv`.

**Spec & Design Suite:**
- Constitution: [.specify/memory/constitution.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/.specify/memory/constitution.md)
- Specification: [spec.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/spec.md)
- Plan & Research (kèm Task 0 PoC `0.8.1`): [plan.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/plan.md), [research.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/research.md)
- Data Model & Contracts: [data-model.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/data-model.md), [contracts/](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/contracts)
- PoC & Quickstart: [quickstart.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/quickstart.md)
- Codebase Knowledge Graph: [GRAPH_REPORT.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/graphify-out/GRAPH_REPORT.md) (`314` nodes · `743` edges · `11` communities @ commit `b8757170`)

---

## Global Constraints

- **Dual-Version Isolation:** Không bao giờ chỉnh sửa bất kỳ file nào bên trong `v1-colab-notebook/`. Mọi mã nguồn v2 (Python + Swift) phải nằm trong `v2-macos-app/`.
- **Platform:** macOS `14.0+` (Sonoma / Sequoia / Tahoe+), `arm64` & `x86_64`, `swift-tools-version: 5.9`, 0 external Swift packages; Remote VM Google Colab Linux `x86_64`, Python `>=3.10`.
- **UI/UX Design Rules:** **Dark Mode Only** (`.preferredColorScheme(.dark)` + `NSAppearance(named: .darkAqua)`), **Tiếng Việt là ngôn ngữ chính (`AppLanguage.vi` mặc định), Tiếng Anh là ngôn ngữ phụ (`AppLanguage.en`)**, sử dụng **Apple Liquid Glass** (`#available(macOS 26.0, *)` `.glassEffect` / `GlassEffectContainer` / `.buttonStyle(.glass)` và dark smoked material fallback cho macOS 14–15).
- **Storage Canonical Root:** `/content/drive/MyDrive/ComfyUI_Data` (`comfycolab.config.DEFAULT_DRIVE_DATA_DIR`), giữ nguyên 37 danh mục trong [model_folders.json](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/v2-macos-app/config/model_folders.json) và không dùng `ComfyUI_Cloud`.
- **Single SSH Connection:** Tối đa **1** tiến trình `colab ssh --proxy-mode` hoạt động cho mỗi runtime để tránh `HTTP 429`; `ProxyCommand` bắt buộc dùng đường dẫn tuyệt đối tới binary `colab` và cờ `-o ExitOnForwardFailure=yes` (hỗ trợ `--force` khi reconnect).
- **Colab Tier Policy:** Chỉ hỗ trợ tài khoản trả phí (`Colab Pro`, `Pro+`, Pay-as-you-go Compute Units); không hỗ trợ Free Tier vì giới hạn `colab ssh` và điều khoản Google Colab.
- **Non-Sandboxed App:** `com.apple.security.app-sandbox = false` trong `ComfyColab.entitlements`; đóng gói `.app` bằng `v2-macos-app/macos/ComfyColab/scripts/build_app.sh` (không dùng `xcodegen` vì máy chưa cài).
- **Test Baseline & Graph Freshness:** Toàn bộ `24` unit test trong `v1-colab-notebook/tests/test_comfycolab.py` và tất cả test trong `v2-macos-app/` luôn phải PASS; chạy `/Users/nguyenducvuong/.local/bin/graphify update .` sau khi hoàn tất thay đổi code.

---

## Review Focus

1. **Drive đã mount qua SSH bị fallback sang thư mục local:** Nếu `mount_google_drive()` không phát hiện `/content/drive/MyDrive` đã tồn tại bên ngoài IPython kernel, nó sẽ rơi về `/content/ComfyUI_Data_Local`. **Pinned test:** `TestHeadlessAndPreMountDrive.test_mount_google_drive_uses_premounted_drive_in_ssh` (Task 1).
2. **Hai luồng OAuth khác nhau (`0.8.1`), mở đúp tab trình duyệt & timeout `120s` của `drivemount`:** CLI **không** tự mở browser khi `oauth2` (`token_usage=remote`, cần `shouldAutoOpenBrowser == true`), nhưng **có** tự mở browser và in `"[colab] Opened the authorization page in your default browser."` khi `drivemount` (`shouldAutoOpenBrowser == false`). **Pinned tests:** `PTYOutputParserTests.testColabRemoteOAuthVsDriveMountEnterAndTimeout`, `PTYOutputParserTests.testDoesNotDuplicateBrowserOpenWhenCLIAutoOpens` (Task 6).
3. **Đua kết nối SSH gây `HTTP 429` khi reconnect & đếm nhầm thời gian rảnh khi mất mạng:** Reconnect phải đợi tiến trình SSH cũ thoát hẳn (và dùng `--force` khi cần dọn zombie session trên Colab), còn `IdleWatchdog` phải tạm dừng khi mất kết nối. **Pinned tests:** `TestHeadlessAndPreMountDrive.test_launch_headless_detaches_server_and_writes_pid` (Task 2), `ColabOrchestratorTests.testReconnectAwaitsOldProcessExitBeforeSpawningNewTunnel` (Task 7), `TelemetryAndWatchdogTests.testWatchdogPausesIdleDuringReconnectingAndResetsOnQueue` (Task 8).
4. **Chiếm cổng `8188` trên máy Mac & `PATH` tối thiểu của GUI `.app`:** GUI app không kế thừa `~/.local/bin` nên `ProxyCommand` bắt buộc dùng đường dẫn tuyệt đối; probing tìm cổng rảnh `8188...8199` + `-o ExitOnForwardFailure=yes`. **Pinned tests:** `PreFlightServiceTests.testResolveColabAbsolutePathAndPreserveSettings` (Task 5), `SSHCommandBuilderTests.testBuildSSHArgumentsUsesAbsoluteColabPathAndFreePort` (Task 7).
5. **`WKWebView` im lặng khi upload ảnh, lưu workflow hoặc tải `blob:`:** Thiếu `WKUIDelegate` (`runOpenPanelWith`, JS `alert`/`confirm`/`prompt`) và `shouldPerformDownload` + `WKDownloadDelegate`. **Pinned test:** `WebViewPolicyTests.testBlobAndAttachmentDownloadPolicyAndUniqueDestination` (Task 10).

---

## File Structure Map

| File Path | Action | Responsibility |
| :--- | :--- | :--- |
| `v2-macos-app/comfycolab/environment.py` | Modify (`L120-L148`) | Nhận diện `/content/drive` hoặc `/content/drive/MyDrive` đã mount sẵn qua SSH trong `mount_google_drive()`. |
| `v2-macos-app/comfycolab/tunnel.py` | Modify (`L321-L475`) | Thêm `method="None"`, xuất marker `[COMFYCOLAB_STAGE:*]`, hỗ trợ `detach=True` ghi `/tmp/comfycolab_server.pid` và `/tmp/comfyui.log`. |
| `v2-macos-app/comfycolab/__init__.py` | Modify (`L55-L209`) | Thêm `launch_headless(...)` nối `launch_setup()` với `run_comfyui(method="None", ...)` và phát stage markers. |
| `v2-macos-app/comfycolab/cli.py` | Modify (`L17-L54`) | Thêm subcommand `serve-headless` và `download` gọi `downloader.py`. |
| `v2-macos-app/scripts/remote_bootstrap.sh` | Create | Script mỏng sync repo, hỗ trợ cả layout monorepo (`v2-macos-app/`) lẫn root, kiểm tra Re-attach, chạy `serve-headless --detach`, rồi `tail -F /tmp/comfyui.log`. |
| `v2-macos-app/tests/test_comfycolab.py` | Modify | Thêm `TestHeadlessAndPreMountDrive` kiểm chứng pre-mount Drive, headless detach, stage markers, `serve-headless`, `download`. |
| `v2-macos-app/macos/ComfyColab/Package.swift` | Create | SwiftPM (`swift-tools-version: 5.9`): `ComfyColabCore` library, `ComfyColab` executable (`ComfyColabApp`), `ComfyColabCoreTests` testTarget. |
| `v2-macos-app/macos/ComfyColab/scripts/build_app.sh` | Create | Build SwiftPM release binary và đóng gói `build/ComfyColab.app` kèm `Info.plist` & `ComfyColab.entitlements`. |
| `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Models/*.swift` | Create | `AppState.swift`, `GPUConfig.swift`, `AppSettings.swift`, `TelemetryModels.swift`, `AppStrings.swift` (`vi` chính / `en` phụ). |
| `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/*.swift` | Create | `PreFlightService.swift`, `PTYProcessRunner.swift`, `PTYOutputParser.swift`, `SSHCommandBuilder.swift`, `ColabOrchestrator.swift`, `TelemetryService.swift`, `IdleWatchdog.swift`, `WebViewNavigationHelper.swift`. |
| `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/...` | Create | `ComfyColabApp.swift`, `AppDelegate.swift`, `LiquidGlassTheme.swift`, `DashboardView.swift`, `AuthPromptSheet.swift`, `LogConsoleView.swift`, `MenuBarView.swift`, `SettingsView.swift`, `ComfyWebView.swift`, `ModelDownloaderSheet.swift`, `Resources/Info.plist`, `Resources/ComfyColab.entitlements`. |
| `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/*.swift` | Create | 7 file `XCTest` bao phủ Models & Localization, PreFlight, PTYParser, SSHBuilder, Orchestrator, Telemetry/Watchdog, WebViewPolicy. |

---

## Tasks

### Task 0: PoC Thực Nghiệm `google-colab-cli` (ĐÃ HOÀN TẤT)

* Đã cài `google-colab-cli==0.8.1` tại `/Users/nguyenducvuong/.local/bin/colab`.
* Đã tạo `~/.ssh/id_ed25519` + `.pub` (`0700`) và `~/.config/colab-cli/settings.json` (`{"enable_update_check": false}`).
* Đã trích xuất nguyên văn prompt `oauth2`, `drivemount`, `ssh --proxy-mode --force`, `sessions`, `status`, `stop` từ mã nguồn `colab_cli==0.8.1` vào [research.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/research.md) và [colab-cli-pty-ssh.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/contracts/colab-cli-pty-ssh.md).

---

### Task 1: Hỗ Trợ Pre-mounted Google Drive Trong `v2-macos-app/comfycolab/environment.py`

**Files:**
- Modify: `v2-macos-app/comfycolab/environment.py:120-148`
- Test: `v2-macos-app/tests/test_comfycolab.py`

**Interfaces:**
- Modifies: `mount_google_drive(connect_drive=True, drive_data_path=DEFAULT_DRIVE_DATA_DIR, drive_mount_root="/content/drive") -> str`
- Preserves: Existing Jupyter notebook behavior when `/content/drive/MyDrive` is not yet mounted.

- [ ] **Step 1: Write failing test in `v2-macos-app/tests/test_comfycolab.py`**

```python
class TestHeadlessAndPreMountDrive(unittest.TestCase):
    def test_mount_google_drive_uses_premounted_drive_in_ssh(self):
        from comfycolab.environment import mount_google_drive

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_premount_")
        try:
            drive_root = os.path.join(tmp_dir, "drive")
            mydrive = os.path.join(drive_root, "MyDrive")
            target_data = os.path.join(mydrive, "ComfyUI_Data")
            os.makedirs(mydrive, exist_ok=True)

            with patch("comfycolab.environment.os.path.ismount", return_value=False), \
                 patch.dict("sys.modules", {"google.colab": None}):
                resolved = mount_google_drive(
                    connect_drive=True,
                    drive_data_path=target_data,
                    drive_mount_root=drive_root,
                )
            self.assertEqual(resolved, target_data)
            self.assertTrue(os.path.isdir(target_data))
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd v2-macos-app && python3 -m unittest tests.test_comfycolab.TestHeadlessAndPreMountDrive.test_mount_google_drive_uses_premounted_drive_in_ssh -v`
Expected: FAIL (`TypeError: mount_google_drive() got an unexpected keyword argument 'drive_mount_root'`).

- [ ] **Step 3: Implement pre-mounted Drive detection in `v2-macos-app/comfycolab/environment.py`**

Before attempting `from google.colab import drive`, check `if os.path.ismount(drive_mount_root) or os.path.isdir(os.path.join(drive_mount_root, "MyDrive")):` — if true, ensure `os.makedirs(drive_data_path, exist_ok=True)` and return `drive_data_path` without falling back to `DEFAULT_LOCAL_DATA_DIR`.

- [ ] **Step 4: Run test suite**

Run: `cd v2-macos-app && python3 -m unittest discover -s tests -v`
Expected: PASS (25/25 OK).

- [ ] **Step 5: Commit**

```bash
git add v2-macos-app/comfycolab/environment.py v2-macos-app/tests/test_comfycolab.py
git commit -m "feat(v2-env): detect pre-mounted Google Drive in SSH sessions"
```

---

### Task 2: Chế Độ Headless, Stage Markers & Detached Server (`v2-macos-app/comfycolab/tunnel.py`, `__init__.py`)

**Files:**
- Modify: `v2-macos-app/comfycolab/tunnel.py:321-475`
- Modify: `v2-macos-app/comfycolab/__init__.py:55-209`
- Test: `v2-macos-app/tests/test_comfycolab.py`

**Interfaces:**
- Consumes: `mount_google_drive()` (Task 1), `launch_setup()`, `build_comfyui_launch_args()`, `kill_existing_processes()`, `validate_and_heal_symlinks()`, `wait_for_port()`.
- Produces:
  - `run_comfyui(..., method="Colab-Proxy", detach=False, pid_file="/tmp/comfycolab_server.pid", log_file="/tmp/comfyui.log")` supporting `method="None"`.
  - `launch_headless(connect_drive=True, drive_path=DEFAULT_DRIVE_DATA_DIR, use_backup=True, update_nodes=True, install_video_nodes=True, force_reinstall=False, sync_output_input=True, port=8188, detach=True, extra_args="--preview-method auto --enable-cors-header", comfyui_dir=DEFAULT_COMFYUI_DIR, pid_file="/tmp/comfycolab_server.pid", log_file="/tmp/comfyui.log") -> int`.

- [ ] **Step 1: Write failing tests in `v2-macos-app/tests/test_comfycolab.py`**

```python
    def test_launch_headless_detaches_server_and_writes_pid(self):
        from comfycolab.tunnel import run_comfyui

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_detach_")
        try:
            data_dir = os.path.join(tmp_dir, "drive_data")
            comfy_dir = os.path.join(tmp_dir, "ComfyUI")
            os.makedirs(comfy_dir, exist_ok=True)
            pid_file = os.path.join(tmp_dir, "server.pid")
            log_file = os.path.join(tmp_dir, "comfyui.log")

            class FakeProc:
                pid = 42424

            with patch("comfycolab.tunnel.kill_existing_processes"), \
                 patch("comfycolab.tunnel.validate_and_heal_symlinks"), \
                 patch("comfycolab.tunnel.ensure_pixaroma_latest"), \
                 patch("comfycolab.tunnel.importlib.util.find_spec", return_value=object()), \
                 patch("comfycolab.tunnel.subprocess.Popen", return_value=FakeProc()) as popen_mock, \
                 patch("comfycolab.tunnel.wait_for_port", return_value=True):
                rc = run_comfyui(
                    method="None",
                    port=8188,
                    local_only_bind=True,
                    data_dir=data_dir,
                    comfyui_dir=comfy_dir,
                    detach=True,
                    pid_file=pid_file,
                    log_file=log_file,
                )

            self.assertEqual(rc, 0)
            self.assertTrue(popen_mock.call_args.kwargs.get("start_new_session"))
            with open(pid_file, "r", encoding="utf-8") as pf:
                self.assertEqual(pf.read().strip(), "42424")
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_launch_headless_skips_tunnel_and_emits_stages(self):
        from comfycolab import launch_headless

        buf = io.StringIO()
        with patch("comfycolab.launch_setup") as mock_setup, \
             patch("comfycolab.start_comfyui_and_tunnel", return_value=0) as mock_start, \
             redirect_stdout(buf):
            rc = launch_headless(drive_path="/tmp/d", port=8188, detach=True, sync_output_input=False)

        self.assertEqual(rc, 0)
        mock_setup.assert_called_once()
        self.assertEqual(mock_start.call_args.kwargs["method"], "None")
        self.assertTrue(mock_start.call_args.kwargs["detach"])
        self.assertIn("[COMFYCOLAB_STAGE:LAUNCHING]", buf.getvalue())
```

- [ ] **Step 2: Run tests to verify failure**

Run: `cd v2-macos-app && python3 -m unittest tests.test_comfycolab.TestHeadlessAndPreMountDrive -v`
Expected: FAIL (`ImportError: cannot import name 'launch_headless'`).

- [ ] **Step 3: Implement `method="None"`, detached server spawn & stage markers in `v2-macos-app/comfycolab/tunnel.py` and `v2-macos-app/comfycolab/__init__.py`**

1. `tunnel.py`: Skip proxy/Tailscale/Cloudflare when `method == "None"`, force `use_local_only = bool(local_only_bind)`. When `detach=True`, spawn `subprocess.Popen` with `stdin=subprocess.DEVNULL`, `stdout=log_f`, `stderr=subprocess.STDOUT`, `start_new_session=True`, `close_fds=True`, write `pid_file`, wait via `wait_for_port(port, timeout=180)`, emit `[COMFYCOLAB_STAGE:READY]` and return `0` (or `1` on timeout). Keep existing `run_comfyui` return behavior when `detach=False`.
2. `__init__.py`: Add `sync_output_input=True` parameter to `launch_setup`, emit `[COMFYCOLAB_STAGE:DRIVE_CHECK]`, `COMFY_CORE`, `SYMLINKS`, `PATCHES`, `CUSTOM_NODES` markers, add `detach/pid_file/log_file` forwarding in `start_comfyui_and_tunnel`, and add `launch_headless(...)` emitting `[COMFYCOLAB_STAGE:LAUNCHING]`.

- [ ] **Step 4: Run test suite**

Run: `cd v2-macos-app && python3 -m unittest discover -s tests -v`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add v2-macos-app/comfycolab/tunnel.py v2-macos-app/comfycolab/__init__.py v2-macos-app/tests/test_comfycolab.py
git commit -m "feat(v2-engine): add headless detached execution and stage markers"
```

---

### Task 3: CLI `serve-headless`, `download` & Thin Launcher `v2-macos-app/scripts/remote_bootstrap.sh`

**Files:**
- Modify: `v2-macos-app/comfycolab/cli.py:17-54`
- Create: `v2-macos-app/scripts/remote_bootstrap.sh`
- Test: `v2-macos-app/tests/test_comfycolab.py`

**Interfaces:**
- Consumes: `launch_headless()` (Task 2), `download_model_file()`, `process_batch_text()`, `load_or_save_tokens()`.
- Produces: `comfycolab serve-headless`, `comfycolab download`, and executable `v2-macos-app/scripts/remote_bootstrap.sh`.

- [ ] **Step 1: Write failing CLI tests in `v2-macos-app/tests/test_comfycolab.py`**

```python
    def test_cli_serve_headless_and_download_subcommands(self):
        with patch("comfycolab.launch_headless", return_value=0) as mock_headless:
            rc = cli.main([
                "serve-headless",
                "--drive-path", "/tmp/drive_data",
                "--port", "8190",
                "--no-update-nodes",
                "--detach",
            ])
        self.assertEqual(rc, 0)
        self.assertEqual(mock_headless.call_args.kwargs["drive_path"], "/tmp/drive_data")
        self.assertEqual(mock_headless.call_args.kwargs["port"], 8190)
        self.assertFalse(mock_headless.call_args.kwargs["update_nodes"])
        self.assertTrue(mock_headless.call_args.kwargs["detach"])

        with patch("comfycolab.downloader.load_or_save_tokens", return_value=("", "")), \
             patch("comfycolab.downloader.download_model_file", return_value=True) as mock_dl:
            rc_dl = cli.main([
                "download",
                "--drive-path", "/tmp/drive_data",
                "--url", "https://example.com/model.safetensors",
                "--folder", "loras",
                "--filename", "custom.safetensors",
            ])
        self.assertEqual(rc_dl, 0)
        self.assertEqual(mock_dl.call_args.args[0], "https://example.com/model.safetensors")
        self.assertEqual(mock_dl.call_args.args[1], "loras")
        self.assertEqual(mock_dl.call_args.kwargs["custom_name"], "custom.safetensors")
```

- [ ] **Step 2: Run test to verify failure**

Run: `cd v2-macos-app && python3 -m unittest tests.test_comfycolab.TestHeadlessAndPreMountDrive.test_cli_serve_headless_and_download_subcommands -v`
Expected: FAIL (`SystemExit: 2`).

- [ ] **Step 3: Implement `serve-headless` + `download` in `v2-macos-app/comfycolab/cli.py` and write `v2-macos-app/scripts/remote_bootstrap.sh`**

- In `cli.py`: add `serve-headless` (`--drive-path`, `--comfyui-dir`, `--port`, `--update-nodes/--no-update-nodes`, `--install-video-nodes/--no-install-video-nodes`, `--use-backup/--no-backup`, `--sync-output-input/--no-sync-output-input`, `--detach/--no-detach`, `--extra-args`) and `download` (`--drive-path`, `--url`, `--folder`, `--filename`, `--batch-file`, `--skip-existing/--no-skip-existing`).
- In `v2-macos-app/scripts/remote_bootstrap.sh` (`chmod +x`): parse flags, emit `[COMFYCOLAB_STAGE:REPO_SYNC]`, shallow clone/update `/content/ComfyUIonColab`, resolve `ENGINE_DIR` (`/content/ComfyUIonColab/v2-macos-app` if `comfycolab/` exists there else `/content/ComfyUIonColab`), check `/tmp/comfycolab_server.pid` + `curl -sf http://127.0.0.1:${PORT}/system_stats` for Re-attach (`[COMFYCOLAB_STAGE:READY]`), otherwise run `PYTHONPATH="${ENGINE_DIR}" python3 -u -m comfycolab serve-headless --detach ...`, then `exec tail -n 100 -F /tmp/comfyui.log`.

- [ ] **Step 4: Run test suite & bash syntax check**

Run: `cd v2-macos-app && python3 -m unittest discover -s tests -v && bash -n scripts/remote_bootstrap.sh`
Expected: PASS (`OK` + syntax exit `0`).

- [ ] **Step 5: Commit**

```bash
git add v2-macos-app/comfycolab/cli.py v2-macos-app/scripts/remote_bootstrap.sh v2-macos-app/tests/test_comfycolab.py
git commit -m "feat(v2-cli): add serve-headless, download subcommands and remote_bootstrap.sh"
```

---

### Task 4: Khởi Tạo SwiftPM Package, Entitlements, Models & Localization (`AppStrings`)

**Files:**
- Create: `v2-macos-app/macos/ComfyColab/Package.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Resources/Info.plist`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Resources/ComfyColab.entitlements`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Models/AppState.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Models/GPUConfig.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Models/AppSettings.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Models/TelemetryModels.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Models/AppStrings.swift`
- Test: `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/ModelsAndStateTests.swift`

**Interfaces:**
- Produces: `AppState`, `DrivePromptKind`, `BootstrapStage`, `AppError`, `GPUType`, `GPUConfig`, `OpenMode`, `AppLanguage` (`.vi` default, `.en` secondary), `AppSettings`, `TelemetrySnapshot`, `ColabSessionRecord`, `DownloadMode`, `ModelDownloadRequest`, `AppStrings` (`AppStringKey` covering every UI label/status/error in `.vi` and `.en`).

- [ ] **Step 1: Scaffold `Package.swift` (`swift-tools-version: 5.9`, `.macOS(.v14)`), `Info.plist`, and `ComfyColab.entitlements` (`com.apple.security.app-sandbox = false`)**

Important: Do **not** include `Resources/` in SwiftPM automatic target source scanning without excluding/copying cleanly so `swift build` produces zero resource warnings. Put `Resources/` outside SwiftPM target paths or exclude `Resources` in `Package.swift` (and bundle them in `scripts/build_app.sh` in Task 12!).

- [ ] **Step 2: Write failing tests in `ModelsAndStateTests.swift`**

```swift
import XCTest
@testable import ComfyColabCore

final class ModelsAndStateTests: XCTestCase {
    func testAppSettingsDefaultsAndValidation() throws {
        let settings = AppSettings.default
        XCTAssertEqual(settings.sessionName, "comfy-app")
        XCTAssertEqual(settings.driveDataPath, "/content/drive/MyDrive/ComfyUI_Data")
        XCTAssertEqual(settings.preferredLocalPort, 8188)
        XCTAssertEqual(settings.idleStopMinutes, 20)
        XCTAssertEqual(settings.openMode, .externalBrowser)
        XCTAssertEqual(settings.language, .vi)
        XCTAssertTrue(AppSettings.isValidSessionName("comfy-app"))
        XCTAssertFalse(AppSettings.isValidSessionName("bad session!"))
    }

    func testGPUConfigColabArgumentsAndLocalizationParity() {
        let config = GPUConfig(gpuType: .a100, highMem: true)
        XCTAssertEqual(config.newCommandArguments(sessionName: "comfy-app"), ["new", "-s", "comfy-app", "--gpu", "A100", "--high-mem"])
        XCTAssertEqual(BootstrapStage.REPO_SYNC.progress, 0.10, accuracy: 0.001)
        XCTAssertEqual(BootstrapStage.READY.progress, 1.00, accuracy: 0.001)

        for key in AppStringKey.allCases {
            XCTAssertFalse(AppStrings.text(key, language: .vi).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(AppStrings.text(key, language: .en).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}
```

- [ ] **Step 3: Run `swift test` to verify compilation fails before models exist**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter ModelsAndStateTests`
Expected: FAIL.

- [ ] **Step 4: Implement `AppState.swift`, `GPUConfig.swift`, `AppSettings.swift`, `TelemetryModels.swift`, `AppStrings.swift` (plus temporary minimal `ComfyColabApp/main.swift` placeholder until Task 9 so SwiftPM target builds cleanly)**

- [ ] **Step 5: Run `swift test`**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter ModelsAndStateTests`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add v2-macos-app/macos/ComfyColab
git commit -m "feat(v2-macos): scaffold SwiftPM models, entitlements and VI/EN localization"
```

---

### Task 5: `PreFlightService` (Tìm `colab`, Cài 1-Click, Ed25519 & `settings.json`)

**Files:**
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/PreFlightService.swift`
- Test: `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/PreFlightServiceTests.swift`

**Interfaces:**
- Produces:
  - `public struct PreFlightReport: Equatable, Sendable { public let colabBinaryURL: URL?; public let hasSSHKey: Bool; public let updateCheckDisabled: Bool; public let uvBinaryURL: URL? }`
  - `public final class PreFlightService`: `inspectEnvironment()`, `resolveBinaryPath(named:searchPaths:envPath:)`, `installColabCLI()`, `ensureEd25519Key()`, `ensureSettingsDisableUpdateCheck(settingsURL:)`.

- [ ] **Step 1: Write failing tests in `PreFlightServiceTests.swift` (pins Review Focus #4)**

```swift
    func testResolveColabAbsolutePathAndPreserveSettings() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let binDir = tmpDir.appendingPathComponent("bin")
        try FileManager.default.createDirectory(at: binDir, withIntermediateDirectories: true)
        let colabBin = binDir.appendingPathComponent("colab")
        FileManager.default.createFile(atPath: colabBin.path, contents: Data("#!/bin/sh\n".utf8), attributes: [.posixPermissions: 0o755])

        let service = PreFlightService(homeDirectory: tmpDir, extraSearchDirectories: [binDir])
        let resolved = service.resolveBinaryPath(named: "colab", searchPaths: [binDir], envPath: nil)
        XCTAssertEqual(resolved?.path, colabBin.path)

        let settingsURL = tmpDir.appendingPathComponent(".config/colab-cli/settings.json")
        try FileManager.default.createDirectory(at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"custom_flag": true, "enable_update_check": true}"#.utf8).write(to: settingsURL)

        try service.ensureSettingsDisableUpdateCheck(settingsURL: settingsURL)
        let updated = try JSONSerialization.jsonObject(with: Data(contentsOf: settingsURL)) as? [String: Any]
        XCTAssertEqual(updated?["enable_update_check"] as? Bool, false)
        XCTAssertEqual(updated?["custom_flag"] as? Bool, true)
    }
```

- [ ] **Step 2: Run test to verify failure**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter PreFlightServiceTests`
Expected: FAIL.

- [ ] **Step 3: Implement `PreFlightService.swift`**

- [ ] **Step 4: Run test**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter PreFlightServiceTests`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/PreFlightService.swift v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/PreFlightServiceTests.swift
git commit -m "feat(v2-macos): implement PreFlightService with absolute path lookup and settings preservation"
```

---

### Task 6: `PTYProcessRunner` (`forkpty`) & `PTYOutputParser` (Khóa Theo `colab-cli==0.8.1`)

**Files:**
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/PTYProcessRunner.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/PTYOutputParser.swift`
- Test: `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/PTYOutputParserTests.swift`

**Interfaces:**
- Consumes: `BootstrapStage`, `DrivePromptKind`, `AppError` (Task 4).
- Produces:
  - `public enum ParsePhase: Sendable { case provisioning, driveMount, bootstrapping }`
  - `public enum PTYSignal: Equatable, Sendable { case colabAuthRequired(URL), driveAuthRequired(URL?, DrivePromptKind), driveAuthPropagated, bootstrapStage(BootstrapStage), errorDetected(AppError) }`
  - `public struct PTYOutputParser`: `feed(_ chunk: String, phase: ParsePhase) -> [PTYSignal]`, `static func shouldAutoOpenBrowser(for phase: ParsePhase, output: String) -> Bool`
  - `public protocol PTYHandleProtocol: Sendable`: `sendInput(_:)`, `terminateGracefully(timeout:)`, `waitUntilExit()`
  - `public protocol PTYRunning: Sendable` & `public final class PTYProcessRunner: PTYRunning`.

- [ ] **Step 1: Write failing tests in `PTYOutputParserTests.swift` using verbatim `0.8.1` outputs (pins Review Focus #2)**

```swift
    func testColabRemoteOAuthVsDriveMountEnterAndTimeout() {
        var parser = PTYOutputParser()
        let signals = parser.feed(
            "To authorize colab-cli, visit this URL in any browser:\n\n  https://accounts.google.com/o/oauth2/auth?client_id=764&token_usage=remote\n\nAfter approving, Google will display an authorization code.\nEnter the authorization code: ",
            phase: .provisioning
        )
        XCTAssertTrue(signals.contains { if case .colabAuthRequired(let u) = $0 { return u.absoluteString.contains("token_usage=remote") }; return false })

        var driveParser = PTYOutputParser()
        let driveSignals = driveParser.feed(
            "[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\n\nhttps://accounts.google.com/o/oauth2/v2/auth?scope=drive\n\n[colab] Opened the authorization page in your default browser.\nPress Enter after you have granted access... ",
            phase: .driveMount
        )
        XCTAssertTrue(driveSignals.contains { if case .driveAuthRequired(_, .pressEnter) = $0 { return true }; return false })

        let errSignals = driveParser.feed("ValueError: mount failed", phase: .driveMount)
        XCTAssertTrue(errSignals.contains(.errorDetected(.driveMountTimeout)))
    }

    func testDoesNotDuplicateBrowserOpenWhenCLIAutoOpens() {
        let driveOutput = "[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\nhttps://accounts.google.com/o/oauth2/auth?x=1\n[colab] Opened the authorization page in your default browser.\nPress Enter after you have granted access... "
        var parser = PTYOutputParser()
        let signals = parser.feed(driveOutput, phase: .driveMount)
        XCTAssertEqual(signals.count, 1)
        XCTAssertFalse(PTYOutputParser.shouldAutoOpenBrowser(for: .driveMount, output: driveOutput))

        let colabOutput = "To authorize colab-cli, visit this URL in any browser:\n  https://accounts.google.com/o/oauth2/auth?token_usage=remote"
        XCTAssertTrue(PTYOutputParser.shouldAutoOpenBrowser(for: .provisioning, output: colabOutput))
    }
```

- [ ] **Step 2: Run test to verify failure**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter PTYOutputParserTests`
Expected: FAIL.

- [ ] **Step 3: Implement `PTYProcessRunner.swift` and `PTYOutputParser.swift`**

Include exact `0.8.1` matchers: `[colab] Opened the authorization page in your default browser.`, `Press Enter after you have granted access...`, `[colab] Credentials propagated. Resuming mount...`, `[colab] Drive credentials could not be propagated`, `SSH session limit reached (HTTP 429)` / `Already-active SSH session (HTTP 429)`, `Allocation refused (precondition failed)` / `HTTP 502` / `503` / `504`, `Backend rejected accelerator` / `Forbidden (HTTP 403)`.

- [ ] **Step 4: Run test**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter PTYOutputParserTests`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/PTYProcessRunner.swift v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/PTYOutputParser.swift v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/PTYOutputParserTests.swift
git commit -m "feat(v2-macos): implement forkpty PTYProcessRunner and colab-cli 0.8.1 PTYOutputParser"
```

---

### Task 7: `SSHCommandBuilder` & `ColabOrchestrator` (Single Tunnel, `--force` Reconnect & Re-attach)

**Files:**
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/SSHCommandBuilder.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/ColabOrchestrator.swift`
- Test: `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/SSHCommandBuilderTests.swift`
- Test: `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/ColabOrchestratorTests.swift`

**Interfaces:**
- Consumes: `PreFlightService` (Task 5), `PTYProcessRunner` & `PTYOutputParser` (Task 6), `TelemetryService` & `IdleWatchdog` (Task 8 protocol).
- Produces:
  - `SSHCommandBuilder`: `findFreeLocalPort`, `buildTunnelArguments(..., forceSSH: Bool)`, `buildRemoteBootstrapShellCommand`, `buildDownloadCommand`, `redactedLogPreview`.
  - `@MainActor ColabOrchestrator`: `state`, `logs`, `telemetry`, `existingSessions`, `checkExistingSessions()`, `startSession(gpu:)`, `reattachSession(_:)`, `submitAuthInput(_:)`, `stopSession()`, `handleUnexpectedTunnelDisconnect()`.

- [ ] **Step 1: Write failing tests in `SSHCommandBuilderTests.swift` & `ColabOrchestratorTests.swift` (pins Review Focus #3 & #4)**

```swift
// SSHCommandBuilderTests.swift
    func testBuildSSHArgumentsUsesAbsoluteColabPathAndFreePort() {
        let freePort = SSHCommandBuilder.findFreeLocalPort(in: 8188...8199) { port in port != 8188 }
        XCTAssertEqual(freePort, 8189)

        let args = SSHCommandBuilder.buildTunnelArguments(
            colabBinaryPath: "/Users/test/.local/bin/colab",
            sessionName: "comfy-app",
            localPort: 8189,
            remotePort: 8188,
            controlPath: "/tmp/comfycolab-ctrl.sock",
            forceSSH: true,
            remoteCommand: "bash -lc 'echo ok'"
        )
        XCTAssertTrue(args.contains("127.0.0.1:8189:127.0.0.1:8188"))
        XCTAssertTrue(args.contains("ProxyCommand=/Users/test/.local/bin/colab ssh --proxy-mode --force -s comfy-app"))
        XCTAssertTrue(args.contains("ExitOnForwardFailure=yes"))
    }
```

```swift
// ColabOrchestratorTests.swift
    func testReconnectAwaitsOldProcessExitBeforeSpawningNewTunnel() async {
        var events: [String] = []
        let mockFactory = MockTunnelFactory(
            onTerminate: { id in events.append("terminated-\(id)") },
            onSpawn: { id in events.append("spawned-\(id)") }
        )
        let orchestrator = await ColabOrchestrator(tunnelFactory: mockFactory, reconnectCooldownSeconds: 0.05)
        await orchestrator.seedReadyStateForTesting(localPort: 8188)
        await orchestrator.handleUnexpectedTunnelDisconnect()

        XCTAssertEqual(events, ["terminated-1", "spawned-2"])
        let currentState = await orchestrator.state
        XCTAssertEqual(currentState, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
    }

    func testReattachDiscoversExistingComfyAppSession() async {
        let mockCLI = MockSessionDiscovery(sessions: [ColabSessionRecord(id: "comfy-app", gpu: "T4", status: "running", source: .cli)])
        let orchestrator = await ColabOrchestrator(sessionDiscovery: mockCLI)
        await orchestrator.checkExistingSessions()
        let found = await orchestrator.existingSessions
        XCTAssertEqual(found.map(\.id), ["comfy-app"])
    }
```

- [ ] **Step 2: Run tests to verify failure**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter "SSHCommandBuilderTests|ColabOrchestratorTests"`
Expected: FAIL.

- [ ] **Step 3: Implement `SSHCommandBuilder.swift` and `ColabOrchestrator.swift`**

Note: Parse `colab sessions` line format `[name] endpoint | Hardware: X | Shape: Y | Variant: Z` AND fallback to reading `~/.config/colab-cli/sessions.json`; use `forceSSH: true` on `reconnectTunnel()` so stale server `sshd` from a dropped Wi-Fi never blocks with `HTTP 429`.

- [ ] **Step 4: Run tests**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter "SSHCommandBuilderTests|ColabOrchestratorTests"`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/SSHCommandBuilder.swift v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/ColabOrchestrator.swift v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/SSHCommandBuilderTests.swift v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/ColabOrchestratorTests.swift
git commit -m "feat(v2-macos): implement SSHCommandBuilder and ColabOrchestrator with --force reconnect"
```

---

### Task 8: `TelemetryService` & `IdleWatchdog` (Bảo Vệ Compute Units)

**Files:**
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/TelemetryService.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/IdleWatchdog.swift`
- Test: `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/TelemetryAndWatchdogTests.swift`

**Interfaces:**
- Consumes: `TelemetrySnapshot`, `AppSettings.idleStopMinutes`.
- Produces: `WatchdogAction`, `IdleWatchdog`, `TelemetryService` (`decode(systemStatsData:queueData:idleSeconds:fetchedAt:)`, `fetchSnapshot(baseURL:idleSeconds:)`).

- [ ] **Step 1: Write failing tests in `TelemetryAndWatchdogTests.swift` (pins Review Focus #3)**

```swift
    func testWatchdogPausesIdleDuringReconnectingAndResetsOnQueue() {
        var watchdog = IdleWatchdog()
        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: true, deltaSeconds: 600, limitMinutes: 20), .none)
        XCTAssertEqual(watchdog.idleSeconds, 600, accuracy: 0.1)

        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: false, deltaSeconds: 900, limitMinutes: 20), .none)
        XCTAssertEqual(watchdog.idleSeconds, 600, accuracy: 0.1)

        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: true, deltaSeconds: 480, limitMinutes: 20), .sendPreStopWarning(remainingSeconds: 120))

        XCTAssertEqual(watchdog.step(queueActive: true, isConnected: true, deltaSeconds: 5, limitMinutes: 20), .none)
        XCTAssertEqual(watchdog.idleSeconds, 0, accuracy: 0.1)
    }

    func testDecodeComfySystemStatsAndQueuePayloads() throws {
        let statsJSON = Data(#"{"system":{"ram_total":1000,"ram_free":400},"devices":[{"name":"cuda:0 Tesla T4","vram_total":16000,"vram_free":12000}]}"#.utf8)
        let queueJSON = Data(#"{"queue_running":[["id1"]],"queue_pending":[["id2"],["id3"]]}"#.utf8)
        let snap = try TelemetryService.decode(systemStatsData: statsJSON, queueData: queueJSON, idleSeconds: 15)
        XCTAssertEqual(snap.gpuName, "cuda:0 Tesla T4")
        XCTAssertEqual(snap.vramTotalBytes, 16000)
        XCTAssertEqual(snap.vramUsedBytes, 4000)
        XCTAssertEqual(snap.ramUsedBytes, 600)
        XCTAssertEqual(snap.queueRunningCount, 1)
        XCTAssertEqual(snap.queuePendingCount, 2)
    }
```

- [ ] **Step 2: Run test to verify failure**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter TelemetryAndWatchdogTests`
Expected: FAIL.

- [ ] **Step 3: Implement `TelemetryService.swift` & `IdleWatchdog.swift`**

- [ ] **Step 4: Run test**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter TelemetryAndWatchdogTests`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/TelemetryService.swift v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/IdleWatchdog.swift v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/TelemetryAndWatchdogTests.swift
git commit -m "feat(v2-macos): implement HTTP TelemetryService and reconnect-aware IdleWatchdog"
```

---

### Task 9: Giao Diện Native Apple HIG Liquid Glass Dark-Mode MVP (`LiquidGlassTheme` + Views)

**Files:**
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift`
- Create/Update: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/AppDelegate.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/AuthPromptSheet.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/LogConsoleView.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/SettingsView.swift`

**Design Requirements (Apple HIG / Dark Mode Only / Liquid Glass / VI Primary + EN Secondary):**
- **Dark Mode Only:** `.preferredColorScheme(.dark)` on `WindowGroup`, `Settings`, `MenuBarExtra` + `NSApp.appearance = NSAppearance(named: .darkAqua)` in `AppDelegate`.
- **Liquid Glass System (`LiquidGlassTheme.swift`):**
  - Obsidian dark canvas with animated state-reactive ambient radial glow (`indigo` idle, `amber` auth/provisioning, `mint/emerald` ready, `orange` reconnecting, `red` error).
  - `LiquidGlassContainer` wrapping SwiftUI `GlassEffectContainer(spacing:)` on `#available(macOS 26.0, *)` (`VStack`/`HStack` group fallback on macOS 14–15).
  - `.liquidGlassCard(cornerRadius:tint:interactive:)` applying `.glassEffect(.regular.tint(tint).interactive(interactive), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))` on `#available(macOS 26.0, *)` and `.ultraThinMaterial` + dark translucent fill + specular hairline border on macOS 14–15.
  - `.liquidGlassPill(tint:interactive:)` using `Capsule()` + `.glassEffect(...)` on `#available(macOS 26.0, *)`.
  - `.liquidGlassButton(prominent:tint:)` using `.buttonStyle(.glass)` (`#available(macOS 26.0, *)`) / `.buttonStyle(.glass(.regular.tint(tint)))` (`#available(macOS 26.1, *)`) with clean dark glass button fallback on macOS 14–15.
- **Language:** Default Vietnamese (`AppSettings.language == .vi`) across every title, badge, step, button, notification, and error message, with English toggle (`AppLanguage.en`) inside `SettingsView`.

- [ ] **Step 1: Implement `LiquidGlassTheme.swift`, `AppDelegate.swift` (darkAqua + Quit/Sleep interception + UNUserNotificationCenter), and `ComfyColabApp.swift` (remove placeholder `main.swift` if created in Task 4)**
- [ ] **Step 2: Implement `DashboardView.swift`, `AuthPromptSheet.swift`, `LogConsoleView.swift`, `MenuBarView.swift`, `SettingsView.swift`**

Include: Colab Pro/PAYG transparency badge, Pre-flight 1-click fix banner (`colab`, `id_ed25519`, `settings.json`), Re-attach banner for existing `comfy-app`, GPU segmented selector (`T4/L4/G4/A100/H100`) + High-RAM toggle, 4-stage progress card, monospaced VRAM/RAM telemetry meters, External Browser auto-launch, and Menu Bar quick status + emergency Stop GPU.

- [ ] **Step 3: Build & test**

Run: `cd v2-macos-app/macos/ComfyColab && swift build && swift test`
Expected: 0 errors, all `ComfyColabCoreTests` pass.

- [ ] **Step 4: Commit**

```bash
git add v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp
git commit -m "feat(v2-ui): implement Dark Mode Liquid Glass macOS MVP in Vietnamese/English"
```

---

### Task 10: Nhúng `ComfyWebView` Đầy Đủ (`WKUIDelegate` + `WKDownloadDelegate` + Dark Glass Toolbar)

**Files:**
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/WebViewNavigationHelper.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyWebView.swift`
- Modify: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift`
- Test: `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/WebViewPolicyTests.swift`

**Interfaces:**
- Produces: `WebViewNavigationHelper` (`shouldDownload(shouldPerformDownload:scheme:)`, `uniqueDestinationURL(in:suggestedFilename:fileExists:)`).
- UI Behavior: `WKUIDelegate` (`runOpenPanelWith`, `runJavaScriptAlertPanelWithMessage`, `runJavaScriptConfirmPanelWithMessage`, `runJavaScriptTextInputPanelWithPrompt`), `WKNavigationDelegate` + `WKDownloadDelegate`, native drag-drop & Edit shortcuts, and Liquid Glass floating toolbar with **"Mở trên trình duyệt ngoài"** + **"Làm mới"**.

- [ ] **Step 1: Write failing tests in `WebViewPolicyTests.swift` (pins Review Focus #5)**

```swift
    func testBlobAndAttachmentDownloadPolicyAndUniqueDestination() {
        XCTAssertTrue(WebViewNavigationHelper.shouldDownload(shouldPerformDownload: true, scheme: "blob"))
        XCTAssertTrue(WebViewNavigationHelper.shouldDownload(shouldPerformDownload: false, scheme: "blob"))
        XCTAssertFalse(WebViewNavigationHelper.shouldDownload(shouldPerformDownload: false, scheme: "http"))

        let dir = URL(fileURLWithPath: "/Users/test/Downloads")
        let taken: Set<String> = ["/Users/test/Downloads/output.png", "/Users/test/Downloads/output_1.png"]
        let resolved = WebViewNavigationHelper.uniqueDestinationURL(in: dir, suggestedFilename: "output.png") { taken.contains($0.path) }
        XCTAssertEqual(resolved.lastPathComponent, "output_2.png")
    }
```

- [ ] **Step 2: Run test to verify failure**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter WebViewPolicyTests`
Expected: FAIL.

- [ ] **Step 3: Implement `WebViewNavigationHelper.swift`, `ComfyWebView.swift`, and embedded/external toggle in `DashboardView.swift`**

- [ ] **Step 4: Run `swift build && swift test`**

Run: `cd v2-macos-app/macos/ComfyColab && swift build && swift test`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add v2-macos-app/macos/ComfyColab
git commit -m "feat(v2-webview): add WKWebView with WKUIDelegate, blob downloads and Liquid Glass toolbar"
```

---

### Task 11: Tích Hợp Trình Tải Mô Hình (`ModelDownloaderSheet`)

**Files:**
- Modify: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/ColabOrchestrator.swift`
- Create: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/ModelDownloaderSheet.swift`
- Modify: `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift`
- Test: `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/SSHCommandBuilderTests.swift`

**Interfaces:**
- Consumes: `ModelDownloadRequest`, `SSHCommandBuilder.buildDownloadCommand` & `redactedLogPreview`, `comfycolab download` (Task 3).
- Produces: `@MainActor public func runModelDownload(_ request: ModelDownloadRequest) async throws` on `ColabOrchestrator`.

- [ ] **Step 1: Add failing test in `SSHCommandBuilderTests.swift`**

```swift
    func testBuildDownloadCommandSingleAndRedactsSensitiveEnv() {
        let req = ModelDownloadRequest(
            mode: .single,
            url: "https://civitai.com/api/download/models/123?token=secret_xyz",
            folder: "loras",
            customFilename: "style.safetensors",
            batchText: "",
            civitaiApiKey: "secret_xyz",
            hfToken: nil,
            skipExisting: true
        )
        let cmd = SSHCommandBuilder.buildDownloadCommand(request: req, driveDataPath: "/content/drive/MyDrive/ComfyUI_Data")
        XCTAssertTrue(cmd.contains("python3 -m comfycolab download"))
        XCTAssertTrue(cmd.contains("--folder 'loras'"))
        XCTAssertTrue(cmd.contains("--filename 'style.safetensors'"))
        XCTAssertTrue(cmd.contains("--skip-existing"))
        XCTAssertFalse(SSHCommandBuilder.redactedLogPreview(for: req).contains("secret_xyz"))
    }
```

- [ ] **Step 2: Run test to verify failure**

Run: `cd v2-macos-app/macos/ComfyColab && swift test --filter SSHCommandBuilderTests`
Expected: FAIL.

- [ ] **Step 3: Implement `runModelDownload(_:)` in `ColabOrchestrator.swift` (single-connection safe via ControlMaster / serialized pause-resume) and Liquid Glass `ModelDownloaderSheet.swift`**

- [ ] **Step 4: Run `swift build && swift test`**

Run: `cd v2-macos-app/macos/ComfyColab && swift build && swift test`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add v2-macos-app/macos/ComfyColab
git commit -m "feat(v2-downloader): integrate Liquid Glass ModelDownloaderSheet with comfycolab download"
```

---

### Task 12: Đóng Gói `ComfyColab.app`, Tài Liệu, Kiểm Thử Toàn Diện & Đồng Bộ Graphify

**Files:**
- Create: `v2-macos-app/macos/ComfyColab/scripts/build_app.sh`
- Modify: `v2-macos-app/README.md` (hướng dẫn chi tiết bản v2 macOS Liquid Glass, Colab Pro, đăng nhập Google CLI lần đầu và mở app non-sandbox)

- [ ] **Step 1: Create `v2-macos-app/macos/ComfyColab/scripts/build_app.sh` (`chmod +x`)**

1. Run `swift build -c release`.
2. Create `build/ComfyColab.app/Contents/{MacOS,Resources}`.
3. Copy release binary `.build/release/ComfyColab` to `Contents/MacOS/ComfyColab` and `Sources/ComfyColabApp/Resources/Info.plist` to `Contents/Info.plist`.
4. Sign ad-hoc with entitlements: `codesign --force --deep --sign - --entitlements Sources/ComfyColabApp/Resources/ComfyColab.entitlements build/ComfyColab.app` and verify `codesign -dv --entitlements :- build/ComfyColab.app`.

- [ ] **Step 2: Run all automated Python + Swift tests & build `ComfyColab.app`**

Run:
```bash
(cd v1-colab-notebook && python3 -m unittest discover -s tests -v)
(cd v2-macos-app && python3 -m unittest discover -s tests -v)
bash -n v2-macos-app/scripts/remote_bootstrap.sh
(cd v2-macos-app/macos/ComfyColab && swift test && bash scripts/build_app.sh)
```
Expected: Both Python suites (`v1` 24 tests, `v2` 27+ tests) PASS, `swift test` PASS, `build/ComfyColab.app` built & signed.

- [ ] **Step 3: Refresh Graphify AST Knowledge Graph & update `v2-macos-app/README.md`**

Run: `/Users/nguyenducvuong/.local/bin/graphify update .`

- [ ] **Step 4: Commit packaging & docs**

```bash
git add v2-macos-app/macos/ComfyColab/scripts/build_app.sh v2-macos-app/README.md graphify-out
git commit -m "chore(v2-release): add ComfyColab.app bundler script, docs and refresh graphify"
```
