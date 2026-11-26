if [ "$(echo $DISPLAY)" = ":0" ]; then
	exec wish /ckrnl/installed_util/utilstore/interface.tcl
else
	echo "Utility store isn't supported for Control OC in TUI theme."
fi
