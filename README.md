<p align="center">
  <img src="ComfyColab_App/assets/comfycolab-avatar.png" alt="ComfyColab Logo" width="96" />
</p>

# ComfyColab Monorepo (`comfyColab_Notebook` & `ComfyColab_App`)

Kho mã nguồn này lưu trữ song song **2 phiên bản** của hệ sinh thái ComfyUI trên Google Colab với dữ liệu đồng bộ chung tại `MyDrive/ComfyUI_Data/`:

### 🚀 Khởi chạy nhanh Notebook trên Google Colab (Tài khoản Free & Pro)

[![Open In Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nguyenducvuongg/ComfyUIonColab/blob/main/comfyColab_Notebook/ComfyUI_Colab_Ultra.ipynb)
[![Model Downloader](https://img.shields.io/badge/Colab-Model_Downloader-orange?logo=google-colab)](https://colab.research.google.com/github/nguyenducvuongg/ComfyUIonColab/blob/main/comfyColab_Notebook/ComfyUI_Model_Downloader.ipynb)

| Thư mục | Phiên bản | Mô tả | Chạy trực tiếp |
| :--- | :--- | :--- | :--- |
| [comfyColab_Notebook/](comfyColab_Notebook/README.md) | **v1 (Notebook + Tailscale)** | Mã nguồn Google Colab Notebook (`ComfyUI_Colab_Ultra.ipynb`, `ComfyUI_Model_Downloader.ipynb`, engine `comfycolab`, `Tailscale/SSH/Cloudflare`). Chạy được trên cả Google Colab Free và trả phí. | [![Open In Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nguyenducvuongg/ComfyUIonColab/blob/main/comfyColab_Notebook/ComfyUI_Colab_Ultra.ipynb) |
| [ComfyColab_App/](ComfyColab_App/README.md) | **v3.2.1 (macOS App + Headless Engine)** | Ứng dụng desktop macOS native (**SwiftUI Black Tech Noir + Liquid Glass + swiftui-flx**) mang logo & avatar **C³ (ComfyUI + Colab + Cloud)** mới, **LoRA Training Studio** (`Krea 2`, `MiniMax H3`, `ACE-Step 1.5` nhạc/bài hát, `FLUX.2`, `Z-Image`, `LTX-2` + 9 preset mục tiêu Khuôn mặt/Nhân vật/Body/Da chân thật/Giọng hát, **Auto Caption** ảnh dataset bằng Florence-2 hoặc trigger-word), **Google Drive Explorer & Training Side Drawer** (thêm/xóa/tạo caption `.txt`/`.lrc` trực tiếp), **L4/A100 GPU CLI hardening**, **Optimization Suite**, hợp nhất engine đơn & tăng tốc khởi động/UI. | [![Download macOS DMG](https://img.shields.io/github/v/release/nguyenducvuongg/ComfyUIonColab?label=T%E1%BA%A3i%20macOS%20.dmg)](https://github.com/nguyenducvuongg/ComfyUIonColab/releases/latest) |

## Tài liệu thiết kế & kế hoạch v3 / v2

* v3.0 Roadmap Design Spec: [docs/superpowers/specs/2026-12-24-comfycolab-macos-v3-roadmap-design.md](docs/superpowers/specs/2026-12-24-comfycolab-macos-v3-roadmap-design.md)
* v3.0 Implementation Plan: [docs/superpowers/plans/2026-12-24-comfycolab-macos-v3-roadmap.md](docs/superpowers/plans/2026-12-24-comfycolab-macos-v3-roadmap.md)
* Spec Kit (v2): [specs/001-comfycolab-macos-v2/spec.md](specs/001-comfycolab-macos-v2/spec.md)
* Superpowers Implementation Plan (v2): [docs/superpowers/plans/2026-12-06-comfycolab-macos-v2.md](docs/superpowers/plans/2026-12-06-comfycolab-macos-v2.md)
* Constitution: [.specify/memory/constitution.md](.specify/memory/constitution.md)
