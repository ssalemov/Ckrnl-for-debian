#!/usr/bin/env tclsh

package require Tk

wm title . "Utility Installer"
wm geometry . "720x500"
wm resizable . 0 0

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
    success       "#98c379"
}

. configure -bg [dict get $::colors bg_main]

proc log_msg {msg {color ""}} {
    if {$color eq ""} { set color [dict get $::colors text_primary] }
    .log_view configure -state normal
    .log_view insert end "$msg\n"
    .log_view tag add "last_msg" "end - 2 lines" "end - 1 char"
    .log_view tag configure "last_msg" -foreground $color
    .log_view yview end
    .log_view configure -state disabled
    update
}

# Header Bar
frame .header -bg [dict get $::colors bg_dark]
pack .header -side top -fill x

label .header.title -text "Package Utility Installer" -font "TkDefaultFont 12 bold" \
    -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_dark]
pack .header.title -side left -padx 15 -pady 10

# Content Container
frame .main_frame -bg [dict get $::colors bg_main]
pack .main_frame -side top -fill both -expand true -padx 15 -pady 15

# Install app Button Frame
frame .action_frame -bg [dict get $::colors bg_main]
pack .action_frame -in .main_frame -side top -fill x -pady {0 10}

button .action_frame.btn_install -text "Install app" -font "TkDefaultFont 10 bold" \
    -bg [dict get $::colors accent] -activebackground [dict get $::colors accent_hover] \
    -fg white -activeforeground white -relief flat -bd 0 -padx 16 -pady 8 \
    -command start_installation
pack .action_frame.btn_install -side left

# Path Selection Frame
frame .path_frame -bg [dict get $::colors bg_main]
pack .path_frame -in .main_frame -side top -fill x -pady 5

label .path_frame.label -text ".cutil Package Path:" -font "TkDefaultFont 9 bold" \
    -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_main]
pack .path_frame.label -anchor w -pady {0 4}

frame .path_entry_row -bg [dict get $::colors bg_main]
pack .path_entry_row -in .path_frame -side top -fill x

entry .path_entry -font "TkDefaultFont 9" -bg [dict get $::colors bg_entry] \
    -fg [dict get $::colors text_primary] -insertbackground [dict get $::colors text_primary] \
    -relief flat -bd 4 -highlightthickness 1 -highlightbackground [dict get $::colors border_color]
pack .path_entry -in .path_entry_row -side left -fill x -expand true -padx {0 8}

button .path_entry_row.btn_browse -text "Browse..." -font "TkDefaultFont 9 bold" \
    -bg [dict get $::colors bg_sidebar] -activebackground [dict get $::colors bg_dark] \
    -fg [dict get $::colors text_primary] -activeforeground white \
    -relief flat -bd 0 -padx 12 -pady 4 -command browse_cutil
pack .path_entry_row.btn_browse -side right

# Log / Console View Frame
frame .log_frame -bg [dict get $::colors bg_main]
pack .log_frame -in .main_frame -side top -fill both -expand true -pady {15 0}

label .log_frame.label -text "Installation Log:" -font "TkDefaultFont 9 bold" \
    -fg [dict get $::colors text_secondary] -bg [dict get $::colors bg_main]
pack .log_frame.label -anchor w -pady {0 4}

text .log_view -bg [dict get $::colors bg_entry] -fg [dict get $::colors text_primary] \
    -font "TkFixedFont 9" -relief flat -bd 0 -highlightthickness 1 \
    -highlightbackground [dict get $::colors border_color] -state disabled -wrap word

scrollbar .log_scroll -command ".log_view yview" -orient vertical \
    -bg [dict get $::colors bg_sidebar] -troughcolor [dict get $::colors bg_dark] \
    -activebackground [dict get $::colors accent] -relief flat -bd 0 -width 10
.log_view configure -yscrollcommand ".log_scroll set"

pack .log_scroll -in .log_frame -side right -fill y
pack .log_view -in .log_frame -side left -fill both -expand true

proc browse_cutil {} {
    set types {
        {"cutil Archives" {.cutil}}
        {"All Files" *}
    }
    set file [tk_getOpenFile -filetypes $types -title "Select .cutil Package"]
    if {$file ne ""} {
        .path_entry delete 0 end
        .path_entry insert 0 $file
    }
}

proc ask_confirmation {title text action_btn_text} {
    set dlg [toplevel .confirm_dlg -bg [dict get $::colors bg_dark]]
    wm title $dlg $title
    wm geometry $dlg "380x160"
    wm resizable $dlg 0 0
    wm transient $dlg .
    grab set $dlg

    set ::dlg_result 0

    label $dlg.lbl -text $text -bg [dict get $::colors bg_dark] \
        -fg [dict get $::colors text_primary] -font "TkDefaultFont 9 bold" -justify center -wraplength 340
    pack $dlg.lbl -expand true -fill both -padx 15 -pady 15

    frame $dlg.btns -bg [dict get $::colors bg_dark]
    button $dlg.btns.ok -text $action_btn_text -bg [dict get $::colors accent] \
        -activebackground [dict get $::colors accent_hover] -fg white \
        -relief flat -bd 0 -padx 12 -pady 4 \
        -command "set ::dlg_result 1; destroy $dlg"
    button $dlg.btns.cancel -text "Cancel" -bg [dict get $::colors danger] \
        -activebackground [dict get $::colors danger_hover] -fg white \
        -relief flat -bd 0 -padx 12 -pady 4 \
        -command "set ::dlg_result 0; destroy $dlg"

    pack $dlg.btns.cancel $dlg.btns.ok -side right -padx 8 -pady 10
    pack $dlg.btns -fill x -padx 10

    vwait ::dlg_result
    return $::dlg_result
}

proc cleanup_tmp {} {
    catch { exec sudo -E rm -rf /tmp/installer_tmp /tmp/installer_tmp_data }
}

proc ensure_system_directories {} {
    catch { exec sudo -E mkdir -p /ckrnl/installed_util }
    catch { exec sudo -E mkdir -p /ckrnl/util_data }
    catch { exec sudo -E mkdir -p /ckrnl/utils }
}

proc refresh_systemui {} {
    log_msg "Refreshing SystemUI desktop..."
    catch {exec sh -c "pkill -f 'wish /ckrnl/data/systemui/systemui-desktop.tcl'"}
    after 800
    catch {
        exec sh -c "nohup wish /ckrnl/data/systemui/systemui-desktop.tcl > /dev/null 2>&1 &"
    }
    log_msg "SystemUI restarted." [dict get $::colors success]
}

proc start_installation {} {
    set file_dir [.path_entry get]

    if {![file exists $file_dir]} {
        log_msg "File does not exist. Error code: 1" [dict get $::colors danger]
        return
    }
    if {[file isdirectory $file_dir]} {
        log_msg "This is a directory. Wrong file. Error code: 4" [dict get $::colors danger]
        return
    }

    log_msg "Processing package..."

    ensure_system_directories
     
    if {[catch {exec mkdir -p /tmp/installer_tmp} err]} {
        log_msg "Cannot create temporary directory. Error: $err" [dict get $::colors danger]
        return
    }

    # Extract .cutil package
    if {[catch {exec sudo -E tar -xf $file_dir -C /tmp/installer_tmp/} err]} {
        log_msg "Util is not installed. Error: 2. Maybe util is corrupted." [dict get $::colors danger]
        #cleanup_tmp
        return
    }

    # Adjust permissions so TCL can inspect files inside /tmp/installer_tmp
    catch { exec sudo -E chmod -R 777 /tmp/installer_tmp }

    # Certificate Check
    set cert_file "/tmp/installer_tmp/certificate.ctrlcheck"
    if {![file exists $cert_file]} {
        log_msg "Util don't have a certificate. It can be a mawlare. Error code: 5." [dict get $::colors danger]
        cleanup_tmp
        return
    }

    # Extract names
    if {[file exists "/tmp/installer_tmp/name_util"] && [file exists "/tmp/installer_tmp/name_util_short"]} {
        set name [string trim [read [open "/tmp/installer_tmp/name_util" r]]]
        set short_name [string trim [read [open "/tmp/installer_tmp/name_util_short" r]]]
    } else {
        log_msg "Oops, util is not named. Util is not installed. Error 3." [dict get $::colors danger]
        cleanup_tmp
        return
    }

    set target_folder "/ckrnl/installed_util/$short_name"

    # Check if folder already exists in /ckrnl/installed_util
    if {[file isdirectory $target_folder]} {
        # UPDATE FLOW
        set choice [ask_confirmation "Update Utility" "$name \n Update this util?" "Update"]
        if {!$choice} {
            log_msg "Util is not updated. You didn't accept the permission." [dict get $::colors text_secondary]
            cleanup_tmp
            return
        }

        log_msg "Updating util..."
        if {[catch {exec sudo -E sh -c "cp -r /tmp/installer_tmp/* \"$target_folder/\""} err]} {
            log_msg "Installer cannot update util. Try again. Error code 8." [dict get $::colors danger]
            cleanup_tmp
            return
        }

        log_msg "Last process..."
        cleanup_tmp

        if {![catch {exec sudo -E cp $file_dir /ckrnl/utils/}]} {
            log_msg "Util is updated." [dict get $::colors success]
        } else {
            log_msg "Util can't be updated. Try again. Error code 9." [dict get $::colors danger]
        }

    } else {
        # INSTALL FLOW
        set choice [ask_confirmation "Install Utility" "$name \n Install this util?" "Install"]
        if {!$choice} {
            log_msg "Util is not installed. You didn't accept the permission." [dict get $::colors text_secondary]
            cleanup_tmp
            return
        }

        set data_existing 0
        if {[file isdirectory "/tmp/installer_tmp/data"]} {
            log_msg "Copying data..."
            exec sudo -E mkdir -p /tmp/installer_tmp_data
            exec sudo -E cp -r /tmp/installer_tmp/data /tmp/installer_tmp_data/
            exec sudo -E rm -rf /tmp/installer_tmp/data
            set data_existing 1
        }

        log_msg "Installing util..."
        exec sudo -E mkdir -p $target_folder
        if {[catch {exec sudo -E sh -c "cp -r /tmp/installer_tmp/* \"$target_folder/\""} err]} {
            log_msg "Oops, util is not installed. Try to again install. Error code: 6" [dict get $::colors danger]
            cleanup_tmp
            return
        }

        if {$data_existing} {
            exec sudo -E mkdir -p "/ckrnl/util_data/$short_name"
            if {[catch {exec sudo -E sh -c "cp -r /tmp/installer_tmp_data/data/* \"/ckrnl/util_data/$short_name/\""} err]} {
                log_msg "Oops, data of util is corrupted. Try again to install. Error code 7." [dict get $::colors danger]
                cleanup_tmp
                return
            }
        }

        log_msg "Last process..."
        cleanup_tmp
        if {![catch {exec sudo -E cp $file_dir /ckrnl/utils/}]} {
            log_msg "Util is installed." [dict get $::colors success]
            refresh_systemui
        } else {
            log_msg "Util cannot be installed. Try again. Error code 9." [dict get $::colors danger]
        }
    }
}

wm protocol . WM_DELETE_WINDOW {
    cleanup_tmp
    exit 0
}
