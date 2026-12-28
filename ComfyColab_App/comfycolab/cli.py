"""
CLI tiện ích cho ComfyColab:
- doctor: Kiểm tra nhanh môi trường hệ thống, GPU, công cụ nén/mạng, Drive.
- connect: Khởi chạy client kết nối local PC (nếu chạy trên máy cá nhân).
- serve-headless: Cài đặt và khởi chạy ComfyUI headless qua SSH.
- download: Tải mô hình đơn lẻ hoặc hàng loạt vào Google Drive.
"""

import argparse
import json
import os
import shutil
import sys

from .config import (
    DEFAULT_CAPTION_LOG_FILE,
    DEFAULT_CAPTION_PID_FILE,
    DEFAULT_CAPTION_STATUS_FILE,
    DEFAULT_COMFYUI_DIR,
    DEFAULT_DRIVE_DATA_DIR,
    DEFAULT_SERVER_PID_FILE,
    DEFAULT_SYNC_PID_FILE,
    DEFAULT_TRAINING_LOG_FILE,
    DEFAULT_TRAINING_PID_FILE,
    DEFAULT_TRAINING_SYNC_PID_FILE,
    DEFAULT_TAILSCALE_HOSTNAME,
)
from .environment import find_tcmalloc_path, get_pytorch_cuda_index_url
from .telemetry_agent import DEFAULT_TRAINING_STATUS_FILE


def run_doctor(data_dir=DEFAULT_DRIVE_DATA_DIR, include_storage=False):
    """Kiểm tra nhanh trạng thái môi trường và công cụ."""
    tools = ["git", "uv", "aria2c", "ffmpeg", "unzip", "zstd", "tar", "sshd", "tailscale", "tailscaled"]
    tool_status = {t: bool(shutil.which(t) or (t == "sshd" and os.path.exists("/usr/sbin/sshd"))) for t in tools}

    report = {
        "python": sys.version.split()[0],
        "cuda_index_url": get_pytorch_cuda_index_url(),
        "tcmalloc": find_tcmalloc_path() or "",
        "data_dir_exists": os.path.exists(data_dir),
        "tools": tool_status,
    }
    try:
        usage = shutil.disk_usage("/content" if os.path.exists("/content") else os.getcwd())
        report["local_disk_free_gb"] = round(usage.free / (1024 ** 3), 2)
    except Exception:
        pass
    if include_storage:
        from .storage import inspect_storage_health

        report["storage"] = inspect_storage_health(data_dir=data_dir)
    print(json.dumps(report, indent=2, ensure_ascii=False))
    return 0


def run_cleanup(parsed):
    """Dọn tệp rác và cache pip trên Drive/VM một cách an toàn."""
    from .storage import cleanup_junk_and_caches

    result = cleanup_junk_and_caches(data_dir=parsed.drive_path, dry_run=parsed.dry_run)
    print(json.dumps(result, ensure_ascii=False))
    return 0


def run_drive_fs(parsed):
    """Thực thi thao tác cây thư mục Drive qua ControlMaster."""
    from .drive_fs import run_drive_fs_cli

    return int(run_drive_fs_cli(parsed))


def run_serve_training(parsed):
    """Cài đặt và khởi chạy LoRA Training Studio headless."""
    from .training import launch_training_headless, prepare_training_session

    if getattr(parsed, "prepare_only", False):
        prepare_training_session(
            engine=parsed.engine,
            drive_path=parsed.drive_path,
            model_family=parsed.model_family,
            objective=parsed.objective,
            dataset_rel_path=parsed.dataset_rel_path,
            trigger_word=parsed.trigger_word,
            persist_hf_cache=parsed.persist_hf_cache,
            web_port=parsed.port,
            telemetry_port=parsed.telemetry_port,
            auto_stop_on_complete=parsed.auto_stop_on_complete,
            post_complete_grace_minutes=parsed.post_complete_grace_minutes,
        )
        return 0

    return int(
        launch_training_headless(
            engine=parsed.engine,
            drive_path=parsed.drive_path,
            port=parsed.port,
            telemetry_port=parsed.telemetry_port,
            enable_tailscale=parsed.enable_tailscale,
            tailscale_hostname=parsed.tailscale_hostname,
            persist_hf_cache=parsed.persist_hf_cache,
            detach=parsed.detach,
            model_family=parsed.model_family,
            objective=parsed.objective,
            dataset_rel_path=parsed.dataset_rel_path,
            trigger_word=parsed.trigger_word,
            auto_stop_on_complete=parsed.auto_stop_on_complete,
            post_complete_grace_minutes=parsed.post_complete_grace_minutes,
        )
    )


def run_prepare_training_cmd(parsed):
    """Quét lại Drive + môi trường training và in marker sẵn sàng (không khởi chạy trainer)."""
    if getattr(parsed, "print_marker", False):
        from .training import scan_training_workspace

        scan_training_workspace(
            engine=parsed.engine,
            drive_path=parsed.drive_path,
            dataset_rel_path=parsed.dataset_rel_path,
            web_port=parsed.port,
            telemetry_port=parsed.telemetry_port,
        )
        return 0

    from .training import prepare_training_session

    prepare_training_session(
        engine=parsed.engine,
        drive_path=parsed.drive_path,
        model_family=parsed.model_family,
        objective=parsed.objective,
        dataset_rel_path=parsed.dataset_rel_path,
        trigger_word=parsed.trigger_word,
        persist_hf_cache=parsed.persist_hf_cache,
        web_port=parsed.port,
        telemetry_port=parsed.telemetry_port,
    )
    return 0


def run_auto_caption_cmd(parsed):
    """Đọc yêu cầu caption (JSON qua stdin), validate dataset và tách worker Florence-2."""
    from .captioning import CaptionJobError, start_auto_caption

    raw = sys.stdin.read() if parsed.stdin_json else ""
    try:
        request = json.loads(raw) if raw.strip() else {}
    except ValueError:
        print(json.dumps({"ok": False, "error": "JSON yêu cầu không hợp lệ.", "code": "invalid_config"}), flush=True)
        return 2
    request.setdefault("model", parsed.model)
    try:
        result = start_auto_caption(
            request,
            drive_data_dir=parsed.drive_path,
            engine=parsed.engine,
            venv_python=parsed.venv_python or None,
            status_file=parsed.status_file,
            pid_file=parsed.pid_file,
            log_file=parsed.log_file,
        )
    except CaptionJobError as exc:
        print(json.dumps({"ok": False, "error": exc.message, "code": exc.code}, ensure_ascii=False), flush=True)
        return 2
    print(json.dumps(result, ensure_ascii=False), flush=True)
    return 0


def run_start_training_cmd(parsed):
    """Đọc yêu cầu train (JSON qua stdin), sinh config run và khởi chạy trainer."""
    from .training import TrainingJobError, launch_training_job

    raw = sys.stdin.read() if parsed.stdin_json else ""
    try:
        request = json.loads(raw) if raw.strip() else {}
    except ValueError:
        print(json.dumps({"ok": False, "error": "JSON yêu cầu không hợp lệ.", "code": "invalid_config"}), flush=True)
        return 2
    try:
        result = launch_training_job(
            request,
            drive_data_dir=parsed.drive_path,
            engine=parsed.engine,
            venv_python=parsed.venv_python or None,
            port=parsed.port,
            pid_file=parsed.pid_file,
            log_file=parsed.log_file,
            status_file=parsed.status_file,
        )
    except TrainingJobError as exc:
        print(json.dumps({"ok": False, "error": exc.message, "code": exc.code}, ensure_ascii=False), flush=True)
        return 2
    print(json.dumps(result, ensure_ascii=False), flush=True)
    return 0


def run_training_sync_daemon_cmd(parsed):
    """Chạy tiến trình nền đồng bộ checkpoint/LoRA training tách rời sang Drive."""
    from .training import run_training_sync_daemon

    return int(
        run_training_sync_daemon(
            local_output_dir=parsed.local_output,
            drive_runs_dir=parsed.runs_dir,
            drive_loras_dir=parsed.loras_dir,
            status_file=parsed.status_file,
            engine=parsed.engine,
            pid_file=parsed.pid_file,
            sync_pid_file=parsed.sync_pid_file,
            poll_interval=parsed.interval,
        )
    )


def run_serve_headless(parsed):
    """Chạy thiết lập và khởi động ComfyUI ở chế độ headless."""
    import comfycolab

    return int(
        comfycolab.launch_headless(
            connect_drive=True,
            drive_path=parsed.drive_path,
            use_backup=parsed.use_backup,
            update_nodes=parsed.update_nodes,
            install_video_nodes=parsed.install_video_nodes,
            sync_output_input=parsed.sync_output_input,
            install_comfyreel=parsed.install_comfyreel,
            enable_tailscale=parsed.enable_tailscale,
            tailscale_hostname=parsed.tailscale_hostname,
            enable_sageattention=parsed.enable_sageattention,
            port=parsed.port,
            detach=parsed.detach,
            extra_args=parsed.extra_args,
            comfyui_dir=parsed.comfyui_dir,
        )
    )


def run_sync_daemons_cmd(parsed):
    """Chạy Output -> Input sync và Smart Live Backup trong tiến trình tách rời."""
    from .sync_daemon import run_sync_daemons

    return int(
        run_sync_daemons(
            drive_path=parsed.drive_path,
            comfyui_dir=parsed.comfyui_dir,
            pid_file=parsed.pid_file,
            sync_pid_file=parsed.sync_pid_file,
            sync_output_input=parsed.sync_output_input,
            use_backup=parsed.use_backup,
            poll_interval=parsed.poll_interval,
            sync_comfyreel=parsed.sync_comfyreel,
        )
    )


def run_download(parsed):
    """Tải mô hình đơn lẻ hoặc theo danh sách hàng loạt vào Drive."""
    from . import downloader

    civitai_key, hf_token = downloader.load_or_save_tokens(parsed.drive_path)
    if parsed.batch_file:
        if not os.path.isfile(parsed.batch_file):
            print(f"Batch file not found: {parsed.batch_file}", file=sys.stderr)
            return 1
        with open(parsed.batch_file, "r", encoding="utf-8") as f:
            text_content = f.read()
        ok = downloader.process_batch_text(
            text_content,
            parsed.drive_path,
            civitai_key,
            hf_token,
            parsed.skip_existing,
        )
        return 0 if ok else 1

    if parsed.url:
        ok = downloader.download_model_file(
            parsed.url,
            parsed.folder,
            custom_name=parsed.filename,
            base_dir=parsed.drive_path,
            civitai_key=civitai_key,
            hf_token=hf_token,
            skip_existing=parsed.skip_existing,
        )
        return 0 if ok else 1

    print("Error: either --url or --batch-file is required.", file=sys.stderr)
    return 2


def main(argv=None):
    parser = argparse.ArgumentParser(prog="comfycolab", description="ComfyColab Ultra CLI")
    sub = parser.add_subparsers(dest="command", required=True)

    doc_p = sub.add_parser("doctor", help="Kiểm tra trạng thái hệ thống & công cụ")
    doc_p.add_argument("--data-dir", default=DEFAULT_DRIVE_DATA_DIR)
    doc_p.add_argument("--storage", action="store_true", dest="include_storage", default=False)

    cleanup_p = sub.add_parser("cleanup", help="Dọn tệp rác và cache pip trên Drive/VM")
    cleanup_p.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    cleanup_p.add_argument("--dry-run", action="store_true", dest="dry_run", default=False)

    dfs_p = sub.add_parser("drive-fs", help="Thao tác cây thư mục Google Drive qua JSON/stream")
    dfs_sub = dfs_p.add_subparsers(dest="fs_action", required=True)

    dfs_list = dfs_sub.add_parser("list")
    dfs_list.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    dfs_list.add_argument("--path", default="")
    dfs_list.add_argument("--search", default="")

    dfs_mkdir = dfs_sub.add_parser("mkdir")
    dfs_mkdir.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    dfs_mkdir.add_argument("--path", required=True)

    dfs_rename = dfs_sub.add_parser("rename")
    dfs_rename.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    dfs_rename.add_argument("--path", required=True)
    dfs_rename.add_argument("--new-name", required=True)

    dfs_move = dfs_sub.add_parser("move")
    dfs_move.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    dfs_move.add_argument("--path", required=True)
    dfs_move.add_argument("--dest-dir", default="")

    dfs_delete = dfs_sub.add_parser("delete")
    dfs_delete.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    dfs_delete.add_argument("--path", required=True)
    dfs_delete.add_argument("--recursive", action="store_true", default=False)

    dfs_preview = dfs_sub.add_parser("preview")
    dfs_preview.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    dfs_preview.add_argument("--path", required=True)
    dfs_preview.add_argument("--max-bytes", type=int, default=131072)
    dfs_preview.add_argument("--thumb-size", type=int, default=512)

    dfs_write = dfs_sub.add_parser("write-text")
    dfs_write.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    dfs_write.add_argument("--path", required=True)

    dfs_raw = dfs_sub.add_parser("read-raw")
    dfs_raw.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    dfs_raw.add_argument("--path", required=True)

    dfs_tar = dfs_sub.add_parser("receive-tar")
    dfs_tar.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    dfs_tar.add_argument("--dest", default="")

    train_p = sub.add_parser("serve-training", help="Cài đặt và chạy LoRA Training Studio headless")
    train_p.add_argument("--engine", choices=["ai_toolkit", "kohya_ss"], default="ai_toolkit")
    train_p.add_argument("--model-family", default="flux")
    train_p.add_argument("--objective", default="character_consistency")
    train_p.add_argument("--dataset-rel-path", default="training/datasets")
    train_p.add_argument("--trigger-word", default="")
    train_p.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    train_p.add_argument("--port", type=int, default=8188)
    train_p.add_argument("--telemetry-port", type=int, default=8199)
    train_p.add_argument("--persist-hf-cache", action="store_true", dest="persist_hf_cache", default=True)
    train_p.add_argument("--no-persist-hf-cache", action="store_false", dest="persist_hf_cache")
    train_p.add_argument("--enable-tailscale", action="store_true", dest="enable_tailscale", default=False)
    train_p.add_argument("--no-enable-tailscale", action="store_false", dest="enable_tailscale")
    train_p.add_argument("--tailscale-hostname", default=DEFAULT_TAILSCALE_HOSTNAME)
    train_p.add_argument("--auto-stop-on-complete", action="store_true", dest="auto_stop_on_complete", default=True)
    train_p.add_argument("--no-auto-stop-on-complete", action="store_false", dest="auto_stop_on_complete")
    train_p.add_argument("--post-complete-grace-minutes", type=int, default=5)
    train_p.add_argument("--detach", action="store_true", dest="detach", default=False)
    train_p.add_argument("--no-detach", action="store_false", dest="detach")
    train_p.add_argument("--prepare-only", action="store_true", dest="prepare_only", default=False)

    prep_p = sub.add_parser("prepare-training", help="Chuẩn bị môi trường LoRA training (không khởi chạy trainer)")
    prep_p.add_argument("--engine", choices=["ai_toolkit", "kohya_ss"], default="ai_toolkit")
    prep_p.add_argument("--model-family", default="flux")
    prep_p.add_argument("--objective", default="character_consistency")
    prep_p.add_argument("--dataset-rel-path", default="training/datasets")
    prep_p.add_argument("--trigger-word", default="")
    prep_p.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    prep_p.add_argument("--port", type=int, default=8188)
    prep_p.add_argument("--telemetry-port", type=int, default=8199)
    prep_p.add_argument("--persist-hf-cache", action="store_true", dest="persist_hf_cache", default=True)
    prep_p.add_argument("--no-persist-hf-cache", action="store_false", dest="persist_hf_cache")
    prep_p.add_argument("--print-marker", action="store_true", dest="print_marker", default=False)

    start_p = sub.add_parser("start-training", help="Sinh config run và khởi chạy trainer theo tham số người dùng chọn")
    start_p.add_argument("--stdin-json", action="store_true", dest="stdin_json", default=False)
    start_p.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    start_p.add_argument("--engine", choices=["ai_toolkit", "kohya_ss"], default="ai_toolkit")
    start_p.add_argument("--port", type=int, default=8188)
    start_p.add_argument("--venv-python", default="")
    start_p.add_argument("--pid-file", default=DEFAULT_TRAINING_PID_FILE)
    start_p.add_argument("--log-file", default=DEFAULT_TRAINING_LOG_FILE)
    start_p.add_argument("--status-file", default=DEFAULT_TRAINING_STATUS_FILE)

    cap_p = sub.add_parser("auto-caption", help="Tạo caption .txt tự động cho ảnh dataset (Florence-2 hoặc trigger-only)")
    cap_p.add_argument("--stdin-json", action="store_true", dest="stdin_json", default=False)
    cap_p.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    cap_p.add_argument("--engine", choices=["ai_toolkit", "kohya_ss"], default="ai_toolkit")
    cap_p.add_argument("--model", choices=["florence2", "trigger"], default="florence2")
    cap_p.add_argument("--venv-python", default="")
    cap_p.add_argument("--status-file", default=DEFAULT_CAPTION_STATUS_FILE)
    cap_p.add_argument("--pid-file", default=DEFAULT_CAPTION_PID_FILE)
    cap_p.add_argument("--log-file", default=DEFAULT_CAPTION_LOG_FILE)

    tsync_p = sub.add_parser("training-sync-daemon", help="Chạy nền đồng bộ output LoRA training sang Drive")
    tsync_p.add_argument("--local-output", required=True)
    tsync_p.add_argument("--runs-dir", required=True)
    tsync_p.add_argument("--loras-dir", required=True)
    tsync_p.add_argument("--status-file", default=DEFAULT_TRAINING_STATUS_FILE)
    tsync_p.add_argument("--engine", choices=["ai_toolkit", "kohya_ss"], default="ai_toolkit")
    tsync_p.add_argument("--pid-file", default=DEFAULT_SERVER_PID_FILE)
    tsync_p.add_argument("--sync-pid-file", default=DEFAULT_TRAINING_SYNC_PID_FILE)
    tsync_p.add_argument("--interval", type=float, default=15.0)

    conn_p = sub.add_parser("connect", help="Kết nối từ máy cá nhân tới Colab qua SSH-Tailscale")
    conn_p.add_argument("args", nargs=argparse.REMAINDER)

    serve_p = sub.add_parser("serve-headless", help="Cài đặt và chạy ComfyUI ở chế độ headless")
    serve_p.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    serve_p.add_argument("--comfyui-dir", default=DEFAULT_COMFYUI_DIR)
    serve_p.add_argument("--port", type=int, default=8188)
    serve_p.add_argument("--update-nodes", action="store_true", dest="update_nodes", default=True)
    serve_p.add_argument("--no-update-nodes", action="store_false", dest="update_nodes")
    serve_p.add_argument("--install-video-nodes", action="store_true", dest="install_video_nodes", default=True)
    serve_p.add_argument("--no-install-video-nodes", action="store_false", dest="install_video_nodes")
    serve_p.add_argument("--use-backup", action="store_true", dest="use_backup", default=True)
    serve_p.add_argument("--no-backup", action="store_false", dest="use_backup")
    serve_p.add_argument("--sync-output-input", action="store_true", dest="sync_output_input", default=True)
    serve_p.add_argument("--no-sync-output-input", action="store_false", dest="sync_output_input")
    serve_p.add_argument("--install-comfyreel", action="store_true", dest="install_comfyreel", default=False)
    serve_p.add_argument("--no-install-comfyreel", action="store_false", dest="install_comfyreel")
    serve_p.add_argument("--enable-tailscale", action="store_true", dest="enable_tailscale", default=False)
    serve_p.add_argument("--no-enable-tailscale", action="store_false", dest="enable_tailscale")
    serve_p.add_argument("--enable-sageattention", action="store_true", dest="enable_sageattention", default=True)
    serve_p.add_argument("--no-enable-sageattention", action="store_false", dest="enable_sageattention")
    serve_p.add_argument("--tailscale-hostname", default=DEFAULT_TAILSCALE_HOSTNAME)
    serve_p.add_argument("--detach", action="store_true", dest="detach", default=False)
    serve_p.add_argument("--no-detach", action="store_false", dest="detach")
    serve_p.add_argument("--extra-args", default="--preview-method auto --enable-cors-header")

    dl_p = sub.add_parser("download", help="Tải mô hình đơn lẻ hoặc hàng loạt vào Google Drive")
    dl_p.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    dl_p.add_argument("--url", default="")
    dl_p.add_argument("--folder", default="checkpoints")
    dl_p.add_argument("--filename", default="")
    dl_p.add_argument("--batch-file", default="")
    dl_p.add_argument("--skip-existing", action="store_true", dest="skip_existing", default=True)
    dl_p.add_argument("--no-skip-existing", action="store_false", dest="skip_existing")

    sync_p = sub.add_parser("sync-daemons", help="Chạy nền Output -> Input sync và Smart Live Backup")
    sync_p.add_argument("--drive-path", default=DEFAULT_DRIVE_DATA_DIR)
    sync_p.add_argument("--comfyui-dir", default=DEFAULT_COMFYUI_DIR)
    sync_p.add_argument("--pid-file", default=DEFAULT_SERVER_PID_FILE)
    sync_p.add_argument("--sync-pid-file", default=DEFAULT_SYNC_PID_FILE)
    sync_p.add_argument("--sync-output-input", action="store_true", dest="sync_output_input", default=True)
    sync_p.add_argument("--no-sync-output-input", action="store_false", dest="sync_output_input")
    sync_p.add_argument("--use-backup", action="store_true", dest="use_backup", default=True)
    sync_p.add_argument("--no-use-backup", "--no-backup", action="store_false", dest="use_backup")
    sync_p.add_argument("--sync-comfyreel", action="store_true", dest="sync_comfyreel", default=False)
    sync_p.add_argument("--no-sync-comfyreel", action="store_false", dest="sync_comfyreel")
    sync_p.add_argument("--poll-interval", type=float, default=2.0)

    if argv is None:
        argv = sys.argv[1:]
    normalized_argv = []
    idx = 0
    while idx < len(argv):
        if argv[idx] == "--extra-args" and idx + 1 < len(argv):
            normalized_argv.append(f"--extra-args={argv[idx + 1]}")
            idx += 2
        else:
            normalized_argv.append(argv[idx])
            idx += 1

    parsed = parser.parse_args(normalized_argv)
    if parsed.command == "doctor":
        return run_doctor(parsed.data_dir, include_storage=parsed.include_storage)
    if parsed.command == "cleanup":
        return run_cleanup(parsed)
    if parsed.command == "drive-fs":
        return run_drive_fs(parsed)
    if parsed.command == "serve-training":
        return run_serve_training(parsed)
    if parsed.command == "prepare-training":
        return run_prepare_training_cmd(parsed)
    if parsed.command == "start-training":
        return run_start_training_cmd(parsed)
    if parsed.command == "auto-caption":
        return run_auto_caption_cmd(parsed)
    if parsed.command == "connect":
        from scripts.local_connect import main as connect_main
        return connect_main(parsed.args)
    if parsed.command == "serve-headless":
        return run_serve_headless(parsed)
    if parsed.command == "download":
        return run_download(parsed)
    if parsed.command == "sync-daemons":
        return run_sync_daemons_cmd(parsed)
    if parsed.command == "training-sync-daemon":
        return run_training_sync_daemon_cmd(parsed)
    return 0
