# Quickstart & Validation Guide: ComfyColab macOS Native (v2)

**Spec**: [spec.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/spec.md) | **Contracts**: [contracts/](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/contracts)

---

## 1. Phase 0 — Pre-Implementation PoC Spike (15–30 phút)

Thực hiện trên máy Mac mục tiêu bằng tài khoản Google Colab trả phí trước khi viết code Swift `PTYOutputParser`:

### Bước 1: Cài đặt & Cấu hình `google-colab-cli`
```bash
uv tool install google-colab-cli
mkdir -p ~/.ssh ~/.config/colab-cli && chmod 700 ~/.ssh
ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519
cat <<'EOF' > ~/.config/colab-cli/settings.json
{
  "enable_update_check": false
}
EOF
which colab
```
**Expected:** `colab` resolves to an absolute path (e.g. `/Users/<user>/.local/bin/colab`) and `~/.ssh/id_ed25519.pub` exists.

### Bước 2: Cấp phát VM & Ghi nhận log OAuth lần đầu
```bash
colab new -s comfy-poc --gpu T4
```
**Expected:**
- Lần đầu tiên: In URL `https://accounts.google.com/o/oauth2/...token_usage=remote...` và đợi dán mã xác thực; lưu refresh token vào macOS Keychain (`google-colab-cli`).
- Ghi lại nguyên văn chuỗi prompt của `oauth2` để khóa test case cho `PTYOutputParser`.

### Bước 3: Kiểm chứng `colab drivemount`
```bash
colab drivemount -s comfy-poc
```
**Expected:**
- Trình duyệt tự mở một lần tới màn hình cấp quyền Google Drive.
- Ghi lại nguyên văn dòng thông báo trên terminal (đợi `Enter` hay đợi mã) và xác nhận `/content/drive/MyDrive/ComfyUI_Data` truy cập được bên trong Colab.

### Bước 4: Kiểm chứng Single SSH Tunnel (`-L 8188`) & WebSocket ComfyUI
```bash
COLAB_BIN="$(which colab)"
ssh -T -L 127.0.0.1:8188:127.0.0.1:8188 \
  -o "ProxyCommand=${COLAB_BIN} ssh --proxy-mode -s comfy-poc" \
  -o ExitOnForwardFailure=yes \
  -o StrictHostKeyChecking=no \
  -o UserKnownHostsFile=/dev/null \
  -o ServerAliveInterval=30 \
  root@colab-runtime \
  "ls -la /content/drive/MyDrive/ComfyUI_Data && python3 -m http.server 8188 --bind 127.0.0.1"
```
**Expected:** `curl -i http://127.0.0.1:8188/` trên macOS trả về HTTP `200`, xác nhận tunnel một kết nối thông suốt qua WebSocket `ProxyCommand`.

### Bước 5: Dừng sạch VM
```bash
colab stop -s comfy-poc
colab sessions
```
**Expected:** `comfy-poc` biến mất khỏi `colab sessions` và ngừng tiêu tốn Compute Units.

---

## 2. Automated Verification Commands (Sau khi triển khai)

### Python Headless Engine
```bash
python3 -m unittest discover -s tests -v
```
**Expected:** Toàn bộ test cũ (`24` tests) + test mới cho pre-mount Drive, `serve-headless`, `download` đều `OK`.

### Swift Core & Unit Tests
```bash
cd macos/ComfyColab && swift test
```
**Expected:** `ComfyColabCoreTests` chạy toàn bộ test cho `AppState`, `PreFlightService`, `PTYOutputParser`, `SSHCommandBuilder`, `ColabOrchestrator`, `TelemetryService`, `IdleWatchdog`, `WebViewPolicy` đạt 100% pass.

---

## 3. End-to-End User Story Validation Scenarios

- **US1 (1-Click Launch & Storage Parity):** Khởi chạy trên máy Mac, chọn GPU `T4`, hoàn tất OAuth/Drive qua `AuthPromptSheet`, xác nhận `http://127.0.0.1:8188` mở tự động và hiển thị model/workflow từ `MyDrive/ComfyUI_Data`.
- **US2 (Resilience & Safety):** Bắt đầu render trên ComfyUI, tắt Wi-Fi trong 60s rồi bật lại → app chuyển `.reconnecting` → `.ready`, render trên VM không chết; mở lại app sau khi tắt → nhận diện `comfy-app` để Re-attach; kiểm tra Quit alert và Idle Auto-Stop thông báo trước 2 phút.
- **US3 (Embedded WKWebView):** Chuyển sang chế độ Embedded trong Settings → thử upload ảnh qua `LoadImage`, lưu workflow mới (`window.prompt`), kéo-thả JSON workflow, tải ảnh kết quả về `~/Downloads`, dùng `Cmd+C/V`, và nhấn "Mở trên trình duyệt ngoài".
- **US4 (Model Downloader):** Mở `ModelDownloaderSheet`, dán URL tải model nhỏ vào `loras`, kiểm tra token bị che trong `LogConsoleView` và tệp xuất hiện trong `MyDrive/ComfyUI_Data/models/loras/`.
