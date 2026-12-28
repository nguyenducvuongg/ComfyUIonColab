import io
import json
import os
import shutil
import tempfile
import time
import unittest
from contextlib import redirect_stdout
from unittest.mock import patch

from comfycolab import cli
from comfycolab.captioning import (
    CaptionJobError,
    list_dataset_images,
    pending_images,
    read_caption_status,
    run_caption_worker,
    start_auto_caption,
    write_caption_status,
)
from comfycolab.telemetry_agent import collect_queue_payload


class TestAutoCaption(unittest.TestCase):
    def setUp(self):
        self.tmp_root = tempfile.mkdtemp(prefix="test_auto_caption_")
        self.drive_dir = os.path.join(self.tmp_root, "ComfyUI_Data")
        self.dataset_rel = "training/datasets/portrait_hd"
        self.dataset_dir = os.path.join(self.drive_dir, *self.dataset_rel.split("/"))
        os.makedirs(self.dataset_dir, exist_ok=True)
        self.status_file = os.path.join(self.tmp_root, "caption_status.json")
        self.pid_file = os.path.join(self.tmp_root, "caption.pid")
        self.log_file = os.path.join(self.tmp_root, "caption.log")
        self.training_pid_file = os.path.join(self.tmp_root, "training.pid")

    def tearDown(self):
        shutil.rmtree(self.tmp_root, ignore_errors=True)

    def _touch_image(self, name, content=b"img"):
        with open(os.path.join(self.dataset_dir, name), "wb") as f:
            f.write(content)

    def test_list_and_pending_images_ignore_non_images_and_existing_captions(self):
        self._touch_image("b.jpg")
        self._touch_image("a.png")
        self._touch_image("c.webp")
        os.makedirs(os.path.join(self.dataset_dir, "nested.png"), exist_ok=True)
        with open(os.path.join(self.dataset_dir, "notes.txt"), "w", encoding="utf-8") as f:
            f.write("ignore me")
        with open(os.path.join(self.dataset_dir, "a.txt"), "w", encoding="utf-8") as f:
            f.write("sks hero, existing")

        self.assertEqual(list_dataset_images(self.dataset_dir), ["a.png", "b.jpg", "c.webp"])
        self.assertEqual(list_dataset_images(os.path.join(self.tmp_root, "missing")), [])

        pending, skipped = pending_images(self.dataset_dir)
        self.assertEqual(pending, ["b.jpg", "c.webp"])
        self.assertEqual(skipped, 1)

        pending_all, skipped_all = pending_images(self.dataset_dir, overwrite=True)
        self.assertEqual(pending_all, ["a.png", "b.jpg", "c.webp"])
        self.assertEqual(skipped_all, 0)

    def test_trigger_worker_writes_captions_and_preserves_existing(self):
        self._touch_image("a.png")
        self._touch_image("b.jpg")
        self._touch_image("c.png")
        with open(os.path.join(self.dataset_dir, "c.txt"), "w", encoding="utf-8") as f:
            f.write("old caption")

        rc = run_caption_worker(
            dataset_dir=self.dataset_dir,
            dataset_rel_path=self.dataset_rel,
            model="trigger",
            trigger_word="sks hero",
            status_file=self.status_file,
            pid_file=self.pid_file,
        )
        self.assertEqual(rc, 0)

        for name in ("a.txt", "b.txt"):
            with open(os.path.join(self.dataset_dir, name), "r", encoding="utf-8") as f:
                self.assertEqual(f.read().strip(), "sks hero, photo")
        with open(os.path.join(self.dataset_dir, "c.txt"), "r", encoding="utf-8") as f:
            self.assertEqual(f.read().strip(), "old caption")

        status = read_caption_status(self.status_file)
        self.assertEqual(status["state"], "completed")
        self.assertEqual((status["done"], status["skipped"], status["failed"]), (2, 1, 0))
        self.assertEqual(status["total"], 2)
        self.assertEqual(status["model"], "trigger")
        self.assertEqual(status["dataset_rel_path"], self.dataset_rel)
        self.assertEqual(status["pid"], os.getpid())
        self.assertIsNone(status["error"])
        self.assertIn("finished_at", status)

    def test_trigger_worker_overwrite_replaces_existing_caption(self):
        self._touch_image("a.png")
        with open(os.path.join(self.dataset_dir, "a.txt"), "w", encoding="utf-8") as f:
            f.write("old caption")
        rc = run_caption_worker(
            dataset_dir=self.dataset_dir,
            dataset_rel_path=self.dataset_rel,
            model="trigger",
            trigger_word="sks_hero",
            overwrite=True,
            status_file=self.status_file,
            pid_file=self.pid_file,
        )
        self.assertEqual(rc, 0)
        with open(os.path.join(self.dataset_dir, "a.txt"), "r", encoding="utf-8") as f:
            self.assertEqual(f.read().strip(), "sks_hero, photo")

    def test_start_auto_caption_validation_errors(self):
        kwargs = dict(
            drive_data_dir=self.drive_dir,
            status_file=self.status_file,
            pid_file=self.pid_file,
            log_file=self.log_file,
            training_pid_file=self.training_pid_file,
        )
        with self.assertRaises(CaptionJobError) as ctx:
            start_auto_caption({"dataset_rel_path": "", "model": "trigger", "trigger_word": "sks"}, **kwargs)
        self.assertEqual(ctx.exception.code, "invalid_dataset")

        with self.assertRaises(CaptionJobError) as ctx:
            start_auto_caption(
                {"dataset_rel_path": "training/datasets/nope", "model": "trigger", "trigger_word": "sks"},
                **kwargs,
            )
        self.assertEqual(ctx.exception.code, "dataset_missing")

        self._touch_image("a.png")
        with self.assertRaises(CaptionJobError) as ctx:
            start_auto_caption({"dataset_rel_path": self.dataset_rel, "model": "blip3"}, **kwargs)
        self.assertEqual(ctx.exception.code, "invalid_model")

        with self.assertRaises(CaptionJobError) as ctx:
            start_auto_caption({"dataset_rel_path": self.dataset_rel, "model": "trigger", "trigger_word": "  "}, **kwargs)
        self.assertEqual(ctx.exception.code, "trigger_required")

        os.remove(os.path.join(self.dataset_dir, "a.png"))
        with self.assertRaises(CaptionJobError) as ctx:
            start_auto_caption(
                {"dataset_rel_path": self.dataset_rel, "model": "trigger", "trigger_word": "sks"},
                **kwargs,
            )
        self.assertEqual(ctx.exception.code, "dataset_empty")

    def test_start_auto_caption_short_circuits_when_all_images_have_captions(self):
        self._touch_image("a.png")
        with open(os.path.join(self.dataset_dir, "a.txt"), "w", encoding="utf-8") as f:
            f.write("sks hero, existing")
        with patch("comfycolab.captioning.subprocess.Popen") as popen:
            result = start_auto_caption(
                {"dataset_rel_path": self.dataset_rel, "model": "trigger", "trigger_word": "sks hero"},
                drive_data_dir=self.drive_dir,
                status_file=self.status_file,
                pid_file=self.pid_file,
                log_file=self.log_file,
                training_pid_file=self.training_pid_file,
            )
        popen.assert_not_called()
        self.assertTrue(result["ok"])
        self.assertEqual(result["pending"], 0)
        self.assertEqual(result["skipped"], 1)
        self.assertIn("message", result)
        self.assertFalse(os.path.exists(self.status_file))

    def test_start_auto_caption_blocks_busy_pids(self):
        self._touch_image("a.png")
        kwargs = dict(
            drive_data_dir=self.drive_dir,
            status_file=self.status_file,
            pid_file=self.pid_file,
            log_file=self.log_file,
            training_pid_file=self.training_pid_file,
        )
        request = {"dataset_rel_path": self.dataset_rel, "model": "trigger", "trigger_word": "sks"}

        with open(self.training_pid_file, "w", encoding="utf-8") as f:
            f.write(f"{os.getpid()}\n")
        with self.assertRaises(CaptionJobError) as ctx:
            start_auto_caption(request, **kwargs)
        self.assertEqual(ctx.exception.code, "trainer_already_running")
        os.remove(self.training_pid_file)

        with open(self.pid_file, "w", encoding="utf-8") as f:
            f.write(f"{os.getpid()}\n")
        with self.assertRaises(CaptionJobError) as ctx:
            start_auto_caption(request, **kwargs)
        self.assertEqual(ctx.exception.code, "caption_already_running")

    def test_start_auto_caption_spawns_worker_and_marks_running(self):
        self._touch_image("a.png")
        self._touch_image("b.png")
        fake_python = os.path.join(self.tmp_root, "venv_python")
        with open(fake_python, "w", encoding="utf-8") as f:
            f.write("#!/bin/sh\n")

        captured = {}

        class FakePopen:
            def __init__(self, cmd, **kwargs):
                captured["cmd"] = list(cmd)
                captured["kwargs"] = kwargs
                self.pid = 4242

        with patch("comfycolab.captioning.subprocess.Popen", FakePopen):
            result = start_auto_caption(
                {"dataset_rel_path": self.dataset_rel, "model": "florence2", "trigger_word": "sks hero"},
                drive_data_dir=self.drive_dir,
                engine="ai_toolkit",
                venv_python=fake_python,
                status_file=self.status_file,
                pid_file=self.pid_file,
                log_file=self.log_file,
                training_pid_file=self.training_pid_file,
            )

        self.assertTrue(result["ok"])
        self.assertEqual(result["pid"], 4242)
        self.assertEqual(result["model"], "florence2")
        self.assertEqual(result["dataset_rel_path"], self.dataset_rel)
        self.assertEqual((result["total"], result["pending"], result["skipped"]), (2, 2, 0))
        self.assertEqual(result["status_file"], self.status_file)

        cmd = captured["cmd"]
        self.assertEqual(cmd[0], fake_python)
        self.assertIn("-m", cmd)
        self.assertIn("comfycolab.captioning", cmd)
        self.assertIn("--worker", cmd)
        self.assertEqual(cmd[cmd.index("--model") + 1], "florence2")
        self.assertEqual(cmd[cmd.index("--trigger-word") + 1], "sks hero")
        self.assertTrue(captured["kwargs"]["start_new_session"])

        status = read_caption_status(self.status_file)
        self.assertEqual(status["state"], "running")
        self.assertEqual(status["total"], 2)
        self.assertEqual(status["done"], 0)

    def test_florence_requires_existing_venv_python_but_trigger_can_fall_back(self):
        self._touch_image("a.png")
        missing_python = os.path.join(self.tmp_root, "no_such_python")
        kwargs = dict(
            drive_data_dir=self.drive_dir,
            venv_python=missing_python,
            status_file=self.status_file,
            pid_file=self.pid_file,
            log_file=self.log_file,
            training_pid_file=self.training_pid_file,
        )
        with self.assertRaises(CaptionJobError) as ctx:
            start_auto_caption({"dataset_rel_path": self.dataset_rel, "model": "florence2"}, **kwargs)
        self.assertEqual(ctx.exception.code, "venv_missing")

        class FakePopen:
            def __init__(self, cmd, **kwargs):
                self.pid = 5151
                self.cmd = list(cmd)

        with patch("comfycolab.captioning.subprocess.Popen", FakePopen):
            result = start_auto_caption(
                {"dataset_rel_path": self.dataset_rel, "model": "trigger", "trigger_word": "sks"},
                **kwargs,
            )
        self.assertTrue(result["ok"])
        self.assertEqual(result["pending"], 1)

    def test_cli_auto_caption_validation_error_and_success_payload(self):
        request = {"dataset_rel_path": self.dataset_rel, "model": "trigger", "trigger_word": "sks"}
        with patch("sys.stdin", io.StringIO(json.dumps(request))), \
             redirect_stdout(io.StringIO()) as out:
            rc = cli.main([
                "auto-caption", "--stdin-json", "--drive-path", self.drive_dir,
                "--model", "trigger",
                "--status-file", self.status_file,
                "--pid-file", self.pid_file,
                "--log-file", self.log_file,
            ])
        self.assertEqual(rc, 2)
        payload = json.loads(out.getvalue().strip().splitlines()[-1])
        self.assertEqual(payload["code"], "dataset_empty")
        self.assertFalse(payload["ok"])

        self._touch_image("a.png")

        class FakePopen:
            def __init__(self, cmd, **kwargs):
                self.pid = 6060

        with patch("sys.stdin", io.StringIO(json.dumps(request))), \
             patch("comfycolab.captioning.subprocess.Popen", FakePopen), \
             redirect_stdout(io.StringIO()) as out:
            rc = cli.main([
                "auto-caption", "--stdin-json", "--drive-path", self.drive_dir,
                "--model", "trigger",
                "--status-file", self.status_file,
                "--pid-file", self.pid_file,
                "--log-file", self.log_file,
            ])
        self.assertEqual(rc, 0)
        payload = json.loads(out.getvalue().strip().splitlines()[-1])
        self.assertTrue(payload["ok"])
        self.assertEqual(payload["pid"], 6060)
        self.assertEqual(payload["dataset_rel_path"], self.dataset_rel)

    def test_telemetry_reports_caption_status_and_suppresses_training_false_positives(self):
        caption_file = os.path.join(self.tmp_root, "telemetry_caption.json")
        status_file = os.path.join(self.tmp_root, "telemetry_training.json")
        gpu_busy = {"gpu_util_percent": 40.0}

        write_caption_status(caption_file, {
            "state": "running", "model": "florence2", "dataset_rel_path": self.dataset_rel,
            "total": 10, "done": 4, "skipped": 0, "failed": 0, "current": "img_05.png",
        })
        payload = collect_queue_payload(
            status_file=status_file,
            gpu_info_override=gpu_busy,
            active_trainer_override="",
            caption_status_file=caption_file,
        )
        self.assertEqual(payload["caption_status"]["state"], "running")
        self.assertEqual(payload["caption_status"]["done"], 4)
        self.assertEqual(payload["caption_status"]["current"], "img_05.png")
        self.assertEqual(payload["training_status"]["state"], "idle")

        write_caption_status(caption_file, {
            "state": "completed", "model": "florence2", "total": 10, "done": 10,
            "skipped": 0, "failed": 0, "finished_at": time.time(),
        })
        payload = collect_queue_payload(
            status_file=status_file,
            gpu_info_override=gpu_busy,
            active_trainer_override="",
            caption_status_file=caption_file,
        )
        self.assertEqual(payload["caption_status"]["state"], "completed")
        self.assertEqual(payload["caption_status"]["done"], 10)
        self.assertEqual(payload["training_status"]["state"], "idle")

        write_caption_status(caption_file, {
            "state": "completed", "total": 10, "done": 10, "finished_at": time.time() - 300,
        })
        payload = collect_queue_payload(
            status_file=status_file,
            gpu_info_override=gpu_busy,
            active_trainer_override="",
            caption_status_file=caption_file,
        )
        self.assertEqual(payload["training_status"]["state"], "training")

        payload = collect_queue_payload(
            status_file=status_file,
            gpu_info_override=gpu_busy,
            active_trainer_override="run.py",
            caption_status_file=caption_file,
        )
        self.assertEqual(payload["training_status"]["state"], "training")

        missing_caption = os.path.join(self.tmp_root, "absent.json")
        payload = collect_queue_payload(
            status_file=status_file,
            gpu_info_override={"gpu_util_percent": 1.0},
            active_trainer_override="",
            caption_status_file=missing_caption,
        )
        self.assertEqual(payload["caption_status"]["state"], "idle")
        self.assertEqual(payload["training_status"]["state"], "idle")

    def test_start_auto_caption_rejects_traversal_and_outside_symlink(self):
        from comfycolab import captioning

        outside_dir = os.path.join(self.tmp_root, "outside_caption")
        os.makedirs(outside_dir, exist_ok=True)
        for bad_rel in ("../../outside_caption", "/etc/passwd", "a/../outside_caption", "bad\x00rel"):
            with self.assertRaises(captioning.CaptionJobError) as ctx:
                captioning.start_auto_caption(
                    {"dataset_rel_path": bad_rel, "model": "trigger", "trigger_word": "ohwx"},
                    drive_data_dir=self.drive_dir,
                    status_file=self.status_file,
                    pid_file=self.pid_file,
                    log_file=self.log_file,
                    training_pid_file=self.training_pid_file,
                )
            self.assertEqual(ctx.exception.code, "invalid_dataset")

        os.makedirs(os.path.join(self.drive_dir, "training", "datasets"), exist_ok=True)
        os.symlink(outside_dir, os.path.join(self.drive_dir, "training", "datasets", "sym_cap"))
        with self.assertRaises(captioning.CaptionJobError) as ctx_sym:
            captioning.start_auto_caption(
                {"dataset_rel_path": "training/datasets/sym_cap", "model": "trigger", "trigger_word": "ohwx"},
                drive_data_dir=self.drive_dir,
                status_file=self.status_file,
                pid_file=self.pid_file,
                log_file=self.log_file,
                training_pid_file=self.training_pid_file,
            )
        self.assertEqual(ctx_sym.exception.code, "invalid_dataset")

    def test_start_auto_caption_writes_pid_in_parent_and_blocks_race(self):
        import subprocess
        import sys
        from unittest.mock import MagicMock
        from comfycolab import captioning

        ds_dir = os.path.join(self.drive_dir, self.dataset_rel)
        os.makedirs(ds_dir, exist_ok=True)
        with open(os.path.join(ds_dir, "a.png"), "wb") as f:
            f.write(b"png")

        sleeper = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(1.0)"])
        try:
            with patch("comfycolab.captioning.subprocess.Popen", return_value=MagicMock(pid=sleeper.pid)):
                res = captioning.start_auto_caption(
                    {"dataset_rel_path": self.dataset_rel, "model": "trigger", "trigger_word": "ohwx"},
                    drive_data_dir=self.drive_dir,
                    status_file=self.status_file,
                    pid_file=self.pid_file,
                    log_file=self.log_file,
                    training_pid_file=self.training_pid_file,
                )
            self.assertEqual(res["pid"], sleeper.pid)
            self.assertTrue(os.path.isfile(self.pid_file))
            with open(self.pid_file, "r", encoding="utf-8") as f:
                self.assertEqual(int(f.read().strip()), sleeper.pid)

            with self.assertRaises(captioning.CaptionJobError) as ctx:
                captioning.start_auto_caption(
                    {"dataset_rel_path": self.dataset_rel, "model": "trigger", "trigger_word": "ohwx"},
                    drive_data_dir=self.drive_dir,
                    status_file=self.status_file,
                    pid_file=self.pid_file,
                    log_file=self.log_file,
                    training_pid_file=self.training_pid_file,
                )
            self.assertEqual(ctx.exception.code, "caption_already_running")
        finally:
            sleeper.kill()
            sleeper.wait(timeout=2)

    def test_florence_worker_loads_dependencies_before_importing_pil_and_keeps_partial_error(self):
        import sys
        import types
        from comfycolab import captioning

        ds_dir = os.path.join(self.drive_dir, self.dataset_rel)
        os.makedirs(ds_dir, exist_ok=True)
        for name in ("good.png", "bad.png"):
            with open(os.path.join(ds_dir, name), "wb") as f:
                f.write(b"png")

        def fake_load():
            fake_pil = types.ModuleType("PIL")

            class _FakeCtx:
                def __init__(self, path):
                    self.path = path
                def __enter__(self):
                    if self.path.endswith("bad.png"):
                        raise OSError("corrupt image")
                    return self
                def __exit__(self, *args):
                    return False
                def convert(self, mode):
                    return self

            fake_image_mod = types.ModuleType("PIL.Image")
            fake_image_mod.open = lambda path: _FakeCtx(path)
            fake_pil.Image = fake_image_mod
            sys.modules["PIL"] = fake_pil
            sys.modules["PIL.Image"] = fake_image_mod
            return ("proc", "model", None, "cpu", None)

        orig_pil = sys.modules.pop("PIL", None)
        orig_pil_img = sys.modules.pop("PIL.Image", None)
        try:
            with patch("comfycolab.captioning._load_florence2", side_effect=fake_load), \
                 patch("comfycolab.captioning._florence_caption", return_value="detailed subject"):
                rc = captioning.run_caption_worker(
                    dataset_dir=ds_dir,
                    dataset_rel_path=self.dataset_rel,
                    model="florence2",
                    trigger_word="sks",
                    status_file=self.status_file,
                    pid_file=self.pid_file,
                )
        finally:
            if orig_pil is not None:
                sys.modules["PIL"] = orig_pil
            else:
                sys.modules.pop("PIL", None)
            if orig_pil_img is not None:
                sys.modules["PIL.Image"] = orig_pil_img
            else:
                sys.modules.pop("PIL.Image", None)

        self.assertEqual(rc, 0)
        self.assertFalse(os.path.exists(self.pid_file))
        st = captioning.read_caption_status(self.status_file)
        self.assertEqual(st["state"], "completed")
        self.assertEqual(st["done"], 1)
        self.assertEqual(st["failed"], 1)
        self.assertIn("bad.png", st["error"] or "")


if __name__ == "__main__":
    unittest.main()
