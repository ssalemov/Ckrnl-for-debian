#!/usr/bin/wish
package require Expect

spawn -noecho $env(SHELL)
set sid $spawn_id

fconfigure $sid -encoding utf-8 -translation binary -buffering none

# GUI
wm title . "TclTerm"
text .t -font {{DejaVu Sans Mono} 12} -wrap char \
        -bg black -fg white -insertbackground white
pack .t -expand 1 -fill both
focus .t

# Вывод из PTY -> виджет
fileevent $sid readable {
    if {[gets $sid line] >= 0} {
        .t insert end "$line\n"
        .t see end
    } elseif {[eof $sid]} {
        close $sid
        exit
    }
}

# Ввод: обычные символы
bind .t <Key> {
    if {[string length %A] == 1 && [scan %A %c] >= 32} {
        exp_send -raw -- %A
        break
    }
}

# Enter
bind .t <Return> { exp_send -raw -- "\r"; break }
# Backspace
bind .t <BackSpace> { exp_send -raw -- "\x7f"; break }
# Tab
bind .t <Tab> { exp_send -raw -- "\t"; break }
# Ctrl+C
bind .t <Control-c> { exp_send -raw -- "\x03"; break }
