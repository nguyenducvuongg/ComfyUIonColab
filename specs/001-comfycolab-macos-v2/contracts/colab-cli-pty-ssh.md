# Contract: macOS `google-colab-cli` PTY & Single SSH Tunnel

## 1. Pre-Flight Environment Contract (`PreFlightService`)

1. **Binary Resolution (`colab`)**:
   - Search order: `/opt/homebrew/bin/colab`, `~/.local/bin/colab`, `/usr/local/bin/colab`, then `PATH` via `/usr/bin/which colab`.
   - **Invariant**: Always store and pass the resolved **absolute path** (never rely on bare `"colab"` inside GUI `Process` or OpenSSH `ProxyCommand`).
   - 1-click install if missing (requires `uv`): `uv tool install google-colab-cli`.
2. **SSH Ed25519 Key**:
   - Require `~/.ssh/id_ed25519` and `~/.ssh/id_ed25519.pub`.
   - If missing, generate non-interactively: `ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519` (ensure `~/.ssh` mode `0700`).
3. **CLI Settings (`~/.config/colab-cli/settings.json`)**:
   - Read existing JSON dictionary if present (preserve all unknown keys).
   - Set `"enable_update_check": false` and write atomically (prevents update banners from corrupting `colab ssh --proxy-mode` stdout stream).

---

## 2. Subprocess & PTY Command Matrix

| Operation | Command Template | Execution Mode | Expected Behavior / Error Signals |
| :--- | :--- | :--- | :--- |
| Session List | `<COLAB> sessions` | `Process` (stdout) + fallback `~/.config/colab-cli/sessions.json` | Detect active `comfy-app` for Re-attach |
| Session Status | `<COLAB> status -s <SESSION>` | `Process` (stdout/exit) | Confirm session health before Re-attach |
| Provision VM | `<COLAB> new -s <SESSION> --gpu <GPU> [--high-mem]` | `PTYProcessRunner` | May emit Colab `oauth2` URL (`token_usage=remote`) on first run; detect `429`/`503`/entitlement errors |
| Mount Drive | `<COLAB> drivemount -s <SESSION>` | `PTYProcessRunner` | CLI auto-opens consent URL (`utils.open_url_in_browser`); waits on TTY (`Enter` or fallback code); hard `120s` Colab timeout |
| Single Tunnel + Remote Bootstrap | `/usr/bin/ssh -T -L 127.0.0.1:<LOCAL_PORT>:127.0.0.1:8188 -o "ProxyCommand=<COLAB> ssh --proxy-mode -s <SESSION>" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=3 root@colab-runtime "<REMOTE_CMD>"` | `Process` / `PTYProcessRunner` (monitored single PID) | Only 1 concurrent SSH process allowed (`HTTP 429` otherwise) |
| Model Download (US4) | **Must close or avoid conflict?** See concurrency rule below | Over existing single session or brief command | Note: because Colab limits active `colab ssh` sessions (often 1), execute download via existing control connection OR pause log-tail tunnel, run `download` command, and restore tunnel cleanly |
| Stop VM | `<COLAB> stop -s <SESSION>` | `Process` (timeout `15s`) | Tears down Colab runtime & stops Compute Units billing |

> **Important Concurrency Note for US4 (`download`):** `google-colab-cli` enforces a strict per-runtime SSH session limit (often 1 active `colab ssh`, returning `HTTP 429` on a second connection). Therefore, `ColabOrchestrator` MUST **NOT** open a second parallel `colab ssh` process for downloads while the log-tail tunnel is alive. Instead, use SSH `ControlMaster` multiplexing over the **single** `ssh` connection (`-o ControlMaster=auto -o ControlPath=/tmp/comfycolab-%r@%h:%p -o ControlPersist=no` or an interactive command on the single session), OR cleanly pause/resume if ControlMaster is unavailable. Task 7 & Task 11 verify `ControlMaster` behavior during the Task 0 PoC spike!

---

## 3. PTY Output Classification Contract (`PTYOutputParser` — Verified on `google-colab-cli==0.8.1`)

1. **Google OAuth URL Detection**:
   - Regex: `https://accounts\.google\.com/o/oauth2/[^\s\)\]]+`
   - **Rule A (Initial Colab CLI Auth — `auth.py:279-282`)**: Matches `"To authorize colab-cli, visit this URL"` / `"Enter the authorization code:"` or URL containing `token_usage=remote` → transition to `.waitingForColabAuth(authURL:)`. CLI does NOT open a browser automatically here, so the app opens the URL once via `NSWorkspace.shared.open`.
   - **Rule B (Drive Mount Auth — `commands/automation.py:111-195`)**: During `colab drivemount`, matches `"REQUIRED: Google Drive Authorization needed."` / `"Press Enter after you have granted access..."` → transition to `.waitingForDriveAuth(authURL:promptKind:deadline:)` (`deadline = now + 120s`, `promptKind = .pressEnter`).
     - **No Duplicate Tab Rule**: CLI calls `open_url_in_browser(uri)` and prints `"[colab] Opened the authorization page in your default browser."`. Only auto-open the URL from Swift if that confirmation line was **not** emitted.
     - **Completion / Mismatch**: `"[colab] Credentials propagated. Resuming mount..."` signals auth passed; `"[colab] Drive credentials could not be propagated"` classifies as `AppError.colabAuthFailed` (account mismatch).
2. **Error Pattern Matching (`session.py` + `ssh.py`)**:
   - `"SSH session limit reached (HTTP 429)"` or `"Already-active SSH session (HTTP 429)"` → `AppError.sshConcurrencyLimit429` (recover on reconnect using `--force` in `ProxyCommand` after tearing down local process).
   - `"Allocation refused (precondition failed)"` / `"Backend returned HTTP 502"` / `503` / `504` / `"timed out"` during `colab new` → `AppError.gpuUnavailable`
   - `"Backend rejected accelerator"` / `"quota or entitlement"` / `"Forbidden (HTTP 403)"` → `AppError.freeTierRestricted`
   - `"mount failed"` or `120s` deadline exceeded → `AppError.driveMountTimeout`
3. **Teardown Discipline Before Reconnect**:
   - Send `SIGTERM` to `ssh` child process group (`kill(-pid, SIGTERM)`), wait up to `3.0s`, send `SIGKILL` if still alive, wait `2.0s` cooldown so Colab backend releases the WebSocket SSH slot before spawning replacement tunnel (passing `--force` when recovering from `HTTP 429` or abrupt disconnect).
