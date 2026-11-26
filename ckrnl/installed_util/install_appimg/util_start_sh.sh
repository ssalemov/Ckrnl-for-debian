#!/bin/sh
if [ -z "$2" ]; then
        echo "No enough arguments."
        exit 1
fi
mkdir -p /ckrnl/installed_util/"$2"
mkdir -p /ckrnl/data/"$2"
mv "$1" /ckrnl/installed_util/"$2"/base.AppImage
cat << 'EOF' > /ckrnl/installed_util/"$2"/util_start_sh.sh
#!/bin/sh
exec /ckrnl/installed_util/"$2"/base.AppImage
EOF
touch /ckrnl/utils/"$2".cutil
touch /ckrnl/installed_util/"$2"/start_sh
mv /ckrnl/data/utilstore/cache/appimage_"${2}"_icon.png /ckrnl/installed_util/"$2"/mainicon.png
