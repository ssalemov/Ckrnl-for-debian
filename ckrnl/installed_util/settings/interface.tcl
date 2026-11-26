#!/usr/bin/env tclsh
package require Tk

proc find_strings_file {script_dir lang} {
    set candidates {}
    lappend candidates [file join $script_dir "${lang}.strings"]
    foreach {locale prefix} {
        "C"           "C"
        "en_US.UTF-8" "US"
        "kk_KZ.UTF-8" "KZ"
        "ru_RU.UTF-8" "RU"
    } {
        if {$locale eq $lang} {
            lappend candidates [file join $script_dir "${prefix}.strings"]
        }
    }
    if {[regexp {^([a-zA-Z]+)} $lang -> base]} {
        foreach try [list $base [string tolower $base] [string toupper $base]] {
            lappend candidates [file join $script_dir "${try}.strings"]
        }
    }
    foreach c $candidates {
        if {[file readable $c]} { return $c }
    }
    return ""
}

proc load_translations {} {
    encoding system utf-8
    set langfile "/ckrnl/data/lang/currentlang"
    if {![file readable $langfile]} { return }
    set fp [open $langfile r]
    set lang [string trim [read $fp]]
    close $fp
    if {$lang eq ""} { return }
    set script_dir [file dirname [info script]]
    set strings_file [find_strings_file $script_dir $lang]
    if {$strings_file eq ""} { return }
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

wm title . [_ "Settings"]
wm geometry . "800x560"
wm minsize . 720 480

set ::colors {
    bg_main        "#383c4a"
    bg_dark        "#21252b"
    bg_sidebar     "#2f343f"
    bg_entry       "#272a34"
    bg_disabled    "#2e323e"
    fg_disabled    "#5c6370"
    text_primary   "#d3dae3"
    text_secondary "#8d95a1"
    border_color   "#1f2229"
    accent         "#5294e2"
    accent_hover   "#4084d6"
    danger         "#e06c75"
    danger_hover   "#be5046"
}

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
    dict set ::colors bg_main        $c1
    dict set ::colors bg_dark        [shade $c1 -0.10]
    dict set ::colors bg_sidebar     [shade $c1 -0.05]
    dict set ::colors bg_entry       [shade $c1 -0.02]
    dict set ::colors bg_disabled    [mix_colors $c1 $c2 0.18]
    dict set ::colors fg_disabled    [mix_colors $c1 $c2 0.45]
    dict set ::colors text_primary   $c2
    dict set ::colors text_secondary [mix_colors $c1 $c2 0.65]
    dict set ::colors border_color   [shade $c1 -0.18]
    dict set ::colors accent         $c3
    dict set ::colors accent_hover   [shade $c3 -0.15]
    dict set ::colors danger         "#e06c75"
    dict set ::colors danger_hover   "#be5046"
    puts "Theme loaded: $theme_name  ($c1 / $c2 / $c3)"
}

load_theme

proc col {name} { dict get $::colors $name }

proc set_status {msg} {
    if {[winfo exists .status]} { .status configure -text $msg }
}

proc format_size {bytes} {
    if {$bytes < 1024}            { return "${bytes}B" }
    if {$bytes < 1048576}         { return [format "%.1f KB" [expr {$bytes / 1024.0}]] }
    if {$bytes < 1073741824}      { return [format "%.1f MB" [expr {$bytes / 1048576.0}]] }
    return [format "%.1f GB" [expr {$bytes / 1073741824.0}]]
}

proc have {cmd} { expr {[auto_execok $cmd] ne ""} }

proc sbutton {w text cmd {kind primary} {state normal}} {
    set bg  [col accent]
    set abg [col accent_hover]
    if {$kind eq "danger"} { set bg [col danger];  set abg [col danger_hover] }
    if {$kind eq "ghost"}  { set bg [col bg_sidebar]; set abg [col bg_main] }
    button $w -text $text -command $cmd -state $state -cursor hand2 \
        -relief flat -bd 0 -font "TkDefaultFont 9 bold" -padx 10 -pady 4 \
        -bg $bg -activebackground $abg -fg white -activeforeground white \
        -disabledforeground [col fg_disabled]
    return $w
}

proc sentry {w {value ""}} {
    entry $w -font "TkDefaultFont 9" -bg [col bg_entry] -fg [col text_primary] \
        -insertbackground [col text_primary] -relief flat -bd 3 \
        -highlightthickness 1 -highlightbackground [col border_color] \
        -highlightcolor [col accent] \
        -disabledbackground [col bg_disabled] -disabledforeground [col fg_disabled]
    if {$value ne ""} { $w insert 0 $value }
    return $w
}

proc slistbox {w {height 8}} {
    listbox $w -height $height -bg [col bg_entry] -fg [col text_primary] \
        -font "TkFixedFont 9" -relief flat -bd 0 -highlightthickness 0 \
        -selectbackground [col accent] -selectforeground "#ffffff" \
        -activestyle none -exportselection 0
    return $w
}

proc sscroll {w cmd} {
    scrollbar $w -command $cmd -orient vertical \
        -bg [col bg_sidebar] -troughcolor [col bg_dark] \
        -activebackground [col accent] -relief flat -bd 0 -width 10
    return $w
}

proc page_header {parent title sub} {
    label $parent.h_title -text $title -anchor w -bg [col bg_main] \
        -fg [col text_primary] -font "TkDefaultFont 14 bold"
    label $parent.h_sub -text $sub -anchor w -bg [col bg_main] \
        -fg [col text_secondary] -font "TkDefaultFont 9"
    frame $parent.h_sep -height 1 -bg [col border_color]
    pack $parent.h_title -anchor w
    pack $parent.h_sub   -anchor w -pady {0 6}
    pack $parent.h_sep   -fill x -pady {0 10}
}

set ::current_page ""

proc make_nav_item {key title sub} {
    set f [frame .sidebar.nav_$key -bg [col bg_sidebar] -cursor hand2]
    pack $f -fill x -padx 6 -pady 2

    frame $f.bar -bg [col bg_sidebar] -width 3
    pack $f.bar -side left -fill y

    frame $f.txt -bg [col bg_sidebar]
    pack $f.txt -side left -fill x -expand true -padx 8 -pady 5

    label $f.txt.title -text $title -anchor w -bg [col bg_sidebar] \
        -fg [col text_primary] -font "TkDefaultFont 10 bold"
    label $f.txt.sub -text $sub -anchor w -bg [col bg_sidebar] \
        -fg [col text_secondary] -font "TkDefaultFont 8" -wraplength 160 \
        -justify left
    pack $f.txt.title -fill x
    pack $f.txt.sub   -fill x

    foreach w [list $f $f.bar $f.txt $f.txt.title $f.txt.sub] {
        bind $w <Enter>    [list nav_hover $key 1]
        bind $w <Leave>    [list nav_hover $key 0]
        bind $w <Button-1> [list show_page $key]
    }
}

proc nav_hover {key on} {
    if {$key eq $::current_page} return
    set bg [col bg_sidebar]
    if {$on} { set bg [col bg_main] }
    set f .sidebar.nav_$key
    foreach w [list $f $f.bar $f.txt $f.txt.title $f.txt.sub] { $w configure -bg $bg }
}

proc nav_keys {} {
    set keys {time language utilities wallpaper themes screen about}
    if {$::dev_revealed} { lappend keys dev }
    return $keys
}

proc highlight_nav {key} {
    foreach k [nav_keys] {
        set f   .sidebar.nav_$k
        set sel [expr {$k eq $key}]
        set bg  [col bg_sidebar]
        if {$sel} { set bg [col bg_main] }
        foreach w [list $f $f.bar $f.txt $f.txt.title $f.txt.sub] { $w configure -bg $bg }
        if {$sel} { $f.bar configure -bg [col accent] } else { $f.bar configure -bg $bg }
    }
}

proc show_page {key} {
    set ::current_page $key
    highlight_nav $key
    foreach k [nav_keys] {
        catch {pack forget .content.page_$k}
    }
    pack .content.page_$key -fill both -expand true -padx 14 -pady 12
    switch -- $key {
        time      { time_page_shown }
        language  { lang_page_shown }
        utilities { util_page_shown }
        wallpaper { wp_page_shown }
        themes    { themes_page_shown }
        screen    { screen_page_shown }
        about     { set_status [_ "About Control OC"] }
        dev       { dev_page_shown }
    }
}

set ::tz_loaded 0

proc time_page_shown {} {
    load_timezones
    set_status [_ "Set the system clock and timezone"]
}

proc time_tick {} {
    set now [clock seconds]
    if {[winfo exists .header.clock]} {
        .header.clock configure -text [clock format $now -format "%Y-%m-%d  %H:%M:%S"]
    }
    if {[winfo exists .content.page_time.clock]} {
        .content.page_time.clock configure -text [clock format $now -format "%H:%M:%S"]
        .content.page_time.date  configure -text [clock format $now -format "%A, %d %B %Y"]
    }
    if {[winfo exists .content.page_time.row.e1]} {
        if {[.content.page_time.row.e1 get] eq ""} {
            .content.page_time.row.e1 insert 0 [clock format $now -format "%Y-%m-%d"]
            .content.page_time.row.e2 insert 0 [clock format $now -format "%H:%M:%S"]
        }
    }
    after 1000 time_tick
}

proc current_tz {} {
    if {[info exists ::env(TZ)] && $::env(TZ) ne ""} { return $::env(TZ) }
    foreach f {/etc/timezone /etc/sysconfig/timezone} {
        if {[file readable $f]} {
            catch {
                set fp [open $f r]; set tz [string trim [read $fp]]; close $fp
                if {$tz ne ""} { return $tz }
            }
        }
    }
    catch {
        set link [exec readlink /etc/localtime]
        if {[regexp {zoneinfo/(.+)$} $link -> tz]} { return $tz }
    }
    return "UTC"
}

proc load_timezones {} {
    if {$::tz_loaded} return
    set ::tz_loaded 1
    set zones {}
    if {[file exists /usr/share/zoneinfo/zone.tab]} {
        if {![catch {open /usr/share/zoneinfo/zone.tab r} fp]} {
            set data [read $fp]; close $fp
            foreach line [split $data "\n"] {
                set line [string trim $line]
                if {$line eq "" || [string index $line 0] eq "#"} continue
                set parts [split $line "\t"]
                if {[llength $parts] >= 3} { lappend zones [lindex $parts 2] }
            }
        }
    }
    if {[llength $zones] == 0 && [file isdirectory /usr/share/zoneinfo]} {
        foreach region {Africa America Antarctica Asia Atlantic Australia Europe Indian Pacific} {
            set rdir "/usr/share/zoneinfo/$region"
            if {![file isdirectory $rdir]} continue
            foreach f [lsort [glob -nocomplain -directory $rdir *]] {
                if {[file isfile $f]} { lappend zones "$region/[file tail $f]" }
            }
        }
    }
    if {[llength $zones] == 0} {
        set zones {UTC Europe/London Europe/Berlin Europe/Moscow Asia/Almaty \
                   Asia/Tokyo Asia/Shanghai America/New_York America/Los_Angeles}
    }
    set lb .content.page_time.tzbox.list
    $lb delete 0 end
    $lb insert end {*}[lsort -unique $zones]
    .content.page_time.tzbtns.cur configure -text [format [_ "Current: %s"] [current_tz]]
    if {![file exists /usr/share/zoneinfo]} {
        set_status [_ "Install 'tzdata' extension to enable timezone switching"]
    }
}

proc apply_time {} {
    set d [string trim [.content.page_time.row.e1 get]]
    set t [string trim [.content.page_time.row.e2 get]]
    if {$d eq "" || $t eq ""} { set_status [_ "Fill in both date and time"]; return }
    if {![catch {exec sudo date -s "$d $t"} err]} {
        set_status [format [_ "Clock set to %s %s"] $d $t]
        time_tick
        return
    }
    if {[regexp {^(\d{4})-(\d{2})-(\d{2})$} $d -> y mo dy] &&
        [regexp {^(\d{2}):(\d{2}):(\d{2})$} $t -> H M S]} {
        set bb "${mo}${dy}${H}${M}${y}.${S}"
        if {![catch {exec sudo date -s $bb} err2]} {
            set_status [_ "Clock set (busybox format)"]
            time_tick
            return
        }
    }
    set_status [format [_ "Failed to set time: %s"] $err]
}

proc sync_ntp {} {
    set tried {}
    set ok 0
    foreach spec {
        {ntpd -q -n -p pool.ntp.org}
        {ntpd -q -p pool.ntp.org}
        {rdate -s pool.ntp.org}
        {ntpdate -u pool.ntp.org}
    } {
        set bin [lindex $spec 0]
        if {![have $bin]} { lappend tried "$bin (not installed)"; continue }
        if {![catch {exec sudo {*}$spec} err]} { set ok 1; break }
        lappend tried "$bin failed"
    }
    if {$ok} {
        set_status [_ "Clock synchronised via NTP"]
        time_tick
    } else {
        set_status [format [_ "NTP unavailable: %s"] [join $tried {, }]]
    }
}

proc set_rtc {} {
    catch { exec sudo mkdir -p /var/lib/hwclock }
    set ok  0
    set err ""
    set used ""
    foreach spec {
        {hwclock -w}
        {hwclock --systohc}
        {busybox hwclock -w}
        {busybox hwclock --systohc}
    } {
        set bin [lindex $spec 0]
        if {![have $bin]} continue
        if {![catch {exec sudo {*}$spec} e]} {
            set ok   1
            set used [join $spec " "]
            break
        }
        set err $e
    }
    if {$ok} {
        set_status [format [_ "System time written to RTC (%s)"] $used]
    } else {
        if {$err eq ""} {
            set_status [_ "hwclock not found - install 'util-linux' or use busybox hwclock"]
        } else {
            set_status [format [_ "Failed to write RTC: %s"] $err]
        }
    }
}

proc apply_timezone {} {
    set lb .content.page_time.tzbox.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} { set_status [_ "Select a timezone first"]; return }
    set tz [$lb get [lindex $sel 0]]
    set zi "/usr/share/zoneinfo/$tz"
    if {![file exists $zi]} {
        set_status [format [_ "Missing %s - install the 'tzdata' extension"] $zi]
        return
    }
    if {[catch {exec sudo cp $zi /etc/localtime} err]} {
        set_status [format [_ "Failed to copy zoneinfo: %s"] $err]
        return
    }
    catch {
        set fp [open /tmp/tz.new w]; puts $fp $tz; close $fp
        exec sudo cp /tmp/tz.new /etc/timezone
        file delete /tmp/tz.new
    }
    set ::env(TZ) $tz
    .content.page_time.tzbtns.cur configure -text [format [_ "Current: %s"] $tz]
    set_status [format [_ "Timezone set to %s"] $tz]
}

proc screen_page_shown {} {
    refresh_screen
    set_status [_ "Change the display resolution"]
}

proc refresh_screen {} {
    set lb .content.page_screen.modes.list
    if {![winfo exists $lb]} return
    $lb delete 0 end
    if {![have xrandr]} {
        .content.page_screen.cur configure -text [_ "Current: xrandr not installed"]
        set_status [_ "Install the 'xrandr' extension to change resolution"]
        return
    }
    set out ""
    if {[catch {exec sh -c "xrandr"} out]} {
        .content.page_screen.cur configure -text [_ "Current: xrandr failed"]
        set_status [format [_ "xrandr error: %s"] $out]
        return
    }
    set modes {}
    set current [_ "unknown"]
    foreach line [split $out "\n"] {
        if {[regexp {^\s+(\d+x\d+)\s+} $line -> r]} {
            lappend modes $r
            if {[string first "*" $line] >= 0} { set current $r }
        }
    }
    set modes [lsort -unique $modes]
    if {[llength $modes] > 0} {
        $lb insert end {*}$modes
    }
    .content.page_screen.cur configure -text [format [_ "Current: %s"] $current]
    if {$current ne "unknown"} {
        set idx [lsearch -exact $modes $current]
        if {$idx >= 0} { $lb selection set $idx; $lb see $idx }
    }
    set_status [format [_ "Found %s available resolutions"] [llength $modes]]
}

proc screen_sync {} {
    if {![have xrandr]} {
        set_status [_ "xrandr not installed"]
        return
    }
    if {[catch {exec sh -c "xrandr --output default --auto"} err]} {
        set_status [format [_ "Sync failed: %s"] $err]
        return
    }
    set_status [_ "Synced to screen's preferred resolution"]
    refresh_screen
}

proc screen_set {} {
    set lb .content.page_screen.modes.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} {
        set_status [_ "Select a resolution first"]
        return
    }
    set res [$lb get [lindex $sel 0]]
    if {![regexp {^(\d+)x(\d+)$} $res -> w h]} {
        set_status [format [_ "Invalid resolution: %s"] $res]
        return
    }
    set answer [tk_messageBox -icon warning -type yesno -default no \
        -title [_ "Change resolution"] \
        -message [_ "Changing resolution will restart System UI and close all the windows to work properly.\n\nContinue?"]]
    if {$answer ne "yes"} {
        set_status [_ "Resolution change cancelled"]
        return
    }
    set script "/tmp/controloc_screen.sh"
    if {[catch {
        set fp [open $script w]
        puts $fp "#!/bin/sh"
        puts $fp "sleep 1"
        puts $fp "xrandr --output default --mode ${w}x${h}"
        puts $fp "wish /ckrnl/data/systemui/systemui-desktop.tcl"
        close $fp
        exec chmod +x $script
    } err]} {
        set_status [format [_ "Failed to prepare launcher: %s"] $err]
        return
    }
    set_status [format [_ "Applying %sx%s... closing settings"] $w $h]
    update
    catch {exec sh -c "nohup $script > /dev/null 2>&1 &"}
    after 300 { exit 0 }
}

set ::sys_langs {
    {"English" "en_US.UTF-8" "US"}
    {"Russian" "ru_RU.UTF-8" "RU"}
    {"Kazakh"  "kk_KZ.UTF-8" "KZ"}
}

set ::kb_layouts {
    {"us" "English"}
    {"ru" "Russian"}
    {"kz" "Kazakh"}
}

set ::kb_mode_map {
    "Alt+Shift"   "grp:alt_shift_toggle"
    "Ctrl+Shift"  "grp:ctrl_shift_toggle"
    "Win+Space"   "grp:win_space_toggle"
    "Alt+Space"   "grp:alt_space_toggle"
    "Shift+Space" "grp:shift_space_toggle"
    "Caps Lock"   "grp:caps_toggle"
}
set ::kb_switch_mode "Alt+Shift"

proc lang_page_shown {} {
    load_kb_layouts
    load_sys_langs
    set_status [_ "Set the system language and keyboard layout"]
}

proc load_sys_langs {} {
    set lb .content.page_language.body.right.box.list
    if {[llength [$lb get 0 end]] > 0} return

    foreach pair $::sys_langs {
        $lb insert end [lindex $pair 0]
    }

    set cur_short "US"
    set langfile "/ckrnl/data/lang/currentlang"
    if {[file readable $langfile]} {
        catch {
            set fp [open $langfile r]
            set cur_short [string trim [read $fp]]; close $fp
        }
    }

    set idx 0
    foreach pair $::sys_langs {
        if {[lindex $pair 2] eq $cur_short || [lindex $pair 1] eq $cur_short} {
            $lb selection set $idx
            .content.page_language.body.right.btns.cur configure \
                -text [format [_ "Current: %s"] [lindex $pair 0]]
            return
        }
        incr idx
    }
    $lb selection set 0
    .content.page_language.body.right.btns.cur configure \
        -text [format [_ "Current: %s"] [lindex [lindex $::sys_langs 0] 0]]
}

proc load_kb_layouts {} {
    set lb .content.page_language.body.left.box.list
    if {[llength [$lb get 0 end]] > 0} return

    foreach pair $::kb_layouts {
        $lb insert end [lindex $pair 1]
    }

    set cur_code "us"
    if {[have setxkbmap]} {
        catch {
            if {![catch {exec setxkbmap -query} out]} {
                if {[regexp {layout:\s+(\S+)} $out -> l]} { set cur_code $l }
            }
        }
    }

    set active_codes [split $cur_code ","]
    set idx 0
    set selected_names {}
    foreach pair $::kb_layouts {
        if {[lsearch -exact $active_codes [lindex $pair 0]] >= 0} {
            $lb selection set $idx
            lappend selected_names [lindex $pair 1]
        }
        incr idx
    }
    
    if {[llength $selected_names] == 0} {
        $lb selection set 0
        set selected_names [list [lindex [lindex $::kb_layouts 0] 1]]
    }
    
    .content.page_language.body.left.btns.cur configure \
        -text [format [_ "Current: %s"] "[join $selected_names {, }] ($::kb_switch_mode)"]
}

proc apply_system_language {} {
    set lb .content.page_language.body.right.box.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} { set_status [_ "Select a language first"]; return }
    set label [$lb get [lindex $sel 0]]

    set loc ""
    set short_code ""
    foreach pair $::sys_langs {
        if {[lindex $pair 0] eq $label} {
            set loc [lindex $pair 1]
            set short_code [lindex $pair 2]
            break
        }
    }
    if {$loc eq ""} { set_status [_ "Unknown language"]; return }

    set langdir  "/ckrnl/data/lang"
    set langfile "$langdir/currentlang"
    if {![file isdirectory $langdir]} { catch { file mkdir $langdir } }

    if {[catch {
        set fp [open $langfile w]
        puts -nonewline $fp $short_code
        close $fp
    } err]} {
        catch {
            set fp [open /tmp/currentlang.new w]
            puts -nonewline $fp $short_code
            close $fp
            exec sudo mkdir -p $langdir
            exec sudo cp /tmp/currentlang.new $langfile
            file delete /tmp/currentlang.new
        } err2
    }

    catch {
        set fp [open /tmp/locale.new w]
        puts $fp "LANG=$loc"
        close $fp
        exec sudo cp /tmp/locale.new /etc/sysconfig/locale
        file delete /tmp/locale.new
    }

    catch {
        if {[have localedef]} {
            exec sudo localedef -i $loc -f UTF-8 $loc
        }
    }

    .content.page_language.body.right.btns.cur configure \
        -text [format [_ "Current: %s"] $label]
    set_status [format [_ "Language set to %s. Restarting UI..."] $label]
    update

    set script "/tmp/controloc_lang.sh"
    if {[catch {
        set fp [open $script w]
        puts $fp "#!/bin/sh"
        puts $fp "sleep 1"
        puts $fp "wish /ckrnl/data/systemui/systemui-desktop.tcl"
        close $fp
        exec chmod +x $script
    } err]} {
        set_status [format [_ "Failed to prepare launcher: %s"] $err]
        return
    }

    restart_systemui
    catch { exec sh -c "nohup $script > /dev/null 2>&1 &" }
    after 300 { exit 0 }
}

proc restart_systemui {} {
    catch { exec pkill -f "systemui-desktop.tcl" }
}

proc apply_keyboard {} {
    set lb .content.page_language.body.left.box.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} { set_status [_ "Select at least one layout"]; return }
    if {[llength $sel] > 3} { set_status [_ "Maximum 3 layouts can be selected"]; return }

    set codes {}
    set names {}
    foreach i $sel {
        set label [$lb get $i]
        foreach pair $::kb_layouts {
            if {[lindex $pair 1] eq $label} {
                lappend codes [lindex $pair 0]
                lappend names $label
                break
            }
        }
    }
    
    set layouts_str [join $codes ","]
    set names_str [join $names ", "]

    set mode_label $::kb_switch_mode
    set mode_opt   [dict get $::kb_mode_map $mode_label]

    if {![have setxkbmap]} {
        set_status [_ "setxkbmap not installed"]
        return
    }

    set option_ok 1
    if {[catch {exec setxkbmap -layout $layouts_str -option $mode_opt} err]} {
        set option_ok 0
        if {[catch {exec setxkbmap -layout $layouts_str} err2]} {
            set_status [format [_ "Failed: %s"] $err]
            return
        }
    }

    .content.page_language.body.left.btns.cur configure \
        -text [format [_ "Current: %s"] "$names_str ($mode_label)"]
    if {$option_ok} {
        set_status [format [_ "Layouts: %s, switch: %s"] $names_str $mode_label]
    } else {
        set_status [format [_ "Layouts: %s (switch option '%s' not supported)"] $names_str $mode_label]
    }
}

set ::util_paths    {}
set ::util_filtered {}
set ::util_loaded   0

proc util_page_shown {} {
    if {!$::util_loaded} {
        set ::util_loaded 1
        refresh_utilities
    }
}

proc refresh_utilities {} {
    set paths {}
    set seen [dict create]
    foreach dir {/usr/local/bin /usr/local/sbin /usr/bin /usr/sbin /bin /sbin} {
        if {![file isdirectory $dir]} continue
        foreach f [lsort [glob -nocomplain -directory $dir *]] {
            if {[file isdirectory $f]} continue
            set name [file tail $f]
            if {[dict exists $seen $name]} continue
            dict set seen $name 1
            lappend paths $f
        }
    }
    set ::util_paths $paths
    filter_utilities
    set_status [format [_ "Found %s utilities"] [llength $paths]]
}

proc filter_utilities {} {
    set lb  .content.page_utilities.listbox.list
    set pat [string trim [.content.page_utilities.top.search get]]
    $lb delete 0 end
    set shown {}
    foreach p $::util_paths {
        set name [file tail $p]
        if {$pat ne "" && ![string match -nocase "*$pat*" $name]} continue
        lappend shown $p
        if {[llength $shown] > 4000} break
    }
    set ::util_filtered $shown
    set names {}
    foreach p $shown { lappend names [file tail $p] }
    if {[llength $names] > 0} { $lb insert end {*}$names }
    .content.page_utilities.bottom.info configure -text [format [_ "%s items"] [llength $shown]]
}

proc util_show_details {} {
    set lb  .content.page_utilities.listbox.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} return
    set path [lindex $::util_filtered [lindex $sel 0]]
    if {$path eq ""} return
    set size "?" ; catch { set size [format_size [file size $path]] }
    set date "?" ; catch { set date [clock format [file mtime $path] -format "%Y-%m-%d %H:%M"] }
    .content.page_utilities.bottom.info configure -text "$path   |   $size   |   $date"
}

proc delete_utility {} {
    set lb  .content.page_utilities.listbox.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} { set_status [_ "Select a utility to delete"]; return }
    set path [lindex $::util_filtered [lindex $sel 0]]
    set name [file tail $path]
    set answer [tk_messageBox -icon warning -type yesno -default no \
        -title [_ "Delete utility"] \
        -message [format [_ "Delete \"%s\"?\n\n%s\n\nThis cannot be undone."] $name $path]]
    if {$answer ne "yes"} { set_status [_ "Delete cancelled"]; return }
    if {[catch {file delete -force $path} err]} {
        if {[catch {exec sudo rm -f $path} e2]} {
            set_status [format [_ "Delete failed: %s"] $e2]; return
        }
    }
    set_status [format [_ "Deleted %s"] $name]
    refresh_utilities
}

set ::wall_backend ""

proc wp_page_shown {} {
    wp_refresh_library
    set_status [_ "Choose an image and apply it as wallpaper"]
}

proc wp_refresh_library {} {
    set lb .content.page_wallpaper.lib.list
    if {![winfo exists $lb]} return
    $lb delete 0 end
    set dir "/ckrnl/data/wallpaper"
    set files {}
    if {[file isdirectory $dir]} {
        foreach f [lsort [glob -nocomplain -directory $dir \
                            *.png *.jpg *.jpeg *.bmp *.gif *.webp]] {
            if {[file isfile $f]} { lappend files [file tail $f] }
        }
    }
    if {[llength $files] > 0} {
        $lb insert end {*}$files
    }
    catch {
        .content.page_wallpaper.liblbl configure \
            -text [format [_ "Library (%s): %s files"] $dir [llength $files]]
    }
}

proc wp_pick_from_library {} {
    set lb .content.page_wallpaper.lib.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} return
    set name [$lb get [lindex $sel 0]]
    set path [file join "/ckrnl/data/wallpaper" $name]
    if {![file exists $path]} return
    .content.page_wallpaper.row.ent delete 0 end
    .content.page_wallpaper.row.ent insert 0 $path
}

proc detect_backends {} {
    set found {}
    foreach b {feh xwallpaper nitrogen hsetroot swaybg xsetbg} {
        if {[have $b]} { lappend found $b }
    }
    return $found
}

proc build_backend_list {} {
    set f .content.page_wallpaper.backends
    foreach w [winfo children $f] { destroy $w }
    set found [detect_backends]
    if {[llength $found] == 0} {
        label $f.none -text [_ "No wallpaper backend. Install 'feh' extension."] \
            -bg [col bg_main] -fg [col danger] -font "TkDefaultFont 9"
        pack $f.none -side left
        set ::wall_backend ""
        return
    }
    set ::wall_backend [lindex $found 0]
    foreach b $found {
        radiobutton $f.rb_$b -text $b -variable ::wall_backend -value $b \
            -bg [col bg_main] -fg [col text_primary] \
            -selectcolor [col bg_entry] -activebackground [col bg_main] \
            -activeforeground [col text_primary] -font "TkDefaultFont 9" \
            -highlightthickness 0
        pack $f.rb_$b -side left -padx 6
    }
}

proc wp_browse {} {
    set types {{"Images" {.png .jpg .jpeg .bmp .gif .webp .tif .tiff}} {"All files" *}}
    set start "/ckrnl/data/wallpaper"
    if {![file isdirectory $start]} { set start [pwd] }
    set file [tk_getOpenFile -filetypes $types \
        -title [_ "Select wallpaper"] -initialdir $start]
    if {$file eq ""} return
    .content.page_wallpaper.row.ent delete 0 end
    .content.page_wallpaper.row.ent insert 0 $file
}

proc apply_wallpaper {} {
    set path [string trim [.content.page_wallpaper.row.ent get]]
    if {$path eq "" || ![file exists $path]} { set_status [_ "File not found"]; return }
    if {$::wall_backend eq ""} { set_status [_ "No wallpaper backend available"]; return }
    set cmd {}
    switch -- $::wall_backend {
        feh        { set cmd [list feh --bg-fill $path] }
        xwallpaper { set cmd [list xwallpaper --zoom $path] }
        nitrogen   { set cmd [list nitrogen --set-scaled --save $path] }
        hsetroot   { set cmd [list hsetroot -fill $path] }
        swaybg     { set cmd [list swaybg -i $path -m fill] }
        xsetbg     { set cmd [list xsetbg -fullscreen $path] }
    }
    if {$cmd eq ""} { set_status [_ "Unsupported backend"]; return }
    if {[catch {exec {*}$cmd > /dev/null 2>&1 &} err]} {
        set_status [format [_ "Failed: %s"] $err]
        return
    }

    # --- rotate wallpaper1.png in library ---
    set libdir "/ckrnl/data/wallpaper"
    set target [file join $libdir "wallpaper1.png"]
    catch { file mkdir $libdir }

    set same 0
    catch {
        if {[file normalize $path] eq [file normalize $target]} { set same 1 }
    }
    if {!$same} {
        if {[file exists $target]} {
            set ts [clock format [clock seconds] -format "%Y%m%d_%H%M%S"]
            set backup [file join $libdir "wallpaper_$ts.png"]
            set n 1
            while {[file exists $backup]} {
                set backup [file join $libdir "wallpaper_${ts}_${n}.png"]
                incr n
            }
            if {[catch { file rename -force $target $backup } e]} {
                catch { file delete -force $target }
            }
        }
        catch { file copy -force $path $target }
    }
    wp_refresh_library
    set_status [format [_ "Wallpaper applied with %s"] $::wall_backend]
}

proc themes_page_shown {} {
    load_themes
    set_status [_ "Choose and apply a theme"]
}

proc load_themes {} {
    set lb .content.page_themes.listbox.list
    if {![winfo exists $lb]} return
    $lb delete 0 end
    set theme_root "/ckrnl/data/onetheme"
    set themes_dir [file join $theme_root "themes"]
    set themes {}
    if {[file isdirectory $themes_dir]} {
        foreach f [lsort [glob -nocomplain -directory $themes_dir -type d *]] {
            lappend themes [file tail $f]
        }
    }
    if {[llength $themes] > 0} {
        $lb insert end {*}$themes
    }
    set cur_theme [read_first_line [file join $theme_root "current"]]
    if {$cur_theme eq ""} { set cur_theme [_ "unknown"] }
    .content.page_themes.cur configure -text [format [_ "Current: %s"] $cur_theme]
    if {$cur_theme ne [_ "unknown"]} {
        set idx [lsearch -exact $themes $cur_theme]
        if {$idx >= 0} {
            $lb selection set $idx
            $lb see $idx
        }
    }
    if {[llength $themes] == 0} {
        set_status [_ "No themes found in /ckrnl/data/onetheme/themes"]
    }
}

proc apply_theme {} {
    set lb .content.page_themes.listbox.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} { set_status [_ "Select a theme first"]; return }
    set theme [$lb get [lindex $sel 0]]
    set theme_root "/ckrnl/data/onetheme"
    set theme_dir [file join $theme_root "themes" $theme]
    if {![file isdirectory $theme_dir]} {
        set_status [format [_ "Theme directory not found: %s"] $theme]
        return
    }
    set current_file [file join $theme_root "current"]
    set parent [file dirname $current_file]
    if {![file isdirectory $parent]} { catch { file mkdir $parent } }

    set wrote 0
    if {![catch {
        set fp [open $current_file w]
        puts -nonewline $fp $theme
        close $fp
    }]} {
        set wrote 1
    } else {
        if {![catch {
            set tmp "/tmp/onetheme_current.new"
            set fp [open $tmp w]
            puts -nonewline $fp $theme
            close $fp
            exec sudo mkdir -p $parent
            exec sudo cp $tmp $current_file
            file delete $tmp
        }]} { set wrote 1 }
    }
    if {!$wrote} {
        set_status [_ "Failed to write current theme file"]
        return
    }

    .content.page_themes.cur configure -text [format [_ "Current: %s"] $theme]
    set_status [format [_ "Applying theme %s..."] $theme]
    update
    if {[catch {exec sh settheme.sh > /dev/null 2>&1 &} err]} {
        set_status [format [_ "Theme saved, but settheme.sh failed: %s"] $err]
    } else {
        set_status [format [_ "Theme set to %s"] $theme]
    }
}

proc sys_info {key} {
    switch -- $key {
        os     { if {[catch {exec uname -s} r]} { set r "?" }; return $r }
        kernel { if {[catch {exec uname -r} r]} { set r "?" }; return $r }
        arch   { if {[catch {exec uname -m} r]} { set r "?" }; return $r }
        host   { if {[catch {exec uname -n} r]} { set r "?" }; return $r }
        user   { return [expr {[info exists ::env(USER)] ? $::env(USER) : "?"}] }
        home   { return [expr {[info exists ::env(HOME)] ? $::env(HOME) : "?"}] }
        tcl    { return [info patchlevel] }
        tk     { return $::tk_version }
    }
    return "?"
}

set ::egg_count 0
set ::egg_last  0

proc about_tap {} {
    set now [clock milliseconds]
    if {$now - $::egg_last > 1500} { set ::egg_count 0 }
    set ::egg_last $now
    incr ::egg_count
    switch -- $::egg_count {
        1 { set_status "…" }
        2 { set_status "… …" }
        3 { set_status "… … …" }
        4 { set_status [_ "Almost there…"] }
        5 {
            set ::egg_count 0
            run_easter_egg
        }
    }
}

proc run_easter_egg {} {
    set candidates {}
    foreach dir [list [pwd] "/usr/local/bin" "/usr/bin" "/opt" \
                      [expr {[info exists ::env(HOME)] ? $::env(HOME) : ""}]] {
        if {$dir eq ""} continue
        set p [file join $dir "easteregg001.sh"]
        if {[file exists $p]} { lappend candidates $p }
    }
    set onpath [auto_execok easteregg001.sh]
    if {$onpath ne ""} { lappend candidates $onpath }
    if {[llength $candidates] == 0} {
        set_status [_ "Easter egg: easteregg001.sh not found"]
        return
    }
    set script [lindex $candidates 0]
    if {[catch {exec sh $script > /dev/null 2>&1 &} err]} {
        set_status [format [_ "Easter egg failed: %s"] $err]
    } else {
        set_status [_ "🥚 Easter egg unlocked!"]
    }
}

set ::dev_revealed   0
set ::dev_tap_count  0
set ::dev_tap_last   0
set ::srp_enabled 0
set ::srp_known   0

proc dev_header_tap {} {
    if {$::dev_revealed} return
    set now [clock milliseconds]
    if {$now - $::dev_tap_last > 2000} { set ::dev_tap_count 0 }
    set ::dev_tap_last $now
    incr ::dev_tap_count
    switch -- $::dev_tap_count {
        3 { set_status "…" }
        5 { set_status "… …" }
        6 { set_status [_ "One more…"] }
        7 {
            reveal_dev_options
            set ::dev_tap_count 0
        }
    }
}

proc reveal_dev_options {} {
    if {$::dev_revealed} return
    set ::dev_revealed 1
    make_nav_item dev [_ "Dev options"] [_ "Developer tools"]
    set_status [_ "Developer options unlocked"]
}

proc srp_socket_send {action} {
    if {![file exists "/tmp/ckrnl.sock"]} { return "error: socket file missing" }
    if {[catch {exec /ckrnl/bin/ckrnl_client $action 2>@1} resp]} {
        return "error: $resp"
    }
    return [string trim $resp]
}

proc srp_query_state {} {
    if {[catch {set resp [srp_socket_send "status"]}]} { return "" }
    return [string trim [string tolower $resp]]
}

proc draw_toggle_state {c on} {
    $c delete all
    set w 48; set h 26
    set pad 3
    if {$on} {
        set tc [col accent]
    } else {
        set tc [col bg_disabled]
    }
    $c create oval 0 0 $h $h -fill $tc -outline $tc
    $c create oval [expr {$w-$h}] 0 $w $h -fill $tc -outline $tc
    $c create rectangle [expr {$h/2}] 0 [expr {$w-$h/2}] $h -fill $tc -outline $tc
    if {$on} {
        $c create oval [expr {$w-$h+$pad}] $pad [expr {$w-$pad}] [expr {$h-$pad}] \
            -fill "#ffffff" -outline ""
    } else {
        $c create oval $pad $pad [expr {$h-$pad}] [expr {$h-$pad}] \
            -fill "#ffffff" -outline ""
    }
}

proc srp_refresh_ui {} {
    if {![winfo exists .content.page_dev.body.tgl]} return
    set resp [srp_query_state]
    if {[string match "error:*" $resp]} {
        .content.page_dev.body.status configure -text [format [_ "State: %s"] $resp] -fg [col danger]
        draw_toggle_state .content.page_dev.body.tgl $::srp_enabled
        return
    }
    if {[string match "*enabl*" $resp] || $resp in {1 on true yes}} {
        set ::srp_enabled 1
        set ::srp_known   1
        .content.page_dev.body.status configure -text [_ "State: enabled"] -fg [col text_primary]
    } elseif {[string match "*disabl*" $resp] || $resp in {0 off false no}} {
        set ::srp_enabled 0
        set ::srp_known   1
        .content.page_dev.body.status configure -text [_ "State: disabled"] -fg [col text_primary]
    } else {
        .content.page_dev.body.status configure -text [format [_ "State: %s"] $resp] -fg [col text_secondary]
    }
    draw_toggle_state .content.page_dev.body.tgl $::srp_enabled
}

proc srp_toggle {} {
    set new_state [expr {!$::srp_enabled}]
    set action    [expr {$new_state ? "enable" : "reset"}]
    if {$new_state == 1} {
        set answer [tk_messageBox -icon warning -type yesno -default no \
            -title [_ "Enable Secure Root Permission"] \
            -message [_ "WARNING!\n\nEnabling SRP will WIPE all data in /srp/data and reset installed apps to factory defaults.\n\nAre you absolutely sure you want to proceed?"]]
        if {$answer ne "yes"} {
            set_status [_ "SRP enable cancelled by user"]
            srp_refresh_ui
            return
        }
    }
    set resp [srp_socket_send $action]
    if {[string match "error:*" $resp] || $resp eq "error"} {
        set_status [format [_ "SRP failed: %s"] $resp]
        srp_refresh_ui
        return
    }
    set ::srp_enabled $new_state
    draw_toggle_state .content.page_dev.body.tgl $::srp_enabled
    if {$new_state} {
        .content.page_dev.body.status configure -text [_ "State: enabled"]  -fg [col text_primary]
        set_status [_ "SRP enabled. /srp/data has been wiped."]
    } else {
        .content.page_dev.body.status configure -text [_ "State: disabled"] -fg [col text_primary]
        set_status [_ "SRP disabled."]
    }
    set reboot_ans [tk_messageBox -icon question -type yesno -default yes \
        -title [_ "Reboot Required"] \
        -message [_ "Factory reset complete. The system needs to reboot for changes to take effect.\n\nReboot now?"]]
    if {$reboot_ans eq "yes"} {
        set_status [_ "Rebooting system..."]
        update
        catch {exec sudo reboot > /dev/null 2>&1 &}
        after 1000 { exit 0 }
    } else {
        set_status [_ "Changes saved. Please reboot manually later."]
    }
}

proc dev_page_shown {} {
    srp_refresh_ui
    set_status [_ "Developer options"]
}

. configure -bg [col bg_main]

frame .header -bg [col bg_dark] -height 44
pack .header -side top -fill x
pack propagate .header 0

label .header.app -text "Control OC" -bg [col bg_dark] -fg [col text_primary] \
    -font "TkDefaultFont 12 bold"
pack .header.app -side left -padx 14
bind .header.app <Button-1> { dev_header_tap }

label .header.tag -text [_ "system settings"] -bg [col bg_dark] -fg [col text_secondary] \
    -font "TkDefaultFont 8"
pack .header.tag -side left -padx 2

label .header.clock -text "" -bg [col bg_dark] -fg [col text_secondary] \
    -font "TkFixedFont 9"
pack .header.clock -side right -padx 14

frame .status_bar -bg [col bg_dark] -height 22
pack .status_bar -side bottom -fill x
pack propagate .status_bar 0

label .status -text [_ "Ready"] -bg [col bg_dark] -fg [col text_secondary] \
    -font "TkDefaultFont 8" -anchor w -justify left
pack .status -fill both -expand true -padx 10 -pady 2

frame .main -bg [col bg_main]
pack .main -side top -fill both -expand true

frame .sidebar -bg [col bg_sidebar] -width 210
pack .sidebar -in .main -side left -fill y
pack propagate .sidebar 0

label .sidebar.lbl -text [_ "SETTINGS"] -bg [col bg_sidebar] -fg [col text_secondary] \
    -font "TkDefaultFont 8 bold" -anchor w
pack .sidebar.lbl -fill x -padx 14 -pady {12 6}

foreach {key title sub} [list \
    time      [_ "Time"]      [_ "Set time"] \
    language  [_ "Language"]  [_ "Set language"] \
    utilities [_ "Utilities"] [_ "Browse Utilities, delete utilities"] \
    wallpaper [_ "Wallpaper"] [_ "Set wallpaper"] \
    themes    [_ "Themes"]    [_ "Choose and apply theme"] \
    screen    [_ "Screen"]    [_ "Change resolution"] \
    about     [_ "About"]     [_ "Version of Control OC"] \
] {
    make_nav_item $key $title $sub
}

frame .content -bg [col bg_main]
pack .content -in .main -side right -fill both -expand true

frame .content.page_time -bg [col bg_main]
page_header .content.page_time [_ "Time"] [_ "Set time"]

frame .content.page_time.card -bg [col bg_sidebar]
pack .content.page_time.card -fill x

label .content.page_time.clock -text "--:--:--" -bg [col bg_sidebar] \
    -fg [col text_primary] -font "TkFixedFont 22 bold"
pack .content.page_time.clock -pady {10 0}

label .content.page_time.date -text "" -bg [col bg_sidebar] \
    -fg [col text_secondary] -font "TkDefaultFont 10"
pack .content.page_time.date -pady {0 10}

label .content.page_time.lbl1 -text [_ "Set manually"] -anchor w -bg [col bg_main] \
    -fg [col text_primary] -font "TkDefaultFont 10 bold"
pack .content.page_time.lbl1 -fill x -pady {10 4}

frame .content.page_time.row -bg [col bg_main]
pack .content.page_time.row -fill x

label .content.page_time.row.l1 -text [_ "Date:"] -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9"
sentry .content.page_time.row.e1
label .content.page_time.row.l2 -text [_ "Time:"] -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9"
sentry .content.page_time.row.e2

pack .content.page_time.row.l1 -side left
pack .content.page_time.row.e1 -side left -padx {4 12} -ipady 2
pack .content.page_time.row.l2 -side left
pack .content.page_time.row.e2 -side left -padx 4 -ipady 2

frame .content.page_time.btns -bg [col bg_main]
pack .content.page_time.btns -fill x -pady 8
sbutton .content.page_time.btns.apply [_ "Apply Time"]         apply_time
sbutton .content.page_time.btns.ntp   [_ "Sync with NTP"]      sync_ntp ghost
sbutton .content.page_time.btns.rtc   [_ "Set time into RTC"]  set_rtc  ghost
pack .content.page_time.btns.apply -side left
pack .content.page_time.btns.ntp   -side left -padx 8
pack .content.page_time.btns.rtc   -side left -padx 8

label .content.page_time.lbl2 -text [_ "Timezone"] -anchor w -bg [col bg_main] \
    -fg [col text_primary] -font "TkDefaultFont 10 bold"
pack .content.page_time.lbl2 -fill x -pady {2 4}

frame .content.page_time.tzbox -bg [col bg_main]
pack .content.page_time.tzbox -fill both -expand true

slistbox .content.page_time.tzbox.list 8
sscroll  .content.page_time.tzbox.sb ".content.page_time.tzbox.list yview"
.content.page_time.tzbox.list configure -yscrollcommand ".content.page_time.tzbox.sb set"
pack .content.page_time.tzbox.sb   -side right -fill y
pack .content.page_time.tzbox.list -side left  -fill both -expand true

frame .content.page_time.tzbtns -bg [col bg_main]
pack .content.page_time.tzbtns -fill x -pady 8
sbutton .content.page_time.tzbtns.apply [_ "Apply Timezone"] apply_timezone
label .content.page_time.tzbtns.cur -text [_ "Current: ?"] -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9"
pack .content.page_time.tzbtns.apply -side left
pack .content.page_time.tzbtns.cur   -side left -padx 12

frame .content.page_screen -bg [col bg_main]
page_header .content.page_screen [_ "Screen"] [_ "Change resolution"]

label .content.page_screen.cur -text [_ "Current: ?"] -bg [col bg_main] \
    -fg [col text_primary] -font "TkDefaultFont 11 bold" -anchor w
pack .content.page_screen.cur -fill x -pady {0 10}

frame .content.page_screen.btns_top -bg [col bg_main]
pack .content.page_screen.btns_top -fill x -pady {0 6}
sbutton .content.page_screen.btns_top.sync [_ "Sync with screen resolution"] screen_sync
pack .content.page_screen.btns_top.sync -side left

label .content.page_screen.lbl_modes -text [_ "Available resolutions:"] -anchor w \
    -bg [col bg_main] -fg [col text_primary] -font "TkDefaultFont 10 bold"
pack .content.page_screen.lbl_modes -fill x -pady {6 4}

frame .content.page_screen.modes -bg [col bg_main]
pack .content.page_screen.modes -fill both -expand true

slistbox .content.page_screen.modes.list 10
sscroll  .content.page_screen.modes.sb ".content.page_screen.modes.list yview"
.content.page_screen.modes.list configure -yscrollcommand ".content.page_screen.modes.sb set"
pack .content.page_screen.modes.sb   -side right -fill y
pack .content.page_screen.modes.list -side left  -fill both -expand true

frame .content.page_screen.btns_bottom -bg [col bg_main]
pack .content.page_screen.btns_bottom -fill x -pady 10
sbutton .content.page_screen.btns_bottom.set [_ "Set"] screen_set
pack .content.page_screen.btns_bottom.set -side left

frame .content.page_language -bg [col bg_main]
page_header .content.page_language [_ "Language"] [_ "Set language"]

frame .content.page_language.body -bg [col bg_main]
pack .content.page_language.body -fill both -expand true

grid columnconfigure .content.page_language.body 0 -weight 1 -uniform a
grid columnconfigure .content.page_language.body 1 -weight 1 -uniform a
grid rowconfigure .content.page_language.body 0 -weight 1

frame .content.page_language.body.left -bg [col bg_sidebar]
grid .content.page_language.body.left -row 0 -column 0 -sticky nsew -padx {0 4}

label .content.page_language.body.left.t -text [_ "Keyboard layout"] \
    -bg [col bg_sidebar] -fg [col text_primary] -font "TkDefaultFont 10 bold" -anchor w
pack .content.page_language.body.left.t -fill x -padx 10 -pady {10 6}

frame .content.page_language.body.left.box -bg [col bg_sidebar]
pack .content.page_language.body.left.box -fill both -expand true -padx 10

slistbox .content.page_language.body.left.box.list 8
.content.page_language.body.left.box.list configure -selectmode multiple
sscroll  .content.page_language.body.left.box.sb ".content.page_language.body.left.box.list yview"
.content.page_language.body.left.box.list configure \
    -yscrollcommand ".content.page_language.body.left.box.sb set"
pack .content.page_language.body.left.box.sb   -side right -fill y
pack .content.page_language.body.left.box.list -side left  -fill both -expand true

frame .content.page_language.body.left.modebox -bg [col bg_sidebar]
pack .content.page_language.body.left.modebox -fill x -padx 10 -pady {8 0}

label .content.page_language.body.left.modebox.lbl \
    -text [_ "Switch mode:"] -bg [col bg_sidebar] -fg [col text_secondary] \
    -font "TkDefaultFont 9" -anchor w
pack .content.page_language.body.left.modebox.lbl -side left

tk_optionMenu .content.page_language.body.left.modebox.opt ::kb_switch_mode \
    "Alt+Shift" "Ctrl+Shift" "Win+Space" "Alt+Space" "Shift+Space" "Caps Lock"
.content.page_language.body.left.modebox.opt configure \
    -bg [col bg_entry] -fg [col text_primary] \
    -activebackground [col accent] -activeforeground white \
    -highlightthickness 1 -highlightbackground [col border_color] \
    -relief flat -bd 0 -font "TkDefaultFont 9" -cursor hand2
pack .content.page_language.body.left.modebox.opt -side left -padx 8

frame .content.page_language.body.left.btns -bg [col bg_sidebar]
pack .content.page_language.body.left.btns -fill x -padx 10 -pady 10
sbutton .content.page_language.body.left.btns.apply [_ "Apply layout"] apply_keyboard
label .content.page_language.body.left.btns.cur -text [_ "Current: ?"] \
    -bg [col bg_sidebar] -fg [col text_secondary] -font "TkDefaultFont 9" -anchor w -wraplength 200 -justify left
pack .content.page_language.body.left.btns.apply -side left
pack .content.page_language.body.left.btns.cur   -side left -padx 10

frame .content.page_language.body.right -bg [col bg_sidebar]
grid .content.page_language.body.right -row 0 -column 1 -sticky nsew -padx {4 0}

label .content.page_language.body.right.t -text [_ "System language"] \
    -bg [col bg_sidebar] -fg [col text_primary] -font "TkDefaultFont 10 bold" -anchor w
pack .content.page_language.body.right.t -fill x -padx 10 -pady {10 6}

frame .content.page_language.body.right.box -bg [col bg_sidebar]
pack .content.page_language.body.right.box -fill both -expand true -padx 10

slistbox .content.page_language.body.right.box.list 8
sscroll  .content.page_language.body.right.box.sb ".content.page_language.body.right.box.list yview"
.content.page_language.body.right.box.list configure \
    -yscrollcommand ".content.page_language.body.right.box.sb set"
pack .content.page_language.body.right.box.sb   -side right -fill y
pack .content.page_language.body.right.box.list -side left  -fill both -expand true

frame .content.page_language.body.right.btns -bg [col bg_sidebar]
pack .content.page_language.body.right.btns -fill x -padx 10 -pady 10
sbutton .content.page_language.body.right.btns.apply [_ "Apply language"] apply_system_language
label .content.page_language.body.right.btns.cur -text [_ "Current: ?"] \
    -bg [col bg_sidebar] -fg [col text_secondary] -font "TkDefaultFont 9" -anchor w -wraplength 200 -justify left
pack .content.page_language.body.right.btns.apply -side left
pack .content.page_language.body.right.btns.cur   -side left -padx 10

frame .content.page_utilities -bg [col bg_main]
page_header .content.page_utilities [_ "Utilities"] [_ "Browse Utilities, delete utilities"]

frame .content.page_utilities.top -bg [col bg_main]
pack .content.page_utilities.top -fill x

label .content.page_utilities.top.lbl -text [_ "Search:"] -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9"
sentry .content.page_utilities.top.search
sbutton .content.page_utilities.top.refresh [_ "Refresh"] refresh_utilities ghost

pack .content.page_utilities.top.lbl     -side left
pack .content.page_utilities.top.search  -side left -fill x -expand true -padx 8 -ipady 2
pack .content.page_utilities.top.refresh -side right
bind .content.page_utilities.top.search <KeyRelease> { filter_utilities }

frame .content.page_utilities.listbox -bg [col bg_main]
pack .content.page_utilities.listbox -fill both -expand true -pady 8

slistbox .content.page_utilities.listbox.list 12
sscroll  .content.page_utilities.listbox.sb ".content.page_utilities.listbox.list yview"
.content.page_utilities.listbox.list configure \
    -yscrollcommand ".content.page_utilities.listbox.sb set"
pack .content.page_utilities.listbox.sb   -side right -fill y
pack .content.page_utilities.listbox.list -side left  -fill both -expand true
bind .content.page_utilities.listbox.list <<ListboxSelect>> { util_show_details }

frame .content.page_utilities.bottom -bg [col bg_main]
pack .content.page_utilities.bottom -fill x

label .content.page_utilities.bottom.info -text [_ "0 items"] -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9" -anchor w
sbutton .content.page_utilities.bottom.del [_ "Delete Selected"] delete_utility danger

pack .content.page_utilities.bottom.del  -side right
pack .content.page_utilities.bottom.info -side left -fill x -expand true

frame .content.page_wallpaper -bg [col bg_main]
page_header .content.page_wallpaper [_ "Wallpaper"] [_ "Set wallpaper"]

frame .content.page_wallpaper.row -bg [col bg_main]
pack .content.page_wallpaper.row -fill x

label .content.page_wallpaper.row.lbl -text [_ "Image:"] -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9"
sentry .content.page_wallpaper.row.ent
sbutton .content.page_wallpaper.row.browse [_ "Browse..."] wp_browse ghost

pack .content.page_wallpaper.row.lbl    -side left
pack .content.page_wallpaper.row.ent    -side left -fill x -expand true -padx 8 -ipady 2
pack .content.page_wallpaper.row.browse -side right

label .content.page_wallpaper.liblbl -text [_ "Library (/ckrnl/data/wallpaper):"] \
    -bg [col bg_main] -fg [col text_secondary] -font "TkDefaultFont 9" -anchor w
pack .content.page_wallpaper.liblbl -fill x -pady {12 2}

frame .content.page_wallpaper.lib -bg [col bg_main]
pack .content.page_wallpaper.lib -fill both -expand true

slistbox .content.page_wallpaper.lib.list 10
sscroll  .content.page_wallpaper.lib.sb ".content.page_wallpaper.lib.list yview"
.content.page_wallpaper.lib.list configure \
    -yscrollcommand ".content.page_wallpaper.lib.sb set"
pack .content.page_wallpaper.lib.sb   -side right -fill y
pack .content.page_wallpaper.lib.list -side left  -fill both -expand true
bind .content.page_wallpaper.lib.list <<ListboxSelect>> { wp_pick_from_library }

frame .content.page_wallpaper.backends -bg [col bg_main]
pack .content.page_wallpaper.backends -fill x -pady {12 6}

sbutton .content.page_wallpaper.apply [_ "Apply Wallpaper"] apply_wallpaper
pack .content.page_wallpaper.apply -side left

frame .content.page_themes -bg [col bg_main]
page_header .content.page_themes [_ "Themes"] [_ "Choose and apply theme"]

label .content.page_themes.cur -text [_ "Current: ?"] -bg [col bg_main] \
    -fg [col text_primary] -font "TkDefaultFont 11 bold" -anchor w
pack .content.page_themes.cur -fill x -pady {0 10}

label .content.page_themes.lbl -text [_ "Available themes:"] -anchor w \
    -bg [col bg_main] -fg [col text_primary] -font "TkDefaultFont 10 bold"
pack .content.page_themes.lbl -fill x -pady {6 4}

frame .content.page_themes.listbox -bg [col bg_main]
pack .content.page_themes.listbox -fill both -expand true

slistbox .content.page_themes.listbox.list 12
sscroll  .content.page_themes.listbox.sb ".content.page_themes.listbox.list yview"
.content.page_themes.listbox.list configure \
    -yscrollcommand ".content.page_themes.listbox.sb set"
pack .content.page_themes.listbox.sb   -side right -fill y
pack .content.page_themes.listbox.list -side left  -fill both -expand true

frame .content.page_themes.btns -bg [col bg_main]
pack .content.page_themes.btns -fill x -pady 10
sbutton .content.page_themes.btns.apply   [_ "Apply Theme"] apply_theme
sbutton .content.page_themes.btns.refresh [_ "Refresh"]     load_themes ghost
pack .content.page_themes.btns.apply   -side left
pack .content.page_themes.btns.refresh -side left -padx 8

frame .content.page_about -bg [col bg_main]
page_header .content.page_about [_ "About"] [_ "Version of Control OC"]

frame .content.page_about.card -bg [col bg_sidebar]
pack .content.page_about.card -fill x

label .content.page_about.card.name -text "Control OC" -bg [col bg_sidebar] \
    -fg [col text_primary] -font "TkDefaultFont 16 bold" -anchor w
pack .content.page_about.card.name -fill x -padx 14 -pady {12 0}

label .content.page_about.card.ver -text [_ "Version 0.33"] -bg [col bg_sidebar] \
    -fg [col accent] -font "TkDefaultFont 10 bold" -anchor w
pack .content.page_about.card.ver -fill x -padx 14 -pady {2 6}

foreach w {
    .content.page_about.card.name
    .content.page_about.card.ver
} {
    bind $w <Button-1> { about_tap }
    $w configure -cursor hand2
}

label .content.page_about.card.desc -bg [col bg_sidebar] -fg [col text_secondary] \
    -font "TkDefaultFont 9" -justify left -wraplength 500 -anchor w \
    -text [_ "Your Control OC, your PC.\nManage everything."]
pack .content.page_about.card.desc -fill x -padx 14 -pady {0 10}

frame .content.page_about.card.sep -height 1 -bg [col border_color]
pack .content.page_about.card.sep -fill x -padx 14

frame .content.page_about.card.info -bg [col bg_sidebar]
pack .content.page_about.card.info -fill x -padx 14 -pady {6 12}

set about_rows [list \
    [list [_ "Application"]      "Control OC"] \
    [list [_ "Version"]          [_ "v0.33 Pre-release"]] \
    [list [_ "Operating system"] [sys_info os]] \
    [list [_ "Kernel"]           [sys_info kernel]] \
    [list [_ "Architecture"]     [sys_info arch]] \
    [list [_ "Hostname"]         [sys_info host]] \
    [list [_ "User"]             [sys_info user]] \
    [list [_ "Home directory"]   [sys_info home]] \
    [list [_ "Tcl / Tk"]         "[sys_info tcl] / [sys_info tk]"] \
]

set i 0
foreach r $about_rows {
    label .content.page_about.card.info.k$i -text "[lindex $r 0]:" -anchor w \
        -bg [col bg_sidebar] -fg [col text_secondary] -font "TkDefaultFont 9"
    label .content.page_about.card.info.v$i -text [lindex $r 1] -anchor w \
        -bg [col bg_sidebar] -fg [col text_primary] -font "TkDefaultFont 9"
    grid .content.page_about.card.info.k$i -row $i -column 0 -sticky w -padx {0 12} -pady 2
    grid .content.page_about.card.info.v$i -row $i -column 1 -sticky w -padx 0 -pady 2
    incr i
}

frame .content.page_dev -bg [col bg_main]
page_header .content.page_dev [_ "Dev options"] [_ "Developer tools"]

frame .content.page_dev.body -bg [col bg_sidebar]
pack .content.page_dev.body -fill x

label .content.page_dev.body.title -text [_ "Secure Root Permission (SRP)"] \
    -bg [col bg_sidebar] -fg [col text_primary] \
    -font "TkDefaultFont 10 bold" -anchor w
pack .content.page_dev.body.title -fill x -padx 12 -pady {12 2}

label .content.page_dev.body.desc -bg [col bg_sidebar] -fg [col text_secondary] \
    -font "TkDefaultFont 9" -anchor w -justify left -wraplength 560 \
    -text [_ "When enabled, root actions require explicit confirmation via the ckrnl daemon."]
pack .content.page_dev.body.desc -fill x -padx 12 -pady {0 10}

canvas .content.page_dev.body.tgl -width 48 -height 26 -bg [col bg_sidebar] \
    -highlightthickness 0 -bd 0 -cursor hand2
pack .content.page_dev.body.tgl -padx 12 -pady {0 6} -anchor w
draw_toggle_state .content.page_dev.body.tgl 0
bind .content.page_dev.body.tgl <Button-1> { srp_toggle }

label .content.page_dev.body.status -text [_ "State: unknown"] -bg [col bg_sidebar] \
    -fg [col text_secondary] -font "TkDefaultFont 9" -anchor w
pack .content.page_dev.body.status -fill x -padx 12 -pady {0 10}

frame .content.page_dev.actions -bg [col bg_main]
pack .content.page_dev.actions -fill x -pady 10
sbutton .content.page_dev.actions.refresh [_ "Refresh state"] srp_refresh_ui ghost
pack .content.page_dev.actions.refresh -side left

build_backend_list
show_page time
time_tick

wm protocol . WM_DELETE_WINDOW { exit 0 }
focus .
