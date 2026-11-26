#!/bin/bash
#
# SystemUI Desktop Launcher for TinyCore
# This script sets up and launches the custom SystemUI desktop environment
#

set -e

# Configuration
SYSTEMUI_DIR="${SYSTEMUI_DIR:-.}"
LANG_DIR="/ckrnl/data/lang"
WALLPAPER_DIR="/ckrnl/data/wallpaper"
DATA_DIR="/ckrnl/data"

# Create necessary directories if they don't exist
echo "[SystemUI] Setting up directories..."
mkdir -p "$LANG_DIR"
mkdir -p "$WALLPAPER_DIR"
mkdir -p "$DATA_DIR"

# Initialize language file if it doesn't exist
if [ ! -f "$LANG_DIR/currentlang" ]; then
    echo "RU" > "$LANG_DIR/currentlang"
    echo "[SystemUI] Created language file: RU"
fi

# Check if language strings exist, copy if not
if [ ! -f "$LANG_DIR/RU.strings" ]; then
    echo "[SystemUI] Copying RU.strings..."
    cp -v "$SYSTEMUI_DIR/RU.strings" "$LANG_DIR/" 2>/dev/null || echo "[WARNING] RU.strings not found"
fi

if [ ! -f "$LANG_DIR/US.strings" ]; then
    echo "[SystemUI] Copying US.strings..."
    cp -v "$SYSTEMUI_DIR/US.strings" "$LANG_DIR/" 2>/dev/null || echo "[WARNING] US.strings not found"
fi

# Create default wallpaper if not exists
if [ ! -f "$WALLPAPER_DIR/wallpaper1.png" ] && [ ! -f "$WALLPAPER_DIR/wallpaper1.jpg" ]; then
    echo "[SystemUI] Creating default wallpaper..."
    convert -size 1024x768 xc:"#0a0a0a" \
        -pointsize 32 -fill "#333333" \
        -gravity center \
        -annotate 0 "TinyCore SystemUI" \
        "$WALLPAPER_DIR/wallpaper1.png" 2>/dev/null || echo "[WARNING] ImageMagick not available for wallpaper"
fi

echo "[SystemUI] Setup complete!"
echo "[SystemUI] Language: $(cat $LANG_DIR/currentlang)"
