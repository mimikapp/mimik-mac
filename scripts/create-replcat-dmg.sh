#!/usr/bin/env bash
# Builds a drag-to-Applications installer DMG for Replcat.
# Usage: ./scripts/create-replcat-dmg.sh <path-to-Replcat.app> [output.dmg]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_INPUT="${1:?Usage: $0 /path/to/Replcat.app [replcat.dmg]}"
OUTPUT_DMG="${2:-$ROOT/replcat.dmg}"
VOLNAME="Replcat"
BACKGROUND="$ROOT/scripts/dmg/background.png"

if [[ ! -d "$APP_INPUT" ]]; then
  echo "App bundle not found: $APP_INPUT" >&2
  exit 1
fi

APP_NAME="$(basename "$APP_INPUT")"
if [[ ! -f "$BACKGROUND" ]]; then
  echo "Generating DMG background art…"
  (cd "$ROOT" && swift scripts/dmg/generate-background.swift)
fi

STAGING="$(mktemp -d)"
DMG_RW="$(mktemp).dmg"
cleanup() {
  rm -rf "$STAGING"
  hdiutil detach "/Volumes/$VOLNAME" -quiet 2>/dev/null || true
  rm -f "$DMG_RW"
}
trap cleanup EXIT

cp -R "$APP_INPUT" "$STAGING/$APP_NAME"
ln -s /Applications "$STAGING/Applications"

# Room for background + icon view chrome
hdiutil create -size 200m -fs HFS+ -volname "$VOLNAME" "$DMG_RW" >/dev/null
MOUNT_OUTPUT="$(hdiutil attach -readwrite -noverify -noautoopen "$DMG_RW")"
MOUNT_POINT="$(echo "$MOUNT_OUTPUT" | grep -o '/Volumes/.*' | head -1)"

ditto "$STAGING/" "$MOUNT_POINT/"
mkdir -p "$MOUNT_POINT/.background"
cp "$BACKGROUND" "$MOUNT_POINT/.background/background.png"
sleep 1

# Finder window layout (icon view, fixed size, arrow background)
osascript <<EOF
tell application "Finder"
  tell disk "$VOLNAME"
    open
    set theWindow to container window
    set toolbar visible of theWindow to false
    set statusbar visible of theWindow to false
    set current view of theWindow to icon view
    set bounds of theWindow to {200, 120, 860, 520}
    set viewOptions to the icon view options of theWindow
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 96
    set background picture of viewOptions to file ".background:background.png"
    set position of item "$APP_NAME" of theWindow to {150, 148}
    set position of item "Applications" of theWindow to {450, 148}
    close
    open
    update without registering applications
    delay 2
    eject
  end tell
end tell
EOF

hdiutil convert "$DMG_RW" -format UDZO -imagekey zlib-level=9 -o "$OUTPUT_DMG" >/dev/null
echo "Created $OUTPUT_DMG"
