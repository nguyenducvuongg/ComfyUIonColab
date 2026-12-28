"""
Lightweight HTTP telemetry agent (stdlib only) exposing `/health`, `/system_stats`, and `/queue`
over `127.0.0.1:<port>` for LoRA Training Studio (and auxiliary storage health inspection).
"""

import argparse
import glob
import json
import os
import subprocess
import sys
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs

from .config import (
    DEFAULT_CAPTION_STATUS_FILE,
    DEFAULT_DRIVE_DATA_DIR,
    DEFAULT_TRAINING_PID_FILE,
    DEFAULT_TRAINING_SYNC_PID_FILE,
)

DEFAULT_TELEMETRY_PORT = 8199
DEFAULT_TRAINING_STATUS_FILE = "/tmp/comfycolab_training_status.json"
DEFAULT_TELEMETRY_PID_FILE = "/tmp/comfycolab_telemetry.pid"
VALID_TRAINING_STATES = ("idle", "training", "syncing", "completed", "failed")
GPU_ACTIVE_THRESHOLD = 15.0
# Sau khi caption xong, GPU có thể còn bận vài giây; đừng báo nhầm là "training" trong cửa sổ này.
CAPTION_GPU_GRACE_SECONDS = 45.0

TRAINER_CMDLINE_PATTERNS = (
    "run.py",
    "flux_train_network.py",
    "sdxl_train_network.py",
    "train_network.py",
    "sd3_train_network.py",
    "accelerate",
)

STORAGE_HEALTH_CACHE_TTL_SECONDS = 180.0
_STORAGE_CACHE_LOCK = threading.Lock()
_STORAGE_HEALTH_CACHE = {}


def read_linux_meminfo_bytes(meminfo_path="/proc/meminfo"):
    """Đọc tổng RAM và RAM trống khả dụng từ `/proc/meminfo` (trả về (0, 0) ngoài Linux)."""
    if not os.path.isfile(meminfo_path):
        return 0, 0
    total_kb = 0
    avail_kb = 0
    free_kb = 0
    try:
        with open(meminfo_path, "r", encoding="utf-8") as f:
            for line in f:
                if line.startswith("MemTotal:"):
                    total_kb = int(line.split()[1])
                elif line.startswith("MemAvailable:"):
                    avail_kb = int(line.split()[1])
                elif line.startswith("MemFree:"):
                    free_kb = int(line.split()[1])
    except Exception:
        return 0, 0
    resolved_free_kb = avail_kb if avail_kb > 0 else free_kb
    return total_kb * 1024, resolved_free_kb * 1024


def query_nvidia_smi():
    """Truy vấn GPU name, VRAM total/used/free (bytes) và % GPU util qua `nvidia-smi`."""
    try:
        res = subprocess.run(
            [
                "nvidia-smi",
                "--query-gpu=name,memory.total,memory.used,memory.free,utilization.gpu",
                "--format=csv,noheader,nounits",
            ],
            capture_output=True,
            text=True,
            timeout=3,
            check=False,
        )
        if res.returncode != 0 or not res.stdout.strip():
            return None
        first_line = res.stdout.strip().splitlines()[0]
        parts = [p.strip() for p in first_line.split(",")]
        if len(parts) < 5:
            return None
        name = parts[0] or "Colab GPU"
        total_mb = float(parts[1])
        used_mb = float(parts[2])
        free_mb = float(parts[3])
        util_pct = float(parts[4])
        return {
            "name": name,
            "type": "cuda",
            "vram_total": int(total_mb * 1024 * 1024),
            "vram_used": int(used_mb * 1024 * 1024),
            "vram_free": int(free_mb * 1024 * 1024),
            "gpu_util_percent": max(0.0, min(100.0, util_pct)),
        }
    except Exception:
        return None


def detect_active_trainer_process(proc_root="/proc"):
    """Kiểm tra có tiến trình train LoRA đang chạy thực tế trên VM hay không."""
    if not os.path.isdir(proc_root):
        return None
    for cmd_path in glob.glob(os.path.join(proc_root, "[0-9]*", "cmdline")):
        try:
            with open(cmd_path, "rb") as f:
                raw = f.read(4096)
            if not raw:
                continue
            cmdline = raw.replace(b"\x00", b" ").decode("utf-8", errors="ignore")
            if "telemetry_agent" in cmdline or "sync_daemon" in cmdline or "training-sync-daemon" in cmdline:
                continue
            lower = cmdline.lower()
            for pat in TRAINER_CMDLINE_PATTERNS:
                if pat in lower and ("python" in lower or "accelerate" in lower or "train" in lower or "config" in lower):
                    return pat
        except OSError:
            continue
    return None


def collect_system_stats(data_dir=DEFAULT_DRIVE_DATA_DIR, gpu_info_override=None, force_refresh_storage=False):
    """Tổng hợp JSON theo đúng schema `/system_stats` của ComfyUI + storage health (cache TTL 180s)."""
    from .storage import inspect_storage_health

    ram_total, ram_free = read_linux_meminfo_bytes()
    gpu = gpu_info_override if gpu_info_override is not None else query_nvidia_smi()
    if gpu is None:
        gpu = {
            "name": "Colab GPU",
            "type": "cuda",
            "vram_total": 0,
            "vram_free": 0,
            "gpu_util_percent": 0.0,
        }
    cache_key = os.path.abspath(str(data_dir or ""))
    now_mono = time.monotonic()
    storage = None
    if not force_refresh_storage:
        with _STORAGE_CACHE_LOCK:
            cached = _STORAGE_HEALTH_CACHE.get(cache_key)
            if cached is not None and (now_mono - cached[0]) < STORAGE_HEALTH_CACHE_TTL_SECONDS:
                storage = dict(cached[1])
    if storage is None:
        storage = inspect_storage_health(data_dir=data_dir)
        with _STORAGE_CACHE_LOCK:
            _STORAGE_HEALTH_CACHE[cache_key] = (now_mono, dict(storage))
    return {
        "system": {
            "os": sys.platform,
            "ram_total": ram_total,
            "ram_free": ram_free,
        },
        "devices": [
            {
                "name": gpu.get("name", "Colab GPU"),
                "type": gpu.get("type", "cuda"),
                "vram_total": int(gpu.get("vram_total", 0)),
                "vram_free": int(gpu.get("vram_free", 0)),
            }
        ],
        "storage": storage,
    }


def _is_pid_file_alive(pid_file):
    if not pid_file:
        return False
    from .sync_daemon import _is_pid_alive, _read_pid_file

    return _is_pid_alive(_read_pid_file(pid_file))


def _is_sync_daemon_alive(sync_pid_file):
    return _is_pid_file_alive(sync_pid_file)


def _write_training_status_file(status_file, payload):
    if not status_file:
        return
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


def collect_queue_payload(
    status_file=DEFAULT_TRAINING_STATUS_FILE,
    engine="ai_toolkit",
    gpu_info_override=None,
    active_trainer_override=None,
    sync_pid_file=None,
    previous_active=False,
    persist=False,
    caption_status_file=DEFAULT_CAPTION_STATUS_FILE,
    trainer_pid_file=None,
):
    """Tổng hợp JSON `/queue` tương thích `TelemetryService` kèm `training_status` + `caption_status`."""
    status_data = {}
    if status_file and os.path.isfile(status_file):
        try:
            with open(status_file, "r", encoding="utf-8") as f:
                loaded = json.load(f)
                if isinstance(loaded, dict):
                    status_data = loaded
        except Exception:
            status_data = {}

    gpu = gpu_info_override if gpu_info_override is not None else query_nvidia_smi()
    gpu_util = float(gpu.get("gpu_util_percent", 0.0)) if gpu else 0.0
    trainer_proc = (
        active_trainer_override
        if active_trainer_override is not None
        else detect_active_trainer_process()
    )

    stored_state = str(status_data.get("state") or "idle").strip().lower()
    if stored_state not in VALID_TRAINING_STATES:
        stored_state = "idle"

    caption_data = {}
    if caption_status_file and os.path.isfile(caption_status_file):
        try:
            with open(caption_status_file, "r", encoding="utf-8") as f:
                loaded_caption = json.load(f)
                if isinstance(loaded_caption, dict):
                    caption_data = loaded_caption
        except Exception:
            caption_data = {}
    caption_state = str(caption_data.get("state") or "idle").strip().lower()
    if caption_state not in ("idle", "running", "completed", "failed"):
        caption_state = "idle"
    caption_running = caption_state == "running"
    caption_recent = False
    if caption_state == "completed":
        finished_at = caption_data.get("finished_at") or caption_data.get("updated_at") or 0
        try:
            caption_recent = float(finished_at) > 0 and (time.time() - float(finished_at)) < CAPTION_GPU_GRACE_SECONDS
        except (TypeError, ValueError):
            caption_recent = False

    # GPU đang bận vì caption cũng làm util >= 15%; đừng báo nhầm là đang train.
    trainer_pid_alive = (active_trainer_override is None) and _is_pid_file_alive(trainer_pid_file)
    active = bool(trainer_proc) or trainer_pid_alive or (
        gpu_util >= GPU_ACTIVE_THRESHOLD and not caption_running and not caption_recent
    )
    if active:
        state = "training"
    elif stored_state in ("failed", "completed"):
        state = stored_state
    elif stored_state in ("training", "syncing") or previous_active:
        state = "syncing" if _is_sync_daemon_alive(sync_pid_file) else "completed"
    else:
        state = stored_state

    active_job = status_data.get("active_job") or trainer_proc
    if persist and status_file and (
        state != stored_state
        or (active and trainer_proc and status_data.get("active_job") != trainer_proc)
    ):
        updated = dict(status_data)
        updated.update(
            {
                "state": state,
                "engine": updated.get("engine") or engine,
                "active_job": active_job,
                "step": int(updated.get("step") or 0),
                "total_steps": int(updated.get("total_steps") or 0),
                "last_exported_lora": updated.get("last_exported_lora"),
                "updated_at": time.time(),
            }
        )
        _write_training_status_file(status_file, updated)

    is_active_work = state in ("training", "syncing")
    training_status = {
        "state": state,
        "engine": status_data.get("engine") or engine,
        "active_job": active_job,
        "step": int(status_data.get("step") or 0),
        "total_steps": int(status_data.get("total_steps") or 0),
        "last_exported_lora": status_data.get("last_exported_lora"),
        "gpu_util_percent": gpu_util,
    }

    return {
        "queue_running": [training_status] if is_active_work else [],
        "queue_pending": [],
        "training_status": training_status,
        "caption_status": {
            "state": caption_state,
            "model": caption_data.get("model"),
            "dataset_rel_path": caption_data.get("dataset_rel_path"),
            "total": int(caption_data.get("total") or 0),
            "done": int(caption_data.get("done") or 0),
            "skipped": int(caption_data.get("skipped") or 0),
            "failed": int(caption_data.get("failed") or 0),
            "current": caption_data.get("current"),
            "error": caption_data.get("error"),
        },
    }


def create_telemetry_server(
    port=DEFAULT_TELEMETRY_PORT,
    mode="lora_training",
    engine="ai_toolkit",
    web_port=8188,
    data_dir=DEFAULT_DRIVE_DATA_DIR,
    status_file=DEFAULT_TRAINING_STATUS_FILE,
    sync_pid_file=DEFAULT_TRAINING_SYNC_PID_FILE,
    caption_status_file=DEFAULT_CAPTION_STATUS_FILE,
    trainer_pid_file=DEFAULT_TRAINING_PID_FILE,
):
    """Tạo instance `ThreadingHTTPServer` cho telemetry agent (dễ kiểm thử unit test)."""
    config = {
        "mode": mode,
        "engine": engine,
        "web_port": int(web_port),
        "data_dir": data_dir,
        "status_file": status_file,
        "sync_pid_file": sync_pid_file,
        "caption_status_file": caption_status_file,
        "trainer_pid_file": trainer_pid_file,
    }
    state_tracker = {"active": False}

    class TelemetryHandler(BaseHTTPRequestHandler):
        def log_message(self, format, *args):
            return

        def _write_json(self, status_code, payload):
            encoded = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(status_code)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(encoded)))
            self.end_headers()
            self.wfile.write(encoded)

        def do_GET(self):
            path, _, query = self.path.partition("?")
            if path == "/health":
                from .tunnel import check_port_open

                self._write_json(
                    200,
                    {
                        "ok": True,
                        "mode": config["mode"],
                        "engine": config["engine"],
                        "web_port": config["web_port"],
                        "web_ready": bool(check_port_open(config["web_port"])),
                    },
                )
            elif path == "/system_stats":
                params = parse_qs(query) if query else {}
                force_refresh = any(
                    v.lower() in ("1", "true", "yes")
                    for key in ("refresh_storage", "include_junk")
                    for v in params.get(key, [])
                )
                self._write_json(
                    200,
                    collect_system_stats(data_dir=config["data_dir"], force_refresh_storage=force_refresh),
                )
            elif path == "/queue":
                payload = collect_queue_payload(
                    status_file=config["status_file"],
                    engine=config["engine"],
                    sync_pid_file=config["sync_pid_file"],
                    previous_active=state_tracker["active"],
                    persist=True,
                    caption_status_file=config["caption_status_file"],
                    trainer_pid_file=config["trainer_pid_file"],
                )
                state_tracker["active"] = payload["training_status"]["state"] in ("training", "syncing")
                self._write_json(200, payload)
            else:
                self._write_json(404, {"error": "not found"})

    return ThreadingHTTPServer(("127.0.0.1", int(port)), TelemetryHandler)


def start_telemetry_agent_detached(
    port=DEFAULT_TELEMETRY_PORT,
    mode="lora_training",
    engine="ai_toolkit",
    web_port=8188,
    data_dir=DEFAULT_DRIVE_DATA_DIR,
    status_file=DEFAULT_TRAINING_STATUS_FILE,
    pid_file=DEFAULT_TELEMETRY_PID_FILE,
    log_file="/tmp/comfycolab_telemetry.log",
    sync_pid_file=DEFAULT_TRAINING_SYNC_PID_FILE,
    caption_status_file=DEFAULT_CAPTION_STATUS_FILE,
    trainer_pid_file=DEFAULT_TRAINING_PID_FILE,
):
    """Khởi chạy telemetry agent trong tiến trình tách rời và lưu PID."""
    from .sync_daemon import _is_pid_alive, _read_pid_file
    from .tunnel import check_port_open

    existing_pid = _read_pid_file(pid_file)
    if existing_pid and _is_pid_alive(existing_pid) and check_port_open(port):
        return existing_pid

    cmd = [
        sys.executable,
        "-u",
        "-m",
        "comfycolab.telemetry_agent",
        "--port",
        str(int(port)),
        "--mode",
        str(mode),
        "--engine",
        str(engine),
        "--web-port",
        str(int(web_port)),
        "--drive-path",
        str(data_dir),
        "--status-file",
        str(status_file),
        "--pid-file",
        str(pid_file),
        "--sync-pid-file",
        str(sync_pid_file),
        "--caption-status-file",
        str(caption_status_file),
        "--trainer-pid-file",
        str(trainer_pid_file),
    ]
    log_dir = os.path.dirname(os.path.abspath(log_file))
    if log_dir:
        os.makedirs(log_dir, exist_ok=True)
    with open(log_file, "ab") as log_handle:
        proc = subprocess.Popen(
            cmd,
            stdout=log_handle,
            stderr=subprocess.STDOUT,
            stdin=subprocess.DEVNULL,
            start_new_session=True,
            close_fds=True,
        )
    pid_dir = os.path.dirname(os.path.abspath(pid_file))
    if pid_dir:
        os.makedirs(pid_dir, exist_ok=True)
    with open(pid_file, "w", encoding="utf-8") as f:
        f.write(f"{proc.pid}\n")

    deadline = time.time() + 5.0
    while time.time() < deadline:
        if proc.poll() is not None or check_port_open(port):
            break
        time.sleep(0.1)
    return proc.pid


def main(argv=None):
    parser = argparse.ArgumentParser(description="ComfyColab Universal Telemetry Agent")
    parser.add_argument("--port", type=int, default=DEFAULT_TELEMETRY_PORT)
    parser.add_argument("--mode", default="lora_training")
    parser.add_argument("--engine", default="ai_toolkit")
    parser.add_argument("--web-port", type=int, default=8188)
    parser.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    parser.add_argument("--status-file", default=DEFAULT_TRAINING_STATUS_FILE)
    parser.add_argument("--pid-file", default=DEFAULT_TELEMETRY_PID_FILE)
    parser.add_argument("--sync-pid-file", default=DEFAULT_TRAINING_SYNC_PID_FILE)
    parser.add_argument("--caption-status-file", default=DEFAULT_CAPTION_STATUS_FILE)
    parser.add_argument("--trainer-pid-file", default=DEFAULT_TRAINING_PID_FILE)
    args = parser.parse_args(argv)

    pid_dir = os.path.dirname(os.path.abspath(args.pid_file))
    if pid_dir:
        os.makedirs(pid_dir, exist_ok=True)
    with open(args.pid_file, "w", encoding="utf-8") as f:
        f.write(f"{os.getpid()}\n")

    server = create_telemetry_server(
        port=args.port,
        mode=args.mode,
        engine=args.engine,
        web_port=args.web_port,
        data_dir=args.drive_path,
        status_file=args.status_file,
        sync_pid_file=args.sync_pid_file,
        caption_status_file=args.caption_status_file,
        trainer_pid_file=args.trainer_pid_file,
    )
    try:
        server.serve_forever(poll_interval=0.5)
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
