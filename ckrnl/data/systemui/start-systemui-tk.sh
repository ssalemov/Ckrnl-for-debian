#!/bin/bash
#
# Start SystemUI Desktop Environment for TinyCore - Tk graphical version
#

export DISPLAY=:0

SYSTEMUI_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export SYSTEMUI_DIR

bash "$SYSTEMUI_DIR/systemui-launcher.sh"

# Blank the root window immediately so nothing raw/default X shows through
# while flwm/wish are still starting up.
xsetroot -solid "#000000" 2>/dev/null

echo "[SystemUI] Launching window manager..."

# wbar intentionally NOT started here - the Tk UI provides its own taskbar
# and app launcher, so wbar's default icon dock is redundant and was the
# thing flashing on screen before the Tk window took over.

if ! command -v wish &>/dev/null; then
    echo "[ERROR] 'wish' (Tk) not found. Install with: tce-load -wi tk"
    wait
    exit 1
fi

echo "[SystemUI] Launching Tk SystemUI..."
wish "$SYSTEMUI_DIR/systemui-desktop.tcl" &

wait
