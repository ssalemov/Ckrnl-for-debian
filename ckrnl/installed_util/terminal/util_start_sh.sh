#!/bin/sh

# Opens a terminal emulator. Tries aterm first (confirmed available),
# falls back to rxvt/urxvt if aterm isn't present on this system.


for term in lxterminal rxvt urxvt; do
    if command -v "$term" >/dev/null 2>&1; then
        "$term" -e /ckrnl/installed_util/terminal/script_choose.sh
    fi
done

echo "No terminal emulator found (tried: aterm, rxvt, urxvt)." >&2
echo "Install one with: tce-load -wi aterm" >&2
exit 1

#xterm
#exec wish /ckrnl/installed_util/terminal/interface.tcl
