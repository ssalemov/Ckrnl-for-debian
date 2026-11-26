#csgui
include widgets.csg
include image.csg
get_theme from OneTheme theme

window main "Welcome to Control OC" run in 720 500
window main {
    set_text welcome_text "Welcome to Control OC!" 1
    animate welcome_text (-side center -x -600) (-side center) 800 slide

    set_button start_setup "Start >"
    animate start_setup (-side center -y 300) (-side center -y 150) 400 slide

    trig (button start_setup) {
        tcl { wm withdraw .main ; wm deiconify .lang_setup ; raise .lang_setup }
    }
}

window lang_setup "Select Language" run in 720 500
tcl { wm withdraw .lang_setup }
window lang_setup {
    set_text lang_title "Choose your language" 1
    tcl { place $::cs_wid_lang_title -x 50 -y 30 }

    tcl {
        array set ::lang_display {
            "US" "English (United States)"
            "RU" "Russian"
            "KZ" "Kazakh (кириллица)"
        }
        array set ::lang_codes {}

        listbox .lang_setup.lb -height 8 -width 35 -font TkDefaultFont -exportselection 0
        place .lang_setup.lb -x 50 -y 70 -width 350 -height 200
        
        set lang_dir "/ckrnl/data/lang"
        if {[file isdirectory $lang_dir]} {
            foreach f [lsort [glob -nocomplain -directory $lang_dir *.strings]] {
                set code [file rootname [file tail $f]]
                if {[info exists ::lang_display($code)]} {
                    set name $::lang_display($code)
                } else {
                    set name $code
                }
                .lang_setup.lb insert end $name
                set ::lang_codes($name) $code
            }
        }
        
        if {[.lang_setup.lb size] == 0} {
            foreach code {US RU KZ} {
                set name $::lang_display($code)
                .lang_setup.lb insert end $name
                set ::lang_codes($name) $code
            }
        }
        .lang_setup.lb selection set 0
    }

    set_button lang_next "Next"
    tcl { place .lang_setup.b_lang_next -x 50 -y 290 -width 250 -height 35 }

    decorate lang_setup theme default

    trig (button lang_next) {
        tcl {
            set sel [.lang_setup.lb curselection]
            if {$sel eq ""} {
                tk_messageBox -icon error -title "Error" -message "Please select a language."
                return
            }
            set name [.lang_setup.lb get $sel]
            set lang $::lang_codes($name)
            
            catch { file mkdir /ckrnl/data/lang }
            set fp [open "/ckrnl/data/lang/currentlang" w]
            puts $fp $lang
            close $fp
            
            catch {exec sh -c "pkill -f 'wish /ckrnl/data/systemui/systemui-desktop.tcl'"}
            after 800
            catch {exec sh -c "nohup wish /ckrnl/data/systemui/systemui-desktop.tcl > /dev/null 2>&1 &"}
            
            wm withdraw .lang_setup
            wm deiconify .user_setup
            raise .user_setup
        }
    }
}

window user_setup "Setup user" run in 720 500
tcl { wm withdraw .user_setup }
window user_setup {
    tcl { set_input name "Write the name" }
    tcl { set_input name_host "Write your namehost" }
    tcl { set_input password "Write your password" }
    tcl { set_input pass2 "Write password again" }

    set_button next "Next"

    tcl { place $::cs_wid_name -x 12 -y 55 -width 300 -height 24 }
    tcl { place $::cs_wid_name_host -x 12 -y 95 -width 300 -height 24 }
    tcl { place $::cs_wid_password -x 12 -y 135 -width 300 -height 24 }
    tcl { place $::cs_wid_pass2 -x 12 -y 175 -width 300 -height 24 }
    tcl { place .user_setup.b_next -x 12 -y 235 -width 300 -height 24 }

    decorate user_setup theme default

    trig (button next) {
        tcl {
            set u $::cs_val_name
            set h $::cs_val_name_host
            set p1 $::cs_val_password
            set p2 $::cs_val_pass2

            if {$u eq "" || $h eq "" || $p1 eq ""} {
                tk_messageBox -icon error -title "Error" -message "All fields are required."
                return
            }

            if {![regexp {^[a-zA-Z0-9]+$} $h]} {
                tk_messageBox -icon error -title "Error" -message "Hostname can only contain letters and numbers."
                return
            }

            if {$p1 ne $p2} {
                tk_messageBox -icon error -title "Error" -message "Passwords do not match."
                return
            }

            if {[catch {exec id -u $u} uid]} {
                if {[catch {exec sudo -n bash -c "adduser -D -s /bin/sh [list $u]"} err]} {
                    tk_messageBox -icon error -title "Error" -message "Failed to create user.\n\n$err"
                    return
                }
                
                if {[catch {exec sudo -n bash -c "echo [list "$u:$p1"] | chpasswd"} err]} {
                    catch {exec sudo -n bash -c "echo -e '[list $p1]\n[list $p1]' | passwd $u"}
                }
                
                tk_messageBox -title "Success" -message "User $u added to the system!"
            } else {
                tk_messageBox -icon warning -title "Warning" -message "User $u already exists."
            }

            wm withdraw .user_setup
            wm deiconify .tutorial
            raise .tutorial
        }
    }
}

window tutorial "Tutorial" run in 720 700
tcl { wm withdraw .tutorial }
window tutorial {
    set_text tut_title "Tutorial" 1
    tcl { place $::cs_wid_tut_title -x 50 -y 20 }

    tcl { 
        label .tutorial.intro1 -text "1. How to open center:" -font {Helvetica 12 bold} -wraplength 650 -justify left
        place .tutorial.intro1 -x 50 -y 60
    }
    tcl { set_image guide1 "guide1.png" }
    tcl { place $::cs_wid_guide1 -x 50 -y 90 }

    tcl { 
        label .tutorial.intro2 -text "2. What you can do here:" -font {Helvetica 12 bold} -wraplength 650 -justify left
        place .tutorial.intro2 -x 50 -y 320
    }
    tcl { set_image guide2 "guide2.png" }
    tcl { place $::cs_wid_guide2 -x 50 -y 350 }

    set_button finish "Finish"
    tcl { place .tutorial.b_finish -x 50 -y 600 -width 200 -height 35 }

    decorate tutorial theme default

    trig (button finish) {
        tcl { exit }
    }
}

decorate main theme default
