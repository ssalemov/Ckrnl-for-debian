#!/usr/bin/wish
#
# SystemUI Desktop - Tk (mouse-driven graphical) version
#

package require Tk
encoding system utf-8

set LANG_DIR "/ckrnl/data/lang"
set CURRENTLANG_FILE "$LANG_DIR/currentlang"
set UTIL_DIR "/ckrnl/installed_util"
set ICON_DIR "/ckrnl/data/systemui/icons"

set TASKBAR_H 40

array set STR {}
set CURRENT_LANGUAGE "RU"

# ==================== IMAGE SCALING ====================

set HAVE_CONVERT [expr {[auto_execok convert] ne ""}]
set SYSTEMUI_TMP "/tmp/systemui-scaled"
file mkdir $SYSTEMUI_TMP
file mkdir $ICON_DIR

proc best_rational {ratio max_denom} {
    set best_p 1; set best_q 1; set best_err 1e9
    for {set q 1} {$q <= $max_denom} {incr q} {
        set p [expr {round($ratio * $q)}]
        if {$p < 1} { set p 1 }
        set err [expr {abs($ratio - double($p)/$q)}]
        if {$err < $best_err} { set best_err $err; set best_p $p; set best_q $q }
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
                exec convert $src_file -filter Lanczos -resize "${target_w}x${target_h}^" \
                    -gravity center -extent "${target_w}x${target_h}" -strip -define png:compression-level=9 $out
            } err]
            if {$rc != 0} { catch { file delete -force $out } }
        }
        if {[file exists $out] && [file size $out] > 0} {
            if {![catch {image create photo $photo_name -file $out} err2]} { return 1 }
        }
    }
    if {[catch {
        image create photo ${photo_name}_orig -file $src_file
        set ow [image width  ${photo_name}_orig]
        set oh [image height ${photo_name}_orig]
        set r  [expr {min(double($target_w)/$ow, double($target_h)/$oh)}]
        lassign [best_rational $r 32] p q
        image create photo $photo_name
        if {$q > 1} { $photo_name copy ${photo_name}_orig -subsample $q $q } else { $photo_name copy ${photo_name}_orig }
        if {$p > 1} { $photo_name copy $photo_name -zoom $p $p }
        image delete ${photo_name}_orig
    } err]} { return 0 }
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
                exec convert -background $bg_color -density 288 $src_file \
                    -filter Lanczos -alpha remove -alpha off -resize "${box_size}x${box_size}" \
                    -gravity center -extent "${box_size}x${box_size}" -strip $out
            } err]
            if {$rc != 0} { catch { file delete -force $out } }
        }
        if {[file exists $out] && [file size $out] > 0} {
            if {![catch {image create photo $photo_name -file $out} err2]} { return 1 }
        }
    }
    if {[catch {
        image create photo ${photo_name}_orig -file $src_file
        set ow [image width  ${photo_name}_orig]
        set oh [image height ${photo_name}_orig]
        set r  [expr {min(double($box_size)/$ow, double($box_size)/$oh)}]
        lassign [best_rational $r 32] p q
        image create photo $photo_name
        if {$q > 1} { $photo_name copy ${photo_name}_orig -subsample $q $q } else { $photo_name copy ${photo_name}_orig }
        if {$p > 1} { $photo_name copy $photo_name -zoom $p $p }
        image delete ${photo_name}_orig
    } err]} { return 0 }
    return 1
}

proc load_status_icon {icon_name size photo_name} {
    global ICON_DIR
    foreach ext {png svg} {
        set path "$ICON_DIR/${icon_name}.${ext}"
        if {[file exists $path]} {
            if {[lsearch -exact [image names] $photo_name] >= 0} { catch {image delete $photo_name} }
            if {[scale_icon $path $size "#111111" $photo_name]} { return 1 }
        }
    }
    return 0
}

# ==================== LOCALIZATION ====================

proc load_language {} {
    global LANG_DIR CURRENTLANG_FILE CURRENT_LANGUAGE STR
    load_default_strings
    if {[file exists $CURRENTLANG_FILE]} {
        set f [open $CURRENTLANG_FILE r]
        set CURRENT_LANGUAGE [string toupper [string trim [read $f]]]
        close $f
    } else { set CURRENT_LANGUAGE "RU" }
    set strings_file "$LANG_DIR/$CURRENT_LANGUAGE.strings"
    if {[file exists $strings_file]} { parse_strings $strings_file }
}

proc parse_strings {file} {
    global STR
    set f [open $file r]
    while {[gets $f line] >= 0} {
        set line [string trim $line]
        if {$line eq "" || [string index $line 0] eq "#" || ![string match "*=*" $line]} { continue }
        set eq [string first "=" $line]
        set key [string trim [string range $line 0 [expr {$eq-1}]]]
        set value [string trim [string range $line [expr {$eq+1}] end]]
        set STR($key) [string trim $value "\""]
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
        no-apps         "Нет установленных приложений"
        menu            "Меню"
        tab-system      "Система"
        tab-wifi        "Wi-Fi"
        tab-bt          "Bluetooth"
        wifi-status-checking "Проверка..."
        wifi-scan       "Сканировать"
        wifi-disconnect "Отключиться"
        wifi-connect    "Подключиться"
        wifi-status-scanning "Сканирование..."
        wifi-status-connected "Подключено: "
        wifi-status-notconnected "Не подключено"
        wifi-not-found  "WiFi не найден"
        wifi-password-title "Пароль для "
        wifi-status-connecting "Подключение к "
        wifi-error-failed "Не удалось подключиться к "
        wifi-status-disconnected "Отключено"
        bt-status-checking "Проверка..."
        bt-refresh      "Обновить"
        bt-power-on     "Включить"
        bt-connect      "Подключиться"
        bt-disconnect   "Отключиться"
        bt-status-connecting "Подключение к "
        bt-status-connected " ✓ подключено"
        bt-status-paired " спаренных устройств"
        bt-not-found    "Bluetooth не найден"
        dlg-confirm     "Подтверждение"
        dlg-yes         "Да"
        dlg-no          "Нет"
        dlg-ok          "ОК"
        dlg-cancel      "Отмена"
        dlg-input       "Ввод"
    }
}

proc gs {key} {
    global STR
    if {[info exists STR($key)]} { return $STR($key) }
    return $key
}

# ==================== SYSTEM CONTROL ====================

proc execute_command {cmd} {
    catch { exec sh -c $cmd < /dev/null > /tmp/systemui-cmd.log 2>@1 & }
}

proc tk_confirm {prompt} {
    set w .confirmDlg
    catch {destroy $w}
    toplevel $w -bg #1a1a1a
    wm title $w [gs dlg-confirm]
    wm overrideredirect $w 1
    wm attributes $w -topmost 1
    wm geometry $w "300x120+[expr {([winfo screenwidth .]-300)/2}]+[expr {([winfo screenheight .]-120)/2}]"
    
    label $w.lbl -text $prompt -bg #1a1a1a -fg white -wraplength 280
    pack $w.lbl -pady {15 10} -padx 10
    
    set ::confirmResult 0
    frame $w.btns -bg #1a1a1a
    pack $w.btns -pady 8
    button $w.btns.yes -text [gs dlg-yes] -bg #2a5a2a -fg white -relief flat -width 8 -command { set ::confirmResult 1; destroy .confirmDlg }
    button $w.btns.no -text [gs dlg-no] -bg #5a2a2a -fg white -relief flat -width 8 -command { set ::confirmResult 0; destroy .confirmDlg }
    pack $w.btns.yes $w.btns.no -side left -padx 10
    
    raise $w
    focus -force $w.btns.yes
    bind $w <Escape> { set ::confirmResult 0; destroy .confirmDlg }
    bind $w <Return> { set ::confirmResult 1; destroy .confirmDlg }
    tkwait window $w
    return $::confirmResult
}

proc confirm_and_run {prompt cmd} {
    if {[tk_confirm $prompt]} { execute_command $cmd }
}

proc do_reboot {} { confirm_and_run [gs confirm-reboot] "sudo reboot" }
proc do_shutdown {} { confirm_and_run [gs confirm-shutdown] "sudo poweroff" }

proc switch_language {} {
    global CURRENTLANG_FILE CURRENT_LANGUAGE
    set new_lang "RU"
    if {$CURRENT_LANGUAGE eq "RU"} { set new_lang "US" }
    if {[catch {
        set f [open $CURRENTLANG_FILE w]; puts $f $new_lang; close $f
    } err]} {
        tk_confirm "Could not write $CURRENTLANG_FILE:\n$err"
        return
    }
    exec wish /ckrnl/data/systemui/systemui-desktop.tcl &
    exit 0
}

proc get_system_volume {} {
    if {[auto_execok amixer] eq ""} { return 50 }
    set out ""
    if {[catch {exec amixer sget Master} out]} { return 50 }
    if {[regexp {\[(\d+)%\]} $out -> pct]} { return $pct }
    return 50
}

set ::vol_setting 0
proc update_volume {val} {
    if {$::vol_setting} { return }
    .settingsPanel.nb.sysFrame.volLabel configure -text "[gs sound-volume]: ${val}%"
    execute_command "amixer sset Master ${val}%"
}

# ==================== APPLICATION DISCOVERY ====================

set APP_LIST {}
set APP_LIST_LOADED 0
proc discover_apps {} {
    global UTIL_DIR APP_LIST APP_LIST_LOADED
    if {$APP_LIST_LOADED} { return $APP_LIST }
    set result {}
    if {![file isdirectory $UTIL_DIR]} { set APP_LIST $result; set APP_LIST_LOADED 1; return $result }
    foreach dir [lsort [glob -nocomplain -type d "$UTIL_DIR/*"]] {
        # Skip apps that have a hide.flg file (/ckrnl/installed_util/$UTILITY/hide.flg)
        if {[file isfile "$dir/hide.flg"]} { continue }

        set short_name [file tail $dir]
        set name_file "$dir/name_util"
        set icon_png "$dir/mainicon.png"
        set icon_ico "$dir/mainicon.ico"
        set icon_file ""
        if {[file exists $icon_png]} { set icon_file $icon_png } elseif {[file exists $icon_ico]} { set icon_file $icon_ico }
        set display_name $short_name
        if {[file exists $name_file]} {
            set f [open $name_file r]; set line [gets $f]; close $f
            set line [string trim $line]
            if {$line ne ""} { set display_name $line }
        }
        lappend result [list $short_name $display_name $icon_file]
    }
    set APP_LIST $result; set APP_LIST_LOADED 1
    return $result
}

# =====================================================================
# HARD TIMEOUT HELPER
# =====================================================================
proc _timeout_run {secs cmd} {
    set out ""
    set full_cmd "$cmd < /dev/null"
    if {[auto_execok timeout] ne ""} {
        catch { exec timeout -s KILL $secs sh -c $full_cmd } out
    } elseif {[auto_execok busybox] ne ""} {
        catch { exec busybox timeout -s KILL $secs sh -c $full_cmd } out
    } else {
        catch { exec sh -c "$full_cmd" } out
    }
    return $out
}

# =====================================================================
# WiFi
# =====================================================================

proc get_wifi_iface {} {
    set globs [glob -nocomplain /sys/class/net/*/wireless]
    if {[llength $globs] > 0} { return [file tail [file dirname [lindex $globs 0]]] }
    if {[auto_execok iwconfig] ne ""} {
        set out [_timeout_run 2 "iwconfig"]
        if {[regexp -line {^(\w+)\s+IEEE 802\.11} $out -> iface]} { return $iface }
    }
    return ""
}

proc wifi_link_quality {iface} {
    set sig 0
    if {[file exists /proc/net/wireless]} {
        if {![catch {
            set f [open /proc/net/wireless r]; set content [read $f]; close $f
            foreach line [split $content "\n"] {
                if {[regexp "^\\s*${iface}:\\s+\\S+\\s+(\\d+)" $line -> link]} {
                    set sig [expr {min(100, int($link * 100 / 70))}]; break
                }
            }
        } err]} {}
    }
    if {$sig == 0 && [auto_execok iwconfig] ne ""} {
        set out [_timeout_run 2 "iwconfig $iface"]
        if {[regexp {Link Quality=(\d+)/(\d+)} $out -> n d]} {
            if {$d > 0} { set sig [expr {int($n * 100 / $d)}] }
        } elseif {[regexp {Signal level=(-?\d+)\s*dBm} $out -> dbm]} {
            set sig [expr {max(0, min(100, int(($dbm + 90) * 100 / 60)))}]
        }
    }
    return $sig
}

proc get_wifi_state {} {
    set result [dict create iface "" connected 0 ssid "" signal 0 internet 0]
    set iface [get_wifi_iface]
    if {$iface eq ""} { return $result }

    set ssid ""
    if {[auto_execok wpa_cli] ne ""} {
        set out [_timeout_run 2 "wpa_cli -i $iface status"]
        if {[regexp {ssid=(.*)} $out -> s]} { set ssid [string trim $s] }
    }
    
    set operstate ""
    if {[file exists "/sys/class/net/$iface/operstate"]} {
        catch { set f [open "/sys/class/net/$iface/operstate" r]; set operstate [string trim [read $f]]; close $f }
    }
    set connected 0
    if {$ssid ne "" || $operstate eq "up"} { set connected 1 }
    set signal 0
    if {$connected} { set signal [wifi_link_quality $iface] }

    dict set result iface $iface; dict set result connected $connected
    dict set result ssid $ssid; dict set result signal $signal
    dict set result internet $::internet_result
    return $result
}

proc scan_wifi_networks {} {
    set iface [get_wifi_iface]
    if {$iface eq "" || [auto_execok wpa_cli] eq ""} { return {} }
    _timeout_run 2 "wpa_cli -i $iface scan"
    after 2000
    set out [_timeout_run 2 "wpa_cli -i $iface scan_results"]
    set networks {}; set seen {}
    foreach line [lrange [split $out "\n"] 1 end] {
        set line [string trim $line]
        if {$line eq ""} continue
        if {[regexp {^([0-9a-fA-F:]{17})\s+\d+\s+(-?\d+)\s+(\S+)\s+(.*)$} $line -> bssid sig flags ssid]} {
            if {$ssid eq "" || [info exists seen($ssid)]} continue
            set seen($ssid) 1
            set secure 0
            if {[string match "*WPA*" $flags] || [string match "*WEP*" $flags] || [string match "*PSK*" $flags]} { set secure 1 }
            lappend networks [dict create ssid $ssid signal $sig secure $secure]
        }
    }
    return $networks
}

proc connect_wifi {ssid password} {
    set iface [get_wifi_iface]
    if {$iface eq ""} { return 0 }
    _timeout_run 2 "wpa_cli -i $iface disconnect"

    set net_id ""
    set out [_timeout_run 2 "wpa_cli -i $iface list_networks"]
    foreach line [split $out "\n"] {
        if {[regexp {^(\d+)\s+(\S+)\s+} $line -> id ss]} {
            if {$ss eq $ssid} { set net_id $id; break }
        }
    }
    if {$net_id eq ""} {
        set net_id [_timeout_run 2 "wpa_cli -i $iface add_network"]
        set net_id [string trim $net_id]
        _timeout_run 2 "wpa_cli -i $iface set_network $net_id ssid \"$ssid\""
        if {$password ne ""} {
            _timeout_run 2 "wpa_cli -i $iface set_network $net_id psk \"$password\""
        } else {
            _timeout_run 2 "wpa_cli -i $iface set_network $net_id key_mgmt NONE"
        }
    } elseif {$password ne ""} {
        _timeout_run 2 "wpa_cli -i $iface set_network $net_id psk \"$password\""
    }
    _timeout_run 2 "wpa_cli -i $iface select_network $net_id"
    _timeout_run 2 "wpa_cli -i $iface enable_network $net_id"
    _timeout_run 2 "wpa_cli -i $iface save_config"
    return 1
}

proc disconnect_wifi {} {
    set iface [get_wifi_iface]
    if {$iface ne ""} { _timeout_run 2 "wpa_cli -i $iface disconnect" }
}

# =====================================================================
# Bluetooth
# =====================================================================

proc bt_cmd {args} {
    set cmd [join $args " "]
    set script "printf '$cmd\nquit\n' | bluetoothctl 2>/dev/null"
    return [_timeout_run 3 $script]
}

proc bt_check_available {} {
    set bt_hw [glob -nocomplain /sys/class/bluetooth/hci*]
    if {[llength $bt_hw] == 0} {
        return 0
    }
    set out [bt_cmd show]
    if {$out eq "" || [string match "*No default controller available*" $out] || [string match "*No controller*" $out]} {
        return 0
    }
    return 1
}

proc get_bt_devices_data {} {
    set devices {}
    set out [bt_cmd paired-devices]
    foreach line [split $out "\n"] {
        set line [string trim $line]
        if {[regexp {^Device (\S+) (.+)$} $line -> mac name]} {
            set connected 0
            set info [bt_cmd info $mac]
            if {[string match "*Connected: yes*" $info]} { set connected 1 }
            lappend devices [dict create mac $mac name $name connected $connected]
        }
    }
    return $devices
}

proc bt_connected_macs {} {
    set result {}
    foreach d [get_bt_devices_data] {
        if {[dict get $d connected]} { lappend result [dict get $d mac] }
    }
    return $result
}

proc list_paired_bt_devices {} { return [get_bt_devices_data] }
proc bt_connect {mac} { bt_cmd connect $mac }
proc bt_disconnect {mac} { bt_cmd disconnect $mac }
proc bt_power_on {} { bt_cmd power on }

# =====================================================================
# Power (via upower)
# =====================================================================

set ::power_cache      [dict create present 0 percentage 0 plugged 0 charging 0]
set ::power_cache_time 0

proc _upower_info {path} { return [_timeout_run 2 "upower -i $path"] }

proc get_power_state {} {
    global ::power_cache ::power_cache_time
    set now [clock seconds]
    if {$now - $::power_cache_time < 1} { return $::power_cache }

    set result [dict create present 0 percentage 0 plugged 0 charging 0]
    if {[auto_execok upower] eq ""} {
        set ::power_cache $result; set ::power_cache_time $now; return $result
    }

    set devices [_timeout_run 2 "upower -e"]
    if {$devices eq ""} {
        set ::power_cache $result; set ::power_cache_time $now; return $result
    }

    set bat_path ""; set ac_paths {}
    foreach line [split $devices "\n"] {
        set line [string trim $line]
        if {$line eq ""} continue
        set tail [string tolower [file tail $line]]
        if {[string match "*battery*" $tail] || [string match "bat*" $tail]} {
            if {$bat_path eq ""} { set bat_path $line }
        } elseif {[string match "*line*" $tail] || [string match "*ac*" $tail] ||
                  [string match "*mains*" $tail] || [string match "*adp*" $tail]} {
            lappend ac_paths $line
        }
    }

    if {$bat_path ne ""} {
        set info [_upower_info $bat_path]
        if {$info ne ""} {
            set pct 0; set state ""
            foreach line [split $info "\n"] {
                set line [string trim $line]
                if {[regexp {^percentage:\s+(\d+)%} $line -> p]} { set pct $p }
                if {[regexp {^state:\s+(\S+)} $line -> s]} { set state $s }
            }
            dict set result present 1; dict set result percentage $pct
            if {$state in {charging fully-charged}} { dict set result plugged 1 }
            if {$state eq "charging"} { dict set result charging 1 }
        }
    }

    foreach ap $ac_paths {
        set ainfo [_upower_info $ap]
        if {$ainfo eq ""} continue
        if {[regexp {online:\s+yes} $ainfo]} { dict set result plugged 1; break }
    }

    set ::power_cache $result; set ::power_cache_time $now
    return $result
}

# Internet Check
set ::internet_result 0
set ::internet_pending 0

proc check_internet_bg {} {
    if {$::internet_pending} { return }
    set iface [get_wifi_iface]
    if {$iface eq ""} { set ::internet_result 0; return }
    set out_file "/tmp/systemui-ping-$$-$::internet_pending.txt"
    catch {file delete $out_file}
    set ::internet_pending 1
    catch { exec sh -c "ping -c 1 -W 1 -I $iface 8.8.8.8 > $out_file 2>&1 || true" < /dev/null & }
    after 1800 [list check_internet_done $out_file]
}

proc check_internet_done {out_file} {
    set ::internet_pending 0
    set content ""
    if {[file exists $out_file]} {
        catch { set f [open $out_file r]; set content [read $f]; close $f }
        catch {file delete $out_file}
    }
    if {[string match "*1 received*" $content] || [string match "*1 packets received*" $content] || [string match "*1 packet received*" $content]} {
        set ::internet_result 1
    } else { set ::internet_result 0 }
}

# =====================================================================
# Taskbar Window Tracking
# =====================================================================

array set TASKBAR_WINDOWS {}
set TASKBAR_POLL_MS 1500

proc scan_all_windows {} {
    if {[auto_execok xprop] eq ""} { return {} }
    if {[catch {exec xprop -root _NET_CLIENT_LIST < /dev/null} out]} { return {} }

    set ids {}
    foreach hex [regexp -all -inline {0x[0-9a-fA-F]+} $out] {
        set id [expr {$hex}]          ;# decimal, same format xdotool uses
        if {[window_wants_taskbar $id]} { lappend ids $id }
    }
    return $ids
}

proc window_wants_taskbar {id} {
    # Window type and state
    if {[catch {exec xprop -id $id _NET_WM_WINDOW_TYPE _NET_WM_STATE < /dev/null} props]} { return 0 }

    # Windows that ask not to be on the taskbar (docks, panels, tooltips…)
    if {[string match "*_NET_WM_STATE_SKIP_TASKBAR*" $props]} { return 0 }

    # Only normal windows and dialogs (if the type is set at all)
    if {[regexp -line {^_NET_WM_WINDOW_TYPE\(ATOM\) = (.*)$} $props -> types]} {
        if {![string match "*_NET_WM_WINDOW_TYPE_NORMAL*" $types] &&
            ![string match "*_NET_WM_WINDOW_TYPE_DIALOG*" $types]} { return 0 }
    }

    # Must currently be on screen, or minimized (HIDDEN) by the user
    if {[catch {exec xwininfo -id $id < /dev/null} info]} { return 0 }
    if {[regexp {Map State: (\w+)} $info -> ms] && $ms ne "IsViewable"
        && ![string match "*_NET_WM_STATE_HIDDEN*" $props]} { return 0 }

    return 1
}

proc find_icon_for_title {title} {
    global APP_LIST
    if {$title eq ""} { return "" }
    set ltitle [string tolower $title]
    foreach app $APP_LIST {
        lassign $app sn dn ic
        if {$ic eq ""} continue
        if {[string tolower $dn] eq $ltitle || [string tolower $sn] eq $ltitle} { return $ic }
    }
    foreach app $APP_LIST {
        lassign $app sn dn ic
        if {$ic eq ""} continue
        set ldn [string tolower $dn]; set lsn [string tolower $sn]
        if {$ldn ne "" && [string first $ldn $ltitle] >= 0} { return $ic }
        if {$lsn ne "" && [string first $lsn $ltitle] >= 0} { return $ic }
    }
    return ""
}

proc should_ignore_window {title} {
    if {$title eq "SystemUI" || [string match "__systemui_*" $title] || $title eq "" || $title eq "xmessage"} { return 1 }
    return 0
}

proc refresh_taskbar_from_x11 {} {
    global TASKBAR_WINDOWS
    array set current {}
    foreach id [scan_all_windows] {
        set title ""
        if {[catch {exec xdotool getwindowname $id < /dev/null} title]} { continue }
        if {[should_ignore_window $title]} { continue }
        set current($id) $title
    }
    set changed 0
    foreach id [array names TASKBAR_WINDOWS] {
        if {![info exists current($id)]} { unset TASKBAR_WINDOWS($id); set changed 1 }
    }
    foreach id [array names current] {
        if {![info exists TASKBAR_WINDOWS($id)]} { set TASKBAR_WINDOWS($id) $current($id); set changed 1 }
    }
    if {$changed} { draw_taskbar }
    after $::TASKBAR_POLL_MS refresh_taskbar_from_x11
}

proc draw_taskbar {} {
    global TASKBAR_WINDOWS
    if {![winfo exists .taskbarWin.apps]} { return }
    foreach w [winfo children .taskbarWin.apps] { destroy $w }
    foreach id [lsort [array names TASKBAR_WINDOWS]] {
        set title $TASKBAR_WINDOWS($id)
        set icon_file [find_icon_for_title $title]
        set safe_id [string map {"0x" ""} $id]
        regsub -all {[^a-zA-Z0-9_]} $safe_id "_" safe_id
        set have_icon 0
        if {$icon_file ne "" && [file exists $icon_file]} {
            if {[scale_icon $icon_file 24 "#222222" "tbi_${safe_id}"]} { set have_icon 1 }
        }
        set btn ".taskbarWin.apps.btn_${safe_id}"
        if {$have_icon} {
            button $btn -image "tbi_${safe_id}" -bg #222222 -relief flat -activebackground #333333 -padx 6 -pady 2 -command [list taskbar_activate $id]
        } else {
            set short $title
            if {[string length $short] > 16} { set short "[string range $short 0 13]…" }
            button $btn -text $short -bg #222222 -fg white -relief flat -activebackground #333333 -font {Sans 9} -padx 8 -pady 4 -command [list taskbar_activate $id]
        }
        pack $btn -side left -padx 3 -pady 4
    }
}

proc taskbar_activate {win_id} {
    if {[auto_execok xdotool] ne ""} { catch {exec xdotool windowactivate $win_id < /dev/null} }
}

proc launch_app {short_name} {
    global UTIL_DIR
    set cs_script "$UTIL_DIR/$short_name/util_start.cs"
    set sh_script "$UTIL_DIR/$short_name/util_start_sh.sh"
    if {[file exists $cs_script]} {
        execute_command "controlscriptrun.sh -f \"$cs_script\""
    } elseif {[file exists $sh_script]} {
        execute_command "sh \"$sh_script\""
    } else {
        tk_confirm "No start script found for $short_name"
        return
    }
    hide_app_grid
}

load_language

# ==================== UI ====================

set screen_w [winfo screenwidth .]
set screen_h [winfo screenheight .]
set desktop_h [expr {$screen_h - $TASKBAR_H}]

wm title . "SystemUI"
. configure -bg black
wm geometry . "${screen_w}x${desktop_h}+0+0"

if {[catch {wm attributes . -type desktop} err]} {
    wm overrideredirect . 1
    proc _keep_desktop_at_bottom {} { catch {lower .}; after 1000 _keep_desktop_at_bottom }
    after 500 _keep_desktop_at_bottom
}
wm attributes . -topmost 0
lower .

set canvas [canvas .bg -bg black -highlightthickness 0]
place $canvas -relx 0 -rely 0 -relwidth 1 -relheight 1

foreach wp {/ckrnl/data/wallpaper/wallpaper.png /ckrnl/data/wallpaper/wallpaper.jpg /ckrnl/data/wallpaper/wallpaper1.png /ckrnl/data/wallpaper/wallpaper1.jpg} {
    if {[file exists $wp]} {
        if {[scale_image_to_fit $wp $screen_w $desktop_h wallpaperImg]} {
            $canvas create image 0 0 -anchor nw -image wallpaperImg
        }
        break
    }
}

# ---- TASKBAR ----
toplevel .taskbarWin
wm overrideredirect .taskbarWin 1
wm title .taskbarWin "__systemui_taskbar__"
wm geometry .taskbarWin "${screen_w}x${TASKBAR_H}+0+[expr {$screen_h - $TASKBAR_H}]"
.taskbarWin configure -bg #111111

button .taskbarWin.start -text "[gs menu]" -font {Sans 10} -bg #222222 -fg white -activebackground #333333 -relief flat -width 3 -command toggle_app_grid
pack .taskbarWin.start -side left -padx 8 -pady 4

label .taskbarWin.clock -text "00:00" -bg #111111 -fg white -font {Monospace 11}
pack .taskbarWin.clock -side right -padx 12

label .taskbarWin.wifi      -bg #111111 -fg #d0d0d0 -font {Sans 9} -image "" -text ""
label .taskbarWin.bt        -bg #111111 -fg #d0d0d0 -font {Sans 9} -image "" -text ""
label .taskbarWin.power     -bg #111111 -fg #d0d0d0 -font {Sans 9} -image "" -text ""
label .taskbarWin.powerText -bg #111111 -fg white    -font {Sans 9} -text ""

pack .taskbarWin.wifi      -side right -padx {6 6}
pack .taskbarWin.bt        -side right -padx {6 6}
pack .taskbarWin.powerText -side right -padx {6 2}
pack .taskbarWin.power     -side right -padx {10 0}

frame .taskbarWin.apps -bg #111111
pack .taskbarWin.apps -side left -fill x -expand 1 -padx 4

proc update_clock {} {
    .taskbarWin.clock configure -text [clock format [clock seconds] -format "%H:%M"]
    after 1000 update_clock
}

# ==================== INDICATOR UPDATES ====================

set ::wifi_icon_last ""
set ::bt_icon_last   ""
set ::power_icon_last ""

proc update_wifi_indicator {} {
    global ::wifi_icon_last
    set iface [get_wifi_iface]
    if {$iface eq ""} {
        .taskbarWin.wifi configure -image "" -text ""
        set ::wifi_icon_last ""
        return
    }

    set state [get_wifi_state]
    set connected [dict get $state connected]
    set internet  [dict get $state internet]
    set signal    [dict get $state signal]

    set icon_name ""
    set fallback  "WiFi"
    if {!$connected} {
        set icon_name "wifi-off"; set fallback "WiFi off"
    } elseif {!$internet} {
        set icon_name "wifi-noinet"; set fallback "WiFi !"
    } else {
        set lvl 1
        if {$signal >= 66} { set lvl 3 } elseif {$signal >= 33} { set lvl 2 }
        set icon_name "wifi-${lvl}"; set fallback "WiFi"
    }

    if {$icon_name eq $::wifi_icon_last} { return }
    set ::wifi_icon_last $icon_name

    if {[load_status_icon $icon_name 20 "tb_wifi_img"]} {
        .taskbarWin.wifi configure -image "tb_wifi_img" -text ""
    } else {
        if {[lsearch -exact [image names] "tb_wifi_img"] >= 0} { catch {image delete tb_wifi_img} }
        .taskbarWin.wifi configure -image "" -text $fallback
    }
}

proc update_bt_indicator {} {
    global ::bt_icon_last
    if {![bt_check_available]} {
        .taskbarWin.bt configure -image "" -text ""
        set ::bt_icon_last ""
        return
    }
    set conn [bt_connected_macs]
    if {[llength $conn] == 0} {
        .taskbarWin.bt configure -image "" -text ""
        set ::bt_icon_last ""
        return
    }
    if {$::bt_icon_last eq "bt-on"} { return }
    set ::bt_icon_last "bt-on"
    if {[load_status_icon "bluetooth" 20 "tb_bt_img"]} {
        .taskbarWin.bt configure -image "tb_bt_img" -text ""
    } else {
        .taskbarWin.bt configure -image "" -text "BT"
    }
}

proc update_power_indicator {} {
    global ::power_icon_last
    set p [get_power_state]
    if {![dict get $p present]} {
        .taskbarWin.power     configure -image "" -text ""
        .taskbarWin.powerText configure -text ""
        set ::power_icon_last ""
        return
    }
    set pct      [dict get $p percentage]
    set plugged  [dict get $p plugged]
    set charging [dict get $p charging]

    set lvl 0
    if {$pct >= 90} { set lvl 3 } elseif {$pct >= 50} { set lvl 2 } elseif {$pct >= 20} { set lvl 1 }

    set icon_name ""
    if {$plugged || $charging} {
        foreach n [list "battery-charging-$lvl" "battery-charging" "battery-$lvl"] {
            set icon_name $n
            if {[load_status_icon $n 20 "tb_power_img"]} { break }
            set icon_name ""
        }
    } else {
        set icon_name "battery-$lvl"
        if {![load_status_icon $icon_name 20 "tb_power_img"]} { set icon_name "" }
    }

    if {$icon_name ne "" && $icon_name ne $::power_icon_last} {
        .taskbarWin.power configure -image "tb_power_img" -text ""
        set ::power_icon_last $icon_name
    } elseif {$icon_name eq ""} {
        .taskbarWin.power configure -image "" -text ""
        set ::power_icon_last ""
    }

    set txt "${pct}%"
    if {$plugged} { set txt "${pct}% ⚡" }
    .taskbarWin.powerText configure -text $txt
}

# ==================== STAGGERED POLLING ====================

proc poll_status_wifi {} {
    catch {update_wifi_indicator}
    after 1000 poll_status_bt
}
proc poll_status_bt {} {
    catch {update_bt_indicator}
    after 1000 poll_status_power
}
proc poll_status_power {} {
    catch {update_power_indicator}
    after 3000 poll_status_wifi
}
proc poll_internet {} {
    catch {check_internet_bg}
    after 5000 poll_internet
}

# ==================== SETTINGS PANEL ====================

toplevel .settingsPanel -bg #1a1a1a
wm withdraw .settingsPanel
wm overrideredirect .settingsPanel 1
wm attributes .settingsPanel -topmost 1
wm title .settingsPanel "__systemui_settings__"

label .settingsPanel.title -text [gs system-settings] -bg #1a1a1a -fg white -font {Sans 10 bold}
pack .settingsPanel.title -pady {8 4} -padx 10 -anchor w

catch {
    ttk::style configure TNotebook        -background #1a1a1a -borderwidth 0
    ttk::style configure TNotebook.Tab    -background #2a2a2a -foreground white -padding {10 4}
    ttk::style map TNotebook.Tab -background [list selected #3a3a3a]
}
ttk::notebook .settingsPanel.nb
pack .settingsPanel.nb -fill both -expand 1 -padx 8 -pady {0 8}

# --- System Tab ---
frame .settingsPanel.nb.sysFrame -bg #1a1a1a
.settingsPanel.nb add .settingsPanel.nb.sysFrame -text [gs tab-system]

label .settingsPanel.nb.sysFrame.volLabel -text "[gs sound-volume]: 75%" -bg #1a1a1a -fg white -font {Sans 9}
pack .settingsPanel.nb.sysFrame.volLabel -padx 10 -pady {8 0} -anchor w

scale .settingsPanel.nb.sysFrame.volSlider -from 0 -to 100 -orient horizontal -bg #1a1a1a -fg white -troughcolor #333333 -highlightthickness 0 -command update_volume
pack .settingsPanel.nb.sysFrame.volSlider -padx 10 -pady {0 8} -fill x

frame .settingsPanel.nb.sysFrame.btns -bg #1a1a1a
pack .settingsPanel.nb.sysFrame.btns -padx 10 -pady {0 10} -fill x
button .settingsPanel.nb.sysFrame.btns.reboot -text "[gs reboot]" -bg #2a2a2a -fg white -activebackground #3a3a3a -relief flat -command do_reboot
button .settingsPanel.nb.sysFrame.btns.shutdown -text "[gs shutdown]" -bg #401515 -fg #ff8080 -activebackground #502020 -relief flat -command do_shutdown
pack .settingsPanel.nb.sysFrame.btns.reboot   -side left  -expand 1 -fill x -padx {0 4}
pack .settingsPanel.nb.sysFrame.btns.shutdown -side left  -expand 1 -fill x -padx {4 0}

button .settingsPanel.nb.sysFrame.langBtn -text "RU / US" -bg #2a2a2a -fg white -activebackground #3a3a3a -relief flat -command switch_language
pack .settingsPanel.nb.sysFrame.langBtn -padx 10 -pady {0 10} -fill x

# --- WiFi Tab ---
frame .settingsPanel.nb.wifiFrame -bg #1a1a1a
.settingsPanel.nb add .settingsPanel.nb.wifiFrame -text [gs tab-wifi]
label .settingsPanel.nb.wifiFrame.status -text [gs wifi-status-checking] -bg #1a1a1a -fg #b0d0ff -font {Sans 9} -anchor w
pack .settingsPanel.nb.wifiFrame.status -padx 8 -pady {8 4} -anchor w -fill x

frame .settingsPanel.nb.wifiFrame.btnbar -bg #1a1a1a
pack .settingsPanel.nb.wifiFrame.btnbar -fill x -padx 8 -pady 4
button .settingsPanel.nb.wifiFrame.btnbar.refresh -text [gs wifi-scan] -bg #2a2a2a -fg white -relief flat -command wifi_refresh_ui
button .settingsPanel.nb.wifiFrame.btnbar.disconnect -text [gs wifi-disconnect] -bg #2a2a2a -fg white -relief flat -command wifi_disconnect_ui
pack .settingsPanel.nb.wifiFrame.btnbar.refresh    -side left -padx {0 4}
pack .settingsPanel.nb.wifiFrame.btnbar.disconnect -side left

listbox .settingsPanel.nb.wifiFrame.list -bg #222222 -fg white -selectbackground #444444 -font {Sans 9} -height 8 -borderwidth 0 -highlightthickness 0
pack .settingsPanel.nb.wifiFrame.list -fill both -expand 1 -padx 8 -pady 4
button .settingsPanel.nb.wifiFrame.connect -text [gs wifi-connect] -bg #2a5a2a -fg white -relief flat -command wifi_connect_ui
pack .settingsPanel.nb.wifiFrame.connect -fill x -padx 8 -pady {0 8}

# --- Bluetooth Tab ---
frame .settingsPanel.nb.btFrame -bg #1a1a1a
.settingsPanel.nb add .settingsPanel.nb.btFrame -text [gs tab-bt]
label .settingsPanel.nb.btFrame.status -text [gs bt-status-checking] -bg #1a1a1a -fg #b0d0ff -font {Sans 9} -anchor w
pack .settingsPanel.nb.btFrame.status -padx 8 -pady {8 4} -anchor w -fill x

frame .settingsPanel.nb.btFrame.btnbar -bg #1a1a1a
pack .settingsPanel.nb.btFrame.btnbar -fill x -padx 8 -pady 4
button .settingsPanel.nb.btFrame.btnbar.refresh -text [gs bt-refresh] -bg #2a2a2a -fg white -relief flat -command bt_refresh_ui
button .settingsPanel.nb.btFrame.btnbar.power -text [gs bt-power-on] -bg #2a2a2a -fg white -relief flat -command bt_power_ui
pack .settingsPanel.nb.btFrame.btnbar.refresh -side left -padx {0 4}
pack .settingsPanel.nb.btFrame.btnbar.power   -side left

listbox .settingsPanel.nb.btFrame.list -bg #222222 -fg white -selectbackground #444444 -font {Sans 9} -height 8 -borderwidth 0 -highlightthickness 0
pack .settingsPanel.nb.btFrame.list -fill both -expand 1 -padx 8 -pady 4

frame .settingsPanel.nb.btFrame.actions -bg #1a1a1a
pack .settingsPanel.nb.btFrame.actions -fill x -padx 8 -pady {0 8}
button .settingsPanel.nb.btFrame.actions.connect -text [gs bt-connect] -bg #2a5a2a -fg white -relief flat -command bt_connect_ui
button .settingsPanel.nb.btFrame.actions.disconnect -text [gs bt-disconnect] -bg #5a2a2a -fg white -relief flat -command bt_disconnect_ui
pack .settingsPanel.nb.btFrame.actions.connect    -side left -expand 1 -fill x -padx {0 4}
pack .settingsPanel.nb.btFrame.actions.disconnect -side left -expand 1 -fill x -padx {4 0}

set ::wifi_networks {}
set ::bt_devices {}

proc tk_getString {args} {
    array set opts {-title [gs dlg-input] -show ""}
    array set opts $args
    set w .getStringDlg
    catch {destroy $w}
    toplevel $w -bg #1a1a1a
    wm title $w $opts(-title)
    wm overrideredirect $w 1
    wm attributes $w -topmost 1
    wm geometry $w "300x120+[expr {([winfo screenwidth .]-300)/2}]+[expr {([winfo screenheight .]-120)/2}]"
    label $w.lbl -text $opts(-title) -bg #1a1a1a -fg white
    pack $w.lbl -pady {10 4}
    entry $w.ent -show $opts(-show) -bg #222222 -fg white -insertbackground white
    pack $w.ent -padx 10 -fill x
    focus $w.ent
    set ::getStringResult ""
    frame $w.btns -bg #1a1a1a
    pack $w.btns -pady 8
    button $w.btns.ok -text [gs dlg-ok] -bg #2a2a2a -fg white -relief flat -command { set ::getStringResult [.getStringDlg.ent get]; destroy .getStringDlg }
    button $w.btns.cancel -text [gs dlg-cancel] -bg #2a2a2a -fg white -relief flat -command { set ::getStringResult ""; destroy .getStringDlg }
    pack $w.btns.ok $w.btns.cancel -side left -padx 4
    bind $w.ent <Return> { .getStringDlg.btns.ok invoke }
    bind $w <Escape> { set ::getStringResult ""; destroy .getStringDlg }
    tkwait window $w
    return $::getStringResult
}

proc wifi_refresh_ui {} {
    set iface [get_wifi_iface]
    set lb .settingsPanel.nb.wifiFrame.list
    $lb delete 0 end

    if {$iface eq ""} {
        .settingsPanel.nb.wifiFrame.status configure -text [gs wifi-not-found]
        .settingsPanel.nb.wifiFrame.btnbar.refresh configure -state disabled
        .settingsPanel.nb.wifiFrame.btnbar.disconnect configure -state disabled
        .settingsPanel.nb.wifiFrame.connect configure -state disabled
        return
    } else {
        .settingsPanel.nb.wifiFrame.btnbar.refresh configure -state normal
        .settingsPanel.nb.wifiFrame.btnbar.disconnect configure -state normal
        .settingsPanel.nb.wifiFrame.connect configure -state normal
    }

    .settingsPanel.nb.wifiFrame.status configure -text [gs wifi-status-scanning]
    update idletasks
    set nets [scan_wifi_networks]
    set ::wifi_networks $nets
    foreach net $nets {
        set ssid [dict get $net ssid]; set sig [dict get $net signal]; set sec [dict get $net secure]
        set mark ""
        if {$sec} { set mark " 🔒" }
        $lb insert end "${ssid}${mark}  (${sig} dBm)"
    }
    set st [get_wifi_state]
    if {[dict get $st connected]} {
        .settingsPanel.nb.wifiFrame.status configure -text "[gs wifi-status-connected][dict get $st ssid] ([dict get $st signal]%)"
    } else {
        .settingsPanel.nb.wifiFrame.status configure -text [gs wifi-status-notconnected]
    }
}

proc wifi_connect_ui {} {
    set iface [get_wifi_iface]
    if {$iface eq ""} { return }
    set lb .settingsPanel.nb.wifiFrame.list
    set sel [$lb curselection]
    if {$sel eq ""} { return }
    set idx [lindex $sel 0]
    set net [lindex $::wifi_networks $idx]
    if {$net eq ""} { return }
    set ssid [dict get $net ssid]; set sec [dict get $net secure]; set pass ""
    if {$sec} {
        set pass [tk_getString -title "[gs wifi-password-title]$ssid" -show "*"]
        if {$pass eq ""} { return }
    }
    .settingsPanel.nb.wifiFrame.status configure -text "[gs wifi-status-connecting]$ssid..."
    update idletasks
    if {[connect_wifi $ssid $pass]} {
        after 2000 [list wifi_refresh_ui]
    } else {
        tk_confirm "[gs wifi-error-failed]$ssid"
    }
}

proc wifi_disconnect_ui {} {
    if {[get_wifi_iface] eq ""} { return }
    disconnect_wifi
    .settingsPanel.nb.wifiFrame.status configure -text [gs wifi-status-disconnected]
}

proc bt_refresh_ui {} {
    set lb .settingsPanel.nb.btFrame.list
    $lb delete 0 end

    if {![bt_check_available]} {
        .settingsPanel.nb.btFrame.status configure -text [gs bt-not-found]
        .settingsPanel.nb.btFrame.btnbar.refresh configure -state disabled
        .settingsPanel.nb.btFrame.btnbar.power configure -state disabled
        .settingsPanel.nb.btFrame.actions.connect configure -state disabled
        .settingsPanel.nb.btFrame.actions.disconnect configure -state disabled
        return
    } else {
        .settingsPanel.nb.btFrame.btnbar.refresh configure -state normal
        .settingsPanel.nb.btFrame.btnbar.power configure -state normal
        .settingsPanel.nb.btFrame.actions.connect configure -state normal
        .settingsPanel.nb.btFrame.actions.disconnect configure -state normal
    }

    set devs [list_paired_bt_devices]
    set ::bt_devices $devs
    foreach d $devs {
        set mark ""
        if {[dict get $d connected]} { set mark [gs bt-status-connected] }
        $lb insert end "[dict get $d name] ([dict get $d mac])${mark}"
    }
    .settingsPanel.nb.btFrame.status configure -text "[llength $devs][gs bt-status-paired]"
}

proc bt_connect_ui {} {
    if {![bt_check_available]} { return }
    set lb .settingsPanel.nb.btFrame.list
    set sel [$lb curselection]
    if {$sel eq ""} { return }
    set d [lindex $::bt_devices [lindex $sel 0]]
    if {$d eq ""} { return }
    .settingsPanel.nb.btFrame.status configure -text "[gs bt-status-connecting][dict get $d name]..."
    update idletasks
    bt_connect [dict get $d mac]
    after 1000 bt_refresh_ui
}

proc bt_disconnect_ui {} {
    if {![bt_check_available]} { return }
    set lb .settingsPanel.nb.btFrame.list
    set sel [$lb curselection]
    if {$sel eq ""} { return }
    set d [lindex $::bt_devices [lindex $sel 0]]
    if {$d eq ""} { return }
    bt_disconnect [dict get $d mac]
    after 800 bt_refresh_ui
}

proc bt_power_ui {} {
    if {![bt_check_available]} { return }
    bt_power_on
    after 1000 bt_refresh_ui
}

set settingsPanelOpen 0
set ::vol_setting 0
set ::appGridAnimating 0

proc toggle_settings_panel {} {
    global settingsPanelOpen appGridOpen vol_setting screen_w screen_h
    if {$settingsPanelOpen} {
        wm withdraw .settingsPanel; set settingsPanelOpen 0
    } else {
        if {$appGridOpen} { hide_app_grid; set appGridOpen 0 }
        set sw [winfo screenwidth .]; set sh [winfo screenheight .]
        set pw 380; set ph 460
        if {$ph > [expr {$sh - 20}]} { set ph [expr {$sh - 20}] }
        set px [expr {($sw - $pw) / 2}]
        wm geometry .settingsPanel "${pw}x${ph}+${px}+10"

        set real_vol [get_system_volume]
        set vol_setting 1; .settingsPanel.nb.sysFrame.volSlider set $real_vol; set vol_setting 0
        .settingsPanel.nb.sysFrame.volLabel configure -text "[gs sound-volume]: ${real_vol}%"

        wm deiconify .settingsPanel; raise .settingsPanel
        set settingsPanelOpen 1
        
        after 100 {
            catch { wifi_refresh_ui }
            catch { bt_refresh_ui }
        }
    }
}

# ---- Hotspots ----
toplevel .hotspot
wm withdraw .hotspot
wm overrideredirect .hotspot 1
wm attributes .hotspot -topmost 1
wm title .hotspot "__systemui_hotspot__"
.hotspot configure -bg black
set hotspot_w 220; set hotspot_h 10
set hotspot_x [expr {($screen_w - $hotspot_w) / 2}]
wm geometry .hotspot "${hotspot_w}x${hotspot_h}+${hotspot_x}+0"
wm deiconify .hotspot; raise .hotspot
bind .hotspot <Button-1> { toggle_settings_panel }

set ::taskbarLowerTimer ""
set ::taskbarRaised 0

proc raise_taskbar {} {
    if {$::taskbarLowerTimer ne ""} { after cancel $::taskbarLowerTimer; set ::taskbarLowerTimer "" }
    if {!$::taskbarRaised} {
        wm attributes .taskbarWin -topmost 1
        raise .taskbarWin
        set ::taskbarRaised 1
    }
}

proc _schedule_lower_taskbar {} {
    if {$::taskbarLowerTimer ne ""} { after cancel $::taskbarLowerTimer }
    set ::taskbarLowerTimer [after 900 {
        set ::taskbarLowerTimer ""
        if {$::taskbarRaised} {
            wm attributes .taskbarWin -topmost 0
            lower .taskbarWin
            set ::taskbarRaised 0
        }
    }]
}

proc _cancel_lower_taskbar {} {
    if {$::taskbarLowerTimer ne ""} { after cancel $::taskbarLowerTimer; set ::taskbarLowerTimer "" }
}

proc _pointer_in_taskbar {} {
    global TASKBAR_H
    set x [winfo pointerx .taskbarWin]; set y [winfo pointery .taskbarWin]
    return [expr {$x >= 0 && $x < [winfo width .taskbarWin] && $y >= 0 && $y < $TASKBAR_H}]
}

bind .taskbarWin <Enter> { _cancel_lower_taskbar }
bind .taskbarWin <Leave> { if {![_pointer_in_taskbar]} { _schedule_lower_taskbar } }

toplevel .bottomHotspot
wm withdraw .bottomHotspot
wm overrideredirect .bottomHotspot 1
wm attributes .bottomHotspot -topmost 1
wm title .bottomHotspot "__systemui_botspot__"
.bottomHotspot configure -bg black
wm geometry .bottomHotspot "200x4+0+[expr {$screen_h - 4}]"
wm deiconify .bottomHotspot; raise .bottomHotspot
bind .bottomHotspot <Enter> { raise_taskbar }

# ==================== APP GRID ====================

toplevel .appGrid
wm withdraw .appGrid
wm overrideredirect .appGrid 1
wm title .appGrid "__systemui_appgrid__"
.appGrid configure -bg #0d0d0d

label .appGrid.header -text [gs applications] -bg #0d0d0d -fg white -font {Sans 18}
pack .appGrid.header -pady 20
button .appGrid.close -text "X" -bg #0d0d0d -fg white -relief flat -font {Sans 12 bold} -command hide_app_grid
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
    set col 0; set row 0; set maxcols 5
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

proc _ease_out_cubic {t} { return [expr {1.0 - pow(1.0 - $t, 3)}] }
proc _appgrid_geom {w h x} {
    if {$x < 0} { return "${w}x${h}-[expr {-$x}]+0" }
    return "${w}x${h}+${x}+0"
}

proc _animate_app_grid_x {from_x to_x duration_ms} {
    if {![winfo exists .appGrid]} { return }
    if {[wm state .appGrid] eq "withdrawn"} { return }
    set ::appGridAnimating 1
    set steps 18
    set delay [expr {int($duration_ms / $steps)}]
    if {$delay < 6} { set delay 6 }
    global screen_w screen_h
    for {set i 0} {$i <= $steps} {incr i} {
        set t [expr {double($i) / $steps}]
        set e [_ease_out_cubic $t]
        set x [expr {int($from_x + ($to_x - $from_x) * $e)}]
        wm geometry .appGrid [_appgrid_geom $screen_w $screen_h $x]
        update idletasks; update
        if {$i < $steps} { after $delay }
    }
    wm geometry .appGrid [_appgrid_geom $screen_w $screen_h $to_x]
    set ::appGridAnimating 0
}

proc show_app_grid {} {
    global screen_w screen_h
    populate_app_grid
    raise_taskbar
    _cancel_lower_taskbar
    wm geometry .appGrid [_appgrid_geom $screen_w $screen_h [expr {-$screen_w}]]
    wm deiconify .appGrid
    wm attributes .appGrid -topmost 1
    raise .appGrid
    update idletasks
    _animate_app_grid_x [expr {-$screen_w}] 0 260
}

proc hide_app_grid {} {
    global screen_w
    if {[wm state .appGrid] eq "withdrawn"} { return }
    _animate_app_grid_x 0 -$screen_w 200
    wm attributes .appGrid -topmost 0
    wm withdraw .appGrid
}

set appGridOpen 0
proc toggle_app_grid {} {
    global appGridOpen settingsPanelOpen
    if {$::appGridAnimating} { return }
    if {$appGridOpen} {
        hide_app_grid; set appGridOpen 0
    } else {
        if {$settingsPanelOpen} { toggle_settings_panel }
        show_app_grid; set appGridOpen 1
    }
}

rename hide_app_grid _hide_app_grid_inner
proc hide_app_grid {} {
    global appGridOpen
    _hide_app_grid_inner
    set appGridOpen 0
}

bind . <Escape> { hide_app_grid; if {$settingsPanelOpen} { toggle_settings_panel } }
bind .appGrid <Escape> { hide_app_grid }

# ==================== INIT ====================

update_clock
after 500 refresh_taskbar_from_x11

after 1000 poll_status_wifi
after 1500 poll_internet
after 800  update_wifi_indicator
after 800  update_bt_indicator
after 800  update_power_indicator
