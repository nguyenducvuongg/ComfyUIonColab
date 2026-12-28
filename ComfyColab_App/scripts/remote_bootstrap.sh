#!/usr/bin/env bash
set -euo pipefail

REPO_URL="${COMFYCOLAB_REPO_URL:-https://github.com/nguyenducvuongg/ComfyUIonColab.git}"
REPO_DIR="${COMFYCOLAB_REPO_DIR:-/content/ComfyUIonColab}"
PID_FILE="${COMFYCOLAB_PID_FILE:-/tmp/comfycolab_server.pid}"
TRAINING_PID_FILE="${COMFYCOLAB_TRAINING_PID_FILE:-/tmp/comfycolab_trainer.pid}"
LOG_FILE="${COMFYCOLAB_LOG_FILE:-/tmp/comfyui.log}"
TRAINING_LOG_FILE="${COMFYCOLAB_TRAINING_LOG_FILE:-/tmp/comfycolab_training.log}"
SESSION_META_FILE="${COMFYCOLAB_SESSION_META_FILE:-/tmp/comfycolab_session.json}"
TAILSCALE_PID_FILE="${COMFYCOLAB_TAILSCALE_PID_FILE:-/tmp/comfycolab_tailscaled.pid}"
TAILSCALE_URL_FILE="${COMFYCOLAB_TAILSCALE_URL_FILE:-/tmp/comfycolab_tailscale_url.txt}"

DRIVE_PATH="/content/drive/MyDrive/ComfyUI_Data"
COMFYUI_DIR="/content/ComfyUI"
PORT="8188"
TELEMETRY_PORT="8199"
SESSION_MODE="comfyui"
TRAINING_ENGINE="ai_toolkit"
TRAINING_MODEL_FAMILY="flux"
TRAINING_OBJECTIVE="character_consistency"
TRAINING_DATASET="training/datasets"
TRAINING_TRIGGER=""
TRAINING_AUTOSTOP="1"
TRAINING_GRACE="5"
PERSIST_HF_CACHE="1"
UPDATE_NODES="1"
INSTALL_VIDEO_NODES="1"
USE_BACKUP="1"
SYNC_OUTPUT_INPUT="1"
INSTALL_COMFYREEL="0"
ENABLE_TAILSCALE="0"
TAILSCALE_HOSTNAME="colab-comfy"
ENABLE_SAGEATTENTION="1"
EXTRA_ARGS="--preview-method auto --enable-cors-header"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --drive-path) DRIVE_PATH="$2"; shift 2 ;;
    --drive-path=*) DRIVE_PATH="${1#*=}"; shift ;;
    --comfyui-dir) COMFYUI_DIR="$2"; shift 2 ;;
    --comfyui-dir=*) COMFYUI_DIR="${1#*=}"; shift ;;
    --port) PORT="$2"; shift 2 ;;
    --port=*) PORT="${1#*=}"; shift ;;
    --telemetry-port) TELEMETRY_PORT="$2"; shift 2 ;;
    --telemetry-port=*) TELEMETRY_PORT="${1#*=}"; shift ;;
    --session-mode) SESSION_MODE="$2"; shift 2 ;;
    --session-mode=*) SESSION_MODE="${1#*=}"; shift ;;
    --training-engine) TRAINING_ENGINE="$2"; shift 2 ;;
    --training-engine=*) TRAINING_ENGINE="${1#*=}"; shift ;;
    --training-model-family) TRAINING_MODEL_FAMILY="$2"; shift 2 ;;
    --training-model-family=*) TRAINING_MODEL_FAMILY="${1#*=}"; shift ;;
    --training-objective) TRAINING_OBJECTIVE="$2"; shift 2 ;;
    --training-objective=*) TRAINING_OBJECTIVE="${1#*=}"; shift ;;
    --training-dataset) TRAINING_DATASET="$2"; shift 2 ;;
    --training-dataset=*) TRAINING_DATASET="${1#*=}"; shift ;;
    --training-trigger) TRAINING_TRIGGER="$2"; shift 2 ;;
    --training-trigger=*) TRAINING_TRIGGER="${1#*=}"; shift ;;
    --training-autostop)
      if [ "$#" -ge 2 ] && [[ "$2" != --* ]]; then TRAINING_AUTOSTOP="$2"; shift 2; else TRAINING_AUTOSTOP="1"; shift; fi ;;
    --training-autostop=*) TRAINING_AUTOSTOP="${1#*=}"; shift ;;
    --no-training-autostop) TRAINING_AUTOSTOP="0"; shift ;;
    --training-grace) TRAINING_GRACE="$2"; shift 2 ;;
    --training-grace=*) TRAINING_GRACE="${1#*=}"; shift ;;
    --persist-hf-cache)
      if [ "$#" -ge 2 ] && [[ "$2" != --* ]]; then PERSIST_HF_CACHE="$2"; shift 2; else PERSIST_HF_CACHE="1"; shift; fi ;;
    --persist-hf-cache=*) PERSIST_HF_CACHE="${1#*=}"; shift ;;
    --no-persist-hf-cache) PERSIST_HF_CACHE="0"; shift ;;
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
    --enable-sageattention)
      if [ "$#" -ge 2 ] && [[ "$2" != --* ]]; then ENABLE_SAGEATTENTION="$2"; shift 2; else ENABLE_SAGEATTENTION="1"; shift; fi ;;
    --enable-sageattention=*) ENABLE_SAGEATTENTION="${1#*=}"; shift ;;
    --no-enable-sageattention) ENABLE_SAGEATTENTION="0"; shift ;;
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

detect_active_session_mode() {
  if [ -f "${SESSION_META_FILE}" ]; then
    python3 - "${SESSION_META_FILE}" <<'PY' 2>/dev/null || printf '%s' "${SESSION_MODE}"
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    data = json.load(f)
print(data.get("mode") or "comfyui")
PY
  else
    printf '%s' "${SESSION_MODE}"
  fi
}

detect_active_session_engine() {
  if [ -f "${SESSION_META_FILE}" ]; then
    python3 - "${SESSION_META_FILE}" <<'PY' 2>/dev/null || printf ''
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    data = json.load(f)
print(data.get("engine") or "")
PY
  else
    printf ''
  fi
}

emit_training_session_meta_marker() {
  local marker=""
  if [ -f "${SESSION_META_FILE}" ]; then
    marker="$(python3 - "${SESSION_META_FILE}" "${ACTIVE_ENGINE:-${TRAINING_ENGINE}}" "${TRAINING_MODEL_FAMILY}" "${TRAINING_OBJECTIVE}" "${TRAINING_DATASET}" "${TRAINING_TRIGGER}" "${TRAINING_AUTOSTOP}" "${TRAINING_GRACE}" "${PERSIST_HF_CACHE}" <<'PY' 2>/dev/null
import json, sys
from urllib.parse import quote

meta_file, f_engine, f_family, f_obj, f_dataset, f_trigger, f_autostop, f_grace, f_persist = sys.argv[1:10]
try:
    with open(meta_file, "r", encoding="utf-8") as f:
        data = json.load(f)
except Exception:
    data = {}

mode = str(data.get("mode") or "lora_training")
engine = str(data.get("engine") or f_engine or "ai_toolkit")
tc = data.get("training_config") if isinstance(data.get("training_config"), dict) else {}

def to_bool_str(value, default):
    if value is None:
        return default
    if isinstance(value, bool):
        return "1" if value else "0"
    return "1" if str(value).strip().lower() in ("1", "true", "yes", "on") else "0"

parts = [f"mode={mode}", f"engine={engine}"]
family = tc.get("model_family") or f_family
objective = tc.get("objective") or f_obj
dataset = tc.get("dataset_rel_path") if "dataset_rel_path" in tc else f_dataset
trigger = tc.get("trigger_word") if "trigger_word" in tc else f_trigger
if family:
    parts.append(f"model_family={family}")
if objective:
    parts.append(f"objective={objective}")
if dataset is not None:
    parts.append("dataset=" + quote(str(dataset), safe=""))
if trigger is not None:
    parts.append("trigger=" + quote(str(trigger), safe=""))
grace = tc.get("post_complete_grace_minutes")
if grace is None or grace == "":
    grace = f_grace or "5"
parts.append("autostop=" + to_bool_str(tc.get("auto_stop_on_complete"), to_bool_str(f_autostop, "1")))
parts.append(f"grace={grace}")
parts.append("persist_hf=" + to_bool_str(tc.get("persist_hf_cache"), to_bool_str(f_persist, "1")))
print("[COMFYCOLAB_SESSION_META:" + ";".join(parts) + "]")
PY
    )" || marker=""
  fi
  if [ -z "${marker}" ]; then
    marker="[COMFYCOLAB_SESSION_META:mode=lora_training;engine=${ACTIVE_ENGINE:-${TRAINING_ENGINE}}]"
  fi
  printf '%s\n' "${marker}"
}

detect_session_meta_state() {
  if [ -f "${SESSION_META_FILE}" ]; then
    python3 - "${SESSION_META_FILE}" <<'PY' 2>/dev/null || printf ''
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    data = json.load(f)
print(data.get("state") or "")
PY
  else
    printf ''
  fi
}

emit_training_prepared_marker() {
  local marker=""
  marker="$(PYTHONPATH="${ENGINE_DIR}" python3 -u -m comfycolab prepare-training \
    --drive-path "${DRIVE_PATH}" \
    --engine "${ACTIVE_ENGINE:-${TRAINING_ENGINE}}" \
    --model-family "${TRAINING_MODEL_FAMILY}" \
    --objective "${TRAINING_OBJECTIVE}" \
    --dataset-rel-path "${TRAINING_DATASET}" \
    --trigger-word "${TRAINING_TRIGGER}" \
    --port "${PORT}" \
    --telemetry-port "${TELEMETRY_PORT}" \
    --print-marker 2>/dev/null | grep -o '\[COMFYCOLAB_TRAINING_PREPARED:[^]]*\]' | tail -n 1)" || marker=""
  if [ -z "${marker}" ]; then
    emit_training_session_meta_marker
    return 0
  fi
  printf '%s\n' "${marker}"
}

server_healthy() {
  local active_mode="${1:-comfyui}"
  if command -v curl >/dev/null 2>&1; then
    if [ "${active_mode}" = "lora_training" ]; then
      curl -s -o /dev/null -w "%{http_code}" "http://127.0.0.1:${PORT}/" | grep -Eq '^[23][0-9]{2}$'
      return $?
    else
      curl -sf "http://127.0.0.1:${PORT}/system_stats" >/dev/null 2>&1
      return $?
    fi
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

SESSION_STATE="$(detect_session_meta_state)"
ACTIVE_MODE="$(detect_active_session_mode)"
ACTIVE_ENGINE="$(detect_active_session_engine)"
REATTACH_OK=0
SERVER_PID=""
if [ -f "${PID_FILE}" ]; then
  SERVER_PID="$(tr -d '[:space:]' < "${PID_FILE}" || true)"
  if [ -n "${SERVER_PID}" ] && kill -0 "${SERVER_PID}" 2>/dev/null && server_healthy "${ACTIVE_MODE}"; then
    REATTACH_OK=1
  fi
fi
if [ "${ACTIVE_MODE}" = "lora_training" ] && [ -f "${TRAINING_PID_FILE}" ]; then
  TRAINER_PID="$(tr -d '[:space:]' < "${TRAINING_PID_FILE}" || true)"
  if [ -n "${TRAINER_PID}" ] && kill -0 "${TRAINER_PID}" 2>/dev/null; then
    REATTACH_OK=1
  fi
fi
if [ "${SESSION_STATE}" = "prepared" ] && [ "${ACTIVE_MODE}" = "lora_training" ]; then
  REATTACH_OK=1
fi
if [ "${REATTACH_OK}" = "1" ]; then
    if [ "${ACTIVE_MODE}" = "lora_training" ]; then
      if [ "${SESSION_STATE}" = "prepared" ]; then
        emit_training_prepared_marker
      else
        emit_training_session_meta_marker
      fi
      PYTHONPATH="${ENGINE_DIR}" python3 -u - "${DRIVE_PATH}" "${PORT}" "${TELEMETRY_PORT}" "${ACTIVE_ENGINE:-${TRAINING_ENGINE}}" <<'PY' || true
import sys
from comfycolab.telemetry_agent import start_telemetry_agent_detached
start_telemetry_agent_detached(
    port=int(sys.argv[3]),
    mode="lora_training",
    engine=sys.argv[4],
    web_port=int(sys.argv[2]),
    data_dir=sys.argv[1],
)
PY
      ACTIVE_LOG_FILE="${TRAINING_LOG_FILE}"
    else
      echo "[COMFYCOLAB_SESSION_META:mode=comfyui]"
      ACTIVE_LOG_FILE="${LOG_FILE}"
    fi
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
    touch "${ACTIVE_LOG_FILE}"
    exec tail -n 100 -F "${ACTIVE_LOG_FILE}"
fi

if [ "${SESSION_MODE}" = "lora_training" ]; then
  PYTHONPATH="${ENGINE_DIR}" python3 -u -m comfycolab serve-training \
    --engine "${TRAINING_ENGINE}" \
    --model-family "${TRAINING_MODEL_FAMILY}" \
    --objective "${TRAINING_OBJECTIVE}" \
    --dataset-rel-path "${TRAINING_DATASET}" \
    --trigger-word "${TRAINING_TRIGGER}" \
    --drive-path "${DRIVE_PATH}" \
    --port "${PORT}" \
    --telemetry-port "${TELEMETRY_PORT}" \
    "$(to_bool_flag "${PERSIST_HF_CACHE}" "--persist-hf-cache" "--no-persist-hf-cache")" \
    "$(to_bool_flag "${ENABLE_TAILSCALE}" "--enable-tailscale" "--no-enable-tailscale")" \
    --tailscale-hostname "${TAILSCALE_HOSTNAME}" \
    "$(to_bool_flag "${TRAINING_AUTOSTOP}" "--auto-stop-on-complete" "--no-auto-stop-on-complete")" \
    --post-complete-grace-minutes "${TRAINING_GRACE}" \
    --prepare-only \
    --detach
  touch "${TRAINING_LOG_FILE}"
  exec tail -n 100 -F "${TRAINING_LOG_FILE}"
else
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
    "$(to_bool_flag "${ENABLE_SAGEATTENTION}" "--enable-sageattention" "--no-enable-sageattention")" \
    --tailscale-hostname "${TAILSCALE_HOSTNAME}" \
    --detach \
    --extra-args="${EXTRA_ARGS}"
  touch "${LOG_FILE}"
  exec tail -n 100 -F "${LOG_FILE}"
fi
