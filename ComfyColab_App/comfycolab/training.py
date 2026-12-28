"""
Quản lý môi trường, cài đặt cô lập và khởi chạy LoRA Training Studio
hỗ trợ 2 engine: Ostris AI-Toolkit và Kohya_ss GUI.
"""

import base64
import hashlib
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
from urllib.parse import quote

from .config import (
    DEFAULT_DRIVE_DATA_DIR,
    DEFAULT_SERVER_PID_FILE,
    DEFAULT_TAILSCALE_HOSTNAME,
    DEFAULT_TRAINING_LOG_FILE,
    DEFAULT_TRAINING_PID_FILE,
    DEFAULT_TRAINING_SYNC_PID_FILE,
)
from .environment import get_pytorch_cuda_index_url, install_system_dependencies, mount_google_drive
from .storage import _ensure_symlink
from .telemetry_agent import (
    DEFAULT_TELEMETRY_PORT,
    DEFAULT_TRAINING_STATUS_FILE,
    start_telemetry_agent_detached,
)

DEFAULT_TRAINING_VENV_ROOT = "/content/venvs"
DEFAULT_AI_TOOLKIT_DIR = "/content/ai-toolkit"
DEFAULT_KOHYA_SS_DIR = "/content/kohya_ss"
DEFAULT_TRAINING_LOCAL_OUTPUT = "/tmp/comfycolab_training/output"
DEFAULT_SESSION_META_FILE = "/tmp/comfycolab_session.json"

AI_TOOLKIT_REPO_URL = "https://github.com/ostris/ai-toolkit.git"
KOHYA_SS_REPO_URL = "https://github.com/bmaltais/kohya_ss.git"

_TRAINING_SYNC_LOCK = threading.Lock()


def write_session_metadata(
    mode="comfyui",
    engine=None,
    web_port=8188,
    telemetry_port=DEFAULT_TELEMETRY_PORT,
    drive_path=DEFAULT_DRIVE_DATA_DIR,
    meta_file=DEFAULT_SESSION_META_FILE,
    training_config=None,
    state=None,
):
    """Lưu metadata phiên hiện tại vào `/tmp/comfycolab_session.json` phục vụ Re-attach."""
    payload = {
        "mode": mode,
        "engine": engine,
        "web_port": int(web_port),
        "telemetry_port": int(telemetry_port),
        "drive_path": drive_path,
        "updated_at": time.time(),
    }
    if state:
        payload["state"] = state
    if training_config:
        payload["training_config"] = dict(training_config)
    parent = os.path.dirname(os.path.abspath(meta_file))
    if parent:
        os.makedirs(parent, exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(prefix=".session_meta_", dir=parent or "/tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(payload, f, ensure_ascii=False)
        os.replace(tmp_path, meta_file)
    except Exception:
        if os.path.exists(tmp_path):
            try:
                os.remove(tmp_path)
            except OSError:
                pass
        raise
    return payload


def read_session_metadata(meta_file=DEFAULT_SESSION_META_FILE):
    """Đọc metadata phiên hiện tại (trả về `{}` nếu chưa có hoặc không hợp lệ)."""
    if not meta_file or not os.path.isfile(meta_file):
        return {}
    try:
        with open(meta_file, "r", encoding="utf-8") as f:
            data = json.load(f)
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


def format_session_meta_marker(payload):
    """Tạo marker `[COMFYCOLAB_SESSION_META:...]` mang cả cấu hình train để Re-attach khôi phục đầy đủ."""
    if not isinstance(payload, dict):
        payload = {}
    parts = [f"mode={payload.get('mode') or 'comfyui'}"]
    engine = payload.get("engine")
    if engine:
        parts.append(f"engine={engine}")
    tc = payload.get("training_config")
    if isinstance(tc, dict):
        if tc.get("model_family"):
            parts.append(f"model_family={tc['model_family']}")
        if tc.get("objective"):
            parts.append(f"objective={tc['objective']}")
        if tc.get("dataset_rel_path"):
            parts.append("dataset=" + quote(str(tc["dataset_rel_path"]), safe=""))
        if "trigger_word" in tc:
            parts.append("trigger=" + quote(str(tc.get("trigger_word") or ""), safe=""))
        if "auto_stop_on_complete" in tc:
            parts.append("autostop=" + ("1" if tc["auto_stop_on_complete"] else "0"))
        if "post_complete_grace_minutes" in tc:
            parts.append("grace=" + str(int(tc["post_complete_grace_minutes"])))
        if "persist_hf_cache" in tc:
            parts.append("persist_hf=" + ("1" if tc["persist_hf_cache"] else "0"))
    return "[COMFYCOLAB_SESSION_META:" + ";".join(parts) + "]"


def update_training_status(
    state="idle",
    engine="ai_toolkit",
    active_job=None,
    step=0,
    total_steps=0,
    last_exported_lora=None,
    status_file=DEFAULT_TRAINING_STATUS_FILE,
):
    """Ghi trạng thái training nguyên tử vào `/tmp/comfycolab_training_status.json`."""
    payload = {
        "state": state,
        "engine": engine,
        "active_job": active_job,
        "step": int(step),
        "total_steps": int(total_steps),
        "last_exported_lora": last_exported_lora,
        "updated_at": time.time(),
    }
    parent = os.path.dirname(os.path.abspath(status_file))
    if parent:
        os.makedirs(parent, exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(prefix=".train_status_", dir=parent or "/tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(payload, f, ensure_ascii=False)
        os.replace(tmp_path, status_file)
    except Exception:
        if os.path.exists(tmp_path):
            try:
                os.remove(tmp_path)
            except OSError:
                pass
        raise
    return payload


MODEL_PRESET_REGISTRY = {
    "krea2": {
        "repo": "krea/Krea-2-Raw",
        "arch": "krea2",
        "modality": "image",
        "resolutions": [512, 768, 1024],
    },
    "flux2": {
        "repo": "black-forest-labs/FLUX.2-dev",
        "arch": "flux2",
        "modality": "image",
        "resolutions": [512, 768, 1024],
    },
    "flux": {
        "repo": "black-forest-labs/FLUX.1-dev",
        "arch": "flux",
        "modality": "image",
        "resolutions": [512, 768, 1024],
    },
    "zimage": {
        "repo": "Tongyi-MAI/Z-Image",
        "arch": "zimage",
        "modality": "image",
        "resolutions": [512, 768, 1024],
    },
    "qwen_image": {
        "repo": "Qwen/Qwen-Image",
        "arch": "qwen_image",
        "modality": "image",
        "resolutions": [512, 768, 1024],
    },
    "sdxl": {
        "repo": "stabilityai/stable-diffusion-xl-base-1.0",
        "arch": "sdxl",
        "modality": "image",
        "resolutions": [768, 1024],
    },
    "pony_illustrious": {
        "repo": "AstraliteHeart/pony-diffusion-v6-xl",
        "arch": "sdxl",
        "modality": "image",
        "resolutions": [768, 1024],
    },
    "sd15": {
        "repo": "runwayml/stable-diffusion-v1-5",
        "arch": "sd15",
        "modality": "image",
        "resolutions": [512, 640],
    },
    "minimax_h3": {
        "repo": "MiniMaxAI/MiniMax-H3",
        "arch": "minimax_h3",
        "modality": "video",
        "resolutions": [512, 768],
        "num_frames": 39,
        "fps": 24,
    },
    "ltx2": {
        "repo": "Lightricks/LTX-2",
        "arch": "ltx2",
        "modality": "video",
        "resolutions": [512, 768],
        "num_frames": 49,
        "fps": 24,
    },
    "wan_video": {
        "repo": "Wan-AI/Wan2.1-T2V-14B-Diffusers",
        "arch": "wan21",
        "modality": "video",
        "resolutions": [512, 768],
        "num_frames": 49,
        "fps": 24,
    },
    "sd35_ltx": {
        "repo": "stabilityai/stable-diffusion-3.5-large",
        "arch": "sd35",
        "modality": "video",
        "resolutions": [512, 768, 1024],
        "num_frames": 25,
        "fps": 24,
    },
    "ace_step_15": {
        "repo": "ACE-Step/Ace-Step1.5",
        "arch": "acestep15",
        "modality": "audio_music",
        "sample_rate": 48000,
    },
    "ace_step_15_xl": {
        "repo": "ACE-Step/acestep-v15-xl-base",
        "arch": "acestep15_xl",
        "modality": "audio_music",
        "sample_rate": 48000,
    },
    "music_song_custom": {
        "repo": "ACE-Step/Ace-Step1.5",
        "arch": "acestep15",
        "modality": "audio_music",
        "sample_rate": 48000,
    },
}

OBJECTIVE_PRESET_TUNING = {
    "face_portrait": {
        "rank": 16,
        "alpha": 16,
        "lr": 1e-4,
        "steps": 1000,
        "caption_dropout": 0.0,
        "flip_aug": False,
        "noise_offset": 0.0,
        "min_snr_gamma": 5.0,
        "debiased_loss": False,
        "keep_tokens": 1,
        "timestep_type": "sigmoid",
        "resolution_override": [768, 1024],
    },
    "character_consistency": {
        "rank": 16,
        "alpha": 16,
        "lr": 1e-4,
        "steps": 1400,
        "caption_dropout": 0.03,
        "flip_aug": False,
        "noise_offset": 0.0,
        "min_snr_gamma": 5.0,
        "debiased_loss": False,
        "keep_tokens": 1,
        "timestep_type": "sigmoid",
    },
    "art_style": {
        "rank": 32,
        "alpha": 16,
        "lr": 8e-5,
        "steps": 1800,
        "caption_dropout": 0.05,
        "flip_aug": True,
        "noise_offset": 0.02,
        "min_snr_gamma": 5.0,
        "debiased_loss": False,
        "keep_tokens": 1,
        "timestep_type": "sigmoid",
        "resolution_override": [1024],
    },
    "body_anatomy": {
        "rank": 24,
        "alpha": 16,
        "lr": 8e-5,
        "steps": 1600,
        "caption_dropout": 0.03,
        "flip_aug": False,
        "noise_offset": 0.02,
        "min_snr_gamma": 5.0,
        "debiased_loss": False,
        "keep_tokens": 1,
        "timestep_type": "sigmoid",
        "resolution_override": [768, 1024],
    },
    "realistic_skin_detail": {
        "rank": 32,
        "alpha": 32,
        "lr": 5e-5,
        "steps": 1800,
        "caption_dropout": 0.0,
        "flip_aug": False,
        "noise_offset": 0.03,
        "min_snr_gamma": 5.0,
        "debiased_loss": True,
        "keep_tokens": 1,
        "timestep_type": "weighted",
        "resolution_override": [1024, 1280],
    },
    "product_object": {
        "rank": 16,
        "alpha": 16,
        "lr": 1e-4,
        "steps": 1200,
        "caption_dropout": 0.0,
        "flip_aug": False,
        "noise_offset": 0.0,
        "min_snr_gamma": 5.0,
        "debiased_loss": False,
        "keep_tokens": 1,
        "timestep_type": "sigmoid",
    },
    "video_motion": {
        "rank": 16,
        "alpha": 16,
        "lr": 1e-4,
        "steps": 1200,
        "caption_dropout": 0.02,
        "flip_aug": False,
        "noise_offset": 0.0,
        "min_snr_gamma": 5.0,
        "debiased_loss": False,
        "keep_tokens": 1,
        "timestep_type": "shift",
    },
    "music_vocal_style": {
        "rank": 16,
        "alpha": 16,
        "lr": 1e-4,
        "steps": 1200,
        "caption_dropout": 0.0,
        "flip_aug": False,
        "noise_offset": 0.0,
        "min_snr_gamma": 5.0,
        "debiased_loss": False,
        "keep_tokens": 1,
        "timestep_type": "sigmoid",
    },
    "music_genre_instrument": {
        "rank": 32,
        "alpha": 16,
        "lr": 8e-5,
        "steps": 1500,
        "caption_dropout": 0.05,
        "flip_aug": False,
        "noise_offset": 0.0,
        "min_snr_gamma": 5.0,
        "debiased_loss": False,
        "keep_tokens": 1,
        "timestep_type": "sigmoid",
    },
}


def normalize_model_family(model_family):
    m_key = str(model_family or "flux").strip().lower()
    return m_key if m_key in MODEL_PRESET_REGISTRY else "flux"


def normalize_objective(objective):
    o_key = str(objective or "character_consistency").strip().lower()
    return o_key if o_key in OBJECTIVE_PRESET_TUNING else "character_consistency"


def generate_training_preset(
    drive_data_dir=DEFAULT_DRIVE_DATA_DIR,
    engine="ai_toolkit",
    model_family="flux",
    objective="character_consistency",
    dataset_rel_path="training/datasets",
    trigger_word="",
):
    """Tạo tệp preset cấu hình theo dòng model & mục tiêu train thực tế (krea2, minimax_h3, ace_step_15...)."""
    m_key = normalize_model_family(model_family)
    o_key = normalize_objective(objective)
    norm_engine = str(engine or "ai_toolkit").strip().lower()

    model_spec = MODEL_PRESET_REGISTRY[m_key]
    tuning = OBJECTIVE_PRESET_TUNING[o_key]

    candidate_rel = dataset_rel_path if str(dataset_rel_path or "").strip() else "training/datasets"
    rel_ds, dataset_abs = _dataset_abs_path(drive_data_dir, candidate_rel)
    if not rel_ds or not dataset_abs:
        raise ValueError("Đường dẫn dataset không hợp lệ hoặc vượt ra ngoài thư mục Drive.")
    os.makedirs(dataset_abs, exist_ok=True)
    trig = str(trigger_word or "").strip()

    if norm_engine == "kohya_ss":
        cfg_dir = os.path.join(drive_data_dir, "training", "configs", "kohya_ss")
        os.makedirs(cfg_dir, exist_ok=True)
        out_path = os.path.join(cfg_dir, f"active_preset_{m_key}_{o_key}.json")
        res_list = tuning.get("resolution_override") or model_spec.get("resolutions") or [768, 1024]
        max_res = max(res_list)
        payload = {
            "pretrained_model_name_or_path": model_spec["repo"],
            "model_family": m_key,
            "objective": o_key,
            "trigger_word": trig,
            "train_data_dir": dataset_abs,
            "output_dir": f"{DEFAULT_TRAINING_LOCAL_OUTPUT}/kohya_ss",
            "output_name": f"{m_key}_{o_key}_lora",
            "network_module": "networks.lora",
            "network_dim": int(tuning["rank"]),
            "network_alpha": int(tuning["alpha"]),
            "learning_rate": float(tuning["lr"]),
            "mixed_precision": "bf16",
            "save_precision": "fp16",
            "max_train_steps": int(tuning["steps"]),
            "resolution": f"{max_res},{max_res}",
            "enable_bucket": True,
            "flip_aug": bool(tuning["flip_aug"]),
            "caption_dropout_rate": float(tuning["caption_dropout"]),
            "keep_tokens": int(tuning["keep_tokens"]),
            "noise_offset": float(tuning["noise_offset"]),
            "min_snr_gamma": float(tuning["min_snr_gamma"]),
            "debiased_estimation_loss": bool(tuning["debiased_loss"]),
            "sdpa": True,
        }
        with open(out_path, "w", encoding="utf-8") as f:
            json.dump(payload, f, indent=2, ensure_ascii=False)
        return out_path

    cfg_dir = os.path.join(drive_data_dir, "training", "configs", "ai_toolkit")
    os.makedirs(cfg_dir, exist_ok=True)
    out_path = os.path.join(cfg_dir, f"active_preset_{m_key}_{o_key}.yaml")
    run_name = f"{m_key}_{o_key}_lora"

    lines = [
        "job: extension",
        "config:",
        f"  name: {run_name}",
        "  process:",
        "    - type: sd_trainer",
        f"      training_folder: {DEFAULT_TRAINING_LOCAL_OUTPUT}/ai_toolkit",
        "      network:",
        "        type: lora",
        f"        linear: {int(tuning['rank'])}",
        f"        linear_alpha: {int(tuning['alpha'])}",
        "      save:",
        "        dtype: float16",
        "        save_every: 250",
        "      datasets:",
        f"        - folder_path: {dataset_abs}",
        "          caption_ext: txt",
        f"          caption_dropout_rate: {tuning['caption_dropout']}",
    ]

    if trig:
        lines.append(f"          default_caption: {json.dumps(trig, ensure_ascii=False)}")

    if model_spec["modality"] == "audio_music":
        lines.extend([
            "          modality: audio_music",
            f"          sample_rate: {int(model_spec.get('sample_rate', 48000))}",
            "          lyrics_exts: ['.txt', '.lrc']",
        ])
    elif model_spec["modality"] == "video":
        res_list = model_spec.get("resolutions") or [512, 768]
        lines.extend([
            f"          resolution: {res_list}",
            f"          num_frames: {int(model_spec.get('num_frames', 39))}",
            f"          fps: {int(model_spec.get('fps', 24))}",
        ])
    else:
        res_list = tuning.get("resolution_override") or model_spec.get("resolutions") or [512, 768, 1024]
        lines.append(f"          resolution: {res_list}")
        if not tuning["flip_aug"]:
            lines.append("          flip_x: false")

    lines.extend([
        "      train:",
        "        batch_size: 1",
        f"        steps: {int(tuning['steps'])}",
        f"        lr: {tuning['lr']}",
        "        dtype: bf16",
        f"        timestep_type: {tuning['timestep_type']}",
        f"        noise_offset: {tuning['noise_offset']}",
        "      model:",
        f"        name_or_path: {model_spec['repo']}",
        f"        arch: {model_spec['arch']}",
        "        quantize: true",
    ])
    if model_spec["arch"] == "flux":
        lines.append("        is_flux: true")

    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    return out_path


_IMAGE_EXTENSIONS = (".jpg", ".jpeg", ".png", ".webp", ".bmp")


def _count_dataset_files(dir_path):
    """Đếm ảnh và caption (.txt cùng tên) trong một thư mục dataset."""
    if not dir_path or not os.path.isdir(dir_path):
        return {"image_count": 0, "caption_count": 0}
    images = 0
    captions = 0
    for name in sorted(os.listdir(dir_path)):
        stem, ext = os.path.splitext(name)
        if ext.lower() not in _IMAGE_EXTENSIONS:
            continue
        images += 1
        if os.path.isfile(os.path.join(dir_path, stem + ".txt")):
            captions += 1
    return {"image_count": images, "caption_count": captions}


def _ensure_dir(path):
    """Tạo thư mục nếu thiếu; trả về True khi vừa tạo thật sự."""
    if os.path.isdir(path):
        return False
    os.makedirs(path, exist_ok=True)
    return True


def prepare_training_directories(drive_data_dir=DEFAULT_DRIVE_DATA_DIR, dataset_rel_path="training/datasets"):
    """Tạo cấu trúc thư mục training hợp nhất trên `MyDrive/ComfyUI_Data/` và sinh preset mẫu."""
    subdirs = [
        dataset_rel_path,
        "training/configs/ai_toolkit",
        "training/configs/kohya_ss",
        "training/runs/ai_toolkit",
        "training/runs/kohya_ss",
        "training/hf_cache",
        "models/loras",
    ]
    dirs = []
    for sub in subdirs:
        dirs.append({"path": sub, "created": _ensure_dir(os.path.join(drive_data_dir, sub))})

    datasets_path = os.path.join(drive_data_dir, dataset_rel_path)
    ai_cfg_dir = os.path.join(drive_data_dir, "training", "configs", "ai_toolkit")
    kohya_cfg_dir = os.path.join(drive_data_dir, "training", "configs", "kohya_ss")

    templates = {
        os.path.join(ai_cfg_dir, "flux_lora_starter.yaml"): (
            "job: extension\n"
            "config:\n"
            "  name: my_flux_lora_v1\n"
            "  process:\n"
            "    - type: sd_trainer\n"
            f"      training_folder: {DEFAULT_TRAINING_LOCAL_OUTPUT}/ai_toolkit\n"
            "      datasets:\n"
            f"        - folder_path: {datasets_path}\n"
            "          caption_ext: txt\n"
            "          resolution: [512, 768, 1024]\n"
            "      train:\n"
            "        steps: 1000\n"
            "        lr: 1e-4\n"
            "        dtype: bf16\n"
            "      model:\n"
            "        name_or_path: black-forest-labs/FLUX.1-dev\n"
            "        is_flux: true\n"
            "        quantize: true\n"
        ),
        os.path.join(ai_cfg_dir, "wan_lora_starter.yaml"): (
            "job: extension\n"
            "config:\n"
            "  name: my_wan_lora_v1\n"
            "  process:\n"
            "    - type: sd_trainer\n"
            f"      training_folder: {DEFAULT_TRAINING_LOCAL_OUTPUT}/ai_toolkit\n"
            "      datasets:\n"
            f"        - folder_path: {datasets_path}\n"
            "          caption_ext: txt\n"
            "          resolution: [512, 768]\n"
            "      train:\n"
            "        steps: 1200\n"
            "        lr: 1e-4\n"
            "        dtype: bf16\n"
            "      model:\n"
            "        name_or_path: Wan-AI/Wan2.1-T2V-14B-Diffusers\n"
            "        arch: wan21\n"
            "        quantize: true\n"
        ),
        os.path.join(ai_cfg_dir, "krea2_lora_starter.yaml"): (
            "job: extension\n"
            "config:\n"
            "  name: my_krea2_lora_v1\n"
            "  process:\n"
            "    - type: sd_trainer\n"
            f"      training_folder: {DEFAULT_TRAINING_LOCAL_OUTPUT}/ai_toolkit\n"
            "      datasets:\n"
            f"        - folder_path: {datasets_path}\n"
            "          caption_ext: txt\n"
            "          resolution: [768, 1024]\n"
            "      train:\n"
            "        steps: 1000\n"
            "        lr: 1e-4\n"
            "        dtype: bf16\n"
            "      model:\n"
            "        name_or_path: krea/Krea-2-Raw\n"
            "        arch: krea2\n"
            "        quantize: true\n"
        ),
        os.path.join(ai_cfg_dir, "minimax_h3_lora_starter.yaml"): (
            "job: extension\n"
            "config:\n"
            "  name: my_minimax_h3_lora_v1\n"
            "  process:\n"
            "    - type: sd_trainer\n"
            f"      training_folder: {DEFAULT_TRAINING_LOCAL_OUTPUT}/ai_toolkit\n"
            "      datasets:\n"
            f"        - folder_path: {datasets_path}\n"
            "          caption_ext: txt\n"
            "          resolution: [512, 768]\n"
            "          num_frames: 39\n"
            "          fps: 24\n"
            "      train:\n"
            "        steps: 1200\n"
            "        lr: 1e-4\n"
            "        dtype: bf16\n"
            "      model:\n"
            "        name_or_path: MiniMaxAI/MiniMax-H3\n"
            "        arch: minimax_h3\n"
            "        quantize: true\n"
        ),
        os.path.join(ai_cfg_dir, "acestep15_music_lora_starter.yaml"): (
            "job: extension\n"
            "config:\n"
            "  name: my_acestep15_music_lora_v1\n"
            "  process:\n"
            "    - type: sd_trainer\n"
            f"      training_folder: {DEFAULT_TRAINING_LOCAL_OUTPUT}/ai_toolkit\n"
            "      datasets:\n"
            f"        - folder_path: {datasets_path}\n"
            "          caption_ext: txt\n"
            "          modality: audio_music\n"
            "          sample_rate: 48000\n"
            "      train:\n"
            "        steps: 1200\n"
            "        lr: 1e-4\n"
            "        dtype: bf16\n"
            "      model:\n"
            "        name_or_path: ACE-Step/Ace-Step1.5\n"
            "        arch: acestep15\n"
            "        quantize: true\n"
        ),
        os.path.join(kohya_cfg_dir, "sdxl_lora_starter.json"): json.dumps(
            {
                "pretrained_model_name_or_path": "stabilityai/stable-diffusion-xl-base-1.0",
                "train_data_dir": datasets_path,
                "output_dir": f"{DEFAULT_TRAINING_LOCAL_OUTPUT}/kohya_ss",
                "output_name": "my_sdxl_lora_v1",
                "network_module": "networks.lora",
                "network_dim": 32,
                "network_alpha": 16,
                "learning_rate": 1e-4,
                "mixed_precision": "bf16",
                "save_precision": "fp16",
                "max_train_steps": 1200,
                "sdpa": True,
            },
            indent=2,
        ),
    }

    for path, content in templates.items():
        if not os.path.exists(path):
            with open(path, "w", encoding="utf-8") as f:
                f.write(content)

    dataset_sets = []
    if os.path.isdir(datasets_path):
        for name in sorted(os.listdir(datasets_path)):
            child = os.path.join(datasets_path, name)
            if not os.path.isdir(child):
                continue
            counts = _count_dataset_files(child)
            dataset_sets.append({
                "path": name,
                "image_count": counts["image_count"],
                "caption_count": counts["caption_count"],
            })

    return {
        "datasets": datasets_path,
        "dirs": dirs,
        "dataset_sets": dataset_sets,
        "ai_toolkit_configs": ai_cfg_dir,
        "kohya_ss_configs": kohya_cfg_dir,
        "hf_cache": os.path.join(drive_data_dir, "training", "hf_cache"),
        "loras": os.path.join(drive_data_dir, "models", "loras"),
    }


def format_training_prepared_marker(report):
    """Tạo marker `[COMFYCOLAB_TRAINING_PREPARED:...]` (base64url) mô tả môi trường đã chuẩn bị."""
    if not isinstance(report, dict):
        report = {}
    raw = json.dumps(report, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    encoded = base64.urlsafe_b64encode(raw).decode("ascii").rstrip("=")
    return "[COMFYCOLAB_TRAINING_PREPARED:" + encoded + "]"


def _training_templates_report(drive_data_dir, engine):
    """Liệt kê preset mẫu hiện có của engine dưới `training/configs/<engine>/`."""
    cfg_dir = os.path.join(drive_data_dir, "training", "configs", engine)
    entries = []
    if not os.path.isdir(cfg_dir):
        return entries
    for name in sorted(os.listdir(cfg_dir)):
        stem, ext = os.path.splitext(name)
        if ext.lower() not in (".yaml", ".json"):
            continue
        family = stem.split("_lora")[0]
        if family in MODEL_PRESET_REGISTRY:
            family = normalize_model_family(family)
        entries.append({
            "id": stem,
            "path": "training/configs/" + engine + "/" + name,
            "engine": engine,
            "model_family": family,
        })
    return entries


def prepare_training_environment(
    engine="ai_toolkit",
    drive_data_dir=DEFAULT_DRIVE_DATA_DIR,
    model_family="flux",
    objective="character_consistency",
    dataset_rel_path="training/datasets",
    trigger_word="",
    persist_hf_cache=True,
    auto_stop_on_complete=True,
    post_complete_grace_minutes=5,
    web_port=8188,
    telemetry_port=DEFAULT_TELEMETRY_PORT,
    meta_file=None,
):
    """Cấp phát Drive + thư mục + venv training **không** khởi chạy trainer; trả về báo cáo setup."""
    norm_engine = str(engine or "ai_toolkit").strip().lower()
    if norm_engine not in ("ai_toolkit", "kohya_ss"):
        raise ValueError(f"Unsupported training engine: {engine}")
    norm_model_family = normalize_model_family(model_family)
    norm_objective = normalize_objective(objective)
    norm_dataset = str(dataset_rel_path or "training/datasets").replace("\\", "/").strip().strip("/") or "training/datasets"
    norm_trigger = str(trigger_word or "").strip()
    meta_path = meta_file or DEFAULT_SESSION_META_FILE

    print("[COMFYCOLAB_STAGE:DRIVE_CHECK]", flush=True)
    active_dir = mount_google_drive(True, drive_data_dir)

    print("[COMFYCOLAB_STAGE:TRAINING_ENV]", flush=True)
    install_system_dependencies()
    paths = prepare_training_directories(active_dir, dataset_rel_path=norm_dataset)
    generate_training_preset(
        drive_data_dir=active_dir,
        engine=norm_engine,
        model_family=norm_model_family,
        objective=norm_objective,
        dataset_rel_path=norm_dataset,
        trigger_word=norm_trigger,
    )

    local_out = os.path.join(DEFAULT_TRAINING_LOCAL_OUTPUT, norm_engine)
    os.makedirs(local_out, exist_ok=True)
    if norm_engine == "ai_toolkit":
        venv_python = setup_ai_toolkit(drive_data_dir=active_dir, local_output_dir=local_out)
    else:
        venv_python = setup_kohya_ss(drive_data_dir=active_dir, local_output_dir=local_out)

    update_training_status(state="idle", engine=norm_engine)
    write_session_metadata(
        mode="lora_training",
        engine=norm_engine,
        web_port=web_port,
        telemetry_port=telemetry_port,
        drive_path=active_dir,
        meta_file=meta_path,
        state="prepared",
        training_config={
            "model_family": norm_model_family,
            "objective": norm_objective,
            "dataset_rel_path": norm_dataset,
            "trigger_word": norm_trigger,
            "auto_stop_on_complete": bool(auto_stop_on_complete),
            "post_complete_grace_minutes": max(1, min(60, int(post_complete_grace_minutes))),
            "persist_hf_cache": bool(persist_hf_cache),
        },
    )

    return {
        "drive_path": active_dir,
        "engine": norm_engine,
        "venv_python": venv_python,
        "dirs": paths["dirs"],
        "datasets": paths["dataset_sets"],
        "templates": _training_templates_report(active_dir, norm_engine),
        "web_port": int(web_port),
        "telemetry_port": int(telemetry_port),
    }


def prepare_training_session(
    engine="ai_toolkit",
    drive_path=DEFAULT_DRIVE_DATA_DIR,
    model_family="flux",
    objective="character_consistency",
    dataset_rel_path="training/datasets",
    trigger_word="",
    persist_hf_cache=True,
    web_port=8188,
    telemetry_port=DEFAULT_TELEMETRY_PORT,
    auto_stop_on_complete=True,
    post_complete_grace_minutes=5,
    meta_file=None,
):
    """Chuẩn bị môi trường, khởi động telemetry + sync daemon, rồi in marker sẵn sàng."""
    report = prepare_training_environment(
        engine=engine,
        drive_data_dir=drive_path,
        model_family=model_family,
        objective=objective,
        dataset_rel_path=dataset_rel_path,
        trigger_word=trigger_word,
        persist_hf_cache=persist_hf_cache,
        auto_stop_on_complete=auto_stop_on_complete,
        post_complete_grace_minutes=post_complete_grace_minutes,
        web_port=web_port,
        telemetry_port=telemetry_port,
        meta_file=meta_file,
    )
    norm_engine = report["engine"]
    local_out = os.path.join(DEFAULT_TRAINING_LOCAL_OUTPUT, norm_engine)

    print("[COMFYCOLAB_STAGE:TRAINING_SYNC]", flush=True)
    start_telemetry_agent_detached(
        port=telemetry_port,
        mode="lora_training",
        engine=norm_engine,
        web_port=web_port,
        data_dir=report["drive_path"],
    )
    start_training_sync_daemon_detached(
        local_output_dir=local_out,
        drive_runs_dir=os.path.join(report["drive_path"], "training", "runs", norm_engine),
        drive_loras_dir=os.path.join(report["drive_path"], "models", "loras"),
        engine=norm_engine,
        pid_file=DEFAULT_TRAINING_PID_FILE,
    )

    print(format_training_prepared_marker(report), flush=True)
    return report


def scan_training_workspace(
    engine="ai_toolkit",
    drive_path=DEFAULT_DRIVE_DATA_DIR,
    dataset_rel_path="training/datasets",
    web_port=8188,
    telemetry_port=DEFAULT_TELEMETRY_PORT,
):
    """Quét nhanh thư mục training & dataset trên Drive (không chạy apt/git/venv) và in marker sẵn sàng."""
    norm_engine = str(engine or "ai_toolkit").strip().lower()
    if norm_engine not in ("ai_toolkit", "kohya_ss"):
        raise ValueError(f"Unsupported training engine: {engine}")

    norm_dataset = str(dataset_rel_path or "training/datasets").replace("\\", "/").strip().strip("/") or "training/datasets"
    active_dir = drive_path or DEFAULT_DRIVE_DATA_DIR
    os.makedirs(active_dir, exist_ok=True)
    paths = prepare_training_directories(active_dir, dataset_rel_path=norm_dataset)
    venv_dir_name = "ai-toolkit" if norm_engine == "ai_toolkit" else "kohya-ss"
    venv_python = _venv_python_path(os.path.join(DEFAULT_TRAINING_VENV_ROOT, venv_dir_name))

    report = {
        "drive_path": active_dir,
        "engine": norm_engine,
        "venv_python": venv_python,
        "dirs": paths["dirs"],
        "datasets": paths["dataset_sets"],
        "templates": _training_templates_report(active_dir, norm_engine),
        "web_port": int(web_port),
        "telemetry_port": int(telemetry_port),
    }
    print(format_training_prepared_marker(report), flush=True)
    return report


def _venv_python_path(venv_dir):
    return os.path.join(venv_dir, "bin", "python")


def ensure_training_venv(
    venv_dir,
    requirements_file=None,
    extra_packages=(),
    cuda_index_url=None,
):
    """Tạo venv cô lập (`uv venv --system-site-packages`) và cài dependencies có SHA-256 stamp cache."""
    os.makedirs(os.path.dirname(os.path.abspath(venv_dir)), exist_ok=True)
    venv_python = _venv_python_path(venv_dir)
    install_ok = True
    if not os.path.exists(venv_python):
        res = subprocess.run(
            ["uv", "venv", "--system-site-packages", venv_dir],
            check=False,
        )
        if res.returncode != 0:
            install_ok = False

    cuda_url = cuda_index_url or get_pytorch_cuda_index_url()
    req_bytes = b""
    if requirements_file and os.path.isfile(requirements_file):
        with open(requirements_file, "rb") as f:
            req_bytes = f.read()

    stamp_src = f"{cuda_url}\n{','.join(extra_packages)}\n".encode("utf-8") + req_bytes
    stamp_hash = hashlib.sha256(stamp_src).hexdigest()
    stamp_file = os.path.join(venv_dir, ".comfycolab_venv_reqs.sha256")
    if os.path.isfile(stamp_file) and os.path.isfile(venv_python):
        try:
            with open(stamp_file, "r", encoding="utf-8") as sf:
                if sf.read().strip() == stamp_hash:
                    return venv_python
        except OSError:
            pass

    if requirements_file and os.path.isfile(requirements_file):
        res = subprocess.run(
            ["uv", "pip", "install", "--python", venv_python, "--extra-index-url", cuda_url, "-r", requirements_file],
            check=False,
        )
        if res.returncode != 0:
            install_ok = False
    if extra_packages:
        res = subprocess.run(
            ["uv", "pip", "install", "--python", venv_python, "--extra-index-url", cuda_url] + list(extra_packages),
            check=False,
        )
        if res.returncode != 0:
            install_ok = False

    if install_ok:
        try:
            with open(stamp_file, "w", encoding="utf-8") as sf:
                sf.write(stamp_hash + "\n")
        except OSError:
            pass
    return venv_python


def _clone_or_update_repo(repo_url, dest_dir, recursive=False):
    if not os.path.exists(dest_dir):
        cmd = ["git", "clone", "--depth", "1"]
        if recursive:
            cmd.append("--recursive")
        cmd.extend([repo_url, dest_dir])
        subprocess.run(cmd, check=False)
    else:
        subprocess.run(["git", "-C", dest_dir, "fetch", "--depth", "1", "origin", "-q"], check=False)
        subprocess.run(["git", "-C", dest_dir, "reset", "--hard", "FETCH_HEAD", "-q"], check=False)
        if recursive:
            subprocess.run(["git", "-C", dest_dir, "submodule", "update", "--init", "--recursive", "-q"], check=False)


def _ensure_nodejs_lts():
    """Đảm bảo Node.js >= 20 khả dụng cho AI-Toolkit Next.js UI."""
    node_bin = shutil.which("node")
    if node_bin:
        try:
            res = subprocess.run([node_bin, "-v"], capture_output=True, text=True, check=False)
            ver = res.stdout.strip().lstrip("v").split(".")[0]
            if ver.isdigit() and int(ver) >= 20:
                return node_bin
        except Exception:
            pass
    if shutil.which("apt-get") and shutil.which("curl"):
        subprocess.run(
            "curl -fsSL https://deb.nodesource.com/setup_20.x | bash - >/dev/null 2>&1 && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nodejs",
            shell=True,
            check=False,
        )
    return shutil.which("node") or "node"


def setup_ai_toolkit(
    install_dir=DEFAULT_AI_TOOLKIT_DIR,
    venv_dir=os.path.join(DEFAULT_TRAINING_VENV_ROOT, "ai-toolkit"),
    drive_data_dir=DEFAULT_DRIVE_DATA_DIR,
    local_output_dir=os.path.join(DEFAULT_TRAINING_LOCAL_OUTPUT, "ai_toolkit"),
):
    """Cài đặt cô lập Ostris AI-Toolkit + Web UI trên port 8188."""
    _clone_or_update_repo(AI_TOOLKIT_REPO_URL, install_dir, recursive=False)
    venv_python = ensure_training_venv(
        venv_dir=venv_dir,
        requirements_file=os.path.join(install_dir, "requirements.txt"),
    )
    os.makedirs(local_output_dir, exist_ok=True)
    _ensure_symlink(
        os.path.join(install_dir, "datasets"),
        os.path.join(drive_data_dir, "training", "datasets"),
        ensure_target_dir=True,
    )
    _ensure_symlink(
        os.path.join(install_dir, "output"),
        local_output_dir,
        ensure_target_dir=True,
    )

    ui_dir = os.path.join(install_dir, "ui")
    if os.path.isdir(ui_dir):
        _ensure_nodejs_lts()
        lock_file = os.path.join(ui_dir, "package-lock.json")
        stamp_file = os.path.join(ui_dir, ".comfycolab_ui_build.sha256")
        lock_hash = ""
        if os.path.isfile(lock_file):
            with open(lock_file, "rb") as f:
                lock_hash = hashlib.sha256(f.read()).hexdigest()
        needs_build = not os.path.isdir(os.path.join(ui_dir, ".next"))
        if lock_hash and os.path.isfile(stamp_file):
            with open(stamp_file, "r", encoding="utf-8") as f:
                if f.read().strip() != lock_hash:
                    needs_build = True
        elif lock_hash:
            needs_build = True
        if needs_build and shutil.which("npm"):
            install_res = subprocess.run(["npm", "install", "--no-audit", "--no-fund"], cwd=ui_dir, check=False)
            build_res = (
                subprocess.run(["npm", "run", "build"], cwd=ui_dir, check=False)
                if install_res.returncode == 0
                else None
            )
            if lock_hash and install_res.returncode == 0 and build_res is not None and build_res.returncode == 0:
                with open(stamp_file, "w", encoding="utf-8") as f:
                    f.write(lock_hash + "\n")
    return venv_python


def setup_kohya_ss(
    install_dir=DEFAULT_KOHYA_SS_DIR,
    venv_dir=os.path.join(DEFAULT_TRAINING_VENV_ROOT, "kohya-ss"),
    drive_data_dir=DEFAULT_DRIVE_DATA_DIR,
    local_output_dir=os.path.join(DEFAULT_TRAINING_LOCAL_OUTPUT, "kohya_ss"),
):
    """Cài đặt cô lập Kohya_ss GUI + sd-scripts."""
    _clone_or_update_repo(KOHYA_SS_REPO_URL, install_dir, recursive=True)
    req_candidates = [
        os.path.join(install_dir, "requirements_linux.txt"),
        os.path.join(install_dir, "requirements.txt"),
    ]
    req_file = next((p for p in req_candidates if os.path.isfile(p)), None)
    venv_python = ensure_training_venv(venv_dir=venv_dir, requirements_file=req_file)
    os.makedirs(local_output_dir, exist_ok=True)
    _ensure_symlink(
        os.path.join(install_dir, "datasets"),
        os.path.join(drive_data_dir, "training", "datasets"),
        ensure_target_dir=True,
    )
    _ensure_symlink(
        os.path.join(install_dir, "outputs"),
        local_output_dir,
        ensure_target_dir=True,
    )
    return venv_python


def build_training_launch_command(
    engine,
    install_dir=None,
    venv_python=None,
    port=8188,
    drive_data_dir=DEFAULT_DRIVE_DATA_DIR,
    local_output_dir=None,
    persist_hf_cache=True,
):
    """Tạo lệnh khởi chạy Web UI training trói về `127.0.0.1:<port>` và env cô lập."""
    norm_engine = str(engine or "ai_toolkit").strip().lower()
    env = {
        "PYTHONUNBUFFERED": "1",
        "PYTORCH_CUDA_ALLOC_CONF": "expandable_segments:True",
    }
    if persist_hf_cache and drive_data_dir:
        hf_dir = os.path.join(drive_data_dir, "training", "hf_cache")
        os.makedirs(hf_dir, exist_ok=True)
        env["HF_HOME"] = hf_dir

    if norm_engine == "ai_toolkit":
        root_dir = install_dir or DEFAULT_AI_TOOLKIT_DIR
        out_dir = local_output_dir or os.path.join(DEFAULT_TRAINING_LOCAL_OUTPUT, "ai_toolkit")
        ui_dir = os.path.join(root_dir, "ui")
        py_bin = venv_python or _venv_python_path(os.path.join(DEFAULT_TRAINING_VENV_ROOT, "ai-toolkit"))
        env.update({
            "HOST": "127.0.0.1",
            "HOSTNAME": "127.0.0.1",
            "PORT": str(int(port)),
            "AI_TOOLKIT_DATA_DIR": out_dir,
            "AI_TOOLKIT_PYTHON": py_bin,
        })
        env["PATH"] = f"{os.path.dirname(py_bin)}:{os.environ.get('PATH', '')}"
        npm_bin = shutil.which("npm") or "npm"
        cmd = [npm_bin, "run", "start", "--", "-H", "127.0.0.1", "-p", str(int(port))]
        return cmd, ui_dir, env

    if norm_engine == "kohya_ss":
        root_dir = install_dir or DEFAULT_KOHYA_SS_DIR
        py_bin = venv_python or _venv_python_path(os.path.join(DEFAULT_TRAINING_VENV_ROOT, "kohya-ss"))
        env["PATH"] = f"{os.path.dirname(py_bin)}:{os.environ.get('PATH', '')}"
        cmd = [
            py_bin,
            "-u",
            "kohya_gui.py",
            "--listen",
            "127.0.0.1",
            "--server_port",
            str(int(port)),
            "--headless",
        ]
        return cmd, root_dir, env

    raise ValueError(f"Unsupported training engine: {engine}")


def build_training_job_command(
    engine,
    config_path,
    install_dir=None,
    venv_python=None,
    drive_data_dir=DEFAULT_DRIVE_DATA_DIR,
    local_output_dir=None,
    persist_hf_cache=True,
    model_family="flux",
):
    """Tạo lệnh CLI chạy trực tiếp job train LoRA từ `config_path` (run.py / accelerate)."""
    norm_engine = str(engine or "ai_toolkit").strip().lower()
    env = {
        "PYTHONUNBUFFERED": "1",
        "PYTORCH_CUDA_ALLOC_CONF": "expandable_segments:True",
    }
    if persist_hf_cache and drive_data_dir:
        hf_dir = os.path.join(drive_data_dir, "training", "hf_cache")
        os.makedirs(hf_dir, exist_ok=True)
        env["HF_HOME"] = hf_dir

    if norm_engine == "ai_toolkit":
        root_dir = install_dir or DEFAULT_AI_TOOLKIT_DIR
        out_dir = local_output_dir or os.path.join(DEFAULT_TRAINING_LOCAL_OUTPUT, "ai_toolkit")
        py_bin = venv_python or _venv_python_path(os.path.join(DEFAULT_TRAINING_VENV_ROOT, "ai-toolkit"))
        env["AI_TOOLKIT_DATA_DIR"] = out_dir
        env["PATH"] = f"{os.path.dirname(py_bin)}:{os.environ.get('PATH', '')}"
        cmd = [py_bin, "-u", "run.py", str(config_path)]
        return cmd, root_dir, env

    if norm_engine == "kohya_ss":
        root_dir = install_dir or DEFAULT_KOHYA_SS_DIR
        py_bin = venv_python or _venv_python_path(os.path.join(DEFAULT_TRAINING_VENV_ROOT, "kohya-ss"))
        env["PATH"] = f"{os.path.dirname(py_bin)}:{os.environ.get('PATH', '')}"
        arch = MODEL_PRESET_REGISTRY[normalize_model_family(model_family)]["arch"]
        if arch == "sdxl":
            script_rel = "sd-scripts/sdxl_train_network.py"
        elif arch in ("flux", "flux2"):
            script_rel = "sd-scripts/flux_train_network.py"
        elif arch == "sd35":
            script_rel = "sd-scripts/sd3_train_network.py"
        else:
            script_rel = "sd-scripts/train_network.py"
        cmd = [
            py_bin,
            "-m",
            "accelerate.commands.launch",
            "--num_cpu_threads_per_process=2",
            script_rel,
            "--config_file",
            str(config_path),
        ]
        return cmd, root_dir, env

    raise ValueError(f"Unsupported training engine: {engine}")


class TrainingJobError(Exception):
    """Lỗi yêu cầu training có mã ổn định để app hiển thị thông báo rõ ràng."""

    def __init__(self, code, message):
        super().__init__(message)
        self.code = code
        self.message = message


def _sanitize_run_name(value):
    raw = str(value or "").strip()
    cleaned = "".join(ch if (ch.isalnum() or ch in "._-") else "_" for ch in raw).strip("._-")
    return cleaned


def _dataset_abs_path(drive_data_dir, dataset_rel_path):
    raw = str(dataset_rel_path or "")
    if "\x00" in raw or "\r" in raw or "\n" in raw:
        return "", ""
    stripped = raw.strip()
    if not stripped or stripped.startswith("/") or stripped.startswith("\\"):
        return "", ""
    rel = stripped.replace("\\", "/").strip("/")
    if not rel:
        return "", ""
    parts = rel.split("/")
    if any(part in ("", ".", "..") for part in parts):
        return "", ""
    base_real = os.path.realpath(drive_data_dir)
    abs_path = os.path.join(base_real, *parts)
    target_real = os.path.realpath(abs_path)
    try:
        if os.path.commonpath([base_real, target_real]) != base_real or target_real == base_real:
            return "", ""
    except ValueError:
        return "", ""
    return rel, target_real


def _parse_positive_job_numbers(params):
    try:
        steps = int(params.get("steps"))
        rank = int(params.get("rank"))
        alpha = int(params.get("alpha"))
        lr_text = str(params.get("learning_rate") if params.get("learning_rate") is not None else "").strip()
        lr_value = float(lr_text)
    except (TypeError, ValueError):
        raise TrainingJobError("invalid_config", "Thông số training không hợp lệ (steps/rank/alpha/learning rate).")
    if steps <= 0 or steps > 200000:
        raise TrainingJobError("invalid_config", "Steps phải nằm trong khoảng 1..200000.")
    if rank <= 0 or rank > 512 or alpha <= 0 or alpha > 512:
        raise TrainingJobError("invalid_config", "Rank/alpha phải nằm trong khoảng 1..512.")
    if not (lr_value > 0):
        raise TrainingJobError("invalid_config", "Learning rate phải lớn hơn 0.")
    return steps, rank, alpha, lr_text, lr_value


def _parse_resolution_or_frames(raw_value, model_spec):
    defaults = model_spec.get("resolutions") or [512, 768]
    default_w = int(defaults[0])
    default_h = int(defaults[-1])
    default_frames = model_spec.get("num_frames")
    default_fps = int(model_spec.get("fps") or 24)
    default_sr = int(model_spec.get("sample_rate") or 48000)

    raw = str(raw_value or "").strip()
    if not raw:
        return default_w, default_h, default_frames, default_fps, default_sr

    comma_tokens = [part.strip() for part in raw.split(",") if part.strip()]
    if comma_tokens and all(re.fullmatch(r"-?\d+", tok) for tok in comma_tokens):
        nums = [int(tok) for tok in comma_tokens]
        if any(n <= 0 for n in nums):
            raise TrainingJobError("invalid_config", "Độ phân giải/số frame không hợp lệ.")
        if len(nums) == 1:
            if model_spec.get("modality") == "audio_music" and nums[0] >= 8000:
                return default_w, default_h, default_frames, default_fps, nums[0]
            return nums[0], nums[0], default_frames, default_fps, default_sr
        width = nums[0]
        height = nums[1]
        num_frames = nums[2] if len(nums) >= 3 else default_frames
        return width, height, num_frames, default_fps, default_sr

    width, height, num_frames, fps, sample_rate = (
        default_w,
        default_h,
        default_frames,
        default_fps,
        default_sr,
    )
    matched_any = False

    fps_match = re.search(r"(-?\d+)\s*fps", raw, re.IGNORECASE)
    if fps_match:
        fps_val = int(fps_match.group(1))
        if fps_val <= 0:
            raise TrainingJobError("invalid_config", "FPS không hợp lệ.")
        fps = fps_val
        matched_any = True

    frames_match = re.search(r"(-?\d+)\s*frames?", raw, re.IGNORECASE)
    if frames_match:
        frames_val = int(frames_match.group(1))
        if frames_val <= 0:
            raise TrainingJobError("invalid_config", "Số frame không hợp lệ.")
        num_frames = frames_val
        matched_any = True

    dim_match = re.search(r"(-?\d+)\s*[x×]\s*(-?\d+)", raw, re.IGNORECASE)
    if dim_match:
        dw, dh = int(dim_match.group(1)), int(dim_match.group(2))
        if dw <= 0 or dh <= 0:
            raise TrainingJobError("invalid_config", "Độ phân giải không hợp lệ.")
        width, height = dw, dh
        matched_any = True

    sr_match = re.search(r"(-?\d+)\s*hz", raw, re.IGNORECASE)
    if sr_match:
        sr_val = int(sr_match.group(1))
        if sr_val <= 0:
            raise TrainingJobError("invalid_config", "Sample rate không hợp lệ.")
        sample_rate = sr_val
        matched_any = True

    if not matched_any:
        raise TrainingJobError("invalid_config", "Độ phân giải/số frame không hợp lệ.")
    return width, height, num_frames, fps, sample_rate


def render_training_job_config(engine, params, drive_data_dir, local_output_dir=None, config_path=None):
    """Sinh file cấu hình run (YAML cho ai_toolkit, JSON cho kohya_ss) từ tham số người dùng chọn."""
    norm_engine = str(engine or "ai_toolkit").strip().lower()
    if norm_engine not in ("ai_toolkit", "kohya_ss"):
        raise TrainingJobError("invalid_config", f"Engine training không hỗ trợ: {engine}")
    params = dict(params or {})
    run_name = _sanitize_run_name(params.get("run_name"))
    if not run_name:
        raise TrainingJobError("invalid_config", "Tên run không được để trống.")
    steps, rank, alpha, lr_text, lr_value = _parse_positive_job_numbers(params)

    raw_rel = str(params.get("dataset_rel_path") or "").strip()
    rel_ds, dataset_abs = _dataset_abs_path(drive_data_dir, params.get("dataset_rel_path"))
    if raw_rel and (not rel_ds or not dataset_abs):
        raise TrainingJobError("invalid_config", "Đường dẫn dataset không hợp lệ hoặc vượt ra ngoài thư mục Drive.")
    folder_name = rel_ds.split("/")[-1] if rel_ds else ""
    model_spec = MODEL_PRESET_REGISTRY[normalize_model_family(params.get("model_family"))]
    out_dir = local_output_dir or os.path.join(DEFAULT_TRAINING_LOCAL_OUTPUT, norm_engine)
    os.makedirs(out_dir, exist_ok=True)

    width, height, num_frames, fps, sample_rate = _parse_resolution_or_frames(
        params.get("resolution_or_frames"),
        model_spec,
    )
    trig = str(params.get("trigger_word") or "").strip()

    if config_path is None:
        ext = ".yaml" if norm_engine == "ai_toolkit" else ".json"
        runs_dir = os.path.join(drive_data_dir, "training", "configs", norm_engine, "runs")
        os.makedirs(runs_dir, exist_ok=True)
        config_path = os.path.join(runs_dir, run_name + ext)
    parent = os.path.dirname(os.path.abspath(config_path))
    if parent:
        os.makedirs(parent, exist_ok=True)

    if norm_engine == "ai_toolkit":
        lines = [
            "job: extension",
            "config:",
            f"  name: {run_name}",
            "  process:",
            "    - type: sd_trainer",
            "      network:",
            "        type: lora",
            f"        linear: {rank}",
            f"        linear_alpha: {alpha}",
            f"      training_folder: {out_dir}",
        ]
        if trig:
            lines.append(f"      trigger_word: {json.dumps(trig, ensure_ascii=False)}")
        lines.extend([
            "      datasets:",
            f"        - folder_path: {dataset_abs}",
            "          caption_ext: txt",
        ])
        if trig:
            lines.append(f"          default_caption: {json.dumps(trig, ensure_ascii=False)}")
        if model_spec.get("modality") == "audio_music":
            lines.append("          modality: audio_music")
            lines.append(f"          sample_rate: {int(sample_rate)}")
            lines.append("          lyrics_exts: ['.txt', '.lrc']")
        elif model_spec.get("modality") == "video":
            lines.append(f"          resolution: [{width}, {height}]")
            if num_frames:
                lines.append(f"          num_frames: {int(num_frames)}")
            lines.append(f"          fps: {int(fps)}")
        else:
            lines.append(f"          resolution: [{width}, {height}]")
        lines.extend([
            "      train:",
            f"        steps: {steps}",
            f"        lr: {lr_text}",
            "        dtype: bf16",
            "      model:",
            f"        name_or_path: {model_spec['repo']}",
            f"        arch: {model_spec['arch']}",
            "        quantize: true",
        ])
        if model_spec["arch"] == "flux":
            lines.append("        is_flux: true")
        content = "\n".join(lines) + "\n"
    else:
        payload = {
            "pretrained_model_name_or_path": model_spec["repo"],
            "train_data_dir": dataset_abs,
            "output_dir": out_dir,
            "output_name": run_name,
            "trigger_word": trig,
            "network_module": "networks.lora",
            "network_dim": rank,
            "network_alpha": alpha,
            "learning_rate": lr_value,
            "max_train_steps": steps,
            "resolution": f"{width},{height}",
            "mixed_precision": "bf16",
            "save_precision": "fp16",
            "sdpa": True,
        }
        if trig:
            payload["class_tokens"] = trig
        content = json.dumps(payload, indent=2, ensure_ascii=False)

    with open(config_path, "w", encoding="utf-8") as f:
        f.write(content)
    return config_path


def launch_training_job(
    request,
    drive_data_dir=DEFAULT_DRIVE_DATA_DIR,
    engine="ai_toolkit",
    venv_python=None,
    port=8188,
    pid_file=DEFAULT_TRAINING_PID_FILE,
    log_file=DEFAULT_TRAINING_LOG_FILE,
    status_file=DEFAULT_TRAINING_STATUS_FILE,
    meta_file=None,
    telemetry_port=DEFAULT_TELEMETRY_PORT,
):
    """Validate, sinh config run và khởi chạy trainer đã chọn (không mở thêm tunnel)."""
    from .sync_daemon import _is_pid_alive, _read_pid_file

    norm_engine = str(engine or "ai_toolkit").strip().lower()
    if norm_engine not in ("ai_toolkit", "kohya_ss"):
        raise TrainingJobError("invalid_config", f"Engine training không hỗ trợ: {engine}")
    request = dict(request or {})
    params = dict(request.get("params") or {})

    raw_rel = str(params.get("dataset_rel_path") or "").strip()
    rel_ds, dataset_abs = _dataset_abs_path(drive_data_dir, params.get("dataset_rel_path"))
    if raw_rel and (not rel_ds or not dataset_abs):
        raise TrainingJobError("invalid_config", "Đường dẫn dataset không hợp lệ hoặc vượt ra ngoài thư mục Drive.")
    folder_name = rel_ds.split("/")[-1] if rel_ds else "(trống)"
    image_count = _count_dataset_files(dataset_abs)["image_count"] if dataset_abs else 0
    if image_count <= 0:
        raise TrainingJobError(
            "dataset_empty",
            f"Thư mục dataset '{folder_name}' chưa có ảnh nào — hãy tải ảnh lên Drive trước khi train.",
        )

    existing_pid = _read_pid_file(pid_file)
    if existing_pid and _is_pid_alive(existing_pid):
        raise TrainingJobError(
            "trainer_already_running",
            f"Trainer đang chạy sẵn (PID {existing_pid}); không khởi chạy thêm.",
        )

    run_name = _sanitize_run_name(params.get("run_name"))
    local_out = os.path.join(DEFAULT_TRAINING_LOCAL_OUTPUT, norm_engine)
    config_path = render_training_job_config(
        norm_engine,
        params,
        drive_data_dir,
        local_output_dir=local_out,
    )
    steps, _, _, _, _ = _parse_positive_job_numbers(params)

    install_dir = DEFAULT_AI_TOOLKIT_DIR if norm_engine == "ai_toolkit" else DEFAULT_KOHYA_SS_DIR
    cmd, cwd, extra_env = build_training_job_command(
        engine=norm_engine,
        config_path=config_path,
        install_dir=install_dir,
        venv_python=venv_python,
        drive_data_dir=drive_data_dir,
        local_output_dir=local_out,
        persist_hf_cache=bool(params.get("persist_hf_cache", True)),
        model_family=params.get("model_family"),
    )
    merged_env = os.environ.copy()
    merged_env.update(extra_env)

    log_dir = os.path.dirname(os.path.abspath(log_file))
    if log_dir:
        os.makedirs(log_dir, exist_ok=True)
    with open(log_file, "ab") as log_handle:
        proc = subprocess.Popen(
            cmd,
            cwd=cwd,
            env=merged_env,
            stdin=subprocess.DEVNULL,
            stdout=log_handle,
            stderr=subprocess.STDOUT,
            start_new_session=True,
            close_fds=True,
        )

    pid_dir = os.path.dirname(os.path.abspath(pid_file))
    if pid_dir:
        os.makedirs(pid_dir, exist_ok=True)
    with open(pid_file, "w", encoding="utf-8") as pf:
        pf.write(f"{proc.pid}\n")

    update_training_status(
        state="training",
        engine=norm_engine,
        active_job=run_name,
        total_steps=steps,
        status_file=status_file,
    )
    write_session_metadata(
        mode="lora_training",
        engine=norm_engine,
        web_port=port,
        telemetry_port=telemetry_port,
        drive_path=drive_data_dir,
        meta_file=meta_file or DEFAULT_SESSION_META_FILE,
        state="training",
        training_config={
            "model_family": normalize_model_family(params.get("model_family")),
            "objective": normalize_objective(params.get("objective")),
            "dataset_rel_path": rel_ds,
            "trigger_word": str(params.get("trigger_word") or "").strip(),
            "run_name": run_name,
            "rank": int(params.get("rank") or 0),
            "alpha": int(params.get("alpha") or 0),
            "learning_rate": str(params.get("learning_rate") or ""),
            "steps": steps,
            "resolution_or_frames": str(params.get("resolution_or_frames") or ""),
            "auto_stop_on_complete": bool(params.get("auto_stop_on_complete", True)),
            "post_complete_grace_minutes": max(1, min(60, int(params.get("post_complete_grace_minutes") or 5))),
            "persist_hf_cache": bool(params.get("persist_hf_cache", True)),
        },
    )
    start_training_sync_daemon_detached(
        local_output_dir=local_out,
        drive_runs_dir=os.path.join(drive_data_dir, "training", "runs", norm_engine),
        drive_loras_dir=os.path.join(drive_data_dir, "models", "loras"),
        status_file=status_file,
        engine=norm_engine,
        pid_file=pid_file,
        log_file=log_file,
    )

    return {
        "ok": True,
        "run_name": run_name,
        "config_path": config_path,
        "pid": int(proc.pid),
        "log_file": log_file,
    }


def _is_final_lora_artifact(filename):
    lower = filename.lower()
    if not lower.endswith(".safetensors"):
        return False
    skip_markers = ("optimizer", "scheduler", "ema_state", "rng_state", "scaler")
    return not any(m in lower for m in skip_markers)


def _atomic_copy(src_path, dst_path):
    parent = os.path.dirname(os.path.abspath(dst_path))
    if parent:
        os.makedirs(parent, exist_ok=True)
    tmp_path = f"{dst_path}.tmp"
    shutil.copy2(src_path, tmp_path)
    os.replace(tmp_path, dst_path)


def sync_training_outputs_once(
    local_output_dir,
    drive_runs_dir,
    drive_loras_dir,
    status_file=None,
    state_cache=None,
    engine="ai_toolkit",
    pending_cache=None,
    require_stable_safetensors=False,
):
    """
    Đồng bộ nguyên tử checkpoint, ảnh mẫu từ NVMe sang `training/runs/`
    và tự xuất LoRA `.safetensors` sang `models/loras/` để ComfyUI dùng ngay.
    """
    if not local_output_dir or not os.path.isdir(local_output_dir):
        return {"synced_files": 0, "exported_loras": []}

    cache = state_cache if state_cache is not None else {}
    pending = pending_cache if pending_cache is not None else {}
    synced_files = 0
    exported_loras = []

    with _TRAINING_SYNC_LOCK:
        for root, _, files in os.walk(local_output_dir):
            for fname in sorted(files):
                if fname.startswith(".") or fname.endswith(".tmp"):
                    continue
                src_fp = os.path.join(root, fname)
                try:
                    st = os.stat(src_fp)
                except OSError:
                    continue
                sig = (st.st_mtime_ns, st.st_size)
                if cache.get(src_fp) == sig or st.st_size <= 0:
                    pending.pop(src_fp, None)
                    continue

                is_lora = _is_final_lora_artifact(fname)
                if require_stable_safetensors and is_lora:
                    if pending.get(src_fp) != sig:
                        pending[src_fp] = sig
                        continue
                    pending.pop(src_fp, None)
                elif pending_cache is not None:
                    pending.pop(src_fp, None)

                rel = os.path.relpath(src_fp, local_output_dir)
                run_dst = os.path.join(drive_runs_dir, rel)
                try:
                    _atomic_copy(src_fp, run_dst)
                    synced_files += 1
                    cache[src_fp] = sig
                except Exception:
                    continue

                if is_lora and drive_loras_dir:
                    lora_dst = os.path.join(drive_loras_dir, fname)
                    try:
                        _atomic_copy(src_fp, lora_dst)
                        exported_loras.append(fname)
                    except Exception:
                        pass

    if exported_loras and status_file:
        prev = {}
        if os.path.isfile(status_file):
            try:
                with open(status_file, "r", encoding="utf-8") as f:
                    prev = json.load(f)
            except Exception:
                prev = {}
        update_training_status(
            state=prev.get("state") or "idle",
            engine=prev.get("engine") or engine,
            active_job=prev.get("active_job"),
            step=prev.get("step") or 0,
            total_steps=prev.get("total_steps") or 0,
            last_exported_lora=exported_loras[-1],
            status_file=status_file,
        )

    return {"synced_files": synced_files, "exported_loras": exported_loras}


def run_training_sync_daemon(
    local_output_dir,
    drive_runs_dir,
    drive_loras_dir,
    status_file=DEFAULT_TRAINING_STATUS_FILE,
    engine="ai_toolkit",
    pid_file=DEFAULT_SERVER_PID_FILE,
    sync_pid_file=DEFAULT_TRAINING_SYNC_PID_FILE,
    poll_interval=15.0,
):
    """Tiến trình nền độc lập đồng bộ checkpoint/LoRA khi trainer còn sống và chốt lần cuối khi trainer thoát."""
    from .sync_daemon import _is_pid_alive, _read_pid_file

    def _trainer_alive():
        return _is_pid_alive(_read_pid_file(pid_file))

    my_pid = os.getpid()
    if sync_pid_file:
        sync_parent = os.path.dirname(os.path.abspath(sync_pid_file))
        if sync_parent:
            os.makedirs(sync_parent, exist_ok=True)
        with open(sync_pid_file, "w", encoding="utf-8") as f:
            f.write(f"{my_pid}\n")

    stop = threading.Event()
    prev_handlers = {}
    if threading.current_thread() is threading.main_thread():
        def _handle_signal(_signum, _frame):
            stop.set()

        for sig in (signal.SIGTERM, signal.SIGINT):
            try:
                prev_handlers[sig] = signal.getsignal(sig)
                signal.signal(sig, _handle_signal)
            except (ValueError, OSError):
                pass

    def _read_status():
        if not status_file or not os.path.isfile(status_file):
            return {}
        try:
            with open(status_file, "r", encoding="utf-8") as f:
                loaded = json.load(f)
            return loaded if isinstance(loaded, dict) else {}
        except Exception:
            return {}

    cache = {}
    pending = {}
    wait_step = max(0.5, float(poll_interval))
    slice_step = min(2.0, wait_step)
    try:
        while not stop.is_set():
            try:
                sync_training_outputs_once(
                    local_output_dir=local_output_dir,
                    drive_runs_dir=drive_runs_dir,
                    drive_loras_dir=drive_loras_dir,
                    status_file=status_file,
                    state_cache=cache,
                    pending_cache=pending,
                    require_stable_safetensors=True,
                    engine=engine,
                )
            except Exception:
                pass
            waited = 0.0
            while not stop.is_set():
                if not _trainer_alive():
                    break
                if waited >= wait_step:
                    break
                chunk = min(slice_step, wait_step - waited)
                stop.wait(chunk)
                waited += chunk
            if not _trainer_alive():
                break
        if not stop.is_set():
            before = _read_status()
            was_active = before.get("state") in ("training", "syncing")
            if was_active and status_file:
                update_training_status(
                    state="syncing",
                    engine=before.get("engine") or engine,
                    active_job=before.get("active_job"),
                    step=before.get("step") or 0,
                    total_steps=before.get("total_steps") or 0,
                    last_exported_lora=before.get("last_exported_lora"),
                    status_file=status_file,
                )
            sync_training_outputs_once(
                local_output_dir=local_output_dir,
                drive_runs_dir=drive_runs_dir,
                drive_loras_dir=drive_loras_dir,
                status_file=status_file,
                state_cache=cache,
                engine=engine,
            )
            after = _read_status()
            if was_active and status_file and after.get("state") != "failed":
                update_training_status(
                    state="completed",
                    engine=after.get("engine") or engine,
                    active_job=after.get("active_job"),
                    step=after.get("step") or 0,
                    total_steps=after.get("total_steps") or 0,
                    last_exported_lora=after.get("last_exported_lora"),
                    status_file=status_file,
                )
    finally:
        if sync_pid_file and _read_pid_file(sync_pid_file) == my_pid:
            try:
                os.remove(sync_pid_file)
            except OSError:
                pass
        for sig, handler in prev_handlers.items():
            try:
                signal.signal(sig, handler)
            except (ValueError, OSError):
                pass
    return 0


def start_training_sync_daemon_detached(
    local_output_dir,
    drive_runs_dir,
    drive_loras_dir,
    status_file=DEFAULT_TRAINING_STATUS_FILE,
    engine="ai_toolkit",
    pid_file=DEFAULT_SERVER_PID_FILE,
    sync_pid_file=DEFAULT_TRAINING_SYNC_PID_FILE,
    log_file=DEFAULT_TRAINING_LOG_FILE,
    interval=15.0,
):
    """Khởi chạy tiến trình sync training tách rời (sống độc lập sau khi CLI serve-training thoát)."""
    from .sync_daemon import _is_pid_alive, _read_pid_file

    existing_pid = _read_pid_file(sync_pid_file)
    if existing_pid and _is_pid_alive(existing_pid):
        return existing_pid

    engine_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    env = os.environ.copy()
    existing_pp = env.get("PYTHONPATH", "")
    if engine_dir not in existing_pp.split(os.pathsep):
        env["PYTHONPATH"] = f"{engine_dir}{os.pathsep}{existing_pp}" if existing_pp else engine_dir
    env["PYTHONUNBUFFERED"] = "1"

    cmd = [
        sys.executable,
        "-u",
        "-m",
        "comfycolab",
        "training-sync-daemon",
        "--local-output",
        str(local_output_dir),
        "--runs-dir",
        str(drive_runs_dir),
        "--loras-dir",
        str(drive_loras_dir),
        "--status-file",
        str(status_file),
        "--engine",
        str(engine),
        "--pid-file",
        str(pid_file),
        "--sync-pid-file",
        str(sync_pid_file),
        "--interval",
        str(float(interval)),
    ]

    log_parent = os.path.dirname(os.path.abspath(log_file)) if log_file else ""
    if log_parent:
        os.makedirs(log_parent, exist_ok=True)
    try:
        if log_file:
            with open(log_file, "ab") as log_handle:
                proc = subprocess.Popen(
                    cmd,
                    cwd=engine_dir,
                    env=env,
                    stdin=subprocess.DEVNULL,
                    stdout=log_handle,
                    stderr=subprocess.STDOUT,
                    start_new_session=True,
                    close_fds=True,
                )
        else:
            proc = subprocess.Popen(
                cmd,
                cwd=engine_dir,
                env=env,
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
                close_fds=True,
            )
    except Exception as exc:
        print(f"⚠️ Không thể khởi chạy training sync daemon nền: {exc}", file=sys.stderr, flush=True)
        return None

    if sync_pid_file:
        sync_parent = os.path.dirname(os.path.abspath(sync_pid_file))
        if sync_parent:
            os.makedirs(sync_parent, exist_ok=True)
        with open(sync_pid_file, "w", encoding="utf-8") as sf:
            sf.write(f"{proc.pid}\n")
    return proc.pid


def launch_training_headless(
    engine="ai_toolkit",
    drive_path=DEFAULT_DRIVE_DATA_DIR,
    port=8188,
    telemetry_port=DEFAULT_TELEMETRY_PORT,
    enable_tailscale=False,
    tailscale_hostname=DEFAULT_TAILSCALE_HOSTNAME,
    persist_hf_cache=True,
    detach=True,
    pid_file=DEFAULT_SERVER_PID_FILE,
    log_file=DEFAULT_TRAINING_LOG_FILE,
    model_family="flux",
    objective="character_consistency",
    dataset_rel_path="training/datasets",
    trigger_word="",
    auto_stop_on_complete=True,
    post_complete_grace_minutes=5,
):
    """Thiết lập và khởi chạy LoRA Training Studio headless qua SSH."""
    norm_engine = str(engine or "ai_toolkit").strip().lower()
    if norm_engine not in ("ai_toolkit", "kohya_ss"):
        raise ValueError(f"Unsupported training engine: {engine}")

    norm_model_family = normalize_model_family(model_family)
    norm_objective = normalize_objective(objective)
    norm_dataset = str(dataset_rel_path or "training/datasets").replace("\\", "/").strip().strip("/") or "training/datasets"
    norm_trigger = str(trigger_word or "").strip()
    clamped_grace = max(1, min(60, int(post_complete_grace_minutes)))
    training_config = {
        "model_family": norm_model_family,
        "objective": norm_objective,
        "dataset_rel_path": norm_dataset,
        "trigger_word": norm_trigger,
        "auto_stop_on_complete": bool(auto_stop_on_complete),
        "post_complete_grace_minutes": clamped_grace,
        "persist_hf_cache": bool(persist_hf_cache),
    }

    print("[COMFYCOLAB_STAGE:DRIVE_CHECK]", flush=True)
    active_dir = mount_google_drive(True, drive_path)

    print("[COMFYCOLAB_STAGE:TRAINING_ENV]", flush=True)
    install_system_dependencies()
    prepare_training_directories(active_dir)
    generate_training_preset(
        drive_data_dir=active_dir,
        engine=norm_engine,
        model_family=norm_model_family,
        objective=norm_objective,
        dataset_rel_path=norm_dataset,
        trigger_word=norm_trigger,
    )

    local_out = os.path.join(DEFAULT_TRAINING_LOCAL_OUTPUT, norm_engine)
    os.makedirs(local_out, exist_ok=True)
    if norm_engine == "ai_toolkit":
        venv_python = setup_ai_toolkit(drive_data_dir=active_dir, local_output_dir=local_out)
        install_dir = DEFAULT_AI_TOOLKIT_DIR
    else:
        venv_python = setup_kohya_ss(drive_data_dir=active_dir, local_output_dir=local_out)
        install_dir = DEFAULT_KOHYA_SS_DIR

    print("[COMFYCOLAB_STAGE:TRAINING_SYNC]", flush=True)
    update_training_status(state="idle", engine=norm_engine)
    meta_payload = write_session_metadata(
        mode="lora_training",
        engine=norm_engine,
        web_port=port,
        telemetry_port=telemetry_port,
        drive_path=active_dir,
        training_config=training_config,
    )
    print(format_session_meta_marker(meta_payload), flush=True)

    print("[COMFYCOLAB_STAGE:LAUNCHING]", flush=True)
    start_telemetry_agent_detached(
        port=telemetry_port,
        mode="lora_training",
        engine=norm_engine,
        web_port=port,
        data_dir=active_dir,
    )

    cmd, cwd, extra_env = build_training_launch_command(
        engine=norm_engine,
        install_dir=install_dir,
        venv_python=venv_python,
        port=port,
        drive_data_dir=active_dir,
        local_output_dir=local_out,
        persist_hf_cache=persist_hf_cache,
    )
    merged_env = os.environ.copy()
    merged_env.update(extra_env)

    log_dir = os.path.dirname(os.path.abspath(log_file))
    if log_dir:
        os.makedirs(log_dir, exist_ok=True)

    if detach:
        with open(log_file, "ab") as log_handle:
            proc = subprocess.Popen(
                cmd,
                cwd=cwd,
                env=merged_env,
                stdout=log_handle,
                stderr=subprocess.STDOUT,
                stdin=subprocess.DEVNULL,
                start_new_session=True,
                close_fds=True,
            )
    else:
        proc = subprocess.Popen(cmd, cwd=cwd, env=merged_env)

    pid_dir = os.path.dirname(os.path.abspath(pid_file))
    if pid_dir:
        os.makedirs(pid_dir, exist_ok=True)
    with open(pid_file, "w", encoding="utf-8") as pf:
        pf.write(f"{proc.pid}\n")

    start_training_sync_daemon_detached(
        local_output_dir=local_out,
        drive_runs_dir=os.path.join(active_dir, "training", "runs", norm_engine),
        drive_loras_dir=os.path.join(active_dir, "models", "loras"),
        engine=norm_engine,
        pid_file=pid_file,
        log_file=log_file,
    )

    if not detach:
        return int(proc.wait())

    if enable_tailscale:
        try:
            from .ssh_tunnel import start_tailscale_serve_only

            start_tailscale_serve_only(
                data_dir=active_dir,
                comfy_port=port,
                tailscale_hostname=tailscale_hostname,
                detach=True,
            )
        except Exception as exc:
            print(f"⚠️ [Tailscale Hybrid] Không thể bật Tailscale Serve ({exc}); tiếp tục dùng SSH.", flush=True)

    return 0
