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
#   ARCH           target arch; default: detected from the Qt libs (Qt 5.15.2 clang_64 = x86_64)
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

# ---------- 2. target architecture (must match Qt) ----------
# Qt 5.15.2 官方 clang_64 只有 x86_64；Apple Silicon 上必须按 x86_64 编译，
# 否则链接时报 "symbol(s) not found for architecture arm64"。
step "Determining target architecture"
QT_CORE="$QT_PATH/lib/QtCore.framework/Versions/5/QtCore"
[[ -f "$QT_CORE" ]] || QT_CORE="$QT_PATH/lib/libQt5Core.dylib"
QT_ARCHS=""
if [[ -f "$QT_CORE" ]] && command -v lipo >/dev/null 2>&1; then
    QT_ARCHS="$(lipo -archs "$QT_CORE" 2>/dev/null || true)"
fi
if [[ -n "${ARCH:-}" ]]; then
    TARGET_ARCH="$ARCH"
elif [[ -n "$QT_ARCHS" && "$QT_ARCHS" != *" "* ]]; then
    TARGET_ARCH="$QT_ARCHS"          # Qt 是单一架构：跟随它
else
    TARGET_ARCH="$(uname -m)"        # Qt 是通用二进制或探测失败：用本机架构
fi
echo "    Qt archs: ${QT_ARCHS:-unknown} -> target: $TARGET_ARCH"

# ---------- 3. configure + build ----------
step "Configuring (CMake)"
cmake -S . -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_PREFIX_PATH="$QT_PATH" \
      -DCMAKE_OSX_ARCHITECTURES="$TARGET_ARCH"

step "Building (Release)"
cmake --build "$BUILD_DIR" --config Release

APP="$repo/$BUILD_DIR/StudyPlayer.app"
if [[ ! -d "$APP" ]]; then
    echo "App bundle not found at $APP (is MACOSX_BUNDLE set?)" >&2
    exit 1
fi

# ---------- 4. deploy Qt frameworks ----------
# 必须传绝对路径：macdeployqt 内部用 otool 分析二进制，
# 相对路径在部分 macOS 版本上会导致 "Could not parse otool output"。
step "Deploying Qt frameworks (macdeployqt)"
if ! "$QT_PATH/bin/macdeployqt" "$APP" -always-overwrite -verbose=2; then
    echo "macdeployqt failed, retrying once (known otool/QProcess race in Qt 5.15)..." >&2
    "$QT_PATH/bin/macdeployqt" "$APP" -always-overwrite -verbose=2
fi

# 自检：框架必须真的拷进 bundle，否则宁可失败也不要产出假包
if [[ ! -d "$APP/Contents/Frameworks/QtCore.framework" ]]; then
    echo "ERROR: Qt frameworks were not embedded into the bundle." >&2
    echo "Contents/Frameworks:" >&2
    ls -la "$APP/Contents" >&2 || true
    ls -la "$APP/Contents/Frameworks" 2>/dev/null >&2 || true
    exit 1
fi
echo "    app size: $(du -sh "$APP" | cut -f1)"
echo "    frameworks: $(ls "$APP/Contents/Frameworks" | wc -l | tr -d ' ')"

# ---------- 5. sign ----------
step "Signing (identity: $SIGN_IDENTITY)"
codesign --force --deep --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --deep --strict --verbose=1 "$APP"

# ---------- 6. dmg ----------
step "Building dmg"
mkdir -p "$repo/$DIST_DIR"
DMG="$repo/$DIST_DIR/StudyPlayer-$VERSION.dmg"
rm -f "$DMG"

STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"     # drag-to-install layout
hdiutil create -volname "StudyPlayer" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
rm -rf "$STAGE"

# 自检：dmg 太小说明内容没打进去
DMG_BYTES=$(stat -f%z "$DMG")
if [[ "$DMG_BYTES" -lt 1048576 ]]; then
    echo "ERROR: dmg is only $DMG_BYTES bytes - packaging clearly failed." >&2
    exit 1
fi

printf '\nDone.\n  app : %s (%s)\n  dmg : %s (%s)\n' \
    "$APP" "$(du -sh "$APP" | cut -f1)" "$DMG" "$(du -sh "$DMG" | cut -f1)"
