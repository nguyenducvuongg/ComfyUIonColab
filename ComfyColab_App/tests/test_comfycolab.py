import ast
import io
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import unittest
from contextlib import closing, redirect_stderr, redirect_stdout
from unittest.mock import patch

from comfycolab import cli, launch_and_run
from comfycolab.config import CONFIG_DIR, load_model_subfolders
from comfycolab.custom_nodes import (
    _iter_backup_files,
    create_compact_nodes_backup,
    ensure_pixaroma_latest,
    filter_safe_requirements,
    load_default_nodes,
)
from comfycolab.downloader import normalize_folder_name, redact_url_tokens
from comfycolab.environment import filter_torch_requirements, get_pytorch_cuda_index_url
from comfycolab.patches import patch_universal_multimedia_hook, patch_user_manager
from comfycolab.ssh_tunnel import (
    build_sshd_config,
    build_tailscale_serve_command,
    build_tailscale_up_command,
    build_tailscaled_command,
    configure_tailscale_serve,
    resolve_ssh_keys,
    resolve_tailscale_auth_key,
    write_ssh_endpoint_info,
)
from comfycolab.storage import (
    _flatten_directory_safely,
    cleanup_duplicate_encoded_files,
    validate_and_heal_symlinks,
)
from comfycolab.tunnel import build_comfyui_launch_args
from scripts.local_connect import build_ssh_forward_command, format_ssh_config_block


REPO_ROOT = os.path.dirname(CONFIG_DIR)


class TestConfigAndNotebooks(unittest.TestCase):
    def test_custom_nodes_json_valid(self):
        data = load_default_nodes()
        self.assertIn("core_nodes", data)
        self.assertIn("video_nodes", data)
        self.assertEqual(len(data["core_nodes"]), 17)
        self.assertEqual(len(data["video_nodes"]), 4)
        node_map = {n["name"]: n["url"] for n in data["core_nodes"]}
        self.assertNotIn("ComfyUI-Custom-Scripts", node_map)
        self.assertEqual(
            node_map["ComfyUI-Inspyrenet-Rembg"],
            "https://github.com/john-mnz/ComfyUI-Inspyrenet-Rembg.git",
        )
        self.assertEqual(
            node_map["ComfyUI-Pixaroma"],
            "https://github.com/pixaroma/comfyui-pixaroma.git",
        )

    def test_deprecated_custom_scripts_cleaned_up_on_setup(self):
        from comfycolab.custom_nodes import setup_all_custom_nodes
        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_rm_cs_")
        try:
            old_node = os.path.join(tmp_dir, "ComfyUI-Custom-Scripts")
            os.makedirs(old_node, exist_ok=True)
            with open(os.path.join(old_node, "__init__.py"), "w", encoding="utf-8") as f:
                f.write("# legacy\n")
            with patch("comfycolab.custom_nodes.load_default_nodes", return_value={"core_nodes": [], "video_nodes": []}), \
                 patch("comfycolab.custom_nodes.ensure_pixaroma_latest", return_value=False), \
                 patch("comfycolab.custom_nodes.patch_vhs_loadvideo"):
                changed = setup_all_custom_nodes(tmp_dir, update_nodes=False, install_video_nodes=False)
            self.assertTrue(changed)
            self.assertFalse(os.path.exists(old_node))
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_model_folders_json_count_and_no_case_duplicates(self):
        folders = load_model_subfolders()
        self.assertEqual(len(folders), 37)
        self.assertIn("models/checkpoints", folders)
        self.assertIn("models/SEEDVR2", folders)
        lowered = [f.lower() for f in folders]
        self.assertEqual(len(lowered), len(set(lowered)))

    def test_notebooks_valid_json_python_and_no_pinggy(self):
        expected_cells = {
            "ComfyUI_Colab_Ultra.ipynb": 2,
            "ComfyUI_Model_Downloader.ipynb": 3,
        }
        monorepo_root = os.path.dirname(REPO_ROOT)
        nb_roots = [
            (REPO_ROOT, None),
            (os.path.join(monorepo_root, "comfyColab_Notebook"), "ComfyColab_App"),
        ]
        for root_dir, expected_engine_dir in nb_roots:
            for nb_name, count in expected_cells.items():
                nb_path = os.path.join(root_dir, nb_name)
                with open(nb_path, "r", encoding="utf-8") as f:
                    raw_text = f.read()
                    nb = json.loads(raw_text)
                self.assertEqual(len(nb.get("cells", [])), count)
                self.assertNotIn("pinggy", raw_text.lower())
                if expected_engine_dir:
                    self.assertIn(expected_engine_dir, raw_text)
                for cell in nb["cells"]:
                    if cell.get("cell_type") == "code":
                        src = "".join(cell.get("source", []))
                        ast.parse(src, filename=nb_name)
                        if cell.get("metadata", {}).get("id") == "download-cell":
                            self.assertIn("sys.path.insert", src)
        with open(os.path.join(REPO_ROOT, "ComfyUI_Colab_Ultra.ipynb"), "r", encoding="utf-8") as f:
            ultra_raw = f.read()
            self.assertIn("launch_and_run", ultra_raw)
            self.assertIn("Tunnel_Method = \\\"Tailscale\\\"", ultra_raw)

    def test_no_pinggy_in_tunnel_modules(self):
        import comfycolab.tunnel as tunnel_mod
        self.assertFalse(hasattr(tunnel_mod, "pinggy_tunnel"))
        for fname in ("tunnel.py", "__init__.py"):
            with open(os.path.join(REPO_ROOT, "comfycolab", fname), "r", encoding="utf-8") as f:
                self.assertNotIn("pinggy", f.read().lower())


class TestStorageAndSymlinks(unittest.TestCase):
    def setUp(self):
        self.tmp_dir = tempfile.mkdtemp(prefix="comfycolab_test_")
        self.data_dir = os.path.join(self.tmp_dir, "drive_data")
        self.comfy_dir = os.path.join(self.tmp_dir, "ComfyUI")
        os.makedirs(self.data_dir, exist_ok=True)
        os.makedirs(self.comfy_dir, exist_ok=True)

    def tearDown(self):
        shutil.rmtree(self.tmp_dir, ignore_errors=True)

    def test_validate_and_heal_symlinks(self):
        models_dir = os.path.join(self.comfy_dir, "models")
        os.makedirs(models_dir, exist_ok=True)
        os.symlink("/nonexistent/broken/target", os.path.join(models_dir, "checkpoints"))
        os.makedirs(os.path.join(self.comfy_dir, "input"), exist_ok=True)

        healed = validate_and_heal_symlinks(self.data_dir, self.comfy_dir)
        self.assertGreaterEqual(healed, len(load_model_subfolders()) + 4)
        self.assertTrue(os.path.islink(os.path.join(models_dir, "seedvr2")))
        healed_second = validate_and_heal_symlinks(self.data_dir, self.comfy_dir)
        self.assertEqual(healed_second, 0)

    def test_flatten_collision_and_broken_symlink_safe(self):
        base_dir = os.path.join(self.tmp_dir, "flat_io")
        sub_dir = os.path.join(base_dir, "nested")
        kept_dir = os.path.join(base_dir, "pixaroma")
        os.makedirs(sub_dir, exist_ok=True)
        os.makedirs(kept_dir, exist_ok=True)

        with open(os.path.join(base_dir, "img.png"), "w", encoding="utf-8") as f:
            f.write("root")
        with open(os.path.join(sub_dir, "img.png"), "w", encoding="utf-8") as f:
            f.write("nested")
        with open(os.path.join(kept_dir, "keep.png"), "w", encoding="utf-8") as f:
            f.write("keep")

        _flatten_directory_safely(base_dir, excluded_prefixes=("pixaroma",))
        self.assertTrue(os.path.isfile(os.path.join(base_dir, "img.png")))
        self.assertTrue(os.path.isfile(os.path.join(base_dir, "img_1.png")))
        self.assertTrue(os.path.isfile(os.path.join(kept_dir, "keep.png")))

    def test_cleanup_duplicate_encoded_files(self):
        wf_dir = os.path.join(self.tmp_dir, "workflows")
        os.makedirs(wf_dir, exist_ok=True)
        for junk in ("flow%20copy.json", "a%2Bb.json", "temp.tmp", "zero.json"):
            with open(os.path.join(wf_dir, junk), "w", encoding="utf-8") as f:
                if junk != "zero.json":
                    f.write("{}")
        valid_path = os.path.join(wf_dir, "valid.json")
        with open(valid_path, "w", encoding="utf-8") as f:
            f.write('{"nodes": []}')

        removed = cleanup_duplicate_encoded_files(wf_dir)
        self.assertEqual(removed, 4)
        self.assertTrue(os.path.exists(valid_path))


class TestRequirementFiltersPixaromaAndBackup(unittest.TestCase):
    def test_filter_torch_requirements_keeps_torchsde(self):
        lines = [
            "# comment",
            "torch>=2.4.0",
            "torchvision==0.19.0",
            "torchaudio",
            "torchsde",
            "numpy>=1.26.0",
        ]
        filtered = filter_torch_requirements(lines)
        self.assertEqual(filtered, ["torchsde", "numpy>=1.26.0"])

    def test_filter_safe_requirements_protects_packages(self):
        lines = [
            "torch==2.5.1\n",
            "torch!=2.0\n",
            "torch; sys_platform == 'linux'\n",
            "torchvision @ https://evil.example/tv.whl\n",
            "transformers>=4.40\n",
            "nvidia-cublas-cu12\n",
            "transparent-background>=1.3.0\n",
            "ultralytics\n",
        ]
        filtered = filter_safe_requirements(lines)
        self.assertEqual(filtered, ["transparent-background>=1.3.0\n", "ultralytics\n"])

    def test_pixaroma_unchanged_commit_returns_false(self):
        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_pix_unchanged_")
        try:
            custom_nodes = os.path.join(tmp_dir, "custom_nodes")
            pix_dir = os.path.join(custom_nodes, "ComfyUI-Pixaroma")
            os.makedirs(os.path.join(pix_dir, ".git"), exist_ok=True)

            def fake_run(cmd, **kwargs):
                class Res:
                    returncode = 0
                    stdout = "deadbeef12345678\n"
                    stderr = ""
                return Res()

            with patch("comfycolab.custom_nodes.subprocess.run", side_effect=fake_run):
                changed = ensure_pixaroma_latest(custom_nodes)
            self.assertFalse(changed)
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_pixaroma_workflow_dedup_and_paired_thumbnails(self):
        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_pix_")
        try:
            custom_nodes = os.path.join(tmp_dir, "custom_nodes")
            pix_dir = os.path.join(custom_nodes, "ComfyUI-Pixaroma")
            src_wf = os.path.join(pix_dir, "workflows")
            drive_wf = os.path.join(tmp_dir, "drive_wf")
            os.makedirs(os.path.join(pix_dir, ".git"), exist_ok=True)
            os.makedirs(src_wf, exist_ok=True)
            os.makedirs(drive_wf, exist_ok=True)

            with open(os.path.join(drive_wf, "UserCustom.json"), "w", encoding="utf-8") as f:
                f.write('{"id": 1}')
            with open(os.path.join(src_wf, "DuplicateByHash.json"), "w", encoding="utf-8") as f:
                f.write('{"id": 1}')
            with open(os.path.join(src_wf, "DuplicateByHash.jpg"), "wb") as f:
                f.write(b"orphan-thumb")

            with open(os.path.join(src_wf, "Inpaint.json"), "w", encoding="utf-8") as f:
                f.write('{"id": 2}')
            with open(os.path.join(src_wf, "Inpaint.jpg"), "wb") as f:
                f.write(b"valid-thumb")

            with patch("comfycolab.custom_nodes.subprocess.run") as mock_run:
                mock_run.return_value.returncode = 0
                mock_run.return_value.stdout = "abc123\n"
                ensure_pixaroma_latest(custom_nodes, drive_default_workflows=drive_wf)

            target_pix = os.path.join(drive_wf, "Pixaroma")
            pix_files = set(os.listdir(target_pix))
            self.assertEqual(pix_files, {"Inpaint.json", "Inpaint.jpg"})
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_backup_excludes_venv_node_modules_and_writes_manifest(self):
        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_bkp_")
        try:
            nodes_dir = os.path.join(tmp_dir, "custom_nodes")
            backup_dir = os.path.join(tmp_dir, "drive", "backup")
            os.makedirs(os.path.join(nodes_dir, "MyNode", ".venv"), exist_ok=True)
            os.makedirs(os.path.join(nodes_dir, "MyNode", "node_modules"), exist_ok=True)
            with open(os.path.join(nodes_dir, "MyNode", "__init__.py"), "w", encoding="utf-8") as f:
                f.write("# ok\n")
            with open(os.path.join(nodes_dir, "MyNode", ".venv", "junk.py"), "w", encoding="utf-8") as f:
                f.write("# skip\n")
            with open(os.path.join(nodes_dir, "MyNode", "node_modules", "junk.js"), "w", encoding="utf-8") as f:
                f.write("// skip\n")

            rels = [rel for _, rel in _iter_backup_files(nodes_dir)]
            self.assertEqual(rels, [os.path.join("MyNode", "__init__.py")])

            backup_zip = os.path.join(backup_dir, "custom_nodes_backup.zip")
            ok = create_compact_nodes_backup(nodes_dir, backup_zip)
            self.assertTrue(ok)
            self.assertTrue(os.path.exists(backup_zip))
            self.assertFalse(os.path.exists(backup_zip + ".tmp"))
            manifest_path = os.path.join(backup_dir, "custom_nodes_manifest.json")
            self.assertTrue(os.path.exists(manifest_path))
            with open(manifest_path, "r", encoding="utf-8") as mf:
                self.assertIn("MyNode", json.load(mf))
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)


class TestPatchesSecurityAndIdempotency(unittest.TestCase):
    def test_patch_user_manager_idempotent_and_blocks_traversal(self):
        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_patch_")
        try:
            app_dir = os.path.join(tmp_dir, "app")
            os.makedirs(app_dir, exist_ok=True)
            um_path = os.path.join(app_dir, "user_manager.py")
            with open(um_path, "w", encoding="utf-8") as f:
                f.write(
                    "import os\n"
                    "class UserManager:\n"
                    "    def get_path(self, user_dir, file):\n"
                    "        return os.path.join(user_dir, file)\n"
                )

            patch_user_manager(tmp_dir)
            with open(um_path, "r", encoding="utf-8") as f:
                patched_once = f.read()
            self.assertIn("_patched_smart_resolver", patched_once)
            self.assertIn("commonpath", patched_once)

            mtime_before = os.path.getmtime(um_path)
            patch_user_manager(tmp_dir)
            self.assertEqual(os.path.getmtime(um_path), mtime_before)

            ns = {}
            exec(compile(patched_once, um_path, "exec"), ns)
            mgr = ns["UserManager"]()
            user_root = os.path.join(tmp_dir, "user_root")
            os.makedirs(user_root, exist_ok=True)
            resolved = mgr._resolve_smart_user_file(user_root, "../../etc/passwd")
            self.assertTrue(os.path.realpath(resolved).startswith(os.path.realpath(user_root)))
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_universal_multimedia_hook_compiles_and_strips_annotation(self):
        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_hook_")
        try:
            in_dir = os.path.join(tmp_dir, "input")
            out_dir = os.path.join(tmp_dir, "output")
            os.makedirs(in_dir, exist_ok=True)
            os.makedirs(out_dir, exist_ok=True)
            target_img = os.path.join(out_dir, "render.png")
            with open(target_img, "wb") as f:
                f.write(b"png")

            fp_path = os.path.join(tmp_dir, "folder_paths.py")
            with open(fp_path, "w", encoding="utf-8") as f:
                f.write(
                    "import os\n"
                    f"def get_input_directory(): return {in_dir!r}\n"
                    f"def get_output_directory(): return {out_dir!r}\n"
                    "def get_filename_list(folder_name): return []\n"
                    "def get_annotated_filepath(name, default_dir=None): return os.path.join(get_input_directory(), name)\n"
                )
            nodes_path = os.path.join(tmp_dir, "nodes.py")
            with open(nodes_path, "w", encoding="utf-8") as f:
                f.write(
                    "class LoadImage:\n"
                    "    @classmethod\n"
                    "    def INPUT_TYPES(cls): return {'required': {}}\n"
                )

            patch_universal_multimedia_hook(tmp_dir)
            ns = {}
            with open(fp_path, "r", encoding="utf-8") as f:
                exec(compile(f.read(), fp_path, "exec"), ns)
            self.assertEqual(ns["get_annotated_filepath"]("render.png [output]"), target_img)
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)


class TestDownloaderAndCuda(unittest.TestCase):
    def test_normalize_folder_name(self):
        self.assertEqual(normalize_folder_name("[Lora]"), "loras")
        self.assertEqual(normalize_folder_name("models/seedvr2"), "SEEDVR2")
        self.assertEqual(normalize_folder_name("rembg"), "background_removal")

    def test_cuda_index_detection_fallback(self):
        url = get_pytorch_cuda_index_url()
        self.assertTrue(url.startswith("https://download.pytorch.org/whl/cu"))

    def test_redact_url_tokens(self):
        raw = "https://civitai.com/api/download/models/128713?token=secret_abc_123&type=Model"
        safe = redact_url_tokens(raw)
        self.assertNotIn("secret_abc_123", safe)
        self.assertIn("token=%2A%2A%2A", safe)
        self.assertIn("type=Model", safe)

    def test_cli_download_env_tokens_override_stale_tokens_json(self):
        from comfycolab.downloader import load_or_save_tokens

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_tokens_")
        try:
            cfg_dir = os.path.join(tmp_dir, "config")
            os.makedirs(cfg_dir, exist_ok=True)
            with open(os.path.join(cfg_dir, "tokens.json"), "w", encoding="utf-8") as f:
                json.dump({"civitai": "stale_civ", "hf": "stale_hf"}, f)

            # Without env vars or explicit args, fallback uses tokens.json
            with patch.dict(os.environ, {"CIVITAI_API_KEY": "", "HF_TOKEN": ""}, clear=False), \
                 patch("comfycolab.downloader.get_colab_secret", return_value=""):
                self.assertEqual(load_or_save_tokens(tmp_dir), ("stale_civ", "stale_hf"))

            # CLI download with env vars must override stale tokens.json
            with patch.dict(os.environ, {"CIVITAI_API_KEY": "fresh_civ", "HF_TOKEN": "fresh_hf"}, clear=False), \
                 patch("comfycolab.downloader.download_model_file", return_value=True) as mock_dl:
                rc = cli.main([
                    "download",
                    "--drive-path", tmp_dir,
                    "--url", "https://example.com/model.safetensors",
                    "--folder", "checkpoints",
                ])
            self.assertEqual(rc, 0)
            self.assertEqual(mock_dl.call_args.kwargs["civitai_key"], "fresh_civ")
            self.assertEqual(mock_dl.call_args.kwargs["hf_token"], "fresh_hf")
            with open(os.path.join(cfg_dir, "tokens.json"), "r", encoding="utf-8") as f:
                persisted_tokens = json.load(f)
            self.assertEqual(persisted_tokens, {"civitai": "stale_civ", "hf": "stale_hf"})

            # Explicit widget tokens still take priority over env vars and tokens.json
            with patch.dict(os.environ, {"CIVITAI_API_KEY": "env_civ", "HF_TOKEN": "env_hf"}, clear=False):
                civ, hf = load_or_save_tokens(tmp_dir, civitai_key="widget_civ", hf_token="widget_hf")
            self.assertEqual((civ, hf), ("widget_civ", "widget_hf"))
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_cli_download_returns_nonzero_on_single_and_batch_failures(self):
        from comfycolab.downloader import process_batch_text

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_dl_fail_")
        try:
            # Failed single download returns 1
            with patch("comfycolab.downloader.load_or_save_tokens", return_value=("", "")), \
                 patch("comfycolab.downloader.download_model_file", return_value=False):
                rc_single = cli.main([
                    "download",
                    "--drive-path", tmp_dir,
                    "--url", "https://example.com/bad.safetensors",
                    "--folder", "checkpoints",
                ])
            self.assertEqual(rc_single, 1)

            # Batch with one failure still runs remaining items and returns False / exit code 1
            batch_path = os.path.join(tmp_dir, "batch_fail.txt")
            with open(batch_path, "w", encoding="utf-8") as f:
                f.write(
                    "[checkpoints]\n"
                    "https://example.com/a.safetensors | a.safetensors\n"
                    "https://example.com/b.safetensors | b.safetensors\n"
                )
            with open(batch_path, "r", encoding="utf-8") as bf:
                batch_text = bf.read()
            with patch("comfycolab.downloader.download_model_file", side_effect=[False, True]) as mock_dl:
                ok_partial = process_batch_text(
                    batch_text,
                    tmp_dir, "", "", True,
                )
            self.assertFalse(ok_partial)
            self.assertEqual(mock_dl.call_count, 2)

            with patch("comfycolab.downloader.load_or_save_tokens", return_value=("", "")), \
                 patch("comfycolab.downloader.download_model_file", side_effect=[True, False]):
                rc_batch_fail = cli.main([
                    "download",
                    "--drive-path", tmp_dir,
                    "--batch-file", batch_path,
                ])
            self.assertEqual(rc_batch_fail, 1)

            # Empty / comment-only batch file returns False / exit code 1
            empty_batch = os.path.join(tmp_dir, "batch_empty.txt")
            with open(empty_batch, "w", encoding="utf-8") as f:
                f.write("[checkpoints]\n# comment only\n")
            with patch("comfycolab.downloader.load_or_save_tokens", return_value=("", "")):
                rc_empty = cli.main([
                    "download",
                    "--drive-path", tmp_dir,
                    "--batch-file", empty_batch,
                ])
            self.assertEqual(rc_empty, 1)

            # All items succeeding returns True / exit code 0
            with patch("comfycolab.downloader.load_or_save_tokens", return_value=("", "")), \
                 patch("comfycolab.downloader.download_model_file", side_effect=[True, True]):
                rc_batch_ok = cli.main([
                    "download",
                    "--drive-path", tmp_dir,
                    "--batch-file", batch_path,
                ])
            self.assertEqual(rc_batch_ok, 0)
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)


class TestSSHTailscaleAndLocalConnect(unittest.TestCase):
    def test_build_sshd_config_and_tailscale_commands(self):
        cfg = build_sshd_config(
            ssh_port=2222,
            authorized_keys_file="/root/.ssh/authorized_keys",
            host_keys=["/tmp/ssh_host_ed25519_key"],
            pid_file="/tmp/sshd.pid",
            listen_address="127.0.0.1",
        )
        self.assertIn("Port 2222", cfg)
        self.assertIn("ListenAddress 127.0.0.1", cfg)
        self.assertIn("PasswordAuthentication no", cfg)
        self.assertIn("UsePAM no", cfg)
        self.assertIn("AllowTcpForwarding yes", cfg)

        tsd_cmd = build_tailscaled_command("/tmp/ts_state", "/tmp/ts.sock", socks5_port=1055)
        self.assertIn("--tun=userspace-networking", tsd_cmd)
        self.assertIn("--statedir=/tmp/ts_state", tsd_cmd)
        self.assertIn("--socket=/tmp/ts.sock", tsd_cmd)

        up_cmd = build_tailscale_up_command("/tmp/ts.sock", "tskey-auth-123", hostname="colab-comfy", enable_ts_ssh=True)
        self.assertEqual(
            up_cmd,
            [
                "tailscale", "--socket=/tmp/ts.sock", "up",
                "--auth-key=tskey-auth-123", "--hostname=colab-comfy",
                "--accept-dns=false", "--ssh",
            ],
        )

        serve_https = build_tailscale_serve_command("/tmp/ts.sock", comfy_port=8188, https=True)
        self.assertEqual(serve_https, ["tailscale", "--socket=/tmp/ts.sock", "serve", "--bg", "8188"])
        serve_http = build_tailscale_serve_command("/tmp/ts.sock", comfy_port=8188, https=False)
        self.assertEqual(serve_http, ["tailscale", "--socket=/tmp/ts.sock", "serve", "--http=80", "--bg", "8188"])

    def test_configure_tailscale_serve_https_and_fallback(self):
        class Res:
            def __init__(self, rc):
                self.returncode = rc
                self.stdout = ""
                self.stderr = ""

        # Case 1: HTTPS serve thành công
        with patch("comfycolab.ssh_tunnel.subprocess.run", side_effect=[Res(0), Res(0)]):
            url, mode = configure_tailscale_serve("/tmp/ts.sock", 8188, magic_dns="colab-comfy.tailnet.ts.net", tailscale_ip="100.64.0.10")
        self.assertEqual((url, mode), ("https://colab-comfy.tailnet.ts.net", "https"))

        # Case 2: HTTPS thất bại -> fallback HTTP port 80
        with patch("comfycolab.ssh_tunnel.subprocess.run", side_effect=[Res(0), Res(1), Res(0)]):
            url, mode = configure_tailscale_serve("/tmp/ts.sock", 8188, magic_dns="colab-comfy.tailnet.ts.net", tailscale_ip="100.64.0.10")
        self.assertEqual((url, mode), ("http://colab-comfy.tailnet.ts.net", "http"))

        # Case 3: Cả HTTPS & HTTP đều lỗi -> fallback TCP :8188
        with patch("comfycolab.ssh_tunnel.subprocess.run", side_effect=[Res(0), Res(1), Res(1)]):
            url, mode = configure_tailscale_serve("/tmp/ts.sock", 8188, magic_dns="colab-comfy.tailnet.ts.net", tailscale_ip="100.64.0.10")
        self.assertEqual((url, mode), ("http://100.64.0.10:8188", "tcp"))

    def test_resolve_tailscale_auth_key_and_ssh_keys(self):
        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_ssh_")
        try:
            data_dir = os.path.join(tmp_dir, "drive_data")
            ssh_dir = os.path.join(tmp_dir, "dot_ssh")

            key = resolve_tailscale_auth_key(data_dir, explicit_key="tskey-auth-xyz")
            self.assertEqual(key, "tskey-auth-xyz")
            # Lần sau không truyền vẫn lấy được từ Drive tokens.json
            with patch("comfycolab.ssh_tunnel.get_colab_secret", return_value=""):
                self.assertEqual(resolve_tailscale_auth_key(data_dir, explicit_key=""), "tskey-auth-xyz")

            keys, auto_priv = resolve_ssh_keys(
                data_dir,
                explicit_public_key="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITest user@local",
                ssh_dir=ssh_dir,
            )
            self.assertEqual(len(keys), 1)
            self.assertIsNone(auto_priv)
            auth_file = os.path.join(ssh_dir, "authorized_keys")
            self.assertTrue(os.path.isfile(auth_file))
            mode = stat.S_IMODE(os.stat(auth_file).st_mode)
            self.assertEqual(mode, 0o600)

            ep_path, payload = write_ssh_endpoint_info(
                data_dir,
                tailscale_ip="100.64.0.10",
                magic_dns="colab-comfy.tailnet.ts.net",
                ssh_port=2222,
                comfy_port=8188,
                direct_url="https://colab-comfy.tailnet.ts.net",
                serve_mode="https",
            )
            self.assertTrue(os.path.isfile(ep_path))
            self.assertEqual(payload["direct_url"], "https://colab-comfy.tailnet.ts.net")
            self.assertEqual(payload["serve_mode"], "https")
            self.assertEqual(payload["local_url"], "http://127.0.0.1:8188")
            self.assertIn("-L 127.0.0.1:8188:127.0.0.1:8188", payload["ssh_forward_cmd"])
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_build_comfyui_launch_args_local_only_and_dirs(self):
        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_args_")
        try:
            in_d = os.path.join(tmp_dir, "input")
            out_d = os.path.join(tmp_dir, "output")
            usr_d = os.path.join(tmp_dir, "user")
            tmp_d = os.path.join(tmp_dir, "temp")
            for d in (in_d, out_d, usr_d):
                os.makedirs(d, exist_ok=True)

            args_local = build_comfyui_launch_args(
                port=8188,
                extra_args="--preview-method auto --listen 0.0.0.0 --enable-cors-header",
                user_dir=usr_d,
                input_dir=in_d,
                output_dir=out_d,
                temp_dir=tmp_d,
                local_only=True,
            )
            self.assertIn("--output-directory", args_local)
            self.assertIn("--temp-directory", args_local)
            idx = args_local.index("--listen")
            self.assertEqual(args_local[idx + 1], "127.0.0.1")

            args_pub = build_comfyui_launch_args(port=8188, extra_args="--preview-method auto", local_only=False)
            idx_pub = args_pub.index("--listen")
            self.assertEqual(args_pub[idx_pub + 1], "0.0.0.0")
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_local_connect_builders_and_cli_doctor(self):
        cmd = build_ssh_forward_command(
            host="100.64.0.10",
            ssh_port=2222,
            user="root",
            local_port=8188,
            remote_port=8188,
            identity_file="/tmp/mykey",
        )
        self.assertIn("-L", cmd)
        self.assertIn("127.0.0.1:8188:127.0.0.1:8188", cmd)
        self.assertIn("root@100.64.0.10", cmd)

        cfg_block = format_ssh_config_block("100.64.0.10", ssh_port=2222, identity_file="/tmp/mykey")
        self.assertIn("Host colab-comfy", cfg_block)
        self.assertIn("LocalForward 127.0.0.1:8188 127.0.0.1:8188", cfg_block)

        buf = io.StringIO()
        with redirect_stdout(buf):
            rc = cli.main(["doctor", "--data-dir", "/nonexistent_dir_xyz"])
        self.assertEqual(rc, 0)
        doctor_data = json.loads(buf.getvalue())
        self.assertIn("tools", doctor_data)
        self.assertIn("cuda_index_url", doctor_data)

    def test_launch_and_run_calls_setup_then_start(self):
        calls = []
        with patch("comfycolab.launch_setup", side_effect=lambda **kw: calls.append(("setup", kw))), \
             patch("comfycolab.start_comfyui_and_tunnel", side_effect=lambda **kw: calls.append(("start", kw))):
            launch_and_run(drive_path="/tmp/d", method="Tailscale", port=8188, tailscale_auth_key="tskey-123")
        self.assertEqual([c[0] for c in calls], ["setup", "start"])
        self.assertEqual(calls[0][1]["drive_path"], "/tmp/d")
        self.assertEqual(calls[1][1]["method"], "Tailscale")
        self.assertEqual(calls[1][1]["tailscale_auth_key"], "tskey-123")


class TestHeadlessAndPreMountDrive(unittest.TestCase):
    def test_mount_google_drive_uses_premounted_drive_in_ssh(self):
        from comfycolab.environment import mount_google_drive

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_premount_")
        try:
            drive_root = os.path.join(tmp_dir, "drive")
            mydrive = os.path.join(drive_root, "MyDrive")
            target_data = os.path.join(mydrive, "ComfyUI_Data")
            os.makedirs(mydrive, exist_ok=True)

            with patch("comfycolab.environment.os.path.ismount", return_value=False), \
                 patch.dict("sys.modules", {"google.colab": None}):
                resolved = mount_google_drive(
                    connect_drive=True,
                    drive_data_path=target_data,
                    drive_mount_root=drive_root,
                )
            self.assertEqual(resolved, target_data)
            self.assertTrue(os.path.isdir(target_data))
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    @staticmethod
    def _make_fake_proc(pid=42424, returncode=None):
        class FakeProc:
            def __init__(self):
                self.pid = pid
                self.returncode = returncode
                self.terminated = False
                self.killed = False
                self.waited_timeout = None

            def poll(self):
                return self.returncode

            def terminate(self):
                self.terminated = True
                if self.returncode is None:
                    self.returncode = -15

            def kill(self):
                self.killed = True
                if self.returncode is None:
                    self.returncode = -9

            def wait(self, timeout=None):
                self.waited_timeout = timeout
                return self.returncode

        return FakeProc()

    def test_launch_headless_detaches_server_and_writes_pid(self):
        from comfycolab.tunnel import run_comfyui

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_detach_")
        try:
            data_dir = os.path.join(tmp_dir, "drive_data")
            comfy_dir = os.path.join(tmp_dir, "ComfyUI")
            os.makedirs(comfy_dir, exist_ok=True)
            pid_file = os.path.join(tmp_dir, "server.pid")
            log_file = os.path.join(tmp_dir, "comfyui.log")
            fake_proc = self._make_fake_proc(pid=42424, returncode=None)

            buf = io.StringIO()
            with patch("comfycolab.tunnel.kill_existing_processes"), \
                 patch("comfycolab.tunnel.validate_and_heal_symlinks"), \
                 patch("comfycolab.tunnel.ensure_pixaroma_latest"), \
                 patch("comfycolab.tunnel.importlib.util.find_spec", return_value=object()), \
                 patch("comfycolab.tunnel.subprocess.Popen", return_value=fake_proc) as popen_mock, \
                 patch("comfycolab.tunnel.wait_for_port", return_value=True) as wait_mock, \
                 redirect_stdout(buf):
                rc = run_comfyui(
                    method="None",
                    port=8188,
                    local_only_bind=True,
                    data_dir=data_dir,
                    comfyui_dir=comfy_dir,
                    detach=True,
                    pid_file=pid_file,
                    log_file=log_file,
                )

            self.assertEqual(rc, 0)
            self.assertTrue(popen_mock.call_args.kwargs.get("start_new_session"))
            self.assertTrue(popen_mock.call_args.kwargs.get("close_fds"))
            self.assertEqual(popen_mock.call_args.kwargs.get("stdin"), subprocess.DEVNULL)
            cmd = popen_mock.call_args.args[0]
            self.assertEqual(cmd[cmd.index("--listen") + 1], "127.0.0.1")
            wait_mock.assert_called_once_with(8188, timeout=180, process=fake_proc)
            self.assertIn("[COMFYCOLAB_STAGE:READY]", buf.getvalue())
            with open(pid_file, "r", encoding="utf-8") as pf:
                self.assertEqual(pf.read().strip(), "42424")
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_run_comfyui_detached_timeout_returns_nonzero_and_cleans_pid(self):
        from comfycolab.tunnel import run_comfyui

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_detach_to_")
        try:
            data_dir = os.path.join(tmp_dir, "drive_data")
            comfy_dir = os.path.join(tmp_dir, "ComfyUI")
            os.makedirs(comfy_dir, exist_ok=True)
            pid_file = os.path.join(tmp_dir, "server.pid")
            log_file = os.path.join(tmp_dir, "comfyui.log")
            fake_proc = self._make_fake_proc(pid=51515, returncode=None)

            out_buf = io.StringIO()
            err_buf = io.StringIO()
            with patch("comfycolab.tunnel.kill_existing_processes"), \
                 patch("comfycolab.tunnel.validate_and_heal_symlinks"), \
                 patch("comfycolab.tunnel.ensure_pixaroma_latest"), \
                 patch("comfycolab.tunnel.importlib.util.find_spec", return_value=object()), \
                 patch("comfycolab.tunnel.subprocess.Popen", return_value=fake_proc), \
                 patch("comfycolab.tunnel.wait_for_port", return_value=False), \
                 redirect_stdout(out_buf), \
                 redirect_stderr(err_buf):
                rc = run_comfyui(
                    method="None",
                    port=8188,
                    local_only_bind=True,
                    data_dir=data_dir,
                    comfyui_dir=comfy_dir,
                    detach=True,
                    pid_file=pid_file,
                    log_file=log_file,
                )

            self.assertEqual(rc, 1)
            self.assertTrue(fake_proc.terminated)
            self.assertEqual(fake_proc.waited_timeout, 2.0)
            self.assertFalse(os.path.exists(pid_file))
            self.assertNotIn("[COMFYCOLAB_STAGE:READY]", out_buf.getvalue())
            self.assertTrue(err_buf.getvalue().strip())
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_run_comfyui_detached_early_exit_fails_fast_and_cleans_pid(self):
        from comfycolab.tunnel import run_comfyui

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_detach_die_")
        try:
            data_dir = os.path.join(tmp_dir, "drive_data")
            comfy_dir = os.path.join(tmp_dir, "ComfyUI")
            os.makedirs(comfy_dir, exist_ok=True)
            pid_file = os.path.join(tmp_dir, "server.pid")
            log_file = os.path.join(tmp_dir, "comfyui.log")
            fake_proc = self._make_fake_proc(pid=61616, returncode=2)

            # Kiểm tra cả 2 tình huống: cổng chưa mở (fail-fast không sleep) và cổng bị tiến trình khác chiếm sẵn
            for port_open in (False, True):
                with self.subTest(port_open=port_open):
                    out_buf = io.StringIO()
                    err_buf = io.StringIO()
                    with patch("comfycolab.tunnel.kill_existing_processes"), \
                         patch("comfycolab.tunnel.validate_and_heal_symlinks"), \
                         patch("comfycolab.tunnel.ensure_pixaroma_latest"), \
                         patch("comfycolab.tunnel.importlib.util.find_spec", return_value=object()), \
                         patch("comfycolab.tunnel.subprocess.Popen", return_value=fake_proc), \
                         patch("comfycolab.tunnel.check_port_open", return_value=port_open), \
                         patch("comfycolab.tunnel.time.sleep", side_effect=AssertionError("must fail fast without sleeping")), \
                         redirect_stdout(out_buf), \
                         redirect_stderr(err_buf):
                        rc = run_comfyui(
                            method="None",
                            port=8188,
                            local_only_bind=True,
                            data_dir=data_dir,
                            comfyui_dir=comfy_dir,
                            detach=True,
                            pid_file=pid_file,
                            log_file=log_file,
                        )

                    self.assertEqual(rc, 1)
                    self.assertFalse(fake_proc.terminated)
                    self.assertFalse(os.path.exists(pid_file))
                    self.assertNotIn("[COMFYCOLAB_STAGE:READY]", out_buf.getvalue())
                    self.assertIn("2", err_buf.getvalue())
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_run_comfyui_detached_pid_write_failure_terminates_process(self):
        from comfycolab.tunnel import run_comfyui

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_pid_fail_")
        try:
            data_dir = os.path.join(tmp_dir, "drive_data")
            comfy_dir = os.path.join(tmp_dir, "ComfyUI")
            os.makedirs(comfy_dir, exist_ok=True)
            # Tạo thư mục trùng tên pid_file để ghi file PID bị lỗi IsADirectoryError
            pid_file = os.path.join(tmp_dir, "server.pid")
            os.makedirs(pid_file, exist_ok=True)
            log_file = os.path.join(tmp_dir, "comfyui.log")
            fake_proc = self._make_fake_proc(pid=71717, returncode=None)

            err_buf = io.StringIO()
            with patch("comfycolab.tunnel.kill_existing_processes"), \
                 patch("comfycolab.tunnel.validate_and_heal_symlinks"), \
                 patch("comfycolab.tunnel.ensure_pixaroma_latest"), \
                 patch("comfycolab.tunnel.importlib.util.find_spec", return_value=object()), \
                 patch("comfycolab.tunnel.subprocess.Popen", return_value=fake_proc), \
                 redirect_stderr(err_buf):
                rc = run_comfyui(
                    method="None",
                    port=8188,
                    local_only_bind=True,
                    data_dir=data_dir,
                    comfyui_dir=comfy_dir,
                    detach=True,
                    pid_file=pid_file,
                    log_file=log_file,
                )

            self.assertEqual(rc, 1)
            self.assertTrue(fake_proc.terminated)
            self.assertTrue(err_buf.getvalue().strip())
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_start_comfyui_and_tunnel_forwards_detach_options(self):
        from comfycolab import start_comfyui_and_tunnel

        with patch("comfycolab.enable_tcmalloc"), \
             patch("comfycolab.run_comfyui", return_value=0) as mock_run:
            rc = start_comfyui_and_tunnel(
                method="None",
                port=8190,
                local_only_bind=True,
                comfyui_dir="/tmp/cui",
                detach=True,
                pid_file="/tmp/p.pid",
                log_file="/tmp/l.log",
            )

        self.assertEqual(rc, 0)
        self.assertEqual(mock_run.call_args.kwargs["method"], "None")
        self.assertEqual(mock_run.call_args.kwargs["port"], 8190)
        self.assertTrue(mock_run.call_args.kwargs["local_only_bind"])
        self.assertEqual(mock_run.call_args.kwargs["comfyui_dir"], "/tmp/cui")
        self.assertTrue(mock_run.call_args.kwargs["detach"])
        self.assertEqual(mock_run.call_args.kwargs["pid_file"], "/tmp/p.pid")
        self.assertEqual(mock_run.call_args.kwargs["log_file"], "/tmp/l.log")

    def test_launch_headless_skips_tunnel_and_emits_stages(self):
        from comfycolab import launch_headless

        buf = io.StringIO()
        with patch("comfycolab.launch_setup") as mock_setup, \
             patch("comfycolab.start_comfyui_and_tunnel", return_value=0) as mock_start, \
             patch("comfycolab.start_detached_sync_daemons") as mock_detached_sync, \
             redirect_stdout(buf):
            rc = launch_headless(drive_path="/tmp/d", port=8188, detach=True, sync_output_input=False)

        self.assertEqual(rc, 0)
        mock_setup.assert_called_once()
        self.assertFalse(mock_setup.call_args.kwargs["sync_output_input"])
        self.assertFalse(mock_setup.call_args.kwargs["start_sync_daemons_in_process"])
        self.assertEqual(mock_start.call_args.kwargs["method"], "None")
        self.assertTrue(mock_start.call_args.kwargs["detach"])
        mock_detached_sync.assert_called_once()
        self.assertIn("[COMFYCOLAB_STAGE:LAUNCHING]", buf.getvalue())

    def test_detached_launch_headless_spawns_sync_daemons_without_in_process_threads(self):
        from comfycolab import launch_headless

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_detached_sync_")
        try:
            drive_dir = os.path.join(tmp_dir, "drive_data")
            comfy_dir = os.path.join(tmp_dir, "ComfyUI")
            os.makedirs(drive_dir, exist_ok=True)
            os.makedirs(comfy_dir, exist_ok=True)
            pid_file = os.path.join(tmp_dir, "server.pid")
            sync_pid_file = os.path.join(tmp_dir, "sync.pid")
            log_file = os.path.join(tmp_dir, "comfyui.log")

            with patch("comfycolab.mount_google_drive", return_value=drive_dir), \
                 patch("comfycolab.clone_or_update_comfyui"), \
                 patch("comfycolab.install_system_dependencies"), \
                 patch("comfycolab.install_comfyui_requirements"), \
                 patch("comfycolab.setup_model_symlinks"), \
                 patch("comfycolab.setup_io_directories", return_value=(os.path.join(drive_dir, "input"), os.path.join(drive_dir, "output"))), \
                 patch("comfycolab.setup_user_and_workflows", return_value=os.path.join(drive_dir, "wf")), \
                 patch("comfycolab.start_output_to_input_sync_daemon") as mock_sync_in_proc, \
                 patch("comfycolab.apply_all_patches"), \
                 patch("comfycolab.restore_custom_nodes_backup", return_value=(True, os.path.join(drive_dir, "backup", "custom_nodes_backup.zip"))), \
                 patch("comfycolab.setup_all_custom_nodes", return_value=False), \
                 patch("comfycolab.create_compact_nodes_backup"), \
                 patch("comfycolab.start_custom_nodes_backup_daemon") as mock_bkp_in_proc, \
                 patch("comfycolab.install_custom_nodes_requirements"), \
                 patch("comfycolab.verify_pytorch_cuda"), \
                 patch("comfycolab.ensure_transformers_compatibility"), \
                 patch("comfycolab.start_comfyui_and_tunnel", return_value=0), \
                 patch("comfycolab.sync_daemon.subprocess.Popen") as mock_popen:
                rc = launch_headless(
                    drive_path=drive_dir,
                    comfyui_dir=comfy_dir,
                    use_backup=True,
                    sync_output_input=True,
                    detach=True,
                    pid_file=pid_file,
                    log_file=log_file,
                    sync_pid_file=sync_pid_file,
                )

                self.assertEqual(rc, 0)
                mock_sync_in_proc.assert_not_called()
                mock_bkp_in_proc.assert_not_called()
                mock_popen.assert_called_once()
                spawn_cmd = mock_popen.call_args.args[0]
                self.assertIn("sync-daemons", spawn_cmd)
                self.assertIn(drive_dir, spawn_cmd)
                self.assertIn(comfy_dir, spawn_cmd)
                self.assertIn(pid_file, spawn_cmd)
                self.assertIn(sync_pid_file, spawn_cmd)
                self.assertTrue(mock_popen.call_args.kwargs.get("start_new_session"))
                self.assertTrue(mock_popen.call_args.kwargs.get("close_fds"))

                # When both sync_output_input and use_backup are False, no sync-daemons process is spawned
                mock_popen.reset_mock()
                rc_none = launch_headless(
                    drive_path=drive_dir,
                    comfyui_dir=comfy_dir,
                    use_backup=False,
                    sync_output_input=False,
                    detach=True,
                    pid_file=pid_file,
                    log_file=log_file,
                    sync_pid_file=sync_pid_file,
                )
                self.assertEqual(rc_none, 0)
                mock_popen.assert_not_called()

                # Non-detached mode keeps in-process threads for notebook parity
                rc_fg = launch_headless(
                    drive_path=drive_dir,
                    comfyui_dir=comfy_dir,
                    use_backup=True,
                    sync_output_input=True,
                    detach=False,
                    pid_file=pid_file,
                    log_file=log_file,
                    sync_pid_file=sync_pid_file,
                )
                self.assertEqual(rc_fg, 0)
                mock_sync_in_proc.assert_called_once()
                mock_bkp_in_proc.assert_called_once()
                mock_popen.assert_not_called()
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_sync_daemons_cli_runs_and_stops_when_server_pid_exits(self):
        from comfycolab.tunnel import kill_existing_processes

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_sync_cli_")
        dummy_server = None
        sync_proc = None
        try:
            drive_dir = os.path.join(tmp_dir, "drive_data")
            comfy_dir = os.path.join(tmp_dir, "ComfyUI")
            os.makedirs(os.path.join(comfy_dir, "custom_nodes"), exist_ok=True)
            os.makedirs(drive_dir, exist_ok=True)
            server_pid_file = os.path.join(tmp_dir, "server.pid")
            sync_pid_file = os.path.join(tmp_dir, "sync.pid")

            # Missing pid_file exits immediately with code 0
            rc_missing = cli.main([
                "sync-daemons",
                "--drive-path", drive_dir,
                "--comfyui-dir", comfy_dir,
                "--pid-file", server_pid_file,
                "--sync-pid-file", sync_pid_file,
                "--poll-interval", "0.05",
            ])
            self.assertEqual(rc_missing, 0)
            self.assertFalse(os.path.exists(sync_pid_file))

            # Start dummy server process, spawn real detached sync-daemons CLI, verify it syncs and exits on server exit
            dummy_server = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
            with open(server_pid_file, "w", encoding="utf-8") as pf:
                pf.write(f"{dummy_server.pid}\n")

            env = os.environ.copy()
            env["PYTHONPATH"] = os.path.dirname(CONFIG_DIR)
            sync_proc = subprocess.Popen(
                [
                    sys.executable, "-u", "-m", "comfycolab", "sync-daemons",
                    "--drive-path", drive_dir,
                    "--comfyui-dir", comfy_dir,
                    "--pid-file", server_pid_file,
                    "--sync-pid-file", sync_pid_file,
                    "--no-use-backup",
                    "--poll-interval", "0.05",
                ],
                cwd=os.path.dirname(CONFIG_DIR),
                env=env,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )

            deadline = time.monotonic() + 5.0
            while time.monotonic() < deadline and not os.path.exists(sync_pid_file):
                time.sleep(0.05)
            self.assertTrue(os.path.exists(sync_pid_file), "sync-daemons should write sync_pid_file")
            with open(sync_pid_file, "r", encoding="utf-8") as sf:
                self.assertEqual(int(sf.read().strip()), sync_proc.pid)

            # Drop a file into output/ and verify live sync copies it to input/ in the detached process
            out_file = os.path.join(drive_dir, "output", "render.png")
            with open(out_file, "wb") as f:
                f.write(b"png-bytes")
            in_file = os.path.join(drive_dir, "input", "render.png")
            sync_deadline = time.monotonic() + 5.0
            while time.monotonic() < sync_deadline and not os.path.exists(in_file):
                time.sleep(0.1)
            self.assertTrue(os.path.exists(in_file), "detached sync-daemons should copy output -> input")

            # Terminate dummy server; sync-daemons must exit cleanly and remove sync_pid_file
            dummy_server.terminate()
            dummy_server.wait(timeout=5)
            dummy_server = None
            sync_rc = sync_proc.wait(timeout=5)
            sync_proc = None
            self.assertEqual(sync_rc, 0)
            self.assertFalse(os.path.exists(sync_pid_file))

            # Verify kill_existing_processes stops sync daemon tracked via sync_pid_file
            dummy_server = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
            with open(server_pid_file, "w", encoding="utf-8") as pf:
                pf.write(f"{dummy_server.pid}\n")
            sync_proc = subprocess.Popen(
                [
                    sys.executable, "-u", "-m", "comfycolab", "sync-daemons",
                    "--drive-path", drive_dir,
                    "--comfyui-dir", comfy_dir,
                    "--pid-file", server_pid_file,
                    "--sync-pid-file", sync_pid_file,
                    "--poll-interval", "0.05",
                ],
                cwd=os.path.dirname(CONFIG_DIR),
                env=env,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            kill_deadline = time.monotonic() + 5.0
            while time.monotonic() < kill_deadline and not os.path.exists(sync_pid_file):
                time.sleep(0.05)
            self.assertTrue(os.path.exists(sync_pid_file))

            with patch("comfycolab.tunnel.stop_ssh_tunnel_processes"):
                kill_existing_processes(comfyui_dir=comfy_dir, sync_pid_file=sync_pid_file)
            self.assertIsNotNone(sync_proc.wait(timeout=5))
            sync_proc = None
            self.assertFalse(os.path.exists(sync_pid_file))
        finally:
            for proc in (sync_proc, dummy_server):
                if proc is not None and proc.poll() is None:
                    proc.kill()
                    proc.wait(timeout=2)
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_launch_setup_emits_stage_markers_and_respects_sync_flag(self):
        from comfycolab import launch_setup

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_setup_stages_")
        try:
            drive_in = os.path.join(tmp_dir, "input")
            drive_out = os.path.join(tmp_dir, "output")
            drive_wf = os.path.join(tmp_dir, "workflows")
            buf = io.StringIO()
            with patch("comfycolab.mount_google_drive", return_value=tmp_dir), \
                 patch("comfycolab.clone_or_update_comfyui"), \
                 patch("comfycolab.install_system_dependencies"), \
                 patch("comfycolab.install_comfyui_requirements"), \
                 patch("comfycolab.setup_model_symlinks"), \
                 patch("comfycolab.setup_io_directories", return_value=(drive_in, drive_out)), \
                 patch("comfycolab.setup_user_and_workflows", return_value=drive_wf), \
                 patch("comfycolab.start_output_to_input_sync_daemon") as mock_sync, \
                 patch("comfycolab.apply_all_patches"), \
                 patch("comfycolab.restore_custom_nodes_backup", return_value=(True, os.path.join(tmp_dir, "bkp.zip"))), \
                 patch("comfycolab.setup_all_custom_nodes", return_value=False), \
                 patch("comfycolab.create_compact_nodes_backup"), \
                 patch("comfycolab.start_custom_nodes_backup_daemon"), \
                 patch("comfycolab.install_custom_nodes_requirements"), \
                 patch("comfycolab.verify_pytorch_cuda"), \
                 patch("comfycolab.ensure_transformers_compatibility"), \
                 redirect_stdout(buf):
                launch_setup(drive_path=tmp_dir, use_backup=False, sync_output_input=False)
                mock_sync.assert_not_called()

                launch_setup(drive_path=tmp_dir, use_backup=False, sync_output_input=True)
                mock_sync.assert_called_once_with(drive_out, drive_in)

            out = buf.getvalue()
            markers = [
                "[COMFYCOLAB_STAGE:DRIVE_CHECK]",
                "[COMFYCOLAB_STAGE:COMFY_CORE]",
                "[COMFYCOLAB_STAGE:SYMLINKS]",
                "[COMFYCOLAB_STAGE:PATCHES]",
                "[COMFYCOLAB_STAGE:CUSTOM_NODES]",
            ]
            positions = [out.index(m) for m in markers]
            self.assertEqual(positions, sorted(positions))
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_cli_serve_headless_and_download_subcommands(self):
        with patch("comfycolab.launch_headless", return_value=0) as mock_headless:
            rc = cli.main([
                "serve-headless",
                "--drive-path", "/tmp/drive_data",
                "--port", "8190",
                "--no-update-nodes",
                "--detach",
            ])
        self.assertEqual(rc, 0)
        self.assertEqual(mock_headless.call_args.kwargs["drive_path"], "/tmp/drive_data")
        self.assertEqual(mock_headless.call_args.kwargs["port"], 8190)
        self.assertFalse(mock_headless.call_args.kwargs["update_nodes"])
        self.assertTrue(mock_headless.call_args.kwargs["detach"])
        self.assertTrue(mock_headless.call_args.kwargs["install_video_nodes"])
        self.assertTrue(mock_headless.call_args.kwargs["use_backup"])
        self.assertTrue(mock_headless.call_args.kwargs["sync_output_input"])

        with patch("comfycolab.downloader.load_or_save_tokens", return_value=("", "")), \
             patch("comfycolab.downloader.download_model_file", return_value=True) as mock_dl:
            rc_dl = cli.main([
                "download",
                "--drive-path", "/tmp/drive_data",
                "--url", "https://example.com/model.safetensors",
                "--folder", "loras",
                "--filename", "custom.safetensors",
            ])
        self.assertEqual(rc_dl, 0)
        self.assertEqual(mock_dl.call_args.args[0], "https://example.com/model.safetensors")
        self.assertEqual(mock_dl.call_args.args[1], "loras")
        self.assertEqual(mock_dl.call_args.kwargs["custom_name"], "custom.safetensors")
        self.assertEqual(mock_dl.call_args.kwargs["base_dir"], "/tmp/drive_data")
        self.assertTrue(mock_dl.call_args.kwargs["skip_existing"])

    def test_cli_serve_headless_all_flags_and_download_batch(self):
        with patch("comfycolab.launch_headless", return_value=0) as mock_headless:
            rc = cli.main([
                "serve-headless",
                "--drive-path", "/tmp/d2",
                "--comfyui-dir", "/tmp/cui2",
                "--port", "8199",
                "--no-install-video-nodes",
                "--no-backup",
                "--no-sync-output-input",
                "--no-detach",
                "--extra-args", "--cpu",
            ])
        self.assertEqual(rc, 0)
        self.assertEqual(mock_headless.call_args.kwargs["comfyui_dir"], "/tmp/cui2")
        self.assertFalse(mock_headless.call_args.kwargs["install_video_nodes"])
        self.assertFalse(mock_headless.call_args.kwargs["use_backup"])
        self.assertFalse(mock_headless.call_args.kwargs["sync_output_input"])
        self.assertFalse(mock_headless.call_args.kwargs["detach"])
        self.assertEqual(mock_headless.call_args.kwargs["extra_args"], "--cpu")

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_cli_batch_")
        try:
            batch_path = os.path.join(tmp_dir, "batch_links.txt")
            with open(batch_path, "w", encoding="utf-8") as f:
                f.write("[loras]\nhttps://example.com/a.safetensors | a.safetensors\n")

            with patch("comfycolab.downloader.load_or_save_tokens", return_value=("civ", "hf")), \
                 patch("comfycolab.downloader.process_batch_text", return_value=True) as mock_batch:
                rc_batch = cli.main([
                    "download",
                    "--drive-path", tmp_dir,
                    "--batch-file", batch_path,
                    "--no-skip-existing",
                ])
            self.assertEqual(rc_batch, 0)
            mock_batch.assert_called_once()
            self.assertIn("https://example.com/a.safetensors", mock_batch.call_args.args[0])
            self.assertEqual(mock_batch.call_args.args[1], tmp_dir)
            self.assertEqual(mock_batch.call_args.args[2], "civ")
            self.assertEqual(mock_batch.call_args.args[3], "hf")
            self.assertFalse(mock_batch.call_args.args[4])

            err_buf = io.StringIO()
            with redirect_stderr(err_buf):
                rc_err = cli.main(["download", "--drive-path", tmp_dir])
            self.assertNotEqual(rc_err, 0)

            out_buf = io.StringIO()
            with redirect_stdout(out_buf):
                rc_doc = cli.main(["doctor", "--data-dir", tmp_dir])
            self.assertEqual(rc_doc, 0)
            doc_json = json.loads(out_buf.getvalue())
            self.assertTrue(doc_json["data_dir_exists"])
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_remote_bootstrap_script_layout_flags_and_reattach(self):
        script_path = os.path.join(REPO_ROOT, "scripts", "remote_bootstrap.sh")
        self.assertTrue(os.path.isfile(script_path), "remote_bootstrap.sh missing")
        self.assertTrue(os.access(script_path, os.X_OK), "remote_bootstrap.sh must be executable")
        syntax = subprocess.run(["bash", "-n", script_path], capture_output=True, text=True)
        self.assertEqual(syntax.returncode, 0, syntax.stderr)

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_bootstrap_")
        try:
            bin_dir = os.path.join(tmp_dir, "bin")
            os.makedirs(bin_dir, exist_ok=True)
            record_file = os.path.join(tmp_dir, "python_calls.txt")
            tail_file = os.path.join(tmp_dir, "tail_calls.txt")

            # Fake git (no-op)
            with open(os.path.join(bin_dir, "git"), "w", encoding="utf-8") as f:
                f.write("#!/usr/bin/env bash\nexit 0\n")
            os.chmod(os.path.join(bin_dir, "git"), 0o755)

            # Fake python3 recording PYTHONPATH and argv
            with open(os.path.join(bin_dir, "python3"), "w", encoding="utf-8") as f:
                f.write(
                    "#!/usr/bin/env bash\n"
                    f"printf '%s|%s\\n' \"${{PYTHONPATH:-}}\" \"$*\" >> '{record_file}'\n"
                    "exit 0\n"
                )
            os.chmod(os.path.join(bin_dir, "python3"), 0o755)

            # Fake tail recording invocation and exiting immediately
            with open(os.path.join(bin_dir, "tail"), "w", encoding="utf-8") as f:
                f.write(
                    "#!/usr/bin/env bash\n"
                    f"printf '%s\\n' \"$*\" >> '{tail_file}'\n"
                    "exit 0\n"
                )
            os.chmod(os.path.join(bin_dir, "tail"), 0o755)

            # Fake curl failing (fresh launch)
            with open(os.path.join(bin_dir, "curl"), "w", encoding="utf-8") as f:
                f.write("#!/usr/bin/env bash\nexit 1\n")
            os.chmod(os.path.join(bin_dir, "curl"), 0o755)

            # 1) Monorepo layout: repo_mono/ComfyColab_App/comfycolab
            repo_mono = os.path.join(tmp_dir, "repo_mono")
            os.makedirs(os.path.join(repo_mono, ".git"), exist_ok=True)
            os.makedirs(os.path.join(repo_mono, "ComfyColab_App", "comfycolab"), exist_ok=True)
            pid_file = os.path.join(tmp_dir, "server.pid")
            log_file = os.path.join(tmp_dir, "comfyui.log")
            session_meta_file = os.path.join(tmp_dir, "session_meta.json")

            env = os.environ.copy()
            env["PATH"] = f"{bin_dir}:{env.get('PATH', '')}"
            env["COMFYCOLAB_REPO_DIR"] = repo_mono
            env["COMFYCOLAB_PID_FILE"] = pid_file
            env["COMFYCOLAB_LOG_FILE"] = log_file
            env["COMFYCOLAB_SESSION_META_FILE"] = session_meta_file

            res1 = subprocess.run(
                [
                    "bash",
                    script_path,
                    "--drive-path", "/tmp/d_mono",
                    "--port", "8191",
                    "--update-nodes", "0",
                    "--install-video-nodes", "0",
                    "--use-backup", "0",
                    "--sync-output-input", "0",
                ],
                env=env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res1.returncode, 0, res1.stderr)
            self.assertIn("[COMFYCOLAB_STAGE:REPO_SYNC]", res1.stdout)
            with open(record_file, "r", encoding="utf-8") as f:
                py_call = f.read().strip()
            self.assertIn(os.path.join(repo_mono, "ComfyColab_App") + "|", py_call)
            self.assertIn("serve-headless", py_call)
            self.assertIn("--port 8191", py_call)
            self.assertIn("--no-update-nodes", py_call)
            self.assertIn("--no-install-video-nodes", py_call)
            self.assertIn("--no-backup", py_call)
            self.assertIn("--no-sync-output-input", py_call)
            self.assertIn("--detach", py_call)
            with open(tail_file, "r", encoding="utf-8") as f:
                self.assertIn(f"-n 100 -F {log_file}", f.read())

            # 2) Standalone layout: repo_root/comfycolab
            repo_root = os.path.join(tmp_dir, "repo_root")
            os.makedirs(os.path.join(repo_root, ".git"), exist_ok=True)
            os.makedirs(os.path.join(repo_root, "comfycolab"), exist_ok=True)
            open(record_file, "w", encoding="utf-8").close()
            env["COMFYCOLAB_REPO_DIR"] = repo_root

            res2 = subprocess.run(
                ["bash", script_path, "--port", "8188"],
                env=env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res2.returncode, 0, res2.stderr)
            with open(record_file, "r", encoding="utf-8") as f:
                py_call2 = f.read().strip()
            self.assertTrue(py_call2.startswith(repo_root + "|"), py_call2)
            self.assertIn("--update-nodes", py_call2)

            # 3) Re-attach scenario: live PID + healthy curl
            open(record_file, "w", encoding="utf-8").close()
            with open(os.path.join(bin_dir, "curl"), "w", encoding="utf-8") as f:
                f.write("#!/usr/bin/env bash\nexit 0\n")
            os.chmod(os.path.join(bin_dir, "curl"), 0o755)
            with open(pid_file, "w", encoding="utf-8") as f:
                f.write(str(os.getpid()))

            res3 = subprocess.run(
                ["bash", script_path, "--port", "8188"],
                env=env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res3.returncode, 0, res3.stderr)
            self.assertIn("[COMFYCOLAB_STAGE:REATTACHED]", res3.stdout)
            self.assertIn("[COMFYCOLAB_STAGE:READY]", res3.stdout)
            with open(record_file, "r", encoding="utf-8") as f:
                self.assertEqual(f.read().strip(), "", "Re-attach must not re-run serve-headless")
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_fast_boot_sageattention_binary_only_and_no_compile_bytecode(self):
        from comfycolab.custom_nodes import install_custom_nodes_requirements
        from comfycolab.environment import install_comfyui_requirements

        calls = []

        def fake_run(cmd, **kwargs):
            calls.append(list(cmd))
            return subprocess.CompletedProcess(cmd, 0, stdout="", stderr="")

        tmp_dir = tempfile.mkdtemp(prefix="fast_boot_env_")
        try:
            custom_nodes_dir = os.path.join(tmp_dir, "custom_nodes")
            node_dir = os.path.join(custom_nodes_dir, "node_a")
            os.makedirs(node_dir, exist_ok=True)
            with open(os.path.join(node_dir, "requirements.txt"), "w", encoding="utf-8") as f:
                f.write("einops>=0.7.0\n")

            with patch("comfycolab.environment.importlib.util.find_spec", side_effect=lambda name: None if name == "sageattention" else object()), \
                 patch("comfycolab.environment._get_gpu_compute_capability", return_value=(8, 0)), \
                 patch("comfycolab.environment.subprocess.run", side_effect=fake_run), \
                 patch("comfycolab.custom_nodes.subprocess.run", side_effect=fake_run):
                install_comfyui_requirements(tmp_dir)
                install_custom_nodes_requirements(custom_nodes_dir)

            sage_calls = [c for c in calls if "sageattention" in c]
            self.assertEqual(len(sage_calls), 1)
            self.assertIn("--only-binary=:all:", sage_calls[0])

            node_calls = [c for c in calls if "rotary-embedding-torch>=0.5.3" in c]
            self.assertEqual(len(node_calls), 1)
            self.assertIn("-r", node_calls[0])
            self.assertNotIn("--compile-bytecode", node_calls[0])
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_migrate_and_flatten_storage_skips_walk_when_already_flat(self):
        from comfycolab.storage import migrate_and_flatten_storage

        tmp_dir = tempfile.mkdtemp(prefix="fast_boot_flat_")
        try:
            in_dir = os.path.join(tmp_dir, "input")
            out_dir = os.path.join(tmp_dir, "output")
            os.makedirs(os.path.join(in_dir, "pixaroma", "sub"), exist_ok=True)
            os.makedirs(out_dir, exist_ok=True)
            with open(os.path.join(out_dir, "flat.png"), "w", encoding="utf-8") as f:
                f.write("ok")

            with patch("comfycolab.storage._flatten_directory_safely") as mock_flatten:
                migrate_and_flatten_storage(in_dir, out_dir)
                self.assertEqual(mock_flatten.call_count, 0)

                os.makedirs(os.path.join(in_dir, "nested_batch"), exist_ok=True)
                migrate_and_flatten_storage(in_dir, out_dir)
                self.assertEqual(mock_flatten.call_count, 1)
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_universal_media_hook_caches_10s_and_invalidates_on_mtime(self):
        tmp_dir = tempfile.mkdtemp(prefix="fast_boot_patch_")
        try:
            in_dir = os.path.join(tmp_dir, "input")
            os.makedirs(in_dir, exist_ok=True)
            with open(os.path.join(in_dir, "a.png"), "w", encoding="utf-8") as f:
                f.write("1")

            fp_path = os.path.join(tmp_dir, "folder_paths.py")
            with open(fp_path, "w", encoding="utf-8") as f:
                f.write(
                    f"""
import os
def get_input_directory():
    return {in_dir!r}
def get_filename_list(folder_name):
    return []
def get_annotated_filepath(name, default_dir=None):
    return os.path.join(default_dir or get_input_directory(), name)
"""
                )

            patch_universal_multimedia_hook(tmp_dir)
            ns = {}
            with open(fp_path, "r", encoding="utf-8") as f:
                exec(compile(f.read(), fp_path, "exec"), ns)

            real_scandir = os.scandir
            scan_count = 0

            def counting_scandir(path="."):
                nonlocal scan_count
                scan_count += 1
                return real_scandir(path)

            now_box = [100.0]
            with patch("os.scandir", side_effect=counting_scandir), \
                 patch.object(ns["_universal_time"], "monotonic", side_effect=lambda: now_box[0]):
                first = ns["get_filename_list"]("input")
                self.assertEqual(first, ["a.png"])
                self.assertEqual(scan_count, 1)

                now_box[0] = 105.0  # < 10s & same mtime -> cache hit
                second = ns["get_filename_list"]("input")
                self.assertEqual(second, ["a.png"])
                self.assertEqual(scan_count, 1)

                with open(os.path.join(in_dir, "b.mp4"), "w", encoding="utf-8") as f:
                    f.write("2")
                stat_res = os.stat(in_dir)
                os.utime(in_dir, (stat_res.st_atime + 2, stat_res.st_mtime + 2))
                third = ns["get_filename_list"]("input")
                self.assertEqual(third, ["a.png", "b.mp4"])
                self.assertEqual(scan_count, 2)
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_comfyreel_excluded_from_backup_sqlite_patched_and_synced(self):
        import sqlite3
        from comfycolab.custom_nodes import COMFYREEL_PINNED_COMMIT, install_comfyreel_if_enabled
        from comfycolab.patches import patch_comfyreel_sqlite
        from comfycolab.sync_daemon import (
            start_comfyreel_sqlite_sync_daemon,
            stop_sync_daemons,
            sync_comfyreel_sqlite_once,
        )

        self.assertTrue(COMFYREEL_PINNED_COMMIT.startswith("58c4d78"))
        tmp_dir = tempfile.mkdtemp(prefix="comfyreel_test_")
        try:
            comfy_dir = os.path.join(tmp_dir, "ComfyUI")
            custom_nodes_dir = os.path.join(comfy_dir, "custom_nodes")
            drive_dir = os.path.join(tmp_dir, "DriveData")
            keep_dir = os.path.join(custom_nodes_dir, "SomeNormalNode")
            reel_api_dir = os.path.join(custom_nodes_dir, "ComfyReel", "api")
            os.makedirs(keep_dir, exist_ok=True)
            os.makedirs(reel_api_dir, exist_ok=True)
            os.makedirs(drive_dir, exist_ok=True)

            with open(os.path.join(keep_dir, "node.py"), "w", encoding="utf-8") as f:
                f.write("print('ok')\n")
            with open(os.path.join(custom_nodes_dir, "ComfyReel", "bundle.js"), "w", encoding="utf-8") as f:
                f.write("heavy-static")

            # 1) Opt-out default does not clone or modify anything
            self.assertFalse(install_comfyreel_if_enabled(comfy_dir, drive_dir, enabled=False))

            # 2) Backup excludes ComfyReel folder completely
            rel_files = [rel for _, rel in _iter_backup_files(custom_nodes_dir)]
            self.assertIn("SomeNormalNode/node.py", rel_files)
            self.assertFalse(any(rel.startswith("ComfyReel") for rel in rel_files), rel_files)

            # 3) SQLite FUSE-safe patch redirects sqlite3.connect to COMFYREEL_LOCAL_DB_PATH and is idempotent
            db_py = os.path.join(reel_api_dir, "db.py")
            fuse_db = os.path.join(tmp_dir, "drive_fuse_should_not_be_opened.db")
            local_db = os.path.join(tmp_dir, "local_nvme", "data.db")
            drive_db = os.path.join(drive_dir, "comfyreel", "data.db")
            with open(db_py, "w", encoding="utf-8") as f:
                f.write(
                    f"import sqlite3\n"
                    f"def open_db():\n"
                    f"    conn = sqlite3.connect({fuse_db!r}, check_same_thread=False)\n"
                    f"    conn.execute('CREATE TABLE IF NOT EXISTS projects (id INTEGER PRIMARY KEY, name TEXT)')\n"
                    f"    conn.execute(\"INSERT INTO projects (name) VALUES ('demo')\")\n"
                    f"    conn.commit()\n"
                    f"    return conn\n"
                )

            self.assertTrue(patch_comfyreel_sqlite(comfy_dir))
            self.assertFalse(patch_comfyreel_sqlite(comfy_dir))

            ns = {}
            with open(db_py, "r", encoding="utf-8") as f:
                exec(compile(f.read(), db_py, "exec"), ns)
            with patch.dict(os.environ, {"COMFYREEL_LOCAL_DB_PATH": local_db}):
                c = ns["open_db"]()
                c.close()

            self.assertFalse(os.path.exists(fuse_db))
            self.assertTrue(os.path.isfile(local_db))

            # 4) sqlite3.backup() sync copies committed rows atomically to Drive & daemon skips unchanged mtime
            self.assertTrue(sync_comfyreel_sqlite_once(local_db, drive_db))
            self.assertTrue(os.path.isfile(drive_db))
            with closing(sqlite3.connect(drive_db)) as check_conn:
                rows = check_conn.execute("SELECT name FROM projects").fetchall()
            self.assertEqual(rows, [("demo",)])

            # Add row to local_db and run daemon brief cycle -> flush on stop
            with closing(sqlite3.connect(local_db)) as wconn:
                wconn.execute("INSERT INTO projects (name) VALUES ('demo2')")
                wconn.commit()
            start_comfyreel_sqlite_sync_daemon(local_db, drive_db, interval=0.05)
            time.sleep(0.12)
            stop_sync_daemons(join_timeout=1.0)
            with closing(sqlite3.connect(drive_db)) as check_conn2:
                rows2 = check_conn2.execute("SELECT name FROM projects ORDER BY id").fetchall()
            self.assertEqual(rows2, [("demo",), ("demo2",)])

            # 5) CLI flags opt-in plumbing
            with patch("comfycolab.launch_headless", return_value=0) as mock_headless:
                rc = cli.main(["serve-headless", "--install-comfyreel"])
            self.assertEqual(rc, 0)
            self.assertTrue(mock_headless.call_args.kwargs["install_comfyreel"])
            with patch("comfycolab.launch_headless", return_value=0) as mock_headless_default:
                rc_def = cli.main(["serve-headless"])
            self.assertEqual(rc_def, 0)
            self.assertFalse(mock_headless_default.call_args.kwargs["install_comfyreel"])

            # 6) remote_bootstrap.sh --install-comfyreel 1 forwarding
            script_path = os.path.join(REPO_ROOT, "scripts", "remote_bootstrap.sh")
            with open(script_path, "r", encoding="utf-8") as f:
                script_text = f.read()
            self.assertIn("--install-comfyreel", script_text)
            self.assertIn("--no-install-comfyreel", script_text)
        finally:
            stop_sync_daemons(join_timeout=1.0)
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_tailscale_serve_only_hybrid_fallback_cli_and_reattach_replay(self):
        from comfycolab.ssh_tunnel import start_tailscale_serve_only

        tmp_dir = tempfile.mkdtemp(prefix="tailscale_hybrid_")
        try:
            drive_dir = os.path.join(tmp_dir, "drive")
            os.makedirs(drive_dir, exist_ok=True)
            pid_file = os.path.join(tmp_dir, "ts.pid")
            url_file = os.path.join(tmp_dir, "ts_url.txt")

            class _DummyProc:
                pid = 42424

            ts_commands = []

            def fake_run(cmd, **kwargs):
                cmd_list = list(cmd) if not isinstance(cmd, str) else [cmd]
                ts_commands.append(cmd_list)
                if "ip" in cmd_list:
                    return subprocess.CompletedProcess(cmd, 0, stdout="100.64.12.34\n", stderr="")
                if "status" in cmd_list:
                    return subprocess.CompletedProcess(
                        cmd,
                        0,
                        stdout=json.dumps({"Self": {"DNSName": "my-colab.tailnet-abc.ts.net."}}),
                        stderr="",
                    )
                return subprocess.CompletedProcess(cmd, 0, stdout="", stderr="")

            def fake_popen(cmd, **kwargs):
                ts_commands.append(list(cmd))
                return _DummyProc()

            out_buf = io.StringIO()
            with patch("comfycolab.ssh_tunnel.ensure_tailscale_installed", return_value=True), \
                 patch("comfycolab.ssh_tunnel._wait_file", return_value=True), \
                 patch("comfycolab.ssh_tunnel.subprocess.Popen", side_effect=fake_popen), \
                 patch("comfycolab.ssh_tunnel.subprocess.run", side_effect=fake_run), \
                 redirect_stdout(out_buf):
                payload = start_tailscale_serve_only(
                    data_dir=drive_dir,
                    comfy_port=8188,
                    tailscale_auth_key="tskey-auth-test-token",
                    tailscale_hostname="my-colab",
                    detach=True,
                    pid_file=pid_file,
                    url_file=url_file,
                )

            stdout_str = out_buf.getvalue()
            self.assertIn("[COMFYCOLAB_TAILSCALE_URL:https://my-colab.tailnet-abc.ts.net]", stdout_str)
            self.assertEqual(payload["direct_url"], "https://my-colab.tailnet-abc.ts.net")
            self.assertTrue(os.path.isfile(pid_file))
            with open(pid_file, "r", encoding="utf-8") as f:
                self.assertEqual(f.read().strip(), "42424")
            with open(url_file, "r", encoding="utf-8") as f:
                self.assertEqual(f.read().strip(), "https://my-colab.tailnet-abc.ts.net")
            self.assertFalse(any("sshd" in " ".join(c) for c in ts_commands))

            # Fallback to SSH when Tailscale raises an error inside launch_headless
            from comfycolab import launch_headless
            err_buf = io.StringIO()
            with patch("comfycolab.launch_setup"), \
                 patch("comfycolab.start_comfyui_and_tunnel", return_value=0), \
                 patch("comfycolab.start_detached_sync_daemons"), \
                 patch("comfycolab.ssh_tunnel.start_tailscale_serve_only", side_effect=RuntimeError("no tailnet")), \
                 redirect_stdout(err_buf):
                code = launch_headless(
                    drive_path=drive_dir,
                    detach=True,
                    sync_output_input=False,
                    use_backup=False,
                    enable_tailscale=True,
                    tailscale_hostname="my-colab",
                )
            self.assertEqual(code, 0)
            self.assertIn("Tailscale Hybrid", err_buf.getvalue())

            # CLI flags plumbing
            with patch("comfycolab.launch_headless", return_value=0) as mock_headless:
                rc = cli.main(["serve-headless", "--enable-tailscale", "--tailscale-hostname", "my-colab"])
            self.assertEqual(rc, 0)
            self.assertTrue(mock_headless.call_args.kwargs["enable_tailscale"])
            self.assertEqual(mock_headless.call_args.kwargs["tailscale_hostname"], "my-colab")

            with patch("comfycolab.launch_headless", return_value=0) as mock_headless_default:
                cli.main(["serve-headless"])
            self.assertFalse(mock_headless_default.call_args.kwargs["enable_tailscale"])

            # remote_bootstrap.sh flag forwarding & re-attach replay
            bin_dir = os.path.join(tmp_dir, "bin")
            repo_dir = os.path.join(tmp_dir, "repo")
            os.makedirs(bin_dir, exist_ok=True)
            os.makedirs(os.path.join(repo_dir, ".git"), exist_ok=True)
            os.makedirs(os.path.join(repo_dir, "ComfyColab_App", "comfycolab"), exist_ok=True)
            py_record = os.path.join(tmp_dir, "py_calls.txt")
            bs_pid = os.path.join(tmp_dir, "bs_server.pid")
            bs_log = os.path.join(tmp_dir, "bs.log")

            for exe, body in (
                ("git", "#!/usr/bin/env bash\nexit 0\n"),
                ("python3", f"#!/usr/bin/env bash\nprintf '%s\\n' \"$*\" >> '{py_record}'\nexit 0\n"),
                ("tail", "#!/usr/bin/env bash\nexit 0\n"),
                ("curl", "#!/usr/bin/env bash\nexit 1\n"),
            ):
                p = os.path.join(bin_dir, exe)
                with open(p, "w", encoding="utf-8") as f:
                    f.write(body)
                os.chmod(p, 0o755)

            env = os.environ.copy()
            env["PATH"] = f"{bin_dir}:{env.get('PATH', '')}"
            env["COMFYCOLAB_REPO_DIR"] = repo_dir
            env["COMFYCOLAB_PID_FILE"] = bs_pid
            env["COMFYCOLAB_LOG_FILE"] = bs_log
            env["COMFYCOLAB_TAILSCALE_URL_FILE"] = url_file

            script_path = os.path.join(REPO_ROOT, "scripts", "remote_bootstrap.sh")
            res1 = subprocess.run(
                [
                    "bash", script_path,
                    "--enable-tailscale", "1",
                    "--tailscale-hostname", "my-colab",
                ],
                env=env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res1.returncode, 0, res1.stderr)
            with open(py_record, "r", encoding="utf-8") as f:
                py_line = f.read()
            self.assertIn("--enable-tailscale", py_line)
            self.assertIn("--tailscale-hostname my-colab", py_line)

            # Re-attach with URL file present -> replays [COMFYCOLAB_TAILSCALE_URL:...]
            with open(os.path.join(bin_dir, "curl"), "w", encoding="utf-8") as f:
                f.write("#!/usr/bin/env bash\nexit 0\n")
            os.chmod(os.path.join(bin_dir, "curl"), 0o755)
            with open(bs_pid, "w", encoding="utf-8") as f:
                f.write(str(os.getpid()))
            res2 = subprocess.run(["bash", script_path], env=env, capture_output=True, text=True)
            self.assertEqual(res2.returncode, 0, res2.stderr)
            self.assertIn("[COMFYCOLAB_STAGE:REATTACHED]", res2.stdout)
            self.assertIn("[COMFYCOLAB_TAILSCALE_URL:https://my-colab.tailnet-abc.ts.net]", res2.stdout)

            # Re-attach with ENABLE_TAILSCALE=1 and missing URL file -> hot-starts Tailscale serve
            os.remove(url_file)
            open(py_record, "w", encoding="utf-8").close()
            env["COMFYCOLAB_TAILSCALE_PID_FILE"] = os.path.join(tmp_dir, "missing_tailscaled.pid")
            res3 = subprocess.run(
                ["bash", script_path, "--enable-tailscale", "1", "--tailscale-hostname", "my-colab"],
                env=env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res3.returncode, 0, res3.stderr)
            self.assertIn("[COMFYCOLAB_STAGE:REATTACHED]", res3.stdout)
            self.assertIn("[COMFYCOLAB_STAGE:READY]", res3.stdout)
            with open(py_record, "r", encoding="utf-8") as f:
                hot_call = f.read()
            self.assertIn("my-colab", hot_call)
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_fast_manifest_diff_skips_unchanged_and_updates_extra_user_nodes(self):
        from comfycolab.custom_nodes import (
            export_custom_nodes_manifest,
            load_custom_nodes_manifest,
            setup_all_custom_nodes,
        )

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_fast_diff_")
        try:
            custom_nodes = os.path.join(tmp_dir, "custom_nodes")
            manifest_path = os.path.join(tmp_dir, "backup", "custom_nodes_manifest.json")
            os.makedirs(os.path.dirname(manifest_path), exist_ok=True)

            # Node A & B restored from backup (no .git); UserExtra has .git; ComfyReel excluded
            node_a = os.path.join(custom_nodes, "NodeA")
            node_b = os.path.join(custom_nodes, "NodeB")
            user_extra = os.path.join(custom_nodes, "UserExtra")
            reel_dir = os.path.join(custom_nodes, "ComfyReel")
            for p in (node_a, node_b, os.path.join(user_extra, ".git"), reel_dir):
                os.makedirs(p, exist_ok=True)

            with open(manifest_path, "w", encoding="utf-8") as f:
                json.dump(
                    {
                        "NodeA": {"url": "https://example.com/NodeA.git", "commit": "aaa111"},
                        "NodeB": {"url": "https://example.com/NodeB.git", "commit": "bbb111"},
                    },
                    f,
                )

            # Preserves url/commit when .git is absent
            preserved = export_custom_nodes_manifest(custom_nodes, manifest_path)
            self.assertEqual(preserved["NodeA"], {"url": "https://example.com/NodeA.git", "commit": "aaa111"})

            head_state = {user_extra: "ccc111"}
            git_calls = []

            def fake_run(cmd, **kwargs):
                git_calls.append(list(cmd))
                if cmd[:2] == ["git", "ls-remote"]:
                    url = cmd[2]
                    if "NodeA" in url:
                        return subprocess.CompletedProcess(cmd, 0, stdout="aaa111\tHEAD\n", stderr="")
                    if "NodeB" in url:
                        return subprocess.CompletedProcess(cmd, 0, stdout="bbb222\tHEAD\n", stderr="")
                    if "UserExtra" in url:
                        return subprocess.CompletedProcess(cmd, 0, stdout="ccc222\tHEAD\n", stderr="")
                if len(cmd) >= 4 and cmd[:2] == ["git", "-C"]:
                    repo = cmd[2]
                    action = cmd[3:]
                    if action == ["remote", "get-url", "origin"]:
                        return subprocess.CompletedProcess(cmd, 0, stdout="https://example.com/UserExtra.git\n", stderr="")
                    if action == ["rev-parse", "HEAD"]:
                        return subprocess.CompletedProcess(cmd, 0, stdout=head_state.get(repo, "") + "\n", stderr="")
                    if action[:2] == ["reset", "--hard"]:
                        if repo == node_b:
                            head_state[repo] = "bbb222"
                        elif repo == user_extra:
                            head_state[repo] = "ccc222"
                        return subprocess.CompletedProcess(cmd, 0, stdout="", stderr="")
                    return subprocess.CompletedProcess(cmd, 0, stdout="", stderr="")
                return subprocess.CompletedProcess(cmd, 0, stdout="", stderr="")

            mock_cfg = {
                "core_nodes": [
                    {"name": "NodeA", "url": "https://example.com/NodeA.git"},
                    {"name": "NodeB", "url": "https://example.com/NodeB.git"},
                ],
                "video_nodes": [],
            }
            with patch("comfycolab.custom_nodes.load_default_nodes", return_value=mock_cfg), \
                 patch("comfycolab.custom_nodes.ensure_pixaroma_latest", return_value=False), \
                 patch("comfycolab.custom_nodes.patch_vhs_loadvideo"), \
                 patch("comfycolab.custom_nodes.subprocess.run", side_effect=fake_run):
                changed = setup_all_custom_nodes(
                    custom_nodes,
                    update_nodes=True,
                    install_video_nodes=False,
                    manifest_path=manifest_path,
                )

            self.assertTrue(changed)
            # NodeA matched remote HEAD via ls-remote -> never fetched/initialized
            self.assertFalse(any(c[:3] == ["git", "-C", node_a] and "fetch" in c for c in git_calls))
            # NodeB and UserExtra updated to remote HEAD
            self.assertTrue(any(c[:3] == ["git", "-C", node_b] and "fetch" in c for c in git_calls))
            self.assertTrue(any(c[:3] == ["git", "-C", user_extra] and "fetch" in c for c in git_calls))
            # ComfyReel excluded from user extra discovery
            self.assertFalse(any(reel_dir in c for c in git_calls))

            updated_manifest = load_custom_nodes_manifest(manifest_path)
            self.assertEqual(updated_manifest["NodeA"]["commit"], "aaa111")
            self.assertEqual(updated_manifest["UserExtra"]["commit"], "ccc222")
            self.assertEqual(updated_manifest["UserExtra"]["url"], "https://example.com/UserExtra.git")
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_pixaroma_fast_manifest_skip_without_git_dir(self):
        tmp_dir = tempfile.mkdtemp(prefix="pix_fast_skip_")
        try:
            custom_nodes = os.path.join(tmp_dir, "custom_nodes")
            pix_dir = os.path.join(custom_nodes, "ComfyUI-Pixaroma")
            os.makedirs(pix_dir, exist_ok=True)
            calls = []

            def fake_run(cmd, **kwargs):
                calls.append(list(cmd))
                if cmd[:2] == ["git", "ls-remote"]:
                    return subprocess.CompletedProcess(cmd, 0, stdout="pix111\tHEAD\n", stderr="")
                return subprocess.CompletedProcess(cmd, 0, stdout="", stderr="")

            with patch("comfycolab.custom_nodes.subprocess.run", side_effect=fake_run):
                changed = ensure_pixaroma_latest(custom_nodes, known_commit="pix111")

            self.assertFalse(changed)
            self.assertEqual(len(calls), 1)
            self.assertEqual(calls[0][:2], ["git", "ls-remote"])
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_comfyreel_always_latest_and_optional_env_pin(self):
        from comfycolab.custom_nodes import install_comfyreel_if_enabled

        tmp_dir = tempfile.mkdtemp(prefix="comfyreel_latest_")
        try:
            comfy_dir = os.path.join(tmp_dir, "ComfyUI")
            drive_dir = os.path.join(tmp_dir, "DriveData")
            reel_dir = os.path.join(comfy_dir, "custom_nodes", "ComfyReel")
            os.makedirs(os.path.join(reel_dir, ".git"), exist_ok=True)
            os.makedirs(drive_dir, exist_ok=True)

            calls = []
            state = {"head": "old111"}

            def fake_run(cmd, **kwargs):
                calls.append(list(cmd))
                if cmd[:2] == ["git", "ls-remote"]:
                    return subprocess.CompletedProcess(cmd, 0, stdout="new222\tHEAD\n", stderr="")
                if len(cmd) >= 4 and cmd[:2] == ["git", "-C"]:
                    if cmd[3:] == ["rev-parse", "HEAD"]:
                        return subprocess.CompletedProcess(cmd, 0, stdout=state["head"] + "\n", stderr="")
                    if cmd[3:5] == ["reset", "--hard"]:
                        state["head"] = "new222"
                    elif cmd[3:5] == ["checkout", "--detach"]:
                        state["head"] = cmd[5]
                return subprocess.CompletedProcess(cmd, 0, stdout="", stderr="")

            with patch.dict(os.environ, {"COMFYCOLAB_COMFYREEL_COMMIT": ""}), \
                 patch("comfycolab.custom_nodes.subprocess.run", side_effect=fake_run):
                ok = install_comfyreel_if_enabled(comfy_dir, drive_dir, enabled=True)
            self.assertTrue(ok)
            self.assertEqual(state["head"], "new222")
            self.assertTrue(any("fetch" in c and "HEAD" in c for c in calls))

            # Env pin override triggers checkout --detach to pinned commit
            calls.clear()
            with patch.dict(os.environ, {"COMFYCOLAB_COMFYREEL_COMMIT": "custompin123"}), \
                 patch("comfycolab.custom_nodes.subprocess.run", side_effect=fake_run):
                ok_pin = install_comfyreel_if_enabled(comfy_dir, drive_dir, enabled=True)
            self.assertTrue(ok_pin)
            self.assertEqual(state["head"], "custompin123")
            self.assertTrue(any("custompin123" in c for c in calls))
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_install_comfyui_requirements_sha256_stamp_cache(self):
        import hashlib
        from comfycolab.environment import install_comfyui_requirements

        tmp_dir = tempfile.mkdtemp(prefix="reqs_stamp_")
        stamp_key = hashlib.sha1(os.path.abspath(tmp_dir).encode("utf-8")).hexdigest()[:12]
        stamp_path = os.path.join(tempfile.gettempdir(), f"comfycolab_core_reqs_{stamp_key}.sha256")
        if os.path.exists(stamp_path):
            os.remove(stamp_path)
        try:
            req_path = os.path.join(tmp_dir, "requirements.txt")
            with open(req_path, "w", encoding="utf-8") as f:
                f.write("numpy>=1.26.0\ntorch>=2.4.0\n")

            pip_calls = []

            def fake_run(cmd, **kwargs):
                pip_calls.append(list(cmd))
                return subprocess.CompletedProcess(cmd, 0, stdout="", stderr="")

            with patch("comfycolab.environment.importlib.util.find_spec", return_value=object()), \
                 patch("comfycolab.environment.get_pytorch_cuda_index_url", return_value="https://download.pytorch.org/whl/cu124"), \
                 patch("comfycolab.environment.subprocess.run", side_effect=fake_run):
                install_comfyui_requirements(tmp_dir)
                self.assertEqual(len(pip_calls), 1)
                self.assertTrue(os.path.isfile(stamp_path))
                self.assertFalse(os.path.exists(os.path.join(tmp_dir, ".comfycolab_core_reqs.sha256")))

                # Second call skips unchanged requirements.txt
                install_comfyui_requirements(tmp_dir)
                self.assertEqual(len(pip_calls), 1)

                # Changing requirements.txt invalidates stamp cache
                with open(req_path, "a", encoding="utf-8") as f:
                    f.write("einops>=0.7.0\n")
                install_comfyui_requirements(tmp_dir)
                self.assertEqual(len(pip_calls), 2)
        finally:
            if os.path.exists(stamp_path):
                os.remove(stamp_path)
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_ultra_notebook_exposes_comfyreel_toggle(self):
        import ast
        nb_path = os.path.join(REPO_ROOT, "ComfyUI_Colab_Ultra.ipynb")
        with open(nb_path, "r", encoding="utf-8") as f:
            nb = json.load(f)
        code = "".join(nb["cells"][1]["source"])
        ast.parse(code)
        self.assertIn("Install_ComfyReel = False", code)
        self.assertIn("install_comfyreel=Install_ComfyReel", code)

    def test_canonical_model_folders_match_swift_and_remote_bootstrap_syntax(self):
        with open(os.path.join(CONFIG_DIR, "model_folders.json"), "r", encoding="utf-8") as f:
            json_folders = [
                entry[len("models/"):] if entry.startswith("models/") else entry
                for entry in json.load(f)
            ]

        telemetry_swift_path = os.path.join(
            REPO_ROOT,
            "macos",
            "ComfyColab",
            "Sources",
            "ComfyColabCore",
            "Models",
            "TelemetryModels.swift",
        )
        with open(telemetry_swift_path, "r", encoding="utf-8") as f:
            swift_src = f.read()

        match = re.search(
            r"public static let canonicalFolders:\s*\[String\]\s*=\s*\[(.*?)\]",
            swift_src,
            re.DOTALL,
        )
        self.assertIsNotNone(match, "canonicalFolders array not found in TelemetryModels.swift")
        swift_folders = re.findall(r'"([^"]+)"', match.group(1))
        self.assertEqual(swift_folders, json_folders)

        if shutil.which("bash"):
            bootstrap_path = os.path.join(REPO_ROOT, "scripts", "remote_bootstrap.sh")
            res = subprocess.run(["bash", "-n", bootstrap_path], capture_output=True, text=True, check=False)
            self.assertEqual(res.returncode, 0, f"bash -n failed: {res.stderr}")

    def test_storage_health_cleanup_and_sageattention_flag(self):
        from comfycolab.environment import install_comfyui_requirements
        from comfycolab.storage import cleanup_junk_and_caches, inspect_storage_health

        tmp_dir = tempfile.mkdtemp(prefix="storage_cleanup_")
        try:
            drive_dir = os.path.join(tmp_dir, "drive")
            tmp_work = os.path.join(tmp_dir, "tmp")
            pip_cache = os.path.join(tmp_dir, "pip_cache")
            os.makedirs(os.path.join(drive_dir, "user", "default", "workflows"), exist_ok=True)
            os.makedirs(os.path.join(drive_dir, "models", "loras"), exist_ok=True)
            os.makedirs(tmp_work, exist_ok=True)
            os.makedirs(pip_cache, exist_ok=True)

            valid_wf = os.path.join(drive_dir, "user", "default", "workflows", "my_wf.json")
            valid_lora = os.path.join(drive_dir, "models", "loras", "style.safetensors")
            junk_tmp = os.path.join(drive_dir, "user", "stale.tmp")
            junk_encoded = os.path.join(drive_dir, "user", "bad%20wf.json")
            junk_zero_json = os.path.join(drive_dir, "user", "empty.json")
            junk_batch = os.path.join(tmp_work, "comfycolab_batch.abc123")
            pip_blob = os.path.join(pip_cache, "wheel.whl")

            for p, data in [
                (valid_wf, b'{"nodes": []}'),
                (valid_lora, b"safetensors-data"),
                (junk_tmp, b"12345"),
                (junk_encoded, b"67890"),
                (junk_zero_json, b""),
                (junk_batch, b"batch-junk"),
                (pip_blob, b"pip-cache-bytes"),
            ]:
                with open(p, "wb") as f:
                    f.write(data)

            health = inspect_storage_health(data_dir=drive_dir, temp_dir=tmp_work, pip_cache_dir=pip_cache)
            self.assertGreater(health["drive_total_bytes"], 0)
            self.assertGreater(health["nvme_total_bytes"], 0)
            self.assertEqual(health["reclaimable_junk_count"], 5)
            self.assertEqual(health["reclaimable_junk_bytes"], 5 + 5 + 0 + 10 + 15)

            dry = cleanup_junk_and_caches(data_dir=drive_dir, dry_run=True, temp_dir=tmp_work, pip_cache_dir=pip_cache)
            self.assertTrue(dry["dry_run"])
            self.assertEqual(dry["removed_count"], 5)
            self.assertTrue(os.path.exists(junk_tmp))

            cleaned = cleanup_junk_and_caches(data_dir=drive_dir, dry_run=False, temp_dir=tmp_work, pip_cache_dir=pip_cache)
            self.assertFalse(cleaned["dry_run"])
            self.assertEqual(cleaned["removed_count"], 5)
            self.assertTrue(os.path.exists(valid_wf))
            self.assertTrue(os.path.exists(valid_lora))
            self.assertFalse(os.path.exists(junk_tmp))
            self.assertFalse(os.path.exists(junk_encoded))
            self.assertFalse(os.path.exists(junk_zero_json))
            self.assertFalse(os.path.exists(junk_batch))
            self.assertFalse(os.path.exists(pip_blob))

            # CLI wiring for doctor --storage, cleanup --dry-run, and serve-headless --no-enable-sageattention
            buf_doc = io.StringIO()
            with redirect_stdout(buf_doc):
                rc_doc = cli.main(["doctor", "--data-dir", drive_dir, "--storage"])
            self.assertEqual(rc_doc, 0)
            doc_json = json.loads(buf_doc.getvalue())
            self.assertIn("storage", doc_json)
            self.assertIn("drive_free_bytes", doc_json["storage"])

            buf_clean = io.StringIO()
            with redirect_stdout(buf_clean):
                rc_clean = cli.main(["cleanup", "--drive-path", drive_dir, "--dry-run"])
            self.assertEqual(rc_clean, 0)
            clean_json = json.loads(buf_clean.getvalue())
            self.assertTrue(clean_json["dry_run"])

            with patch("comfycolab.launch_headless", return_value=0) as mock_headless:
                rc_sage = cli.main(["serve-headless", "--no-enable-sageattention"])
            self.assertEqual(rc_sage, 0)
            self.assertFalse(mock_headless.call_args.kwargs["enable_sageattention"])

            # Verify enable_sageattention=False skips sageattention install even on sm_80+
            reqs_dir = os.path.join(tmp_dir, "reqs")
            os.makedirs(reqs_dir, exist_ok=True)
            with open(os.path.join(reqs_dir, "requirements.txt"), "w", encoding="utf-8") as f:
                f.write("numpy\n")
            calls = []

            def fake_run(cmd, **kwargs):
                calls.append(list(cmd))
                return subprocess.CompletedProcess(cmd, 0, stdout="", stderr="")

            with patch("comfycolab.environment.importlib.util.find_spec", side_effect=lambda name: None if name == "sageattention" else object()), \
                 patch("comfycolab.environment._get_gpu_compute_capability", return_value=(8, 0)), \
                 patch("comfycolab.environment.subprocess.run", side_effect=fake_run):
                install_comfyui_requirements(reqs_dir, enable_sageattention=False)
            self.assertFalse(any("sageattention" in c for c in calls))
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)


class TestPhase2SecurityHardening(unittest.TestCase):
    def test_downloader_blocks_spoofed_hosts_and_path_traversal(self):
        from comfycolab import downloader

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_dl_sec_")
        try:
            self.assertTrue(downloader._is_host_in_domain("https://huggingface.co/a/b", "huggingface.co"))
            self.assertTrue(downloader._is_host_in_domain("https://cdn.civitai.com/file", "civitai.com"))
            self.assertFalse(downloader._is_host_in_domain("https://evil.example/huggingface.co/model.safetensors", "huggingface.co"))
            self.assertFalse(downloader._is_host_in_domain("https://notcivitai.com/api/download/models/1", "civitai.com"))

            outside_dir = os.path.join(tmp_dir, "outside_escape")
            drive_dir = os.path.join(tmp_dir, "drive")
            os.makedirs(drive_dir, exist_ok=True)
            self.assertFalse(downloader.download_model_file("https://example.com/a.safetensors", "../../outside_escape", base_dir=drive_dir))
            self.assertFalse(os.path.exists(outside_dir))
            self.assertFalse(downloader.download_model_file("https://example.com/a.safetensors", "checkpoints", custom_name="../evil.safetensors", base_dir=drive_dir))

            captured_cmds = []
            captured_reqs = []

            class _FakeResp:
                headers = {}
                def __enter__(self): return self
                def __exit__(self, *args): return False

            def fake_urlopen(req, timeout=15):
                captured_reqs.append(req)
                return _FakeResp()

            import io as _io

            class _FakePopen:
                returncode = 0
                def __init__(self, cmd, **kwargs):
                    self.stdout = _io.StringIO("")
                    captured_cmds.append(list(cmd))
                def wait(self):
                    return 0

            with patch("comfycolab.downloader.urlopen", side_effect=fake_urlopen), \
                 patch("comfycolab.downloader.subprocess.Popen", side_effect=lambda cmd, **kw: _FakePopen(cmd, **kw)):
                downloader._resolve_remote_filename("https://evil.example/huggingface.co/x", hf_token="mock_hf_val")
                ok_hf = downloader.download_model_file(
                    "https://evil.example/huggingface.co/model",
                    "checkpoints",
                    custom_name="spoof_hf.safetensors",
                    base_dir=drive_dir,
                    hf_token="mock_hf_val",
                )
                ok_civ = downloader.download_model_file(
                    "https://evil.example/civitai.com/api/download/models/42",
                    "checkpoints",
                    custom_name="spoof_civ.safetensors",
                    base_dir=drive_dir,
                    civitai_key="mock_civ_val",
                )
            self.assertTrue(ok_hf)
            self.assertTrue(ok_civ)
            for req in captured_reqs:
                self.assertNotIn("mock_hf_val", str(req.headers))
            flat_cmds = " ".join(" ".join(c) for c in captured_cmds)
            self.assertNotIn("mock_hf_val", flat_cmds)
            self.assertNotIn("mock_civ_val", flat_cmds)
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_safe_extract_tar_and_zip_block_traversal_and_symlinks(self):
        import io
        import tarfile
        import zipfile
        from comfycolab import custom_nodes

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_arc_")
        try:
            dest = os.path.join(tmp_dir, "dest")
            os.makedirs(dest, exist_ok=True)
            outside = os.path.join(tmp_dir, "outside.txt")

            tar_slip = io.BytesIO()
            with tarfile.open(fileobj=tar_slip, mode="w") as tf:
                ti = tarfile.TarInfo(name="../outside.txt")
                data = b"slip"
                ti.size = len(data)
                tf.addfile(ti, io.BytesIO(data))
            with self.assertRaises(Exception):
                custom_nodes._safe_extract_tar_stream(io.BytesIO(tar_slip.getvalue()), dest)
            self.assertFalse(os.path.exists(outside))

            tar_sym = io.BytesIO()
            with tarfile.open(fileobj=tar_sym, mode="w") as tf:
                ti = tarfile.TarInfo(name="evil_link")
                ti.type = tarfile.SYMTYPE
                ti.linkname = outside
                tf.addfile(ti)
            with self.assertRaises(Exception):
                custom_nodes._safe_extract_tar_stream(io.BytesIO(tar_sym.getvalue()), dest)
            self.assertFalse(os.path.lexists(os.path.join(dest, "evil_link")))

            zip_slip_path = os.path.join(tmp_dir, "slip.zip")
            with zipfile.ZipFile(zip_slip_path, "w") as zf:
                zf.writestr("../outside.txt", "zipslip")
            with self.assertRaises(Exception):
                custom_nodes._safe_extract_zip(zip_slip_path, dest)
            self.assertFalse(os.path.exists(outside))

            zip_sym_path = os.path.join(tmp_dir, "sym.zip")
            with zipfile.ZipFile(zip_sym_path, "w") as zf:
                zi = zipfile.ZipInfo("sym_link")
                zi.external_attr = (0o120777 << 16)
                zf.writestr(zi, outside)
            with self.assertRaises(Exception):
                custom_nodes._safe_extract_zip(zip_sym_path, dest)
            self.assertFalse(os.path.lexists(os.path.join(dest, "sym_link")))
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_install_custom_nodes_requirements_does_not_write_stamp_on_failure(self):
        import hashlib
        from comfycolab import custom_nodes

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_stamp_")
        cn_dir = os.path.join(tmp_dir, "custom_nodes")
        node_dir = os.path.join(cn_dir, "broken_node")
        os.makedirs(node_dir, exist_ok=True)
        with open(os.path.join(node_dir, "requirements.txt"), "w", encoding="utf-8") as f:
            f.write("nonexistent-pkg-xyz\n")
        stamp_key = hashlib.sha1(os.path.abspath(cn_dir).encode("utf-8")).hexdigest()[:12]
        stamp_file = os.path.join(tempfile.gettempdir(), f"comfycolab_reqs_stamp_{stamp_key}.json")
        if os.path.exists(stamp_file):
            os.remove(stamp_file)
        try:
            from unittest.mock import MagicMock
            with patch("comfycolab.custom_nodes.get_pytorch_cuda_index_url", return_value="https://download.pytorch.org/whl/cu124"), \
                 patch("comfycolab.custom_nodes.importlib.util.find_spec", return_value=object()), \
                 patch("comfycolab.custom_nodes.subprocess.run", return_value=MagicMock(returncode=1)) as mock_run:
                custom_nodes.install_custom_nodes_requirements(cn_dir)
                self.assertFalse(os.path.exists(stamp_file))
                custom_nodes.install_custom_nodes_requirements(cn_dir)
                self.assertGreaterEqual(mock_run.call_count, 2)
        finally:
            if os.path.exists(stamp_file):
                os.remove(stamp_file)
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_universal_multimedia_hook_blocks_annotated_traversal(self):
        from comfycolab.patches import patch_universal_multimedia_hook

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_hook_sec_")
        try:
            in_dir = os.path.join(tmp_dir, "input")
            out_dir = os.path.join(tmp_dir, "output")
            comfy_dir = os.path.join(tmp_dir, "ComfyUI")
            os.makedirs(in_dir, exist_ok=True)
            os.makedirs(out_dir, exist_ok=True)
            os.makedirs(comfy_dir, exist_ok=True)
            outside_secret = os.path.join(tmp_dir, "secret.png")
            with open(outside_secret, "wb") as f:
                f.write(b"secret")

            fp_path = os.path.join(comfy_dir, "folder_paths.py")
            with open(fp_path, "w", encoding="utf-8") as f:
                f.write(
                    "import os\n"
                    f"def get_input_directory(): return {in_dir!r}\n"
                    f"def get_output_directory(): return {out_dir!r}\n"
                    "def get_filename_list(folder_name): return []\n"
                    "def get_annotated_filepath(name, default_dir=None): return os.path.join(get_input_directory(), name)\n"
                )
            with open(os.path.join(comfy_dir, "nodes.py"), "w", encoding="utf-8") as f:
                f.write("class LoadImage:\n    @classmethod\n    def INPUT_TYPES(cls): return {'required': {}}\n")

            patch_universal_multimedia_hook(comfy_dir)
            ns = {}
            with open(fp_path, "r", encoding="utf-8") as f:
                exec(compile(f.read(), fp_path, "exec"), ns)

            os.symlink(outside_secret, os.path.join(in_dir, "sym_secret.png"))

            with self.assertRaises(ValueError):
                ns["get_annotated_filepath"]("../secret.png")
            with self.assertRaises(ValueError):
                ns["get_annotated_filepath"]("../secret.png [output]")
            with self.assertRaises(ValueError):
                ns["get_annotated_filepath"]("sym_secret.png")
        finally:
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_comfyreel_sqlite_wal_sync_detects_wal_updates(self):
        import sqlite3
        from contextlib import closing
        from comfycolab.sync_daemon import (
            start_comfyreel_sqlite_sync_daemon,
            stop_sync_daemons,
            sync_comfyreel_sqlite_once,
        )

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_wal_sync_")
        try:
            local_db = os.path.join(tmp_dir, "local", "data.db")
            drive_db = os.path.join(tmp_dir, "drive", "data.db")
            os.makedirs(os.path.dirname(local_db), exist_ok=True)
            with closing(sqlite3.connect(local_db)) as conn:
                conn.execute("PRAGMA journal_mode=WAL")
                conn.execute("CREATE TABLE projects (id INTEGER PRIMARY KEY, name TEXT)")
                conn.execute("INSERT INTO projects (name) VALUES ('init')")
                conn.commit()
            self.assertTrue(sync_comfyreel_sqlite_once(local_db, drive_db))

            st_before = os.stat(local_db)
            with closing(sqlite3.connect(local_db)) as conn:
                conn.execute("PRAGMA wal_autocheckpoint=0")
                conn.execute("INSERT INTO projects (name) VALUES ('wal_only')")
                conn.commit()
            os.utime(local_db, ns=(st_before.st_atime_ns, st_before.st_mtime_ns))

            start_comfyreel_sqlite_sync_daemon(local_db, drive_db, interval=0.05)
            time.sleep(0.15)
            stop_sync_daemons(join_timeout=1.0)

            with closing(sqlite3.connect(drive_db)) as check_conn:
                rows = check_conn.execute("SELECT name FROM projects ORDER BY id").fetchall()
            self.assertEqual(rows, [("init",), ("wal_only",)])
        finally:
            stop_sync_daemons(join_timeout=1.0)
            shutil.rmtree(tmp_dir, ignore_errors=True)


class TestPhase4OptimizationAndDebtReduction(unittest.TestCase):
    def test_kill_existing_processes_stops_pid_file_and_checks_relative_main_py(self):
        from comfycolab.tunnel import kill_existing_processes

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_kill_")
        sleeper = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
        pid_file = os.path.join(tmp_dir, "server.pid")
        sync_pid_file = os.path.join(tmp_dir, "sync.pid")
        with open(pid_file, "w", encoding="utf-8") as f:
            f.write(f"{sleeper.pid}\n")

        pgrep_patterns = []

        def fake_run(cmd, **kwargs):
            if cmd and cmd[0] == "pgrep":
                pgrep_patterns.append(cmd[-1])
            return subprocess.CompletedProcess(cmd, 1, stdout="", stderr="")

        try:
            with patch("comfycolab.tunnel.stop_ssh_tunnel_processes"), \
                 patch("comfycolab.tunnel.subprocess.run", side_effect=fake_run):
                kill_existing_processes(comfyui_dir=tmp_dir, sync_pid_file=sync_pid_file, pid_file=pid_file)
            self.assertIsNotNone(sleeper.wait(timeout=5))
            self.assertFalse(os.path.exists(pid_file))
            self.assertIn(r"main\.py.*--port", pgrep_patterns)
        finally:
            if sleeper.poll() is None:
                sleeper.kill()
                sleeper.wait(timeout=2)
            shutil.rmtree(tmp_dir, ignore_errors=True)

    def test_verify_pytorch_cuda_skips_reinstall_on_cpu_runtime(self):
        from comfycolab.environment import verify_pytorch_cuda

        with patch("comfycolab.environment._probe_pytorch_cuda_subprocess", return_value={"ok": False}), \
             patch("comfycolab.environment._has_nvidia_gpu", return_value=False), \
             patch("comfycolab.environment.subprocess.run") as mock_run, \
             redirect_stdout(io.StringIO()) as out:
            verify_pytorch_cuda()
        mock_run.assert_not_called()
        self.assertIn("CPU", out.getvalue())

    def test_collect_system_stats_caches_storage_health_within_ttl(self):
        from comfycolab import telemetry_agent

        tmp_dir = tempfile.mkdtemp(prefix="comfycolab_stats_cache_")
        telemetry_agent._STORAGE_HEALTH_CACHE.clear()
        try:
            gpu = {"name": "L4", "type": "cuda", "vram_total": 100, "vram_free": 50, "gpu_util_percent": 0.0}
            fake_storage = {"drive_free_bytes": 1234, "drive_total_bytes": 5678}
            with patch("comfycolab.storage.inspect_storage_health", return_value=fake_storage) as mock_inspect:
                s1 = telemetry_agent.collect_system_stats(data_dir=tmp_dir, gpu_info_override=gpu)
                s2 = telemetry_agent.collect_system_stats(data_dir=tmp_dir, gpu_info_override=gpu)
                self.assertEqual(mock_inspect.call_count, 1)
                self.assertEqual(s1["storage"]["drive_free_bytes"], 1234)
                self.assertEqual(s2["storage"]["drive_free_bytes"], 1234)

                telemetry_agent.collect_system_stats(
                    data_dir=tmp_dir,
                    gpu_info_override=gpu,
                    force_refresh_storage=True,
                )
                self.assertEqual(mock_inspect.call_count, 2)
        finally:
            telemetry_agent._STORAGE_HEALTH_CACHE.clear()
            shutil.rmtree(tmp_dir, ignore_errors=True)


if __name__ == "__main__":
    unittest.main()
