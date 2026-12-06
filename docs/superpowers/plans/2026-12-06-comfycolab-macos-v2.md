# ComfyColab macOS Native (v2) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Xây dựng ứng dụng desktop native cho macOS (`ComfyColab.app`) điều phối GPU Google Colab qua `google-colab-cli` và một kết nối SSH duy nhất, tái sử dụng 100% engine Python `comfycolab` hiện có và kho dữ liệu Google Drive `MyDrive/ComfyUI_Data/`.

**Architecture:** Ứng dụng macOS đóng vai trò Control Plane mỏng (Pre-flight, PTY cho 2 luồng OAuth, giám sát 1 kết nối OpenSSH `ProxyCommand` duy nhất, Telemetry HTTP cục bộ mỗi 5s, Idle Auto-Stop, chặn Quit/Sleep). Toàn bộ phần nặng trên Colab VM (nhận diện Drive đã mount, clone/update ComfyUI, 37 model symlinks, Smart Live Backup `.tar.zst`, `PROTECTED_PACKAGES`, TCMalloc, monkey patches, đồng bộ `Output -> Input`, tải model `aria2c`) được ủy quyền cho `comfycolab serve-headless` chạy tách biệt (`detach`) khỏi PTY của SSH để sống sót qua rớt Wi-Fi / Sleep và hỗ trợ Re-attach. Giao diện ra mắt theo 2 pha: External-Browser MVP (US1 + US2) trước, sau đó nâng cấp lên `WKWebView` đầy đủ `WKUIDelegate` + `WKDownloadDelegate` (US3) và `ModelDownloaderSheet` (US4).

**Tech Stack:** Swift 5.9+, SwiftPM (`ComfyColabCore` + `XCTest`), SwiftUI & AppKit (macOS 14.0+), WebKit (`WKWebView`), Darwin POSIX (`forkpty`), Python `>=3.10` (`comfycolab` + `unittest`), `google-colab-cli`, OpenSSH, `uv`.

**Spec & Design Suite:**
- Constitution: [.specify/memory/constitution.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/.specify/memory/constitution.md)
- Specification: [spec.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/spec.md)
- Plan & Research: [plan.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/plan.md), [research.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/research.md)
- Data Model & Contracts: [data-model.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/data-model.md), [contracts/](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/contracts)
- PoC & Quickstart: [quickstart.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/quickstart.md)
- Codebase Knowledge Graph: [GRAPH_REPORT.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/graphify-out/GRAPH_REPORT.md) (`314` nodes · `743` edges · `11` communities @ commit `b8757170`)

---

## Bảng Đối Chiếu Nâng Cấp (Kế hoạch v1 → Bản Hợp Nhất v2)

| Thành phần | Bản v1 (file `.md` ban đầu) | Bản v2 (Hợp nhất `ComfyColab`) | Lý do kỹ thuật |
| :--- | :--- | :--- | :--- |
| **Kho Google Drive** | `MyDrive/ComfyUI_Cloud/` + `extra_model_paths.yaml` (6 loại) | **`MyDrive/ComfyUI_Data/`** + **37 symlinks** qua `comfycolab.storage` | Tránh tách đôi kho dữ liệu người dùng; `extra_model_paths.yaml` bỏ sót các custom node hardcode path (SEEDVR2, InsightFace, Rembg). |
| **Provisioning VM** | `bootstrap.sh` viết lại từ đầu | **`scripts/remote_bootstrap.sh` (~25 dòng) → `comfycolab serve-headless`** | Kế thừa trọn vẹn `.tar.zst` Smart Live Backup, `PROTECTED_PACKAGES`, TCMalloc, `user_manager`/`VHS` patches, Pixaroma sync, `Output -> Input`. |
| **Mount Drive qua SSH** | Chưa xử lý tương tác với `comfycolab` | **Cập nhật `mount_google_drive()`** nhận diện `/content/drive/MyDrive` đã mount sẵn | `google.colab.drive` chỉ chạy trong IPython kernel; gọi qua SSH sẽ rơi về `/content/ComfyUI_Data_Local`. |
| **OAuth & `drivemount`** | Chỉ có 1 state `waitingForDriveAuth`, auto-open browser & dán mã | **2 state (`waitingForColabAuth` + `waitingForDriveAuth`)**, hỗ trợ `Enter`/code, timer `120s`, không mở đúp tab | `colab` CLI lần đầu dùng `token_usage=remote` (copy-paste code vào Keychain); `drivemount` tự mở browser & chờ `Enter` với timeout `120s`. |
| **Vòng đời ComfyUI & SSH** | Chạy `python main.py` foreground bên trong `ssh -t` | **ComfyUI chạy `--detach` trên VM** (`setsid` + `/tmp/comfycolab_server.pid`); SSH chỉ `tail -F /tmp/comfyui.log` | Rớt Wi-Fi / Mac Sleep không giết render đang chạy; Re-attach thực sự hoạt động; tránh lỗi `HTTP 429` khi reconnect. |
| **Giao diện & Phân phối** | Nhúng ngay `WKWebView` (chỉ nhắc `WKDownloadDelegate`) | **External-Browser MVP trước → `WKWebView` đủ `WKUIDelegate` sau** + ghi rõ Colab Pro & non-sandbox DMG | Tránh lỗi im lặng khi upload ảnh (`runOpenPanelWith`) hoặc lưu workflow (`window.prompt`); tuân thủ Colab ToS & Gatekeeper. |

---

## Global Constraints

- **Platform:** macOS `14.0+` (Sonoma / Sequoia), `arm64` & `x86_64`, Swift `5.9+`; Remote VM Google Colab Linux `x86_64`, Python `>=3.10`.
- **Storage Canonical Root:** `/content/drive/MyDrive/ComfyUI_Data` (`comfycolab.config.DEFAULT_DRIVE_DATA_DIR`), giữ nguyên 37 danh mục trong [model_folders.json](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/config/model_folders.json) và không dùng `ComfyUI_Cloud`.
- **Single SSH Connection:** Tối đa **1** tiến trình `colab ssh --proxy-mode` hoạt động cho mỗi runtime để tránh `HTTP 429`; `ProxyCommand` bắt buộc dùng đường dẫn tuyệt đối tới binary `colab` và cờ `-o ExitOnForwardFailure=yes`.
- **Colab Tier Policy:** Chỉ hỗ trợ tài khoản trả phí (`Colab Pro`, `Pro+`, Pay-as-you-go Compute Units); không hỗ trợ Free Tier vì giới hạn `colab ssh` và điều khoản Google Colab.
- **Non-Sandboxed App:** `com.apple.security.app-sandbox = false` trong `ComfyColab.entitlements` (phát hành trực tiếp/DMG, không đưa lên Mac App Store).
- **Test Baseline & Graph Freshness:** Toàn bộ `24` unit test hiện có trong `tests/test_comfycolab.py` luôn phải PASS; chạy `/Users/nguyenducvuong/.local/bin/graphify update .` sau khi chỉnh sửa code.

---

## Review Focus

1. **Drive đã mount qua SSH bị fallback sang thư mục local:** Nếu `mount_google_drive()` không phát hiện `/content/drive/MyDrive` đã tồn tại bên ngoài IPython kernel, nó sẽ bắt exception `google.colab.drive` và rơi về `/content/ComfyUI_Data_Local`, làm mất toàn bộ model/output. **Pinned test:** `TestHeadlessAndPreMountDrive.test_mount_google_drive_uses_premounted_drive_in_ssh` (Task 1).
2. **Hai luồng OAuth khác nhau, mở đúp tab trình duyệt & timeout `120s` của `drivemount`:** Parser nhầm OAuth lần đầu (`token_usage=remote`) với `drivemount`, gọi thêm `NSWorkspace.open` khi CLI đã tự mở tab, hoặc treo vô hạn quá `120s`. **Pinned tests:** `PTYOutputParserTests.testColabRemoteOAuthVsDriveMountEnterAndTimeout`, `PTYOutputParserTests.testDoesNotDuplicateBrowserOpenWhenCLIAutoOpens` (Task 6).
3. **Đua kết nối SSH gây `HTTP 429` khi reconnect & đếm nhầm thời gian rảnh khi mất mạng:** Nếu reconnect mở SSH mới trước khi tiến trình cũ thoát, Google backend trả `HTTP 429`; nếu bộ đếm idle chạy tiếp lúc mất mạng, máy chủ bị tắt oan. **Pinned tests:** `TestHeadlessAndPreMountDrive.test_launch_headless_detaches_server_and_writes_pid` (Task 2), `ColabOrchestratorTests.testReconnectAwaitsOldProcessExitBeforeSpawningNewTunnel` (Task 7), `TelemetryAndWatchdogTests.testWatchdogPausesIdleDuringReconnectingAndResetsOnQueue` (Task 8).
4. **Chiếm cổng `8188` trên máy Mac & `PATH` tối thiểu của GUI `.app`:** GUI app không có `~/.local/bin` trong `PATH` nên `ProxyCommand=colab ...` thất bại; cổng `8188` bị app khác chiếm khiến SSH không báo lỗi nếu thiếu `-o ExitOnForwardFailure=yes`. **Pinned tests:** `PreFlightServiceTests.testResolveColabAbsolutePathAndPreserveSettings` (Task 5), `SSHCommandBuilderTests.testBuildSSHArgumentsUsesAbsoluteColabPathAndFreePort` (Task 7).
5. **`WKWebView` im lặng khi upload ảnh, lưu workflow hoặc tải `blob:`:** Thiếu `WKUIDelegate` làm chết nút upload và `window.prompt`; thiếu `shouldPerformDownload` + `WKDownloadDelegate` làm chết tải `blob:`. **Pinned test:** `WebViewPolicyTests.testBlobAndAttachmentDownloadPolicyAndUniqueDestination` (Task 10).

---

## File Structure Map

| File Path | Action | Responsibility |
| :--- | :--- | :--- |
| `comfycolab/environment.py` | Modify (`L120-L148`) | Nhận diện `/content/drive` hoặc `/content/drive/MyDrive` đã mount sẵn qua SSH trong `mount_google_drive()`. |
| `comfycolab/tunnel.py` | Modify (`L321-L475`) | Thêm `method="None"`, xuất marker `[COMFYCOLAB_STAGE:*]`, hỗ trợ `detach=True` ghi `/tmp/comfycolab_server.pid` và `/tmp/comfyui.log`. |
| `comfycolab/__init__.py` | Modify (`L171-L209`) | Thêm `launch_headless(...)` nối `launch_setup()` với `run_comfyui(method="None", ...)` và phát stage markers. |
| `comfycolab/cli.py` | Modify (`L17-L54`) | Thêm subcommand `serve-headless` và `download` gọi `downloader.py`. |
| `scripts/remote_bootstrap.sh` | Create | Script ~25 dòng sync `/content/ComfyUIonColab`, kiểm tra PID/Re-attach, chạy `serve-headless --detach`, rồi `tail -F /tmp/comfyui.log`. |
| `tests/test_comfycolab.py` | Modify | Thêm test suite cho pre-mount Drive, headless detach, stage markers, `serve-headless`, `download`. |
| `macos/ComfyColab/Package.swift` | Create | SwiftPM package định nghĩa `ComfyColabCore` (library), `ComfyColab` (executable), `ComfyColabCoreTests` (testTarget). |
| `macos/ComfyColab/project.yml` | Create | Cấu hình XcodeGen tạo target `.app` macOS 14.0+ không Sandbox. |
| `macos/ComfyColab/Sources/ComfyColabCore/Models/*.swift` | Create | `AppState.swift`, `GPUConfig.swift`, `AppSettings.swift`, `TelemetryModels.swift`. |
| `macos/ComfyColab/Sources/ComfyColabCore/Services/*.swift` | Create | `PreFlightService.swift`, `PTYProcessRunner.swift`, `PTYOutputParser.swift`, `SSHCommandBuilder.swift`, `ColabOrchestrator.swift`, `TelemetryService.swift`, `IdleWatchdog.swift`, `WebViewNavigationHelper.swift`. |
| `macos/ComfyColab/Sources/ComfyColabApp/...` | Create | `ComfyColabApp.swift`, `AppDelegate.swift`, `DashboardView.swift`, `AuthPromptSheet.swift`, `LogConsoleView.swift`, `MenuBarView.swift`, `SettingsView.swift`, `ComfyWebView.swift`, `ModelDownloaderSheet.swift`, `ComfyColab.entitlements`. |
| `macos/ComfyColab/Tests/ComfyColabCoreTests/*.swift` | Create | 7 file `XCTest` bao phủ Models, PreFlight, PTYParser, SSHBuilder, Orchestrator, Telemetry/Watchdog, WebViewPolicy. |

---

## Tasks

### Task 0: PoC Thực Nghiệm `google-colab-cli` (Gate Trước Khi Code Swift)

**Files:**
- Update (findings only): `specs/001-comfycolab-macos-v2/research.md`

**Interfaces:**
- Reference runbook: `specs/001-comfycolab-macos-v2/quickstart.md`

- [ ] **Step 1: Cài đặt `google-colab-cli`, tạo khóa Ed25519 và tắt update check**

Run:
```bash
uv tool install google-colab-cli
mkdir -p ~/.ssh ~/.config/colab-cli && chmod 700 ~/.ssh
ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519
printf '{\n  "enable_update_check": false\n}\n' > ~/.config/colab-cli/settings.json
which colab
```
Expected: `colab` resolves to an absolute binary path (e.g., `/Users/<user>/.local/bin/colab`).

- [ ] **Step 2: Chạy thử `colab new -s comfy-poc --gpu T4` & `colab drivemount -s comfy-poc`**

Run:
```bash
colab new -s comfy-poc --gpu T4
colab drivemount -s comfy-poc
```
Expected: Ghi lại nguyên văn (verbatim) chuỗi prompt OAuth lần đầu (`token_usage=remote`), chuỗi prompt của `drivemount` (đợi `Enter` hay đợi code), và kiểm tra CLI có tự mở tab trình duyệt hay không.

- [ ] **Step 3: Kiểm chứng SSH port forwarding `8188` qua `ProxyCommand` và `colab stop`**

Run:
```bash
COLAB_BIN="$(which colab)"
ssh -T -L 127.0.0.1:8188:127.0.0.1:8188 \
  -o "ProxyCommand=${COLAB_BIN} ssh --proxy-mode -s comfy-poc" \
  -o ExitOnForwardFailure=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
  root@colab-runtime "ls -d /content/drive/MyDrive/ComfyUI_Data || ls -d /content/drive/MyDrive"
colab stop -s comfy-poc
```
Expected: Truy cập được `/content/drive/MyDrive` qua SSH và `colab stop` tắt VM sạch sẽ (không còn trong `colab sessions`).

- [ ] **Step 4: Cập nhật chuỗi prompt thực tế vào `specs/001-comfycolab-macos-v2/research.md`**

---

### Task 1: Hỗ Trợ Pre-mounted Google Drive Trong `comfycolab/environment.py`

**Files:**
- Modify: `comfycolab/environment.py:120-148`
- Test: `tests/test_comfycolab.py`

**Interfaces:**
- Modifies: `mount_google_drive(connect_drive=True, drive_data_path=DEFAULT_DRIVE_DATA_DIR) -> str`
- Preserves: Existing Jupyter notebook behavior when `/content/drive/MyDrive` is not yet mounted.

- [ ] **Step 1: Write failing tests in `tests/test_comfycolab.py`**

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

Run: `python3 -m unittest tests.test_comfycolab.TestHeadlessAndPreMountDrive.test_mount_google_drive_uses_premounted_drive_in_ssh -v`
Expected: FAIL (`TypeError: mount_google_drive() got an unexpected keyword argument 'drive_mount_root'` or falls back to `DEFAULT_LOCAL_DATA_DIR`).

- [ ] **Step 3: Implement pre-mounted Drive detection in `comfycolab/environment.py`**

Update `mount_google_drive(connect_drive=True, drive_data_path=DEFAULT_DRIVE_DATA_DIR, drive_mount_root="/content/drive")`: before importing `google.colab.drive`, check if `os.path.ismount(drive_mount_root)` or `os.path.isdir(os.path.join(drive_mount_root, "MyDrive"))`; if true, call `os.makedirs(drive_data_path, exist_ok=True)` and return `drive_data_path` directly without triggering the notebook-only `drive.mount` fallback.

- [ ] **Step 4: Run test suite to verify pass and no regressions**

Run: `python3 -m unittest discover -s tests -v`
Expected: PASS (25+ tests OK).

- [ ] **Step 5: Commit**

```bash
git add comfycolab/environment.py tests/test_comfycolab.py
git commit -m "feat(env): detect pre-mounted Google Drive in SSH sessions"
```

---

### Task 2: Chế Độ Headless, Stage Markers & Detached Server (`comfycolab/tunnel.py`, `comfycolab/__init__.py`)

**Files:**
- Modify: `comfycolab/tunnel.py:321-475`
- Modify: `comfycolab/__init__.py:55-209`
- Test: `tests/test_comfycolab.py`

**Interfaces:**
- Consumes: `mount_google_drive()` (Task 1), existing `launch_setup()`, `build_comfyui_launch_args()`, `kill_existing_processes()`, `validate_and_heal_symlinks()`, `wait_for_port()`.
- Produces:
  - `run_comfyui(..., method="Colab-Proxy", detach=False, pid_file="/tmp/comfycolab_server.pid", log_file="/tmp/comfyui.log")` supporting `method="None"`.
  - `launch_headless(connect_drive=True, drive_path=DEFAULT_DRIVE_DATA_DIR, use_backup=True, update_nodes=True, install_video_nodes=True, force_reinstall=False, sync_output_input=True, port=8188, detach=True, extra_args="--preview-method auto --enable-cors-header", comfyui_dir=DEFAULT_COMFYUI_DIR, pid_file="/tmp/comfycolab_server.pid", log_file="/tmp/comfyui.log") -> int`.

- [ ] **Step 1: Write failing tests in `tests/test_comfycolab.py`**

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

Run: `python3 -m unittest tests.test_comfycolab.TestHeadlessAndPreMountDrive -v`
Expected: FAIL (`ImportError: cannot import name 'launch_headless'`).

- [ ] **Step 3: Implement `method="None"` + detached execution in `comfycolab/tunnel.py` and `launch_headless()` in `comfycolab/__init__.py`**

1. In `comfycolab/tunnel.py`:
   - When `method == "None"`: do not invoke Colab-Proxy, Cloudflare, or Tailscale; set `use_local_only = bool(local_only_bind)`.
   - When `detach=True`: open `log_file` in append binary mode, spawn `subprocess.Popen(cmd_args, cwd=comfyui_dir, env=env, stdin=subprocess.DEVNULL, stdout=log_f, stderr=subprocess.STDOUT, start_new_session=True, close_fds=True)`, write `str(process.pid)` to `pid_file`, call `wait_for_port(port, timeout=180)`, print `[COMFYCOLAB_STAGE:READY]` and return `0` if open (else return `1`).
2. In `comfycolab/__init__.py`:
   - Emit `[COMFYCOLAB_STAGE:DRIVE_CHECK]`, `COMFY_CORE`, `SYMLINKS`, `PATCHES`, `CUSTOM_NODES` markers around existing steps in `launch_setup(sync_output_input=True, ...)` (add optional `sync_output_input=True` guard around `start_output_to_input_sync_daemon`).
   - Add `launch_headless(...)` emitting `[COMFYCOLAB_STAGE:LAUNCHING]` before calling `start_comfyui_and_tunnel(method="None", detach=detach, pid_file=pid_file, log_file=log_file, ...)`.

- [ ] **Step 4: Run test suite**

Run: `python3 -m unittest discover -s tests -v`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add comfycolab/tunnel.py comfycolab/__init__.py tests/test_comfycolab.py
git commit -m "feat(engine): add headless detached execution and stage markers"
```

---

### Task 3: CLI `serve-headless`, `download` & Thin Launcher `scripts/remote_bootstrap.sh`

**Files:**
- Modify: `comfycolab/cli.py:17-54`
- Create: `scripts/remote_bootstrap.sh`
- Test: `tests/test_comfycolab.py`

**Interfaces:**
- Consumes: `launch_headless()` (Task 2), `download_model_file()`, `process_batch_text()`, `load_or_save_tokens()` (`comfycolab/downloader.py`).
- Produces:
  - `python3 -m comfycolab serve-headless ...`
  - `python3 -m comfycolab download ...`
  - `scripts/remote_bootstrap.sh` (contract: `specs/001-comfycolab-macos-v2/contracts/python-headless-cli.md`).

- [ ] **Step 1: Write failing CLI tests in `tests/test_comfycolab.py`**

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

Run: `python3 -m unittest tests.test_comfycolab.TestHeadlessAndPreMountDrive.test_cli_serve_headless_and_download_subcommands -v`
Expected: FAIL (`SystemExit: 2` unrecognized arguments `serve-headless`).

- [ ] **Step 3: Implement `serve-headless` + `download` in `comfycolab/cli.py` and write `scripts/remote_bootstrap.sh`**

1. In `comfycolab/cli.py`: register `serve-headless` (all flags per `contracts/python-headless-cli.md`, using `BooleanOptionalAction`) and `download` (`--drive-path`, `--url`, `--folder`, `--filename`, `--batch-file`, `--skip-existing`; read `CIVITAI_API_KEY` / `HF_TOKEN` from `os.environ` via `load_or_save_tokens()`).
2. Create executable `scripts/remote_bootstrap.sh` (`chmod +x`):
   - Emit `[COMFYCOLAB_STAGE:REPO_SYNC]`, shallow clone/update `/content/ComfyUIonColab`.
   - If `/tmp/comfycolab_server.pid` is alive and `curl -sf "http://127.0.0.1:${PORT}/system_stats" >/dev/null`, emit `[COMFYCOLAB_STAGE:READY]` immediately (Re-attach).
   - Otherwise run `PYTHONPATH=/content/ComfyUIonColab python3 -u -m comfycolab serve-headless --detach ...` and on exit `0` run `exec tail -n 100 -F /tmp/comfyui.log`.

- [ ] **Step 4: Run test suite + shell syntax check**

Run: `python3 -m unittest discover -s tests -v && bash -n scripts/remote_bootstrap.sh`
Expected: PASS (`OK` + syntax exit `0`).

- [ ] **Step 5: Commit**

```bash
git add comfycolab/cli.py scripts/remote_bootstrap.sh tests/test_comfycolab.py
git commit -m "feat(cli): add serve-headless, download subcommands and remote_bootstrap.sh"
```

---

### Task 4: Khởi Tạo SwiftPM Package, Entitlements & Domain Models

**Files:**
- Create: `macos/ComfyColab/Package.swift`
- Create: `macos/ComfyColab/project.yml`
- Create: `macos/ComfyColab/Sources/ComfyColabApp/Resources/ComfyColab.entitlements`
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Models/AppState.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Models/GPUConfig.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Models/AppSettings.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Models/TelemetryModels.swift`
- Test: `macos/ComfyColab/Tests/ComfyColabCoreTests/ModelsAndStateTests.swift`

**Interfaces:**
- Produces canonical types defined in [data-model.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/data-model.md): `AppState`, `DrivePromptKind`, `BootstrapStage`, `AppError`, `GPUType`, `GPUConfig`, `OpenMode`, `AppSettings`, `TelemetrySnapshot`, `ColabSessionRecord`, `DownloadMode`, `ModelDownloadRequest`.

- [ ] **Step 1: Scaffold `Package.swift`, `project.yml`, `ComfyColab.entitlements` (`app-sandbox = false`)**

Target platforms: `.macOS(.v14)`. Products: `ComfyColabCore` library, `ComfyColab` executable (`ComfyColabApp` sources), `ComfyColabCoreTests` testTarget.

- [ ] **Step 2: Write failing unit tests in `ModelsAndStateTests.swift`**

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
        XCTAssertTrue(AppSettings.isValidSessionName("comfy-app"))
        XCTAssertFalse(AppSettings.isValidSessionName("bad session!"))
    }

    func testGPUConfigColabArgumentsAndBootstrapStageProgress() {
        let config = GPUConfig(gpuType: .a100, highMem: true)
        XCTAssertEqual(config.newCommandArguments(sessionName: "comfy-app"), ["new", "-s", "comfy-app", "--gpu", "A100", "--high-mem"])
        XCTAssertEqual(BootstrapStage.REPO_SYNC.progress, 0.10, accuracy: 0.001)
        XCTAssertEqual(BootstrapStage.READY.progress, 1.00, accuracy: 0.001)
    }
}
```

- [ ] **Step 3: Run `swift test` to verify compilation fails before model implementation**

Run: `cd macos/ComfyColab && swift test --filter ModelsAndStateTests`
Expected: FAIL (missing types).

- [ ] **Step 4: Implement `AppState.swift`, `GPUConfig.swift`, `AppSettings.swift`, `TelemetryModels.swift`**

Match every field, default, and validation rule from `specs/001-comfycolab-macos-v2/data-model.md`.

- [ ] **Step 5: Run `swift test`**

Run: `cd macos/ComfyColab && swift test --filter ModelsAndStateTests`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add macos/ComfyColab
git commit -m "feat(macos): scaffold SwiftPM ComfyColabCore models and entitlements"
```

---

### Task 5: `PreFlightService` (Tìm `colab`, Cài 1-Click, Ed25519 & `settings.json`)

**Files:**
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Services/PreFlightService.swift`
- Test: `macos/ComfyColab/Tests/ComfyColabCoreTests/PreFlightServiceTests.swift`

**Interfaces:**
- Produces:
  - `public struct PreFlightReport: Equatable, Sendable { public let colabBinaryURL: URL?; public let hasSSHKey: Bool; public let updateCheckDisabled: Bool; public let uvBinaryURL: URL? }`
  - `public final class PreFlightService`:
    - `public func inspectEnvironment() -> PreFlightReport`
    - `public func resolveBinaryPath(named name: String, searchPaths: [URL], envPath: String?) -> URL?`
    - `public func installColabCLI() async throws -> URL` (`uv tool install google-colab-cli`)
    - `public func ensureEd25519Key() async throws -> URL` (`ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519`)
    - `public func ensureSettingsDisableUpdateCheck(settingsURL: URL) throws`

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

Run: `cd macos/ComfyColab && swift test --filter PreFlightServiceTests`
Expected: FAIL (`cannot find 'PreFlightService'`).

- [ ] **Step 3: Implement `PreFlightService.swift`**

Search order `/opt/homebrew/bin`, `~/.local/bin`, `/usr/local/bin`, then `PATH`; use `JSONSerialization` merge + atomic write to preserve unknown keys in `settings.json`; inject `homeDirectory` & `runner` closure for testability.

- [ ] **Step 4: Run test**

Run: `cd macos/ComfyColab && swift test --filter PreFlightServiceTests`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add macos/ComfyColab/Sources/ComfyColabCore/Services/PreFlightService.swift macos/ComfyColab/Tests/ComfyColabCoreTests/PreFlightServiceTests.swift
git commit -m "feat(macos): implement PreFlightService with absolute path lookup and settings preservation"
```

---

### Task 6: `PTYProcessRunner` (`forkpty`) & `PTYOutputParser` (2 Luồng OAuth + Stage Markers)

**Files:**
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Services/PTYProcessRunner.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Services/PTYOutputParser.swift`
- Test: `macos/ComfyColab/Tests/ComfyColabCoreTests/PTYOutputParserTests.swift`

**Interfaces:**
- Consumes: `BootstrapStage`, `DrivePromptKind`, `AppError` (Task 4).
- Produces:
  - `public enum ParsePhase: Sendable { case provisioning, driveMount, bootstrapping }`
  - `public enum PTYSignal: Equatable, Sendable { case colabAuthRequired(URL), driveAuthRequired(URL?, DrivePromptKind), bootstrapStage(BootstrapStage), errorDetected(AppError) }`
  - `public struct PTYOutputParser`:
    - `public mutating func feed(_ chunk: String, phase: ParsePhase) -> [PTYSignal]`
    - `public static func shouldAutoOpenBrowser(for phase: ParsePhase, output: String) -> Bool`
  - `public protocol PTYHandleProtocol: Sendable`: `func sendInput(_ text: String) throws`, `func terminateGracefully(timeout: TimeInterval) async`, `func waitUntilExit() async -> Int32`
  - `public protocol PTYRunning: Sendable`: `func run(executableURL: URL, arguments: [String], onLine: @escaping @Sendable (String) -> Void) async throws -> PTYHandleProtocol`
  - `public final class PTYProcessRunner: PTYRunning` (`forkpty` + `DispatchSource.makeReadSource` returning `PTYHandle`).

- [ ] **Step 1: Write failing tests in `PTYOutputParserTests.swift` (pins Review Focus #2)**

```swift
    func testColabRemoteOAuthVsDriveMountEnterAndTimeout() {
        var parser = PTYOutputParser()
        let signals = parser.feed(
            "Visit https://accounts.google.com/o/oauth2/auth?client_id=abc&token_usage=remote\nEnter authorization code: ",
            phase: .provisioning
        )
        XCTAssertTrue(signals.contains { if case .colabAuthRequired(let u) = $0 { return u.absoluteString.contains("token_usage=remote") }; return false })

        var driveParser = PTYOutputParser()
        let driveSignals = driveParser.feed(
            "Opening browser to https://accounts.google.com/o/oauth2/v2/auth?scope=drive\nPress Enter when authorization is complete",
            phase: .driveMount
        )
        XCTAssertTrue(driveSignals.contains { if case .driveAuthRequired(_, .pressEnter) = $0 { return true }; return false })

        let errSignals = driveParser.feed("ValueError: mount failed", phase: .driveMount)
        XCTAssertTrue(errSignals.contains(.errorDetected(.driveMountTimeout)))
    }

    func testDoesNotDuplicateBrowserOpenWhenCLIAutoOpens() {
        var parser = PTYOutputParser()
        let signals = parser.feed("Go to this URL in a browser: https://accounts.google.com/o/oauth2/auth?x=1", phase: .driveMount)
        XCTAssertEqual(signals.count, 1)
        if case .driveAuthRequired(let url, let kind) = signals[0] {
            XCTAssertNotNil(url)
            XCTAssertEqual(kind, .pressEnter)
        } else {
            XCTFail("Expected driveAuthRequired")
        }
        // Orchestrator property verified via shouldAutoOpenBrowser(for:) == false on driveMount
        XCTAssertFalse(PTYOutputParser.shouldAutoOpenBrowser(for: .driveMount, output: "Opening browser..."))
        XCTAssertTrue(PTYOutputParser.shouldAutoOpenBrowser(for: .provisioning, output: "Visit https://accounts.google.com/o/oauth2/auth?token_usage=remote"))
    }
```

- [ ] **Step 2: Run test to verify failure**

Run: `cd macos/ComfyColab && swift test --filter PTYOutputParserTests`
Expected: FAIL (`cannot find 'PTYOutputParser'`).

- [ ] **Step 3: Implement `PTYProcessRunner.swift` and `PTYOutputParser.swift`**

- `PTYProcessRunner`: Use Darwin `forkpty(&masterFD, nil, nil, nil)` + `execv`; set non-blocking `O_NONBLOCK` on `masterFD`; dispatch `DispatchSource.makeReadSource(fileDescriptor: masterFD)` on utility queue; strip ANSI escape sequences before line buffering; `terminateGracefully` sends `kill(-pid, SIGTERM)` then `SIGKILL` after timeout and waits for `waitpid`.
- `PTYOutputParser`: Match OAuth URLs, distinguish `token_usage=remote` vs `drivemount` prompts (updated with exact strings captured in Task 0!), classify `[COMFYCOLAB_STAGE:*]`, `HTTP 429` (`sshConcurrencyLimit429` vs `gpuUnavailable`), `freeTierRestricted`, and `mount failed`.

- [ ] **Step 4: Run test**

Run: `cd macos/ComfyColab && swift test --filter PTYOutputParserTests`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add macos/ComfyColab/Sources/ComfyColabCore/Services/PTYProcessRunner.swift macos/ComfyColab/Sources/ComfyColabCore/Services/PTYOutputParser.swift macos/ComfyColab/Tests/ComfyColabCoreTests/PTYOutputParserTests.swift
git commit -m "feat(macos): implement forkpty PTYProcessRunner and dual-OAuth PTYOutputParser"
```

---

### Task 7: `SSHCommandBuilder` & `ColabOrchestrator` (Single Tunnel, Reconnect & Re-attach)

**Files:**
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Services/SSHCommandBuilder.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Services/ColabOrchestrator.swift`
- Test: `macos/ComfyColab/Tests/ComfyColabCoreTests/SSHCommandBuilderTests.swift`
- Test: `macos/ComfyColab/Tests/ComfyColabCoreTests/ColabOrchestratorTests.swift`

**Interfaces:**
- Consumes: `PreFlightService` (Task 5), `PTYProcessRunner` & `PTYOutputParser` (Task 6), `TelemetryService` & `IdleWatchdog` (Task 8 injected via protocol).
- Produces:
  - `public struct SSHCommandBuilder`:
    - `public static func findFreeLocalPort(in range: ClosedRange<Int>, probe: (Int) -> Bool = defaultTCPProbe) -> Int?`
    - `public static func buildTunnelArguments(colabBinaryPath: String, sessionName: String, localPort: Int, remotePort: Int, controlPath: String?, remoteCommand: String) -> [String]`
    - `public static func buildRemoteBootstrapShellCommand(settings: AppSettings) -> String`
    - `public static func buildDownloadCommand(request: ModelDownloadRequest, driveDataPath: String) -> String`
    - `public static func redactedLogPreview(for request: ModelDownloadRequest) -> String`
  - `@MainActor public final class ColabOrchestrator: ObservableObject`:
    - `@Published public private(set) var state: AppState`
    - `@Published public private(set) var logs: [String]`
    - `@Published public private(set) var telemetry: TelemetrySnapshot?`
    - `@Published public private(set) var existingSessions: [ColabSessionRecord]`
    - `public func checkExistingSessions() async`
    - `public func startSession(gpu: GPUConfig) async`
    - `public func reattachSession(_ record: ColabSessionRecord) async`
    - `public func submitAuthInput(_ text: String) async`
    - `public func stopSession() async`
    - `public func handleUnexpectedTunnelDisconnect() async`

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
            remoteCommand: "bash -lc 'echo ok'"
        )
        XCTAssertTrue(args.contains("127.0.0.1:8189:127.0.0.1:8188"))
        XCTAssertTrue(args.contains("ProxyCommand=/Users/test/.local/bin/colab ssh --proxy-mode -s comfy-app"))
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

Run: `cd macos/ComfyColab && swift test --filter "SSHCommandBuilderTests|ColabOrchestratorTests"`
Expected: FAIL.

- [ ] **Step 3: Implement `SSHCommandBuilder.swift` and `ColabOrchestrator.swift`**

- `SSHCommandBuilder`: Implement Darwin `socket`/`bind` free-port probe (`defaultTCPProbe`) across `preferredLocalPort...(preferredLocalPort + 11)`, absolute `ProxyCommand`, `-o ControlMaster=auto` (when supported from PoC), and safe shell escaping for `remote_bootstrap.sh` & `comfycolab download`.
- `ColabOrchestrator`: Enforce strict 120s `Task` timeout during `.waitingForDriveAuth`, strict sequential teardown (`await oldHandle.terminateGracefully()` + `2s` cooldown) before spawning replacement tunnel in `reconnectTunnel()`, Re-attach check combining `colab sessions` + `~/.config/colab-cli/sessions.json` + `colab status -s <sessionName>`, and `onReady` callback for External Browser launch.

- [ ] **Step 4: Run tests**

Run: `cd macos/ComfyColab && swift test --filter "SSHCommandBuilderTests|ColabOrchestratorTests"`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add macos/ComfyColab/Sources/ComfyColabCore/Services/SSHCommandBuilder.swift macos/ComfyColab/Sources/ComfyColabCore/Services/ColabOrchestrator.swift macos/ComfyColab/Tests/ComfyColabCoreTests/SSHCommandBuilderTests.swift macos/ComfyColab/Tests/ComfyColabCoreTests/ColabOrchestratorTests.swift
git commit -m "feat(macos): implement SSHCommandBuilder and ColabOrchestrator state machine"
```

---

### Task 8: `TelemetryService` & `IdleWatchdog` (Bảo Vệ Compute Units)

**Files:**
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Services/TelemetryService.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Services/IdleWatchdog.swift`
- Test: `macos/ComfyColab/Tests/ComfyColabCoreTests/TelemetryAndWatchdogTests.swift`

**Interfaces:**
- Consumes: `TelemetrySnapshot` (`TelemetryModels.swift`), `AppSettings.idleStopMinutes`.
- Produces:
  - `public enum WatchdogAction: Equatable, Sendable { case none, sendPreStopWarning(remainingSeconds: Int), triggerAutoStop }`
  - `public struct IdleWatchdog: Sendable`:
    - `public private(set) var idleSeconds: TimeInterval`
    - `public mutating func step(queueActive: Bool, isConnected: Bool, deltaSeconds: TimeInterval, limitMinutes: Int) -> WatchdogAction`
  - `public final class TelemetryService`:
    - `public static func decode(systemStatsData: Data, queueData: Data, idleSeconds: TimeInterval, fetchedAt: Date = Date()) throws -> TelemetrySnapshot`
    - `public func fetchSnapshot(baseURL: URL, idleSeconds: TimeInterval) async throws -> TelemetrySnapshot`

- [ ] **Step 1: Write failing tests in `TelemetryAndWatchdogTests.swift` (pins Review Focus #3)**

```swift
    func testWatchdogPausesIdleDuringReconnectingAndResetsOnQueue() {
        var watchdog = IdleWatchdog()
        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: true, deltaSeconds: 600, limitMinutes: 20), .none)
        XCTAssertEqual(watchdog.idleSeconds, 600, accuracy: 0.1)

        // Disconnected/reconnecting must pause idle accumulation, neither reset nor advance
        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: false, deltaSeconds: 900, limitMinutes: 20), .none)
        XCTAssertEqual(watchdog.idleSeconds, 600, accuracy: 0.1)

        // Advance to 2-minute warning (1080s of 1200s)
        XCTAssertEqual(watchdog.step(queueActive: false, isConnected: true, deltaSeconds: 480, limitMinutes: 20), .sendPreStopWarning(remainingSeconds: 120))

        // Queue activity resets counter & clears warning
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

Run: `cd macos/ComfyColab && swift test --filter TelemetryAndWatchdogTests`
Expected: FAIL.

- [ ] **Step 3: Implement `TelemetryService.swift` and `IdleWatchdog.swift`**

Follow `specs/001-comfycolab-macos-v2/contracts/comfyui-http-telemetry.md` exactly: 2-minute warning at `limitSeconds - 120`, threshold at `limitSeconds`, `0` disables Auto-Stop, `3` consecutive HTTP failures signal tunnel disconnect to `ColabOrchestrator`.

- [ ] **Step 4: Run test**

Run: `cd macos/ComfyColab && swift test --filter TelemetryAndWatchdogTests`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add macos/ComfyColab/Sources/ComfyColabCore/Services/TelemetryService.swift macos/ComfyColab/Sources/ComfyColabCore/Services/IdleWatchdog.swift macos/ComfyColab/Tests/ComfyColabCoreTests/TelemetryAndWatchdogTests.swift
git commit -m "feat(macos): implement HTTP TelemetryService and reconnect-aware IdleWatchdog"
```

---

### Task 9: Giao Diện Native MVP (`DashboardView`, `AuthPromptSheet`, `MenuBarView`, `AppDelegate`)

**Files:**
- Create: `macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabApp/App/AppDelegate.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabApp/Views/AuthPromptSheet.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabApp/Views/LogConsoleView.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabApp/Views/SettingsView.swift`

**Interfaces:**
- Consumes: `ColabOrchestrator`, `AppState`, `GPUConfig`, `AppSettings`, `PreFlightService` (Tasks 4–8).
- Behavior: Opens `localURL` in default browser via `NSWorkspace.shared.open(localURL)` on `.ready` when `openMode == .externalBrowser`; intercepts `applicationShouldTerminate` and `NSWorkspace.willSleepNotification` in `AppDelegate`; shows Colab Pro/PAYG notice and 1-click Pre-Flight buttons.

- [ ] **Step 1: Implement `AppDelegate.swift` & `ComfyColabApp.swift`**

Include `WindowGroup`, `Settings`, `MenuBarExtra` displaying live VRAM & status icon, and `UNUserNotificationCenter` authorization request.

- [ ] **Step 2: Implement `DashboardView.swift`, `AuthPromptSheet.swift`, `LogConsoleView.swift`, `MenuBarView.swift`, `SettingsView.swift`**

- `DashboardView`: Banner Re-attach nếu phát hiện phiên `comfy-app`; picker GPU (`T4/L4/G4/A100/H100`) + toggle High-RAM; nút Start/Stop; thanh tiến trình theo `BootstrapStage`; thẻ thông báo yêu cầu Colab Pro/PAYG.
- `AuthPromptSheet`: Tự phân biệt `.waitingForColabAuth` (ô dán mã OAuth) vs `.waitingForDriveAuth` (hiển thị đếm ngược `120s`, nút "Tôi đã cấp quyền trên trình duyệt (Nhấn Enter)" hoặc ô dán mã).

- [ ] **Step 3: Build SwiftPM executable + run all unit tests**

Run: `cd macos/ComfyColab && swift build && swift test`
Expected: Build succeeds and all `ComfyColabCoreTests` pass.

- [ ] **Step 4: Commit**

```bash
git add macos/ComfyColab/Sources/ComfyColabApp
git commit -m "feat(ui): build MVP native dashboard, dual-auth sheet, menu bar and quit guard"
```

---

### Task 10: Nhúng `ComfyWebView` Đầy Đủ (`WKUIDelegate` + `WKDownloadDelegate`)

**Files:**
- Create: `macos/ComfyColab/Sources/ComfyColabCore/Services/WebViewNavigationHelper.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyWebView.swift`
- Modify: `macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift`
- Test: `macos/ComfyColab/Tests/ComfyColabCoreTests/WebViewPolicyTests.swift`

**Interfaces:**
- Produces:
  - `public struct WebViewNavigationHelper`:
    - `public static func shouldDownload(shouldPerformDownload: Bool, scheme: String?) -> Bool`
    - `public static func uniqueDestinationURL(in directory: URL, suggestedFilename: String, fileExists: (URL) -> Bool) -> URL`
- Behavior (`ComfyWebView`): `WKUIDelegate` (`runOpenPanelWith`, `runJavaScriptAlertPanelWithMessage`, `runJavaScriptConfirmPanelWithMessage`, `runJavaScriptTextInputPanelWithPrompt`), `WKNavigationDelegate` + `WKDownloadDelegate` (saves to `~/Downloads` safely), preserves native DOM drag-and-drop & standard Edit menu shortcuts, and includes a persistent **"Mở trên trình duyệt ngoài"** toolbar button.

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

Run: `cd macos/ComfyColab && swift test --filter WebViewPolicyTests`
Expected: FAIL.

- [ ] **Step 3: Implement `WebViewNavigationHelper.swift`, `ComfyWebView.swift`, and toggle in `DashboardView.swift`**

- [ ] **Step 4: Run `swift build && swift test`**

Run: `cd macos/ComfyColab && swift build && swift test`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add macos/ComfyColab/Sources/ComfyColabCore/Services/WebViewNavigationHelper.swift macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyWebView.swift macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift macos/ComfyColab/Tests/ComfyColabCoreTests/WebViewPolicyTests.swift
git commit -m "feat(webview): add WKWebView with complete WKUIDelegate, blob downloads and browser fallback"
```

---

### Task 11: Tích Hợp Trình Tải Mô Hình (`ModelDownloaderSheet`)

**Files:**
- Modify: `macos/ComfyColab/Sources/ComfyColabCore/Services/ColabOrchestrator.swift`
- Create: `macos/ComfyColab/Sources/ComfyColabApp/Views/ModelDownloaderSheet.swift`
- Modify: `macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift`
- Test: `macos/ComfyColab/Tests/ComfyColabCoreTests/SSHCommandBuilderTests.swift`

**Interfaces:**
- Consumes: `ModelDownloadRequest` (Task 4), `SSHCommandBuilder.buildDownloadCommand` & `redactedLogPreview` (Task 7), `comfycolab download` (Task 3).
- Produces: `@MainActor public func runModelDownload(_ request: ModelDownloadRequest) async throws` on `ColabOrchestrator`.
- Concurrency safety: Executes over the single SSH `ControlMaster` socket (or cleanly pauses/resumes the log-tail connection if `ControlMaster` is unavailable per Task 0 findings) so a second `colab ssh` connection never triggers `HTTP 429`.

- [ ] **Step 1: Add failing tests for single/batch `buildDownloadCommand` & token redaction in `SSHCommandBuilderTests.swift`**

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

Run: `cd macos/ComfyColab && swift test --filter SSHCommandBuilderTests`
Expected: FAIL.

- [ ] **Step 3: Implement `runModelDownload(_:)` in `ColabOrchestrator.swift` and `ModelDownloaderSheet.swift`**

- [ ] **Step 4: Run `swift build && swift test`**

Run: `cd macos/ComfyColab && swift build && swift test`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add macos/ComfyColab
git commit -m "feat(downloader): integrate ModelDownloaderSheet with remote comfycolab download"
```

---

### Task 12: Kiểm Thử Toàn Diện, Đóng Gói `.app`/DMG & Đồng Bộ Graphify

**Files:**
- Modify: `README.md` (document macOS desktop app usage, Colab Pro requirement, and DMG signing/Gatekeeper instructions)

- [ ] **Step 1: Run full Python & Swift automated test suites**

Run:
```bash
python3 -m unittest discover -s tests -v
cd macos/ComfyColab && swift test
```
Expected: All existing (`24`) + new Python tests and all `ComfyColabCoreTests` pass with zero skipped assertions.

- [ ] **Step 2: Refresh Graphify AST Knowledge Graph**

Run: `/Users/nguyenducvuong/.local/bin/graphify update .`
Expected: Updates `graphify-out/graph.json` and `graphify-out/GRAPH_REPORT.md` to reflect new Python & Swift symbols (AST-only, zero API cost).

- [ ] **Step 3: Generate Xcode project & build Release `.app` bundle**

Run:
```bash
cd macos/ComfyColab && xcodegen generate && xcodebuild -scheme ComfyColab -configuration Release -archivePath build/ComfyColab.xcarchive archive
```
Expected: Valid non-sandboxed `ComfyColab.app` archive built for macOS 14.0+.

- [ ] **Step 4: Run manual E2E & exception checklist from `quickstart.md`**

Verify on real paid Colab session: (1) cold & warm `.tar.zst` boot (`MyDrive/ComfyUI_Data`), (2) Wi-Fi disconnect/reconnect mid-render, (3) 120s `drivemount` timeout & retry, (4) Quit interception, (5) `WKWebView` file upload + workflow save prompt + `blob:` download + external browser fallback, (6) Idle Auto-Stop notification & `colab stop`.

- [ ] **Step 5: Commit documentation & final verification**

```bash
git add README.md graphify-out
git commit -m "docs: add macOS ComfyColab app guide and update knowledge graph"
```
