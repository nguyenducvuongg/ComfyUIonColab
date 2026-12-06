# ComfyColab Monorepo (v1 & v2)

Kho mã nguồn này lưu trữ song song **2 phiên bản** của hệ sinh thái ComfyUI trên Google Colab với dữ liệu đồng bộ chung tại `MyDrive/ComfyUI_Data/`:

| Thư mục | Phiên bản | Mô tả |
| :--- | :--- | :--- |
| [v1-colab-notebook/](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/v1-colab-notebook/README.md) | **v1 (Stable Notebook + Tailscale)** | Mã nguồn Google Colab Notebook gốc (`ComfyUI_Colab_Ultra.ipynb`, `ComfyUI_Model_Downloader.ipynb`, engine `comfycolab`, `Tailscale/SSH/Cloudflare`). Được giữ nguyên vẹn. |
| [v2-macos-app/](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/v2-macos-app/README.md) | **v2 (macOS Native Liquid Glass App + Headless Engine)** | Bản nâng cấp hợp nhất engine `comfycolab` (`serve-headless`, `download`) cùng ứng dụng desktop macOS native SwiftUI Dark Mode + Apple Liquid Glass điều phối qua `google-colab-cli`. |

## Tài liệu thiết kế & kế hoạch v2

* Spec Kit: [specs/001-comfycolab-macos-v2/](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/spec.md)
* Superpowers Implementation Plan v2: [2026-12-06-comfycolab-macos-v2.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/docs/superpowers/plans/2026-12-06-comfycolab-macos-v2.md)
* Constitution: [.specify/memory/constitution.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/.specify/memory/constitution.md)
