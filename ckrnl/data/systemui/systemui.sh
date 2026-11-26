#!/bin/sh

APPS_DIR="/ckrnl/installed_util"
WALL_DIR="/ckrnl/data/wallpaper"

set_wallpaper() {
    if command -v setbackground >/dev/null 2>&1; then
        if [ -f "$WALL_DIR/wallpaper1.png" ]; then
            setbackground "$WALL_DIR/wallpaper1.png"
        elif [ -f "$WALL_DIR/wallpaper1.jpg" ]; then
            setbackground "$WALL_DIR/wallpaper1.jpg"
        fi
    fi
}

show_top_panel() {
    if command -v Xdialog >/dev/null 2>&1; then
        Xdialog --title "Control Panel" --menubox "System Control" 12 45 2 \
            "reboot" "Reboot System" \
            "shutdown" "Power Off" 2>/tmp/top_panel_choice
        res=$(cat /tmp/top_panel_choice 2>/dev/null)
        rm -f /tmp/top_panel_choice
        if [ "$res" = "reboot" ]; then
            reboot
        elif [ "$res" = "shutdown" ]; then
            poweroff
        fi
    fi
}

show_menu() {
    if [ ! -d "$APPS_DIR" ]; then
        if command -v Xdialog >/dev/null 2>&1; then
            Xdialog --msgbox "Directory $APPS_DIR not found!" 8 45
        fi
        exit 1
    fi

    menu_opts=""
    for app_dir in "$APPS_DIR"/*; do
        if [ -d "$app_dir" ]; then
            folder_name=$(basename "$app_dir")
            if [ -f "$app_dir/name" ]; then
                app_name=$(cat "$app_dir/name")
            else
                app_name="$folder_name"
            fi
            menu_opts="$menu_opts \"$folder_name\" \"$app_name\""
        fi
    done

    if [ -z "$menu_opts" ]; then
        if command -v Xdialog >/dev/null 2>&1; then
            Xdialog --msgbox "No applications found" 8 40
        fi
        exit 0
    fi

    eval "Xdialog --no-tags --title \"Applications\" --menu \"Select application:\" 20 60 10 $menu_opts" 2>/tmp/app_choice
    selected=$(cat /tmp/app_choice 2>/dev/null)
    rm -f /tmp/app_choice

    if [ -n "$selected" ]; then
        controlscript --runcode "$selected" &
    fi
}

top_trigger_loop() {
    while true; do
        if command -v xdotool >/dev/null 2>&1; then
            eval $(xdotool getmouselocation --shell 2>/dev/null)
            if [ -n "$Y" ] && [ "$Y" -le 5 ]; then
                if [ -n "$X" ] && [ "$X" -ge 300 ] && [ "$X" -le 700 ]; then
                    show_top_panel
                    sleep 2
                fi
            fi
        fi
        sleep 1
    done
}

show_panel() {
    set_wallpaper
    top_trigger_loop &
    show_menu
    while true; do
        sleep 5
    done
}

case "$1" in
    --menu)
        show_menu
        ;;
    --toppanel)
        show_top_panel
        ;;
    --panel|*)
        show_panel
        ;;
esac
