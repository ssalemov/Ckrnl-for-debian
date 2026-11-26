if [ "$1" = "--version" ]; then
	CURRENT_VER=$(cat /var/local/ckrnl_version)
	CURRENT_VER_MAIN=$(cat /var/local/ckrnl_version_code)
	echo "Version is: $CURRENT_VER"
	echo "Code version: $CURRENT_VER_MAIN"
	exit
fi
if [ -f /bin/bash ] || [ -f /sbin/bash ] || [ -f /usr/bin/bash ] || [ -f /usr/sbin/bash ]; then
	wget -q -O /tmp/update_ckrnl https://raw.githubusercontent.com/ssalemov/ControlOCUpdate/refs/heads/main/ckrnl_for_deb_update
	INTERNET_VER=$(cat /tmp/update_ckrnl)
	CURRENT_VER=$(cat /var/local/ckrnl_version)
	if [ ! "$CURRENT_VER" = "$INTERNET_VER" ]; then
		CURRENT_VER_MAIN=$(cat /var/local/ckrnl_version_code)
		wget -q -O /tmp/update_ckrnl_code https://raw.githubusercontent.com/ssalemov/ControlOCUpdate/refs/heads/main/ckrnl-for-deb_update_code
		INTERNET_VER_MAIN=$(cat /tmp/update_ckrnl_code)
		if (( 10#${CURRENT_VER_MAIN} < 10#${INTERNET_VER_MAIN} )); then
			read -p "Update available. Update? (yes/no): " UPDATE_ACCEPT
			if [ $UPDATE_ACCEPT = yes ]; then
				wget -q -O /tmp/update_ckrnl_for_deb.deb https://raw.githubusercontent.com/ssalemov/ControlOCUpdate/refs/heads/main/ckrnl-for-debian-util.deb
				sudo apt install /tmp/update_ckrnl_for_deb.deb
				echo "Ckrnl port for Debian Update is done. Need to restart ckrnl."
				SECONDS_COUNT="5"
				while true; do
					echo "Restarting in $SECONDS_COUNT seconds..."
					sleep 1
					SECONDS_COUNT=$(($SECONDS_COUNT - 1))
					if [ $SECONDS_COUNT = "1" ]; then
						break
					fi
				done
				exec bash "$0" "$@"
			fi
		else
			echo "Something went wrong with update check. Please, try again later. Error code: 18"
			exit 18
		fi
	fi
	if [ ! ~/.config/ckrnl_choose ]; then
		read -p "Would you like to have SRP support in Ckrnl environment? (y/n)" ANSWER
		if [ "$ANSWER" = "y" ]; then
			echo "1" > ~/.config/ckrnl_choose
			sudo mkdir -p /srp/data
		else
			echo "0" > ~/.config/ckrnl_choose
		fi
	fi
	if [ "$(cat ~/.config/ckrnl_choose)" = "1" ]; then
		sudo /ckrnl/ckrnl_daemon &
	fi
	exec /sbin/controlshell.sh
else
	echo "Your Debian hasn't a bash. It can't start."
	exit
fi
