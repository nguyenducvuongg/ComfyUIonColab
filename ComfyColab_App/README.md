<p align="center">
  <img src="assets/comfycolab-avatar.png" alt="ComfyColab Logo" width="96" />
</p>

# ComfyColab v2 — Ứng Dụng Desktop macOS Native & Headless Engine

> **Bối cảnh kho mã nguồn kép (Dual-Version Repository):** Thư mục `ComfyColab_App/` là phiên bản v2 gồm ứng dụng desktop macOS native (**SwiftUI Dark-Mode-Only + Apple Liquid Glass**) và engine Python `comfycolab` chạy chế độ headless. Phiên bản Notebook gốc [../comfyColab_Notebook/](../comfyColab_Notebook/README.md) (Google Colab Notebook + Tailscale/SSH/Cloudflare) được giữ song song và dùng chung kho dữ liệu Google Drive `MyDrive/ComfyUI_Data/`.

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
- **Workspace Tích Hợp, Telemetry GPU, Compute Units, Nhật Ký & Menu Bar:**
  - Bộ nhận diện **App Icon & Avatar** riêng (`assets/comfycolab-avatar.png`, `BrandAvatar.imageset` và `AppIcon.appiconset`) hiển thị ở Sidebar, Menu Bar và Bundle ứng dụng.
  - Khi kết nối thành công, thẻ **Thông số phiên GPU (Live)** hiển thị trực tiếp tên GPU, `% VRAM` / `% RAM`, hàng đợi Render (`Đang chạy / Chờ`), thời gian chạy & thời gian rảnh; đồng thời tự động truy vấn `colab usage` mỗi 60 giây để hiển thị **Compute Units (CU)** còn lại, tốc độ tiêu thụ (`/giờ`), thời gian ước tính còn lại và số phiên đang cấp phát.
  - Thẻ **Nhật ký hệ thống (`LogConsoleView`)** theo dõi toàn bộ log theo thời gian thực với bộ lọc (`Tất cả`, `Các bước`, `Lỗi`), ô tìm kiếm, tự cuộn, che bí mật (`HF_TOKEN`, `CIVITAI_API_KEY`) và bản xem nhanh 5 dòng mới nhất ngay trên **Tổng quan phiên**.
  - Mở ComfyUI qua **Trình duyệt mặc định** (`externalBrowser`) hoặc **Cửa sổ tích hợp `WKWebView`** (`embeddedWebView`) ngay trong app.
  - **Menu Bar Extra** hiển thị avatar ứng dụng, trạng thái phiên, `% VRAM`, `Compute Units`, hàng đợi Render, thời gian rảnh và nút dừng GPU tức thì.
  - **Idle Watchdog** (mặc định `20` phút, tùy chỉnh `5–240` phút hoặc `0` để tắt) cảnh báo trước 2 phút và tự dừng GPU khi rảnh; hỏi xác nhận khi thoát app hoặc cảnh báo khi máy Mac sắp ngủ mà GPU còn chạy.
  - **Model Downloader** tích hợp tải model đơn lẻ hoặc hàng loạt trực tiếp vào `MyDrive/ComfyUI_Data/models/` qua đường hầm SSH đang hoạt động.
- **Quản Lý Nhiều Tài Khoản Google Colab (Login / Logout / Lưu & Swap):**
  - Tự động sao lưu OAuth token vào phân vùng riêng trên **macOS Keychain** (`com.comfycolab.accounts`, dùng đúng Python interpreter của `google-colab-cli`) và cô lập tệp `~/.config/colab-cli/sessions.json` theo từng tài khoản (`~/Library/Application Support/ComfyColab/account-sessions/<hash>.json`, quyền `0600`).
  - Hỗ trợ **Đăng nhập**, **Đăng xuất**, **Thêm tài khoản khác** (tự rollback nếu hủy giữa chừng), **Chuyển đổi nhanh 1 chạm** ngay tại thanh công cụ / chân sidebar hoặc mục **Tài khoản & Môi trường**, và **Xóa tài khoản đã lưu** (tự động khóa chuyển đổi khi GPU đang chạy để tránh rò rỉ hoặc kẹt phiên).
- **Tự Động Kiểm Tra & Cập Nhật Từ GitHub Releases (Check for Updates):**
  - Tự động kiểm tra bản phát hành mới từ GitHub Releases khi khởi động (có thể bật/tắt trong **Cài đặt**) hoặc thủ công qua menu **ComfyColab ▸ Kiểm tra cập nhật...** / nút trong **Cài đặt** & **Menu Bar**.
  - Khi có phiên bản mới, app tải tệp `.dmg` trực tiếp từ host tin cậy của GitHub, kiểm tra toàn vẹn `SHA-256` (`SHA256SUMS.txt`), xác thực chữ ký `codesign` và tự thay thế `.app` + khởi động lại (khóa thao tác khi phiên GPU đang chạy).
- **Cải Tiến Mới Nhất v3.2.1 (Tối Ưu L4/A100 CLI, Bảo Mật Training/Drive & Tăng Tốc Toàn Diện):**
  - **Kết nối GPU cao cấp (`L4` / `A100` / `H100` / `G4`) tin cậy hơn qua `colab-cli`:** Chẩn đoán thông minh nguyên nhân từ chối cấp phát (`--gpu`, `High-RAM`, hoặc hết quota/Pay-As-You-Go), chuẩn hoá chuỗi lệnh cấp phát và phục hồi khi gặp lỗi PTY/tạo lại tunnel.
  - **Gia cố bảo mật & chống mất dữ liệu Training / Drive:** Chặt path traversal và symlink thoát ra ngoài trong `drive_fs`, `training` và `auto-caption`, kiểm tra xung đột PID trước khi ghi, rollback Keychain token khi chuyển tài khoản bị lỗi khôi phục phiên, và truyền `allowedHost` cho pop-out `WKWebView`.
  - **Tăng tốc khởi động, telemetry & SwiftUI:** Hợp nhất monorepo Python về một gói `ComfyColab_App/comfycolab` duy nhất, giữ cache SHA-256 requirements trong thư mục tạm, bỏ qua cài lại CUDA PyTorch khi không có GPU NVIDIA, cache health storage 180s, giảm tải polling Drive FUSE (`3.0s` + `st_mtime_ns` + ghi PID atomic), dùng chung `URLSession`, khoanh vùng `TimelineView` và ổn định ID log khi cắt bớt.
- **Cải Tiến v3.2.0 (Auto Caption Ảnh Dataset Cho LoRA Training):**
  - **Tạo caption ngay trong LoRA Training Studio:** sau khi cấp phát GPU → kết nối Drive → quét/tạo thư mục thành công, chọn dataset rồi chạy **Florence-2 (GPU)** để mô tả chi tiết từng ảnh, hoặc **Chỉ trigger word** (không tải model, ghi ngay `<trigger>, photo`) để có caption dùng được tức thì.
  - **Ghép trigger word tự động:** caption = `<trigger>, <mô tả>` (trigger lấy từ form Studio, sửa được trước khi chạy); tuỳ chọn **Ghi đè .txt đã có**, mặc định bỏ qua ảnh đã có caption.
  - **Worker tách tiến trình trên Colab (`comfycolab auto-caption`):** Florence-2 fp16 chạy trong venv training, ghi `<tên_ảnh>.txt` cạnh ảnh trên Drive để trainer đọc ngay; tiến độ `done/total` + tên ảnh đang xử lý hiển thị trong app qua telemetry `:8199` (`caption_status`), tự quét lại số caption khi xong và **khóa nút Train** khi caption đang chạy.
- **Cải Tiến v3.1.0 (LoRA Training Studio *Prepare-then-Confirm*):**
  - **Chuẩn bị trước khi train:** Cấp phát GPU → mount Google Drive → quét/tạo thư mục training (`created · kept`) → chỉ khi sẵn sàng mới hiện Studio, kèm chip trạng thái GPU / Drive / thư mục / engine + số dataset và đồng hồ đếm thời gian GPU đang chạy.
  - **Hai chế độ train:** **Tự động** (template có sẵn `flux_lora_starter` / `krea2_realistic_skin` → *Train with template*) và **Thủ công** (family / objective / engine / run name / trigger / rank+alpha / LR / steps / resolution / grace); **Confirm & Train** chỉ bật khi draft hợp lệ (run name khác rỗng, dataset có ảnh, thông số hợp lệ).
  - **Khởi chạy qua `ControlMaster` sẵn có:** lệnh `comfycolab start-training` chạy trên đường hầm SSH đang mở (không mở tunnel mới, không đốt thêm Compute Unit); telemetry `.completed` / `.failed` tự chuyển sang pane tiến trình, LoRA đã xuất và đếm ngược auto-stop; **Free GPU** và tạo thư mục dataset mới ngay trong Studio.
  - **Reattach thông minh:** mở lại app khi runtime đang train thì trả về đúng pane tiến trình thay vì form cấu hình.
- **Cải Tiến v3.0.1a (Bộ Logo/Avatar C³ Mới & Đồng Bộ Phiên Bản):**
  - **Logo & Avatar C³ (ComfyUI + Colab + Cloud) Liquid Glass:** Cập nhật bộ nhận diện ứng dụng (`AppIcon.appiconset`, `BrandAvatar.imageset`, `assets/comfycolab-avatar.png`) kết hợp chữ `C` đặc trưng của ComfyUI, vòng tròn đan xen Google Colab và biểu tượng đám mây node-graph phát sáng trên nền đen sâu; hỗ trợ hậu tố phiên bản chữ cái (`3.0.1a`) trong `AppUpdateService`.
- **Cải Tiến v3.0.1 (Model LoRA Mới, Preset Mục Tiêu & Cây Drive Trong Training):**
  - **LoRA Training Studio (Chọn 1 trong 2 chế độ trước khi nối GPU):** Hỗ trợ 15 dòng model gồm **Ảnh** (`Krea 2`, `FLUX.2`, `FLUX.1`, `Z-Image`, `Qwen-Image`, `SDXL`, `Pony`, `SD 1.5`), **Video** (`MiniMax H3`, `LTX-2`, `Wan 2.1/2.2`, `SD 3.5/LTX`) và **Nhạc/Bài hát** (`ACE-Step 1.5`, `ACE-Step 1.5 XL`, `Custom Song/Music`) qua **Ostris AI-Toolkit** & **Kohya_ss**, tự sinh preset cho 9 mục tiêu (*Khuôn mặt*, *Nhân vật*, *Phong cách*, *Dáng người / Body*, *Chi tiết Da chân thật*, *Sản phẩm*, *Video Motion*, *Giọng hát*, *Thể loại/Nhạc cụ*) kèm `Trigger Word`, ghép telemetry `:8199` và **Training Guard**.
  - **Interactive Google Drive Explorer & Side Drawer (`ControlMaster`):** Tab **Drive** & **Drive Tree Side Drawer** mở ngay cạnh WebUI khi train cho phép thêm/xóa tệp nhanh trên từng dòng, xóa hàng loạt, di chuyển, kéo-thả theo từng thư mục và tạo/sửa ngay caption `.txt` hoặc lời bài hát `.lrc`.
  - **Visible Optimization Suite:** Tùy chọn **Boot Profile** (`Nhanh` / `Cân bằng` / `Đầy đủ` / `Tùy chỉnh`), **VRAM Preset** (`Auto` / `LowVRAM` / `NormalVRAM` / `HighVRAM`), bật/tắt **SageAttention** theo GPU, ước lượng tiêu hao `~CU/h`, đo thời gian từng giai đoạn boot, thẻ **Optimization Advisor** gợi ý tối ưu 1 chạm và **Storage Health + Cleanup** dọn rác/cache NVMe & Drive an toàn.
- **Cải Tiến v2.5.0 (Always-Latest, Tailscale Hybrid, Kill-All Sessions & Tech Noir):**
  - **Tailscale Hybrid Serve & Route Switcher (`Opt-In`):** Tùy chọn chạy song song `tailscaled` (userspace networking) + `tailscale serve` cùng đường hầm OpenSSH (giữ nguyên telemetry GPU, Model Downloader & ComfyReel SQLite Sync). Nhập **Tailscale Auth Key** an toàn vào **macOS Keychain** (`com.comfycolab.tailscale`), cấu hình hostname (`colab-comfy`) và chuyển đổi tức thì giữa tuyến **SSH Tunnel** và **Tailscale Direct (`https://*.ts.net`)** ngay trên thanh công cụ `ComfyWebView` & `ComfyReelPopoutView`.
  - **Phone VCam QR Sheet:** Tạo mã QR HTTPS (`CoreImage`) chuẩn Secure Context ngay trong app để mở nhanh **ComfyReel VCam (`/comfyreel/`)** hoặc **ComfyUI (`/`)** trực tiếp trên điện thoại cùng mạng Tailscale.
  - **Giao diện Black Tech Noir (`swiftui-flx`):** Nền đen thuần `#000000`, lưới vi điểm kỹ thuật `24pt` và điểm nhấn Cyan công nghệ `#22D3EE`.
  - **Always-Latest + Fast Manifest Diff & Nhật ký sạch (`Fast Boot`):** Mặc định bật `updateNodes = true` để ComfyUI Core, `ComfyUI-Pixaroma`, `ComfyReel` (`origin/HEAD`, có thể ghim khẩn cấp qua `COMFYCOLAB_COMFYREEL_COMMIT`), các Custom Nodes mặc định và cả Custom Nodes người dùng tự cài luôn chạy phiên bản mới nhất; sử dụng `git ls-remote` + `custom_nodes_manifest.json` để bỏ qua tức thì node chưa có commit mới (`12` luồng song song), kết hợp cache SHA-256 `.comfycolab_core_reqs.sha256` bỏ qua cài lại `requirements.txt` không đổi, trì hoãn probe đến `[COMFYCOLAB_STAGE:LAUNCHING]`/`REATTACHED`, nén đường hầm SSH (`-C`, `TCPKeepAlive`, `IPQoS=throughput`), ép `--only-binary=:all:` cho `sageattention` và cache `folder_paths` 10 giây.
  - **ComfyReel (Opt-In, Always-Latest) & Dual Workspace Split/Pop-Out:** Tùy chọn bật ComfyReel trong **Cài đặt** (luôn đồng bộ bản mới nhất từ upstream), chạy SQLite an toàn trên `/tmp/comfyreel/data.db` (`sqlite3.backup()` đồng bộ Drive mỗi 30 giây & khi tắt) cùng chế độ xem `ComfyUI | ComfyReel | Chia đôi` không reload và cửa sổ tách rời `ComfyReel Studio`.

### 📥 Tải Trực Tiếp Bản Cài Đặt (macOS `.dmg`)

- Tải bản phát hành mới nhất tại: [GitHub Releases (`ComfyColab-3.2.1-macOS.dmg`)](https://github.com/nguyenducvuongg/ComfyUIonColab/releases/latest)

---

## ⚠️ Chính Sách Google Colab (Bắt Buộc Gói Trả Phí)

`ComfyColab v2` sử dụng tính năng kết nối SSH từ xa (`colab ssh`) của `google-colab-cli`. Do đó:

- **Được hỗ trợ:** **Google Colab Pro**, **Colab Pro+**, hoặc tài khoản có **Compute Units (Pay-as-you-go)**.
- **Không hỗ trợ Free Tier:** Tài khoản Google Colab miễn phí không được Google cấp quyền mở SSH từ xa tới runtime GPU. Khi khởi tạo trên tài khoản Free, backend Colab sẽ từ chối với lỗi phân quyền (`HTTP 403`, `quota or entitlement`, hoặc `Backend rejected accelerator`). Nếu dùng tài khoản miễn phí, vui lòng sử dụng phiên bản Notebook ở [../comfyColab_Notebook/](../comfyColab_Notebook/README.md) hoặc mở nhanh: [![Open In Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nguyenducvuongg/ComfyUIonColab/blob/main/comfyColab_Notebook/ComfyUI_Colab_Ultra.ipynb).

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

> **Tự động sửa trong app:** Mở tab **Tài khoản & Môi trường** trong `ComfyColab.app`, thẻ **Kiểm tra môi trường máy Mac** (`PreFlightService`) sẽ kiểm tra đủ 3 thành phần (`colab`, `~/.ssh/id_ed25519`, `~/.config/colab-cli/settings.json`). Miễn máy Mac đã cài sẵn `uv`, bạn chỉ cần bấm **"Cài đặt & sửa tự động"** để app tự cài `google-colab-cli`, tạo khóa Ed25519 và ghi `settings.json`.

---

## 🔐 Hướng Dẫn Đăng Nhập Google OAuth Lần Đầu

### Cách 1: Đăng nhập trực tiếp trong `ComfyColab.app` (Khuyên dùng)

1. Mở `ComfyColab.app` và chuyển sang tab **Tài khoản & Môi trường** ở thanh bên.
2. Đảm bảo thẻ **Kiểm tra môi trường máy Mac** đã báo **Môi trường đã sẵn sàng**.
3. Trong thẻ **Tài khoản Google Colab**, bấm **"Đăng nhập Google Colab"** (`colab whoami`):
   - App sẽ tự mở trang Google OAuth (`accounts.google.com/o/oauth2/...` với `token_usage=remote`) trên trình duyệt và hiện hộp thoại hướng dẫn 3 bước.
   - Đăng nhập tài khoản Google có Colab trả phí, **sao chép mã xác thực**, rồi bấm **"Dán từ Clipboard"** ➔ **"Xác nhận mã"**.
   - Token OAuth được `google-colab-cli` lưu an toàn trong **macOS Keychain** (`google-colab-cli` / `oauth_token`), giúp phát hiện phiên đang chạy (`Re-attach`) và dừng GPU mượt mà.
4. Quay lại **Tổng quan phiên**, chọn GPU (`T4`, `L4`, `A100`, `H100`...) và bấm **"Khởi chạy GPU & ComfyUI"**; khi máy chủ Colab yêu cầu gắn Google Drive (`colab drivemount`), làm theo hộp thoại đếm ngược **120 giây** rồi bấm **"Tiếp tục"**.

### Cách 2: Đăng nhập trước bằng Terminal (Tùy chọn)

```bash
colab whoami
```

Làm theo liên kết Google OAuth hiện trên terminal để đăng nhập 1 lần (sau khi xong lệnh sẽ in `Email:` và thời hạn token).

---

## 📦 Build, XcodeGen, Đóng Gói `.dmg` & Chạy `ComfyColab.app`

### Build `.app` hoặc đóng gói trình cài đặt `.dmg`

```bash
cd ComfyColab_App/macos/ComfyColab
bash scripts/build_app.sh      # Tạo build/ComfyColab.app (Release qua XcodeGen + xcodebuild)
bash scripts/build_dmg.sh      # Tạo và kiểm chứng build/ComfyColab-3.2.1-macOS.dmg + SHA256SUMS.txt
open build/ComfyColab.app
```

Script `scripts/build_app.sh` và `scripts/build_dmg.sh` sẽ tự động:
1. Sinh dự án Xcode từ [project.yml](macos/ComfyColab/project.yml) bằng `xcodegen generate` (tích hợp `ComfyColabCore.framework`, `AppIcon.appiconset`, `Info.plist`, `ComfyColab.entitlements`).
2. Build cấu hình **Release** bằng `xcodebuild` (`SWIFT_STRICT_CONCURRENCY = complete`) vào `build/ComfyColab.app` (hoặc fallback sang `swift build -c release` nếu máy không có `xcodebuild`).
3. Ký ad-hoc không bật App Sandbox cho cả `ComfyColabCore.framework` và `ComfyColab.app` (`com.apple.security.app-sandbox = false`), kiểm tra `codesign --verify --deep --strict`.
4. (`build_dmg.sh`) Đóng gói `build/ComfyColab-3.2.1-macOS.dmg` kèm liên kết `/Applications` và `build/SHA256SUMS.txt`, kiểm tra toàn vẹn bằng `hdiutil verify`, mount thử và xác thực chữ ký trong ảnh đĩa.

### Mở & Phát Triển Trực Tiếp Trong Xcode

```bash
cd ComfyColab_App/macos/ComfyColab
xcodegen generate
open ComfyColab.xcodeproj
```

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

### Kiểm thử Python Engine (`ComfyColab_App`)
```bash
cd ComfyColab_App
python3 -m unittest discover -s tests -v
bash -n scripts/remote_bootstrap.sh
```

### Kiểm thử Swift Core, Build Xcode & Đóng gói `.app` / `.dmg`
```bash
cd ComfyColab_App/macos/ComfyColab
swift test -Xswiftc -strict-concurrency=complete
xcodegen generate
bash -n scripts/install_colab_cli.sh scripts/build_app.sh scripts/build_dmg.sh
bash scripts/build_dmg.sh
codesign --verify --deep --strict --verbose=2 build/ComfyColab.app
codesign -dv --entitlements :- build/ComfyColab.app
```

### Kiểm thử bản Notebook (`ComfyUI_Colab_Ultra.ipynb` & `ComfyUI_Model_Downloader.ipynb`)
```bash
cd ComfyColab_App
python3 -m unittest tests.test_comfycolab -v
```

---

## 🌐 English Summary

`ComfyColab_App/` contains the v2 **ComfyColab** ecosystem: the unified `comfycolab` headless Python engine (`serve-headless`, `download`, `doctor`, `connect`) plus the native SwiftUI macOS desktop orchestrator (`ComfyColab.app`). The Notebook version in `../comfyColab_Notebook/` stays available alongside it, and both versions share persistent storage at `MyDrive/ComfyUI_Data/`.

- **Design & Localization:** Dark-Mode-only Apple HIG Liquid Glass (`NSAppearanceNameDarkAqua`), using native Liquid Glass APIs on **macOS 26+** with `.ultraThinMaterial` smoked dark fallback on **macOS 14–15** and full Accessibility support (*Reduce Transparency* / *Reduce Motion*). **Vietnamese (`AppLanguage.vi`)** is the default UI language, switchable to **English** in Settings (`Cmd+,`).
- **Paid Colab Tier Required:** `google-colab-cli` remote SSH (`colab ssh`) requires **Google Colab Pro**, **Colab Pro+**, or **Pay-as-you-go Compute Units**. Free-tier accounts are unsupported and rejected by the Colab backend (`HTTP 403` / quota/entitlement error).
- **Prerequisites:** macOS 14+, Swift 5.9+, `uv` (`brew install uv`), `google-colab-cli==0.8.1` (`uv tool install google-colab-cli`), `~/.ssh/id_ed25519` (`0700`/`0600`), and `~/.config/colab-cli/settings.json` with `"enable_update_check": false` (auto-checkable and 1-click fixable in the app's Pre-Flight card once `uv` is installed).
- **Live GPU Telemetry, Compute Units & Log Console:** Features a bespoke app avatar/icon (`assets/comfycolab-avatar.png`, `BrandAvatar`, `AppIcon`), live GPU name / VRAM / RAM / queue / uptime monitoring (`TelemetryService`), periodic `colab usage` polling displaying Compute Units balance, hourly burn rate, estimated remaining hours, and active assignments, plus the searchable/filterable live `LogConsoleView` and Menu Bar Extra.
- **Multi-Account Login, Logout & One-Click Swap:** `KeychainColabAccountVault` stores per-account OAuth tokens in macOS Keychain (`com.comfycolab.accounts`, using the exact signed Python binary from `colab`'s shebang) and isolates `~/.config/colab-cli/sessions.json` per account (`0600` under `Application Support/ComfyColab/account-sessions/`), supporting add/switch/rollback/remove/sign-out safely when no GPU runtime is active.
- **First-Time Google OAuth & Drive Auth:** Use the in-app **Account & Environment** sidebar tab (`Đăng nhập Google Colab` / `colab whoami`) or run `colab whoami` in Terminal beforehand. The in-app `AuthPromptSheet` automatically opens Google OAuth (`token_usage=remote`) for pasting the authorization code (stored in macOS Keychain by `google-colab-cli`), followed by the 120s-bounded Google Drive mount permission flow (`colab drivemount`) when starting a GPU session.
- **Always-Latest + Fast Manifest Diff:** Defaults `updateNodes = true` so ComfyUI Core, `ComfyUI-Pixaroma`, `ComfyReel` (`origin/HEAD` by default, optional emergency `COMFYCOLAB_COMFYREEL_COMMIT` env pin), default custom nodes, and user-installed custom nodes always track their latest upstream commits with lightweight `git ls-remote` pre-checks against `custom_nodes_manifest.json` (12 parallel workers) plus SHA-256 `requirements.txt` stamp caching (`.comfycolab_core_reqs.sha256`).
- **Tailscale Hybrid, Route Switcher & Phone VCam QR:** Opt-in parallel `tailscaled` + `tailscale serve` mode running alongside OpenSSH (Auth Key stored securely in macOS Keychain `com.comfycolab.tailscale`), toolbar switching between SSH Tunnel and `https://*.ts.net`, and a native `CoreImage` QR modal (`PhoneVCamQRSheet`) for instant mobile VCam access to `/comfyreel/` or `/`.
- **Reliability, Security & Performance Suite (v3.2.1):** Hardens high-tier GPU (`L4`/`A100`/`H100`/`G4`) `colab-cli` allocation diagnostics & fallback handling, enforces strict symlink/path-traversal boundaries across `drive_fs`, `training`, and `auto-caption`, adds Keychain rollback on failed account session swaps, unifies the monorepo onto a single `ComfyColab_App/comfycolab` package, caches Core SHA-256 stamps and 180s storage health checks, reduces Drive FUSE polling (`st_mtime_ns` + atomic PID writes), and optimizes Swift concurrency/UI rendering (`URLSession` reuse, scoped `TimelineView`, monotonic `LogEntry` IDs).
- **Auto Caption Dataset Images (v3.2.0):** The LoRA Training Studio now generates `<image>.txt` captions before training — **Florence-2 (GPU)** writes detailed descriptions, while **Trigger word only** needs no model and writes `<trigger>, photo` instantly; captions are `<trigger>, <description>` (trigger editable before running), existing `.txt` files are skipped unless **Overwrite** is enabled, and `comfycolab auto-caption` runs as a detached worker in the training venv so progress (`done/total`, current image) arrives over `:8199` telemetry (`caption_status`), the dataset list rescans on completion, and **Train** stays disabled while captioning.
- **Prepare-then-Confirm LoRA Training Studio (v3.1.0):** Allocating a GPU, mounting Drive, and scanning/creating training folders now completes before the studio appears; the checklist shows GPU / Drive / folders (`created · kept`) / engine + dataset count with a live GPU idle timer. Studio offers **Auto** (built-in templates → *Train with template*) and **Manual** (family, objective, engine, run name, trigger, rank/alpha, LR, steps, resolution, grace) where **Confirm & Train** stays disabled until the draft validates, then launches `comfycolab start-training` over the existing SSH `ControlMaster` (no extra tunnel, no wasted Compute Units), with telemetry-driven progress, exported LoRA, auto-stop countdown, in-studio folder creation and reattach straight into the progress pane.
- **Bespoke C³ Icon & Update Engine (v3.0.1a):** Updated the macOS App Icon and in-app Brand Avatar (`AppIcon.appiconset`, `BrandAvatar.imageset`, `assets/comfycolab-avatar.png`) to the liquid-glass **C³ (ComfyUI + Colab + Cloud)** emblem and added patch-letter SemVer support (`3.0.1a`) to `AppUpdateService`.
- **Pre-Connect LoRA Training Studio & Drive Explorer (v3.0.1):** Choose **ComfyUI Studio** vs **LoRA Training Studio** (`Krea 2`, `MiniMax H3`, `ACE-Step 1.5` music/song, `FLUX.2`, `Z-Image`, `LTX-2` across 9 objective presets including Face, Character, Style, Body, Realistic Skin Detail, and Vocal/Music via `Ostris AI-Toolkit` + `Kohya_ss` with multiplexed `-L :8199` telemetry, atomic `.safetensors` export to `models/loras/`, and Training Guard auto-stop), manage/add/delete/caption (`.txt`/`.lrc`) Drive files in an inline Training Side Drawer over `ControlMaster`, and use the visible Optimization Suite.
- **Direct `.dmg` Download & In-App Check for Updates:** Download prebuilt `.dmg` releases from [GitHub Releases](https://github.com/nguyenducvuongg/ComfyUIonColab/releases/latest). The app checks GitHub Releases automatically (toggleable in Settings) or on-demand via **ComfyColab ▸ Check for Updates...**, downloads the `.dmg`, verifies `SHA256SUMS.txt` and `codesign --verify --deep --strict`, and swaps & relaunches the `.app` when no GPU session is active.
- **XcodeGen, Build, `.dmg` Packaging & Gatekeeper:**
  ```bash
  cd ComfyColab_App/macos/ComfyColab
  xcodegen generate          # Optional: opens ComfyColab.xcodeproj in Xcode
  bash scripts/build_dmg.sh  # Builds Release .app + build/ComfyColab-3.2.1-macOS.dmg + SHA256SUMS.txt
  open build/ComfyColab.app
  ```
  The app bundle embeds `ComfyColabCore.framework`, `AppIcon.appiconset`, and is ad-hoc signed without App Sandbox (`com.apple.security.app-sandbox = false`). If macOS Gatekeeper blocks launch after downloading, use **Right-click → Open** or run `xattr -cr build/ComfyColab.app`.
- **Verification:** Run `python3 -m unittest discover -s tests -v` and `bash -n scripts/remote_bootstrap.sh` in `ComfyColab_App/`, plus `swift test -Xswiftc -strict-concurrency=complete`, `bash scripts/build_dmg.sh`, `codesign --verify --deep --strict --verbose=2 build/ComfyColab.app`, and `codesign -dv --entitlements :- build/ComfyColab.app` in `ComfyColab_App/macos/ComfyColab/`.

---

## 📄 License

Phát hành theo giấy phép [MIT License](LICENSE).
