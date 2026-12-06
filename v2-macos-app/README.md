# ComfyColab v2 — Ứng Dụng Desktop macOS Native & Headless Engine

> **Bối cảnh kho mã nguồn kép (Dual-Version Repository):** Thư mục `v2-macos-app/` là phiên bản v2 gồm ứng dụng desktop macOS native (**SwiftUI Dark-Mode-Only + Apple Liquid Glass**) và engine Python `comfycolab` chạy chế độ headless. Phiên bản gốc `../v1-colab-notebook/` (Google Colab Notebook + Tailscale/SSH/Cloudflare) được giữ nguyên vẹn và hoạt động song song trên cùng kho dữ liệu Google Drive `MyDrive/ComfyUI_Data/`.

[Tổng Quan & Kiến Trúc](#-tổng-quan--kiến-trúc-v2) • [Chính Sách Google Colab](#-chính-sách-google-colab-bắt-buộc-gói-trả-phí) • [Điều Kiện Tiên Quyết](#-điều-kiện-tiên-quyết-trên-macos) • [Đăng Nhập Google Lần Đầu](#-hướng-dẫn-đăng-nhập-google-oauth-lần-đầu) • [Build & Mở Ứng Dụng](#-build-đóng-gói--chạy-comfycolabapp) • [Kiểm Thử](#-lệnh-kiểm-thử-verification) • [English Summary](#-english-summary)

---

## ✨ Tổng Quan & Kiến Trúc v2

- **Apple HIG Dark-Mode-Only & Liquid Glass (`macOS 14+` & `macOS 26+`):**
  - Giao diện khóa Dark Mode (`NSAppearanceNameDarkAqua`, `.preferredColorScheme(.dark)`) trên nền Obsidian tối sâu với điểm nhấn màu theo trạng thái phiên.
  - Tự động dùng API Liquid Glass gốc trên **macOS 26+** (`GlassEffectContainer`, `.glassEffect(...)`, `.buttonStyle(.glass)` / `.glassProminent`) và fallback mượt mà sang `.ultraThinMaterial` + viền mảnh tối trên **macOS 14–15**, đồng thời tôn trọng cài đặt *Reduce Transparency* và *Reduce Motion*.
- **Ngôn Ngữ Mặc Định Tiếng Việt (`AppLanguage.vi`):**
  - Toàn bộ UI, cảnh báo, nhật ký giai đoạn và hộp thoại mặc định hiển thị bằng **Tiếng Việt**, có nút chuyển đổi sang **English** trong cửa sổ **Cài đặt** (`Cmd+,`).
- **Điều Phối Headless & Đường Hầm SSH Cục Bộ:**
  - Giao tiếp với `google-colab-cli` qua PTY để cấp phát GPU (`T4`, `L4`, `G4`, `A100`, `H100`, tùy chọn `High-RAM`), gắn Google Drive (`colab drivemount`), mở đường hầm OpenSSH (`colab ssh --proxy-mode`) chuyển tiếp ComfyUI về `http://127.0.0.1:8188` (dò cổng trống trong dải `8188..8199` theo cấu hình), và tự khởi chạy `scripts/remote_bootstrap.sh` + `python3 -u -m comfycolab serve-headless`.
  - Hỗ trợ phát hiện và nối lại phiên Colab đang chạy (`Re-attach`) để tránh tạo trùng máy ảo GPU và lỗi giới hạn `HTTP 429`.
- **Workspace Tích Hợp, Menu Bar & Bảo Vệ Compute Units:**
  - Mở ComfyUI qua **Trình duyệt mặc định** (`externalBrowser`) hoặc **Cửa sổ tích hợp `WKWebView`** (`embeddedWebView`) ngay trong app.
  - **Menu Bar Extra** hiển thị nhanh % VRAM, hàng đợi Render, thời gian rảnh, thời gian chạy và nút dừng GPU tức thì.
  - **Idle Watchdog** (mặc định `20` phút, tùy chỉnh `5–240` phút hoặc `0` để tắt) cảnh báo trước 2 phút và tự dừng GPU khi rảnh; hỏi xác nhận khi thoát app hoặc cảnh báo khi máy Mac sắp ngủ mà GPU còn chạy.
  - **Model Downloader** tích hợp tải model đơn lẻ hoặc hàng loạt trực tiếp vào `MyDrive/ComfyUI_Data/models/` qua đường hầm SSH đang hoạt động (tự động che `CIVITAI_API_KEY` và `HF_TOKEN` khỏi log).

---

## ⚠️ Chính Sách Google Colab (Bắt Buộc Gói Trả Phí)

`ComfyColab v2` sử dụng tính năng kết nối SSH từ xa (`colab ssh`) của `google-colab-cli`. Do đó:

- **Được hỗ trợ:** **Google Colab Pro**, **Colab Pro+**, hoặc tài khoản có **Compute Units (Pay-as-you-go)**.
- **Không hỗ trợ Free Tier:** Tài khoản Google Colab miễn phí không được Google cấp quyền mở SSH từ xa tới runtime GPU. Khi khởi tạo trên tài khoản Free, backend Colab sẽ từ chối với lỗi phân quyền (`HTTP 403`, `quota or entitlement`, hoặc `Backend rejected accelerator`). Nếu dùng tài khoản miễn phí, vui lòng sử dụng phiên bản Notebook ở [../v1-colab-notebook/](../v1-colab-notebook/README.md).

---

## 🛠 Điều Kiện Tiên Quyết Trên macOS

1. **Hệ điều hành:** macOS `14.0` (Sonoma) trở lên (khuyến nghị macOS `26+` để có hiệu ứng Liquid Glass gốc).
2. **Công cụ build Swift:** Xcode hoặc Command Line Tools (`swift` 5.9+).
3. **`uv` (quản lý công cụ Python):**
   ```bash
   brew install uv
   ```
4. **`google-colab-cli` (khóa hợp đồng PTY với bản `0.8.1`):**
   ```bash
   uv tool install google-colab-cli
   ```
5. **Khóa SSH Ed25519:** `~/.ssh/id_ed25519` và `~/.ssh/id_ed25519.pub` (quyền thư mục `~/.ssh` là `0700`, khóa riêng `0600`).
6. **Cấu hình `colab-cli`:** `~/.config/colab-cli/settings.json` cần đặt `"enable_update_check": false` để tránh thông báo cập nhật nền làm nhiễu luồng điều khiển PTY.

> **Tự động sửa trong app:** Ngay tại màn hình **Tổng quan phiên**, thẻ **Kiểm tra môi trường máy Mac** (`PreFlightService`) sẽ kiểm tra đủ 3 thành phần (`colab`, `~/.ssh/id_ed25519`, `~/.config/colab-cli/settings.json`). Miễn máy Mac đã cài sẵn `uv`, bạn chỉ cần bấm **"Cài đặt & sửa tự động"** để app tự cài `google-colab-cli`, tạo khóa Ed25519 và ghi `settings.json`.

---

## 🔐 Hướng Dẫn Đăng Nhập Google OAuth Lần Đầu

### Cách 1: Thực hiện trực tiếp trong `ComfyColab.app` (Khuyên dùng)

1. Mở `ComfyColab.app`, kiểm tra thẻ **Kiểm tra môi trường máy Mac** đã báo **Môi trường đã sẵn sàng**.
2. Chọn loại GPU (ví dụ `T4`, `L4`, `A100`...) và bấm **"Khởi chạy GPU & ComfyUI"**.
3. **Bước 1 — Xác thực tài khoản Google Colab (`AuthPromptSheet`):**
   - Nếu máy chưa có phiên đăng nhập `colab-cli`, app sẽ tự mở trang Google OAuth (`accounts.google.com/o/oauth2/...` với `token_usage=remote`) trên trình duyệt và hiện cửa sổ **"Xác thực tài khoản Google Colab"**.
   - Đăng nhập bằng tài khoản Google có Colab trả phí, đồng ý cấp quyền, sau đó **sao chép mã xác thực (authorization code)** và bấm **"Dán từ Clipboard"** ➔ **"Xác nhận mã"** ngay trong app.
4. **Bước 2 — Cấp quyền gắn Google Drive (`colab drivemount`):**
   - Sau khi cấp phát xong GPU VM, hộp thoại **"Cấp quyền gắn kết Google Drive"** (có đồng hồ đếm ngược **120 giây** để tránh treo tiến trình) sẽ hiển thị và mở tab xác thực Google Drive trên trình duyệt.
   - Hoàn tất cấp quyền Drive trên trình duyệt, sau đó quay lại app bấm **"Tiếp tục"** (hoặc dán mã xác thực Drive nếu trình duyệt trả về mã).
5. Khi Drive `MyDrive/ComfyUI_Data/` gắn xong, app tự đồng bộ và khởi động ComfyUI headless qua SSH, rồi mở ComfyUI ở `http://127.0.0.1:8188`.

### Cách 2: Đăng nhập trước bằng Terminal (Tùy chọn)

Nếu muốn hoàn tất Google OAuth trước khi mở app:

```bash
colab sessions
```

Làm theo liên kết Google OAuth hiện trên terminal để đăng nhập 1 lần (lệnh sẽ liệt kê phiên đang chạy hoặc báo `No active sessions found` sau khi xác thực xong).

---

## 📦 Build, Đóng Gói & Chạy `ComfyColab.app`

```bash
cd v2-macos-app/macos/ComfyColab
bash scripts/build_app.sh
open build/ComfyColab.app
```

Script `scripts/build_app.sh` sẽ tự động:
1. Build bản release (`swift build -c release`) và tự nhận diện đường dẫn binary theo kiến trúc (`arm64` / `x86_64`).
2. Tạo gói `build/ComfyColab.app/Contents/{MacOS,Resources}`, chép `Info.plist`, tạo `PkgInfo` (`APPL????`).
3. Ký ad-hoc không bật App Sandbox với `Sources/ComfyColabApp/Resources/ComfyColab.entitlements` (`com.apple.security.app-sandbox = false`) và kiểm tra chữ ký bằng `codesign --verify --verbose=2`.

### Lưu Ý Gatekeeper (Non-Sandbox & Ad-Hoc Signature)

- `ComfyColab.app` **không bật App Sandbox** để có thể gọi `/usr/bin/ssh`, `colab` và bind cổng cục bộ, đồng thời được ký ad-hoc nội bộ (`codesign --sign -`).
- Nếu bạn tải `.app` từ internet hoặc nhận cảnh báo macOS Gatekeeper ở lần mở đầu tiên:
  - **Cách nhanh trên Finder:** Nhấp chuột phải (`Control + Click`) vào `build/ComfyColab.app` ➔ chọn **Open** ➔ bấm **Open** để xác nhận mở.
  - **Hoặc gỡ thuộc tính quarantine qua Terminal:**
    ```bash
    xattr -cr build/ComfyColab.app
    open build/ComfyColab.app
    ```

---

## 🧪 Lệnh Kiểm Thử (Verification)

### Kiểm thử Python Engine (`v2-macos-app`)
```bash
cd v2-macos-app
python3 -m unittest discover -s tests -v
bash -n scripts/remote_bootstrap.sh
```

### Kiểm thử Swift Core, Build & Ký Bundle (`ComfyColab.app`)
```bash
cd v2-macos-app/macos/ComfyColab
swift test
bash -n scripts/build_app.sh
bash scripts/build_app.sh
codesign -dv --entitlements :- build/ComfyColab.app
```

### Kiểm thử hồi quy v1 (không chỉnh sửa `v1-colab-notebook/`)
```bash
cd v1-colab-notebook
python3 -m unittest discover -s tests -v
```

---

## 🌐 English Summary

`v2-macos-app/` contains the v2 **ComfyColab** ecosystem: the unified `comfycolab` headless Python engine (`serve-headless`, `download`, `doctor`, `connect`) plus the native SwiftUI macOS desktop orchestrator (`ComfyColab.app`). The original notebook version in `../v1-colab-notebook/` remains untouched, and both versions share persistent storage at `MyDrive/ComfyUI_Data/`.

- **Design & Localization:** Dark-Mode-only Apple HIG Liquid Glass (`NSAppearanceNameDarkAqua`), using native Liquid Glass APIs on **macOS 26+** with `.ultraThinMaterial` smoked dark fallback on **macOS 14–15** and full Accessibility support (*Reduce Transparency* / *Reduce Motion*). **Vietnamese (`AppLanguage.vi`)** is the default UI language, switchable to **English** in Settings (`Cmd+,`).
- **Paid Colab Tier Required:** `google-colab-cli` remote SSH (`colab ssh`) requires **Google Colab Pro**, **Colab Pro+**, or **Pay-as-you-go Compute Units**. Free-tier accounts are unsupported and rejected by the Colab backend (`HTTP 403` / quota/entitlement error).
- **Prerequisites:** macOS 14+, Swift 5.9+, `uv` (`brew install uv`), `google-colab-cli==0.8.1` (`uv tool install google-colab-cli`), `~/.ssh/id_ed25519` (`0700`/`0600`), and `~/.config/colab-cli/settings.json` with `"enable_update_check": false` (auto-checkable and 1-click fixable in the app's Pre-Flight card once `uv` is installed).
- **First-Time Google OAuth & Drive Auth:** Run `colab sessions` in Terminal beforehand or click **Start GPU & ComfyUI** in the app—the in-app `AuthPromptSheet` automatically opens Google OAuth (`token_usage=remote`) for pasting the authorization code, followed by the 120s-bounded Google Drive mount permission flow (`colab drivemount`).
- **Build, Sign & Gatekeeper:**
  ```bash
  cd v2-macos-app/macos/ComfyColab
  bash scripts/build_app.sh
  open build/ComfyColab.app
  ```
  The bundle is ad-hoc signed without App Sandbox (`com.apple.security.app-sandbox = false`). If macOS Gatekeeper blocks launch after downloading, use **Right-click → Open** or run `xattr -cr build/ComfyColab.app`.
- **Verification:** Run `python3 -m unittest discover -s tests -v` and `bash -n scripts/remote_bootstrap.sh` in `v2-macos-app/`, plus `swift test` and `codesign -dv --entitlements :- build/ComfyColab.app` in `v2-macos-app/macos/ComfyColab/`.

---

## 📄 License

Phát hành theo giấy phép [MIT License](LICENSE).
