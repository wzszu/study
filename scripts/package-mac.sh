#!/usr/bin/env bash
# Local macOS packaging for StudyPlayer (mirror of scripts/package-win.ps1).
#
#   cmake build -> macdeployqt -> codesign -> dmg
#
# Usage:
#   ./scripts/package-mac.sh
#   QT_PATH=~/Qt/5.15.2/clang_64 VERSION=0.2.0 ./scripts/package-mac.sh
#   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./scripts/package-mac.sh
#
# Variables:
#   QT_PATH        Qt installation dir (default: $QTDIR, ~/Qt/5.15.2/clang_64, qmake in PATH)
#   VERSION        version used in the dmg name (default 0.1.0)
#   BUILD_DIR      build directory (default build-mac)
#   DIST_DIR       output directory (default dist-mac)
#   SIGN_IDENTITY  codesign identity; default "-" (ad-hoc, runs locally only)
#
# Requires: Xcode command line tools, CMake >= 3.16, Qt 5.15.x for macOS.

set -euo pipefail

VERSION="${VERSION:-0.1.0}"
BUILD_DIR="${BUILD_DIR:-build-mac}"
DIST_DIR="${DIST_DIR:-dist-mac}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo"

step() { printf '\n==> %s\n' "$1"; }

# ---------- 1. locate Qt ----------
step "Looking for Qt"
if [[ -z "${QT_PATH:-}" ]]; then
    for candidate in "${QTDIR:-}" "$HOME/Qt/5.15.2/clang_64" "/opt/Qt/5.15.2/clang_64" "/usr/local/opt/qt@5"; do
        if [[ -n "$candidate" && -x "$candidate/bin/qmake" ]]; then
            QT_PATH="$candidate"
            break
        fi
    done
fi
if [[ -z "${QT_PATH:-}" ]] && command -v qmake >/dev/null 2>&1; then
    QT_PATH="$(cd "$(dirname "$(command -v qmake)")/.." && pwd)"
fi
if [[ -z "${QT_PATH:-}" || ! -x "$QT_PATH/bin/qmake" ]]; then
    echo "Qt not found. Install Qt 5.15.x for macOS, or set QT_PATH=/path/to/clang_64" >&2
    exit 1
fi
echo "    Qt: $QT_PATH ($("$QT_PATH/bin/qmake" -query QT_VERSION))"

# ---------- 2. configure + build ----------
step "Configuring (CMake)"
cmake -S . -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH="$QT_PATH"

step "Building (Release)"
cmake --build "$BUILD_DIR" --config Release

APP="$BUILD_DIR/StudyPlayer.app"
if [[ ! -d "$APP" ]]; then
    echo "App bundle not found at $APP (is MACOSX_BUNDLE set?)" >&2
    exit 1
fi

# ---------- 3. deploy Qt frameworks ----------
step "Deploying Qt frameworks (macdeployqt)"
"$QT_PATH/bin/macdeployqt" "$APP" -always-overwrite

# ---------- 4. sign ----------
step "Signing (identity: $SIGN_IDENTITY)"
codesign --force --deep --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --deep --strict --verbose=1 "$APP"

# ---------- 5. dmg ----------
step "Building dmg"
mkdir -p "$DIST_DIR"
DMG="$DIST_DIR/StudyPlayer-$VERSION.dmg"
rm -f "$DMG"

STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"     # drag-to-install layout
hdiutil create -volname "StudyPlayer" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
rm -rf "$STAGE"

printf '\nDone.\n  app : %s\n  dmg : %s\n' "$APP" "$DMG"
