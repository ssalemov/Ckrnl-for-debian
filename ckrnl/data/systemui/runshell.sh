#!/bin/sh
xterm -bw 0 -geometry 80x1 -title "Run shell" -e sh -c 'read -p ">" cmd; eval "$cmd"'
