#!/usr/bin/env bash
set -euo pipefail

REPO_URL="${COMFYCOLAB_REPO_URL:-https://github.com/nguyenducvuongg/ComfyUIonColab.git}"
REPO_DIR="${COMFYCOLAB_REPO_DIR:-/content/ComfyUIonColab}"
PID_FILE="${COMFYCOLAB_PID_FILE:-/tmp/comfycolab_server.pid}"
LOG_FILE="${COMFYCOLAB_LOG_FILE:-/tmp/comfyui.log}"
TAILSCALE_PID_FILE="${COMFYCOLAB_TAILSCALE_PID_FILE:-/tmp/comfycolab_tailscaled.pid}"
TAILSCALE_URL_FILE="${COMFYCOLAB_TAILSCALE_URL_FILE:-/tmp/comfycolab_tailscale_url.txt}"

DRIVE_PATH="/content/drive/MyDrive/ComfyUI_Data"
COMFYUI_DIR="/content/ComfyUI"
PORT="8188"
UPDATE_NODES="1"
INSTALL_VIDEO_NODES="1"
USE_BACKUP="1"
SYNC_OUTPUT_INPUT="1"
INSTALL_COMFYREEL="0"
ENABLE_TAILSCALE="0"
TAILSCALE_HOSTNAME="colab-comfy"
EXTRA_ARGS="--preview-method auto --enable-cors-header"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --drive-path) DRIVE_PATH="$2"; shift 2 ;;
    --drive-path=*) DRIVE_PATH="${1#*=}"; shift ;;
    --comfyui-dir) COMFYUI_DIR="$2"; shift 2 ;;
    --comfyui-dir=*) COMFYUI_DIR="${1#*=}"; shift ;;
    --port) PORT="$2"; shift 2 ;;
    --port=*) PORT="${1#*=}"; shift ;;
    --extra-args) EXTRA_ARGS="$2"; shift 2 ;;
    --extra-args=*) EXTRA_ARGS="${1#*=}"; shift ;;
    --update-nodes)
      if [ "$#" -ge 2 ] && [[ "$2" != --* ]]; then UPDATE_NODES="$2"; shift 2; else UPDATE_NODES="1"; shift; fi ;;
    --update-nodes=*) UPDATE_NODES="${1#*=}"; shift ;;
    --no-update-nodes) UPDATE_NODES="0"; shift ;;
    --install-video-nodes)
      if [ "$#" -ge 2 ] && [[ "$2" != --* ]]; then INSTALL_VIDEO_NODES="$2"; shift 2; else INSTALL_VIDEO_NODES="1"; shift; fi ;;
    --install-video-nodes=*) INSTALL_VIDEO_NODES="${1#*=}"; shift ;;
    --no-install-video-nodes) INSTALL_VIDEO_NODES="0"; shift ;;
    --use-backup)
      if [ "$#" -ge 2 ] && [[ "$2" != --* ]]; then USE_BACKUP="$2"; shift 2; else USE_BACKUP="1"; shift; fi ;;
    --use-backup=*) USE_BACKUP="${1#*=}"; shift ;;
    --no-backup) USE_BACKUP="0"; shift ;;
    --sync-output-input)
      if [ "$#" -ge 2 ] && [[ "$2" != --* ]]; then SYNC_OUTPUT_INPUT="$2"; shift 2; else SYNC_OUTPUT_INPUT="1"; shift; fi ;;
    --sync-output-input=*) SYNC_OUTPUT_INPUT="${1#*=}"; shift ;;
    --no-sync-output-input) SYNC_OUTPUT_INPUT="0"; shift ;;
    --install-comfyreel)
      if [ "$#" -ge 2 ] && [[ "$2" != --* ]]; then INSTALL_COMFYREEL="$2"; shift 2; else INSTALL_COMFYREEL="1"; shift; fi ;;
    --install-comfyreel=*) INSTALL_COMFYREEL="${1#*=}"; shift ;;
    --no-install-comfyreel) INSTALL_COMFYREEL="0"; shift ;;
    --enable-tailscale)
      if [ "$#" -ge 2 ] && [[ "$2" != --* ]]; then ENABLE_TAILSCALE="$2"; shift 2; else ENABLE_TAILSCALE="1"; shift; fi ;;
    --enable-tailscale=*) ENABLE_TAILSCALE="${1#*=}"; shift ;;
    --no-enable-tailscale) ENABLE_TAILSCALE="0"; shift ;;
    --tailscale-hostname) TAILSCALE_HOSTNAME="$2"; shift 2 ;;
    --tailscale-hostname=*) TAILSCALE_HOSTNAME="${1#*=}"; shift ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 2
      ;;
  esac
done

to_bool_flag() {
  local lower_val pos_flag="$2" neg_flag="$3"
  lower_val="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
  case "${lower_val}" in
    0|false|no|off) printf '%s' "${neg_flag}" ;;
    *) printf '%s' "${pos_flag}" ;;
  esac
}

server_healthy() {
  if command -v curl >/dev/null 2>&1; then
    curl -sf "http://127.0.0.1:${PORT}/system_stats" >/dev/null 2>&1
    return $?
  elif command -v ss >/dev/null 2>&1; then
    ss -ltn 2>/dev/null | grep -Eq "[:.]${PORT}[[:space:]]"
    return $?
  fi
  return 1
}

echo "[COMFYCOLAB_STAGE:REPO_SYNC]"
if [ -d "${REPO_DIR}/.git" ]; then
  git -C "${REPO_DIR}" fetch --depth 1 origin
  git -C "${REPO_DIR}" reset --hard FETCH_HEAD
else
  rm -rf "${REPO_DIR}"
  mkdir -p "$(dirname "${REPO_DIR}")"
  git clone --depth 1 "${REPO_URL}" "${REPO_DIR}"
fi

if [ -d "${REPO_DIR}/ComfyColab_App/comfycolab" ]; then
  ENGINE_DIR="${REPO_DIR}/ComfyColab_App"
elif [ -d "${REPO_DIR}/v2-macos-app/comfycolab" ]; then
  ENGINE_DIR="${REPO_DIR}/v2-macos-app"
elif [ -d "${REPO_DIR}/comfycolab" ]; then
  ENGINE_DIR="${REPO_DIR}"
else
  echo "Error: comfycolab package not found in ${REPO_DIR}" >&2
  exit 1
fi

if [ -f "${PID_FILE}" ]; then
  SERVER_PID="$(tr -d '[:space:]' < "${PID_FILE}" || true)"
  if [ -n "${SERVER_PID}" ] && kill -0 "${SERVER_PID}" 2>/dev/null && server_healthy; then
    echo "[COMFYCOLAB_STAGE:REATTACHED]"
    HOT_STARTED_TS=0
    if [ "$(to_bool_flag "${ENABLE_TAILSCALE}" "1" "0")" = "1" ]; then
      TS_PID=""
      if [ -f "${TAILSCALE_PID_FILE}" ]; then
        TS_PID="$(tr -d '[:space:]' < "${TAILSCALE_PID_FILE}" || true)"
      fi
      if [ ! -s "${TAILSCALE_URL_FILE}" ] || [ -z "${TS_PID}" ] || ! kill -0 "${TS_PID}" 2>/dev/null; then
        HOT_STARTED_TS=1
        PYTHONPATH="${ENGINE_DIR}" python3 -u - "${DRIVE_PATH}" "${PORT}" "${TAILSCALE_HOSTNAME}" "${TAILSCALE_PID_FILE}" "${TAILSCALE_URL_FILE}" <<'PY' || true
import sys
from comfycolab.ssh_tunnel import start_tailscale_serve_only
start_tailscale_serve_only(
    data_dir=sys.argv[1],
    comfy_port=int(sys.argv[2]),
    tailscale_hostname=sys.argv[3],
    detach=True,
    pid_file=sys.argv[4],
    url_file=sys.argv[5],
)
PY
      fi
    fi
    if [ "${HOT_STARTED_TS}" -eq 0 ] && [ -s "${TAILSCALE_URL_FILE}" ]; then
      TS_URL="$(tr -d '\r\n' < "${TAILSCALE_URL_FILE}" || true)"
      if [ -n "${TS_URL}" ]; then
        echo "[COMFYCOLAB_TAILSCALE_URL:${TS_URL}]"
      fi
    fi
    echo "[COMFYCOLAB_STAGE:READY]"
    touch "${LOG_FILE}"
    exec tail -n 100 -F "${LOG_FILE}"
  fi
fi

PYTHONPATH="${ENGINE_DIR}" python3 -u -m comfycolab serve-headless \
  --drive-path "${DRIVE_PATH}" \
  --comfyui-dir "${COMFYUI_DIR}" \
  --port "${PORT}" \
  "$(to_bool_flag "${UPDATE_NODES}" "--update-nodes" "--no-update-nodes")" \
  "$(to_bool_flag "${INSTALL_VIDEO_NODES}" "--install-video-nodes" "--no-install-video-nodes")" \
  "$(to_bool_flag "${USE_BACKUP}" "--use-backup" "--no-backup")" \
  "$(to_bool_flag "${SYNC_OUTPUT_INPUT}" "--sync-output-input" "--no-sync-output-input")" \
  "$(to_bool_flag "${INSTALL_COMFYREEL}" "--install-comfyreel" "--no-install-comfyreel")" \
  "$(to_bool_flag "${ENABLE_TAILSCALE}" "--enable-tailscale" "--no-enable-tailscale")" \
  --tailscale-hostname "${TAILSCALE_HOSTNAME}" \
  --detach \
  --extra-args="${EXTRA_ARGS}"

touch "${LOG_FILE}"
exec tail -n 100 -F "${LOG_FILE}"
