#!/bin/sh
# Builds the editor and packages it for distribution (macOS and Linux; Windows is
# Scripts/package-release.ps1). The version is the engine's (Sources/EngineCore/Core/EngineVersion.swift
# in the engine's package).
#
#   Scripts/package-release.sh [out-dir]       # default: Build/release
#
# Writes <out-dir>/Acro-<version>-<platform>-<arch>.zip (macOS) or .tar.gz (Linux) with README,
# LICENSE and CHANGELOG plus:
#   macOS: Editor.app (see below), Metal only (no Homebrew Vulkan/GLFW to link).
#   Linux: the Editor executable, the engine's and the editor's resource folders and the Swift runtime libraries
#          (found through $ORIGIN); Vulkan, GLFW, zlib and ALSA come from the system.
# Both get acro-install.json (in Editor.app/Contents/Resources on macOS, next to Editor on Linux):
# which archive this is, so the editor can update itself from the next release (docs/Updating.md),
# and EngineModules (in Editor.app/Contents/Resources on macOS, next to Editor on Linux): the
# engine's compiled modules, which game code is compiled against without an engine checkout
# (Editor --export-engine-modules; GameModuleHost.swift in the engine), and EngineSource beside
# it: the source of those modules, which an editor whose SDK or Swift compiler differs from the
# build machine's rebuilds them from (GameModuleRebuild.swift in the engine).
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
OUT=${1:-"$ROOT/Build/release"}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
# The engine's package the editor builds against (as Package.swift picks it): $ACRO_ENGINE,
# else ../engine beside this package, else SwiftPM's checkout of github.com/acro-game-engine/engine.
engine_dir() {
    if [ -n "${ACRO_ENGINE:-}" ]; then (cd "$ACRO_ENGINE" && pwd); return; fi
    if [ -f "$ROOT/../engine/Package.swift" ]; then (cd "$ROOT/../engine" && pwd); return; fi
    swift package --package-path "$ROOT" resolve >/dev/null
    echo "$ROOT/.build/checkouts/engine"
}
ENGINE=$(engine_dir)
VERSION=$(sh "$ENGINE/Scripts/version.sh")

case $(uname -s) in
    Darwin) PLATFORM=macos; export ENGINE_DISABLE_VULKAN=1 ;;
    Linux) PLATFORM=linux ;;
    *) echo "package-release.sh: unsupported platform $(uname -s) (Windows: package-release.ps1)" >&2; exit 1 ;;
esac
ARCH=$(uname -m)
[ "$ARCH" = aarch64 ] && ARCH=arm64
NAME="Acro-$VERSION-$PLATFORM-$ARCH"
STAGE="$OUT/$NAME"

rm -rf "$STAGE"
mkdir -p "$STAGE"
cp README.md LICENSE CHANGELOG.md "$STAGE/"
install_marker() {  # file format
    printf '{"package": "%s-%s", "format": "%s", "version": "%s"}\n' "$PLATFORM" "$ARCH" "$2" "$VERSION" > "$1"
}

if [ "$PLATFORM" = macos ]; then
    # Builds the Editor and copies its resource bundles into the app.
    # Editor.app, not Acro Editor.app: updaters before 1.34 look for the bundle under the installed
    # one's name (Editor.app) and fail without it. The app renames itself Acro Editor.app when it
    # quits (EditorBundleName); ship Acro Editor.app once no one updates from 1.33 or older.
    PORTABLE=1 Scripts/make-editor-app.sh "$STAGE/Editor.app" >/dev/null
    install_marker "$STAGE/Editor.app/Contents/Resources/acro-install.json" zip
    codesign --force --sign - "$STAGE/Editor.app" >/dev/null 2>&1 || echo "warning: ad-hoc signing failed" >&2
    rm -f "$OUT/$NAME.zip"
    (cd "$OUT" && ditto -c -k --norsrc --noextattr --noacl --keepParent "$NAME" "$NAME.zip")
    echo "$OUT/$NAME.zip"
    exit 0
fi

swift build -c release --product Editor
BIN=$(swift build -c release --show-bin-path)
cp "$BIN/Editor" "$STAGE/"
install_marker "$STAGE/acro-install.json" tar.gz
"$BIN/Editor" --export-engine-modules "$STAGE/EngineModules" --from "$BIN" >/dev/null  # and $STAGE/EngineSource
# SwiftPM resource folders, named <package>_<target>: the engine's (Acro_EngineCore: shaders,
# fonts) and the editor's (AcroEditor_EditorBuildersAudio: instruments); the demo's isn't needed.
for bundle in "$BIN"/Acro_*.resources "$BIN"/AcroEditor_*.resources; do
    case $bundle in */Acro_Demo.resources) continue ;; esac
    [ -e "$bundle" ] && cp -R "$bundle" "$STAGE/"
done

# Swift runtime (libswiftCore, Foundation, dispatch, ICU, ...) from the toolchain.
ldd "$STAGE/Editor" | awk '/=> \// { print $3 }' | while read -r lib; do
    case $lib in
        */swift/linux/*) cp -L "$lib" "$STAGE/" ;;
    esac
done
if ldd "$STAGE/Editor" | grep -q "not found"; then
    echo "package-release.sh: Editor has unresolved libraries:" >&2
    ldd "$STAGE/Editor" | grep "not found" >&2
    exit 1
fi
tar -C "$OUT" -czf "$OUT/$NAME.tar.gz" "$NAME"
echo "$OUT/$NAME.tar.gz"
