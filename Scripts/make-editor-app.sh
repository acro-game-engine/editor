#!/bin/sh
# Packages the Editor as a macOS app: Build/Acro Editor.app (or the path given as $1).
#
#   Scripts/make-editor-app.sh                  # release build -> Build/Acro Editor.app
#   CONFIG=debug Scripts/make-editor-app.sh     # debug build
#   Scripts/make-editor-app.sh ~/Applications/"Acro Editor.app"
#   PORTABLE=1 Scripts/make-editor-app.sh       # for distribution (Scripts/package-release.sh)
#
# The app is for this machine: Info.plist sets ACRO_ENGINE to the engine's package the editor
# was built against (../engine, $ACRO_ENGINE or SwiftPM's checkout) and EDITOR_SAMPLE_PROJECT to
# ../samples/Projects/SampleGame when the samples repository is checked out beside this one, so
# Build Game, game modules and the Game Module template keep working from Finder, where the
# working directory is /; with Vulkan enabled it links Homebrew's libvulkan / libglfw. Game
# modules are built in the app's configuration.
# PORTABLE=1 leaves out the checkout paths (ACRO_ENGINE, EDITOR_SAMPLE_PROJECT). Build it with
# ENGINE_DISABLE_VULKAN=1 so it doesn't link Homebrew libraries.
# Either way the app carries the engine's compiled modules in Contents/Resources/EngineModules
# (Editor --export-engine-modules; GameModuleHost.swift in the engine): game code is compiled
# against them with the Swift toolchain alone, no engine checkout and no SwiftPM build of the
# engine (games the direct compile can't handle still need ACRO_ENGINE or the engine's release).
# Beside it, Contents/Resources/EngineSource holds the source those modules were compiled from
# and modules.json the exact compile settings: an editor on a Mac whose SDK or Swift compiler
# differs (the modules only load with the ones that built them) rebuilds them once into
# ~/Library/Caches/Acro/engine-modules (GameModuleRebuild.swift in the engine).
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
CONFIG=${CONFIG:-release}
APP=${1:-"$ROOT/Build/Acro Editor.app"}
NAME=Editor
# The engine's package the editor builds against (as Package.swift picks it): $ACRO_ENGINE,
# else ../engine beside this package, else SwiftPM's checkout of github.com/acro-game-engine/engine.
engine_dir() {
    if [ -n "${ACRO_ENGINE:-}" ]; then (cd "$ACRO_ENGINE" && pwd); return; fi
    if [ -f "$ROOT/../engine/Package.swift" ]; then (cd "$ROOT/../engine" && pwd); return; fi
    swift package --package-path "$ROOT" resolve >/dev/null
    echo "$ROOT/.build/checkouts/engine"
}
ENGINE=$(engine_dir)
VERSION=$(sed -n 's/.*"\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)".*/\1/p' "$ENGINE/Sources/EngineCore/Core/EngineVersion.swift" | head -n 1)
VERSION=${VERSION:-0.0.0}

cd "$ROOT"
swift build -c "$CONFIG" --product "$NAME"
BIN=$(swift build -c "$CONFIG" --show-bin-path)

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/$NAME" "$APP/Contents/MacOS/$NAME"
# SwiftPM resource bundles, named <package>_<target>: the engine's (shaders, fonts) and the
# editor's (instruments); Bundle.module finds them in Contents/Resources.
for bundle in "$BIN"/Acro_Engine*.bundle "$BIN"/AcroEditor_Editor*.bundle; do
    [ -e "$bundle" ] && cp -R "$bundle" "$APP/Contents/Resources/"
done
# The icon Finder, Spotlight and the Dock show while the editor isn't running (EditorAppIcon,
# the same one it sets on the Dock as it runs).
ICONSET=$(mktemp -d)/AppIcon.iconset
"$BIN/$NAME" --export-app-iconset "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$(dirname "$ICONSET")"
# The engine's compiled modules (Engine.swiftmodule, what it imports, the C modules' maps and
# headers), which game code is compiled against, and their source with the compile settings
# (EngineSource) to rebuild them for another SDK. Run right after the build: the settings come
# from that build's description (swift-build's task store in .build/out).
"$BIN/$NAME" --export-engine-modules "$APP/Contents/Resources/EngineModules" --from "$BIN" >/dev/null

if [ -n "${PORTABLE:-}" ]; then
    CHECKOUT_ENV=
else
    CHECKOUT_ENV="		<key>ACRO_ENGINE</key><string>$ENGINE</string>"
    if [ -f "$ROOT/../samples/Projects/SampleGame/Project.json" ]; then
        SAMPLE=$(cd "$ROOT/../samples/Projects/SampleGame" && pwd)
        CHECKOUT_ENV="$CHECKOUT_ENV
		<key>EDITOR_SAMPLE_PROJECT</key><string>$SAMPLE</string>"
    fi
fi

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>en</string>
	<key>CFBundleExecutable</key><string>$NAME</string>
	<key>CFBundleIdentifier</key><string>dev.acro.editor</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>Acro Editor</string>
	<key>CFBundleDisplayName</key><string>Acro Editor</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>$VERSION</string>
	<key>CFBundleVersion</key><string>$VERSION</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>NSHighResolutionCapable</key><true/>
	<key>NSPrincipalClass</key><string>NSApplication</string>
	<key>LSEnvironment</key>
	<dict>
$CHECKOUT_ENV
		<key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
	</dict>
</dict>
</plist>
EOF

codesign --force --sign - "$APP" >/dev/null 2>&1 || echo "warning: ad-hoc signing failed" >&2
# Make Launch Services pick up the new Info.plist (LSEnvironment is cached per app).
[ -n "${PORTABLE:-}" ] || /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP" 2>/dev/null || true

echo "$APP"
