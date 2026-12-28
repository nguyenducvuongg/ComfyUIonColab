"""
Động cơ tải mô hình AI tốc độ cao (ComfyUI Model Downloader):
- Đa luồng siêu tốc với aria2c, hỗ trợ trực tiếp Google Drive với --file-allocation=none
- Tự động nhận diện Civitai API Key và HuggingFace Token
- Tự động resume (tải tiếp) khi bị ngắt kết nối
- Giao diện trực quan cho Tải Đơn Lẻ (Single) và Tải Hàng Loạt (Batch)
"""

import os
import sys
import re
import json
import time
import shutil
import subprocess
import posixpath
import tempfile
from urllib.parse import urlparse, parse_qs, urlunparse, urlencode, unquote
from urllib.request import Request, urlopen
from .config import (
    DEFAULT_DRIVE_DATA_DIR,
    FOLDER_ALIAS_MAP,
    load_model_subfolders
)
from .environment import get_colab_secret

def _is_host_in_domain(url, domain):
    """Khớp hostname chính xác (hoặc subdomain) thay vì tìm chuỗi con trên toàn URL."""
    host = (urlparse(url).hostname or "").strip().lower()
    target = domain.strip().lower()
    return bool(host) and (host == target or host.endswith("." + target))


def _sanitize_remote_filename(raw_name):
    cleaned = str(raw_name or "").strip()
    if not cleaned or "\x00" in cleaned or "\n" in cleaned or "\r" in cleaned:
        return ""
    base = posixpath.basename(cleaned.replace("\\", "/")).strip()
    if not base or base in (".", ".."):
        return ""
    return base


def _is_safe_custom_filename(name):
    if not name:
        return True
    if "\x00" in name or "\n" in name or "\r" in name or "/" in name or "\\" in name:
        return False
    return name not in (".", "..")


def _resolve_safe_model_dir(base_dir, raw_folder, normalized_folder):
    raw_str = str(raw_folder or "").strip()
    if "\x00" in raw_str or "\n" in raw_str or "\r" in raw_str:
        return None
    if raw_str.startswith(("/", "\\")):
        return None
    raw_parts = [p for p in raw_str.strip("[]").replace("\\", "/").split("/") if p]
    if any(p == ".." for p in raw_parts):
        return None
    norm = str(normalized_folder or "").replace("\\", "/").strip("/")
    if not norm or any(p == ".." for p in norm.split("/")):
        return None

    models_root = os.path.realpath(os.path.join(base_dir, "models"))
    target_real = os.path.realpath(os.path.join(models_root, *norm.split("/")))
    if os.path.commonpath([models_root, target_real]) != models_root or target_real == models_root:
        return None
    return target_real


def redact_url_tokens(url):
    """Che giấu token/api key nhạy cảm trong query string trước khi in log."""
    try:
        parsed = urlparse(url)
        if not parsed.query:
            return url
        params = parse_qs(parsed.query, keep_blank_values=True)
        sensitive_keys = {"token", "api_key", "apikey", "key", "access_token", "auth"}
        changed = False
        for k in list(params.keys()):
            if k.lower() in sensitive_keys:
                params[k] = ["***"]
                changed = True
        if not changed:
            return url
        return urlunparse(parsed._replace(query=urlencode(params, doseq=True)))
    except Exception:
        return url

def normalize_folder_name(folder_name):
    """Chuẩn hóa tên thư mục lưu trữ mô hình."""
    folder = folder_name.strip().lower()
    folder = folder.strip('[]/\\')
    if folder.startswith("models/"):
        folder = folder[7:]
    return FOLDER_ALIAS_MAP.get(folder, folder)

def scan_model_folders(base_dir=DEFAULT_DRIVE_DATA_DIR):
    """Quét và tạo danh sách thư mục models có sẵn trên Drive."""
    models_dir = os.path.join(base_dir, "models")
    os.makedirs(models_dir, exist_ok=True)

    default_subfolders = [
        "checkpoints", "loras", "vae", "clip", "clip_vision", "controlnet",
        "diffusion_models", "unet", "upscale_models", "ipadapter", "embeddings",
        "style_models", "animatediff_models", "audio_encoders", "model_patches",
        "text_encoders", "detection", "latent_upscale_models", "videodepthanything",
        "frame_interpolation", "background_removal", "SEEDVR2", "flux", "wan"
    ]
    for df in default_subfolders:
        os.makedirs(os.path.join(models_dir, df), exist_ok=True)

    actual_folders = []
    try:
        for item in os.listdir(models_dir):
            item_path = os.path.join(models_dir, item)
            if os.path.isdir(item_path) and not item.startswith((".", "_")):
                actual_folders.append(item)
    except Exception:
        actual_folders = default_subfolders

    actual_folders.sort()
    return actual_folders

def load_or_save_tokens(base_dir=DEFAULT_DRIVE_DATA_DIR, civitai_key="", hf_token=""):
    """Lưu trữ và nạp API tokens (Civitai, HuggingFace) tự động."""
    token_file = os.path.join(base_dir, "config", "tokens.json")
    os.makedirs(os.path.dirname(token_file), exist_ok=True)
    saved_tokens = {}
    if os.path.exists(token_file):
        try:
            with open(token_file, "r", encoding="utf-8") as f:
                saved_tokens = json.load(f)
        except Exception:
            pass

    env_civitai = os.environ.get("CIVITAI_API_KEY", "").strip()
    env_hf = os.environ.get("HF_TOKEN", "").strip()

    if civitai_key.strip():
        saved_tokens["civitai"] = civitai_key.strip()
    if hf_token.strip():
        saved_tokens["hf"] = hf_token.strip()

    if civitai_key.strip() or hf_token.strip():
        try:
            token_dir = os.path.dirname(token_file)
            os.makedirs(token_dir, exist_ok=True)
            fd, tmp_path = tempfile.mkstemp(prefix=".tokens_", dir=token_dir)
            try:
                with os.fdopen(fd, "w", encoding="utf-8") as f:
                    json.dump(saved_tokens, f)
                os.replace(tmp_path, token_file)
            except Exception:
                if os.path.exists(tmp_path):
                    os.remove(tmp_path)
                raise
        except Exception:
            pass

    active_civitai = (
        civitai_key.strip()
        or env_civitai
        or saved_tokens.get("civitai", "")
        or get_colab_secret("CIVITAI_API_KEY", "")
    )
    active_hf = (
        hf_token.strip()
        or env_hf
        or saved_tokens.get("hf", "")
        or get_colab_secret("HF_TOKEN", "")
    )
    return active_civitai, active_hf

def _resolve_remote_filename(url, hf_token=""):
    """Thử lấy tên file từ header Content-Disposition hoặc redirect URL khi chưa biết tên file."""
    headers = {"User-Agent": "Mozilla/5.0"}
    if hf_token and _is_host_in_domain(url, "huggingface.co"):
        headers["Authorization"] = f"Bearer {hf_token}"
    try:
        req = Request(url, method="HEAD", headers=headers)
        with urlopen(req, timeout=5) as resp:
            cd = resp.headers.get("Content-Disposition", "")
            match = re.search(r'filename\*?=(?:UTF-8\'\')?"?([^";\r\n]+)"?', cd, re.IGNORECASE)
            if match:
                sanitized = _sanitize_remote_filename(unquote(match.group(1).strip()))
                if sanitized:
                    return sanitized
            final_path = urlparse(resp.geturl().split("?")[0]).path
            base = posixpath.basename(final_path)
            if "." in base:
                sanitized = _sanitize_remote_filename(unquote(base))
                if sanitized:
                    return sanitized
    except Exception:
        pass
    return ""

def download_model_file(
    url,
    folder_type,
    custom_name="",
    base_dir=DEFAULT_DRIVE_DATA_DIR,
    civitai_key="",
    hf_token="",
    skip_existing=True
):
    """
    Tải trực tiếp mô hình AI vào thư mục tương ứng trên Google Drive bằng aria2c.
    """
    url = url.strip()
    if not url:
        return False

    custom_name = custom_name.strip()
    if not _is_safe_custom_filename(custom_name):
        print(f"❌ Tên tệp không hợp lệ (chặn path traversal): {custom_name}")
        return False

    raw_folder = folder_type
    folder_type = normalize_folder_name(folder_type)
    target_dir = _resolve_safe_model_dir(base_dir, raw_folder, folder_type)
    if target_dir is None:
        print(f"❌ Thư mục model không hợp lệ (chặn path traversal): {raw_folder}")
        return False
    os.makedirs(target_dir, exist_ok=True)

    # Chuyển đổi link blob của HuggingFace sang link direct download (resolve)
    if _is_host_in_domain(url, "huggingface.co") and "/blob/main/" in url:
        url = url.replace("/blob/main/", "/resolve/main/")

    # Tự động gán Civitai API Key chỉ khi URL trỏ tới đúng host civitai.com
    if _is_host_in_domain(url, "civitai.com") and urlparse(url).path.startswith("/api/download/models") and civitai_key:
        parsed_url = urlparse(url)
        query_params = parse_qs(parsed_url.query)
        query_params['token'] = [civitai_key]
        url = urlunparse(parsed_url._replace(query=urlencode(query_params, doseq=True)))

    # Tự động trích xuất tên file nếu người dùng không nhập
    if not custom_name:
        parsed_path = urlparse(url.split('?')[0]).path
        basename = posixpath.basename(parsed_path)
        valid_exts = ["safetensors", "ckpt", "pt", "pth", "bin", "onnx", "yaml", "json", "gguf"]
        if "." in basename and basename.split(".")[-1].lower() in valid_exts:
            custom_name = _sanitize_remote_filename(unquote(basename))
        elif _is_host_in_domain(url, "civitai.com") or _is_host_in_domain(url, "huggingface.co"):
            resolved_name = _resolve_remote_filename(url, hf_token=hf_token)
            if resolved_name:
                custom_name = resolved_name

    # Kiểm tra bỏ qua nếu file đã tồn tại hoàn chỉnh
    if skip_existing and custom_name:
        expected_path = os.path.join(target_dir, custom_name)
        aria2_control_file = expected_path + ".aria2"
        if os.path.exists(expected_path) and os.path.getsize(expected_path) > 0 and not os.path.exists(aria2_control_file):
            print(f"\n⏩ [BỎ QUA] File '{custom_name}' đã tồn tại trong [models/{folder_type}] trên Google Drive. Không tải lại!")
            return True

    # Cấu hình lệnh aria2c tối ưu cho Google Drive
    if _is_host_in_domain(url, "huggingface.co"):
        aria2_cmd = [
            "aria2c", "--console-log-level=error", "--summary-interval=1",
            "--file-allocation=none", "-c", "-x", "4", "-s", "4", "-k", "10M",
            "-d", target_dir
        ]
        if hf_token:
            aria2_cmd.append(f"--header=Authorization: Bearer {hf_token}")
    else:
        aria2_cmd = [
            "aria2c", "--console-log-level=error", "--summary-interval=1",
            "--file-allocation=none", "-c", "-x", "16", "-s", "16", "-k", "10M",
            "-d", target_dir
        ]

    aria2_cmd.extend(["--user-agent=Mozilla/5.0", "--content-disposition"])

    if custom_name:
        aria2_cmd.extend(["-o", custom_name])

    aria2_cmd.append(url)

    print(f"\n🚀 Đang tải trực tiếp vào Google Drive [models/{folder_type}]: {redact_url_tokens(url)}")
    if custom_name:
        print(f"📄 Tên file sẽ lưu: {custom_name}")

    try:
        free_gb = shutil.disk_usage(target_dir).free / (1024 ** 3)
        if free_gb < 5.0:
            print(f"⚠️ Cảnh báo: Dung lượng trống tại '{target_dir}' chỉ còn {free_gb:.1f} GB!")
    except Exception:
        pass

    max_retries = 8
    retry_count = 0
    success = False

    while retry_count <= max_retries:
        if retry_count > 0:
            print(f"\n⚠️ Kết nối gián đoạn. Đang tự động TẢI TIẾP (Thử lại {retry_count}/{max_retries})...")
            time.sleep(2)

        process = subprocess.Popen(aria2_cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        for line in iter(process.stdout.readline, ''):
            safe_line = redact_url_tokens(line)
            if safe_line.startswith('[#') and 'ETA:' in safe_line:
                print('\r' + safe_line.strip(), end='', flush=True)
            elif safe_line.strip():
                print('\n' + safe_line.strip())
        process.wait()
        print('')

        if process.returncode == 0:
            success = True
            break
        else:
            retry_count += 1

    if success:
        print(f"🎉 Tải xuống thành công! Tệp đã lưu an toàn tại: {target_dir}")
        return True
    else:
        print(f"❌ Tải thất bại sau {max_retries} lần thử (Mã lỗi: {process.returncode})")
        print("💡 File tải dở dang vẫn được lưu trên Google Drive. Bạn chỉ cần chạy lại lệnh tải để resume tiếp!")
        return False

def process_batch_text(text_content, base_dir, civitai_key, hf_token, skip_existing):
    """Phân tích danh sách link hàng loạt và tiến hành tải tuần tự."""
    lines = text_content.strip().split('\n')
    current_folder = "checkpoints"
    tasks = []

    for line in lines:
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        if line.startswith('[') and line.endswith(']'):
            raw_folder = line[1:-1].strip()
            current_folder = normalize_folder_name(raw_folder)
            continue

        parts = line.split('|')
        link = parts[0].strip()
        name = parts[1].strip() if len(parts) > 1 else ""
        if link and (link.startswith("http://") or link.startswith("https://")):
            tasks.append((link, current_folder, name))

    total = len(tasks)
    if total > 0:
        print("\n--- BẮT ĐẦU TIẾN TRÌNH TẢI HÀNG LOẠT ---")
        print(f"📦 Tìm thấy {total} tệp hợp lệ trong danh sách.")
        all_ok = True
        for i, (link, folder, name) in enumerate(tasks, 1):
            print(f"\n⏳ [{i}/{total}] -> Thư mục: [models/{folder}]")
            ok = download_model_file(
                link, folder, name,
                base_dir=base_dir,
                civitai_key=civitai_key,
                hf_token=hf_token,
                skip_existing=skip_existing
            )
            if not ok:
                all_ok = False
        return all_ok
    else:
        print("\n⚠️ Không tìm thấy liên kết tải hợp lệ trong danh sách!")
        return False
