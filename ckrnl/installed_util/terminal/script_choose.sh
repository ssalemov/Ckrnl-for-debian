if [ ! -f ~/.config/controlshell_choose ]; then
        echo "Choose one of these shells:"
        echo "(1): ControlShell (ControlScript)"
        read -p "(2): Bourne Again Shell (bash)      Answer:  " ANSWER
        if [ "$ANSWER" = "1" ]; then
                echo "cs" > ~/.config/controlshell_choose
        else
            	echo "bash" > ~/.config/controlshell_choose
        fi
fi

if [ "$(cat ~/.config/controlshell_choose)" = "cs" ]; then
        exec controlshell.sh
elif [ "$(cat ~/.config/controlshell_choose)" = "bash" ]; then
	exec bash
fi
