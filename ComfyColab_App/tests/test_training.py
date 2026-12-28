import base64
import io
import json
import os
import shutil
import socket
import subprocess
import tempfile
import threading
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
    TrainingJobError,
    build_training_launch_command,
    ensure_training_venv,
    format_session_meta_marker,
    launch_training_job,
    prepare_training_directories,
    read_session_metadata,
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

    def test_prepare_training_directories_reports_created_and_existing(self):
        ds_root = os.path.join(self.drive_dir, "training", "datasets")
        os.makedirs(os.path.join(ds_root, "portrait_hd"), exist_ok=True)
        with open(os.path.join(ds_root, "portrait_hd", "a.png"), "wb") as f:
            f.write(b"png")
        with open(os.path.join(ds_root, "portrait_hd", "a.txt"), "w", encoding="utf-8") as f:
            f.write("sks hero")
        os.makedirs(os.path.join(ds_root, "empty_set"), exist_ok=True)

        first = prepare_training_directories(self.drive_dir)
        second = prepare_training_directories(self.drive_dir)

        self.assertTrue(os.path.isdir(first["datasets"]))
        created = {d["path"]: d["created"] for d in first["dirs"]}
        self.assertTrue(created["training/configs/ai_toolkit"])
        self.assertFalse(created["training/datasets"])  # already created by this test
        self.assertEqual([d["path"] for d in second["dirs"] if d["created"]], [])
        self.assertEqual(
            {(d["path"], d["image_count"], d["caption_count"]) for d in first["dataset_sets"]},
            {("portrait_hd", 1, 1), ("empty_set", 0, 0)},
        )

    def test_prepare_only_reports_and_does_not_launch_trainer(self):
        meta_file = os.path.join(self.tmp_root, "session.json")
        with patch("comfycolab.training.mount_google_drive", return_value=self.drive_dir), \
             patch("comfycolab.training.install_system_dependencies"), \
             patch("comfycolab.training.setup_ai_toolkit", return_value="/venv/ai-toolkit/bin/python"), \
             patch("comfycolab.training.start_telemetry_agent_detached"), \
             patch("comfycolab.training.start_training_sync_daemon_detached"), \
             patch("comfycolab.training.subprocess.Popen") as popen, \
             patch("comfycolab.training.DEFAULT_SESSION_META_FILE", meta_file), \
             redirect_stdout(io.StringIO()) as out:
            rc = cli.main([
                "serve-training", "--prepare-only", "--engine", "ai_toolkit",
                "--model-family", "flux", "--objective", "character_consistency",
                "--dataset-rel-path", "training/datasets", "--drive-path", self.drive_dir,
                "--detach",
            ])
        self.assertEqual(rc, 0)
        popen.assert_not_called()
        marker = [l for l in out.getvalue().splitlines() if l.startswith("[COMFYCOLAB_TRAINING_PREPARED:")][0]
        payload = json.loads(base64.urlsafe_b64decode(marker.split(":", 1)[1].rstrip("]") + "=="))
        self.assertEqual(payload["engine"], "ai_toolkit")
        self.assertIn("dirs", payload)
        self.assertEqual(read_session_metadata(meta_file)["state"], "prepared")

    def test_start_training_renders_manual_overrides_and_blocks_second_run(self):
        ds = os.path.join(self.drive_dir, "training", "datasets", "portrait_hd")
        os.makedirs(ds, exist_ok=True)
        for i in range(3):
            with open(os.path.join(ds, f"{i}.png"), "wb") as f:
                f.write(b"png")
        trainer_cmd = [os.sys.executable, "-c", "import time; time.sleep(0.5)"]
        trainer = subprocess.Popen(trainer_cmd)
        pid_file = os.path.join(self.tmp_root, "trainer.pid")
        with open(pid_file, "w", encoding="utf-8") as f:
            f.write(f"{trainer.pid}\n")
        try:
            base = {"model_family": "flux", "objective": "character_consistency",
                    "dataset_rel_path": "training/datasets/portrait_hd", "trigger_word": "sks hero",
                    "run_name": "portrait_v1", "rank": 16, "alpha": 8, "learning_rate": "5e-5",
                    "steps": 800, "resolution_or_frames": "768,1024", "persist_hf_cache": True}
            with patch("comfycolab.training.subprocess.Popen") as popen, \
                 patch("comfycolab.training.start_training_sync_daemon_detached"):
                popen.return_value.pid = 4242
                result = launch_training_job(
                    {"mode": "manual", "template_id": None, "params": base},
                    drive_data_dir=self.drive_dir, engine="ai_toolkit",
                    venv_python="/venv/ai-toolkit/bin/python", port=8188,
                    pid_file=os.path.join(self.tmp_root, "new.pid"),
                    log_file=os.path.join(self.tmp_root, "train.log"),
                    status_file=os.path.join(self.tmp_root, "status.json"),
                )
            with open(result["config_path"], encoding="utf-8") as cf:
                config_text = cf.read()
            self.assertIn("linear: 16", config_text)
            self.assertIn("linear_alpha: 8", config_text)
            self.assertIn('trigger_word: "sks hero"', config_text)
            self.assertIn('default_caption: "sks hero"', config_text)
            self.assertIn("lr: 5e-5", config_text)
            self.assertIn("steps: 800", config_text)
            self.assertIn("portrait_hd", config_text)
            launched_cmd = popen.call_args[0][0]
            self.assertEqual(launched_cmd[:3], ["/venv/ai-toolkit/bin/python", "-u", "run.py"])
            self.assertEqual(launched_cmd[3], result["config_path"])
            with self.assertRaises(TrainingJobError) as ctx:
                launch_training_job(
                    {"mode": "manual", "params": base}, drive_data_dir=self.drive_dir,
                    engine="ai_toolkit", venv_python="/venv/ai-toolkit/bin/python", port=8188,
                    pid_file=pid_file, log_file=os.path.join(self.tmp_root, "train.log"),
                    status_file=os.path.join(self.tmp_root, "status.json"),
                )
            self.assertEqual(ctx.exception.code, "trainer_already_running")
        finally:
            trainer.kill()
            trainer.wait(timeout=2)

    def test_start_training_rejects_empty_dataset(self):
        os.makedirs(os.path.join(self.drive_dir, "training", "datasets", "empty_set"), exist_ok=True)
        params = {"model_family": "sdxl", "objective": "realistic_skin_detail",
                  "dataset_rel_path": "training/datasets/empty_set", "run_name": "empty_run",
                  "rank": 8, "alpha": 4, "learning_rate": "1e-4", "steps": 100,
                  "resolution_or_frames": "1024,1024", "persist_hf_cache": False, "trigger_word": ""}
        with self.assertRaises(TrainingJobError) as ctx:
            launch_training_job({"mode": "manual", "params": params},
                                drive_data_dir=self.drive_dir, engine="kohya_ss",
                                venv_python="/venv/kohya/bin/python", port=8188,
                                pid_file=os.path.join(self.tmp_root, "k.pid"),
                                log_file=os.path.join(self.tmp_root, "k.log"),
                                status_file=os.path.join(self.tmp_root, "k.json"))
        self.assertEqual(ctx.exception.code, "dataset_empty")

    def test_start_training_cli_returns_error_json_for_empty_dataset(self):
        os.makedirs(os.path.join(self.drive_dir, "training", "datasets", "empty_set"), exist_ok=True)
        request = {
            "mode": "manual",
            "template_id": None,
            "params": {
                "model_family": "sdxl", "objective": "realistic_skin_detail",
                "dataset_rel_path": "training/datasets/empty_set", "run_name": "empty_run",
                "rank": 8, "alpha": 4, "learning_rate": "1e-4", "steps": 100,
                "resolution_or_frames": "1024,1024", "persist_hf_cache": False, "trigger_word": "",
            },
        }
        with patch("sys.stdin", io.StringIO(json.dumps(request))), \
             redirect_stdout(io.StringIO()) as out:
            rc = cli.main([
                "start-training", "--stdin-json", "--engine", "kohya_ss",
                "--drive-path", self.drive_dir,
                "--pid-file", os.path.join(self.tmp_root, "cli.pid"),
                "--log-file", os.path.join(self.tmp_root, "cli.log"),
                "--status-file", os.path.join(self.tmp_root, "cli.json"),
            ])
        self.assertEqual(rc, 2)
        payload = json.loads(out.getvalue().strip().splitlines()[-1])
        self.assertEqual(payload["code"], "dataset_empty")
        self.assertFalse(payload["ok"])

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

        # State machine: trainer died while sync daemon alive -> syncing, then -> completed after daemon exit
        sync_pid_file = os.path.join(self.tmp_root, "training_sync.pid")
        update_training_status(
            state="training",
            engine="kohya_ss",
            active_job="char_sdxl",
            step=1000,
            total_steps=1000,
            status_file=status_file,
        )
        with open(sync_pid_file, "w", encoding="utf-8") as f:
            f.write(f"{os.getpid()}\n")
        q_syncing = collect_queue_payload(
            status_file=status_file,
            engine="kohya_ss",
            gpu_info_override={"gpu_util_percent": 1.0},
            active_trainer_override="",
            sync_pid_file=sync_pid_file,
            previous_active=True,
            persist=True,
        )
        self.assertEqual(q_syncing["training_status"]["state"], "syncing")
        self.assertEqual(len(q_syncing["queue_running"]), 1)
        with open(status_file, "r", encoding="utf-8") as f:
            self.assertEqual(json.load(f)["state"], "syncing")

        dead_proc = subprocess.Popen([os.sys.executable, "-c", "pass"])
        dead_proc.wait(timeout=5)
        with open(sync_pid_file, "w", encoding="utf-8") as f:
            f.write(f"{dead_proc.pid}\n")
        q_completed = collect_queue_payload(
            status_file=status_file,
            engine="kohya_ss",
            gpu_info_override={"gpu_util_percent": 1.0},
            active_trainer_override="",
            sync_pid_file=sync_pid_file,
            previous_active=True,
            persist=True,
        )
        self.assertEqual(q_completed["training_status"]["state"], "completed")
        self.assertEqual(q_completed["queue_running"], [])
        with open(status_file, "r", encoding="utf-8") as f:
            self.assertEqual(json.load(f)["state"], "completed")
        update_training_status(
            state="completed",
            engine="kohya_ss",
            active_job="char_sdxl",
            step=1000,
            total_steps=1000,
            last_exported_lora="char_sdxl.safetensors",
            status_file=status_file,
        )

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

    def test_session_metadata_persists_training_config_and_formats_marker(self):
        meta_file = os.path.join(self.tmp_root, "session_meta.json")
        payload = write_session_metadata(
            mode="lora_training",
            engine="ai_toolkit",
            meta_file=meta_file,
            training_config={
                "model_family": "krea2",
                "objective": "realistic_skin_detail",
                "dataset_rel_path": "training/datasets/portrait hd",
                "trigger_word": "sks hero;v1",
                "auto_stop_on_complete": False,
                "post_complete_grace_minutes": 12,
                "persist_hf_cache": False,
            },
        )
        loaded = read_session_metadata(meta_file)
        self.assertEqual(loaded["mode"], "lora_training")
        self.assertEqual(loaded["training_config"]["model_family"], "krea2")
        self.assertEqual(loaded["training_config"]["trigger_word"], "sks hero;v1")

        marker = format_session_meta_marker(payload)
        self.assertTrue(marker.startswith("[COMFYCOLAB_SESSION_META:mode=lora_training;engine=ai_toolkit"))
        self.assertIn("model_family=krea2", marker)
        self.assertIn("objective=realistic_skin_detail", marker)
        self.assertIn("dataset=training%2Fdatasets%2Fportrait%20hd", marker)
        self.assertIn("trigger=sks%20hero%3Bv1", marker)
        self.assertIn("autostop=0", marker)
        self.assertIn("grace=12", marker)
        self.assertIn("persist_hf=0", marker)

        # Empty trigger word is still transmitted explicitly so re-attach clears stale local values
        empty_marker = format_session_meta_marker(
            write_session_metadata(
                mode="lora_training",
                engine="kohya_ss",
                meta_file=meta_file,
                training_config={"model_family": "sdxl", "trigger_word": "", "auto_stop_on_complete": True},
            )
        )
        self.assertIn(";trigger=;autostop=1", empty_marker)

    def test_training_sync_daemon_flushes_on_trainer_exit_and_cleans_pid(self):
        local_out = os.path.join(self.tmp_root, "local_out")
        run_dir = os.path.join(local_out, "my_lora")
        drive_runs = os.path.join(self.drive_dir, "training", "runs", "ai_toolkit")
        drive_loras = os.path.join(self.drive_dir, "models", "loras")
        status_file = os.path.join(self.tmp_root, "status.json")
        trainer_pid_file = os.path.join(self.tmp_root, "trainer.pid")
        sync_pid_file = os.path.join(self.tmp_root, "sync.pid")
        os.makedirs(run_dir, exist_ok=True)

        lora_path = os.path.join(run_dir, "final_lora.safetensors")
        with open(lora_path, "wb") as f:
            f.write(b"lora-weights")

        trainer = subprocess.Popen([os.sys.executable, "-c", "import time; time.sleep(0.2)"])
        reaper = threading.Thread(target=trainer.wait, daemon=True)
        reaper.start()
        try:
            with open(trainer_pid_file, "w", encoding="utf-8") as f:
                f.write(f"{trainer.pid}\n")
            rc = cli.main([
                "training-sync-daemon",
                "--local-output", local_out,
                "--runs-dir", drive_runs,
                "--loras-dir", drive_loras,
                "--status-file", status_file,
                "--engine", "ai_toolkit",
                "--pid-file", trainer_pid_file,
                "--sync-pid-file", sync_pid_file,
                "--interval", "0.05",
            ])
            self.assertEqual(rc, 0)
            self.assertTrue(os.path.isfile(os.path.join(drive_loras, "final_lora.safetensors")))
            self.assertFalse(os.path.exists(sync_pid_file))
            with open(status_file, "r", encoding="utf-8") as f:
                self.assertEqual(json.load(f)["last_exported_lora"], "final_lora.safetensors")
        finally:
            if trainer.poll() is None:
                trainer.kill()
            reaper.join(timeout=2)
            if trainer.poll() is None:
                trainer.wait(timeout=2)

    def test_cli_serve_training_and_bootstrap_syntax(self):
        with patch("comfycolab.training.launch_training_headless", return_value=0) as mock_launch:
            rc = cli.main([
                "serve-training",
                "--engine", "kohya_ss",
                "--model-family", "sdxl",
                "--objective", "realistic_skin_detail",
                "--dataset-rel-path", "training/datasets/skin_raw",
                "--trigger-word", "real_skin_v1",
                "--drive-path", self.drive_dir,
                "--port", "8188",
                "--telemetry-port", "8199",
                "--no-persist-hf-cache",
                "--no-auto-stop-on-complete",
                "--post-complete-grace-minutes", "12",
                "--detach",
            ])
        self.assertEqual(rc, 0)
        self.assertEqual(mock_launch.call_args.kwargs["engine"], "kohya_ss")
        self.assertEqual(mock_launch.call_args.kwargs["model_family"], "sdxl")
        self.assertEqual(mock_launch.call_args.kwargs["objective"], "realistic_skin_detail")
        self.assertEqual(mock_launch.call_args.kwargs["dataset_rel_path"], "training/datasets/skin_raw")
        self.assertEqual(mock_launch.call_args.kwargs["trigger_word"], "real_skin_v1")
        self.assertFalse(mock_launch.call_args.kwargs["persist_hf_cache"])
        self.assertFalse(mock_launch.call_args.kwargs["auto_stop_on_complete"])
        self.assertEqual(mock_launch.call_args.kwargs["post_complete_grace_minutes"], 12)
        self.assertTrue(mock_launch.call_args.kwargs["detach"])

        if shutil.which("bash"):
            repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
            bootstrap = os.path.join(repo_root, "scripts", "remote_bootstrap.sh")
            res = subprocess.run(["bash", "-n", bootstrap], capture_output=True, text=True, check=False)
            self.assertEqual(res.returncode, 0, res.stderr)
            with open(bootstrap, "r", encoding="utf-8") as f:
                text = f.read()
            self.assertIn("serve-training", text)
            self.assertIn("--training-model-family", text)
            self.assertIn("--training-objective", text)
            self.assertIn("--training-autostop", text)
            self.assertIn("--training-grace", text)
            self.assertIn("--auto-stop-on-complete", text)
            self.assertIn("--post-complete-grace-minutes", text)
            self.assertIn("COMFYCOLAB_SESSION_META", text)
            self.assertIn("--prepare-only", text)
            self.assertIn("prepare-training", text)
            self.assertIn("--print-marker", text)
            self.assertIn("COMFYCOLAB_TRAINING_PREPARED", text)

    def test_generate_training_preset_models_and_objectives(self):
        from comfycolab.training import generate_training_preset

        krea_yaml = generate_training_preset(
            drive_data_dir=self.drive_dir,
            engine="ai_toolkit",
            model_family="krea2",
            objective="realistic_skin_detail",
            dataset_rel_path="training/datasets/face_raw",
            trigger_word="sks_skin",
        )
        self.assertTrue(os.path.isfile(krea_yaml))
        with open(krea_yaml, "r", encoding="utf-8") as f:
            krea_content = f.read()
        self.assertIn("name_or_path: krea/Krea-2-Raw", krea_content)
        self.assertIn("arch: krea2", krea_content)
        self.assertIn("timestep_type: weighted", krea_content)
        self.assertIn("lr: 5e-05", krea_content)
        self.assertIn("resolution: [1024, 1280]", krea_content)
        self.assertIn("sks_skin", krea_content)

        h3_yaml = generate_training_preset(
            drive_data_dir=self.drive_dir,
            engine="ai_toolkit",
            model_family="minimax_h3",
            objective="video_motion",
            dataset_rel_path="training/datasets/clips",
        )
        with open(h3_yaml, "r", encoding="utf-8") as f:
            h3_content = f.read()
        self.assertIn("name_or_path: MiniMaxAI/MiniMax-H3", h3_content)
        self.assertIn("num_frames: 39", h3_content)
        self.assertIn("fps: 24", h3_content)

        music_yaml = generate_training_preset(
            drive_data_dir=self.drive_dir,
            engine="ai_toolkit",
            model_family="ace_step_15",
            objective="music_vocal_style",
            dataset_rel_path="training/datasets/songs",
            trigger_word="singer_v1",
        )
        with open(music_yaml, "r", encoding="utf-8") as f:
            music_content = f.read()
        self.assertIn("name_or_path: ACE-Step/Ace-Step1.5", music_content)
        self.assertIn("modality: audio_music", music_content)
        self.assertIn("sample_rate: 48000", music_content)

        sdxl_json = generate_training_preset(
            drive_data_dir=self.drive_dir,
            engine="kohya_ss",
            model_family="sdxl",
            objective="body_anatomy",
            dataset_rel_path="training/datasets/poses",
        )
        with open(sdxl_json, "r", encoding="utf-8") as f:
            sdxl_cfg = json.load(f)
        self.assertEqual(sdxl_cfg["network_dim"], 24)
        self.assertFalse(sdxl_cfg["flip_aug"])
        self.assertTrue(sdxl_cfg["enable_bucket"])

    def test_dataset_rel_path_rejects_traversal_and_outside_symlink(self):
        from comfycolab import training

        outside_dir = os.path.join(self.tmp_root, "outside_escape")
        with self.assertRaises(ValueError):
            training.generate_training_preset(self.drive_dir, dataset_rel_path="../../outside_escape")
        self.assertFalse(os.path.exists(outside_dir))

        for bad_rel in ("../../outside_escape", "/etc/passwd", "a/../outside_escape", "bad\x00path"):
            with self.assertRaises(training.TrainingJobError) as ctx_render:
                training.render_training_job_config(
                    "ai_toolkit",
                    {"model_family": "flux", "dataset_rel_path": bad_rel},
                    self.drive_dir,
                )
            self.assertEqual(ctx_render.exception.code, "invalid_config")

            with self.assertRaises(training.TrainingJobError) as ctx_launch:
                training.launch_training_job(
                    {"params": {"model_family": "flux", "dataset_rel_path": bad_rel}},
                    drive_data_dir=self.drive_dir,
                )
            self.assertEqual(ctx_launch.exception.code, "invalid_config")

        os.makedirs(outside_dir, exist_ok=True)
        os.makedirs(os.path.join(self.drive_dir, "training", "datasets"), exist_ok=True)
        os.symlink(outside_dir, os.path.join(self.drive_dir, "training", "datasets", "sym_escape"))
        with self.assertRaises(training.TrainingJobError) as ctx_sym:
            training.launch_training_job(
                {"params": {"model_family": "flux", "dataset_rel_path": "training/datasets/sym_escape"}},
                drive_data_dir=self.drive_dir,
            )
        self.assertEqual(ctx_sym.exception.code, "invalid_config")

    def test_build_training_job_command_uses_cli_for_ai_toolkit_and_kohya(self):
        from comfycolab.training import build_training_job_command

        cmd_ai, cwd_ai, env_ai = build_training_job_command(
            engine="ai_toolkit",
            config_path="/tmp/run.yaml",
            install_dir="/opt/ai-toolkit",
            venv_python="/venv/ai/bin/python",
            drive_data_dir=self.drive_dir,
            local_output_dir="/tmp/out/ai",
        )
        self.assertEqual(cmd_ai, ["/venv/ai/bin/python", "-u", "run.py", "/tmp/run.yaml"])
        self.assertEqual(cwd_ai, "/opt/ai-toolkit")
        self.assertEqual(env_ai["AI_TOOLKIT_DATA_DIR"], "/tmp/out/ai")

        for fam, expected_script in (
            ("sdxl", "sd-scripts/sdxl_train_network.py"),
            ("flux", "sd-scripts/flux_train_network.py"),
            ("sd15", "sd-scripts/train_network.py"),
        ):
            cmd_k, cwd_k, _ = build_training_job_command(
                engine="kohya_ss",
                config_path="/tmp/run.json",
                install_dir="/opt/kohya_ss",
                venv_python="/venv/kohya/bin/python",
                drive_data_dir=self.drive_dir,
                model_family=fam,
            )
            self.assertEqual(cwd_k, "/opt/kohya_ss")
            self.assertEqual(
                cmd_k,
                [
                    "/venv/kohya/bin/python",
                    "-m",
                    "accelerate.commands.launch",
                    "--num_cpu_threads_per_process=2",
                    expected_script,
                    "--config_file",
                    "/tmp/run.json",
                ],
            )

    def test_render_training_job_config_video_and_audio_music(self):
        from comfycolab.training import render_training_job_config

        vid_cfg = render_training_job_config(
            "ai_toolkit",
            {
                "model_family": "wan_video",
                "objective": "video_motion",
                "dataset_rel_path": "training/datasets/clips",
                "trigger_word": "vfx_pan",
                "run_name": "wan_test",
                "rank": 16,
                "alpha": 16,
                "learning_rate": "1e-4",
                "steps": 500,
                "resolution_or_frames": "24fps · 49 frames",
            },
            drive_data_dir=self.drive_dir,
            local_output_dir=os.path.join(self.tmp_root, "out_vid"),
        )
        with open(vid_cfg, "r", encoding="utf-8") as f:
            vid_text = f.read()
        self.assertIn("resolution: [512, 768]", vid_text)
        self.assertIn("num_frames: 49", vid_text)
        self.assertIn("fps: 24", vid_text)
        self.assertIn('trigger_word: "vfx_pan"', vid_text)

        aud_cfg = render_training_job_config(
            "ai_toolkit",
            {
                "model_family": "ace_step_15",
                "objective": "music_vocal_style",
                "dataset_rel_path": "training/datasets/songs",
                "trigger_word": "indie_pop",
                "run_name": "music_test",
                "rank": 16,
                "alpha": 8,
                "learning_rate": "1e-4",
                "steps": 600,
                "resolution_or_frames": "44100Hz",
            },
            drive_data_dir=self.drive_dir,
            local_output_dir=os.path.join(self.tmp_root, "out_aud"),
        )
        with open(aud_cfg, "r", encoding="utf-8") as f:
            aud_text = f.read()
        self.assertIn("modality: audio_music", aud_text)
        self.assertIn("sample_rate: 44100", aud_text)
        self.assertIn("lyrics_exts: ['.txt', '.lrc']", aud_text)
        self.assertNotIn("resolution:", aud_text)

    def test_sync_daemon_marks_completed_on_trainer_exit_and_telemetry_keeps_completed(self):
        from comfycolab.training import run_training_sync_daemon

        local_out = os.path.join(self.tmp_root, "local_sync_done")
        os.makedirs(local_out, exist_ok=True)
        with open(os.path.join(local_out, "done_lora.safetensors"), "wb") as f:
            f.write(b"weights")
        drive_runs = os.path.join(self.drive_dir, "training", "runs", "ai_toolkit")
        drive_loras = os.path.join(self.drive_dir, "models", "loras")
        status_file = os.path.join(self.tmp_root, "sync_done_status.json")
        dead_proc = subprocess.Popen([os.sys.executable, "-c", "pass"])
        dead_proc.wait(timeout=5)
        trainer_pid_file = os.path.join(self.tmp_root, "dead_trainer.pid")
        with open(trainer_pid_file, "w", encoding="utf-8") as f:
            f.write(f"{dead_proc.pid}\n")
        sync_pid_file = os.path.join(self.tmp_root, "sync_done.pid")

        update_training_status(
            state="training",
            engine="ai_toolkit",
            active_job="done_lora",
            step=100,
            total_steps=100,
            status_file=status_file,
        )
        rc = run_training_sync_daemon(
            local_output_dir=local_out,
            drive_runs_dir=drive_runs,
            drive_loras_dir=drive_loras,
            status_file=status_file,
            engine="ai_toolkit",
            pid_file=trainer_pid_file,
            sync_pid_file=sync_pid_file,
            poll_interval=0.5,
        )
        self.assertEqual(rc, 0)
        self.assertTrue(os.path.isfile(os.path.join(drive_loras, "done_lora.safetensors")))
        with open(status_file, "r", encoding="utf-8") as f:
            st = json.load(f)
        self.assertEqual(st["state"], "completed")

        q = collect_queue_payload(
            status_file=status_file,
            engine="ai_toolkit",
            gpu_info_override={"gpu_util_percent": 0.0},
            active_trainer_override="",
            sync_pid_file=None,
            previous_active=True,
            persist=True,
        )
        self.assertEqual(q["training_status"]["state"], "completed")
        self.assertEqual(q["queue_running"], [])

    def test_remote_bootstrap_checks_training_pid_file_on_reattach(self):
        script_path = os.path.join(
            os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
            "scripts",
            "remote_bootstrap.sh",
        )
        with open(script_path, "r", encoding="utf-8") as f:
            text = f.read()
        self.assertIn("TRAINING_PID_FILE", text)
        self.assertIn("TRAINER_PID", text)

    def test_prepare_training_print_marker_uses_fast_scan_without_reinstalling(self):
        ds = os.path.join(self.drive_dir, "training", "datasets", "fast_set")
        os.makedirs(ds, exist_ok=True)
        for i in range(2):
            with open(os.path.join(ds, f"img_{i}.png"), "wb") as f:
                f.write(b"png")

        out = io.StringIO()
        with patch("comfycolab.training.prepare_training_session") as mock_full_prep, \
             patch("comfycolab.training.install_system_dependencies") as mock_apt, \
             redirect_stdout(out):
            rc = cli.main([
                "prepare-training",
                "--engine",
                "ai_toolkit",
                "--drive-path",
                self.drive_dir,
                "--print-marker",
            ])
        self.assertEqual(rc, 0)
        mock_full_prep.assert_not_called()
        mock_apt.assert_not_called()
        marker = [l for l in out.getvalue().splitlines() if l.startswith("[COMFYCOLAB_TRAINING_PREPARED:")][0]
        payload = json.loads(base64.urlsafe_b64decode(marker.split(":", 1)[1].rstrip("]") + "=="))
        self.assertEqual(payload["engine"], "ai_toolkit")
        fast_entry = [d for d in payload["datasets"] if d["path"] == "fast_set"][0]
        self.assertEqual(fast_entry["image_count"], 2)


if __name__ == "__main__":
    unittest.main()
