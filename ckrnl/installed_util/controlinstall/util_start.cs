#csgui
get_theme from OneTheme theme

set ::TARGET_DISK ""
set ::FORMAT ""
set ::INSTALL_MODE ""
set ::LOGGER ""

window welcome "Control OC Installer"; run in 620 420

set_text w_title "Welcome to Control OC Installer" 1
set_text w_info "This will install Control OC to your hard drive."
set_text w_warn "WARNING: All data on the selected disk will be erased!"
set_button w_cont "Continue"
set_button w_exit "Cancel"

set position w_title -y 15
set position w_info -y 15
set position w_warn -y 15
set position w_cont -side bottom -x 20
set position w_exit -side bottom -x 20

decorate welcome theme default

call proc run_frugal {logw} {global install_fd ::LOGGER; set ::LOGGER $logw; set install_fd [open "|sudo sh /ckrnl/installed_util/controlinstall/setup.sh /mnt/sr0/boot/corepure64.gz frugal $::TARGET_DISK 1 $::FORMAT yes no no no /mnt/sr0/cde 2>@1" r]; fconfigure $install_fd -blocking 0 -buffering line; fileevent $install_fd readable {if {[gets $install_fd line] >= 0} {$::LOGGER insert end "$line\n"; $::LOGGER see end} elseif {[eof $install_fd]} {close $install_fd; $::LOGGER insert end "\n--- Done. Reboot to use Control OC. ---\n"; $::LOGGER see end}}}

call proc run_unpack {logw} {global unpack_fd ::LOGGER; set ::LOGGER $logw; set unpack_fd [open "|sudo sh /ckrnl/installed_util/controlinstall/unpack_tcz.sh $::TARGET_DISK 2>@1" r]; fconfigure $unpack_fd -blocking 0 -buffering line; fileevent $unpack_fd readable {if {[gets $unpack_fd line] >= 0} {$::LOGGER insert end "$line\n"; $::LOGGER see end} elseif {[eof $unpack_fd]} {close $unpack_fd; $::LOGGER insert end "\n--- UnpackFrugal done. Reboot to use Control OC. ---\n"; $::LOGGER see end}}}

call proc run_install_unpack {logw} {global install_fd ::LOGGER; set ::LOGGER $logw; set install_fd [open "|sudo env INSTALL_MODE=unpackfrugal sh /ckrnl/installed_util/controlinstall/setup.sh /mnt/sr0/boot/corepure64.gz frugal $::TARGET_DISK 1 $::FORMAT yes no no no /mnt/sr0/cde 2>@1" r]; fconfigure $install_fd -blocking 0 -buffering line; fileevent $install_fd readable {if {[gets $install_fd line] >= 0} {$::LOGGER insert end "$line\n"; $::LOGGER see end} elseif {[eof $install_fd]} {close $install_fd; $::LOGGER insert end "\n--- UnpackFrugal done. Reboot to use Control OC. ---\n"; $::LOGGER see end}}}

trig (button w_exit, -click 1) {
    exit
}

trig (button w_cont, -click 1) {
    call wm withdraw .welcome
    window disk_sel "Select Target Disk"; run in 640 480

    set_text d_title "Choose disk to install Control OC:" 1
    set_text d_list "Available disks:"
    set_text d_prompt "Enter disk (example: sda):"
    set_button d_next "Next"
    set_button d_back "Back"

    call text .disk_sel.lst -height 8 -width 60
    call .disk_sel.lst insert end [exec lsblk -dpno NAME,SIZE,MODEL | grep -v loop]

    call entry .disk_sel.in -textvariable ::TARGET_DISK -width 30

    decorate disk_sel theme default

    call place .disk_sel.l_d_title  -relx 0.5 -rely 0.05 -anchor center
    call place .disk_sel.l_d_list   -relx 0.5 -rely 0.13 -anchor center
    call place .disk_sel.lst        -relx 0.5 -rely 0.38 -anchor center
    call place .disk_sel.l_d_prompt -relx 0.5 -rely 0.68 -anchor center
    call place .disk_sel.in         -relx 0.5 -rely 0.76 -anchor center
    call place .disk_sel.b_d_next   -relx 0.35 -rely 0.92 -anchor center
    call place .disk_sel.b_d_back   -relx 0.65 -rely 0.92 -anchor center

    trig (button d_next, -click 1) {
        call set ::TARGET_DISK [string map {/dev/ ""} $::TARGET_DISK]
        call wm withdraw .disk_sel
        window format_sel "Filesystem"; run in 520 340

        set_text f_title " " 1
        call .format_sel.l_f_title configure -text [format "Select filesystem for %s" $::TARGET_DISK]
        set_button f_ext4 "ext4 (recommended)"
        set_button f_ext2 "ext2"
        set_button f_vfat "vfat (FAT32)"
        set_button f_back "Back"

        decorate format_sel theme default

        call place .format_sel.l_f_title -relx 0.5 -rely 0.08 -anchor center
        call place .format_sel.b_f_ext4  -relx 0.5 -rely 0.30 -anchor center
        call place .format_sel.b_f_ext2  -relx 0.5 -rely 0.50 -anchor center
        call place .format_sel.b_f_vfat  -relx 0.5 -rely 0.70 -anchor center
        call place .format_sel.b_f_back  -relx 0.5 -rely 0.90 -anchor center

        trig (button f_ext4, -click 1) {
            call set ::FORMAT ext4
            call wm withdraw .format_sel
            window mode_ext4 "Installation Mode"; run in 580 440

            set_text m_title "Select installation mode:" 1
            set_text m_frugal_info "Frugal standard - Traditional TinyCore frugal install. Fast boot, tcz extensions load at runtime."
            set_text m_unpack_info "UnpackFrugal hybrid - Same install, then all tcz extensions are unpacked directly into the target root."
            set_button m_frugal "Frugal (standard)"
            set_button m_unpack "UnpackFrugal (hybrid)"
            set_button m_back   "Back"

            decorate mode_ext4 theme default

            call place .mode_ext4.l_m_title       -relx 0.5 -rely 0.07 -anchor center
            call place .mode_ext4.l_m_frugal_info -relx 0.5 -rely 0.26 -anchor center
            call place .mode_ext4.l_m_unpack_info -relx 0.5 -rely 0.52 -anchor center
            call place .mode_ext4.b_m_frugal      -relx 0.5 -rely 0.74 -anchor center
            call place .mode_ext4.b_m_unpack      -relx 0.5 -rely 0.84 -anchor center
            call place .mode_ext4.b_m_back        -relx 0.5 -rely 0.94 -anchor center

            trig (button m_back, -click 1) {
                call wm withdraw .mode_ext4
                call wm deiconify .format_sel
            }
            trig (button m_frugal, -click 1) {
                call set ::INSTALL_MODE frugal
                call wm withdraw .mode_ext4
                window conf_ext4_frugal "Confirm"; run in 560 440
                set_text c_title "FINAL WARNING" 1
                set_text c_info " "
                set_text c_fs " "
                set_text c_mode " "
                call .conf_ext4_frugal.l_c_info configure -text [format "All data on /dev/%s will be destroyed." $::TARGET_DISK]
                call .conf_ext4_frugal.l_c_fs   configure -text [format "Filesystem: %s" $::FORMAT]
                call .conf_ext4_frugal.l_c_mode configure -text [format "Mode: %s" $::INSTALL_MODE]
                set_button c_yes "Yes, install"
                set_button c_no  "Cancel"
                decorate conf_ext4_frugal theme default
                call place .conf_ext4_frugal.l_c_title -relx 0.5 -rely 0.10 -anchor center
                call place .conf_ext4_frugal.l_c_info  -relx 0.5 -rely 0.32 -anchor center
                call place .conf_ext4_frugal.l_c_fs    -relx 0.5 -rely 0.46 -anchor center
                call place .conf_ext4_frugal.l_c_mode  -relx 0.5 -rely 0.56 -anchor center
                call place .conf_ext4_frugal.b_c_yes   -relx 0.35 -rely 0.82 -anchor center
                call place .conf_ext4_frugal.b_c_no    -relx 0.65 -rely 0.82 -anchor center

                trig (button c_yes, -click 1) {
                    call wm withdraw .conf_ext4_frugal
                    window prog_ext4_frugal "Installing Control OC"; run in 640 300
                    set_text p_title "Installing..." 1
                    call text .prog_ext4_frugal.log -height 8 -width 65
                    decorate prog_ext4_frugal theme default
                    call place .prog_ext4_frugal.l_p_title -relx 0.5 -rely 0.08 -anchor center
                    call place .prog_ext4_frugal.log       -relx 0.5 -rely 0.55 -anchor center
                    call update idletasks
                    call run_frugal .prog_ext4_frugal.log
                }
                trig (button c_no, -click 1) {
                    exit
                }
            }
            trig (button m_unpack, -click 1) {
                call set ::INSTALL_MODE unpackfrugal
                call wm withdraw .mode_ext4
                window conf_ext4_unpack "Confirm"; run in 560 440
                set_text c_title "FINAL WARNING" 1
                set_text c_info " "
                set_text c_fs " "
                set_text c_mode " "
                call .conf_ext4_unpack.l_c_info configure -text [format "All data on /dev/%s will be destroyed." $::TARGET_DISK]
                call .conf_ext4_unpack.l_c_fs   configure -text [format "Filesystem: %s" $::FORMAT]
                call .conf_ext4_unpack.l_c_mode configure -text [format "Mode: %s" $::INSTALL_MODE]
                set_button c_yes "Yes, install"
                set_button c_no  "Cancel"
                decorate conf_ext4_unpack theme default
                call place .conf_ext4_unpack.l_c_title -relx 0.5 -rely 0.10 -anchor center
                call place .conf_ext4_unpack.l_c_info  -relx 0.5 -rely 0.32 -anchor center
                call place .conf_ext4_unpack.l_c_fs    -relx 0.5 -rely 0.46 -anchor center
                call place .conf_ext4_unpack.l_c_mode  -relx 0.5 -rely 0.56 -anchor center
                call place .conf_ext4_unpack.b_c_yes   -relx 0.35 -rely 0.82 -anchor center
                call place .conf_ext4_unpack.b_c_no    -relx 0.65 -rely 0.82 -anchor center

                trig (button c_yes, -click 1) {
                    call wm withdraw .conf_ext4_unpack
                    window prog_ext4_unpack "Installing Control OC"; run in 640 300
                    set_text p_title "Installing..." 1
                    call text .prog_ext4_unpack.log -height 8 -width 65
                    decorate prog_ext4_unpack theme default
                    call place .prog_ext4_unpack.l_p_title -relx 0.5 -rely 0.08 -anchor center
                    call place .prog_ext4_unpack.log       -relx 0.5 -rely 0.55 -anchor center
                    call update idletasks
                    call run_install_unpack .prog_ext4_unpack.log
                }
                trig (button c_no, -click 1) {
                    exit
                }
            }
        }

        trig (button f_ext2, -click 1) {
            call set ::FORMAT ext2
            call wm withdraw .format_sel
            window mode_ext2 "Installation Mode"; run in 580 440

            set_text m_title "Select installation mode:" 1
            set_text m_frugal_info "Frugal standard - Traditional TinyCore frugal install. Fast boot, tcz extensions load at runtime."
            set_text m_unpack_info "UnpackFrugal hybrid - Same install, then all tcz extensions are unpacked directly into the target root."
            set_button m_frugal "Frugal (standard)"
            set_button m_unpack "UnpackFrugal (hybrid)"
            set_button m_back   "Back"

            decorate mode_ext2 theme default

            call place .mode_ext2.l_m_title       -relx 0.5 -rely 0.07 -anchor center
            call place .mode_ext2.l_m_frugal_info -relx 0.5 -rely 0.26 -anchor center
            call place .mode_ext2.l_m_unpack_info -relx 0.5 -rely 0.52 -anchor center
            call place .mode_ext2.b_m_frugal      -relx 0.5 -rely 0.74 -anchor center
            call place .mode_ext2.b_m_unpack      -relx 0.5 -rely 0.84 -anchor center
            call place .mode_ext2.b_m_back        -relx 0.5 -rely 0.94 -anchor center

            trig (button m_back, -click 1) {
                call wm withdraw .mode_ext2
                call wm deiconify .format_sel
            }
            trig (button m_frugal, -click 1) {
                call set ::INSTALL_MODE frugal
                call wm withdraw .mode_ext2
                window conf_ext2_frugal "Confirm"; run in 560 440
                set_text c_title "FINAL WARNING" 1
                set_text c_info " "
                set_text c_fs " "
                set_text c_mode " "
                call .conf_ext2_frugal.l_c_info configure -text [format "All data on /dev/%s will be destroyed." $::TARGET_DISK]
                call .conf_ext2_frugal.l_c_fs   configure -text [format "Filesystem: %s" $::FORMAT]
                call .conf_ext2_frugal.l_c_mode configure -text [format "Mode: %s" $::INSTALL_MODE]
                set_button c_yes "Yes, install"
                set_button c_no  "Cancel"
                decorate conf_ext2_frugal theme default
                call place .conf_ext2_frugal.l_c_title -relx 0.5 -rely 0.10 -anchor center
                call place .conf_ext2_frugal.l_c_info  -relx 0.5 -rely 0.32 -anchor center
                call place .conf_ext2_frugal.l_c_fs    -relx 0.5 -rely 0.46 -anchor center
                call place .conf_ext2_frugal.l_c_mode  -relx 0.5 -rely 0.56 -anchor center
                call place .conf_ext2_frugal.b_c_yes   -relx 0.35 -rely 0.82 -anchor center
                call place .conf_ext2_frugal.b_c_no    -relx 0.65 -rely 0.82 -anchor center

                trig (button c_yes, -click 1) {
                    call wm withdraw .conf_ext2_frugal
                    window prog_ext2_frugal "Installing Control OC"; run in 640 300
                    set_text p_title "Installing..." 1
                    call text .prog_ext2_frugal.log -height 8 -width 65
                    decorate prog_ext2_frugal theme default
                    call place .prog_ext2_frugal.l_p_title -relx 0.5 -rely 0.08 -anchor center
                    call place .prog_ext2_frugal.log       -relx 0.5 -rely 0.55 -anchor center
                    call update idletasks
                    call run_frugal .prog_ext2_frugal.log
                }
                trig (button c_no, -click 1) {
                    exit
                }
            }
            trig (button m_unpack, -click 1) {
                call set ::INSTALL_MODE unpackfrugal
                call wm withdraw .mode_ext2
                window conf_ext2_unpack "Confirm"; run in 560 440
                set_text c_title "FINAL WARNING" 1
                set_text c_info " "
                set_text c_fs " "
                set_text c_mode " "
                call .conf_ext2_unpack.l_c_info configure -text [format "All data on /dev/%s will be destroyed." $::TARGET_DISK]
                call .conf_ext2_unpack.l_c_fs   configure -text [format "Filesystem: %s" $::FORMAT]
                call .conf_ext2_unpack.l_c_mode configure -text [format "Mode: %s" $::INSTALL_MODE]
                set_button c_yes "Yes, install"
                set_button c_no  "Cancel"
                decorate conf_ext2_unpack theme default
                call place .conf_ext2_unpack.l_c_title -relx 0.5 -rely 0.10 -anchor center
                call place .conf_ext2_unpack.l_c_info  -relx 0.5 -rely 0.32 -anchor center
                call place .conf_ext2_unpack.l_c_fs    -relx 0.5 -rely 0.46 -anchor center
                call place .conf_ext2_unpack.l_c_mode  -relx 0.5 -rely 0.56 -anchor center
                call place .conf_ext2_unpack.b_c_yes   -relx 0.35 -rely 0.82 -anchor center
                call place .conf_ext2_unpack.b_c_no    -relx 0.65 -rely 0.82 -anchor center

                trig (button c_yes, -click 1) {
                    call wm withdraw .conf_ext2_unpack
                    window prog_ext2_unpack "Installing Control OC"; run in 640 300
                    set_text p_title "Installing..." 1
                    call text .prog_ext2_unpack.log -height 8 -width 65
                    decorate prog_ext2_unpack theme default
                    call place .prog_ext2_unpack.l_p_title -relx 0.5 -rely 0.08 -anchor center
                    call place .prog_ext2_unpack.log       -relx 0.5 -rely 0.55 -anchor center
                    call update idletasks
                    call run_install_unpack .prog_ext2_unpack.log
                }
                trig (button c_no, -click 1) {
                    exit
                }
            }
        }

        trig (button f_vfat, -click 1) {
            call set ::FORMAT vfat
            call wm withdraw .format_sel
            window mode_vfat "Installation Mode"; run in 580 440

            set_text m_title "Select installation mode:" 1
            set_text m_frugal_info "Frugal standard - Traditional TinyCore frugal install. Fast boot, tcz extensions load at runtime."
            set_text m_unpack_info "UnpackFrugal hybrid - Same install, then all tcz extensions are unpacked directly into the target root."
            set_button m_frugal "Frugal (standard)"
            set_button m_unpack "UnpackFrugal (hybrid)"
            set_button m_back   "Back"

            decorate mode_vfat theme default

            call place .mode_vfat.l_m_title       -relx 0.5 -rely 0.07 -anchor center
            call place .mode_vfat.l_m_frugal_info -relx 0.5 -rely 0.26 -anchor center
            call place .mode_vfat.l_m_unpack_info -relx 0.5 -rely 0.52 -anchor center
            call place .mode_vfat.b_m_frugal      -relx 0.5 -rely 0.74 -anchor center
            call place .mode_vfat.b_m_unpack      -relx 0.5 -rely 0.84 -anchor center
            call place .mode_vfat.b_m_back        -relx 0.5 -rely 0.94 -anchor center

            trig (button m_back, -click 1) {
                call wm withdraw .mode_vfat
                call wm deiconify .format_sel
            }
            trig (button m_frugal, -click 1) {
                call set ::INSTALL_MODE frugal
                call wm withdraw .mode_vfat
                window conf_vfat_frugal "Confirm"; run in 560 440
                set_text c_title "FINAL WARNING" 1
                set_text c_info " "
                set_text c_fs " "
                set_text c_mode " "
                call .conf_vfat_frugal.l_c_info configure -text [format "All data on /dev/%s will be destroyed." $::TARGET_DISK]
                call .conf_vfat_frugal.l_c_fs   configure -text [format "Filesystem: %s" $::FORMAT]
                call .conf_vfat_frugal.l_c_mode configure -text [format "Mode: %s" $::INSTALL_MODE]
                set_button c_yes "Yes, install"
                set_button c_no  "Cancel"
                decorate conf_vfat_frugal theme default
                call place .conf_vfat_frugal.l_c_title -relx 0.5 -rely 0.10 -anchor center
                call place .conf_vfat_frugal.l_c_info  -relx 0.5 -rely 0.32 -anchor center
                call place .conf_vfat_frugal.l_c_fs    -relx 0.5 -rely 0.46 -anchor center
                call place .conf_vfat_frugal.l_c_mode  -relx 0.5 -rely 0.56 -anchor center
                call place .conf_vfat_frugal.b_c_yes   -relx 0.35 -rely 0.82 -anchor center
                call place .conf_vfat_frugal.b_c_no    -relx 0.65 -rely 0.82 -anchor center

                trig (button c_yes, -click 1) {
                    call wm withdraw .conf_vfat_frugal
                    window prog_vfat_frugal "Installing Control OC"; run in 640 300
                    set_text p_title "Installing..." 1
                    call text .prog_vfat_frugal.log -height 8 -width 65
                    decorate prog_vfat_frugal theme default
                    call place .prog_vfat_frugal.l_p_title -relx 0.5 -rely 0.08 -anchor center
                    call place .prog_vfat_frugal.log       -relx 0.5 -rely 0.55 -anchor center
                    call update idletasks
                    call run_frugal .prog_vfat_frugal.log
                }
                trig (button c_no, -click 1) {
                    exit
                }
            }
            trig (button m_unpack, -click 1) {
                call set ::INSTALL_MODE unpackfrugal
                call wm withdraw .mode_vfat
                window conf_vfat_unpack "Confirm"; run in 560 440
                set_text c_title "FINAL WARNING" 1
                set_text c_info " "
                set_text c_fs " "
                set_text c_mode " "
                call .conf_vfat_unpack.l_c_info configure -text [format "All data on /dev/%s will be destroyed." $::TARGET_DISK]
                call .conf_vfat_unpack.l_c_fs   configure -text [format "Filesystem: %s" $::FORMAT]
                call .conf_vfat_unpack.l_c_mode configure -text [format "Mode: %s" $::INSTALL_MODE]
                set_button c_yes "Yes, install"
                set_button c_no  "Cancel"
                decorate conf_vfat_unpack theme default
                call place .conf_vfat_unpack.l_c_title -relx 0.5 -rely 0.10 -anchor center
                call place .conf_vfat_unpack.l_c_info  -relx 0.5 -rely 0.32 -anchor center
                call place .conf_vfat_unpack.l_c_fs    -relx 0.5 -rely 0.46 -anchor center
                call place .conf_vfat_unpack.l_c_mode  -relx 0.5 -rely 0.56 -anchor center
                call place .conf_vfat_unpack.b_c_yes   -relx 0.35 -rely 0.82 -anchor center
                call place .conf_vfat_unpack.b_c_no    -relx 0.65 -rely 0.82 -anchor center

                trig (button c_yes, -click 1) {
                    call wm withdraw .conf_vfat_unpack
                    window prog_vfat_unpack "Installing Control OC"; run in 640 300
                    set_text p_title "Installing..." 1
                    call text .prog_vfat_unpack.log -height 8 -width 65
                    decorate prog_vfat_unpack theme default
                    call place .prog_vfat_unpack.l_p_title -relx 0.5 -rely 0.08 -anchor center
                    call place .prog_vfat_unpack.log       -relx 0.5 -rely 0.55 -anchor center
                    call update idletasks
                    call run_install_unpack .prog_vfat_unpack.log
                }
                trig (button c_no, -click 1) {
                    exit
                }
            }
        }

        trig (button f_back, -click 1) {
            call wm withdraw .format_sel
            call wm deiconify .disk_sel
        }
    }

    trig (button d_back, -click 1) {
        call wm withdraw .disk_sel
        call wm deiconify .welcome
    }
}
