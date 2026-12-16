#!/usr/bin/env bash
# Clear macOS quarantine on a downloaded Replcat build and open the app.
set -euo pipefail

APP="/Applications/Replcat.app"

if [[ ! -d "$APP" ]]; then
  echo "Replcat is not in /Applications/Replcat.app — drag it from the DMG first." >&2
  exit 1
fi

xattr -cr "$APP"
open -a "$APP"