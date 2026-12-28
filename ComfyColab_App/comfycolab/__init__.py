"""
ComfyColab Core Engine Package
Tối ưu và nâng cấp toàn diện cho việc chạy ComfyUI và tải mô hình trên Google Colab.
"""

import os
import sys
from .config import (
    DEFAULT_COMFYREEL_LOCAL_DB_PATH,
    DEFAULT_COMFYUI_DIR,
    DEFAULT_DRIVE_DATA_DIR,
    DEFAULT_LOCAL_DATA_DIR,
    DEFAULT_SERVER_PID_FILE,
    DEFAULT_SSH_PORT,
    DEFAULT_SYNC_PID_FILE,
    DEFAULT_TAILSCALE_HOSTNAME,
)
from .environment import (
    setup_timezone,
    mount_google_drive,
    install_system_dependencies,
    clone_or_update_comfyui,
    install_comfyui_requirements,
    verify_pytorch_cuda,
    ensure_transformers_compatibility,
    enable_tcmalloc
)
from .storage import (
    setup_model_symlinks,
    setup_io_directories,
    setup_user_and_workflows,
    validate_and_heal_symlinks
)
from .patches import apply_all_patches
from .custom_nodes import (
    restore_custom_nodes_backup,
    setup_all_custom_nodes,
    ensure_pixaroma_latest,
    create_compact_nodes_backup,
    install_comfyreel_if_enabled,
    install_custom_nodes_requirements
)
from .sync_daemon import (
    start_output_to_input_sync_daemon,
    start_custom_nodes_backup_daemon,
    start_comfyreel_sqlite_sync_daemon,
    start_detached_sync_daemons,
)
from .tunnel import run_comfyui
from .downloader import (
    scan_model_folders,
    load_or_save_tokens,
    download_model_file,
    process_batch_text,
    normalize_folder_name
)

# Biến lưu trạng thái thư mục dữ liệu hiện tại
ACTIVE_DATA_DIR = DEFAULT_DRIVE_DATA_DIR

def launch_setup(
    connect_drive=True,
    drive_path=DEFAULT_DRIVE_DATA_DIR,
    use_backup=True,
    update_nodes=True,
    install_video_nodes=True,
    force_reinstall=False,
    comfyui_dir=DEFAULT_COMFYUI_DIR,
    sync_output_input=True,
    start_sync_daemons_in_process=True,
    install_comfyreel=False,
    enable_sageattention=True,
):
    """
    Hàm khởi chạy toàn bộ quy trình thiết lập môi trường, Google Drive,
    cập nhật ComfyUI, khôi phục Custom Nodes và kích hoạt Live Sync Daemons.
    """
    global ACTIVE_DATA_DIR
    print("=" * 65)
    print("🚀 BẮT ĐẦU THIẾT LẬP COMFYUI TRÊN GOOGLE COLAB (COMFYCOLAB ULTRA)")
    print("=" * 65)

    # 1. Mount Google Drive
    print("[COMFYCOLAB_STAGE:DRIVE_CHECK]", flush=True)
    ACTIVE_DATA_DIR = mount_google_drive(connect_drive, drive_path)

    # 2. Clone / Cập nhật ComfyUI Core song song với cài đặt công cụ hệ thống
    print("[COMFYCOLAB_STAGE:COMFY_CORE]", flush=True)
    from concurrent.futures import ThreadPoolExecutor

    with ThreadPoolExecutor(max_workers=2) as pool:
        core_future = pool.submit(clone_or_update_comfyui, comfyui_dir)
        sys_future = pool.submit(install_system_dependencies)
        core_future.result()
        sys_future.result()

    # 3. Cài đặt requirements lõi của ComfyUI
    install_comfyui_requirements(comfyui_dir, enable_sageattention=enable_sageattention)

    # 4. Thiết lập Symlink thư mục Models trên Drive
    print("[COMFYCOLAB_STAGE:SYMLINKS]", flush=True)
    print("\n[4/10] 📁 Thiết lập liên kết Symlinks Google Drive cho 38 danh mục Model AI...")
    setup_model_symlinks(ACTIVE_DATA_DIR, comfyui_dir)

    # 5. Cấu hình cấu trúc phẳng cho Input/Output và Workflows
    print("\n[5/10] 🔄 Cấu hình lưu trữ phẳng (Flat Storage) cho Input/Output & Workflows...")
    drive_in, drive_out = setup_io_directories(ACTIVE_DATA_DIR, comfyui_dir)
    drive_wf = setup_user_and_workflows(ACTIVE_DATA_DIR, comfyui_dir)

    # Kích hoạt daemon đồng bộ 1 chiều Output -> Input
    if sync_output_input and start_sync_daemons_in_process:
        start_output_to_input_sync_daemon(drive_out, drive_in)

    # Áp dụng bản vá hệ thống lõi
    print("[COMFYCOLAB_STAGE:PATCHES]", flush=True)
    apply_all_patches(comfyui_dir)

    # 6. Khôi phục Custom Nodes từ bản sao lưu
    print("[COMFYCOLAB_STAGE:CUSTOM_NODES]", flush=True)
    custom_nodes_dir = os.path.join(comfyui_dir, "custom_nodes")
    restored, backup_archive = restore_custom_nodes_backup(ACTIVE_DATA_DIR, custom_nodes_dir, force_reinstall)
    manifest_path = os.path.join(os.path.dirname(backup_archive), "custom_nodes_manifest.json") if backup_archive else None

    # Đồng bộ / cài đặt các Custom Nodes chính thống
    has_new_nodes = setup_all_custom_nodes(
        custom_nodes_dir,
        update_nodes=update_nodes,
        install_video_nodes=install_video_nodes,
        drive_default_workflows=drive_wf,
        manifest_path=manifest_path,
    )

    # 7. Cập nhật / tạo bản sao lưu Smart Live Backup
    print("\n[7/10] 💾 Kiểm tra và đồng bộ bản sao lưu Custom Nodes...")
    if use_backup and (not restored or has_new_nodes or force_reinstall or not os.path.exists(backup_archive)):
        print("  💾 Đang nén và cập nhật bản sao lưu Custom Nodes siêu tốc lên Drive...")
        create_compact_nodes_backup(custom_nodes_dir, backup_archive)
    else:
        print("  ✅ Bản sao lưu Custom Nodes trên Google Drive đã ở trạng thái mới nhất.")

    # Kích hoạt daemon Smart Live Backup cho Custom Nodes
    if use_backup and start_sync_daemons_in_process:
        start_custom_nodes_backup_daemon(custom_nodes_dir, backup_archive)

    # Tùy chọn cài đặt ComfyReel (opt-in) kèm vá FUSE-Safe SQLite & đồng bộ về Drive
    if install_comfyreel:
        install_comfyreel_if_enabled(
            comfyui_dir=comfyui_dir,
            drive_data_dir=ACTIVE_DATA_DIR,
            enabled=True,
            update_nodes=update_nodes,
            local_db_path=DEFAULT_COMFYREEL_LOCAL_DB_PATH,
        )
        if start_sync_daemons_in_process:
            start_comfyreel_sqlite_sync_daemon(
                local_db_path=DEFAULT_COMFYREEL_LOCAL_DB_PATH,
                drive_db_path=os.path.join(ACTIVE_DATA_DIR, "comfyreel", "data.db"),
            )

    # 8. Cài đặt dependencies cho Custom Nodes & SeedVR2
    install_custom_nodes_requirements(custom_nodes_dir)

    # 9 & 10. Kiểm tra PyTorch CUDA & Transformers
    verify_pytorch_cuda()
    ensure_transformers_compatibility()

    print("\n" + "=" * 65)
    print("🎉 HOÀN TẤT THIẾT LẬP! HÃY CHẠY BƯỚC 2 ĐỂ KHỞI ĐỘNG COMFYUI.")
    print("=" * 65 + "\n")

def start_comfyui_and_tunnel(
    method="Colab-Proxy",
    port=8188,
    tailscale_auth_key="",
    tailscale_hostname=DEFAULT_TAILSCALE_HOSTNAME,
    ssh_public_key="",
    ssh_port=DEFAULT_SSH_PORT,
    local_only_bind=True,
    extra_args="--preview-method auto --enable-cors-header",
    comfyui_dir=DEFAULT_COMFYUI_DIR,
    detach=False,
    pid_file=DEFAULT_SERVER_PID_FILE,
    log_file="/tmp/comfyui.log",
    sync_pixaroma=True,
):
    """
    Kích hoạt TCMalloc, khởi chạy đường truyền Tunnel (Colab-Proxy, SSH-Tailscale, Cloudflare, hoặc None) và ComfyUI Server.
    """
    global ACTIVE_DATA_DIR
    enable_tcmalloc()

    active_dir = ACTIVE_DATA_DIR
    if not active_dir or not os.path.exists(active_dir):
        if os.path.exists("/content/drive/MyDrive/ComfyUI_Data"):
            active_dir = "/content/drive/MyDrive/ComfyUI_Data"
        else:
            active_dir = DEFAULT_LOCAL_DATA_DIR

    return run_comfyui(
        method=method,
        port=port,
        tailscale_auth_key=tailscale_auth_key,
        tailscale_hostname=tailscale_hostname,
        ssh_public_key=ssh_public_key,
        ssh_port=ssh_port,
        local_only_bind=local_only_bind,
        extra_args=extra_args,
        data_dir=active_dir,
        comfyui_dir=comfyui_dir,
        detach=detach,
        pid_file=pid_file,
        log_file=log_file,
        sync_pixaroma=sync_pixaroma,
    )


def launch_and_run(
    connect_drive=True,
    drive_path=DEFAULT_DRIVE_DATA_DIR,
    use_backup=True,
    update_nodes=True,
    install_video_nodes=True,
    force_reinstall=False,
    method="Tailscale",
    port=8188,
    tailscale_auth_key="",
    tailscale_hostname=DEFAULT_TAILSCALE_HOSTNAME,
    ssh_public_key="",
    ssh_port=DEFAULT_SSH_PORT,
    local_only_bind=True,
    extra_args="--preview-method auto --enable-cors-header",
    comfyui_dir=DEFAULT_COMFYUI_DIR,
    install_comfyreel=False,
):
    """Hàm 1-click gộp toàn bộ bước cài đặt môi trường và khởi chạy ComfyUI + đường truyền."""
    launch_setup(
        connect_drive=connect_drive,
        drive_path=drive_path,
        use_backup=use_backup,
        update_nodes=update_nodes,
        install_video_nodes=install_video_nodes,
        force_reinstall=force_reinstall,
        comfyui_dir=comfyui_dir,
        install_comfyreel=install_comfyreel,
    )
    start_comfyui_and_tunnel(
        method=method,
        port=port,
        tailscale_auth_key=tailscale_auth_key,
        tailscale_hostname=tailscale_hostname,
        ssh_public_key=ssh_public_key,
        ssh_port=ssh_port,
        local_only_bind=local_only_bind,
        extra_args=extra_args,
        comfyui_dir=comfyui_dir,
        sync_pixaroma=False,
    )


def launch_headless(
    connect_drive=True,
    drive_path=DEFAULT_DRIVE_DATA_DIR,
    use_backup=True,
    update_nodes=True,
    install_video_nodes=True,
    force_reinstall=False,
    sync_output_input=True,
    install_comfyreel=False,
    enable_tailscale=False,
    tailscale_hostname=DEFAULT_TAILSCALE_HOSTNAME,
    enable_sageattention=True,
    port=8188,
    detach=True,
    extra_args="--preview-method auto --enable-cors-header",
    comfyui_dir=DEFAULT_COMFYUI_DIR,
    pid_file=DEFAULT_SERVER_PID_FILE,
    log_file="/tmp/comfyui.log",
    sync_pid_file=DEFAULT_SYNC_PID_FILE,
) -> int:
    """Cài đặt môi trường và khởi chạy ComfyUI ở chế độ headless (không tunnel ngoài) qua SSH."""
    launch_setup(
        connect_drive=connect_drive,
        drive_path=drive_path,
        use_backup=use_backup,
        update_nodes=update_nodes,
        install_video_nodes=install_video_nodes,
        force_reinstall=force_reinstall,
        comfyui_dir=comfyui_dir,
        sync_output_input=sync_output_input,
        start_sync_daemons_in_process=not detach,
        install_comfyreel=install_comfyreel,
        enable_sageattention=enable_sageattention,
    )
    print("[COMFYCOLAB_STAGE:LAUNCHING]", flush=True)
    try:
        from .training import write_session_metadata

        write_session_metadata(
            mode="comfyui",
            engine=None,
            web_port=port,
            drive_path=drive_path,
        )
        print("[COMFYCOLAB_SESSION_META:mode=comfyui]", flush=True)
    except Exception:
        pass
    rc = start_comfyui_and_tunnel(
        method="None",
        port=port,
        local_only_bind=True,
        extra_args=extra_args,
        comfyui_dir=comfyui_dir,
        detach=detach,
        pid_file=pid_file,
        log_file=log_file,
        sync_pixaroma=False,
    )
    code = 0 if rc is None else int(rc)
    if code == 0 and (sync_output_input or use_backup or install_comfyreel or enable_tailscale):
        resolved_data_dir = (
            drive_path
            if os.path.exists(drive_path)
            else (ACTIVE_DATA_DIR if (ACTIVE_DATA_DIR and os.path.exists(ACTIVE_DATA_DIR)) else drive_path)
        )
        if enable_tailscale:
            try:
                from .ssh_tunnel import start_tailscale_serve_only

                start_tailscale_serve_only(
                    data_dir=resolved_data_dir,
                    comfy_port=port,
                    tailscale_hostname=tailscale_hostname,
                    detach=detach,
                )
            except Exception as exc:
                print(f"⚠️ [Tailscale Hybrid] Không thể bật Tailscale Serve ({exc}); tiếp tục dùng đường hầm SSH.", flush=True)
        if detach and (sync_output_input or use_backup or install_comfyreel):
            start_detached_sync_daemons(
                drive_path=resolved_data_dir,
                comfyui_dir=comfyui_dir,
                pid_file=pid_file,
                sync_pid_file=sync_pid_file,
                log_file=log_file,
                sync_output_input=sync_output_input,
                use_backup=use_backup,
                sync_comfyreel=install_comfyreel,
            )
    return code

def setup_downloader_env(drive_path=DEFAULT_DRIVE_DATA_DIR):
    """Thiết lập môi trường cho ComfyUI Model Downloader."""
    setup_timezone()
    print("🔗 Đang kết nối Google Drive...")
    try:
        from google.colab import drive
        drive.mount('/content/drive')
    except Exception:
        pass

    os.makedirs(drive_path, exist_ok=True)
    print("📦 Cài đặt công cụ tải đa luồng aria2...")
    import subprocess
    subprocess.run("apt-get update -qq && apt-get install -y -qq aria2", shell=True, check=False)
    print("✅ Hoàn tất thiết lập môi trường tải mô hình!")

def run_downloader_ui(
    download_mode="Single (Tải Đơn Lẻ)",
    skip_existing=True,
    model_url="",
    model_type="checkpoints",
    custom_folder_name="",
    custom_file_name="",
    civitai_api_key="",
    hf_token="",
    drive_path=DEFAULT_DRIVE_DATA_DIR
):
    """Khởi chạy giao diện và tiến trình tải mô hình AI."""
    active_civitai, active_hf = load_or_save_tokens(drive_path, civitai_api_key, hf_token)
    print(f"🔑 Civitai Token: {'Đã kích hoạt' if active_civitai else 'Không có'} | HuggingFace Token: {'Đã kích hoạt' if active_hf else 'Không có'}")

    folders = scan_model_folders(drive_path)
    print(f"🔍 [Quét thư mục Models]: Phát hiện {len(folders)} thư mục khả dụng:")
    print("   " + ", ".join([f"[{f}]" for f in folders]))

    if download_mode == "Single (Tải Đơn Lẻ)":
        target_folder = custom_folder_name.strip() if custom_folder_name.strip() else model_type
        if model_url.strip():
            print(f"\n--- BẮT ĐẦU TẢI ĐƠN LẺ -> [models/{normalize_folder_name(target_folder)}] ---")
            download_model_file(
                model_url,
                target_folder,
                custom_name=custom_file_name,
                base_dir=drive_path,
                civitai_key=active_civitai,
                hf_token=active_hf,
                skip_existing=skip_existing
            )
        else:
            print("\n⚠️ Bạn chưa nhập Model_URL để tải đơn lẻ!")
    else:
        # Batch Mode UI
        try:
            import ipywidgets as widgets
            from IPython.display import display, clear_output
            has_widgets = True
        except ImportError:
            has_widgets = False

        batch_file_path = os.path.join(drive_path, "config", "batch_links.txt")
        os.makedirs(os.path.dirname(batch_file_path), exist_ok=True)

        initial_text = """[checkpoints]\n# https://civitai.com/api/download/models/128713 | DreamShaper_8.safetensors\n\n[loras]\n# dán link lora vào đây\n\n[background_removal]\n# https://huggingface.co/briaai/RMBG-1.4/resolve/main/model.pth | RMBG-1.4.pth\n"""
        if os.path.exists(batch_file_path):
            try:
                with open(batch_file_path, "r", encoding="utf-8") as f:
                    content = f.read()
                    if content.strip():
                        initial_text = content
            except Exception:
                pass
        else:
            with open(batch_file_path, "w", encoding="utf-8") as f:
                f.write(initial_text)

        print(f"📁 Tệp danh sách Hàng Loạt trên Drive: {batch_file_path}")
        print("💡 Bạn có thể chỉnh sửa trực tiếp bên dưới rồi bấm BẮT ĐẦU TẢI.\n")

        if has_widgets:
            textarea = widgets.Textarea(
                value=initial_text,
                placeholder="Dán danh sách link theo cú pháp [tên_thư_mục]",
                description="Danh sách:",
                disabled=False,
                layout=widgets.Layout(width='98%', height='250px')
            )

            btn_save_run = widgets.Button(
                description="🚀 BẮT ĐẦU TẢI HÀNG LOẠT",
                button_style="success",
                icon="download",
                layout=widgets.Layout(width='280px', height='42px')
            )
            out = widgets.Output()

            def on_button_click(b):
                with out:
                    clear_output()
                    with open(batch_file_path, "w", encoding="utf-8") as f:
                        f.write(textarea.value)
                    print("💾 Đã lưu danh sách vào Drive. Bắt đầu tải...")
                    process_batch_text(
                        textarea.value,
                        base_dir=drive_path,
                        civitai_key=active_civitai,
                        hf_token=active_hf,
                        skip_existing=skip_existing
                    )

            btn_save_run.on_click(on_button_click)
            display(textarea)
            display(btn_save_run)
            display(out)
        else:
            with open(batch_file_path, "r", encoding="utf-8") as f:
                content = f.read()
            process_batch_text(
                content,
                base_dir=drive_path,
                civitai_key=active_civitai,
                hf_token=active_hf,
                skip_existing=skip_existing
            )
