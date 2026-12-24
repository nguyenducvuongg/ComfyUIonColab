#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${PACKAGE_DIR}"

APP_NAME="ComfyColab"
PLIST_PATH="${PACKAGE_DIR}/Sources/ComfyColabApp/Resources/Info.plist"
if [[ -x "/usr/libexec/PlistBuddy" && -f "${PLIST_PATH}" ]]; then
  VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "${PLIST_PATH}" 2>/dev/null || echo "3.0.1a")"
else
  VERSION="3.0.1a"
fi
APP_BUNDLE="${PACKAGE_DIR}/build/${APP_NAME}.app"
DMG_PATH="${PACKAGE_DIR}/build/${APP_NAME}-${VERSION}-macOS.dmg"

bash "${SCRIPT_DIR}/build_app.sh"

if [[ ! -d "${APP_BUNDLE}" ]]; then
  echo "Error: Built app bundle missing at ${APP_BUNDLE}" >&2
  exit 1
fi

STAGE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/comfycolab-dmg-stage.XXXXXX")"
MOUNT_DIR="$(mktemp -d "${TMPDIR:-/tmp}/comfycolab-dmg-mount.XXXXXX")"
MOUNTED=0

cleanup() {
  if [[ "${MOUNTED}" -eq 1 ]]; then
    hdiutil detach "${MOUNT_DIR}" -quiet || hdiutil detach "${MOUNT_DIR}" -force -quiet || true
  fi
  rm -rf "${STAGE_DIR}" "${MOUNT_DIR}"
}
trap cleanup EXIT

echo "==> Staging ${APP_NAME}.app + /Applications symlink..."
ditto "${APP_BUNDLE}" "${STAGE_DIR}/${APP_NAME}.app"
touch "${STAGE_DIR}/${APP_NAME}.app"
ln -s /Applications "${STAGE_DIR}/Applications"

rm -f "${DMG_PATH}"
echo "==> Creating compressed disk image ${DMG_PATH}..."
hdiutil create \
  -volname "${APP_NAME}" \
  -srcfolder "${STAGE_DIR}" \
  -ov \
  -format UDZO \
  "${DMG_PATH}"

echo "==> Verifying disk image integrity..."
hdiutil verify "${DMG_PATH}"

echo "==> Mounting read-only DMG to inspect contents and code signature..."
hdiutil attach "${DMG_PATH}" -nobrowse -readonly -mountpoint "${MOUNT_DIR}" -quiet
MOUNTED=1

if [[ ! -d "${MOUNT_DIR}/${APP_NAME}.app" ]]; then
  echo "Error: ${APP_NAME}.app missing in mounted DMG" >&2
  exit 1
fi
if [[ ! -L "${MOUNT_DIR}/Applications" ]]; then
  echo "Error: /Applications symlink missing in mounted DMG" >&2
  exit 1
fi
if [[ ! -d "${MOUNT_DIR}/${APP_NAME}.app/Contents/Frameworks/ComfyColabCore.framework" ]]; then
  echo "Error: ComfyColabCore.framework missing in mounted DMG app" >&2
  exit 1
fi
if [[ ! -f "${MOUNT_DIR}/${APP_NAME}.app/Contents/Resources/AppIcon.icns" ]]; then
  echo "Error: AppIcon.icns missing in mounted DMG app" >&2
  exit 1
fi

codesign --verify --deep --strict --verbose=2 "${MOUNT_DIR}/${APP_NAME}.app"

hdiutil detach "${MOUNT_DIR}" -quiet
MOUNTED=0

CHECKSUM_PATH="${PACKAGE_DIR}/build/SHA256SUMS.txt"
(cd "${PACKAGE_DIR}/build" && shasum -a 256 "$(basename "${DMG_PATH}")" > SHA256SUMS.txt)

echo "==> Successfully packaged and verified DMG:"
echo "    ${DMG_PATH}"
echo "    ${CHECKSUM_PATH}"
