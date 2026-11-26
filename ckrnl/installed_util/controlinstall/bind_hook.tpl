DEV_OVERRIDE="__DEV__"
UUID="__UUID__"

DEV=""
if [ -b "/dev/$DEV_OVERRIDE" ]; then
  DEV="$DEV_OVERRIDE"
else
  for d in /dev/sd* /dev/nvme* /dev/mmcblk* /dev/vd*; do
    case "$d" in
      *[0-9]) ;;
      *) continue ;;
    esac
    [ -b "$d" ] || continue
    U=$(blkid "$d" 2>/dev/null | sed -n 's/.*UUID="\([^"]*\)".*/\1/p')
    if [ -n "$U" ] && [ "$U" = "$UUID" ]; then
      DEV="${d#/dev/}"
      break
    fi
  done
fi

[ -z "$DEV" ] && return 0
MNT="/mnt/$DEV"
echo "$MNT" | sudo tee /etc/booted_disk 2&>1 /dev/null
if ! mountpoint -q "$MNT" 2>/dev/null; then
  mkdir -p "$MNT"
  mount -t auto "/dev/$DEV" "$MNT" 2>/dev/null || return 0
fi

if [ -d "$MNT/usr" ]; then
  mount --bind "$MNT/usr" /usr 2>/dev/null
fi

if [ -d "$MNT/lib" ]; then
  mount --bind "$MNT/lib" /lib 2>/dev/null
fi

if [ -d "$MNT/home" ]; then
  mount --bind "$MNT/home" /home 2>/dev/null
fi

if [ -d "$MNT/tce64/ckrnl" ]; then
  mount --bind "$MNT/tce64/ckrnl" /ckrnl 2>/dev/null
fi

if [ -d "$MNT/etc" ]; then
  mount --bind "$MNT/etc" /etc
fi

if [ -d "$MNT/opt" ]; then
  mount --bind "$MNT/opt" /opt
fi

export DISK=$MNT

sudo rm -rf /usr/local/tce.installed/*

return 0
