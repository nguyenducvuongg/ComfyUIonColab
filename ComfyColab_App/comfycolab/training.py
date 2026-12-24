"""
Quản lý môi trường, cài đặt cô lập và khởi chạy LoRA Training Studio
hỗ trợ 2 engine: Ostris AI-Toolkit và Kohya_ss GUI.
"""

import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time

from .config import (
    DEFAULT_DRIVE_DATA_DIR,
    DEFAULT_SERVER_PID_FILE,
    DEFAULT_TAILSCALE_HOSTNAME,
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
DEFAULT_TRAINING_LOG_FILE = "/tmp/comfycolab_training.log"

AI_TOOLKIT_REPO_URL = "https://github.com/ostris/ai-toolkit.git"
KOHYA_SS_REPO_URL = "https://github.com/bmaltais/kohya_ss.git"

_SYNC_STOP_EVENT = None
_SYNC_THREAD = None
_TRAINING_SYNC_LOCK = threading.Lock()


def write_session_metadata(
    mode="comfyui",
    engine=None,
    web_port=8188,
    telemetry_port=DEFAULT_TELEMETRY_PORT,
    drive_path=DEFAULT_DRIVE_DATA_DIR,
    meta_file=DEFAULT_SESSION_META_FILE,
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


def generate_training_preset(
    drive_data_dir=DEFAULT_DRIVE_DATA_DIR,
    engine="ai_toolkit",
    model_family="flux",
    objective="character_consistency",
    dataset_rel_path="training/datasets",
    trigger_word="",
):
    """Tạo tệp preset cấu hình theo dòng model & mục tiêu train thực tế (krea2, minimax_h3, ace_step_15...)."""
    m_key = str(model_family or "flux").strip().lower()
    if m_key not in MODEL_PRESET_REGISTRY:
        m_key = "flux"
    o_key = str(objective or "character_consistency").strip().lower()
    if o_key not in OBJECTIVE_PRESET_TUNING:
        o_key = "character_consistency"
    norm_engine = str(engine or "ai_toolkit").strip().lower()

    model_spec = MODEL_PRESET_REGISTRY[m_key]
    tuning = OBJECTIVE_PRESET_TUNING[o_key]

    rel_ds = str(dataset_rel_path or "training/datasets").replace("\\", "/").strip().strip("/") or "training/datasets"
    dataset_abs = os.path.join(drive_data_dir, *rel_ds.split("/"))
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


def prepare_training_directories(drive_data_dir=DEFAULT_DRIVE_DATA_DIR):
    """Tạo cấu trúc thư mục training hợp nhất trên `MyDrive/ComfyUI_Data/` và sinh preset mẫu."""
    subdirs = [
        "training/datasets",
        "training/configs/ai_toolkit",
        "training/configs/kohya_ss",
        "training/runs/ai_toolkit",
        "training/runs/kohya_ss",
        "training/hf_cache",
        "models/loras",
    ]
    for sub in subdirs:
        os.makedirs(os.path.join(drive_data_dir, sub), exist_ok=True)

    datasets_path = os.path.join(drive_data_dir, "training", "datasets")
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

    return {
        "datasets": datasets_path,
        "ai_toolkit_configs": ai_cfg_dir,
        "kohya_ss_configs": kohya_cfg_dir,
        "hf_cache": os.path.join(drive_data_dir, "training", "hf_cache"),
        "loras": os.path.join(drive_data_dir, "models", "loras"),
    }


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
    if not os.path.exists(venv_python):
        subprocess.run(
            ["uv", "venv", "--system-site-packages", venv_dir],
            check=False,
        )

    cuda_url = cuda_index_url or get_pytorch_cuda_index_url()
    req_bytes = b""
    if requirements_file and os.path.isfile(requirements_file):
        with open(requirements_file, "rb") as f:
            req_bytes = f.read()

    stamp_src = f"{cuda_url}\n{','.join(extra_packages)}\n".encode("utf-8") + req_bytes
    stamp_hash = hashlib.sha256(stamp_src).hexdigest()
    stamp_file = os.path.join(venv_dir, ".comfycolab_venv_reqs.sha256")
    if os.path.isfile(stamp_file):
        try:
            with open(stamp_file, "r", encoding="utf-8") as sf:
                if sf.read().strip() == stamp_hash:
                    return venv_python
        except OSError:
            pass

    if requirements_file and os.path.isfile(requirements_file):
        subprocess.run(
            ["uv", "pip", "install", "--python", venv_python, "--extra-index-url", cuda_url, "-r", requirements_file],
            check=False,
        )
    if extra_packages:
        subprocess.run(
            ["uv", "pip", "install", "--python", venv_python, "--extra-index-url", cuda_url] + list(extra_packages),
            check=False,
        )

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
            subprocess.run(["npm", "install", "--no-audit", "--no-fund"], cwd=ui_dir, check=False)
            subprocess.run(["npm", "run", "build"], cwd=ui_dir, check=False)
            if lock_hash:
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
):
    """
    Đồng bộ nguyên tử checkpoint, ảnh mẫu từ NVMe sang `training/runs/`
    và tự xuất LoRA `.safetensors` sang `models/loras/` để ComfyUI dùng ngay.
    """
    if not local_output_dir or not os.path.isdir(local_output_dir):
        return {"synced_files": 0, "exported_loras": []}

    cache = state_cache if state_cache is not None else {}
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
                    continue

                rel = os.path.relpath(src_fp, local_output_dir)
                run_dst = os.path.join(drive_runs_dir, rel)
                try:
                    _atomic_copy(src_fp, run_dst)
                    synced_files += 1
                    cache[src_fp] = sig
                except Exception:
                    continue

                if _is_final_lora_artifact(fname) and drive_loras_dir:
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


def start_training_sync_daemon(
    local_output_dir,
    drive_runs_dir,
    drive_loras_dir,
    status_file=DEFAULT_TRAINING_STATUS_FILE,
    engine="ai_toolkit",
    interval=15.0,
):
    """Luồng nền đồng bộ checkpoint và LoRA `.safetensors` lên Google Drive."""
    global _SYNC_STOP_EVENT, _SYNC_THREAD
    if _SYNC_STOP_EVENT is not None:
        _SYNC_STOP_EVENT.set()
    stop_event = threading.Event()
    _SYNC_STOP_EVENT = stop_event
    cache = {}

    def _worker():
        while not stop_event.is_set():
            try:
                sync_training_outputs_once(
                    local_output_dir=local_output_dir,
                    drive_runs_dir=drive_runs_dir,
                    drive_loras_dir=drive_loras_dir,
                    status_file=status_file,
                    state_cache=cache,
                    engine=engine,
                )
            except Exception:
                pass
            if stop_event.wait(max(0.5, float(interval))):
                break
        sync_training_outputs_once(
            local_output_dir=local_output_dir,
            drive_runs_dir=drive_runs_dir,
            drive_loras_dir=drive_loras_dir,
            status_file=status_file,
            state_cache=cache,
            engine=engine,
        )

    t = threading.Thread(target=_worker, daemon=True, name="TrainingOutputSyncDaemon")
    t.start()
    _SYNC_THREAD = t
    return t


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
):
    """Thiết lập và khởi chạy LoRA Training Studio headless qua SSH."""
    norm_engine = str(engine or "ai_toolkit").strip().lower()
    if norm_engine not in ("ai_toolkit", "kohya_ss"):
        raise ValueError(f"Unsupported training engine: {engine}")

    print("[COMFYCOLAB_STAGE:DRIVE_CHECK]", flush=True)
    active_dir = mount_google_drive(True, drive_path)

    print("[COMFYCOLAB_STAGE:TRAINING_ENV]", flush=True)
    install_system_dependencies()
    prepare_training_directories(active_dir)
    generate_training_preset(
        drive_data_dir=active_dir,
        engine=norm_engine,
        model_family=model_family,
        objective=objective,
        dataset_rel_path=dataset_rel_path,
        trigger_word=trigger_word,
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
    write_session_metadata(
        mode="lora_training",
        engine=norm_engine,
        web_port=port,
        telemetry_port=telemetry_port,
        drive_path=active_dir,
    )
    print(f"[COMFYCOLAB_SESSION_META:mode=lora_training;engine={norm_engine}]", flush=True)

    print("[COMFYCOLAB_STAGE:LAUNCHING]", flush=True)
    start_telemetry_agent_detached(
        port=telemetry_port,
        mode="lora_training",
        engine=norm_engine,
        web_port=port,
        data_dir=active_dir,
    )
    start_training_sync_daemon(
        local_output_dir=local_out,
        drive_runs_dir=os.path.join(active_dir, "training", "runs", norm_engine),
        drive_loras_dir=os.path.join(active_dir, "models", "loras"),
        engine=norm_engine,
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
        pid_dir = os.path.dirname(os.path.abspath(pid_file))
        if pid_dir:
            os.makedirs(pid_dir, exist_ok=True)
        with open(pid_file, "w", encoding="utf-8") as pf:
            pf.write(f"{proc.pid}\n")
    else:
        proc = subprocess.Popen(cmd, cwd=cwd, env=merged_env)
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
