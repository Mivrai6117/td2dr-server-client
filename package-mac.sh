#!/bin/bash
# Builds both versions of the server and packages them into ./dist
#   dist/DisasterServer.app              double-click, opens the UI
#   dist/DisasterServer-cli              headless server (no UI)
#   dist/Start Server (no UI).command    double-click launcher for the headless one
#
# Run from the repo root:  ./package-mac.sh
set -euo pipefail
cd "$(dirname "$0")"

ROOT="$(pwd)"
DIST="$ROOT/dist"
APP="$DIST/DisasterServer.app"

# Change this to your own reverse-domain id if you like
BUNDLE_ID="com.example.disasterserver"

echo "==> Building headless version (no UI)"
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build

echo "==> Building UI version"
cmake -S . -B build-ui -DCMAKE_BUILD_TYPE=Release -DBUILD_UI=ON
cmake --build build-ui

rm -rf "$DIST"
mkdir -p "$APP/Contents/MacOS"

# ---------- headless version + launcher ----------
cp build/disasterserver/DisasterServer "$DIST/DisasterServer-cli"
chmod +x "$DIST/DisasterServer-cli"

cat > "$DIST/Start Server (no UI).command" <<'EOF'
#!/bin/bash
# The server reads and writes Config.json, Bans.json etc. in its current folder,
# so always start from the folder this file lives in.
cd "$(dirname "$0")"
./DisasterServer-cli
EOF
chmod +x "$DIST/Start Server (no UI).command"

# ---------- UI version as a double-clickable .app ----------
cp build-ui/disasterserver/DisasterServer "$APP/Contents/MacOS/DisasterServer-bin"
chmod +x "$APP/Contents/MacOS/DisasterServer-bin"

# A double-clicked .app starts in "/", which is not writable, so the launcher
# switches to a data folder first. Config.json and friends live there.
cat > "$APP/Contents/MacOS/DisasterServer" <<'EOF'
#!/bin/bash
HERE="$(cd "$(dirname "$0")" && pwd)"
DATA="$HOME/Library/Application Support/DisasterServer"
mkdir -p "$DATA"
cd "$DATA"
exec "$HERE/DisasterServer-bin"
EOF
chmod +x "$APP/Contents/MacOS/DisasterServer"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key><string>DisasterServer</string>
	<key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
	<key>CFBundleExecutable</key><string>DisasterServer</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
EOF

# ---------- bundle the SDL2 libraries so it runs on Macs without Homebrew ----------
if command -v dylibbundler >/dev/null 2>&1; then
	echo "==> Bundling SDL2 libraries into the app"
	mkdir -p "$APP/Contents/Frameworks"
	dylibbundler -od -b \
		-x "$APP/Contents/MacOS/DisasterServer-bin" \
		-d "$APP/Contents/Frameworks" \
		-p "@executable_path/../Frameworks"
else
	echo "NOTE: dylibbundler not found (brew install dylibbundler)."
	echo "      The app will only run on Macs that have Homebrew's SDL2 installed."
fi

# Changing binaries invalidates their signature, so re-sign (ad-hoc, no developer account)
codesign --force --deep --sign - "$APP"

echo
echo "Done. Output is in: $DIST"
ls -1 "$DIST"
