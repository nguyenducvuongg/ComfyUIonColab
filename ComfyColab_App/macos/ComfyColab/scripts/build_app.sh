#!/usr/bin/env bash
set -euo pipefail

PACKAGE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${PACKAGE_DIR}"

APP_NAME="ComfyColab"
APP_BUNDLE="${PACKAGE_DIR}/build/${APP_NAME}.app"
INFO_PLIST="Sources/ComfyColabApp/Resources/Info.plist"
ENTITLEMENTS="Sources/ComfyColabApp/Resources/ComfyColab.entitlements"
XCODEPROJ="${PACKAGE_DIR}/${APP_NAME}.xcodeproj"
PROJECT_YML="${PACKAGE_DIR}/project.yml"
DERIVED_DATA="${PACKAGE_DIR}/.build-xcode"

if [[ ! -f "${INFO_PLIST}" ]]; then
  echo "Error: Info.plist not found at ${PACKAGE_DIR}/${INFO_PLIST}" >&2
  exit 1
fi

if [[ ! -f "${ENTITLEMENTS}" ]]; then
  echo "Error: Entitlements not found at ${PACKAGE_DIR}/${ENTITLEMENTS}" >&2
  exit 1
fi

XCODEGEN_BIN=""
if command -v xcodegen >/dev/null 2>&1; then
  XCODEGEN_BIN="$(command -v xcodegen)"
elif [[ -x "/opt/homebrew/bin/xcodegen" ]]; then
  XCODEGEN_BIN="/opt/homebrew/bin/xcodegen"
fi

mkdir -p "${PACKAGE_DIR}/build"

if command -v xcodebuild >/dev/null 2>&1 && [[ -f "${PROJECT_YML}" ]]; then
  if [[ -n "${XCODEGEN_BIN}" ]]; then
    if [[ ! -d "${XCODEPROJ}" || "${PROJECT_YML}" -nt "${XCODEPROJ}/project.pbxproj" ]]; then
      echo "==> Generating ${APP_NAME}.xcodeproj via ${XCODEGEN_BIN}..."
      "${XCODEGEN_BIN}" generate --spec "${PROJECT_YML}"
    fi
  fi
fi

if command -v xcodebuild >/dev/null 2>&1 && [[ -d "${XCODEPROJ}" ]]; then
  BUILT_APP="${DERIVED_DATA}/Build/Products/Release/${APP_NAME}.app"
  rm -rf "${BUILT_APP}"
  echo "==> Building ${APP_NAME} (Release) via xcodebuild..."
  xcodebuild \
    -project "${XCODEPROJ}" \
    -scheme "${APP_NAME}" \
    -configuration Release \
    -derivedDataPath "${DERIVED_DATA}" \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGNING_ALLOWED=YES \
    build
  if [[ ! -d "${BUILT_APP}" ]]; then
    echo "Error: Built Xcode product not found at ${BUILT_APP}" >&2
    exit 1
  fi

  echo "==> Copying ${BUILT_APP} to ${APP_BUNDLE}..."
  rm -rf "${APP_BUNDLE}"
  ditto "${BUILT_APP}" "${APP_BUNDLE}"

  FRAMEWORK_DIR="${APP_BUNDLE}/Contents/Frameworks/ComfyColabCore.framework"
  if [[ ! -d "${FRAMEWORK_DIR}" ]]; then
    echo "Error: Embedded framework missing at ${FRAMEWORK_DIR}" >&2
    exit 1
  fi

  if [[ ! -f "${APP_BUNDLE}/Contents/Resources/AppIcon.icns" && ! -f "${APP_BUNDLE}/Contents/Resources/Assets.car" ]]; then
    echo "Error: Compiled AppIcon resource missing from ${APP_BUNDLE}/Contents/Resources" >&2
    exit 1
  fi

  echo "==> Signing embedded framework and ${APP_BUNDLE} (ad-hoc, non-sandboxed)..."
  codesign --force --sign - "${FRAMEWORK_DIR}"
  codesign --force --sign - --entitlements "${ENTITLEMENTS}" "${APP_BUNDLE}"
  codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"
  touch "${APP_BUNDLE}"
else
  CONTENTS_DIR="${APP_BUNDLE}/Contents"
  MACOS_DIR="${CONTENTS_DIR}/MacOS"
  RESOURCES_DIR="${CONTENTS_DIR}/Resources"

  echo "==> Building ${APP_NAME} (release fallback via SwiftPM)..."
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
  codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"
fi

echo "==> Successfully built and signed:"
echo "    ${APP_BUNDLE}"
