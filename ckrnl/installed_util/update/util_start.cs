#csgui
import net.csg
import json.csg

get_theme from OneTheme theme

window main "Software updates"; run in 520 400

set_text main_text "Software Update" 1
set_text version "$(awk '{print $1}' /var/fingerprint | tr -d '\n')" 1
set_button check_updates "Check for updates"

set position main_text -side top -y 5
set position version -side center
set position check_updates -side bottom -y 10

decorate main theme default 

trig(button check_updates, -click 1) {
    var $(awk '{print $1}' /var/fingerprint | tr -d '\n') to current_ver
    var $(cat /var/fingerprint) to current_build
    net cat https://raw.githubusercontent.com/ssalemov/ControlOCUpdate/refs/heads/main/UpdateControlOC.json to raw_response
    json raw_response key "available_version" to current_av
    json raw_response group "Update_OC_v[current_av]" to current_json
    json current_json key "version_update" to net_build
    json current_json key "changelog" to changelog_url
    json current_json key "file_update" to update_url
    json current_json key "version" to new_ver_pretty
    net cat changelog_url to changelog_text
    net size update_url to update_size

    tcl {
        if {$::cs_var_current_build eq $::cs_var_net_build} {
            tk_messageBox -message "Already up to date" -icon info
            return
        }
    }
    
    set_text new_update_available "New version is available" 1
    set position new_update_available -side top -y 70
    set_text version "v[new_ver_pretty]" 1
    
    tcl {
        $w configure -text "Install update" -command {
            pack forget .main.l_new_update_available
            pack forget .main.b_check_updates
            pack forget .main.l_version

            set txt $::cs_var_changelog_text
            if {[string length $txt] == 0} { set txt "Changelog not available." }
            label .main.l_changelog -text $txt -wraplength 480 -justify left
            pack .main.l_changelog -pady 10

            label .main.l_info -text "Build: $::cs_var_net_build | Size: $::cs_var_update_size bytes"
            pack .main.l_info -pady 5

            ttk::progressbar .main.pb -orient horizontal -length 400 -mode indeterminate
            pack .main.pb -pady 10
            .main.pb start 10

            # Запускаем net.csg в фоне!
            set net_script [file join [file dirname $::cs_file] net.csg]
            set cmd [list bash $net_script __exec__ cat $::cs_var_update_url to file(/ckrnl/data/update/update.tar)]
            set pid [exec {*}$cmd &]
            
            # Ждём завершения, не вешая интерфейс
            while {[catch {exec kill -0 $pid} err] == 0} {
                update
                after 100
            }

            .main.pb stop
            destroy .main.pb
            
            label .main.l_version -text "v$::cs_var_new_ver_pretty" -font {Helvetica 14 bold}
            pack .main.l_version -side top -pady 5
            
            label .main.l_done -text "Update is ready to install. Update?"
            pack .main.l_done -pady 10

            frame .main.btn_frame
            button .main.b_sched -text "Schedule update" -command { tk_messageBox -message "Scheduled." }
            button .main.b_inst -text "Install now" -command {
                if {[catch {exec bash /ckrnl/data/update/install.sh &}]} {
                    tk_messageBox -icon error -message "Failed to run install script."
                } else {
                    tk_messageBox -message "Installing..."
                    exit
                }
            }
            pack .main.b_sched .main.b_inst -side left -padx 10
            pack .main.btn_frame -pady 10
        }
    }
}
