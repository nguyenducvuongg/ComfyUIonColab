import io
import json
import os
import shutil
import socket
import subprocess
import tempfile
import unittest
from contextlib import closing, redirect_stdout
from unittest.mock import patch

from comfycolab import cli
from comfycolab.telemetry_agent import (
    collect_queue_payload,
    collect_system_stats,
    create_telemetry_server,
)
from comfycolab.training import (
    build_training_launch_command,
    ensure_training_venv,
    prepare_training_directories,
    sync_training_outputs_once,
    update_training_status,
    write_session_metadata,
)


class TestLoRATraining(unittest.TestCase):
    def setUp(self):
        self.tmp_root = tempfile.mkdtemp(prefix="test_lora_training_")
        self.drive_dir = os.path.join(self.tmp_root, "ComfyUI_Data")
        os.makedirs(self.drive_dir, exist_ok=True)

    def tearDown(self):
        shutil.rmtree(self.tmp_root, ignore_errors=True)

    def test_prepare_training_directories_and_launch_commands(self):
        paths = prepare_training_directories(self.drive_dir)
        self.assertTrue(os.path.isdir(paths["datasets"]))
        self.assertTrue(os.path.isdir(paths["loras"]))
        self.assertTrue(os.path.isfile(os.path.join(paths["ai_toolkit_configs"], "flux_lora_starter.yaml")))
        self.assertTrue(os.path.isfile(os.path.join(paths["ai_toolkit_configs"], "wan_lora_starter.yaml")))
        self.assertTrue(os.path.isfile(os.path.join(paths["kohya_ss_configs"], "sdxl_lora_starter.json")))

        cmd_ai, cwd_ai, env_ai = build_training_launch_command(
            engine="ai_toolkit",
            install_dir="/content/ai-toolkit",
            venv_python="/content/venvs/ai-toolkit/bin/python",
            port=8188,
            drive_data_dir=self.drive_dir,
            local_output_dir="/tmp/out_ai",
            persist_hf_cache=True,
        )
        self.assertIn("127.0.0.1", cmd_ai)
        self.assertIn("8188", cmd_ai)
        self.assertEqual(cwd_ai, "/content/ai-toolkit/ui")
        self.assertEqual(env_ai["HOST"], "127.0.0.1")
        self.assertEqual(env_ai["PORT"], "8188")
        self.assertEqual(env_ai["HF_HOME"], os.path.join(self.drive_dir, "training", "hf_cache"))

        cmd_kohya, cwd_kohya, env_kohya = build_training_launch_command(
            engine="kohya_ss",
            install_dir="/content/kohya_ss",
            venv_python="/content/venvs/kohya-ss/bin/python",
            port=8188,
            drive_data_dir=self.drive_dir,
            persist_hf_cache=False,
        )
        self.assertEqual(cmd_kohya[0], "/content/venvs/kohya-ss/bin/python")
        self.assertIn("kohya_gui.py", cmd_kohya)
        self.assertIn("--listen", cmd_kohya)
        self.assertIn("127.0.0.1", cmd_kohya)
        self.assertIn("--server_port", cmd_kohya)
        self.assertIn("8188", cmd_kohya)
        self.assertEqual(cwd_kohya, "/content/kohya_ss")
        self.assertNotIn("HF_HOME", env_kohya)

    def test_ensure_training_venv_uses_system_site_packages_and_sha256_cache(self):
        venv_dir = os.path.join(self.tmp_root, "venvs", "ai-toolkit")
        req_file = os.path.join(self.tmp_root, "requirements.txt")
        with open(req_file, "w", encoding="utf-8") as f:
            f.write("peft>=0.12.0\n")

        calls = []

        def fake_run(cmd, **kwargs):
            calls.append(list(cmd))
            if cmd[:2] == ["uv", "venv"]:
                os.makedirs(os.path.join(venv_dir, "bin"), exist_ok=True)
                with open(os.path.join(venv_dir, "bin", "python"), "w", encoding="utf-8") as pf:
                    pf.write("#!/bin/sh\n")
            return subprocess.CompletedProcess(cmd, 0, stdout="", stderr="")

        with patch("comfycolab.training.get_pytorch_cuda_index_url", return_value="https://download.pytorch.org/whl/cu124"), \
             patch("comfycolab.training.subprocess.run", side_effect=fake_run):
            py_bin = ensure_training_venv(venv_dir, requirements_file=req_file)
            self.assertTrue(py_bin.endswith("bin/python"))
            self.assertEqual(len(calls), 2)
            self.assertIn("--system-site-packages", calls[0])

            # Cached on repeat call
            ensure_training_venv(venv_dir, requirements_file=req_file)
            self.assertEqual(len(calls), 2)

    def test_sync_training_outputs_copies_runs_and_exports_loras_atomically(self):
        local_out = os.path.join(self.tmp_root, "local_out")
        run_dir = os.path.join(local_out, "my_lora")
        drive_runs = os.path.join(self.drive_dir, "training", "runs", "ai_toolkit")
        drive_loras = os.path.join(self.drive_dir, "models", "loras")
        status_file = os.path.join(self.tmp_root, "status.json")
        os.makedirs(run_dir, exist_ok=True)

        lora_file = os.path.join(run_dir, "my_style_v1.safetensors")
        opt_file = os.path.join(run_dir, "optimizer_step_100.safetensors")
        sample_img = os.path.join(run_dir, "sample_001.png")
        for p, data in [
            (lora_file, b"lora-weights-payload"),
            (opt_file, b"optimizer-state-payload"),
            (sample_img, b"png-bytes"),
        ]:
            with open(p, "wb") as f:
                f.write(data)

        cache = {}
        res = sync_training_outputs_once(
            local_output_dir=local_out,
            drive_runs_dir=drive_runs,
            drive_loras_dir=drive_loras,
            status_file=status_file,
            state_cache=cache,
            engine="ai_toolkit",
        )
        self.assertEqual(res["synced_files"], 3)
        self.assertEqual(res["exported_loras"], ["my_style_v1.safetensors"])
        self.assertTrue(os.path.isfile(os.path.join(drive_loras, "my_style_v1.safetensors")))
        self.assertFalse(os.path.exists(os.path.join(drive_loras, "optimizer_step_100.safetensors")))
        self.assertTrue(os.path.isfile(os.path.join(drive_runs, "my_lora", "sample_001.png")))

        with open(status_file, "r", encoding="utf-8") as f:
            st = json.load(f)
        self.assertEqual(st["last_exported_lora"], "my_style_v1.safetensors")

        # Second sync skips unchanged files
        res2 = sync_training_outputs_once(
            local_output_dir=local_out,
            drive_runs_dir=drive_runs,
            drive_loras_dir=drive_loras,
            status_file=status_file,
            state_cache=cache,
            engine="ai_toolkit",
        )
        self.assertEqual(res2["synced_files"], 0)

    def test_telemetry_agent_payloads_and_http_server(self):
        status_file = os.path.join(self.tmp_root, "status.json")
        meta_file = os.path.join(self.tmp_root, "session.json")
        write_session_metadata(mode="lora_training", engine="kohya_ss", meta_file=meta_file)
        update_training_status(
            state="training",
            engine="kohya_ss",
            active_job="char_sdxl",
            step=250,
            total_steps=1000,
            status_file=status_file,
        )

        mock_gpu = {
            "name": "NVIDIA L4",
            "type": "cuda",
            "vram_total": 24 * 1024**3,
            "vram_used": 18 * 1024**3,
            "vram_free": 6 * 1024**3,
            "gpu_util_percent": 94.0,
        }
        stats = collect_system_stats(data_dir=self.drive_dir, gpu_info_override=mock_gpu)
        self.assertEqual(stats["devices"][0]["name"], "NVIDIA L4")
        self.assertIn("storage", stats)

        q_active = collect_queue_payload(
            status_file=status_file,
            engine="kohya_ss",
            gpu_info_override=mock_gpu,
            active_trainer_override="",
        )
        self.assertEqual(len(q_active["queue_running"]), 1)
        self.assertEqual(q_active["training_status"]["state"], "training")
        self.assertEqual(q_active["training_status"]["step"], 250)

        # Idle when completed + no trainer + low GPU util
        update_training_status(
            state="completed",
            engine="kohya_ss",
            active_job="char_sdxl",
            step=1000,
            total_steps=1000,
            last_exported_lora="char_sdxl.safetensors",
            status_file=status_file,
        )
        q_done = collect_queue_payload(
            status_file=status_file,
            engine="kohya_ss",
            gpu_info_override={"gpu_util_percent": 2.0},
            active_trainer_override="",
        )
        self.assertEqual(q_done["queue_running"], [])
        self.assertEqual(q_done["training_status"]["state"], "completed")
        self.assertEqual(q_done["training_status"]["last_exported_lora"], "char_sdxl.safetensors")

        server = create_telemetry_server(
            port=0,
            mode="lora_training",
            engine="kohya_ss",
            web_port=8188,
            data_dir=self.drive_dir,
            status_file=status_file,
        )

        def invoke_get(path):
            client_sock, server_sock = socket.socketpair()
            try:
                client_sock.sendall(f"GET {path} HTTP/1.0\r\nHost: 127.0.0.1\r\n\r\n".encode("ascii"))
                client_sock.shutdown(socket.SHUT_WR)
                server.RequestHandlerClass(server_sock, ("127.0.0.1", 0), server)
                server_sock.close()
                chunks = []
                while True:
                    chunk = client_sock.recv(4096)
                    if not chunk:
                        break
                    chunks.append(chunk)
                raw = b"".join(chunks).decode("utf-8")
                head, body = raw.split("\r\n\r\n", 1)
                status_line = head.splitlines()[0]
                return status_line, json.loads(body)
            finally:
                client_sock.close()
                try:
                    server_sock.close()
                except OSError:
                    pass

        try:
            with patch("comfycolab.tunnel.check_port_open", return_value=True):
                status_h, health = invoke_get("/health")
            self.assertIn("200", status_h)
            self.assertTrue(health["ok"])
            self.assertEqual(health["mode"], "lora_training")
            self.assertEqual(health["engine"], "kohya_ss")
            self.assertTrue(health["web_ready"])

            status_q, q_http = invoke_get("/queue")
            self.assertIn("200", status_q)
            self.assertEqual(q_http["training_status"]["state"], "completed")

            status_404, _ = invoke_get("/unknown")
            self.assertIn("404", status_404)
        finally:
            server.server_close()

    def test_cli_serve_training_and_bootstrap_syntax(self):
        with patch("comfycolab.training.launch_training_headless", return_value=0) as mock_launch:
            rc = cli.main([
                "serve-training",
                "--engine", "kohya_ss",
                "--drive-path", self.drive_dir,
                "--port", "8188",
                "--telemetry-port", "8199",
                "--no-persist-hf-cache",
                "--detach",
            ])
        self.assertEqual(rc, 0)
        self.assertEqual(mock_launch.call_args.kwargs["engine"], "kohya_ss")
        self.assertFalse(mock_launch.call_args.kwargs["persist_hf_cache"])
        self.assertTrue(mock_launch.call_args.kwargs["detach"])

        if shutil.which("bash"):
            repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
            bootstrap = os.path.join(repo_root, "scripts", "remote_bootstrap.sh")
            res = subprocess.run(["bash", "-n", bootstrap], capture_output=True, text=True, check=False)
            self.assertEqual(res.returncode, 0, res.stderr)
            with open(bootstrap, "r", encoding="utf-8") as f:
                text = f.read()
            self.assertIn("serve-training", text)
            self.assertIn("COMFYCOLAB_SESSION_META", text)


if __name__ == "__main__":
    unittest.main()
