#!/bin/bash

set -euo pipefail

tar -xf /ckrnl/data/update/update.tar -C /ckrnl/data/update/cache/
cd /ckrnl/data/update/cache/
VER=$(cat build.txt)
if [ -f boot/corepure64.gz ] && [ -f boot/vmlinuz64 ]; then
	cp boot/corepure64.gz /boot/corepure64-$VER.gz
	cp boot/vmlinuz64 /boot/vmlinuz64-$VER

	CONF="/boot/extlinux/extlinux.conf"
	NAME="Control OC ('$VER')"

	APPEND_LINE=$(grep -m1 '^APPEND' "$CONF")

	sudo sed -i "/^LABEL linux/i LABEL $NAME\nKERNEL /tce64/boot/vmlinuz64-$VER\nINITRD /tce64/boot/corepure64-$VER.gz\n$APPEND_LINE\n" "$CONF"
	sudo sed -i "s|^DEFAULT .*|DEFAULT $NAME|" "$CONF"

	rm -rf /ckrnl/data/update/cache/boot
fi

sudo cp -a ckrnl/. /ckrnl/
sudo cp -a usr/. /usr/
sudo cp -a lib/. /lib/
sudo cp -a etc/. /etc/
sudo cp -a var/. /var/

sudo reboot
