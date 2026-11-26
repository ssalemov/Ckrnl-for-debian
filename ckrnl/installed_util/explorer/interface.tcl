#!/usr/bin/env tclsh

package require Tk

# ==========================================
#          ДВИЖОК ПЕРЕВОДА (Tcl)
# ==========================================
proc load_translations {} {
    # Принудительно ставим кодировку UTF-8 для всей системы Tcl
    encoding system utf-8

    set langfile "/ckrnl/data/lang/currentlang"
    if {![file readable $langfile]} { return }
    set fp [open $langfile r]
    set lang [string trim [read $fp]]
    close $fp
    if {$lang eq ""} { return }

    set script_dir [file dirname [info script]]
    set strings_file [file join $script_dir "${lang}.strings"]
    if {![file readable $strings_file]} { return }

    # Читаем .strings строго как UTF-8
    set fp [open $strings_file r]
    fconfigure $fp -encoding utf-8
    set data [read $fp]
    close $fp

    global TRANSLATIONS
    array set TRANSLATIONS {}
    foreach line [split $data "\n"] {
        set line [string trim $line]
        if {$line eq "" || [string index $line 0] eq "#"} { continue }
        set idx [string first "=" $line]
        if {$idx != -1} {
            set key [string trim [string range $line 0 [expr {$idx - 1}]]]
            set val [string trim [string range $line [expr {$idx + 1}] end]]
            set TRANSLATIONS($key) $val
        }
    }
}

proc _ {text} {
    global TRANSLATIONS
    if {[info exists TRANSLATIONS($text)]} {
        return $TRANSLATIONS($text)
    }
    return $text
}
load_translations
# ==========================================

wm title . [_ "Explorer"]
wm geometry . "1000x720"

set ::colors {
    bg_main       "#383c4a"
    bg_dark       "#21252b"
    bg_sidebar    "#2f343f"
    bg_entry      "#272a34"
    bg_disabled   "#2e323e"
    fg_disabled   "#5c6370"
    text_primary  "#d3dae3"
    text_secondary "#8d95a1"
    border_color  "#1f2229"
    accent        "#5294e2"
    accent_hover  "#4084d6"
    danger        "#e06c75"
    danger_hover  "#be5046"
}

# --- Theme loader (reads /ckrnl/data/onetheme/current) ----------------------
proc hex_to_rgb {hex} {
    set hex [string trim $hex]
    if {[string index $hex 0] eq "#"} { set hex [string range $hex 1 end] }
    if {[string length $hex] != 6} { return {0 0 0} }
    scan $hex "%2x%2x%2x" r g b
    return [list $r $g $b]
}

proc rgb_to_hex {r g b} {
    return [format "#%02x%02x%02x" \
        [expr {$r < 0 ? 0 : ($r > 255 ? 255 : $r)}] \
        [expr {$g < 0 ? 0 : ($g > 255 ? 255 : $g)}] \
        [expr {$b < 0 ? 0 : ($b > 255 ? 255 : $b)}]]
}

proc mix_colors {c1 c2 factor} {
    lassign [hex_to_rgb $c1] r1 g1 b1
    lassign [hex_to_rgb $c2] r2 g2 b2
    return [rgb_to_hex \
        [expr {int($r1 + ($r2 - $r1) * $factor)}] \
        [expr {int($g1 + ($g2 - $g1) * $factor)}] \
        [expr {int($b1 + ($b2 - $b1) * $factor)}]]
}

proc shade {hex amount} {
    if {$amount >= 0} { return [mix_colors $hex "#ffffff" $amount] }
    return [mix_colors $hex "#000000" [expr {-$amount}]]
}

proc normalize_hex {hex} {
    set hex [string trim $hex]
    if {$hex eq ""} { return "" }
    if {[string index $hex 0] ne "#"} { set hex "#$hex" }
    if {[string length $hex] == 4} {
        set hex "#[string index $hex 1][string index $hex 1][string index $hex 2][string index $hex 2][string index $hex 3][string index $hex 3]"
    }
    return $hex
}

proc read_first_line {path} {
    if {![file exists $path] || ![file readable $path]} { return "" }
    set f [open $path r]
    set data [string trim [read $f]]
    close $f
    return $data
}

proc load_theme {} {
    set theme_root "/ckrnl/data/onetheme"
    set theme_name [read_first_line [file join $theme_root "current"]]
    if {$theme_name eq ""} {
        puts "Theme: 'current' missing/empty - using built-in defaults"
        return
    }

    set theme_dir [file join $theme_root "themes" $theme_name]
    if {![file isdirectory $theme_dir]} {
        puts "Theme: directory '$theme_dir' not found - using built-in defaults"
        return
    }

    set c1 [normalize_hex [read_first_line [file join $theme_dir "color1.hex"]]]
    set c2 [normalize_hex [read_first_line [file join $theme_dir "color2.hex"]]]
    set c3 [normalize_hex [read_first_line [file join $theme_dir "color3.hex"]]]

    if {$c1 eq "" || $c2 eq "" || $c3 eq ""} {
        puts "Theme: missing color*.hex in '$theme_dir' - using built-in defaults"
        return
    }

    set ::colors [dict create \
        bg_main        $c1 \
        bg_dark        [shade $c1 -0.10] \
        bg_sidebar     [shade $c1 -0.05] \
        bg_entry       [shade $c1 -0.02] \
        bg_disabled    [mix_colors $c1 $c2 0.18] \
        fg_disabled    [mix_colors $c1 $c2 0.45] \
        text_primary   $c2 \
        text_secondary [mix_colors $c1 $c2 0.65] \
        border_color   [shade $c1 -0.18] \
        accent         $c3 \
        accent_hover   [shade $c3 -0.15] \
        danger         "#e06c75" \
        danger_hover   "#be5046" \
    ]

    puts "Theme loaded: $theme_name  ($c1 / $c2 / $c3)"
}

load_theme
# ---------------------------------------------------------------------------

set bg [dict get $::colors bg_entry]

proc create_folder_icon {bg} {
    set img [image create photo -width 16 -height 16]
    set o  "#8a5d00"
    set f  "#e5a93c"
    set t  "#c48e28"
    set h  "#fce18a"
    $img put [list \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $o  $o  $o  $o  $o  $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $o  $t  $t  $t  $o  $o  $o  $o  $o  $bg $bg $bg $bg $bg $bg] \
        [list $bg $o  $t  $t  $t  $t  $t  $t  $t  $o  $bg $bg $bg $bg $bg $bg] \
        [list $bg $o  $o  $o  $o  $o  $o  $o  $o  $o  $o  $o  $o  $o  $bg $bg] \
        [list $bg $o  $h  $h  $h  $h  $h  $h  $h  $h  $h  $h  $h  $o  $bg $bg] \
        [list $bg $o  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $o  $bg $bg] \
        [list $bg $o  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $o  $bg $bg] \
        [list $bg $o  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $o  $bg $bg] \
        [list $bg $o  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $o  $bg $bg] \
        [list $bg $o  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $o  $bg $bg] \
        [list $bg $o  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $f  $o  $bg $bg] \
        [list $bg $o  $o  $o  $o  $o  $o  $o  $o  $o  $o  $o  $o  $o  $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
    ]
    return $img
}

proc create_file_icon {bg} {
    set img [image create photo -width 16 -height 16]
    set o  "#555d6e"
    set w  "#e2e8f0"
    set f  "#94a3b8"
    set l  "#5294e2"
    $img put [list \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $o  $o  $o  $o  $o  $o  $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $w  $w  $w  $w  $o  $o  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $w  $w  $w  $w  $o  $f  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $w  $w  $w  $w  $o  $o  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $w  $l  $l  $l  $l  $w  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $w  $w  $w  $w  $w  $w  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $w  $l  $l  $l  $w  $w  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $w  $w  $w  $w  $w  $w  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $w  $l  $l  $l  $l  $w  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $w  $w  $w  $w  $w  $w  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $w  $l  $l  $l  $w  $w  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $w  $w  $w  $w  $w  $w  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $o  $o  $o  $o  $o  $o  $o  $o  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
    ]
    return $img
}

proc create_up_icon {bg} {
    set img [image create photo -width 16 -height 16]
    set a  "#5294e2"
    set o  "#21252b"
    $img put [list \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $bg $a  $a  $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $a  $a  $a  $a  $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $a  $a  $a  $a  $a  $a  $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $a  $a  $a  $a  $a  $a  $a  $a  $bg $bg $bg $bg] \
        [list $bg $bg $bg $a  $a  $o  $a  $a  $a  $a  $o  $a  $a  $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $a  $a  $a  $a  $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $a  $a  $a  $a  $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $a  $a  $a  $a  $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $a  $a  $a  $a  $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $a  $a  $a  $a  $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
        [list $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg $bg] \
    ]
    return $img
}

set ::icon_folder [create_folder_icon $bg]
set ::icon_file   [create_file_icon $bg]
set ::icon_up     [create_up_icon $bg]

if {[llength $::argv] > 0} {
    set ::current_path [lindex $::argv 0]
} elseif {[info exists ::env(HOME)] && $::env(HOME) ne ""} {
    set ::current_path $::env(HOME)
} else {
    set ::current_path [pwd]
}
set ::history_back {}
set ::history_forward {}
set ::current_files {}
set ::selected_idx -1
set ::clipboard_path ""

# Drag and drop state
set ::drag_active 0
set ::drag_source_idx -1

# Main frames layout
frame .header -bg [dict get $::colors bg_dark]
pack .header -side top -fill x

frame .toolbar -bg [dict get $::colors bg_dark]
pack .toolbar -in .header -side left -fill both -expand true -padx 10 -pady 6

label .toolbar.title -text [_ "File Explorer"] -font "TkDefaultFont 13 bold" \
    -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_dark]
pack .toolbar.title -side left -padx 5

frame .nav_buttons -bg [dict get $::colors bg_dark]
pack .nav_buttons -in .toolbar -side left -padx 10

foreach {btn text cmd} [list \
    back [_ "Back"] go_back \
    forward [_ "Forward"] go_forward \
    up [_ "Up"] go_up \
    home [_ "Home"] go_home \
] {
    button .nav_buttons.$btn -text $text -bg [dict get $::colors accent] \
        -activebackground [dict get $::colors accent_hover] \
        -fg white -activeforeground white -font "TkDefaultFont 9 bold" \
        -command $cmd -relief flat -bd 0 -padx 8 -pady 4
    pack .nav_buttons.$btn -side left -padx 2
}

frame .address_frame -bg [dict get $::colors bg_dark]
pack .address_frame -in .toolbar -side left -fill x -expand true -padx 5

label .address_frame.label -text [_ "Path:"] -fg [dict get $::colors text_secondary] \
    -bg [dict get $::colors bg_dark] -font "TkDefaultFont 9 bold"
pack .address_frame.label -side left -padx 3

entry .address_bar -font "TkDefaultFont 9" -bg [dict get $::colors bg_entry] \
    -fg [dict get $::colors text_primary] -insertbackground [dict get $::colors text_primary] \
    -relief flat -bd 4 -highlightthickness 1 -highlightbackground [dict get $::colors border_color]
pack .address_bar -in .address_frame -side left -fill x -expand true -padx 5
bind .address_bar <Return> address_bar_go

# Action Bar (Copy, Paste, Delete, Execute SH, Create)
frame .action_bar -bg [dict get $::colors bg_sidebar]
pack .action_bar -side top -fill x -padx 0 -pady 0

proc create_styled_button {w text cmd bg active_bg {state normal}} {
    button $w -text $text -command $cmd -relief flat -bd 0 -font "TkDefaultFont 9 bold" \
        -padx 10 -pady 4 -state $state \
        -bg $bg -activebackground $active_bg \
        -fg white -activeforeground white \
        -disabledforeground [dict get $::colors fg_disabled]
}

create_styled_button .action_bar.copy [_ "Copy"] do_copy [dict get $::colors accent] [dict get $::colors accent_hover] disabled
create_styled_button .action_bar.paste [_ "Paste"] do_paste [dict get $::colors accent] [dict get $::colors accent_hover] disabled
create_styled_button .action_bar.delete [_ "Delete"] do_delete [dict get $::colors danger] [dict get $::colors danger_hover] disabled
create_styled_button .action_bar.exec [_ "Execute SH"] open_exec_sh_dialog [dict get $::colors accent] [dict get $::colors accent_hover] normal
create_styled_button .action_bar.create [_ "Create"] open_create_dialog [dict get $::colors accent] [dict get $::colors accent_hover] normal

pack .action_bar.copy .action_bar.paste .action_bar.delete .action_bar.exec .action_bar.create -side left -padx 6 -pady 6

frame .main_container -bg [dict get $::colors bg_main]
pack .main_container -side top -fill both -expand true

frame .sidebar -bg [dict get $::colors bg_sidebar] -width 180
pack .sidebar -in .main_container -side left -fill y

label .sidebar.label -text [_ "Quick Access"] -font "TkDefaultFont 10 bold" \
    -bg [dict get $::colors bg_sidebar] -fg [dict get $::colors text_primary]
pack .sidebar.label -padx 12 -pady 12 -anchor w

button .sidebar.home2 -text [_ "  Home"] -anchor w \
    -bg [dict get $::colors bg_sidebar] -activebackground [dict get $::colors bg_main] \
    -fg [dict get $::colors text_primary] -activeforeground white \
    -relief flat -bd 0 -font "TkDefaultFont 9" -command go_home
pack .sidebar.home2 -fill x -padx 5 -pady 2

frame .sidebar.sep -height 1 -bg [dict get $::colors border_color]
pack .sidebar.sep -fill x -padx 8 -pady 10

frame .content -bg [dict get $::colors bg_main]
pack .content -in .main_container -side right -fill both -expand true

frame .file_frame -bg [dict get $::colors bg_main]
pack .file_frame -in .content -fill both -expand true -padx 8 -pady 8

frame .headers -bg [dict get $::colors bg_dark]
pack .headers -in .file_frame -side top -fill x

label .headers.pad -text "" -width 3 -bg [dict get $::colors bg_dark]
label .headers.name -text [_ "Name"] -anchor w -width 38 -bg [dict get $::colors bg_dark] \
    -fg [dict get $::colors text_primary] -font "TkFixedFont 9 bold"
label .headers.type -text [_ "Type"] -anchor w -width 12 -bg [dict get $::colors bg_dark] \
    -fg [dict get $::colors text_primary] -font "TkFixedFont 9 bold"
label .headers.size -text [_ "Size"] -anchor w -width 12 -bg [dict get $::colors bg_dark] \
    -fg [dict get $::colors text_primary] -font "TkFixedFont 9 bold"
label .headers.date -text [_ "Modified"] -anchor w -bg [dict get $::colors bg_dark] \
    -fg [dict get $::colors text_primary] -font "TkFixedFont 9 bold"

pack .headers.pad .headers.name .headers.type .headers.size .headers.date -side left -padx 2 -pady 4

text .file_list -bg [dict get $::colors bg_entry] -fg [dict get $::colors text_primary] \
    -font "TkFixedFont 9" -relief flat -bd 0 -highlightthickness 0 -cursor left_ptr -wrap none
.file_list tag configure sel -background [dict get $::colors accent] -foreground "#ffffff"

scrollbar .file_scroll -command ".file_list yview" -orient vertical \
    -bg [dict get $::colors bg_sidebar] -troughcolor [dict get $::colors bg_dark] \
    -activebackground [dict get $::colors accent] -relief flat -bd 0 -width 10
.file_list configure -yscrollcommand ".file_scroll set"

pack .file_scroll -in .file_frame -side right -fill y
pack .file_list -in .file_frame -side left -fill both -expand true

frame .status_bar -bg [dict get $::colors bg_dark] -height 26
pack .status_bar -side bottom -fill x

label .status -text [_ "Ready"] -font "TkDefaultFont 8" -bg [dict get $::colors bg_dark] \
    -fg [dict get $::colors text_secondary] -justify left -anchor w
pack .status -in .status_bar -fill both -expand true -padx 10 -pady 3

# Button state updater
proc update_button_states {} {
    if {$::selected_idx != -1} {
        .action_bar.copy configure -state normal -bg [dict get $::colors accent]
        .action_bar.delete configure -state normal -bg [dict get $::colors danger]
    } else {
        .action_bar.copy configure -state disabled -bg [dict get $::colors bg_disabled]
        .action_bar.delete configure -state disabled -bg [dict get $::colors bg_disabled]
    }

    if {$::clipboard_path ne ""} {
        .action_bar.paste configure -state normal -bg [dict get $::colors accent]
    } else {
        .action_bar.paste configure -state disabled -bg [dict get $::colors bg_disabled]
    }
}

# Mouse bindings for list and drag-drop
bind .file_list <ButtonPress-1> { file_list_press %x %y %X %Y }
bind .file_list <B1-Motion> { file_list_drag %x %y %X %Y }
bind .file_list <ButtonRelease-1> { file_list_release %x %y }
bind .file_list <Double-Button-1> { file_list_double_click %x %y }

proc update_file_list {} {
    global current_path icon_folder icon_file icon_up current_files colors

    set ::selected_idx -1
    update_button_states

    set current_files {}
    .file_list configure -state normal
    .file_list delete 1.0 end

    .address_bar delete 0 end
    .address_bar insert 0 $current_path

    .status configure -text [_ "Loading..."]
    update

    if {![file isdirectory $current_path]} {
        .status configure -text [_ "Invalid directory"]
        .file_list configure -state disabled
        return
    }

    set file_count 0
    set total_size 0

    if {[catch {set files [lsort [glob -nocomplain -directory $current_path *]]} err]} {
        if {[catch {exec sudo ls -1 $current_path} sudo_files]} {
            .status configure -text [_ "Error: Permission denied - cannot access directory"]
            .file_list configure -state disabled
            return
        }
        set files {}
        foreach f [split $sudo_files "\n"] {
            if {$f ne ""} {
                lappend files [file join $current_path $f]
            }
        }
        set files [lsort $files]
    }

    if {$current_path ne "/"} {
        lappend current_files [dict create name ".." type [_ "Directory"] size "-" date "-"]
        .file_list image create end -image $icon_up -padx 4 -pady 2
        .file_list insert end [format " %-38s %-12s %-12s %-20s\n" ".." [_ "Directory"] "-" "-"]
        set file_count 1
    }

    foreach file $files {
        set name [file tail $file]
        if {[file isdirectory $file]} {
            lappend current_files [dict create name $name type [_ "Folder"] size "-" date "-"]
            .file_list image create end -image $icon_folder -padx 4 -pady 2
            .file_list insert end [format " %-38s %-12s %-12s %-20s\n" $name [_ "Folder"] "-" "-"]
        } else {
            set size_str "-"
            catch {
                set sz [file size $file]
                set size_str [format_size $sz]
                set total_size [expr {$total_size + $sz}]
            }
            set mod_time ""
            catch {
                set mod_time [clock format [file mtime $file] -format "%Y-%m-%d %H:%M"]
            }
            lappend current_files [dict create name $name type [_ "File"] size $size_str date $mod_time]
            .file_list image create end -image $icon_file -padx 4 -pady 2
            .file_list insert end [format " %-38s %-12s %-12s %-20s\n" $name [_ "File"] $size_str $mod_time]
        }
        incr file_count
    }

    .file_list configure -state disabled
    set status_msg [format [_ "Items: %s | Total Size: %s"] $file_count [format_size $total_size]]
    .status configure -text $status_msg
}

proc format_size {bytes} {
    if {$bytes < 1024} {
        return "${bytes}B"
    } elseif {$bytes < 1048576} {
        return [format "%.1f KB" [expr {$bytes / 1024.0}]]
    } elseif {$bytes < 1073741824} {
        return [format "%.1f MB" [expr {$bytes / 1048576.0}]]
    } else {
        return [format "%.1f GB" [expr {$bytes / 1073741824.0}]]
    }
}

proc navigate_to {path} {
    global current_path history_back history_forward

    if {[catch {file readable $path} readable_result] || !$readable_result} {
        if {[catch {exec sudo ls -la $path} sudo_result]} {
            .status configure -text [_ "Error: Cannot access directory - permission denied"]
            return
        }
    }

    if {![file isdirectory $path]} {
        .status configure -text [_ "Error: Not a directory"]
        return
    }

    lappend history_back $current_path
    set history_forward {}
    set current_path $path

    update_file_list
}

proc go_back {} {
    global current_path history_back history_forward

    if {[llength $history_back] > 0} {
        lappend history_forward $current_path
        set current_path [lindex $history_back end]
        set history_back [lrange $history_back 0 end-1]
        update_file_list
    }
}

proc go_forward {} {
    global current_path history_back history_forward

    if {[llength $history_forward] > 0} {
        lappend history_back $current_path
        set current_path [lindex $history_forward end]
        set history_forward [lrange $history_forward 0 end-1]
        update_file_list
    }
}

proc go_up {} {
    global current_path

    if {$current_path ne "/"} {
        set parent [file dirname $current_path]
        navigate_to $parent
    }
}

proc go_home {} {
    navigate_to $::env(HOME)
}

proc address_bar_go {} {
    set path [.address_bar get]

    if {[file exists $path]} {
        if {[file isdirectory $path]} {
            navigate_to $path
        } else {
            .status configure -text [_ "Error: Not a directory"]
        }
    } else {
        .status configure -text [_ "Error: Path does not exist"]
    }
}

# Item selection & Drag operations
proc file_list_press {x y X Y} {
    set pos [.file_list index @$x,$y]
    set line [lindex [split $pos .] 0]
    set idx [expr {$line - 1}]

    .file_list tag remove sel 1.0 end

    if {$idx >= 0 && $idx < [llength $::current_files]} {
        set ::selected_idx $idx
        set ::drag_source_idx $idx
        .file_list tag add sel "$line.0" "$line.end + 1 char"

        set item [lindex $::current_files $idx]
        set name [dict get $item name]
        if {$name ne ".."} {
            set full_path [file join $::current_path $name]
            if {[file exists $full_path]} {
                set mod_time [clock format [file mtime $full_path] -format "%Y-%m-%d %H:%M"]
                set size [format_size [file size $full_path]]
                set msg [format [_ "Name: %s | Size: %s | Modified: %s"] $name $size $mod_time]
                .status configure -text $msg
            }
        }
    } else {
        set ::selected_idx -1
        set ::drag_source_idx -1
    }

    update_button_states
}

proc file_list_drag {x y X Y} {
    if {$::drag_source_idx == -1} return

    set item [lindex $::current_files $::drag_source_idx]
    set name [dict get $item name]
    if {$name eq ".."} return

    if {!$::drag_active} {
        set ::drag_active 1
        toplevel .drag_win -bg [dict get $::colors bg_dark]
        wm overrideredirect .drag_win 1
        label .drag_win.lbl -text [format [_ "Moving %s"] $name] -bg [dict get $::colors accent] \
            -fg white -font "TkDefaultFont 8 bold" -padx 6 -pady 2
        pack .drag_win.lbl
    }

    if {[winfo exists .drag_win]} {
        wm geometry .drag_win "+[expr {$X + 12}]+[expr {$Y + 12}]"
    }
}

proc file_list_release {x y} {
    if {$::drag_active} {
        set ::drag_active 0
        if {[winfo exists .drag_win]} { destroy .drag_win }

        set pos [.file_list index @$x,$y]
        set line [lindex [split $pos .] 0]
        set target_idx [expr {$line - 1}]

        if {$target_idx >= 0 && $target_idx < [llength $::current_files] && $target_idx != $::drag_source_idx} {
            set src_item [lindex $::current_files $::drag_source_idx]
            set target_item [lindex $::current_files $target_idx]

            set src_name [dict get $src_item name]
            set target_name [dict get $target_item name]
            set target_type [dict get $target_item type]

            if {$target_name eq ".."} {
                set dest_dir [file dirname $::current_path]
            } elseif {$target_type eq [_ "Folder"] || $target_type eq [_ "Directory"]} {
                set dest_dir [file join $::current_path $target_name]
            } else {
                set dest_dir ""
            }

            if {$dest_dir ne ""} {
                set src_path [file join $::current_path $src_name]
                set target_path [file join $dest_dir $src_name]

                if {[catch {file rename -force $src_path $target_path} err]} {
                    if {[catch {exec sudo mv $src_path $target_path} sudo_err]} {
                        .status configure -text [format [_ "Move failed: %s"] $sudo_err]
                        return
                    }
                }
                .status configure -text [format [_ "Moved %s to %s"] $src_name $target_name]
                update_file_list
            }
        }
    }
    set ::drag_source_idx -1
}

proc file_list_double_click {x y} {
    set pos [.file_list index @$x,$y]
    set line [lindex [split $pos .] 0]
    set idx [expr {$line - 1}]

    if {$idx >= 0 && $idx < [llength $::current_files]} {
        set item [lindex $::current_files $idx]
        set name [dict get $item name]

        if {$name eq ".."} {
            go_up
            return
        }

        set full_path [file join $::current_path $name]
        if {[file isdirectory $full_path]} {
            navigate_to $full_path
        } else {
            .status configure -text [format [_ "Selected: %s (%s)"] $name [format_size [file size $full_path]]]
        }
    }
}

# Action Handlers: Copy, Paste, Delete
proc do_copy {} {
    if {$::selected_idx == -1} return
    set item [lindex $::current_files $::selected_idx]
    set name [dict get $item name]
    if {$name eq ".."} return

    set ::clipboard_path [file join $::current_path $name]
    .status configure -text [format [_ "Copied %s to clipboard"] $name]
    update_button_states
}

proc do_paste {} {
    if {$::clipboard_path eq "" || ![file exists $::clipboard_path]} {
        .status configure -text [_ "Clipboard is empty or file no longer exists"]
        return
    }

    set name [file tail $::clipboard_path]
    set dest [file join $::current_path $name]

    .status configure -text [_ "Pasting..."]
    update

    if {[catch {file copy -force $::clipboard_path $dest} err]} {
        if {[catch {exec sudo cp -r $::clipboard_path $dest} sudo_err]} {
            .status configure -text [format [_ "Paste failed: %s"] $sudo_err]
            return
        }
    }
    .status configure -text [format [_ "Pasted %s"] $name]
    update_file_list
}

proc do_delete {} {
    if {$::selected_idx == -1} return
    set item [lindex $::current_files $::selected_idx]
    set name [dict get $item name]
    if {$name eq ".."} return

    set target [file join $::current_path $name]

    if {[catch {file delete -force $target} err]} {
        if {[catch {exec sudo rm -rf $target} sudo_err]} {
            .status configure -text [format [_ "Delete failed: %s"] $sudo_err]
            return
        }
    }

    .status configure -text [format [_ "Deleted %s"] $name]
    update_file_list
}

# Dialog: Create File / Directory
proc open_create_dialog {} {
    set dlg [toplevel .create_dlg -bg [dict get $::colors bg_dark]]
    wm title $dlg [_ "Create Item"]
    wm geometry $dlg "320x180"
    wm resizable $dlg 0 0

    label $dlg.lbl_type -text [_ "Type:"] -bg [dict get $::colors bg_dark] \
        -fg [dict get $::colors text_primary] -font "TkDefaultFont 9 bold"
    pack $dlg.lbl_type -anchor w -padx 15 -pady {12 2}

    set ::create_type "file"
    frame $dlg.types -bg [dict get $::colors bg_dark]
    radiobutton $dlg.types.file -text [_ "File"] -variable ::create_type -value "file" \
        -bg [dict get $::colors bg_dark] -fg [dict get $::colors text_primary] \
        -selectcolor [dict get $::colors bg_entry] -activebackground [dict get $::colors bg_dark] \
        -activeforeground [dict get $::colors text_primary]
    radiobutton $dlg.types.dir -text [_ "Directory"] -variable ::create_type -value "dir" \
        -bg [dict get $::colors bg_dark] -fg [dict get $::colors text_primary] \
        -selectcolor [dict get $::colors bg_entry] -activebackground [dict get $::colors bg_dark] \
        -activeforeground [dict get $::colors text_primary]
    pack $dlg.types.file $dlg.types.dir -side left -padx 10
    pack $dlg.types -anchor w -padx 15

    label $dlg.lbl_name -text [_ "Name:"] -bg [dict get $::colors bg_dark] \
        -fg [dict get $::colors text_primary] -font "TkDefaultFont 9 bold"
    pack $dlg.lbl_name -anchor w -padx 15 -pady {10 2}

    entry $dlg.ent_name -bg [dict get $::colors bg_entry] -fg [dict get $::colors text_primary] \
        -insertbackground [dict get $::colors text_primary] -relief flat -bd 4
    pack $dlg.ent_name -fill x -padx 15
    focus $dlg.ent_name

    frame $dlg.btns -bg [dict get $::colors bg_dark]
    button $dlg.btns.ok -text [_ "Create"] -bg [dict get $::colors accent] \
        -activebackground [dict get $::colors accent_hover] -fg white \
        -relief flat -bd 0 -padx 10 -pady 3 \
        -command "run_create $dlg"
    button $dlg.btns.cancel -text [_ "Cancel"] -bg [dict get $::colors bg_sidebar] \
        -activebackground [dict get $::colors bg_main] -fg white \
        -relief flat -bd 0 -padx 10 -pady 3 \
        -command "destroy $dlg"

    pack $dlg.btns.cancel $dlg.btns.ok -side right -padx 5
    pack $dlg.btns -fill x -padx 15 -pady 12

    bind $dlg <Return> "run_create $dlg"
}

proc run_create {dlg} {
    set name [$dlg.ent_name get]
    if {$name eq ""} return

    set target [file join $::current_path $name]

    if {$::create_type eq "dir"} {
        if {[catch {file mkdir $target} err]} {
            if {[catch {exec sudo mkdir -p $target} sudo_err]} {
                .status configure -text [format [_ "Create directory failed: %s"] $sudo_err]
                destroy $dlg
                return
            }
        }
    } else {
        if {[catch {
            set fd [open $target w]
            close $fd
        } err]} {
            if {[catch {exec sudo touch $target} sudo_err]} {
                .status configure -text [format [_ "Create file failed: %s"] $sudo_err]
                destroy $dlg
                return
            }
        }
    }

    destroy $dlg
    .status configure -text [format [_ "Created %s"] $name]
    update_file_list
}

# Dialog: Execute SH
proc open_exec_sh_dialog {} {
    set dlg [toplevel .exec_dlg -bg [dict get $::colors bg_dark]]
    wm title $dlg [_ "Execute SH Command"]
    wm geometry $dlg "400x160"
    wm resizable $dlg 0 0

    label $dlg.lbl -text [_ "Shell Command:"] -bg [dict get $::colors bg_dark] \
        -fg [dict get $::colors text_primary] -font "TkDefaultFont 9 bold"
    pack $dlg.lbl -anchor w -padx 15 -pady {12 2}

    entry $dlg.cmd -bg [dict get $::colors bg_entry] -fg [dict get $::colors text_primary] \
        -insertbackground [dict get $::colors text_primary] -relief flat -bd 4
    pack $dlg.cmd -fill x -padx 15
    focus $dlg.cmd

    set ::use_sudo 0
    checkbutton $dlg.sudo -text [_ "Run as sudo"] -variable ::use_sudo \
        -bg [dict get $::colors bg_dark] -fg [dict get $::colors text_primary] \
        -selectcolor [dict get $::colors bg_entry] -activebackground [dict get $::colors bg_dark] \
        -activeforeground [dict get $::colors text_primary]
    pack $dlg.sudo -anchor w -padx 15 -pady 8

    frame $dlg.btns -bg [dict get $::colors bg_dark]
    button $dlg.btns.run -text [_ "Execute"] -bg [dict get $::colors accent] \
        -activebackground [dict get $::colors accent_hover] -fg white \
        -relief flat -bd 0 -padx 10 -pady 3 \
        -command "run_exec_sh $dlg"
    button $dlg.btns.cancel -text [_ "Cancel"] -bg [dict get $::colors bg_sidebar] \
        -activebackground [dict get $::colors bg_main] -fg white \
        -relief flat -bd 0 -padx 10 -pady 3 \
        -command "destroy $dlg"

    pack $dlg.btns.cancel $dlg.btns.run -side right -padx 5
    pack $dlg.btns -fill x -padx 15 -pady 5

    bind $dlg <Return> "run_exec_sh $dlg"
}

proc run_exec_sh {dlg} {
    set cmd [$dlg.cmd get]
    if {$cmd eq ""} return

    set run_cmd ""
    if {$::use_sudo} {
        set run_cmd "cd [list $::current_path] && sudo sh -c [list $cmd]"
    } else {
        set run_cmd "cd [list $::current_path] && sh -c [list $cmd]"
    }

    destroy $dlg
    .status configure -text [format [_ "Executing: %s..."] $cmd]
    update

    if {[catch {exec {*}$run_cmd} res]} {
        .status configure -text [format [_ "Command Error: %s"] $res]
    } else {
        .status configure -text [_ "Execution completed successfully"]
    }

    update_file_list
}

update_file_list

wm protocol . WM_DELETE_WINDOW {
    exit 0
}

focus .file_list
