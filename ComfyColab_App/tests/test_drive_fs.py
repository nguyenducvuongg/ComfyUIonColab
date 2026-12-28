import io
import json
import os
import shutil
import tarfile
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout

from comfycolab import cli
from comfycolab.drive_fs import (
    DriveFSError,
    delete_entry,
    list_directory,
    make_directory,
    move_entry,
    preview_file,
    receive_tar_stream,
    rename_entry,
    resolve_safe_path,
    stream_raw_file,
    write_text_file,
)


class TestDriveFS(unittest.TestCase):
    def setUp(self):
        self.tmp_root = tempfile.mkdtemp(prefix="test_drive_fs_")
        self.drive_dir = os.path.join(self.tmp_root, "ComfyUI_Data")
        self.outside_dir = os.path.join(self.tmp_root, "outside")
        os.makedirs(os.path.join(self.drive_dir, "models", "loras"), exist_ok=True)
        os.makedirs(os.path.join(self.drive_dir, "training", "datasets", "char_v1"), exist_ok=True)
        os.makedirs(self.outside_dir, exist_ok=True)
        with open(os.path.join(self.outside_dir, "secret.txt"), "w", encoding="utf-8") as f:
            f.write("top-secret")

    def tearDown(self):
        shutil.rmtree(self.tmp_root, ignore_errors=True)

    def test_path_traversal_and_symlink_escape_rejected(self):
        with self.assertRaises(DriveFSError):
            resolve_safe_path(self.drive_dir, "../outside/secret.txt")

        with self.assertRaises(DriveFSError):
            resolve_safe_path(self.drive_dir, "models/../../outside")

        with self.assertRaises(DriveFSError):
            resolve_safe_path(self.drive_dir, "bad\x00name")

        escape_link = os.path.join(self.drive_dir, "escape_link")
        os.symlink(self.outside_dir, escape_link)
        with self.assertRaises(DriveFSError):
            resolve_safe_path(self.drive_dir, "escape_link/secret.txt")

    def test_protected_directories_cannot_be_deleted_renamed_or_moved(self):
        for protected in ("", "models", "models/loras", "training/datasets"):
            with self.assertRaises(DriveFSError):
                delete_entry(self.drive_dir, protected, recursive=True)
            if protected:
                with self.assertRaises(DriveFSError):
                    rename_entry(self.drive_dir, protected, "hacked")
                with self.assertRaises(DriveFSError):
                    move_entry(self.drive_dir, protected, "training")

    def test_crud_list_preview_write_and_raw_streaming(self):
        make_directory(self.drive_dir, "training/datasets/char_v1/sub")
        write_text_file(
            self.drive_dir,
            "training/datasets/char_v1/img01.txt",
            b"ohwx woman portrait",
        )
        # Tiny 1x1 valid PNG
        tiny_png = (
            b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01"
            b"\x08\x06\x00\x00\x00\x1f\x15c4\x00\x00\x00\nIDATx\x9cc\x00\x01\x00"
            b"\x00\x05\x00\x01\r\n-\xb4\x00\x00\x00\x00IEND\xaeB`\x82"
        )
        with open(os.path.join(self.drive_dir, "training", "datasets", "char_v1", "img01.png"), "wb") as f:
            f.write(tiny_png)

        listed = list_directory(self.drive_dir, "training/datasets/char_v1")
        names = [e["name"] for e in listed["entries"]]
        self.assertEqual(names, ["sub", "img01.png", "img01.txt"])
        self.assertIn("drive_free_bytes", listed["disk"])

        filtered = list_directory(self.drive_dir, "training/datasets/char_v1", search="txt")
        self.assertEqual([e["name"] for e in filtered["entries"]], ["img01.txt"])

        txt_prev = preview_file(self.drive_dir, "training/datasets/char_v1/img01.txt")
        self.assertEqual(txt_prev["kind"], "text")
        self.assertEqual(txt_prev["text"], "ohwx woman portrait")

        write_text_file(
            self.drive_dir,
            "training/datasets/char_v1/song01.lrc",
            b"[00:01.00] Hello music lora\n",
        )
        lrc_prev = preview_file(self.drive_dir, "training/datasets/char_v1/song01.lrc")
        self.assertEqual(lrc_prev["kind"], "text")
        self.assertIn("Hello music lora", lrc_prev["text"])

        img_prev = preview_file(self.drive_dir, "training/datasets/char_v1/img01.png")
        self.assertEqual(img_prev["kind"], "image")
        self.assertTrue(len(img_prev["base64"]) > 10)

        raw_buf = io.BytesIO()
        stream_raw_file(self.drive_dir, "training/datasets/char_v1/img01.png", raw_buf)
        self.assertEqual(raw_buf.getvalue(), tiny_png)

        rename_entry(self.drive_dir, "training/datasets/char_v1/img01.txt", "caption01.txt")
        move_entry(self.drive_dir, "training/datasets/char_v1/caption01.txt", "training/datasets/char_v1/sub")
        self.assertTrue(
            os.path.isfile(os.path.join(self.drive_dir, "training", "datasets", "char_v1", "sub", "caption01.txt"))
        )
        delete_entry(self.drive_dir, "training/datasets/char_v1/sub", recursive=True)
        self.assertFalse(
            os.path.exists(os.path.join(self.drive_dir, "training", "datasets", "char_v1", "sub"))
        )

    def test_receive_tar_extracts_valid_files_and_blocks_zip_slip_and_symlinks(self):
        # 1) Valid tar upload
        valid_tar = io.BytesIO()
        with tarfile.open(fileobj=valid_tar, mode="w") as tf:
            info = tarfile.TarInfo("batch/photo.txt")
            payload = b"1girl, studio light"
            info.size = len(payload)
            tf.addfile(info, io.BytesIO(payload))
        valid_tar.seek(0)

        res = receive_tar_stream(self.drive_dir, "training/datasets", valid_tar)
        self.assertEqual(res["extracted_files"], 1)
        self.assertTrue(
            os.path.isfile(os.path.join(self.drive_dir, "training", "datasets", "batch", "photo.txt"))
        )

        # 2) Zip-slip traversal blocked
        evil_tar = io.BytesIO()
        with tarfile.open(fileobj=evil_tar, mode="w") as tf:
            info = tarfile.TarInfo("../escape.txt")
            info.size = 4
            tf.addfile(info, io.BytesIO(b"evil"))
        evil_tar.seek(0)
        with self.assertRaises(DriveFSError):
            receive_tar_stream(self.drive_dir, "training/datasets", evil_tar)

        # 3) Symlink blocked
        link_tar = io.BytesIO()
        with tarfile.open(fileobj=link_tar, mode="w") as tf:
            info = tarfile.TarInfo("badlink")
            info.type = tarfile.SYMTYPE
            info.linkname = "/etc/passwd"
            tf.addfile(info)
        link_tar.seek(0)
        with self.assertRaises(DriveFSError):
            receive_tar_stream(self.drive_dir, "training/datasets", link_tar)

    def test_cli_drive_fs_list_and_error_handling(self):
        buf = io.StringIO()
        with redirect_stdout(buf):
            rc = cli.main(["drive-fs", "list", "--drive-path", self.drive_dir, "--path", ""])
        self.assertEqual(rc, 0)
        data = json.loads(buf.getvalue())
        self.assertEqual(data["path"], "")

        err_buf = io.StringIO()
        with redirect_stderr(err_buf):
            rc_err = cli.main(["drive-fs", "delete", "--drive-path", self.drive_dir, "--path", "models"])
        self.assertEqual(rc_err, 1)
        self.assertIn("error", json.loads(err_buf.getvalue()))

    def test_symlink_to_protected_dir_does_not_wipe_or_move_target(self):
        from comfycolab import drive_fs

        protected_file = os.path.join(self.drive_dir, "models", "loras", "keep.safetensors")
        with open(protected_file, "wb") as f:
            f.write(b"lora-weights")

        os.symlink(os.path.join(self.drive_dir, "models", "loras"), os.path.join(self.drive_dir, "link_loras"))

        res_rename = drive_fs.rename_entry(self.drive_dir, "link_loras", "link_loras_renamed")
        self.assertEqual(res_rename["to"], "link_loras_renamed")
        self.assertTrue(os.path.islink(os.path.join(self.drive_dir, "link_loras_renamed")))
        self.assertTrue(os.path.isdir(os.path.join(self.drive_dir, "models", "loras")))

        os.makedirs(os.path.join(self.drive_dir, "staging"), exist_ok=True)
        drive_fs.move_entry(self.drive_dir, "link_loras_renamed", "staging")
        self.assertTrue(os.path.islink(os.path.join(self.drive_dir, "staging", "link_loras_renamed")))
        self.assertTrue(os.path.isdir(os.path.join(self.drive_dir, "models", "loras")))

        drive_fs.delete_entry(self.drive_dir, "staging/link_loras_renamed")
        self.assertFalse(os.path.lexists(os.path.join(self.drive_dir, "staging", "link_loras_renamed")))
        self.assertTrue(os.path.isfile(protected_file))

    def test_receive_tar_rejects_preexisting_symlink_escape(self):
        from comfycolab import drive_fs

        os.symlink(self.outside_dir, os.path.join(self.drive_dir, "escape_dir"))
        buf = io.BytesIO()
        with tarfile.open(fileobj=buf, mode="w") as tf:
            payload = b"pwned"
            ti = tarfile.TarInfo(name="escape_dir/pwned.txt")
            ti.size = len(payload)
            tf.addfile(ti, io.BytesIO(payload))
        with self.assertRaises(drive_fs.DriveFSError):
            drive_fs.receive_tar_stream(self.drive_dir, "", io.BytesIO(buf.getvalue()))
        self.assertFalse(os.path.exists(os.path.join(self.outside_dir, "pwned.txt")))


if __name__ == "__main__":
    unittest.main()
