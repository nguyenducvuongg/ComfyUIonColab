"""
Quản lý cấu trúc lưu trữ phẳng, liên kết Symlink Google Drive, Workflow Pixaroma và thư mục Model AI.
"""

import os
import shutil
import json
import tempfile
from .config import (
    DEFAULT_COMFYUI_DIR,
    DEFAULT_DRIVE_DATA_DIR,
    load_model_subfolders
)

def _ensure_symlink(link_path, target_path, ensure_target_dir=True):
    """Đảm bảo link_path trỏ đúng tới target_path; tự động dọn broken symlink hoặc thư mục cũ."""
    if ensure_target_dir:
        os.makedirs(target_path, exist_ok=True)

    if os.path.islink(link_path):
        try:
            resolved = os.path.realpath(link_path)
            if os.path.exists(resolved) and os.path.samefile(resolved, target_path):
                return False
        except OSError:
            pass

    if os.path.lexists(link_path):
        try:
            if os.path.islink(link_path) or os.path.isfile(link_path):
                os.remove(link_path)
            elif os.path.isdir(link_path):
                shutil.rmtree(link_path)
        except OSError:
            pass

    parent_dir = os.path.dirname(link_path)
    if parent_dir:
        os.makedirs(parent_dir, exist_ok=True)
    os.symlink(target_path, link_path)
    return True

def setup_model_symlinks(data_dir=DEFAULT_DRIVE_DATA_DIR, comfyui_dir=DEFAULT_COMFYUI_DIR):
    """
    Tạo và liên kết toàn bộ thư mục Model AI từ Google Drive sang ComfyUI.
    Bao gồm cả Background Removal, SeedVR2, Video Models, Checkpoints, LoRA, VAE...
    """
    print("📁 Thiết lập liên kết dữ liệu Google Drive cho toàn bộ thư mục Model AI...")
    subfolders = load_model_subfolders()
    
    for sf in subfolders:
        drive_sf_path = os.path.join(data_dir, sf)
        colab_sf_path = os.path.join(comfyui_dir, sf)
        try:
            _ensure_symlink(colab_sf_path, drive_sf_path)
        except Exception as e:
            print(f"⚠️ Không thể tạo symlink cho {sf}: {e}")

    # Tạo alias chữ thường cục bộ trong ComfyUI/models/seedvr2 -> Drive/models/SEEDVR2 (tránh trùng thư mục trên Drive)
    try:
        _ensure_symlink(
            os.path.join(comfyui_dir, "models", "seedvr2"),
            os.path.join(data_dir, "models", "SEEDVR2"),
            ensure_target_dir=False,
        )
    except Exception:
        pass

def _flatten_directory_safely(base_dir, excluded_prefixes=()):
    """
    Di chuyển an toàn toàn bộ tệp trong thư mục con ra thẳng base_dir.
    Nếu trùng tên tệp tại base_dir, tự động đổi tên có hậu tố số (_1, _2...)
    để tuyệt đối không làm mất dữ liệu người dùng khi dọn dẹp thư mục con.
    """
    if not os.path.exists(base_dir):
        return

    # Duyệt từ cấp sâu nhất lên (topdown=False) để dọn thư mục rỗng an toàn
    for root, dirs, files in os.walk(base_dir, topdown=False):
        if root == base_dir:
            continue

        rel = os.path.relpath(root, base_dir)
        if excluded_prefixes and rel.startswith(excluded_prefixes):
            continue

        for f in files:
            if f.startswith('.'):
                continue
            src = os.path.join(root, f)
            dst = os.path.join(base_dir, f)

            if os.path.lexists(dst) and os.path.abspath(src) != os.path.abspath(dst):
                base_name, ext = os.path.splitext(f)
                idx = 1
                while os.path.lexists(dst):
                    dst = os.path.join(base_dir, f"{base_name}_{idx}{ext}")
                    idx += 1

            try:
                shutil.move(src, dst)
            except Exception:
                pass

        try:
            remaining = [x for x in os.listdir(root) if not x.startswith('.')]
            if not remaining:
                shutil.rmtree(root, ignore_errors=True)
        except Exception:
            pass

def _has_non_excluded_subdirs(base_dir, excluded_prefixes=()):
    """Kiểm tra nhanh mức 1 bằng scandir để bỏ qua os.walk khi thư mục đã phẳng."""
    try:
        with os.scandir(base_dir) as it:
            for entry in it:
                if entry.name.startswith("."):
                    continue
                if entry.is_dir():
                    if excluded_prefixes and entry.name.startswith(excluded_prefixes):
                        continue
                    return True
    except OSError:
        return True
    return False


def migrate_and_flatten_storage(in_dir, out_dir):
    """
    Duy trì cấu trúc phẳng chuẩn cho thư mục Input & Output.
    Giúp xem trước (Preview) video và ảnh mượt mà 100% không bao giờ bị lỗi đường dẫn.
    """
    print("📁 Đang kiểm tra và duy trì cấu trúc phẳng chuẩn gốc cho Output & Input...")
    
    # 1. Gom tất cả tệp trong output về thẳng output/ một cách an toàn chống mất file
    if os.path.exists(out_dir) and _has_non_excluded_subdirs(out_dir):
        _flatten_directory_safely(out_dir)
        # Dọn dẹp thư mục con cũ nếu đã rỗng
        for item in list(os.listdir(out_dir)):
            p = os.path.join(out_dir, item)
            if os.path.isdir(p):
                try:
                    remaining = [x for x in os.listdir(p) if not x.startswith('.')]
                    if not remaining:
                        shutil.rmtree(p, ignore_errors=True)
                except Exception:
                    pass

    # 2. Gom tất cả tệp trong input về thẳng input/ (loại trừ các workflow đặc thù)
    if os.path.exists(in_dir) and _has_non_excluded_subdirs(
        in_dir, excluded_prefixes=('pixaroma', '3d', 'outputs')
    ):
        _flatten_directory_safely(in_dir, excluded_prefixes=('pixaroma', '3d', 'outputs'))
        for item in ['images', 'videos', 'audio']:
            p = os.path.join(in_dir, item)
            if os.path.isdir(p):
                try:
                    remaining = [x for x in os.listdir(p) if not x.startswith('.')]
                    if not remaining:
                        shutil.rmtree(p, ignore_errors=True)
                except Exception:
                    pass

    # 3. Đồng bộ ban đầu từ output sang input nếu input còn trống
    if os.path.exists(out_dir) and os.path.exists(in_dir):
        existing_inputs = [f for f in os.listdir(in_dir) if not f.startswith('.')]
        if not existing_inputs:
            synced_initial = 0
            for f in os.listdir(out_dir):
                if not f.startswith('.'):
                    src_f = os.path.join(out_dir, f)
                    dst_f = os.path.join(in_dir, f)
                    if os.path.isfile(src_f) and not os.path.exists(dst_f):
                        try:
                            shutil.copy2(src_f, dst_f)
                            synced_initial += 1
                        except Exception:
                            pass
            if synced_initial > 0:
                print(f"✅ Đã đồng bộ {synced_initial} tệp đầu ra cũ sang Input để sẵn sàng tái sử dụng.")

def setup_io_directories(data_dir=DEFAULT_DRIVE_DATA_DIR, comfyui_dir=DEFAULT_COMFYUI_DIR):
    """Thiết lập các liên kết symlink chuẩn cho thư mục input và output."""
    drive_input_path = os.path.join(data_dir, "input")
    drive_output_path = os.path.join(data_dir, "output")
    os.makedirs(drive_input_path, exist_ok=True)
    os.makedirs(drive_output_path, exist_ok=True)

    migrate_and_flatten_storage(drive_input_path, drive_output_path)

    _ensure_symlink(os.path.join(comfyui_dir, "input"), drive_input_path, ensure_target_dir=False)
    _ensure_symlink(os.path.join(comfyui_dir, "output"), drive_output_path, ensure_target_dir=False)

    print("✅ Đã liên kết: Input & Output <-> Google Drive (Chuẩn lõi ComfyUI - Preview mượt mà 100%)")
    return drive_input_path, drive_output_path

def _is_junk_filename(name, file_path):
    if '%20' in name or '%2B' in name or '%2b' in name or name.endswith(('.tmp', '.temp', '.bak', '.DS_Store')):
        return True
    if name.endswith('.json'):
        try:
            if os.path.getsize(file_path) == 0:
                return True
        except OSError:
            pass
    return False


def _collect_cleanup_targets(data_dir=DEFAULT_DRIVE_DATA_DIR, temp_dir=None, pip_cache_dir="/root/.cache/pip"):
    """Thu thập danh sách tệp/thư mục rác an toàn có thể dọn mà không ảnh hưởng models hay workflows."""
    targets = []
    seen = set()

    if data_dir and os.path.isdir(data_dir):
        for sub in ("user", "input", "output", "backup"):
            sub_dir = os.path.join(data_dir, sub)
            if not os.path.isdir(sub_dir):
                continue
            for root, _, files in os.walk(sub_dir):
                for f in files:
                    fp = os.path.join(root, f)
                    if fp in seen:
                        continue
                    if _is_junk_filename(f, fp):
                        try:
                            size = os.path.getsize(fp)
                        except OSError:
                            size = 0
                        targets.append((fp, size, False))
                        seen.add(fp)

    resolved_tmp = temp_dir if temp_dir is not None else tempfile.gettempdir()
    if resolved_tmp and os.path.isdir(resolved_tmp):
        try:
            with os.scandir(resolved_tmp) as it:
                for entry in it:
                    name = entry.name
                    if name.startswith("comfycolab_batch.") and entry.is_file(follow_symlinks=False):
                        try:
                            size = entry.stat(follow_symlinks=False).st_size
                        except OSError:
                            size = 0
                        targets.append((entry.path, size, False))
                    elif name.startswith("comfyreel_stage_") and entry.is_dir(follow_symlinks=False):
                        dir_size = 0
                        for root, _, files in os.walk(entry.path):
                            for f in files:
                                try:
                                    dir_size += os.path.getsize(os.path.join(root, f))
                                except OSError:
                                    pass
                        targets.append((entry.path, dir_size, True))
        except OSError:
            pass

    if pip_cache_dir and os.path.isdir(pip_cache_dir):
        for root, _, files in os.walk(pip_cache_dir):
            for f in files:
                fp = os.path.join(root, f)
                try:
                    size = os.path.getsize(fp)
                except OSError:
                    size = 0
                targets.append((fp, size, False))

    return targets


def _safe_disk_usage(path):
    target = path
    while target and not os.path.exists(target):
        parent = os.path.dirname(target)
        if parent == target:
            break
        target = parent
    if not target or not os.path.exists(target):
        return 0, 0
    try:
        usage = shutil.disk_usage(target)
        return int(usage.free), int(usage.total)
    except OSError:
        return 0, 0


def inspect_storage_health(data_dir=DEFAULT_DRIVE_DATA_DIR, temp_dir=None, pip_cache_dir="/root/.cache/pip"):
    """Kiểm tra dung lượng trống Drive/NVMe và thống kê tệp rác/cache có thể dọn."""
    drive_free, drive_total = _safe_disk_usage(data_dir)
    nvme_root = "/content" if os.path.exists("/content") else os.getcwd()
    nvme_free, nvme_total = _safe_disk_usage(nvme_root)
    targets = _collect_cleanup_targets(data_dir=data_dir, temp_dir=temp_dir, pip_cache_dir=pip_cache_dir)
    return {
        "drive_free_bytes": drive_free,
        "drive_total_bytes": drive_total,
        "nvme_free_bytes": nvme_free,
        "nvme_total_bytes": nvme_total,
        "reclaimable_junk_count": len(targets),
        "reclaimable_junk_bytes": sum(item[1] for item in targets),
    }


def cleanup_junk_and_caches(
    data_dir=DEFAULT_DRIVE_DATA_DIR,
    dry_run=False,
    temp_dir=None,
    pip_cache_dir="/root/.cache/pip",
):
    """Dọn tệp rác và cache pip an toàn (hỗ trợ dry_run trước khi xóa thật)."""
    targets = _collect_cleanup_targets(data_dir=data_dir, temp_dir=temp_dir, pip_cache_dir=pip_cache_dir)
    sample_paths = [path for path, _, _ in targets[:10]]
    if dry_run:
        return {
            "dry_run": True,
            "removed_count": len(targets),
            "freed_bytes": sum(size for _, size, _ in targets),
            "sample_paths": sample_paths,
        }

    removed_count = 0
    freed_bytes = 0
    for path, size, is_dir in targets:
        try:
            if is_dir:
                shutil.rmtree(path)
            else:
                os.remove(path)
            removed_count += 1
            freed_bytes += size
        except OSError:
            pass

    return {
        "dry_run": False,
        "removed_count": removed_count,
        "freed_bytes": freed_bytes,
        "sample_paths": sample_paths,
    }


def cleanup_duplicate_encoded_files(target_dir):
    """Dọn dẹp các tệp bị lỗi mã hóa tên URL (%20, %2B) và tệp rác (.tmp, 0-byte) trên Drive."""
    if not os.path.exists(target_dir):
        return 0
    removed = 0
    for root, _, files in os.walk(target_dir):
        for f in files:
            fp = os.path.join(root, f)
            # Dọn các tệp mã hóa URL hoặc tệp rác tạm
            if '%20' in f or '%2B' in f or '%2b' in f or f.endswith(('.tmp', '.temp', '.bak', '.DS_Store')):
                try:
                    os.remove(fp)
                    removed += 1
                    continue
                except Exception:
                    pass
            # Dọn các tệp json 0 byte bị lỗi
            if f.endswith('.json'):
                try:
                    if os.path.getsize(fp) == 0:
                        os.remove(fp)
                        removed += 1
                except Exception:
                    pass
    return removed

def validate_and_heal_symlinks(data_dir=DEFAULT_DRIVE_DATA_DIR, comfyui_dir=DEFAULT_COMFYUI_DIR):
    """
    Kiểm tra và tự động phục hồi toàn bộ hệ thống Symlinks:
    - 38 danh mục Model AI (models/*).
    - Thư mục input và output (phẳng).
    - Thư mục user và workflows.
    Đảm bảo 100% không có broken symlink trước khi ComfyUI khởi chạy.
    """
    healed = 0
    drive_user = os.path.join(data_dir, "user")
    drive_wf = os.path.join(drive_user, "default", "workflows")
    os.makedirs(drive_wf, exist_ok=True)

    link_pairs = [
        (os.path.join(comfyui_dir, sf), os.path.join(data_dir, sf))
        for sf in load_model_subfolders()
    ]
    link_pairs.extend([
        (os.path.join(comfyui_dir, "models", "seedvr2"), os.path.join(data_dir, "models", "SEEDVR2")),
        (os.path.join(comfyui_dir, "input"), os.path.join(data_dir, "input")),
        (os.path.join(comfyui_dir, "output"), os.path.join(data_dir, "output")),
        (os.path.join(comfyui_dir, "user"), drive_user),
        (os.path.join(comfyui_dir, "workflows"), drive_wf),
    ])

    for colab_path, drive_path in link_pairs:
        try:
            if _ensure_symlink(colab_path, drive_path):
                healed += 1
        except Exception:
            pass

    if healed > 0:
        print(f"🔗 [Health-Check] Đã tự động phục hồi và tối ưu {healed} đường liên kết (Symlinks) Google Drive!")
    return healed

def setup_user_and_workflows(data_dir=DEFAULT_DRIVE_DATA_DIR, comfyui_dir=DEFAULT_COMFYUI_DIR):
    """
    Thiết lập lưu trữ 2 chiều cho Workflows và Pixaroma (Alt + W) trên Google Drive.
    Đặt giao diện tiếng Anh (English) mặc định.
    """
    drive_user_dir = os.path.join(data_dir, "user")
    drive_default_workflows = os.path.join(drive_user_dir, "default", "workflows")
    drive_flat_workflows = os.path.join(data_dir, "workflows")
    os.makedirs(drive_default_workflows, exist_ok=True)

    if not os.path.exists(drive_flat_workflows):
        try:
            os.symlink(drive_default_workflows, drive_flat_workflows)
        except Exception:
            pass

    cleaned_count = cleanup_duplicate_encoded_files(drive_user_dir)
    if cleaned_count > 0:
        print(f"🧹 Đã tự động dọn dẹp {cleaned_count} tệp workflow rác bị trùng lặp tên mã hóa (%20, %2B) trên Drive!")

    _ensure_symlink(os.path.join(comfyui_dir, "user"), drive_user_dir, ensure_target_dir=False)
    print("✅ Đã kết nối: ComfyUI/user <-> Drive/user (Đồng bộ toàn bộ Workflow của bạn trên Drive)")

    # Alias links
    try:
        _ensure_symlink(os.path.join(comfyui_dir, "workflows"), drive_default_workflows, ensure_target_dir=False)
    except Exception:
        pass

    # Cấu hình ngôn ngữ English mặc định
    settings_dir = os.path.join(drive_user_dir, "default")
    os.makedirs(settings_dir, exist_ok=True)
    settings_file = os.path.join(settings_dir, "comfy.settings.json")
    settings_data = {}
    if os.path.exists(settings_file):
        try:
            with open(settings_file, "r", encoding="utf-8") as f:
                settings_data = json.load(f)
        except Exception:
            settings_data = {}
    settings_data["Comfy.Locale"] = "en"
    try:
        with open(settings_file, "w", encoding="utf-8") as f:
            json.dump(settings_data, f, indent=4)
        print("🇺🇸 Cấu hình giao diện ComfyUI hiển thị Tiếng Anh (English) mặc định.")
    except Exception:
        pass

    return drive_default_workflows
