"""
Động cơ đồng bộ nền (Background Sync Daemons):
1. Đồng bộ 1 chiều tức thì Output -> Input để tái sử dụng hình ảnh/video làm đầu vào mà không tốn công upload.
2. Smart Live Backup Daemon cho Custom Nodes cài mới qua ComfyUI-Manager.
"""

import os
import signal
import sqlite3
import subprocess
import sys
import tempfile
import time
import shutil
import threading
from .config import (
    DEFAULT_COMFYREEL_LOCAL_DB_PATH,
    DEFAULT_COMFYUI_DIR,
    DEFAULT_DRIVE_DATA_DIR,
    DEFAULT_SERVER_PID_FILE,
    DEFAULT_SYNC_PID_FILE,
)
from .custom_nodes import _get_preferred_backup_path, create_compact_nodes_backup

_SYNC_STOP_EVENT = None
_SYNC_THREAD = None
_BACKUP_STOP_EVENT = None
_BACKUP_THREAD = None
_COMFYREEL_STOP_EVENT = None
_COMFYREEL_THREAD = None
_BACKUP_WRITE_LOCK = threading.Lock()
_COMFYREEL_SYNC_LOCK = threading.Lock()

def _stop_existing_event(ev):
    if ev is not None:
        ev.set()

def _is_pid_alive(pid):
    if pid is None or pid <= 0:
        return False
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    except OSError:
        return False

def _read_pid_file(pid_file):
    if not pid_file:
        return None
    try:
        with open(pid_file, "r", encoding="utf-8") as f:
            raw = f.read().strip()
        return int(raw) if raw else None
    except (OSError, ValueError):
        return None

def stop_sync_daemons(join_timeout=1.0):
    """Dừng các luồng sync/backup daemon đang chạy trong process hiện tại."""
    global _SYNC_THREAD, _BACKUP_THREAD, _COMFYREEL_THREAD
    _stop_existing_event(_SYNC_STOP_EVENT)
    _stop_existing_event(_BACKUP_STOP_EVENT)
    _stop_existing_event(_COMFYREEL_STOP_EVENT)
    for attr_name in ("_SYNC_THREAD", "_BACKUP_THREAD", "_COMFYREEL_THREAD"):
        t = globals().get(attr_name)
        if t is not None and t.is_alive():
            t.join(timeout=join_timeout)
        globals()[attr_name] = None

def start_output_to_input_sync_daemon(out_dir, in_dir, poll_interval=3.0):
    """
    Kích hoạt tiến trình đồng bộ 1 chiều hướng sự kiện từ Output sang Input thời gian thực.
    Tiết kiệm dung lượng, CPU và RPC Drive FUSE bằng stat(mtime_ns) + os.scandir.
    """
    global _SYNC_STOP_EVENT, _SYNC_THREAD
    _stop_existing_event(_SYNC_STOP_EVENT)
    stop_event = threading.Event()
    _SYNC_STOP_EVENT = stop_event
    wait_seconds = max(0.05, float(poll_interval))

    try:
        synced_files = {
            entry.name for entry in os.scandir(out_dir)
            if not entry.name.startswith('.') and entry.is_file()
        } if os.path.exists(out_dir) else set()
    except OSError:
        synced_files = set()

    def _sync_worker():
        pending_sizes = {}
        last_dir_mtime_ns = None
        while not stop_event.is_set():
            try:
                if os.path.exists(out_dir):
                    dir_mtime_ns = None
                    try:
                        dir_mtime_ns = os.stat(out_dir).st_mtime_ns
                    except OSError:
                        dir_mtime_ns = None

                    if pending_sizes or dir_mtime_ns is None or dir_mtime_ns != last_dir_mtime_ns:
                        last_dir_mtime_ns = dir_mtime_ns
                        current_names = set()
                        with os.scandir(out_dir) as it:
                            for entry in it:
                                f = entry.name
                                if f.startswith('.'):
                                    continue
                                current_names.add(f)
                                if f in synced_files:
                                    continue
                                try:
                                    if not entry.is_file():
                                        continue
                                    size_now = entry.stat().st_size
                                    if size_now <= 0:
                                        continue
                                    prev_size = pending_sizes.get(f)
                                    if prev_size is None or prev_size != size_now:
                                        pending_sizes[f] = size_now
                                        continue
                                    # Kích thước ổn định qua 2 chu kỳ -> copy an toàn
                                    pending_sizes.pop(f, None)
                                    dst_file = os.path.join(in_dir, f)
                                    if not os.path.exists(dst_file):
                                        shutil.copy2(entry.path, dst_file)
                                        print(f"\n\033[96m⚡️ [Live Sync] Đã tự động đồng bộ kết quả sang Input: {f}\033[0m")
                                    synced_files.add(f)
                                except OSError:
                                    pass
                        synced_files.intersection_update(current_names)
                        for stale in [k for k in pending_sizes if k not in current_names]:
                            pending_sizes.pop(stale, None)
            except Exception:
                pass
            stop_event.wait(wait_seconds)

    t = threading.Thread(target=_sync_worker, daemon=True)
    _SYNC_THREAD = t
    t.start()
    print("⚡️ Đã kích hoạt Động cơ Đồng bộ 1 Chiều Output -> Input Thời Gian Thực!")

def _wait_until_node_install_stable(local_nodes_dir, new_nodes, stop_event, max_wait_s=60):
    """Đợi git clone/install hoàn tất (không còn index.lock và số file ổn định) trước khi nén backup."""
    deadline = time.monotonic() + max_wait_s
    last_count = -1
    stable_ticks = 0
    excluded = {".git", "__pycache__", ".venv", "venv", "node_modules"}
    while time.monotonic() < deadline and not stop_event.is_set():
        locked = False
        file_count = 0
        for node in new_nodes:
            node_path = os.path.join(local_nodes_dir, node)
            if os.path.exists(os.path.join(node_path, ".git", "index.lock")):
                locked = True
                break
            for _, dirs, files in os.walk(node_path):
                dirs[:] = [d for d in dirs if d not in excluded]
                file_count += len(files)
        if not locked and file_count == last_count and file_count > 0:
            stable_ticks += 1
            if stable_ticks >= 2:
                return
        else:
            stable_ticks = 0
        last_count = file_count
        stop_event.wait(3.0)

def start_custom_nodes_backup_daemon(local_nodes_dir, backup_zip_path):
    """
    Tiến trình chạy ngầm phát hiện Custom Node mới cài đặt từ UI (ComfyUI-Manager)
    và tự động nén sao lưu lên Google Drive vĩnh viễn.
    """
    global _BACKUP_STOP_EVENT, _BACKUP_THREAD
    _stop_existing_event(_BACKUP_STOP_EVENT)
    stop_event = threading.Event()
    _BACKUP_STOP_EVENT = stop_event

    def _sync_worker():
        known_nodes = set(os.listdir(local_nodes_dir)) if os.path.exists(local_nodes_dir) else set()
        while not stop_event.is_set():
            try:
                if os.path.exists(local_nodes_dir):
                    current_local = {
                        d for d in os.listdir(local_nodes_dir)
                        if os.path.isdir(os.path.join(local_nodes_dir, d))
                        and not d.startswith(('.', '__'))
                        and not d.endswith(('.tmp', '.cache', '__pycache__'))
                    }
                    new_nodes = current_local - known_nodes
                    if new_nodes:
                        _wait_until_node_install_stable(local_nodes_dir, new_nodes, stop_event)
                        if stop_event.is_set():
                            break
                        with _BACKUP_WRITE_LOCK:
                            create_compact_nodes_backup(local_nodes_dir, backup_zip_path)
                        known_nodes = current_local
                        print(f"\n\033[92m[Smart Live Backup] Đã tự động lưu {len(new_nodes)} Custom Node mới ({', '.join(sorted(new_nodes))}) lên Google Drive vĩnh viễn!\033[0m")
            except Exception:
                pass
            stop_event.wait(15.0)

    t = threading.Thread(target=_sync_worker, daemon=True)
    _BACKUP_THREAD = t
    t.start()
    print("⚡️ Đã kích hoạt Smart Live Backup Daemon (Tự động sao lưu mọi node mới lên Drive)!")


def sync_comfyreel_sqlite_once(local_db_path, drive_db_path):
    """Sao lưu an toàn SQLite của ComfyReel từ NVMe /tmp sang Google Drive qua sqlite3.backup() + replace."""
    if not local_db_path or not drive_db_path or not os.path.isfile(local_db_path):
        return False

    drive_parent = os.path.dirname(os.path.abspath(drive_db_path))
    if drive_parent:
        os.makedirs(drive_parent, exist_ok=True)

    stage_dir = tempfile.mkdtemp(prefix="comfyreel_stage_")
    stage_db = os.path.join(stage_dir, "data.db")
    tmp_drive = f"{drive_db_path}.tmp"
    src_conn = None
    stage_conn = None
    try:
        with _COMFYREEL_SYNC_LOCK:
            src_conn = sqlite3.connect(local_db_path, timeout=5.0)
            stage_conn = sqlite3.connect(stage_db)
            src_conn.backup(stage_conn)
            stage_conn.commit()
            stage_conn.close()
            stage_conn = None
            src_conn.close()
            src_conn = None

            shutil.copy2(stage_db, tmp_drive)
            os.replace(tmp_drive, drive_db_path)
            return True
    except Exception:
        if os.path.exists(tmp_drive):
            try:
                os.remove(tmp_drive)
            except OSError:
                pass
        return False
    finally:
        for conn in (stage_conn, src_conn):
            if conn is not None:
                try:
                    conn.close()
                except Exception:
                    pass
        shutil.rmtree(stage_dir, ignore_errors=True)


def _sqlite_files_signature(local_db_path):
    """Theo dõi cả data.db, data.db-wal và data.db-shm để không bỏ sót ghi WAL."""
    sig = []
    for path in (local_db_path, local_db_path + "-wal", local_db_path + "-shm"):
        if path and os.path.isfile(path):
            try:
                st = os.stat(path)
                sig.append((st.st_mtime_ns, st.st_size))
            except OSError:
                sig.append(None)
        else:
            sig.append(None)
    return tuple(sig)


def start_comfyreel_sqlite_sync_daemon(
    local_db_path=DEFAULT_COMFYREEL_LOCAL_DB_PATH,
    drive_db_path=os.path.join(DEFAULT_DRIVE_DATA_DIR, "comfyreel", "data.db"),
    interval=30.0,
):
    """Đồng bộ định kỳ SQLite của ComfyReel từ /tmp về Drive (tránh lỗi WAL/lock trên Drive FUSE)."""
    global _COMFYREEL_STOP_EVENT, _COMFYREEL_THREAD
    _stop_existing_event(_COMFYREEL_STOP_EVENT)
    stop_event = threading.Event()
    _COMFYREEL_STOP_EVENT = stop_event

    def _sync_worker():
        last_sig = None
        wait_interval = max(0.05, float(interval))
        try:
            while not stop_event.is_set():
                try:
                    if os.path.isfile(local_db_path):
                        cur_sig = _sqlite_files_signature(local_db_path)
                        if cur_sig != last_sig:
                            if sync_comfyreel_sqlite_once(local_db_path, drive_db_path):
                                last_sig = cur_sig
                except Exception:
                    pass
                stop_event.wait(wait_interval)
        finally:
            try:
                if os.path.isfile(local_db_path):
                    sync_comfyreel_sqlite_once(local_db_path, drive_db_path)
            except Exception:
                pass

    t = threading.Thread(target=_sync_worker, daemon=True)
    _COMFYREEL_THREAD = t
    t.start()
    print("💾 Đã kích hoạt ComfyReel SQLite FUSE-Safe Sync Daemon (NVMe -> Drive)!")
    return t


def start_detached_sync_daemons(
    drive_path=DEFAULT_DRIVE_DATA_DIR,
    comfyui_dir=DEFAULT_COMFYUI_DIR,
    pid_file=DEFAULT_SERVER_PID_FILE,
    sync_pid_file=DEFAULT_SYNC_PID_FILE,
    log_file="/tmp/comfyui.log",
    sync_output_input=True,
    use_backup=True,
    sync_comfyreel=False,
):
    """Khởi chạy các daemon sync/backup trong một tiến trình nền tách rời (sống độc lập sau khi CLI thoát)."""
    if not sync_output_input and not use_backup and not sync_comfyreel:
        return None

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
        "sync-daemons",
        "--drive-path",
        drive_path,
        "--comfyui-dir",
        comfyui_dir,
        "--pid-file",
        pid_file,
        "--sync-pid-file",
        sync_pid_file,
        "--sync-output-input" if sync_output_input else "--no-sync-output-input",
        "--use-backup" if use_backup else "--no-use-backup",
        "--sync-comfyreel" if sync_comfyreel else "--no-sync-comfyreel",
    ]

    try:
        if log_file:
            log_parent = os.path.dirname(os.path.abspath(log_file))
            if log_parent:
                os.makedirs(log_parent, exist_ok=True)
            with open(log_file, "ab") as log_f:
                return subprocess.Popen(
                    cmd,
                    cwd=engine_dir,
                    env=env,
                    stdin=subprocess.DEVNULL,
                    stdout=log_f,
                    stderr=subprocess.STDOUT,
                    start_new_session=True,
                    close_fds=True,
                )
        return subprocess.Popen(
            cmd,
            cwd=engine_dir,
            env=env,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
            close_fds=True,
        )
    except Exception as e:
        print(f"⚠️ Không thể khởi chạy sync-daemons nền: {e}", file=sys.stderr, flush=True)
        return None


def run_sync_daemons(
    drive_path=DEFAULT_DRIVE_DATA_DIR,
    comfyui_dir=DEFAULT_COMFYUI_DIR,
    pid_file=DEFAULT_SERVER_PID_FILE,
    sync_pid_file=DEFAULT_SYNC_PID_FILE,
    sync_output_input=True,
    use_backup=True,
    poll_interval=2.0,
    sync_comfyreel=False,
    comfyreel_local_db=DEFAULT_COMFYREEL_LOCAL_DB_PATH,
    comfyreel_sync_interval=30.0,
):
    """Chạy Output -> Input sync và Smart Live Backup đồng thời theo dõi vòng đời ComfyUI server PID."""
    if not sync_output_input and not use_backup and not sync_comfyreel:
        return 0

    def _server_alive():
        return _is_pid_alive(_read_pid_file(pid_file))

    if not _server_alive():
        return 0

    my_pid = os.getpid()
    loop_stop = threading.Event()
    prev_handlers = {}
    if threading.current_thread() is threading.main_thread():
        def _handle_signal(_signum, _frame):
            loop_stop.set()

        for sig in (signal.SIGTERM, signal.SIGINT):
            try:
                prev_handlers[sig] = signal.getsignal(sig)
                signal.signal(sig, _handle_signal)
            except (ValueError, OSError):
                pass

    try:
        if sync_output_input:
            drive_in = os.path.join(drive_path, "input")
            drive_out = os.path.join(drive_path, "output")
            os.makedirs(drive_in, exist_ok=True)
            os.makedirs(drive_out, exist_ok=True)
            sync_interval = min(3.0, max(0.05, float(poll_interval))) if poll_interval else 3.0
            start_output_to_input_sync_daemon(drive_out, drive_in, poll_interval=sync_interval)

        if use_backup:
            custom_nodes_dir = os.path.join(comfyui_dir, "custom_nodes")
            backup_archive = _get_preferred_backup_path(os.path.join(drive_path, "backup"))
            start_custom_nodes_backup_daemon(custom_nodes_dir, backup_archive)

        if sync_comfyreel:
            drive_comfyreel_db = os.path.join(drive_path, "comfyreel", "data.db")
            start_comfyreel_sqlite_sync_daemon(
                local_db_path=comfyreel_local_db,
                drive_db_path=drive_comfyreel_db,
                interval=comfyreel_sync_interval,
            )

        if sync_pid_file:
            sync_parent = os.path.dirname(os.path.abspath(sync_pid_file))
            if sync_parent:
                os.makedirs(sync_parent, exist_ok=True)
            tmp_sync_pid = f"{sync_pid_file}.tmp.{my_pid}"
            with open(tmp_sync_pid, "w", encoding="utf-8") as f:
                f.write(f"{my_pid}\n")
                f.flush()
            os.replace(tmp_sync_pid, sync_pid_file)

        wait_step = max(0.05, float(poll_interval))
        while not loop_stop.is_set():
            if not _server_alive():
                break
            loop_stop.wait(wait_step)
    finally:
        stop_sync_daemons(join_timeout=1.0)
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
