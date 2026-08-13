#!/bin/zsh

set -euo pipefail

SCRIPT_DIR=${0:A:h}
REPO_ROOT=${SCRIPT_DIR:h}
DERIVED_DATA_PATH="${REPO_ROOT}/build/VisualLabDerivedData"
SOURCE_APP="${DERIVED_DATA_PATH}/Build/Products/Debug/Rectangle.app"
OUTPUT_APP="${REPO_ROOT}/build/Rectangle Visual Lab.app"
MAIN_BUNDLE_ID="com.scott.RectangleVisualLab"
LAUNCHER_BUNDLE_ID="${MAIN_BUNDLE_ID}Launcher"

case "${OUTPUT_APP}" in
    "${REPO_ROOT}/build/"*) ;;
    *)
        echo "Refusing to write outside the repository build directory." >&2
        exit 1
        ;;
esac

xcodebuild \
    -project "${REPO_ROOT}/Rectangle.xcodeproj" \
    -scheme Rectangle \
    -configuration Debug \
    -derivedDataPath "${DERIVED_DATA_PATH}" \
    CODE_SIGNING_ALLOWED=NO \
    build

if [[ ! -d "${SOURCE_APP}" || -L "${SOURCE_APP}" ]]; then
    echo "Expected a regular app bundle at ${SOURCE_APP}." >&2
    exit 1
fi

if [[ -L "${OUTPUT_APP}" ]]; then
    echo "Refusing to replace a symbolic link at ${OUTPUT_APP}." >&2
    exit 1
fi
if [[ -e "${OUTPUT_APP}" ]]; then
    rm -rf -- "${OUTPUT_APP}"
fi

/usr/bin/ditto "${SOURCE_APP}" "${OUTPUT_APP}"

MAIN_INFO="${OUTPUT_APP}/Contents/Info.plist"
LAUNCHER_INFO="${OUTPUT_APP}/Contents/Library/LoginItems/RectangleLauncher.app/Contents/Info.plist"

/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier ${MAIN_BUNDLE_ID}" "${MAIN_INFO}"
/usr/libexec/PlistBuddy -c "Set :CFBundleName Rectangle Visual Lab" "${MAIN_INFO}"
/usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string Rectangle Visual Lab" "${MAIN_INFO}"
/usr/libexec/PlistBuddy -c "Set :CFBundleURLTypes:0:CFBundleURLSchemes:0 rectangle-visual-lab" "${MAIN_INFO}"
/usr/libexec/PlistBuddy -c "Delete :SUFeedURL" "${MAIN_INFO}" 2>/dev/null || :
/usr/libexec/PlistBuddy -c "Delete :SUPublicEDKey" "${MAIN_INFO}" 2>/dev/null || :
/usr/libexec/PlistBuddy -c "Delete :SUScheduledCheckInterval" "${MAIN_INFO}" 2>/dev/null || :

/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier ${LAUNCHER_BUNDLE_ID}" "${LAUNCHER_INFO}"
/usr/libexec/PlistBuddy -c "Set :CFBundleName Rectangle Visual Lab Launcher" "${LAUNCHER_INFO}"

/usr/bin/codesign --force --deep --sign - "${OUTPUT_APP}"

echo "Built isolated prototype: ${OUTPUT_APP}"
echo "Bundle ID: ${MAIN_BUNDLE_ID}"

