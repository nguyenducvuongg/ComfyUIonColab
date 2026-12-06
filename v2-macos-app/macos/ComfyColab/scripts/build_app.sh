#!/usr/bin/env bash
set -euo pipefail

PACKAGE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${PACKAGE_DIR}"

APP_NAME="ComfyColab"
APP_BUNDLE="${PACKAGE_DIR}/build/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

INFO_PLIST="Sources/ComfyColabApp/Resources/Info.plist"
ENTITLEMENTS="Sources/ComfyColabApp/Resources/ComfyColab.entitlements"

if [[ ! -f "${INFO_PLIST}" ]]; then
  echo "Error: Info.plist not found at ${PACKAGE_DIR}/${INFO_PLIST}" >&2
  exit 1
fi

if [[ ! -f "${ENTITLEMENTS}" ]]; then
  echo "Error: Entitlements not found at ${PACKAGE_DIR}/${ENTITLEMENTS}" >&2
  exit 1
fi

echo "==> Building ${APP_NAME} (release)..."
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
BINARY_PATH="${BIN_DIR}/${APP_NAME}"

if [[ ! -x "${BINARY_PATH}" ]]; then
  echo "Error: Built executable not found at ${BINARY_PATH}" >&2
  exit 1
fi

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${BINARY_PATH}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"
cp "${INFO_PLIST}" "${CONTENTS_DIR}/Info.plist"
printf 'APPL????' > "${CONTENTS_DIR}/PkgInfo"

echo "==> Signing ${APP_BUNDLE} (ad-hoc, non-sandboxed)..."
codesign --force --sign - --entitlements "${ENTITLEMENTS}" "${APP_BUNDLE}"
codesign --verify --verbose=2 "${APP_BUNDLE}"

echo "==> Successfully built and signed:"
echo "    ${APP_BUNDLE}"
