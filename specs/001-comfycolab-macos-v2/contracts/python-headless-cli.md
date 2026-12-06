# Contract: Python Headless Engine CLI & Bootstrapper (`comfycolab` + `scripts/remote_bootstrap.sh`)

## 1. CLI Subcommands (`comfycolab/cli.py`)

### 1.1 `comfycolab serve-headless`
Runs inside the Colab VM over SSH after `colab drivemount` has mounted `/content/drive`.

```bash
python3 -m comfycolab serve-headless \
  --drive-path /content/drive/MyDrive/ComfyUI_Data \
  --comfyui-dir /content/ComfyUI \
  --port 8188 \
  --update-nodes \
  --install-video-nodes \
  --use-backup \
  --sync-output-input \
  --detach
```

| Flag | Type / Default | Behavior |
| :--- | :--- | :--- |
| `--drive-path` | `str`, default `/content/drive/MyDrive/ComfyUI_Data` | Data root on Drive (`MyDrive/ComfyUI_Data`) |
| `--comfyui-dir` | `str`, default `/content/ComfyUI` | Local VM SSD checkout path |
| `--port` | `int`, default `8188` | ComfyUI listen port on `127.0.0.1` |
| `--update-nodes` / `--no-update-nodes` | `bool`, default `True` | Update ComfyUI & custom nodes |
| `--install-video-nodes` / `--no-install-video-nodes` | `bool`, default `True` | Include `video_nodes` from `config/custom_nodes.json` |
| `--use-backup` / `--no-backup` | `bool`, default `True` | Restore/update `.tar.zst` Smart Live Backup |
| `--sync-output-input` / `--no-sync-output-input` | `bool`, default `True` | Enable `Output -> Input` daemon (`sync_daemon.py`) |
| `--detach` | `bool`, default `False` | Daemonize ComfyUI process (`start_new_session=True`), write `/tmp/comfycolab_server.pid`, append stdout/stderr to `/tmp/comfyui.log`, emit `[COMFYCOLAB_STAGE:LAUNCHING]`, return `0` once port `127.0.0.1:<port>` accepts TCP connections |
| `--extra-args` | `str`, default `"--preview-method auto --enable-cors-header"` | Forwarded to `build_comfyui_launch_args(..., local_only=True)` |

**Structured Stdout Stage Protocol (parsed by macOS `PTYOutputParser`):**
```text
[COMFYCOLAB_STAGE:DRIVE_CHECK]
[COMFYCOLAB_STAGE:COMFY_CORE]
[COMFYCOLAB_STAGE:SYMLINKS]
[COMFYCOLAB_STAGE:PATCHES]
[COMFYCOLAB_STAGE:CUSTOM_NODES]
[COMFYCOLAB_STAGE:LAUNCHING]
[COMFYCOLAB_STAGE:READY]
```
Exit codes: `0` on success; non-zero with diagnostic error line on `stderr` if Drive path inaccessible (when required) or ComfyUI failed to bind `127.0.0.1:<port>` within timeout.

### 1.2 `comfycolab download`
Invoked via non-interactive SSH command (`ssh ... "python3 -m comfycolab download ..."`) from macOS US4 sheet.

```bash
# Single download
python3 -m comfycolab download \
  --drive-path /content/drive/MyDrive/ComfyUI_Data \
  --url "https://huggingface.co/..." \
  --folder loras \
  --filename "my_lora.safetensors" \
  --skip-existing

# Batch download from Drive file
python3 -m comfycolab download \
  --drive-path /content/drive/MyDrive/ComfyUI_Data \
  --batch-file /content/drive/MyDrive/ComfyUI_Data/config/batch_links.txt \
  --skip-existing
```

**Security rule:** Tokens (`--civitai-key`, `--hf-token`) MUST be passed via `env` (`CIVITAI_API_KEY`, `HF_TOKEN`) or saved in `/content/drive/MyDrive/ComfyUI_Data/config/tokens.json` — never logged unredacted (`redact_url_tokens()`).

---

## 2. Remote Bootstrap Launcher (`v2-macos-app/scripts/remote_bootstrap.sh`)

Executed as the remote payload over the single SSH connection:

```bash
bash -lc 'curl -fsSL https://raw.githubusercontent.com/nguyenducvuongg/ComfyUIonColab/main/v2-macos-app/scripts/remote_bootstrap.sh | bash -s -- \
  --drive-path "/content/drive/MyDrive/ComfyUI_Data" \
  --port 8188 \
  --update-nodes 1 \
  --install-video-nodes 1 \
  --use-backup 1 \
  --sync-output-input 1'
```

**Responsibilities (strictly thin):**
1. Emit `[COMFYCOLAB_STAGE:REPO_SYNC]`.
2. `git clone --depth 1` or `git fetch + reset --hard FETCH_HEAD` of `https://github.com/nguyenducvuongg/ComfyUIonColab.git` into `/content/ComfyUIonColab`.
3. Resolve engine root dynamically: use `/content/ComfyUIonColab/v2-macos-app` if `comfycolab/` resides there, else `/content/ComfyUIonColab`.
4. Check `/tmp/comfycolab_server.pid` + `curl -sf http://127.0.0.1:${PORT}/system_stats`:
   - If healthy (Re-attach scenario), emit `[COMFYCOLAB_STAGE:READY]` immediately and exec `tail -n 100 -F /tmp/comfyui.log`.
   - Otherwise, run `PYTHONPATH="${ENGINE_DIR}" python3 -u -m comfycolab serve-headless --detach ...` and, upon exit `0`, exec `tail -n 100 -F /tmp/comfyui.log` so the SSH tunnel stays alive and streams live ComfyUI logs cleanly without binding ComfyUI's lifetime to the SSH TTY (`SIGHUP`).

---

## 3. Pre-mounted Google Drive Contract (`comfycolab/environment.py`)

`mount_google_drive(connect_drive=True, drive_data_path=DEFAULT_DRIVE_DATA_DIR)` MUST check:
1. If `connect_drive` is `True` and `os.path.ismount("/content/drive")` OR `os.path.isdir("/content/drive/MyDrive")`: treat Drive as **already mounted** (e.g., via `colab drivemount`), ensure `drive_data_path` exists (`os.makedirs(drive_data_path, exist_ok=True)`), and return `drive_data_path` **without** attempting `from google.colab import drive; drive.mount(...)`.
2. Otherwise retain existing `from google.colab import drive` behavior (for Jupyter notebooks) with local fallback on exception.
