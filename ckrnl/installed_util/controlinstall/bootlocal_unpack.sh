#!/bin/sh

/sbin/ldconfig
/sbin/depmod -a

su - tc -c "startx" &
sleep 3
settheme.sh &
setxkbmap -layout 'us,ru' -variant ',winkeys' -option 'grp:alt_shift_toggle,grp_led:scroll' &
export LANG=en_US.UTF-8
export LANG_ALL=en_US.UTF-8
export LC_CTYPE=en_US.UTF-8
