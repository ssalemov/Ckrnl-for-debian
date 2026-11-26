if [ ! "$2" = "local" ]; then
    if [ "$(echo '$DISPLAY')" = ":0" ]; then
        wish /ckrnl/installed_util/uninstall/interface.tcl
    fi
fi

if [ -n "$1" ]; then
    if [ -d /ckrnl/installed_util/"$1" ]; then
	if [ ! "$2" = "local" ]; then
            echo "Do you want to uninstall '$1'? (yes/no)"
            read -r ACCEPT < /dev/tty
        else
            ACCEPT=yes
        fi
        if [ $ACCEPT = "yes" ]; then
            echo "Uninstalling..."
            echo "You know you can find easter egg somewhere in the apps?"
            rm -rf /ckrnl/installed_util/"$1"
            rm -rf /ckrnl/utils/"$1".cutil
            rm -rf /ckrnl/data/"$1"
            if [ ! $? -eq 0 ]; then
                echo "Can't uninstall. Error code 1."
                exit 1
            fi
        else
            echo "You didn't accept the permission."
        fi
    else
        echo "No such package '$1'. Error code 2."
    fi
else
    echo "No such package ' '. Error code 2."
fi
