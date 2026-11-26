#!/usr/bin/wish
#
# SystemUI Desktop - Tk (mouse-driven graphical) version
#

package require Tk
encoding system utf-8

set LANG_DIR "/ckrnl/data/lang"
set CURRENTLANG_FILE "$LANG_DIR/currentlang"
set UTIL_DIR "/ckrnl/installed_util"

array set STR {}
set CURRENT_LANGUAGE "RU"

# ==================== IMAGE SCALING ====================

set HAVE_CONVERT [expr {[auto_execok convert] ne ""}]
set SYSTEMUI_TMP "/tmp/systemui-scaled"
file mkdir $SYSTEMUI_TMP

proc best_rational {ratio max_denom} {
    set best_p 1
    set best_q 1
    set best_err 1e9
    for {set q 1} {$q <= $max_denom} {incr q} {
        set p [expr {round($ratio * $q)}]
        if {$p < 1} { set p 1 }
        set err [expr {abs($ratio - double($p)/$q)}]
        if {$err < $best_err} {
            set best_err $err
            set best_p $p
            set best_q $q
        }
    }
    return [list $best_p $best_q]
}

proc scale_image_to_fit {src_file target_w target_h photo_name} {
    global HAVE_CONVERT SYSTEMUI_TMP

    if {$HAVE_CONVERT} {
        if {[catch {file mtime $src_file} src_mtime]} { set src_mtime 0 }
        set safe_src [string map {"/" "_" "." "_" "#" "_" " " "_"} $src_file]
        set out "$SYSTEMUI_TMP/wp_${safe_src}_${target_w}x${target_h}_${src_mtime}.png"

        if {![file exists $out]} {
            catch { file delete {*}[glob -nocomplain "$SYSTEMUI_TMP/[file tail $src_file]_*.png"] }

            set rc [catch {
                exec convert $src_file \
                    -filter Lanczos \
                    -resize "${target_w}x${target_h}^" \
                    -gravity center \
                    -extent "${target_w}x${target_h}" \
                    -strip \
                    -define png:compression-level=9 \
                    $out
            } err]

            if {$rc != 0} {
                puts "scale_image_to_fit: convert failed: $err"
                catch { file delete -force $out }
            }
        }

        if {[file exists $out] && [file size $out] > 0} {
            if {![catch {image create photo $photo_name -file $out} err2]} {
                return 1
            } else {
                puts "scale_image_to_fit: photo load failed: $err2"
            }
        }
    } else {
        puts "scale_image_to_fit: ImageMagick (convert) not found, using fallback"
    }

    if {[catch {
        image create photo ${photo_name}_orig -file $src_file
        set ow [image width  ${photo_name}_orig]
        set oh [image height ${photo_name}_orig]

        set rw [expr {double($target_w)/$ow}]
        set rh [expr {double($target_h)/$oh}]
        set r  [expr {$rw < $rh ? $rw : $rh}]

        lassign [best_rational $r 32] p q

        image create photo $photo_name
        if {$q > 1} {
            $photo_name copy ${photo_name}_orig -subsample $q $q
        } else {
            $photo_name copy ${photo_name}_orig
        }
        if {$p > 1} {
            $photo_name copy $photo_name -zoom $p $p
        }
        image delete ${photo_name}_orig
    } err]} {
        puts "scale_image_to_fit: Tk fallback failed: $err"
        catch { image delete ${photo_name}_orig }
        return 0
    }
    return 1
}

proc scale_icon {src_file box_size bg_color photo_name} {
    global HAVE_CONVERT SYSTEMUI_TMP

    if {$HAVE_CONVERT} {
        set safe_src [string map {"/" "_" "." "_" "#" "_" " " "_"} $src_file]
        if {[catch {file mtime $src_file} src_mtime]} { set src_mtime 0 }
        set out "$SYSTEMUI_TMP/icon_${safe_src}_${box_size}_${src_mtime}.png"

        if {![file exists $out]} {
            set rc [catch {
                exec convert $src_file \
                    -filter Lanczos \
                    -background $bg_color \
                    -alpha remove \
                    -alpha off \
                    -resize "${box_size}x${box_size}" \
                    -gravity center \
                    -extent "${box_size}x${box_size}" \
                    -strip \
                    $out
            } err]
            if {$rc != 0} {
                puts "scale_icon: convert failed for $src_file: $err"
                catch { file delete -force $out }
            }
        }

        if {[file exists $out] && [file size $out] > 0} {
            if {![catch {image create photo $photo_name -file $out} err2]} {
                return 1
            } else {
                puts "scale_icon: photo load failed: $err2"
            }
        }
    }

    if {[catch {
        image create photo ${photo_name}_orig -file $src_file
        set ow [image width  ${photo_name}_orig]
        set oh [image height ${photo_name}_orig]

        set rw [expr {double($box_size)/$ow}]
        set rh [expr {double($box_size)/$oh}]
        set r  [expr {$rw < $rh ? $rw : $rh}]

        lassign [best_rational $r 32] p q

        image create photo $photo_name
        if {$q > 1} {
            $photo_name copy ${photo_name}_orig -subsample $q $q
        } else {
            $photo_name copy ${photo_name}_orig
        }
        if {$p > 1} {
            $photo_name copy $photo_name -zoom $p $p
        }
        image delete ${photo_name}_orig
    } err]} {
        puts "scale_icon: Tk fallback failed: $err"
        catch { image delete ${photo_name}_orig }
        return 0
    }
    return 1
}

# ==================== LOCALIZATION ====================

proc load_language {} {
    global LANG_DIR CURRENTLANG_FILE CURRENT_LANGUAGE STR

    if {[file exists $CURRENTLANG_FILE]} {
        set f [open $CURRENTLANG_FILE r]
        set CURRENT_LANGUAGE [string toupper [string trim [read $f]]]
        close $f
    } else {
        set CURRENT_LANGUAGE "RU"
    }

    set strings_file "$LANG_DIR/$CURRENT_LANGUAGE.strings"
    if {[file exists $strings_file]} {
        parse_strings $strings_file
    } else {
        load_default_strings
    }
}

proc parse_strings {file} {
    global STR
    set f [open $file r]
    while {[gets $f line] >= 0} {
        set line [string trim $line]
        if {$line eq ""} { continue }
        if {[string index $line 0] eq "#"} { continue }
        if {![string match "*=*" $line]} { continue }
        set eq [string first "=" $line]
        set key [string trim [string range $line 0 [expr {$eq-1}]]]
        set value [string trim [string range $line [expr {$eq+1}] end]]
        set value [string trim $value "\""]
        set STR($key) $value
    }
    close $f
}

proc load_default_strings {} {
    global STR
    array set STR {
        system-settings "Системные настройки"
        sound-volume    "Громкость звука"
        reboot          "Перезагрузка"
        shutdown        "Выключение"
        applications    "Приложения"
        press-esc       "Нажми ESC или иконку закрытия для возврата"
        running-command "Выполнение команды"
        confirm-reboot  "Перезагрузить систему?"
        confirm-shutdown "Выключить систему?"
        no-apps         "Нет установленных приложений"
        menu            "Меню"
    }
}

proc gs {key} {
    global STR
    if {[info exists STR($key)]} {
        return $STR($key)
    }
    return $key
}

# ==================== SYSTEM CONTROL ====================

proc execute_command {cmd} {
    puts "[gs running-command]: $cmd"
    catch {
        exec sh -c $cmd > /tmp/systemui-cmd.log 2>@1 &
    }
}

proc confirm_and_run {prompt cmd} {
    set answer [tk_messageBox -type yesno -icon question -message $prompt]
    if {$answer eq "yes"} {
        execute_command $cmd
    }
}

proc do_reboot {} { confirm_and_run [gs confirm-reboot] "sudo reboot" }
proc do_shutdown {} { confirm_and_run [gs confirm-shutdown] "sudo poweroff" }

proc switch_language {} {
    global CURRENTLANG_FILE CURRENT_LANGUAGE

    set new_lang "RU"
    if {$CURRENT_LANGUAGE eq "RU"} { set new_lang "US" }

    if {[catch {
        set f [open $CURRENTLANG_FILE w]
        puts $f $new_lang
        close $f
    } err]} {
        tk_messageBox -icon error -message "Could not write $CURRENTLANG_FILE:\n$err"
        return
    }

    exec wish /ckrnl/data/systemui/systemui-desktop.tcl &
    exit 0
}

proc get_system_volume {} {
    if {[auto_execok amixer] eq ""} { return 50 }
    set out ""
    if {[catch {exec amixer sget Master} out]} { return 50 }
    # Matches: "Front Left: Playback 17 [55%] [-21.00dB] [on]"
    if {[regexp {\[(\d+)%\]} $out -> pct]} { return $pct }
    return 50
}

set ::vol_setting 0


proc update_volume {val} {
    if {$::vol_setting} { return }
    .settingsPanel.volLabel configure -text "[gs sound-volume]: ${val}%"
    execute_command "amixer sset Master ${val}%"
}

# ==================== APPLICATION DISCOVERY ====================

set APP_LIST {}
set APP_LIST_LOADED 0

proc discover_apps {} {
    global UTIL_DIR APP_LIST APP_LIST_LOADED
    if {$APP_LIST_LOADED} { return $APP_LIST }

    set result {}
    if {![file isdirectory $UTIL_DIR]} {
        set APP_LIST $result
        set APP_LIST_LOADED 1
        return $result
    }

    foreach dir [lsort [glob -nocomplain -type d "$UTIL_DIR/*"]] {
        set short_name [file tail $dir]
        set name_file "$dir/name_util"
        set icon_png "$dir/mainicon.png"
        set icon_ico "$dir/mainicon.ico"
        set icon_file ""
        if {[file exists $icon_png]} {
            set icon_file $icon_png
        } elseif {[file exists $icon_ico]} {
            set icon_file $icon_ico
        }
        set display_name $short_name

        if {[file exists $name_file]} {
            set f [open $name_file r]
            set line [gets $f]
            close $f
            set line [string trim $line]
            if {$line ne ""} { set display_name $line }
        }

        lappend result [list $short_name $display_name $icon_file]
    }
    set APP_LIST $result
    set APP_LIST_LOADED 1
    return $result
}

# ==================== TASKBAR (tint2-style) ====================

array set TASKBAR_WINDOWS {}
set TASKBAR_POLL_MS 1500

proc scan_all_windows {} {
    if {[auto_execok xdotool] eq ""} { return {} }
    set out ""
    if {[catch {exec xdotool search --name "."} out]} {
        return {}
    }
    set ids {}
    foreach line [split [string trim $out] "\n"] {
        set line [string trim $line]
        if {$line eq ""} { continue }

        # 1) Имя — не работает для уничтоженных окон
        set name ""
        if {[catch {exec xdotool getwindowname $line} name]} { continue }
        if {$name eq ""} { continue }

        # 2) Геометрия — ловит зомби-handles и пустышки
        set geom ""
        if {[catch {exec xdotool getwindowgeometry --shell $line} geom]} { continue }
        if {![regexp {WIDTH=(\d+)} $geom -> w] || $w < 2} { continue }

        # 3) Класс окна — у настоящих окон приложений он есть
        set klass ""
        if {[catch {exec xdotool getwindowclassname $line} klass]} { continue }
        if {$klass eq ""} { continue }

        lappend ids $line
    }
    return $ids
}

proc find_icon_for_title {title} {
    global APP_LIST
    if {$title eq ""} { return "" }
    set ltitle [string tolower $title]

    foreach app $APP_LIST {
        lassign $app sn dn ic
        if {$ic eq ""} continue
        if {[string tolower $dn] eq $ltitle} { return $ic }
        if {[string tolower $sn] eq $ltitle} { return $ic }
    }

    foreach app $APP_LIST {
        lassign $app sn dn ic
        if {$ic eq ""} continue
        set ldn [string tolower $dn]
        set lsn [string tolower $sn]
        if {$ldn ne "" && [string first $ldn $ltitle] >= 0} { return $ic }
        if {$lsn ne "" && [string first $lsn $ltitle] >= 0} { return $ic }
    }

    return ""
}

proc should_ignore_window {title} {
    if {$title eq "SystemUI"} { return 1 }
    if {[string match "__systemui_*" $title]} { return 1 }
    if {$title eq ""} { return 1 }
    if {$title eq "xmessage"} { return 1 }
    return 0
}

proc refresh_taskbar_from_x11 {} {
    global TASKBAR_WINDOWS

    array set current {}
    foreach id [scan_all_windows] {
        set title ""
        if {[catch {exec xdotool getwindowname $id} title]} { continue }
        if {[should_ignore_window $title]} { continue }
        set current($id) $title
    }

    set changed 0

    foreach id [array names TASKBAR_WINDOWS] {
        if {![info exists current($id)]} {
            unset TASKBAR_WINDOWS($id)
            set changed 1
        }
    }

    foreach id [array names current] {
        if {![info exists TASKBAR_WINDOWS($id)]} {
            set TASKBAR_WINDOWS($id) $current($id)
            set changed 1
        }
    }

    if {$changed} { draw_taskbar }

    after $::TASKBAR_POLL_MS refresh_taskbar_from_x11
}

proc draw_taskbar {} {
    global TASKBAR_WINDOWS

    if {![winfo exists .taskbar.apps]} { return }
    foreach w [winfo children .taskbar.apps] { destroy $w }

    foreach id [lsort [array names TASKBAR_WINDOWS]] {
        set title $TASKBAR_WINDOWS($id)
        set icon_file [find_icon_for_title $title]

        set safe_id [string map {"0x" ""} $id]
        regsub -all {[^a-zA-Z0-9_]} $safe_id "_" safe_id

        set have_icon 0
        if {$icon_file ne "" && [file exists $icon_file]} {
            if {[scale_icon $icon_file 24 "#222222" "tbi_${safe_id}"]} {
                set have_icon 1
            }
        }

        set btn ".taskbar.apps.btn_${safe_id}"
        if {$have_icon} {
            button $btn -image "tbi_${safe_id}" -bg #222222 -relief flat \
                -activebackground #333333 -padx 6 -pady 2 \
                -command [list taskbar_activate $id]
        } else {
            set short $title
            if {[string length $short] > 16} {
                set short "[string range $short 0 13]…"
            }
            button $btn -text $short -bg #222222 -fg white -relief flat \
                -activebackground #333333 -font {Sans 9} -padx 8 -pady 4 \
                -command [list taskbar_activate $id]
        }
        pack $btn -side left -padx 3 -pady 4
    }
}

proc taskbar_activate {win_id} {
    if {[auto_execok xdotool] eq ""} { return }
    catch {exec xdotool windowactivate $win_id}
}

# ==================== LAUNCH ====================

proc launch_app {short_name} {
    global UTIL_DIR

    set cs_script "$UTIL_DIR/$short_name/util_start.cs"
    set sh_script "$UTIL_DIR/$short_name/util_start_sh.sh"

    if {[file exists $cs_script]} {
        execute_command "controlscriptrun.sh -f \"$cs_script\""
    } elseif {[file exists $sh_script]} {
        execute_command "sh \"$sh_script\""
    } else {
        tk_messageBox -icon error -message "No start script found for $short_name:\nChecked:\n$cs_script\n$sh_script"
        return
    }

    hide_app_grid
}

load_language

# ==================== UI: MAIN WINDOW ====================

wm title . "SystemUI"
. configure -bg black

set screen_w [winfo screenwidth .]
set screen_h [winfo screenheight .]
wm geometry . "${screen_w}x${screen_h}+0+0"

if {[catch {wm attributes . -type desktop} err]} {
    puts "wm attributes -type desktop failed: $err (using fallback)"
    wm overrideredirect . 1
    proc _keep_desktop_at_bottom {} {
        catch {lower .}
        after 1000 _keep_desktop_at_bottom
    }
    after 500 _keep_desktop_at_bottom
}

wm attributes . -topmost 0
lower .

# ---- desktop background ----
set canvas [canvas .bg -bg black -highlightthickness 0]
place $canvas -relx 0 -rely 0 -relwidth 1 -relheight 1

foreach wp {/ckrnl/data/wallpaper/wallpaper.png /ckrnl/data/wallpaper/wallpaper.jpg /ckrnl/data/wallpaper/wallpaper1.png /ckrnl/data/wallpaper/wallpaper1.jpg} {
    if {[file exists $wp]} {
        if {[scale_image_to_fit $wp $screen_w $screen_h wallpaperImg]} {
            $canvas create image 0 0 -anchor nw -image wallpaperImg
        }
        break
    }
}

# ---- bottom taskbar ----
frame .taskbar -bg #111111 -height 40
place .taskbar -relx 0 -rely 1.0 -relwidth 1 -anchor sw

button .taskbar.start -text "[gs menu]" -font {Sans 10} -bg #222222 -fg white \
    -activebackground #333333 -relief flat -width 3 -command toggle_app_grid
pack .taskbar.start -side left -padx 8 -pady 4

label .taskbar.clock -text "00:00" -bg #111111 -fg white -font {Monospace 11}
pack .taskbar.clock -side right -padx 12

frame .taskbar.apps -bg #111111
pack .taskbar.apps -side left -fill x -expand 1 -padx 4

proc update_clock {} {
    .taskbar.clock configure -text [clock format [clock seconds] -format "%H:%M"]
    after 1000 update_clock
}

# ---- top settings panel ----
toplevel .settingsPanel -bg #1a1a1a
wm withdraw .settingsPanel
wm overrideredirect .settingsPanel 1
wm attributes .settingsPanel -topmost 1
wm title .settingsPanel "__systemui_settings__"

label .settingsPanel.title -text [gs system-settings] -bg #1a1a1a -fg white -font {Sans 10 bold}
pack .settingsPanel.title -pady {8 4} -padx 10 -anchor w

label .settingsPanel.volLabel -text "[gs sound-volume]: 75%" -bg #1a1a1a -fg white -font {Sans 9}
pack .settingsPanel.volLabel -padx 10 -anchor w

scale .settingsPanel.volSlider -from 0 -to 100 -orient horizontal -bg #1a1a1a -fg white \
    -troughcolor #333333 -highlightthickness 0 -command update_volume
pack .settingsPanel.volSlider -padx 10 -pady {0 8} -fill x

frame .settingsPanel.btns -bg #1a1a1a
pack .settingsPanel.btns -padx 10 -pady {0 10} -fill x

button .settingsPanel.btns.reboot -text "[gs reboot]" -bg #2a2a2a -fg white \
    -activebackground #3a3a3a -relief flat -command do_reboot
button .settingsPanel.btns.shutdown -text "[gs shutdown]" -bg #401515 -fg #ff8080 \
    -activebackground #502020 -relief flat -command do_shutdown
pack .settingsPanel.btns.reboot -side left -expand 1 -fill x -padx {0 4}
pack .settingsPanel.btns.shutdown -side left -expand 1 -fill x -padx {4 0}

button .settingsPanel.langBtn -text "RU / US" -bg #2a2a2a -fg white \
    -activebackground #3a3a3a -relief flat -command switch_language
pack .settingsPanel.langBtn -padx 10 -pady {0 10} -fill x

set settingsPanelOpen 0
set ::vol_setting 0
set ::appGridAnimating 0

proc toggle_settings_panel {} {
    global settingsPanelOpen appGridOpen vol_setting
    if {$settingsPanelOpen} {
        wm withdraw .settingsPanel
        set settingsPanelOpen 0
    } else {
        if {$appGridOpen} {
            hide_app_grid
            set appGridOpen 0
        }
        set sw [winfo screenwidth .]
        set pw 260
        set px [expr {($sw - $pw) / 2}]
        wm geometry .settingsPanel "${pw}x195+${px}+10"

        # Read the real system volume without triggering amixer
        set real_vol [get_system_volume]
        set vol_setting 1
        .settingsPanel.volSlider set $real_vol
        set vol_setting 0
        .settingsPanel.volLabel configure -text "[gs sound-volume]: ${real_vol}%"

        wm deiconify .settingsPanel
        raise .settingsPanel
        set settingsPanelOpen 1
    }
}

# ---- top hotspot ----
toplevel .hotspot
wm withdraw .hotspot
wm overrideredirect .hotspot 1
wm attributes .hotspot -topmost 1
wm title .hotspot "__systemui_hotspot__"
.hotspot configure -bg black

set hotspot_w 220
set hotspot_h 10
set hotspot_x [expr {($screen_w - $hotspot_w) / 2}]
wm geometry .hotspot "${hotspot_w}x${hotspot_h}+${hotspot_x}+0"
wm deiconify .hotspot
raise .hotspot

bind .hotspot <Button-1> { toggle_settings_panel }

# ---- fullscreen app grid ----
frame .appGrid -bg #0d0d0d

label .appGrid.header -text [gs applications] -bg #0d0d0d -fg white -font {Sans 18}
pack .appGrid.header -pady 20

button .appGrid.close -text "X" -bg #0d0d0d -fg white -relief flat -font {Sans 12 bold} \
    -command hide_app_grid
place .appGrid.close -relx 1.0 -x -30 -y 20 -anchor ne

frame .appGrid.grid -bg #0d0d0d
pack .appGrid.grid -expand 1 -fill both -padx 40

label .appGrid.hint -text [gs press-esc] -bg #0d0d0d -fg #888888 -font {Sans 8}
pack .appGrid.hint -side bottom -pady 16

proc populate_app_grid {} {
    foreach w [winfo children .appGrid.grid] { destroy $w }

    set apps [discover_apps]
    if {[llength $apps] == 0} {
        label .appGrid.grid.none -text [gs no-apps] -bg #0d0d0d -fg #888888 -font {Sans 10}
        pack .appGrid.grid.none -pady 40
        return
    }

    set col 0
    set row 0
    set maxcols 5
    foreach app $apps {
        lassign $app short_name display_name icon_file
        set safe_name $short_name
        regsub -all {[^a-zA-Z0-9_]} $safe_name "_" safe_name
        set w ".appGrid.grid.app_${safe_name}"

        frame $w -bg #0d0d0d
        grid $w -row $row -column $col -padx 16 -pady 16

        set iconLoaded 0
        if {$icon_file ne "" && [file exists $icon_file]} {
            set icon_photo_name "icon_${safe_name}"
            if {[scale_icon $icon_file 48 "#1c1c1c" $icon_photo_name]} {
                label "$w.icon" -image $icon_photo_name -bg #1c1c1c -borderwidth 0
                set iconLoaded 1
            }
        }
        if {!$iconLoaded} {
            label "$w.icon" -text "#" -bg #1c1c1c -fg white -font {Sans 20} -width 3 -height 1
        }
        pack "$w.icon" -ipadx 6 -ipady 6

        label "$w.name" -text $display_name -bg #0d0d0d -fg white -font {Sans 9}
        pack "$w.name" -pady {6 0}

        foreach widget [list $w "$w.icon" "$w.name"] {
            bind $widget <Button-1> [list launch_app $short_name]
            bind $widget <Enter> [list $w.icon configure -bg #333333]
            bind $widget <Leave> [list $w.icon configure -bg #1c1c1c]
        }

        incr col
        if {$col >= $maxcols} { set col 0; incr row }
    }
}

# ---- slide-from-left animation ----

proc _ease_out_cubic {t} {
    return [expr {1.0 - pow(1.0 - $t, 3)}]
}

proc _animate_app_grid_x {from_relx to_relx duration_ms} {
    if {![winfo exists .appGrid]} { return }

    set ::appGridAnimating 1
    set steps 18
    set delay [expr {int($duration_ms / $steps)}]
    if {$delay < 6} { set delay 6 }

    for {set i 0} {$i <= $steps} {incr i} {
        set t    [expr {double($i) / $steps}]
        set e    [_ease_out_cubic $t]
        set relx [expr {$from_relx + ($to_relx - $from_relx) * $e}]
        place .appGrid -relx $relx -rely 0 -relwidth 1 -relheight 1
        update idletasks
        update
        if {$i < $steps} { after $delay }
    }
    place .appGrid -relx $to_relx -rely 0 -relwidth 1 -relheight 1
    set ::appGridAnimating 0
}

proc show_app_grid {} {
    populate_app_grid
    raise .appGrid

    # start fully off-screen to the LEFT, then slide to the right (relx -1 -> 0)
    place .appGrid -relx -1.0 -rely 0 -relwidth 1 -relheight 1
    update idletasks
    _animate_app_grid_x -1.0 0.0 260
}

proc hide_app_grid {} {
    if {$::appGridAnimating} { return }
    if {[winfo manager .appGrid] eq "place"} {
        _animate_app_grid_x 0.0 -1.0 200
    }
    place forget .appGrid
}

set appGridOpen 0
proc toggle_app_grid {} {
    global appGridOpen settingsPanelOpen
    if {$::appGridAnimating} { return }

    if {$appGridOpen} {
        hide_app_grid
        set appGridOpen 0
    } else {
        if {$settingsPanelOpen} {
            toggle_settings_panel
        }
        show_app_grid
        set appGridOpen 1
    }
}

rename hide_app_grid _hide_app_grid_inner
proc hide_app_grid {} {
    global appGridOpen
    _hide_app_grid_inner
    set appGridOpen 0
}

bind . <Escape> { hide_app_grid; if {$settingsPanelOpen} { toggle_settings_panel } }

# ==================== INIT ====================

update_clock
after 500 refresh_taskbar_from_x11
