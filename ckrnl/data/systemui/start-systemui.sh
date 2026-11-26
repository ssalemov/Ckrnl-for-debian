#!/bin/bash
#
# Start SystemUI Desktop Environment for TinyCore
# JUST MIDORI + HTML - NO WINDOW MANAGER
#

export DISPLAY=:0

SYSTEMUI_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Setup directories & files
bash "$SYSTEMUI_DIR/systemui-launcher.sh"

# Install Midori if needed
if ! command -v midori &>/dev/null; then
    echo "[SystemUI] Installing Midori..."
    tce-load -i midori
fi

# Set wallpaper
xsetroot -solid "#0a0a0a"

# Launch Midori fullscreen with SystemUI
exec midori -a "file://$SYSTEMUI_DIR/systemui-desktop.html"
