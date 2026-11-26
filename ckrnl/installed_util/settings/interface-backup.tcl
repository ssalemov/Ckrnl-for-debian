#!/usr/bin/env tclsh
# ==============================================================
#  Control OC  -  TinyCore-friendly system settings panel
# ==============================================================
package require Tk

wm title . "Settings"
wm geometry . "800x560"
wm minsize . 720 480

# --------------------------------------------------------------
#  Theme (defaults used if no theme is installed)
# --------------------------------------------------------------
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

# ---- Theme loader (identical behaviour to Explorer) ----------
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
# --------------------------------------------------------------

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

# ==============================================================
#  Small UI helpers
# ==============================================================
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

# ==============================================================
#  Navigation
# ==============================================================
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

proc highlight_nav {key} {
    foreach k {time language utilities wallpaper screen about} {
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
    foreach k {time language utilities wallpaper screen about} {
        catch {pack forget .content.page_$k}
    }
    pack .content.page_$key -fill both -expand true -padx 14 -pady 12
    switch -- $key {
        time      { time_page_shown }
        language  { lang_page_shown }
        utilities { util_page_shown }
        wallpaper { wp_page_shown }
        screen    { screen_page_shown }
        about     { set_status "About Control OC" }
    }
}

# ==============================================================
#  TIME
# ==============================================================
set ::tz_loaded 0

proc time_page_shown {} {
    load_timezones
    set_status "Set the system clock and timezone"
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
    .content.page_time.tzbtns.cur configure -text "Current: [current_tz]"

    if {![file exists /usr/share/zoneinfo]} {
        set_status "Install 'tzdata' extension to enable timezone switching"
    }
}

proc apply_time {} {
    set d [string trim [.content.page_time.row.e1 get]]
    set t [string trim [.content.page_time.row.e2 get]]
    if {$d eq "" || $t eq ""} { set_status "Fill in both date and time"; return }

    if {![catch {exec sudo date -s "$d $t"} err]} {
        set_status "Clock set to $d $t"
        time_tick
        return
    }
    if {[regexp {^(\d{4})-(\d{2})-(\d{2})$} $d -> y mo dy] &&
        [regexp {^(\d{2}):(\d{2}):(\d{2})$} $t -> H M S]} {
        set bb "${mo}${dy}${H}${M}${y}.${S}"
        if {![catch {exec sudo date -s $bb} err2]} {
            set_status "Clock set (busybox format)"
            time_tick
            return
        }
    }
    set_status "Failed to set time: $err"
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
        set_status "Clock synchronised via NTP"
        time_tick
    } else {
        set_status "NTP unavailable: [join $tried {, }]"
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
        set_status "System time written to RTC  ($used)"
    } else {
        if {$err eq ""} {
            set_status "hwclock not found - install 'util-linux' or use busybox hwclock"
        } else {
            set_status "Failed to write RTC: $err"
        }
    }
}

proc apply_timezone {} {
    set lb .content.page_time.tzbox.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} { set_status "Select a timezone first"; return }
    set tz [$lb get [lindex $sel 0]]

    set zi "/usr/share/zoneinfo/$tz"
    if {![file exists $zi]} {
        set_status "Missing $zi - install the 'tzdata' extension"
        return
    }

    if {[catch {exec sudo cp $zi /etc/localtime} err]} {
        set_status "Failed to copy zoneinfo: $err"
        return
    }
    catch {
        set fp [open /tmp/tz.new w]; puts $fp $tz; close $fp
        exec sudo cp /tmp/tz.new /etc/timezone
        file delete /tmp/tz.new
    }
    set ::env(TZ) $tz
    .content.page_time.tzbtns.cur configure -text "Current: $tz"
    set_status "Timezone set to $tz"
}

# ==============================================================
#  SCREEN
# ==============================================================
proc screen_page_shown {} {
    refresh_screen
    set_status "Change the display resolution"
}

proc refresh_screen {} {
    set lb .content.page_screen.modes.list
    if {![winfo exists $lb]} return
    $lb delete 0 end

    if {![have xrandr]} {
        .content.page_screen.cur configure -text "Current: xrandr not installed"
        set_status "Install the 'xrandr' extension to change resolution"
        return
    }

    set out ""
    if {[catch {exec sh -c "xrandr"} out]} {
        .content.page_screen.cur configure -text "Current: xrandr failed"
        set_status "xrandr error: $out"
        return
    }

    set modes {}
    set current "unknown"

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

    .content.page_screen.cur configure -text "Current: $current"
    if {$current ne "unknown"} {
        set idx [lsearch -exact $modes $current]
        if {$idx >= 0} { $lb selection set $idx; $lb see $idx }
    }
    set_status "Found [llength $modes] available resolutions"
}

proc screen_sync {} {
    if {![have xrandr]} {
        set_status "xrandr not installed"
        return
    }
    if {[catch {exec sh -c "xrandr --output default --auto"} err]} {
        set_status "Sync failed: $err"
        return
    }
    set_status "Synced to screen's preferred resolution"
    refresh_screen
}

proc screen_set {} {
    set lb .content.page_screen.modes.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} {
        set_status "Select a resolution first"
        return
    }
    set res [$lb get [lindex $sel 0]]
    if {![regexp {^(\d+)x(\d+)$} $res -> w h]} {
        set_status "Invalid resolution: $res"
        return
    }

    set answer [tk_messageBox -icon warning -type yesno -default no \
        -title "Change resolution" \
        -message "Changing resolution will restart System UI and close all the windows to work properly.\n\nContinue?"]
    if {$answer ne "yes"} {
        set_status "Resolution change cancelled"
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
        set_status "Failed to prepare launcher: $err"
        return
    }

    set_status "Applying ${w}x${h}... closing settings"
    update
    catch {exec sh -c "nohup $script > /dev/null 2>&1 &"}
    after 300 { exit 0 }
}

# ==============================================================
#  LANGUAGE
# ==============================================================
set ::kb_layouts {
    {us "English (US)"} {ru "Russian"} {kz "Kazakh"}
}

proc lang_page_shown {} {
    load_locales
    load_keymaps
    set_status "Set the system language and keyboard layout"
}

proc load_locales {} {
    set lb .content.page_language.body.left.box.list
    if {[llength [$lb get 0 end]] > 0} return

    set locs {}
    if {[have locale]} {
        catch {
            foreach l [split [string trim [exec locale -a]] "\n"] {
                if {$l ne ""} { lappend locs $l }
            }
        }
    }
    if {[llength $locs] == 0} {
        set locs {C en_US.UTF-8 en_GB.UTF-8 de_DE.UTF-8 fr_FR.UTF-8 \
                  es_ES.UTF-8 it_IT.UTF-8 ru_RU.UTF-8 pl_PL.UTF-8 \
                  zh_CN.UTF-8 ja_JP.UTF-8 ko_KR.UTF-8}
    }
    $lb insert end {*}[lsort -unique $locs]

    set cur "?"
    if {[file readable /etc/sysconfig/locale]} {
        catch {
            set fp [open /etc/sysconfig/locale r]
            set data [read $fp]; close $fp
            if {[regexp {LANG=([^\s]+)} $data -> l]} { set cur $l }
        }
    }
    if {$cur eq "?" && [info exists ::env(LANG)]} { set cur $::env(LANG) }
    .content.page_language.body.left.btns.cur configure -text "Current: $cur"
}

proc load_keymaps {} {
    set lb .content.page_language.body.right.box.list
    if {[llength [$lb get 0 end]] > 0} return
    foreach pair $::kb_layouts {
        $lb insert end "[lindex $pair 0] - [lindex $pair 1]"
    }

    set cur ""
    if {[file readable /ckrnl/data/lang/currentlang]} {
        catch {
            set fp [open /ckrnl/data/lang/currentlang r]
            set cur [string trim [read $fp]]; close $fp
        }
    }
    set idx 0
    foreach pair $::kb_layouts {
        if {[string toupper [lindex $pair 0]] eq [string toupper $cur]} {
            $lb selection set $idx
            break
        }
        incr idx
    }
    if {[llength [$lb curselection]] == 0} { $lb selection set 0 }

    if {$cur ne ""} {
        .content.page_language.body.right.btns.cur configure -text "Current: [string toupper $cur]"
    }
}

proc apply_language {} {
    set lb .content.page_language.body.left.box.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} { set_status "Select a language first"; return }
    set loc [$lb get [lindex $sel 0]]

    if {[catch {
        set fp [open /tmp/locale.new w]
        puts $fp "LANG=$loc"
        close $fp
        exec sudo cp /tmp/locale.new /etc/sysconfig/locale
        file delete /tmp/locale.new
    } err]} {
        set_status "Failed: $err"
        return
    }
    .content.page_language.body.left.btns.cur configure -text "Current: $loc"
    set_status "Language set to $loc (log out / in to apply)"
}

proc restart_systemui {} {
    catch { exec pkill -f "systemui-desktop.tcl" }
}

proc apply_keyboard {} {
    set lb .content.page_language.body.right.box.list
    set sel [$lb curselection]
    if {[llength $sel] == 0} { set_status "Select a layout first"; return }

    set txt     [$lb get [lindex $sel 0]]
    set code    [string tolower [lindex [split $txt " "] 0]]
    set code_up [string toupper $code]

    set langdir  "/ckrnl/data/lang"
    set langfile "$langdir/currentlang"
    if {![file isdirectory $langdir]} {
        catch { file mkdir $langdir }
    }
    if {[catch {
        set fp [open $langfile w]
        puts -nonewline $fp $code_up
        close $fp
    } err]} {
        catch {
            set fp [open /tmp/currentlang.new w]
            puts -nonewline $fp $code_up
            close $fp
            exec sudo mkdir -p $langdir
            exec sudo cp /tmp/currentlang.new $langfile
            file delete /tmp/currentlang.new
        } err2
        if {![file readable $langfile]} {
            set_status "Failed to write $langfile: $err"
            return
        }
    }

    .content.page_language.body.right.btns.cur configure -text "Current: $code_up"
    set_status "Layout: $code_up  ->  saved. Restarting System UI..."
    update

    set script "/tmp/controloc_lang.sh"
    if {[catch {
        set fp [open $script w]
        puts $fp "#!/bin/sh"
        puts $fp "sleep 1"
        puts $fp "if command -v setxkbmap >/dev/null 2>&1; then"
        puts $fp "    setxkbmap $code 2>/dev/null || setxkbmap us 2>/dev/null || true"
        puts $fp "fi"
        puts $fp "wish /ckrnl/data/systemui/systemui-desktop.tcl"
        close $fp
        exec chmod +x $script
    } err]} {
        set_status "Failed to prepare launcher: $err"
        return
    }

    restart_systemui
    catch { exec sh -c "nohup $script > /dev/null 2>&1 &" }
    after 300 { exit 0 }
}

# ==============================================================
#  UTILITIES
# ==============================================================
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
    set_status "Found [llength $paths] utilities"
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
    .content.page_utilities.bottom.info configure -text "[llength $shown] items"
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
    if {[llength $sel] == 0} { set_status "Select a utility to delete"; return }
    set path [lindex $::util_filtered [lindex $sel 0]]
    set name [file tail $path]

    set answer [tk_messageBox -icon warning -type yesno -default no \
        -title "Delete utility" \
        -message "Delete \"$name\"?\n\n$path\n\nThis cannot be undone."]
    if {$answer ne "yes"} { set_status "Delete cancelled"; return }

    if {[catch {file delete -force $path} err]} {
        if {[catch {exec sudo rm -f $path} e2]} {
            set_status "Delete failed: $e2"; return
        }
    }
    set_status "Deleted $name"
    refresh_utilities
}

# ==============================================================
#  WALLPAPER
# ==============================================================
set ::wall_backend ""

proc wp_page_shown {} {
    wp_center
    set_status "Choose an image and apply it as wallpaper"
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
        label $f.none -text "No wallpaper backend. Install 'feh' extension." \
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
    set file [tk_getOpenFile -filetypes $types -title "Select wallpaper"]
    if {$file eq ""} return
    .content.page_wallpaper.row.ent delete 0 end
    .content.page_wallpaper.row.ent insert 0 $file
    wp_preview
}

proc wp_preview {} {
    set path [string trim [.content.page_wallpaper.row.ent get]]
    if {$path eq "" || ![file exists $path]} { set_status "File not found"; return }
    if {[catch {image create photo ::wp_src -file $path} err]} {
        set_status "Cannot load image: $err"; return
    }
    set iw [image width ::wp_src]
    set ih [image height ::wp_src]
    set sub 1
    while {[expr {$iw / $sub}] > 560 || [expr {$ih / $sub}] > 240} { incr sub }
    ::wp_disp copy ::wp_src -subsample $sub $sub
    image delete ::wp_src
    wp_center
    set_status "Preview: $path"
}

proc wp_center {} {
    set c .content.page_wallpaper.canvas
    if {![winfo exists $c]} return
    set cw [winfo width $c]; if {$cw < 20} { set cw 560 }
    set ch [winfo height $c]; if {$ch < 20} { set ch 220 }
    $c delete all
    $c create image [expr {$cw / 2}] [expr {$ch / 2}] -image ::wp_disp -anchor center
}

proc apply_wallpaper {} {
    set path [string trim [.content.page_wallpaper.row.ent get]]
    if {$path eq "" || ![file exists $path]} { set_status "File not found"; return }
    if {$::wall_backend eq ""} { set_status "No wallpaper backend available"; return }

    set cmd {}
    switch -- $::wall_backend {
        feh        { set cmd [list feh --bg-fill $path] }
        xwallpaper { set cmd [list xwallpaper --zoom $path] }
        nitrogen   { set cmd [list nitrogen --set-scaled --save $path] }
        hsetroot   { set cmd [list hsetroot -fill $path] }
        swaybg     { set cmd [list swaybg -i $path -m fill] }
        xsetbg     { set cmd [list xsetbg -fullscreen $path] }
    }
    if {$cmd eq ""} { set_status "Unsupported backend"; return }

    if {[catch {exec {*}$cmd > /dev/null 2>&1 &} err]} {
        set_status "Failed: $err"
    } else {
        set_status "Wallpaper applied with $::wall_backend"
    }
}

# ==============================================================
#  ABOUT
# ==============================================================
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
        4 { set_status "Almost there…" }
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
        set_status "Easter egg: easteregg001.sh not found"
        return
    }
    set script [lindex $candidates 0]

    if {[catch {exec sh $script > /dev/null 2>&1 &} err]} {
        set_status "Easter egg failed: $err"
    } else {
        set_status "🥚 Easter egg unlocked!"
    }
}

# ==============================================================
#  BUILD UI
# ==============================================================
. configure -bg [col bg_main]

frame .header -bg [col bg_dark] -height 44
pack .header -side top -fill x
pack propagate .header 0

label .header.app -text "Control OC" -bg [col bg_dark] -fg [col text_primary] \
    -font "TkDefaultFont 12 bold"
pack .header.app -side left -padx 14

label .header.tag -text "system settings" -bg [col bg_dark] -fg [col text_secondary] \
    -font "TkDefaultFont 8"
pack .header.tag -side left -padx 2

label .header.clock -text "" -bg [col bg_dark] -fg [col text_secondary] \
    -font "TkFixedFont 9"
pack .header.clock -side right -padx 14

frame .status_bar -bg [col bg_dark] -height 22
pack .status_bar -side bottom -fill x
pack propagate .status_bar 0

label .status -text "Ready" -bg [col bg_dark] -fg [col text_secondary] \
    -font "TkDefaultFont 8" -anchor w -justify left
pack .status -fill both -expand true -padx 10 -pady 2

frame .main -bg [col bg_main]
pack .main -side top -fill both -expand true

frame .sidebar -bg [col bg_sidebar] -width 210
pack .sidebar -in .main -side left -fill y
pack propagate .sidebar 0

label .sidebar.lbl -text "SETTINGS" -bg [col bg_sidebar] -fg [col text_secondary] \
    -font "TkDefaultFont 8 bold" -anchor w
pack .sidebar.lbl -fill x -padx 14 -pady {12 6}

foreach {key title sub} {
    time      "Time"      "Set time"
    language  "Language"  "Set language"
    utilities "Utilities" "Browse Utilities, delete utilities"
    wallpaper "Wallpaper" "Set wallpaper"
    screen    "Screen"    "Change resolution"
    about     "About"     "Version of Control OC"
} {
    make_nav_item $key $title $sub
}

frame .content -bg [col bg_main]
pack .content -in .main -side right -fill both -expand true

# ==============================================================
#  PAGE : TIME
# ==============================================================
frame .content.page_time -bg [col bg_main]
page_header .content.page_time "Time" "Set time"

frame .content.page_time.card -bg [col bg_sidebar]
pack .content.page_time.card -fill x

label .content.page_time.clock -text "--:--:--" -bg [col bg_sidebar] \
    -fg [col text_primary] -font "TkFixedFont 22 bold"
pack .content.page_time.clock -pady {10 0}

label .content.page_time.date -text "" -bg [col bg_sidebar] \
    -fg [col text_secondary] -font "TkDefaultFont 10"
pack .content.page_time.date -pady {0 10}

label .content.page_time.lbl1 -text "Set manually" -anchor w -bg [col bg_main] \
    -fg [col text_primary] -font "TkDefaultFont 10 bold"
pack .content.page_time.lbl1 -fill x -pady {10 4}

frame .content.page_time.row -bg [col bg_main]
pack .content.page_time.row -fill x

label .content.page_time.row.l1 -text "Date:" -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9"
sentry .content.page_time.row.e1
label .content.page_time.row.l2 -text "Time:" -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9"
sentry .content.page_time.row.e2

pack .content.page_time.row.l1 -side left
pack .content.page_time.row.e1 -side left -padx {4 12} -ipady 2
pack .content.page_time.row.l2 -side left
pack .content.page_time.row.e2 -side left -padx 4 -ipady 2

frame .content.page_time.btns -bg [col bg_main]
pack .content.page_time.btns -fill x -pady 8
sbutton .content.page_time.btns.apply "Apply Time"         apply_time
sbutton .content.page_time.btns.ntp   "Sync with NTP"      sync_ntp ghost
sbutton .content.page_time.btns.rtc   "Set time into RTC"  set_rtc  ghost
pack .content.page_time.btns.apply -side left
pack .content.page_time.btns.ntp   -side left -padx 8
pack .content.page_time.btns.rtc   -side left -padx 8

label .content.page_time.lbl2 -text "Timezone" -anchor w -bg [col bg_main] \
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
sbutton .content.page_time.tzbtns.apply "Apply Timezone" apply_timezone
label .content.page_time.tzbtns.cur -text "Current: ?" -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9"
pack .content.page_time.tzbtns.apply -side left
pack .content.page_time.tzbtns.cur   -side left -padx 12

# ==============================================================
#  PAGE : SCREEN
# ==============================================================
frame .content.page_screen -bg [col bg_main]
page_header .content.page_screen "Screen" "Change resolution"

label .content.page_screen.cur -text "Current: ?" -bg [col bg_main] \
    -fg [col text_primary] -font "TkDefaultFont 11 bold" -anchor w
pack .content.page_screen.cur -fill x -pady {0 10}

frame .content.page_screen.btns_top -bg [col bg_main]
pack .content.page_screen.btns_top -fill x -pady {0 6}
sbutton .content.page_screen.btns_top.sync "Sync with screen resolution" screen_sync
pack .content.page_screen.btns_top.sync -side left

label .content.page_screen.lbl_modes -text "Available resolutions:" -anchor w \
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
sbutton .content.page_screen.btns_bottom.set "Set" screen_set
pack .content.page_screen.btns_bottom.set -side left

# ==============================================================
#  PAGE : LANGUAGE
# ==============================================================
frame .content.page_language -bg [col bg_main]
page_header .content.page_language "Language" "Set language"

frame .content.page_language.body -bg [col bg_main]
pack .content.page_language.body -fill both -expand true

frame .content.page_language.body.left -bg [col bg_sidebar]
pack .content.page_language.body.left -side left -fill both -expand true

label .content.page_language.body.left.t -text "System language" \
    -bg [col bg_sidebar] -fg [col text_primary] -font "TkDefaultFont 10 bold" -anchor w
pack .content.page_language.body.left.t -fill x -padx 10 -pady {10 6}

frame .content.page_language.body.left.box -bg [col bg_sidebar]
pack .content.page_language.body.left.box -fill both -expand true -padx 10

slistbox .content.page_language.body.left.box.list 8
sscroll  .content.page_language.body.left.box.sb ".content.page_language.body.left.box.list yview"
.content.page_language.body.left.box.list configure \
    -yscrollcommand ".content.page_language.body.left.box.sb set"
pack .content.page_language.body.left.box.sb   -side right -fill y
pack .content.page_language.body.left.box.list -side left  -fill both -expand true

frame .content.page_language.body.left.btns -bg [col bg_sidebar]
pack .content.page_language.body.left.btns -fill x -padx 10 -pady 10
sbutton .content.page_language.body.left.btns.apply "Apply language" apply_language
label .content.page_language.body.left.btns.cur -text "Current: ?" \
    -bg [col bg_sidebar] -fg [col text_secondary] -font "TkDefaultFont 9" -anchor w
pack .content.page_language.body.left.btns.apply -side left
pack .content.page_language.body.left.btns.cur   -side left -padx 10

frame .content.page_language.body.right -bg [col bg_sidebar]
pack .content.page_language.body.right -side right -fill both -expand true

label .content.page_language.body.right.t -text "Keyboard layout" \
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
sbutton .content.page_language.body.right.btns.apply "Apply layout" apply_keyboard
label .content.page_language.body.right.btns.cur -text "Current: ?" \
    -bg [col bg_sidebar] -fg [col text_secondary] -font "TkDefaultFont 9" -anchor w
pack .content.page_language.body.right.btns.apply -side left
pack .content.page_language.body.right.btns.cur   -side left -padx 10

# ==============================================================
#  PAGE : UTILITIES
# ==============================================================
frame .content.page_utilities -bg [col bg_main]
page_header .content.page_utilities "Utilities" "Browse Utilities, delete utilities"

frame .content.page_utilities.top -bg [col bg_main]
pack .content.page_utilities.top -fill x

label .content.page_utilities.top.lbl -text "Search:" -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9"
sentry .content.page_utilities.top.search
sbutton .content.page_utilities.top.refresh "Refresh" refresh_utilities ghost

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

label .content.page_utilities.bottom.info -text "0 items" -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9" -anchor w
sbutton .content.page_utilities.bottom.del "Delete Selected" delete_utility danger

pack .content.page_utilities.bottom.del  -side right
pack .content.page_utilities.bottom.info -side left -fill x -expand true

# ==============================================================
#  PAGE : WALLPAPER
# ==============================================================
frame .content.page_wallpaper -bg [col bg_main]
page_header .content.page_wallpaper "Wallpaper" "Set wallpaper"

frame .content.page_wallpaper.row -bg [col bg_main]
pack .content.page_wallpaper.row -fill x

label .content.page_wallpaper.row.lbl -text "Image:" -bg [col bg_main] \
    -fg [col text_secondary] -font "TkDefaultFont 9"
sentry .content.page_wallpaper.row.ent
sbutton .content.page_wallpaper.row.browse "Browse..." wp_browse ghost

pack .content.page_wallpaper.row.lbl    -side left
pack .content.page_wallpaper.row.ent    -side left -fill x -expand true -padx 8 -ipady 2
pack .content.page_wallpaper.row.browse -side right

canvas .content.page_wallpaper.canvas -bg [col bg_entry] -height 220 \
    -highlightthickness 1 -highlightbackground [col border_color] -bd 0
pack .content.page_wallpaper.canvas -fill both -expand true -pady 8
bind .content.page_wallpaper.canvas <Configure> { wp_center }

frame .content.page_wallpaper.backends -bg [col bg_main]
pack .content.page_wallpaper.backends -fill x -pady {0 6}

sbutton .content.page_wallpaper.apply "Apply Wallpaper" apply_wallpaper
pack .content.page_wallpaper.apply -side left

# ==============================================================
#  PAGE : ABOUT
# ==============================================================
frame .content.page_about -bg [col bg_main]
page_header .content.page_about "About" "Version of Control OC"

frame .content.page_about.card -bg [col bg_sidebar]
pack .content.page_about.card -fill x

label .content.page_about.card.name -text "Control OC" -bg [col bg_sidebar] \
    -fg [col text_primary] -font "TkDefaultFont 16 bold" -anchor w
pack .content.page_about.card.name -fill x -padx 14 -pady {12 0}

label .content.page_about.card.ver -text "Version 0.33" -bg [col bg_sidebar] \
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
    -text "Your Control OC, your PC.\n\
Manage everything."
pack .content.page_about.card.desc -fill x -padx 14 -pady {0 10}

frame .content.page_about.card.sep -height 1 -bg [col border_color]
pack .content.page_about.card.sep -fill x -padx 14

frame .content.page_about.card.info -bg [col bg_sidebar]
pack .content.page_about.card.info -fill x -padx 14 -pady {6 12}

set about_rows [list \
    [list "Application"      "Control OC"] \
    [list "Version"          "v0.33 Pre-release"] \
    [list "Operating system" [sys_info os]] \
    [list "Kernel"           [sys_info kernel]] \
    [list "Architecture"     [sys_info arch]] \
    [list "Hostname"         [sys_info host]] \
    [list "User"             [sys_info user]] \
    [list "Home directory"   [sys_info home]] \
    [list "Tcl / Tk"         "[sys_info tcl] / [sys_info tk]"] \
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

# ==============================================================
#  START
# ==============================================================
image create photo ::wp_disp -width 1 -height 1

build_backend_list
show_page time
time_tick

wm protocol . WM_DELETE_WINDOW { exit 0 }
focus .
