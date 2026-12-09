"""Unit tests for the repository secret scanner (scripts/check_secrets.py)."""

from __future__ import annotations

import importlib.util
import io
import json
import sys
import tempfile
import unittest
from contextlib import redirect_stderr
from pathlib import Path

SCANNER_PATH = Path(__file__).resolve().parents[2] / "scripts" / "check_secrets.py"
_SPEC = importlib.util.spec_from_file_location("check_secrets", SCANNER_PATH)
assert _SPEC is not None and _SPEC.loader is not None
check_secrets = importlib.util.module_from_spec(_SPEC)
sys.modules["check_secrets"] = check_secrets
_SPEC.loader.exec_module(check_secrets)


class TestSecretScanner(unittest.TestCase):
    def test_forbidden_filenames_and_safe_templates(self) -> None:
        self.assertTrue(check_secrets.is_forbidden_filename(".env"))
        self.assertTrue(check_secrets.is_forbidden_filename("sub/.env.local"))
        self.assertTrue(check_secrets.is_forbidden_filename("config/tokens.json"))
        self.assertTrue(check_secrets.is_forbidden_filename("ssh/id_ed25519"))
        self.assertTrue(check_secrets.is_forbidden_filename("cert/server.pem"))
        self.assertFalse(check_secrets.is_forbidden_filename(".env.example"))
        self.assertFalse(check_secrets.is_forbidden_filename("app/.env.template"))

    def test_detects_and_masks_secret_patterns(self) -> None:
        fake_gh = "ghp_" + "9XyZ1234567890AbCdEfGhIjKlMnOpQr"
        fake_hf = "hf_" + "AbCdEfGhIjKlMnOpQrStUvWxYz123456"
        fake_ts = "tskey-auth-" + "k9X2mQ8vR4pL1zW7"
        fake_pem = "-----BEGIN " + "OPENSSH PRIVATE KEY-----"
        fake_civitai = "https://civitai.com/api/download/models/42?token=" + ("a1b2c3d4" * 4)

        sample = "\n".join(
            [
                f'token = "{fake_gh}"',
                f'hf = "{fake_hf}"',
                f'tailscale = "{fake_ts}"',
                fake_pem,
                f'url = "{fake_civitai}"',
                "CIVITAI_API_KEY" + ' = "real_secret_value_123456"',
            ]
        )

        findings = check_secrets.scan_text("src/app.py", sample)
        rules = {f.rule for f in findings}
        self.assertIn("GitHub Classic PAT", rules)
        self.assertIn("HuggingFace Token", rules)
        self.assertIn("Tailscale Auth/API Key", rules)
        self.assertIn("Private Key Block", rules)
        self.assertIn("Civitai URL Token", rules)
        self.assertIn("Hardcoded Secret Assignment", rules)

        formatted = check_secrets.format_findings(findings)
        for secret in (fake_gh, fake_hf, fake_ts, "real_secret_value_123456"):
            self.assertNotIn(secret, formatted)

    def test_notebook_source_and_outputs_scanned(self) -> None:
        fake_hf = "hf_" + "ZyXwVuTsRqPoNmLkJiHgFeDcBa654321"
        nb_payload = {
            "cells": [
                {
                    "cell_type": "code",
                    "source": ['HF_Token = "', fake_hf, '"\n'],
                    "outputs": [{"text": [f"Leaked output {fake_hf}\n"]}],
                }
            ]
        }
        raw = json.dumps(nb_payload).encode("utf-8")
        findings = check_secrets.scan_blob("notebooks/user.ipynb", raw)
        self.assertEqual(len(findings), 3)
        formatted = check_secrets.format_findings(findings)
        self.assertNotIn(fake_hf, formatted)

    def test_test_placeholders_vs_real_keys_and_inline_allow(self) -> None:
        demo_ts = "tskey-auth-" + "demo-123"
        real_ts = "tskey-auth-" + "AbCdEf9876543210"
        allowed_gh = "ghp_" + "9XyZ1234567890AbCdEfGhIjKlMnOpQr"

        self.assertEqual(
            check_secrets.scan_text("tests/sample_test.py", f'key = "{demo_ts}"'),
            [],
        )
        self.assertEqual(
            len(check_secrets.scan_text("tests/sample_test.py", f'key = "{real_ts}"')),
            1,
        )
        self.assertEqual(
            check_secrets.scan_text("src/config.py", f'PAT = "{allowed_gh}"  # secret-scan:allow'),
            [],
        )

    def test_cli_files_mode_and_repo_all_clean(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bad_file = Path(tmp) / "leaked.py"
            secret = "hf_" + "LmNoPqRsTuVwXyZ1234567890AbCdEf"
            bad_file.write_text(f'TOKEN = "{secret}"\n', encoding="utf-8")
            stderr = io.StringIO()
            with redirect_stderr(stderr):
                rc = check_secrets.main(["--files", str(bad_file)])
            self.assertEqual(rc, 1)
            self.assertNotIn(secret, stderr.getvalue())

        self.assertEqual(check_secrets.main(["--all"]), 0)


if __name__ == "__main__":
    unittest.main()
