#!/bin/bash
# Waypoint installer — builds from source and installs /Applications/Waypoint.app
#
# Works two ways:
#   1. From a clone:   ./install.sh
#   2. One-liner:      curl -fsSL https://raw.githubusercontent.com/ArkinLaboratory/waypoint/main/install.sh | bash
set -euo pipefail

REPO_URL="https://github.com/ArkinLaboratory/waypoint.git"
APP_DEST="/Applications/Waypoint.app"

bold() { printf '\033[1m%s\033[0m\n' "$*"; }

# --- 1. Toolchain check -------------------------------------------------------
if ! xcode-select -p >/dev/null 2>&1; then
    bold "Waypoint builds from source and needs the Xcode command line tools."
    echo "Requesting installation (a dialog will appear) ..."
    xcode-select --install || true
    echo "Re-run this installer once the tools have finished installing."
    exit 1
fi
if ! command -v swift >/dev/null 2>&1; then
    echo "error: swift not found even though developer tools are present." >&2
    exit 1
fi

# --- 2. Locate or fetch the source -------------------------------------------
if [ -f "Package.swift" ] && grep -q 'name: "Waypoint"' Package.swift 2>/dev/null; then
    SRC_DIR="$(pwd)"
else
    SRC_DIR="$(mktemp -d /tmp/waypoint-src.XXXXXX)"
    bold "Fetching Waypoint source ..."
    git clone --depth 1 "$REPO_URL" "$SRC_DIR"
fi
cd "$SRC_DIR"

# --- 3. Build the app bundle ---------------------------------------------------
bold "Building Waypoint (release) ..."
./build.sh

# --- 4. Install ----------------------------------------------------------------
bold "Installing to $APP_DEST ..."
osascript -e 'quit app "Waypoint"' >/dev/null 2>&1 || true
sleep 1
rm -rf "$APP_DEST"
cp -R "build/Waypoint.app" "$APP_DEST"

# Register with LaunchServices so the system knows about the app immediately.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP_DEST" >/dev/null 2>&1 || true

# --- 5. Launch -----------------------------------------------------------------
open "$APP_DEST"

bold "Waypoint is installed and running."
cat <<'EOF'

  • Look for the slim strip on the RIGHT EDGE of your screen.
  • Press ⌥⌘M from anywhere to open/dismiss the board.
  • Settings (gear) → "Start at login" keeps it always available.
  • Guide: https://github.com/ArkinLaboratory/waypoint/blob/main/docs/USER_GUIDE.md

EOF
