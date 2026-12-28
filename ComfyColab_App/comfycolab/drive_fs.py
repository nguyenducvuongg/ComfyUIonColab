"""
Quản lý tệp và cây thư mục an toàn trên Google Drive (MyDrive/ComfyUI_Data/)
chạy qua kênh SSH ControlMaster cho Drive Explorer trên macOS App.
"""

import base64
import io
import json
import os
import shutil
import sys
import tarfile
import tempfile

from .config import DEFAULT_DRIVE_DATA_DIR

PROTECTED_REL_PATHS = frozenset({
    "",
    "models",
    "models/loras",
    "models/checkpoints",
    "models/vae",
    "models/unet",
    "models/diffusion_models",
    "models/text_encoders",
    "input",
    "output",
    "user",
    "user/default",
    "user/default/workflows",
    "workflows",
    "backup",
    "config",
    "training",
    "training/datasets",
    "training/configs",
    "training/runs",
})

MODEL_EXTS = {".safetensors", ".ckpt", ".pt", ".pth", ".bin", ".gguf", ".onnx"}
IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".bmp", ".gif", ".tiff"}
VIDEO_EXTS = {".mp4", ".mkv", ".mov", ".avi", ".webm"}
AUDIO_EXTS = {".wav", ".mp3", ".flac", ".ogg", ".m4a", ".aac"}
TEXT_EXTS = {
    ".txt", ".lrc", ".json", ".yaml", ".yml", ".toml", ".md", ".log", ".cfg", ".ini", ".csv", ".py", ".sh"
}
ARCHIVE_EXTS = {".zip", ".tar", ".gz", ".zst", ".7z", ".rar"}

MAX_WRITE_TEXT_BYTES = 2 * 1024 * 1024
MAX_RAW_IMAGE_FALLBACK_BYTES = 256 * 1024


class DriveFSError(ValueError):
    """Lỗi thao tác hệ thống tệp Drive an toàn."""


def normalize_rel_path(raw_path):
    """Chuẩn hóa đường dẫn tương đối bên trong kho Drive; chặn ký tự độc hại và `..`."""
    if raw_path is None:
        return ""
    if "\x00" in raw_path or "\n" in raw_path or "\r" in raw_path:
        raise DriveFSError("Đường dẫn chứa ký tự không hợp lệ.")
    cleaned = str(raw_path).replace("\\", "/").strip().strip("/")
    if not cleaned or cleaned == ".":
        return ""
    parts = [p for p in cleaned.split("/") if p and p != "."]
    if any(p == ".." for p in parts):
        raise DriveFSError("Không được phép truy cập vượt ngoài thư mục gốc Drive.")
    return "/".join(parts)


def is_protected_rel_path(rel_path):
    """Trả về True nếu rel_path là thư mục lõi được bảo vệ."""
    return normalize_rel_path(rel_path) in PROTECTED_REL_PATHS


def resolve_safe_path(root_dir, rel_path="", must_exist=False, follow_leaf_symlink=True):
    """Giải quyết đường dẫn tuyệt đối nằm chắc chắn bên trong root_dir (chặn symlink escape)."""
    if not root_dir:
        raise DriveFSError("Thiếu đường dẫn gốc Google Drive.")
    root_real = os.path.realpath(root_dir)
    if not os.path.isdir(root_real):
        raise DriveFSError(f"Không tìm thấy thư mục Drive: {root_dir}")

    norm_rel = normalize_rel_path(rel_path)
    if not norm_rel:
        return root_real, ""

    parts = norm_rel.split("/")
    cur = root_real
    # Kiểm tra từng thành phần cha để không đi xuyên symlink thoát ra ngoài
    for part in parts[:-1]:
        cur = os.path.join(cur, part)
        if os.path.lexists(cur):
            cur_real = os.path.realpath(cur)
            if os.path.commonpath([root_real, cur_real]) != root_real:
                raise DriveFSError("Đường dẫn đi qua symlink thoát ra ngoài thư mục gốc Drive.")

    candidate = os.path.join(root_real, norm_rel)
    if os.path.islink(candidate):
        target_real = os.path.realpath(candidate)
        if os.path.commonpath([root_real, target_real]) != root_real:
            raise DriveFSError("Chặn symlink trỏ ra ngoài thư mục gốc Drive.")
        resolved_path = target_real if follow_leaf_symlink else candidate
    elif os.path.exists(candidate):
        target_real = os.path.realpath(candidate)
        if os.path.commonpath([root_real, target_real]) != root_real:
            raise DriveFSError("Đường dẫn vượt ngoài thư mục gốc Drive.")
        resolved_path = target_real
    else:
        resolved_path = os.path.abspath(candidate)

    if must_exist and not os.path.lexists(resolved_path):
        raise DriveFSError(f"Không tìm thấy tệp hoặc thư mục: {norm_rel}")
    return resolved_path, norm_rel


def classify_entry_kind(name, is_dir):
    if is_dir:
        return "folder"
    ext = os.path.splitext(name)[1].lower()
    if ext in MODEL_EXTS:
        return "model"
    if ext in IMAGE_EXTS:
        return "image"
    if ext in VIDEO_EXTS:
        return "video"
    if ext in AUDIO_EXTS:
        return "audio"
    if ext in TEXT_EXTS:
        return "text"
    if ext in ARCHIVE_EXTS:
        return "archive"
    return "other"


def _disk_stats(root_dir):
    from .storage import _safe_disk_usage

    drive_free, drive_total = _safe_disk_usage(root_dir)
    nvme_root = "/content" if os.path.exists("/content") else os.getcwd()
    nvme_free, nvme_total = _safe_disk_usage(nvme_root)
    return {
        "drive_free_bytes": drive_free,
        "drive_total_bytes": drive_total,
        "nvme_free_bytes": nvme_free,
        "nvme_total_bytes": nvme_total,
    }


def list_directory(root_dir, rel_path="", search=""):
    """Liệt kê 1 cấp bên trong rel_path (lazy-load thân thiện Drive FUSE)."""
    target_dir, norm_rel = resolve_safe_path(root_dir, rel_path, must_exist=True)
    if not os.path.isdir(target_dir):
        raise DriveFSError(f"Đường dẫn không phải thư mục: {norm_rel}")

    query = (search or "").strip().lower()
    entries = []
    with os.scandir(target_dir) as it:
        for entry in it:
            name = entry.name
            if name in (".", ".."):
                continue
            if query and query not in name.lower():
                continue
            try:
                st = entry.stat(follow_symlinks=False)
                is_dir = entry.is_dir(follow_symlinks=False)
                size_bytes = 0 if is_dir else int(st.st_size)
                modified_ts = float(st.st_mtime)
            except OSError:
                is_dir = entry.is_dir(follow_symlinks=False)
                size_bytes = 0
                modified_ts = 0.0

            child_rel = f"{norm_rel}/{name}" if norm_rel else name
            entries.append({
                "name": name,
                "rel_path": child_rel,
                "is_dir": is_dir,
                "size_bytes": size_bytes,
                "modified_ts": modified_ts,
                "kind": classify_entry_kind(name, is_dir),
                "is_protected": is_protected_rel_path(child_rel),
            })

    entries.sort(key=lambda item: (0 if item["is_dir"] else 1, item["name"].lower()))
    parent_rel = "/".join(norm_rel.split("/")[:-1]) if "/" in norm_rel else ("" if norm_rel else None)
    return {
        "path": norm_rel,
        "parent": parent_rel,
        "entries": entries,
        "disk": _disk_stats(root_dir),
    }


def make_directory(root_dir, rel_path):
    target_dir, norm_rel = resolve_safe_path(root_dir, rel_path, must_exist=False)
    if not norm_rel:
        raise DriveFSError("Không thể tạo lại thư mục gốc.")
    os.makedirs(target_dir, exist_ok=True)
    return {"created": norm_rel}


def _ensure_not_protected_target(root_dir, target, norm_rel):
    if is_protected_rel_path(norm_rel):
        raise DriveFSError(f"Thao tác bị chặn trên thư mục hệ thống được bảo vệ: {norm_rel or '/'}")
    if not os.path.islink(target):
        root_real = os.path.realpath(root_dir)
        target_real = os.path.realpath(target)
        try:
            real_rel = os.path.relpath(target_real, root_real).replace("\\", "/")
        except ValueError:
            real_rel = ""
        if real_rel == ".":
            real_rel = ""
        if is_protected_rel_path(real_rel):
            raise DriveFSError(f"Thao tác bị chặn trên thư mục hệ thống được bảo vệ: {real_rel or '/'}")


def rename_entry(root_dir, rel_path, new_name):
    target, norm_rel = resolve_safe_path(root_dir, rel_path, must_exist=True, follow_leaf_symlink=False)
    if is_protected_rel_path(norm_rel) or (
        not os.path.islink(target)
        and is_protected_rel_path(os.path.relpath(os.path.realpath(target), os.path.realpath(root_dir)).replace("\\", "/"))
    ):
        raise DriveFSError(f"Không thể đổi tên thư mục hệ thống được bảo vệ: {norm_rel}")

    trimmed = (new_name or "").strip()
    if not trimmed or trimmed in (".", "..") or "/" in trimmed or "\\" in trimmed or "\x00" in trimmed:
        raise DriveFSError("Tên mới không hợp lệ.")

    parent_rel = "/".join(norm_rel.split("/")[:-1])
    dest_rel = f"{parent_rel}/{trimmed}" if parent_rel else trimmed
    dest_path, norm_dest = resolve_safe_path(root_dir, dest_rel, must_exist=False, follow_leaf_symlink=False)
    if os.path.lexists(dest_path):
        raise DriveFSError(f"Tên đích đã tồn tại: {norm_dest}")

    os.replace(target, dest_path)
    return {"from": norm_rel, "to": norm_dest}


def move_entry(root_dir, rel_path, dest_dir_rel):
    source, norm_src = resolve_safe_path(root_dir, rel_path, must_exist=True, follow_leaf_symlink=False)
    _ensure_not_protected_target(root_dir, source, norm_src)

    dest_dir, norm_dest_dir = resolve_safe_path(root_dir, dest_dir_rel, must_exist=True)
    if not os.path.isdir(dest_dir):
        raise DriveFSError(f"Thư mục đích không hợp lệ: {norm_dest_dir}")

    name = os.path.basename(norm_src)
    norm_final = f"{norm_dest_dir}/{name}" if norm_dest_dir else name
    if norm_final == norm_src:
        return {"from": norm_src, "to": norm_final}
    if os.path.isdir(source) and not os.path.islink(source) and (
        norm_dest_dir == norm_src or norm_dest_dir.startswith(norm_src + "/")
    ):
        raise DriveFSError("Không thể di chuyển thư mục vào chính thư mục con của nó.")

    dest_path = os.path.join(dest_dir, name)
    if os.path.lexists(dest_path):
        raise DriveFSError(f"Đã tồn tại tệp/thư mục cùng tên tại đích: {norm_final}")

    shutil.move(source, dest_path)
    return {"from": norm_src, "to": norm_final}


def delete_entry(root_dir, rel_path, recursive=False):
    target, norm_rel = resolve_safe_path(root_dir, rel_path, must_exist=True, follow_leaf_symlink=False)
    _ensure_not_protected_target(root_dir, target, norm_rel)

    if os.path.isdir(target) and not os.path.islink(target):
        if not recursive:
            if any(os.scandir(target)):
                raise DriveFSError("Thư mục không rỗng; cần bật cờ recursive để xóa.")
            os.rmdir(target)
        else:
            shutil.rmtree(target)
    else:
        os.remove(target)
    return {"deleted": norm_rel}


def preview_file(root_dir, rel_path, max_bytes=131072, thumb_size=512):
    target, norm_rel = resolve_safe_path(root_dir, rel_path, must_exist=True)
    if not os.path.isfile(target):
        raise DriveFSError(f"Chỉ hỗ trợ xem trước tệp: {norm_rel}")

    size_bytes = os.path.getsize(target)
    ext = os.path.splitext(target)[1].lower()

    if ext in TEXT_EXTS:
        with open(target, "rb") as f:
            raw = f.read(max_bytes + 1)
        truncated = len(raw) > max_bytes
        if truncated:
            raw = raw[:max_bytes]
        return {
            "kind": "text",
            "rel_path": norm_rel,
            "text": raw.decode("utf-8", errors="replace"),
            "truncated": truncated,
            "size_bytes": size_bytes,
        }

    if ext in IMAGE_EXTS:
        try:
            from PIL import Image

            with Image.open(target) as img:
                orig_w, orig_h = img.size
                thumb = img.copy()
                thumb.thumbnail((thumb_size, thumb_size))
                out = io.BytesIO()
                if thumb.mode in ("RGBA", "LA", "P"):
                    thumb.save(out, format="PNG")
                    mime_type = "image/png"
                else:
                    thumb.convert("RGB").save(out, format="JPEG", quality=85)
                    mime_type = "image/jpeg"
                encoded = base64.b64encode(out.getvalue()).decode("ascii")
                return {
                    "kind": "image",
                    "rel_path": norm_rel,
                    "mime_type": mime_type,
                    "base64": encoded,
                    "width": orig_w,
                    "height": orig_h,
                    "size_bytes": size_bytes,
                }
        except Exception:
            if size_bytes <= MAX_RAW_IMAGE_FALLBACK_BYTES:
                with open(target, "rb") as f:
                    encoded = base64.b64encode(f.read()).decode("ascii")
                mime_map = {
                    ".png": "image/png",
                    ".jpg": "image/jpeg",
                    ".jpeg": "image/jpeg",
                    ".webp": "image/webp",
                    ".gif": "image/gif",
                    ".bmp": "image/bmp",
                }
                return {
                    "kind": "image",
                    "rel_path": norm_rel,
                    "mime_type": mime_map.get(ext, "application/octet-stream"),
                    "base64": encoded,
                    "width": 0,
                    "height": 0,
                    "size_bytes": size_bytes,
                }

    return {
        "kind": "binary",
        "rel_path": norm_rel,
        "size_bytes": size_bytes,
    }


def write_text_file(root_dir, rel_path, content_bytes):
    target, norm_rel = resolve_safe_path(root_dir, rel_path, must_exist=False)
    if not norm_rel or is_protected_rel_path(norm_rel):
        raise DriveFSError("Không thể ghi đè trực tiếp vào thư mục hệ thống.")
    if len(content_bytes) > MAX_WRITE_TEXT_BYTES:
        raise DriveFSError(f"Tệp văn bản vượt quá giới hạn {MAX_WRITE_TEXT_BYTES} bytes.")

    parent = os.path.dirname(target)
    os.makedirs(parent, exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(prefix=".drive_write_", dir=parent)
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(content_bytes)
        os.replace(tmp_path, target)
    except Exception:
        if os.path.exists(tmp_path):
            try:
                os.remove(tmp_path)
            except OSError:
                pass
        raise
    return {"written": norm_rel, "size_bytes": len(content_bytes)}


def stream_raw_file(root_dir, rel_path, out_stream):
    target, norm_rel = resolve_safe_path(root_dir, rel_path, must_exist=True)
    if not os.path.isfile(target):
        raise DriveFSError(f"Không tìm thấy tệp để tải về: {norm_rel}")

    with open(target, "rb") as f:
        while True:
            chunk = f.read(65536)
            if not chunk:
                break
            out_stream.write(chunk)
    out_stream.flush()


def receive_tar_stream(root_dir, dest_rel_dir, in_stream):
    """Nhận luồng tar qua stdin và giải nén an toàn (chống zip-slip & symlink escape)."""
    dest_dir, norm_dest = resolve_safe_path(root_dir, dest_rel_dir, must_exist=False)
    os.makedirs(dest_dir, exist_ok=True)
    dest_real = os.path.realpath(dest_dir)

    extracted_files = 0
    total_bytes = 0

    with tarfile.open(fileobj=in_stream, mode="r|*") as tf:
        for member in tf:
            raw_name = (member.name or "").replace("\\", "/")
            if not raw_name or raw_name == ".":
                continue
            if raw_name.startswith("/"):
                raise DriveFSError(f"Chặn đường dẫn tuyệt đối trong tar: {member.name}")

            parts = [p for p in raw_name.split("/") if p and p != "."]
            if not parts:
                continue
            if any(p == ".." for p in parts):
                raise DriveFSError(f"Chặn zip-slip path traversal trong tar: {member.name}")
            if member.issym() or member.islnk() or member.ischr() or member.isblk() or member.isfifo():
                raise DriveFSError(f"Chặn liên kết/thiết bị không an toàn trong tar: {member.name}")

            cur = dest_real
            for part in parts:
                cur = os.path.join(cur, part)
                if os.path.islink(cur):
                    raise DriveFSError(f"Chặn ghi xuyên qua symlink trong thư mục đích: {member.name}")
                if os.path.lexists(cur):
                    cur_real = os.path.realpath(cur)
                    if os.path.commonpath([dest_real, cur_real]) != dest_real:
                        raise DriveFSError(f"Chặn ghi ra ngoài thư mục đích: {member.name}")

            target_path = os.path.abspath(os.path.join(dest_real, *parts))
            if os.path.commonpath([dest_real, target_path]) != dest_real:
                raise DriveFSError(f"Chặn ghi ra ngoài thư mục đích: {member.name}")

            if member.isdir():
                os.makedirs(target_path, exist_ok=True)
                continue

            if member.isreg():
                os.makedirs(os.path.dirname(target_path), exist_ok=True)
                src_f = tf.extractfile(member)
                if src_f is None:
                    continue
                with src_f, open(target_path, "wb") as dst_f:
                    shutil.copyfileobj(src_f, dst_f, length=65536)
                extracted_files += 1
                total_bytes += int(member.size or 0)

    return {
        "dest": norm_dest,
        "extracted_files": extracted_files,
        "total_bytes": total_bytes,
    }


def run_drive_fs_cli(parsed):
    """Điểm vào CLI cho `comfycolab drive-fs`."""
    try:
        action = parsed.fs_action
        root = parsed.drive_path
        if action == "list":
            payload = list_directory(root, rel_path=parsed.path, search=parsed.search)
        elif action == "mkdir":
            payload = make_directory(root, rel_path=parsed.path)
        elif action == "rename":
            payload = rename_entry(root, rel_path=parsed.path, new_name=parsed.new_name)
        elif action == "move":
            payload = move_entry(root, rel_path=parsed.path, dest_dir_rel=parsed.dest_dir)
        elif action == "delete":
            payload = delete_entry(root, rel_path=parsed.path, recursive=parsed.recursive)
        elif action == "preview":
            payload = preview_file(
                root,
                rel_path=parsed.path,
                max_bytes=parsed.max_bytes,
                thumb_size=parsed.thumb_size,
            )
        elif action == "write-text":
            data = sys.stdin.buffer.read(MAX_WRITE_TEXT_BYTES + 1)
            payload = write_text_file(root, rel_path=parsed.path, content_bytes=data)
        elif action == "read-raw":
            stream_raw_file(root, rel_path=parsed.path, out_stream=sys.stdout.buffer)
            return 0
        elif action == "receive-tar":
            payload = receive_tar_stream(root, dest_rel_dir=parsed.dest, in_stream=sys.stdin.buffer)
        else:
            raise DriveFSError(f"Lệnh không hỗ trợ: {action}")

        print(json.dumps(payload, ensure_ascii=False))
        return 0
    except Exception as exc:
        print(json.dumps({"error": str(exc)}, ensure_ascii=False), file=sys.stderr)
        return 1
