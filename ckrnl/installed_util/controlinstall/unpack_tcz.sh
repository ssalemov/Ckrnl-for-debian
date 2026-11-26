#!/bin/sh

TARGET="$1"
MOUNT_POINT="/mnt/controloc_unpack"

if [ -z "$TARGET" ]; then
    echo "ERROR: No target disk given"
    exit 1
fi

TARGET=$(echo "$TARGET" | sed 's|/dev/||')

if [ -b "/dev/$TARGET" ]; then
    TARGET_PART="/dev/$TARGET"
else
    if echo "$TARGET" | grep -qE '^(nvme|mmcblk|loop|md)'; then
        TARGET_PART="/dev/${TARGET}p1"
    else
        TARGET_PART="/dev/${TARGET}1"
    fi
fi

echo "Target partition is: $TARGET_PART"

EXISTING=$(awk -v dev="$TARGET_PART" '$1==dev {print $2}' /proc/mounts | head -1)
if [ -n "$EXISTING" ]; then
    MOUNT_POINT="$EXISTING"
    NEED_UMOUNT=0
    echo "Partition already mounted at $MOUNT_POINT"
else
    mkdir -p "$MOUNT_POINT"
    echo "Mounting $TARGET_PART at $MOUNT_POINT..."
    if ! mount "$TARGET_PART" "$MOUNT_POINT"; then
        echo "ERROR: Could not mount $TARGET_PART"
        exit 1
    fi
    NEED_UMOUNT=1
fi

echo "Scanning for tcz files under $MOUNT_POINT ..."
find "$MOUNT_POINT" -name '*.tcz' -type f 2>/dev/null > /tmp/tcz_list.txt

TOTAL=$(wc -l < /tmp/tcz_list.txt)
echo "Found $TOTAL tcz files."

UNPACKED=0
FAILED=0
DELETED=0

ONBOOT_LISTS=$(find "$MOUNT_POINT" -name 'onboot.lst' 2>/dev/null)
SAFE_SCRIPTS_DIR="$MOUNT_POINT/opt/tce-startup-scripts"
mkdir -p "$SAFE_SCRIPTS_DIR"

# 1. Unpack all extensions
while IFS= read -r tcz; do
    [ -z "$tcz" ] && continue
    base=$(basename "$tcz")
    ext_name="${base%.tcz}"
    
    echo "Unpacking: $base"
    
    unsquashfs -f -d "$MOUNT_POINT" "$tcz" > /tmp/unsq_err.log 2>&1
    if [ $? -eq 0 ]; then
        UNPACKED=$((UNPACKED + 1))
        
        if [ -f "$MOUNT_POINT/usr/local/tce.installed/$ext_name" ]; then
            cp -a "$MOUNT_POINT/usr/local/tce.installed/$ext_name" "$SAFE_SCRIPTS_DIR/"
        else
            touch "$SAFE_SCRIPTS_DIR/$ext_name"
        fi
        
        rm -f "$tcz"
        if [ ! -f "$tcz" ]; then
            DELETED=$((DELETED + 1))
        fi
        
        for lst in $ONBOOT_LISTS; do
            if [ -f "$lst" ]; then
                sed -i "/^${base}$/d" "$lst"
                sed -i "/^${ext_name}.tcz$/d" "$lst"
            fi
        done
    else
        echo "  WARNING: Failed to unpack $base"
        FAILED=$((FAILED + 1))
    fi
done < /tmp/tcz_list.txt

# 2. Set up the boot script to initialize the system correctly
BOOTLOCAL="$MOUNT_POINT/opt/bootlocal.sh"
touch "$BOOTLOCAL"
chmod +x "$BOOTLOCAL"

if ! grep -q "UNPACKFRUGAL_AUTOSTART" "$BOOTLOCAL"; then
    cat << 'EOF' >> "$BOOTLOCAL"

# UNPACKFRUGAL_AUTOSTART
# 1. Ensure library paths are updated (fixes Xorg missing library errors)
echo "Updating shared library cache..."
ldconfig

# 2. Ensure kernel modules are updated (fixes Xorg missing video drivers)
echo "Updating kernel module dependencies..."
depmod -a

# 3. Run the extension startup scripts
echo "Running extension startup scripts..."
for script in /opt/tce-startup-scripts/*; do
    if [ -f "$script" ]; then
        # Many TCL scripts expect to be run with sh
        sh "$script"
    fi
done
EOF
fi

rm -f /tmp/tcz_list.txt /tmp/unsq_err.log
sync
[ "$NEED_UMOUNT" = "1" ] && umount "$MOUNT_POINT"

echo "----------------------------------------"
echo "UnpackFrugal finished."
echo "  Unpacked: $UNPACKED"
echo "  Failed:   $FAILED"
echo "  Deleted:  $DELETED"
echo "----------------------------------------"
