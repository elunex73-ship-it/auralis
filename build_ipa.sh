#!/usr/bin/env bash
# Builds Auralis.ipa on macOS with Xcode 26 or later.
#
# Unsigned build (default, no Apple account needed):
#   ./build_ipa.sh
#   -> build/Auralis-unsigned.ipa
#
# Signed build (needs an Apple Developer team; see README):
#   SIGN_IDENTITY="Apple Development: Your Name (TEAMID)" DEVELOPMENT_TEAM=TEAMID ./build_ipa.sh
#   -> build/Auralis-signed.ipa
#
# Optional signed export settings:
#   EXPORT_METHOD=development|ad-hoc|app-store-connect|release-testing|debugging
#   EXPORT_OPTIONS_PLIST=/path/to/ExportOptions.plist
#   BUILD_DIR=/custom/output/directory
#
# Environment overrides:
#   PROJECT_DIR   path to the folder that contains Auralis.xcodeproj (default: script folder)
#   SCHEME        Xcode scheme (default: Auralis)
#   CONFIGURATION Xcode configuration (default: Release)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="${PROJECT_DIR:-$SCRIPT_DIR}"
SCHEME="${SCHEME:-Auralis}"
CONFIGURATION="${CONFIGURATION:-Release}"
BUILD_DIR="${BUILD_DIR:-$PROJECT_DIR/build}"

if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "error: building an .ipa requires macOS with Xcode 26 or later." >&2
    echo "       On Windows or Linux, push the repository and run the Auralis workflow in .github/workflows/auralis-ios.yml" >&2
    echo "       (or .github/workflows/ios.yml when this folder is the repository root)." >&2
    exit 1
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
    echo "error: xcodebuild was not found. Install Xcode 26+ and run 'sudo xcode-select -s /Applications/Xcode.app'." >&2
    exit 1
fi

XCODE_OUTPUT="$(xcodebuild -version)"
# awk reads every line, so xcodebuild never gets SIGPIPE (which makes it throw).
XCODE_VERSION="$(printf '%s\n' "$XCODE_OUTPUT" | awk 'NR == 1 {print $2}')"
XCODE_MAJOR="${XCODE_VERSION%%.*}"
if [[ -z "${XCODE_MAJOR:-}" ]] || (( XCODE_MAJOR < 26 )); then
    echo "warning: Xcode 26+ is recommended. Xcode ${XCODE_VERSION:-unknown} may not know the iOS 26 SDK or Liquid Glass APIs." >&2
fi

PROJECT_PATH="$PROJECT_DIR/Auralis.xcodeproj"
if [[ ! -d "$PROJECT_PATH" ]]; then
    echo "error: $PROJECT_PATH was not found." >&2
    exit 1
fi

mkdir -p "$BUILD_DIR"
WORK_DIR="$BUILD_DIR/work"
ARCHIVE_PATH="$BUILD_DIR/Auralis.xcarchive"
DERIVED_DATA="$BUILD_DIR/DerivedData"
rm -rf "$WORK_DIR" "$ARCHIVE_PATH" "$BUILD_DIR/export" "$BUILD_DIR/Payload"

echo "==> Archiving $SCHEME ($CONFIGURATION)"
if [[ -n "${DEVELOPMENT_TEAM:-}" || -n "${SIGN_IDENTITY:-}" ]]; then
    echo "==> Signed archive using automatic signing"
    EXTRA_SIGN_ARGS=()
    if [[ -n "${DEVELOPMENT_TEAM:-}" ]]; then
        EXTRA_SIGN_ARGS+=("DEVELOPMENT_TEAM=$DEVELOPMENT_TEAM")
    fi
    if [[ -n "${SIGN_IDENTITY:-}" ]]; then
        EXTRA_SIGN_ARGS+=("CODE_SIGN_IDENTITY=$SIGN_IDENTITY")
    fi

    xcodebuild archive \
        -project "$PROJECT_PATH" \
        -scheme "$SCHEME" \
        -configuration "$CONFIGURATION" \
        -destination 'generic/platform=iOS' \
        -archivePath "$ARCHIVE_PATH" \
        -derivedDataPath "$DERIVED_DATA" \
        -allowProvisioningUpdates \
        CODE_SIGN_STYLE=Automatic \
        "${EXTRA_SIGN_ARGS[@]}"

    EXPORT_DIR="$BUILD_DIR/export"
    mkdir -p "$EXPORT_DIR"
    if [[ -n "${EXPORT_OPTIONS_PLIST:-}" ]]; then
        OPTIONS_PLIST="$EXPORT_OPTIONS_PLIST"
    else
        EXPORT_METHOD="${EXPORT_METHOD:-development}"
        OPTIONS_PLIST="$WORK_DIR/ExportOptions.plist"
        mkdir -p "$WORK_DIR"
        cat > "$OPTIONS_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>${EXPORT_METHOD}</string>
    <key>destination</key>
    <string>export</string>
    <key>signingStyle</key>
    <string>automatic</string>
    <key>stripSwiftSymbols</key>
    <true/>
    <key>compileBitcode</key>
    <false/>
    <key>manageAppVersionAndBuildNumber</key>
    <false/>
</dict>
</plist>
PLIST
        if [[ -n "${DEVELOPMENT_TEAM:-}" ]]; then
            /usr/libexec/PlistBuddy -c "Add :teamID string ${DEVELOPMENT_TEAM}" "$OPTIONS_PLIST"
        fi
    fi

    echo "==> Exporting signed .ipa (${EXPORT_METHOD:-custom options})"
    xcodebuild -exportArchive \
        -archivePath "$ARCHIVE_PATH" \
        -exportOptionsPlist "$OPTIONS_PLIST" \
        -exportPath "$EXPORT_DIR" \
        -allowProvisioningUpdates

    IPA_PATH="$(find "$EXPORT_DIR" -maxdepth 1 -name '*.ipa' -print -quit)"
    if [[ -z "$IPA_PATH" ]]; then
        echo "error: exportArchive finished but no .ipa was found in $EXPORT_DIR" >&2
        exit 1
    fi
    FINAL_IPA="$BUILD_DIR/Auralis-signed.ipa"
    cp "$IPA_PATH" "$FINAL_IPA"
    echo "==> Signed IPA: $FINAL_IPA"
else
    echo "==> Unsigned archive (no signing identity required)"
    xcodebuild archive \
        -project "$PROJECT_PATH" \
        -scheme "$SCHEME" \
        -configuration "$CONFIGURATION" \
        -destination 'generic/platform=iOS' \
        -archivePath "$ARCHIVE_PATH" \
        -derivedDataPath "$DERIVED_DATA" \
        CODE_SIGN_IDENTITY="" \
        CODE_SIGNING_REQUIRED=NO \
        CODE_SIGNING_ALLOWED=NO \
        ONLY_ACTIVE_ARCH=NO

    APP_PATH="$ARCHIVE_PATH/Products/Applications/Auralis.app"
    if [[ ! -d "$APP_PATH" ]]; then
        echo "error: archived app was not found at $APP_PATH" >&2
        exit 1
    fi

    mkdir -p "$WORK_DIR/Payload"
    cp -R "$APP_PATH" "$WORK_DIR/Payload/Auralis.app"

    FINAL_IPA="$BUILD_DIR/Auralis-unsigned.ipa"
    rm -f "$FINAL_IPA"
    (cd "$WORK_DIR" && /usr/bin/zip -qry "$FINAL_IPA" Payload)
    echo "==> Unsigned IPA: $FINAL_IPA"
fi

echo
echo "Next steps:"
echo "  Unsigned IPA: sign it before installing on a device:"
echo "    - AltStore / SideStore: sign in the app with your Apple ID, then install the IPA."
echo "    - Sideloadly: drag the IPA into Sideloadly and sign with a free or paid Apple ID."
echo "  Signed IPA: install with Apple Configurator, Xcode Devices, or your MDM / TestFlight."
echo "  See README.md for signing, free-account limits, and CarPlay setup."
