#!/usr/bin/env python3
"""Zero-dependency repository secret & API key scanner for pre-commit, pre-push, and CI."""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable, Sequence

REPO_ROOT = Path(__file__).resolve().parent.parent

FORBIDDEN_EXACT_NAMES = {
    ".env",
    ".netrc",
    "tokens.json",
    "secrets.json",
    "credentials.json",
    "sessions.json",
    "id_rsa",
    "id_ed25519",
    "id_ecdsa",
}
ALLOWED_ENV_NAMES = {".env.example", ".env.template"}
FORBIDDEN_SUFFIXES = (".pem", ".key", ".p12", ".pfx", ".jks", ".keystore", ".secret", ".secrets")

SECRET_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("GitHub Classic PAT", re.compile(r"\bgh[pousr]_[A-Za-z0-9_]{20,}\b")),
    ("GitHub Fine-Grained PAT", re.compile(r"\bgithub_pat_[A-Za-z0-9_]{20,}\b")),
    ("Tailscale Auth/API Key", re.compile(r"\btskey-(?:auth|api|client)-[A-Za-z0-9_-]{8,}\b")),
    ("HuggingFace Token", re.compile(r"\bhf_[A-Za-z0-9]{20,}\b")),
    ("Google API Key", re.compile(r"\bAIza[0-9A-Za-z_-]{30,}\b")),
    ("Google OAuth Token", re.compile(r"\bya29\.[0-9A-Za-z_-]{20,}\b")),
    ("OpenAI / Anthropic / Stripe Key", re.compile(r"\bsk-(?:proj-|ant-|live_)?[A-Za-z0-9_-]{20,}\b")),
    ("AWS Access Key", re.compile(r"\b(?:AKIA|ASIA)[0-9A-Z]{16}\b")),
    ("Slack Token", re.compile(r"\bxox[baprs]-[0-9A-Za-z-]{10,}\b")),
    ("Private Key Block", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----")),
    ("Civitai URL Token", re.compile(r"[?&]token=[0-9a-fA-F]{24,}")),
    (
        "Hardcoded Secret Assignment",
        re.compile(
            r"""(?i)\b(?:CIVITAI_API_KEY|CIVITAI_TOKEN|HF_TOKEN|TAILSCALE_AUTHKEY|TS_AUTHKEY|GITHUB_TOKEN|FIREBASE_TOKEN|OPENAI_API_KEY|GEMINI_API_KEY)\b\s*[:=]\s*["']([^"'$\s]{12,})["']"""
        ),
    ),
]

TEST_PLACEHOLDER_MARKERS = (
    "test",
    "demo",
    "example",
    "dummy",
    "fake",
    "mock",
    "should-not-appear",
    "keychain-secret",
    "99999abcdef",
)
ALLOW_LINE_MARKERS = ("secret-scan:allow", "gitleaks:allow")


@dataclass(frozen=True)
class Finding:
    """Represents a masked secret or forbidden-filename violation."""

    path: str
    line: int
    rule: str
    masked_value: str


def mask_secret(value: str) -> str:
    """Redacts a detected token so raw credentials never appear in terminal output."""
    cleaned = value.strip()
    if len(cleaned) <= 10:
        return (cleaned[:3] if len(cleaned) >= 3 else cleaned[:1]) + "***"
    return f"{cleaned[:6]}...{cleaned[-4:]}"


def is_forbidden_filename(rel_path: str) -> bool:
    """Returns True when the basename matches credential files that must never be committed."""
    name = Path(rel_path).name.lower()
    if name in ALLOWED_ENV_NAMES:
        return False
    if name in FORBIDDEN_EXACT_NAMES or name.startswith(".env."):
        return True
    return name.endswith(FORBIDDEN_SUFFIXES)


def _is_test_path(rel_path: str) -> bool:
    parts = [p.lower() for p in Path(rel_path).parts]
    return "tests" in parts or Path(rel_path).name.lower().startswith("test_")


def _is_allowed_test_placeholder(rel_path: str, matched: str, full_line: str) -> bool:
    if not _is_test_path(rel_path):
        return False
    haystack = f"{matched} {full_line}".lower()
    return any(marker in haystack for marker in TEST_PLACEHOLDER_MARKERS)


def scan_text(rel_path: str, text: str, *, line_offset: int = 0) -> list[Finding]:
    """Scans UTF-8 text line by line against secret patterns."""
    findings: list[Finding] = []
    for idx, line in enumerate(text.splitlines(), 1):
        if any(marker in line for marker in ALLOW_LINE_MARKERS):
            continue
        for rule_name, pattern in SECRET_PATTERNS:
            for match in pattern.finditer(line):
                token = match.group(1) if match.lastindex else match.group(0)
                if rule_name == "Hardcoded Secret Assignment":
                    # Ignore regex examples, parameter defaults, or env var references like $TOKEN
                    if token.startswith(("$", "{")) or "..." in token:
                        continue
                if _is_allowed_test_placeholder(rel_path, match.group(0), line):
                    continue
                findings.append(
                    Finding(
                        path=rel_path,
                        line=line_offset + idx,
                        rule=rule_name,
                        masked_value=mask_secret(token),
                    )
                )
    return findings


def scan_notebook_bytes(rel_path: str, raw: bytes) -> list[Finding]:
    """Inspects Jupyter notebook cell sources and outputs for populated tokens/secrets."""
    findings: list[Finding] = []
    try:
        nb = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        return scan_text(rel_path, raw.decode("utf-8", errors="ignore"))

    for cell_idx, cell in enumerate(nb.get("cells", [])):
        source = "".join(cell.get("source", []))
        for finding in scan_text(rel_path, source, line_offset=cell_idx * 1000):
            findings.append(finding)
        for out in cell.get("outputs", []):
            chunks: list[str] = []
            if isinstance(out.get("text"), list):
                chunks.extend(out["text"])
            elif isinstance(out.get("text"), str):
                chunks.append(out["text"])
            data = out.get("data")
            if isinstance(data, dict):
                for val in data.values():
                    if isinstance(val, list):
                        chunks.extend(str(item) for item in val)
                    elif isinstance(val, str):
                        chunks.append(val)
            if chunks:
                findings.extend(
                    scan_text(
                        f"{rel_path}#cell[{cell_idx}].output",
                        "\n".join(chunks),
                    )
                )
    return findings


def scan_blob(rel_path: str, raw: bytes) -> list[Finding]:
    """Scans a file's filename and content bytes for credential leaks."""
    findings: list[Finding] = []
    if is_forbidden_filename(rel_path):
        findings.append(
            Finding(
                path=rel_path,
                line=0,
                rule="Forbidden Secret Filename",
                masked_value=Path(rel_path).name,
            )
        )
        return findings

    if b"\x00" in raw[:4096]:
        return findings

    if rel_path.lower().endswith(".ipynb"):
        findings.extend(scan_notebook_bytes(rel_path, raw))
        return findings

    text = raw.decode("utf-8", errors="ignore")
    findings.extend(scan_text(rel_path, text))
    return findings


def _git_output(args: Sequence[str], *, text: bool = True) -> bytes | str:
    return subprocess.check_output(["git", *args], cwd=REPO_ROOT, text=text)


def scan_staged() -> list[Finding]:
    """Scans git index blobs staged for commit."""
    names_raw = _git_output(["diff", "--cached", "--name-only", "--diff-filter=ACMR"], text=True)
    assert isinstance(names_raw, str)
    findings: list[Finding] = []
    for rel_path in [line.strip() for line in names_raw.splitlines() if line.strip()]:
        blob = _git_output(["show", f":{rel_path}"], text=False)
        assert isinstance(blob, bytes)
        findings.extend(scan_blob(rel_path, blob))
    return findings


def scan_all_tracked() -> list[Finding]:
    """Scans all tracked files currently registered in git."""
    names_raw = _git_output(["ls-files"], text=True)
    assert isinstance(names_raw, str)
    findings: list[Finding] = []
    for rel_path in [line.strip() for line in names_raw.splitlines() if line.strip()]:
        full_path = REPO_ROOT / rel_path
        if not full_path.is_file():
            continue
        findings.extend(scan_blob(rel_path, full_path.read_bytes()))
    return findings


def scan_explicit_files(paths: Iterable[str]) -> list[Finding]:
    """Scans explicit filesystem paths (used in tests or manual audits)."""
    findings: list[Finding] = []
    for raw_path in paths:
        p = Path(raw_path)
        if not p.is_absolute():
            p = (REPO_ROOT / p).resolve()
        try:
            rel_path = str(p.relative_to(REPO_ROOT))
        except ValueError:
            rel_path = str(p)
        if p.is_file():
            findings.extend(scan_blob(rel_path, p.read_bytes()))
        elif is_forbidden_filename(rel_path):
            findings.append(Finding(rel_path, 0, "Forbidden Secret Filename", p.name))
    return findings


def format_findings(findings: Sequence[Finding]) -> str:
    """Formats masked findings into a concise diagnostic message."""
    lines = ["Secret scan detected potential credentials or sensitive files:"]
    for item in findings:
        loc = f"{item.path}:{item.line}" if item.line > 0 else item.path
        lines.append(f"  - {loc} [{item.rule}] -> {item.masked_value}")
    lines.append(
        "Remove the secret (store tokens in macOS Keychain / Colab Secrets / .env) "
        "or annotate verified false-positives with `# secret-scan:allow`."
    )
    return "\n".join(lines)


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Check repo files for leaked secrets or API keys.")
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--staged", action="store_true", help="Scan git staged index blobs.")
    mode.add_argument("--all", action="store_true", help="Scan all git-tracked files.")
    mode.add_argument("--files", nargs="+", help="Scan explicit file paths.")
    args = parser.parse_args(argv)

    if args.staged:
        findings = scan_staged()
    elif args.all:
        findings = scan_all_tracked()
    else:
        findings = scan_explicit_files(args.files)

    if findings:
        print(format_findings(findings), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
