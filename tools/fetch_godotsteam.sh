#!/usr/bin/env sh
# Downloads the GodotSteam GDExtension binaries into addons/godotsteam (Linux, CI).
# Same version and checksum as tools/fetch_godotsteam.cmd. Keep them equal.
set -eu
cd "$(dirname "$0")/.."
GS_VERSION="4.24"
GS_SHA256="d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7"
GS_URL="https://codeberg.org/godotsteam/godotsteam/releases/download/v${GS_VERSION}-gde/godotsteam-${GS_VERSION}-gdextension-plugin-4.4.zip"
GS_DIR="addons/godotsteam"

if [ "${1:-}" != "--force" ] && [ -f "$GS_DIR/win64/steam_api64.dll" ] && [ -f "$GS_DIR/linux64/libsteam_api.so" ]; then
	echo "GodotSteam $GS_VERSION binaries already present. Use --force to download again."
	exit 0
fi

GS_TMP="$(mktemp -d)"
trap 'rm -rf "$GS_TMP"' EXIT
echo "Downloading GodotSteam $GS_VERSION ..."
# A download that breaks off goes on where it was, the checksum below has the last word.
curl -fsSL --http1.1 --retry 8 --retry-all-errors --retry-delay 5 -C - -o "$GS_TMP/godotsteam.zip" "$GS_URL"
echo "$GS_SHA256  $GS_TMP/godotsteam.zip" | sha256sum -c -
unzip -q "$GS_TMP/godotsteam.zip" "addons/godotsteam/win64/*" "addons/godotsteam/linux64/*" -d "$GS_TMP"
mkdir -p "$GS_DIR/win64" "$GS_DIR/linux64"
cp "$GS_TMP"/addons/godotsteam/win64/* "$GS_DIR/win64/"
cp "$GS_TMP"/addons/godotsteam/linux64/* "$GS_DIR/linux64/"
echo "GodotSteam $GS_VERSION binaries are in $GS_DIR/win64 and $GS_DIR/linux64"
