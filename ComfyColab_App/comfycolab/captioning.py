"""Auto caption cho ảnh dataset LoRA: Florence-2 trên GPU hoặc trigger-word only.

Parent process (`auto-caption` CLI) validate dataset, tách tiến trình worker chạy bằng
python của venv training, rồi ghi tiến độ vào `caption_status_file` để telemetry agent
(`/queue` → `caption_status`) và app macOS hiển thị. Worker ghi `<stem>.txt` cạnh ảnh
trên Drive nên trainer đọc được ngay mà không cần đồng bộ lại.
"""

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

from .config import (
    DEFAULT_CAPTION_LOG_FILE,
    DEFAULT_CAPTION_PID_FILE,
    DEFAULT_CAPTION_STATUS_FILE,
    DEFAULT_DRIVE_DATA_DIR,
)
from .training import (
    DEFAULT_TRAINING_PID_FILE,
    DEFAULT_TRAINING_VENV_ROOT,
    _dataset_abs_path,
    _venv_python_path,
)

CAPTION_MODELS = ("florence2", "trigger")
DEFAULT_FLORENCE_MODEL_ID = "microsoft/Florence-2-base-ft"
FLORENCE_TASK = "<MORE_DETAILED_CAPTION>"
VALID_CAPTION_STATES = ("idle", "running", "completed", "failed")
_IMAGE_EXTENSIONS = (".jpg", ".jpeg", ".png", ".webp", ".bmp")


class CaptionJobError(Exception):
    """Lỗi yêu cầu auto caption có mã ổn định để app hiển thị rõ ràng."""

    def __init__(self, code, message):
        super().__init__(message)
        self.code = code
        self.message = message


def _atomic_write_text(path, text):
    parent = os.path.dirname(os.path.abspath(path))
    if parent:
        os.makedirs(parent, exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(prefix=".caption_", dir=parent or "/tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.replace(tmp_path, path)
    except Exception:
        if os.path.exists(tmp_path):
            try:
                os.remove(tmp_path)
            except OSError:
                pass
        raise


def read_caption_status(status_file=DEFAULT_CAPTION_STATUS_FILE):
    """Đọc trạng thái job caption; trả về dict rỗng khi chưa có/không hợp lệ."""
    if not status_file or not os.path.isfile(status_file):
        return {}
    try:
        with open(status_file, "r", encoding="utf-8") as f:
            loaded = json.load(f)
        return loaded if isinstance(loaded, dict) else {}
    except Exception:
        return {}


def write_caption_status(status_file, payload):
    """Ghi trạng thái job caption nguyên tử (JSON) để telemetry agent đọc."""
    if not status_file:
        return
    merged = dict(payload or {})
    merged["updated_at"] = time.time()
    _atomic_write_text(status_file, json.dumps(merged, ensure_ascii=False))


def list_dataset_images(dir_path):
    """Danh sách ảnh (sắp xếp) trong thư mục dataset."""
    if not dir_path or not os.path.isdir(dir_path):
        return []
    return [
        name
        for name in sorted(os.listdir(dir_path))
        if os.path.splitext(name)[1].lower() in _IMAGE_EXTENSIONS
        and os.path.isfile(os.path.join(dir_path, name))
    ]


def pending_images(dir_path, overwrite=False):
    """Ảnh cần caption + số ảnh đã có caption bị bỏ qua."""
    images = list_dataset_images(dir_path)
    if overwrite:
        return images, 0
    pending = []
    skipped = 0
    for name in images:
        stem, _ = os.path.splitext(name)
        if os.path.isfile(os.path.join(dir_path, stem + ".txt")):
            skipped += 1
        else:
            pending.append(name)
    return pending, skipped


def _is_pid_alive(pid):
    from .sync_daemon import _is_pid_alive as alive

    return alive(pid)


def _read_pid(path):
    from .sync_daemon import _read_pid_file

    return _read_pid_file(path)


def _resolve_venv_python(engine, venv_python):
    if venv_python:
        return venv_python
    dir_name = "ai-toolkit" if str(engine).strip().lower() == "ai_toolkit" else "kohya-ss"
    return _venv_python_path(os.path.join(DEFAULT_TRAINING_VENV_ROOT, dir_name))


def _worker_env(drive_data_dir, persist_hf_cache=True):
    env = os.environ.copy()
    env["PYTHONUNBUFFERED"] = "1"
    env["PYTHONPATH"] = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if persist_hf_cache and drive_data_dir:
        hf_dir = os.path.join(drive_data_dir, "training", "hf_cache")
        try:
            os.makedirs(hf_dir, exist_ok=True)
            env["HF_HOME"] = hf_dir
        except OSError:
            pass
    return env


def start_auto_caption(
    request,
    drive_data_dir=DEFAULT_DRIVE_DATA_DIR,
    engine="ai_toolkit",
    venv_python=None,
    status_file=DEFAULT_CAPTION_STATUS_FILE,
    pid_file=DEFAULT_CAPTION_PID_FILE,
    log_file=DEFAULT_CAPTION_LOG_FILE,
    training_pid_file=DEFAULT_TRAINING_PID_FILE,
):
    """Validate dataset, tách worker caption và trả về JSON-ready result."""
    request = dict(request or {})
    rel_ds, dataset_abs = _dataset_abs_path(drive_data_dir, request.get("dataset_rel_path"))
    if not rel_ds:
        raise CaptionJobError("invalid_dataset", "Chưa chọn thư mục dataset để tạo caption.")
    if not os.path.isdir(dataset_abs):
        raise CaptionJobError(
            "dataset_missing",
            f"Thư mục dataset '{rel_ds}' chưa tồn tại trên Drive.",
        )

    model = str(request.get("model") or "florence2").strip().lower()
    if model not in CAPTION_MODELS:
        raise CaptionJobError("invalid_model", f"Model caption không hỗ trợ: {model}")
    trigger = str(request.get("trigger_word") or "").strip()
    if model == "trigger" and not trigger:
        raise CaptionJobError("trigger_required", "Chế độ chỉ trigger cần nhập trigger word.")

    overwrite = bool(request.get("overwrite", False))
    images = list_dataset_images(dataset_abs)
    if not images:
        raise CaptionJobError(
            "dataset_empty",
            f"Thư mục dataset '{rel_ds.split('/')[-1]}' chưa có ảnh nào — hãy tải ảnh lên Drive trước.",
        )
    pending, skipped = pending_images(dataset_abs, overwrite=overwrite)
    if not pending:
        return {
            "ok": True,
            "pending": 0,
            "total": len(images),
            "skipped": skipped,
            "message": "Tất cả ảnh đã có caption .txt (bật ghi đè để tạo lại).",
        }

    trainer_pid = _read_pid(training_pid_file)
    if trainer_pid and _is_pid_alive(trainer_pid):
        raise CaptionJobError(
            "trainer_already_running",
            f"Trainer đang chạy (PID {trainer_pid}); hãy tạo caption trước khi train.",
        )
    caption_pid = _read_pid(pid_file)
    if caption_pid and _is_pid_alive(caption_pid):
        raise CaptionJobError(
            "caption_already_running",
            f"Job caption đang chạy sẵn (PID {caption_pid}).",
        )

    py_bin = _resolve_venv_python(engine, venv_python)
    if not os.path.exists(py_bin):
        if model == "florence2":
            raise CaptionJobError(
                "venv_missing",
                f"Không thấy python của venv training ({py_bin}); hãy chạy chuẩn bị training trước.",
            )
        py_bin = sys.executable

    write_caption_status(
        status_file,
        {
            "state": "running",
            "model": model,
            "dataset_rel_path": rel_ds,
            "total": len(pending),
            "done": 0,
            "skipped": skipped,
            "failed": 0,
            "current": None,
            "error": None,
            "started_at": time.time(),
        },
    )

    cmd = [
        py_bin,
        "-u",
        "-m",
        "comfycolab.captioning",
        "--worker",
        "--dataset-dir",
        dataset_abs,
        "--dataset-rel-path",
        rel_ds,
        "--model",
        model,
        "--trigger-word",
        trigger,
        "--status-file",
        status_file,
        "--pid-file",
        pid_file,
    ]
    if overwrite:
        cmd.append("--overwrite")

    log_dir = os.path.dirname(os.path.abspath(log_file))
    if log_dir:
        os.makedirs(log_dir, exist_ok=True)
    with open(log_file, "ab") as log_handle:
        proc = subprocess.Popen(
            cmd,
            env=_worker_env(drive_data_dir),
            stdin=subprocess.DEVNULL,
            stdout=log_handle,
            stderr=subprocess.STDOUT,
            start_new_session=True,
            close_fds=True,
        )

    if pid_file:
        _atomic_write_text(pid_file, f"{proc.pid}\n")
    write_caption_status(
        status_file,
        {
            "state": "running",
            "model": model,
            "dataset_rel_path": rel_ds,
            "total": len(pending),
            "done": 0,
            "skipped": skipped,
            "failed": 0,
            "current": None,
            "error": None,
            "pid": int(proc.pid),
            "started_at": time.time(),
        },
    )

    return {
        "ok": True,
        "pid": int(proc.pid),
        "model": model,
        "dataset_rel_path": rel_ds,
        "total": len(images),
        "pending": len(pending),
        "skipped": skipped,
        "status_file": status_file,
    }


def _ensure_python_packages(module_specs):
    """Cài các package còn thiếu vào đúng interpreter đang chạy worker."""
    import importlib.util

    missing = [spec for module, spec in module_specs.items() if importlib.util.find_spec(module) is None]
    if not missing:
        return
    uv_bin = shutil.which("uv")
    if uv_bin:
        cmd = [uv_bin, "pip", "install", "--python", sys.executable] + missing
    else:
        cmd = [sys.executable, "-m", "pip", "install", "-q"] + missing
    res = subprocess.run(cmd, check=False)
    if res.returncode != 0:
        raise RuntimeError(
            "Không cài được thư viện caption (" + ", ".join(missing) + ")."
        )


def _load_florence2():
    """Nạp Florence-2 (fp16 trên GPU) và trả về (processor, model, torch, device, dtype)."""
    _ensure_python_packages({
        "torch": "torch",
        "transformers": "transformers>=4.41",
        "timm": "timm",
        "einops": "einops",
        "PIL": "pillow",
    })
    import torch
    from transformers import AutoModelForCausalLM, AutoProcessor

    if not torch.cuda.is_available():
        raise RuntimeError("Florence-2 cần GPU CUDA; hãy cấp phát GPU trước khi tạo caption.")

    model_id = os.environ.get("COMFYCOLAB_CAPTION_MODEL_ID", DEFAULT_FLORENCE_MODEL_ID)
    device = "cuda"
    dtype = torch.float16
    processor = AutoProcessor.from_pretrained(model_id, trust_remote_code=True)
    model = (
        AutoModelForCausalLM.from_pretrained(model_id, trust_remote_code=True, torch_dtype=dtype)
        .to(device)
        .eval()
    )
    return processor, model, torch, device, dtype


def _florence_caption(image, captioner):
    processor, model, _torch, device, dtype = captioner

    inputs = processor(text=FLORENCE_TASK, images=image, return_tensors="pt")
    input_ids = inputs["input_ids"].to(device)
    pixel_values = inputs["pixel_values"].to(device=device, dtype=dtype)
    with _torch.no_grad():
        generated = model.generate(
            input_ids=input_ids,
            pixel_values=pixel_values,
            max_new_tokens=256,
            num_beams=3,
            do_sample=False,
        )
    text = processor.batch_decode(generated, skip_special_tokens=False)[0]
    try:
        parsed = processor.post_process_generation(
            text,
            task=FLORENCE_TASK,
            image_size=image.size,
        )
        description = str(parsed.get(FLORENCE_TASK, text))
    except Exception:
        description = text
    return " ".join(description.split()).strip()


def _compose_caption(description, trigger, model):
    if model == "trigger":
        return f"{trigger}, photo"
    description = description.strip()
    if trigger and description:
        return f"{trigger}, {description}"
    return description or trigger


def run_caption_worker(
    dataset_dir,
    dataset_rel_path,
    model="florence2",
    trigger_word="",
    overwrite=False,
    status_file=DEFAULT_CAPTION_STATUS_FILE,
    pid_file=DEFAULT_CAPTION_PID_FILE,
):
    """Vòng lặp worker: caption từng ảnh, ghi .txt và cập nhật status file."""
    my_pid = os.getpid()
    if pid_file:
        _atomic_write_text(pid_file, f"{my_pid}\n")

    try:
        pending, skipped = pending_images(dataset_dir, overwrite=overwrite)
        total = len(pending)
        base_status = {
            "state": "running",
            "model": model,
            "dataset_rel_path": dataset_rel_path,
            "total": total,
            "done": 0,
            "skipped": skipped,
            "failed": 0,
            "current": None,
            "error": None,
            "pid": my_pid,
            "started_at": time.time(),
        }
        write_caption_status(status_file, base_status)

        captioner = None
        if model == "florence2":
            try:
                captioner = _load_florence2()
                from PIL import Image
            except Exception as exc:
                write_caption_status(
                    status_file,
                    {**base_status, "state": "failed", "error": str(exc).strip() or "Không nạp được Florence-2."},
                )
                return 1
        else:
            Image = None

        done = 0
        failed = 0
        last_error = None
        for name in pending:
            stem, _ = os.path.splitext(name)
            status = {**base_status, "done": done, "failed": failed, "current": name, "error": last_error}
            write_caption_status(status_file, status)
            try:
                if model == "trigger":
                    description = ""
                else:
                    with Image.open(os.path.join(dataset_dir, name)) as img:
                        description = _florence_caption(img.convert("RGB"), captioner)
                text = _compose_caption(description, trigger_word, model)
                if not text:
                    raise RuntimeError("Caption rỗng")
                _atomic_write_text(os.path.join(dataset_dir, stem + ".txt"), text + "\n")
                done += 1
            except Exception as exc:
                failed += 1
                last_error = f"{name}: {str(exc).strip() or exc.__class__.__name__}"

        final_state = "completed" if done > 0 or failed == 0 else "failed"
        disposition = {
            "state": final_state,
            "model": model,
            "dataset_rel_path": dataset_rel_path,
            "total": total,
            "done": done,
            "skipped": skipped,
            "failed": failed,
            "current": None,
            "error": last_error if failed > 0 else (None if final_state == "completed" else "Không tạo được caption."),
            "pid": my_pid,
            "finished_at": time.time(),
        }
        write_caption_status(status_file, disposition)
        return 0 if final_state == "completed" else 1
    finally:
        if pid_file and _read_pid(pid_file) == my_pid:
            try:
                os.remove(pid_file)
            except OSError:
                pass


def main(argv=None):
    parser = argparse.ArgumentParser(description="ComfyColab Auto Caption worker")
    parser.add_argument("--worker", action="store_true")
    parser.add_argument("--status", action="store_true", help="In trạng thái job caption hiện tại (JSON)")
    parser.add_argument("--dataset-dir", default="")
    parser.add_argument("--dataset-rel-path", default="")
    parser.add_argument("--model", choices=list(CAPTION_MODELS), default="florence2")
    parser.add_argument("--trigger-word", default="")
    parser.add_argument("--overwrite", action="store_true", default=False)
    parser.add_argument("--status-file", default=DEFAULT_CAPTION_STATUS_FILE)
    parser.add_argument("--pid-file", default=DEFAULT_CAPTION_PID_FILE)
    args = parser.parse_args(argv)

    if args.status:
        print(json.dumps(read_caption_status(args.status_file), ensure_ascii=False))
        return 0
    if not args.worker:
        parser.error("chỉ hỗ trợ --worker hoặc --status")
    return run_caption_worker(
        dataset_dir=args.dataset_dir,
        dataset_rel_path=args.dataset_rel_path,
        model=args.model,
        trigger_word=args.trigger_word,
        overwrite=args.overwrite,
        status_file=args.status_file,
        pid_file=args.pid_file,
    )


if __name__ == "__main__":
    raise SystemExit(main())
