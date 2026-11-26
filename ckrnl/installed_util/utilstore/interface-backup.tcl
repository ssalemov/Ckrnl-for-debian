#!/usr/bin/env tclsh
package require Tk

file mkdir "/ckrnl/data/utilstore/cache"

wm title . "ControlOC Utility Store"
. configure -bg "#383c4a"

set ::colors {
    bg_main "#383c4a"
    bg_dark "#21252b"
    bg_sidebar "#2f343f"
    bg_entry "#272a34"
    text_primary "#d3dae3"
    text_secondary "#8d95a1"
    accent "#5294e2"
    accent_hover "#4084d6"
    danger "#e06c75"
    success "#98c379"
}

set ::app_mode "cutil"
set ::cutil_repos {}
set ::appimage_repos {}
set ::selected_util -1
set ::current_util_data ""
set ::active_images {}
set ::busy 0
set ::download_name ""

set ::popular_apps {
    "Kdenlive" "GIMP" "LibreOffice" "Krita" "Obsidian"
    "VLC" "Blender" "Audacity" "Inkscape" "Telegram"
}

# ---------- adaptive geometry ----------

proc setup_window_geometry {} {
    set sw [winfo screenwidth .]
    set sh [winfo screenheight .]

    set w [expr {int($sw * 0.85)}]
    set h [expr {int($sh * 0.85)}]
    if {$w > 1200} { set w 1200 }
    if {$h > 820}  { set h 820 }
    if {$w < 640}  { set w 640 }
    if {$h < 420}  { set h 420 }
    if {$w > $sw}  { set w $sw }
    if {$h > $sh}  { set h $sh }

    set x [expr {($sw - $w) / 2}]
    set y [expr {($sh - $h) / 2}]
    if {$x < 0} { set x 0 }
    if {$y < 0} { set y 0 }

    wm geometry . "${w}x${h}+${x}+${y}"

    set mw [expr {$w < 700 ? $w : 700}]
    set mh [expr {$h < 460 ? $h : 460}]
    wm minsize . $mw $mh

    return [list $w $h]
}

# ---------- helpers ----------

proc format_size {bytes} {
    if {$bytes < 0} { set bytes 0 }
    if {$bytes < 1024} { return "${bytes} B" }
    if {$bytes < 1048576} { return [format "%.1f KB" [expr {$bytes / 1024.0}]] }
    if {$bytes < 1073741824} { return [format "%.1f MB" [expr {$bytes / 1048576.0}]] }
    return [format "%.2f GB" [expr {$bytes / 1073741824.0}]]
}

# Strip HTML tags and decode the common entities that show up in the
# AppImage feed so the Description label doesn't display raw markup.
proc clean_description {text} {
    if {$text eq ""} { return "" }
    # Turn literal \n / \t / \r escape sequences into real whitespace.
    set text [string map {\\n "\n" \\t "  " \\r "" \\\" "\""} $text]
    # Drop HTML tags.
    set text [regsub -all {<[^>]*>} $text ""]
    # Decode common entities.
    set text [string map {
        &amp; &  &lt; <  &gt; >  &quot; "\""  &#39; '  &apos; '  &nbsp; " "
    } $text]
    # Collapse excessive blank lines / leading-trailing whitespace.
    set text [regsub -all {\n{3,}} $text "\n\n"]
    return [string trim $text]
}

# ---------- downloads ----------

proc download_file {url outfile} {
    if {$url eq ""} { return 0 }
    return [expr {![catch {
        exec curl -s -L -f -A "Mozilla/5.0" --max-time 15 -o $outfile $url
    }]}]
}

proc download_binary {url outfile} {
    if {$url eq ""} { return 0 }
    return [expr {![catch {
        exec curl -s -L -f \
            --retry 3 --retry-delay 2 --retry-connrefused \
            --connect-timeout 20 \
            -A "Mozilla/5.0" \
            -o $outfile $url
    }]}]
}

proc get_remote_size {url} {
    if {[catch {
        set out [exec curl -s -L -I -f -A "Mozilla/5.0" --max-time 20 $url]
    }]} { return 0 }

    set size 0
    foreach line [split $out "\n"] {
        set line [string trim [string trimright $line "\r"]]
        if {[regexp -nocase {^content-length:\s*(\d+)} $line -> n]} {
            set size $n
        }
    }
    return $size
}

proc download_with_progress {url outfile} {
    set total [get_remote_size $url]
    catch {file delete -force $outfile}

    if {[catch {
        set chan [open "|curl -s -L -f \
            --retry 3 --retry-delay 2 --retry-connrefused \
            --connect-timeout 20 \
            -A \"Mozilla/5.0\" \
            -o \"$outfile\" \"$url\" 2>@1" r]
    } err]} {
        return 0
    }

    fconfigure $chan -blocking 0 -translation binary

    set ok 0
    while {1} {
        catch {read $chan}

        if {[eof $chan]} {
            if {![catch {close $chan}]} { set ok 1 }
            break
        }

        set cur_size 0
        if {[file exists $outfile]} { set cur_size [file size $outfile] }

        if {$total > 0} {
            set pct [expr {int($cur_size * 100 / $total)}]
            if {$pct > 100} { set pct 100 }
            if {$pct < 0}   { set pct 0 }
            .status configure -text "Downloading $::download_name... $pct% ([format_size $cur_size] / [format_size $total])"
            .status_frame.progress configure -value $pct
        } else {
            .status configure -text "Downloading $::download_name... [format_size $cur_size]"
            .status_frame.progress configure -value 0
        }

        update
        after 200
    }

    return $ok
}

proc is_elf {path} {
    if {![file exists $path]} { return 0 }
    if {[file size $path] < 1000000} { return 0 }
    if {[catch {
        set fp [open $path rb]
        set magic [read $fp 4]
        close $fp
    }]} { return 0 }
    return [expr {$magic eq "\x7fELF"}]
}

# ---------- repository loaders ----------

proc load_cutil_repository {} {
    set json_file "/ckrnl/data/utilstore/cache/cutil_repos.json"
    download_file "https://api.github.com/repos/ControlOC/controloc-cutil-repo/contents" $json_file
    set ::cutil_repos {}
    if {[file exists $json_file]} {
        set fp [open $json_file r]
        set data [read $fp]
        close $fp
        set dirs {}
        foreach {full match} [regexp -all -inline {"name":\s*"([^"]+)"[^{}]*?"type":\s*"dir"} $data] {
            if {$match ne "README.md" && $match ne ".github"} { lappend dirs $match }
        }
        if {[llength $dirs] == 0} {
            foreach {full match} [regexp -all -inline {"name":\s*"([^"]+)"} $data] {
                if {$match ne "README.md" && $match ne ".github" && ![string match "*.*" $match]} {
                    lappend dirs $match
                }
            }
        }
        set dirs [lsort -unique $dirs]
        foreach d $dirs {
            lappend ::cutil_repos [dict create name $d type "cutil" raw_name $d]
        }
    }
    if {$::app_mode eq "cutil"} { update_util_list }
}

proc load_appimage_repository {} {
    set json_file "/ckrnl/data/utilstore/cache/appimage_feed.json"
    download_file "https://appimage.github.io/feed.json" $json_file
    set ::appimage_repos {}
    if {[file exists $json_file]} {
        set fp [open $json_file r]
        set data [read $fp]
        close $fp

        set items {}
        set len [string length $data]
        set depth 0
        set start -1
        for {set i 0} {$i < $len} {incr i} {
            set ch [string index $data $i]
            if {$ch eq "\""} {
                incr i
                while {$i < $len} {
                    set c [string index $data $i]
                    if {$c eq "\\"} { incr i 2; continue }
                    if {$c eq "\""} break
                    incr i
                }
            } elseif {$ch eq "\{"} {
                if {$depth == 1 && $start == -1} { set start $i }
                incr depth
            } elseif {$ch eq "\}"} {
                incr depth -1
                if {$depth == 1 && $start != -1} {
                    lappend items [string range $data $start $i]
                    set start -1
                }
            }
        }

        foreach item $items {
            set name ""
            set desc ""
            set icon ""
            set download_url ""
            set screens {}

            regexp {"name"\s*:\s*"([^"]+)"} $item -> name
            regexp {"description"\s*:\s*"([^"]*)"} $item -> desc

            if {![regexp {"icon"\s*:\s*"([^"]*)"} $item -> icon]} {
                regexp {"icons"\s*:\s*\[\s*"([^"]+)"} $item -> icon
            }

            if {[regexp {"links"\s*:\s*\[(.*?)\]\s*,?\s*"authors"} $item -> links_block] ||
                [regexp {"links"\s*:\s*\[(.*?)\]\s*\}} $item -> links_block]} {
                foreach {_ link_obj} [regexp -all -inline {\{[^{}]*\}} $links_block] {
                    if {[regexp -nocase {"type"\s*:\s*"Download"} $link_obj] &&
                        [regexp {"url"\s*:\s*"([^"]+)"} $link_obj -> u]} {
                        set download_url $u
                        break
                    }
                }
            }

            if {[regexp {"screenshots"\s*:\s*\[(.*?)\]} $item -> scr_block]} {
                foreach {f s_url} [regexp -all -inline {"([^"]+)"} $scr_block] {
                    lappend screens $s_url
                }
            }

            if {$name ne ""} {
                lappend ::appimage_repos [dict create name $name desc $desc icon $icon screenshots $screens download_url $download_url type "appimage"]
            }
        }
    }
    if {$::app_mode eq "appimage"} { update_util_list }
}

# ---------- UI list / details ----------

proc update_util_list {} {
    .main.list.box delete 0 end
    set target_list $::cutil_repos
    if {$::app_mode eq "appimage"} { set target_list $::appimage_repos }

    set q [string tolower [string trim [.header.search.box get]]]

    if {$q eq ""} {
        set count 0
        foreach pop_name $::popular_apps {
            foreach util $target_list {
                set name [dict get $util name]
                if {[string tolower $name] eq [string tolower $pop_name]} {
                    .main.list.box insert end $name
                    incr count
                    break
                }
            }
            if {$count >= 10} break
        }
        if {$count < 10} {
            foreach util $target_list {
                set name [dict get $util name]
                set existing [.main.list.box get 0 end]
                if {[lsearch -exact $existing $name] == -1} {
                    .main.list.box insert end $name
                    incr count
                }
                if {$count >= 10} break
            }
        }
    } else {
        foreach util $target_list {
            set name [dict get $util name]
            set desc ""
            if {[dict exists $util desc]} { set desc [dict get $util desc] }
            if {[string match "*$q*" [string tolower $name]] || [string match "*$q*" [string tolower $desc]]} {
                .main.list.box insert end $name
            }
        }
    }
}

proc select_utility {idx} {
    set target_list $::cutil_repos
    if {$::app_mode eq "appimage"} { set target_list $::appimage_repos }

    set selected_name [.main.list.box get $idx]
    if {$selected_name eq ""} return

    foreach util $target_list {
        if {[dict get $util name] eq $selected_name} {
            set ::current_util_data $util
            break
        }
    }
    display_utility_details
}

proc clear_active_images {} {
    foreach img $::active_images { catch {image delete $img} }
    set ::active_images {}
}

proc current_wraplength {} {
    set cw [winfo width .details.canvas]
    if {$cw < 120} { set cw 600 }
    return [expr {$cw - 40}]
}

proc display_utility_details {} {
    clear_active_images

    foreach w [winfo children .details.scrollframe] { destroy $w }

    if {$::current_util_data eq ""} {
        label .details.scrollframe.empty -text "Select a utility to view details" \
            -font "TkDefaultFont 10" -fg [dict get $::colors text_secondary] \
            -bg [dict get $::colors bg_entry]
        pack .details.scrollframe.empty -fill both -expand true -padx 20 -pady 20
        .details.canvas configure -scrollregion [.details.canvas bbox all]
        return
    }

    set name [dict get $::current_util_data name]
    set type [dict get $::current_util_data type]

    set desc ""
    if {[dict exists $::current_util_data desc]} {
        set desc [clean_description [dict get $::current_util_data desc]]
    }

    set screenshots {}
    if {[dict exists $::current_util_data screenshots]} {
        set screenshots [dict get $::current_util_data screenshots]
    }

    label .details.scrollframe.name -text $name -font "TkDefaultFont 12 bold" \
        -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_entry] \
        -anchor w -justify left -wraplength [current_wraplength]
    pack .details.scrollframe.name -fill x -padx 10 -pady {10 5}

    label .details.scrollframe.type -text "Type: $type" -font "TkDefaultFont 8" \
        -fg [dict get $::colors text_secondary] -bg [dict get $::colors bg_entry] -anchor w
    pack .details.scrollframe.type -fill x -padx 10 -pady {0 10}

    if {$desc ne ""} {
        label .details.scrollframe.desc_title -text "Description" -font "TkDefaultFont 10 bold" \
            -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_entry] -anchor w
        pack .details.scrollframe.desc_title -fill x -padx 10 -pady {10 2}

        label .details.scrollframe.desc -text $desc -font "TkDefaultFont 9" \
            -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_entry] \
            -wraplength [current_wraplength] -justify left -anchor w
        pack .details.scrollframe.desc -fill x -padx 10 -pady {0 15}
    }

    if {[llength $screenshots] > 0} {
        label .details.scrollframe.scr_title -text "Screenshots" -font "TkDefaultFont 10 bold" \
            -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_entry] -anchor w
        pack .details.scrollframe.scr_title -fill x -padx 10 -pady {5 5}

        frame .details.scrollframe.scr_box -bg [dict get $::colors bg_entry]
        pack .details.scrollframe.scr_box -fill x -padx 10 -pady 5

        set img_cnt 0
        foreach scr_path $screenshots {
            incr img_cnt
            catch {
                set s_img [image create photo -file $scr_path]
                lappend ::active_images $s_img
                label .details.scrollframe.scr_box.img_${img_cnt} -image $s_img -bg [dict get $::colors bg_entry]
                pack .details.scrollframe.scr_box.img_${img_cnt} -side left -padx 5
            }
        }
    }

    # Refresh the scroll region now that the content has changed size.
    update idletasks
    .details.canvas configure -scrollregion [.details.canvas bbox all]
}

proc switch_mode {mode} {
    set ::app_mode $mode
    if {$mode eq "cutil"} {
        .header.modes.cutil configure -bg [dict get $::colors accent] -fg white
        .header.modes.appimage configure -bg [dict get $::colors bg_sidebar] -fg [dict get $::colors text_secondary]
        if {[llength $::cutil_repos] == 0} {
            load_cutil_repository
        } else {
            update_util_list
        }
    } else {
        .header.modes.cutil configure -bg [dict get $::colors bg_sidebar] -fg [dict get $::colors text_secondary]
        .header.modes.appimage configure -bg [dict get $::colors accent] -fg white
        if {[llength $::appimage_repos] == 0} {
            load_appimage_repository
        } else {
            update_util_list
        }
    }
}

# ---------- install ----------

proc resolve_direct_appimage_url {url} {
    if {[string match "*github.com/*/releases*" $url]} {
        regexp {github\.com/([^/]+)/([^/]+)} $url -> owner repo
        set api_url "https://api.github.com/repos/$owner/$repo/releases/latest"
        set json_tmp "/ckrnl/data/utilstore/cache/latest_release.json"
        download_file $api_url $json_tmp
        if {[file exists $json_tmp]} {
            set fp [open $json_tmp r]
            set data [read $fp]
            close $fp
            if {[regexp -nocase {"browser_download_url"\s*:\s*"([^"]+\.AppImage)"} $data -> direct_url]} {
                return $direct_url
            }
        }
    }
    return $url
}

proc hide_progress {} {
    catch {pack forget .status_frame.progress}
    catch {.status_frame.progress configure -value 0}
}

proc show_progress {} {
    if {![winfo ismapped .status_frame.progress]} {
        pack .status_frame.progress -side right -padx 12 -pady 4
    }
    .status_frame.progress configure -value 0
}

proc do_install_utility {} {
    set name [dict get $::current_util_data name]
    set type [dict get $::current_util_data type]

    if {[dict exists $::current_util_data raw_name]} {
        set raw_name [dict get $::current_util_data raw_name]
    } else {
        set raw_name [regsub -all {[^a-zA-Z0-9]} $name "_"]
    }

    if {$type eq "cutil"} {
        set url "https://raw.githubusercontent.com/ControlOC/controloc-cutil-repo/main/$raw_name/utility.cutil"
        set dest "/ckrnl/data/utilstore/cache/${raw_name}.cutil"
        .status configure -text "Downloading $name..."
        update
        if {![download_file $url $dest]} {
            .status configure -text "Error: failed to download $name"
            return
        }
        .status configure -text "Installed $name to $dest"
        return
    }

    set dest "/ckrnl/data/utilstore/cache/${raw_name}.AppImage"
    set download_url ""
    if {[dict exists $::current_util_data download_url]} {
        set download_url [dict get $::current_util_data download_url]
    }
    if {$download_url eq ""} {
        .status configure -text "Error: No download URL found for $name"
        return
    }

    .status configure -text "Resolving direct download link..."
    update
    set direct_url [resolve_direct_appimage_url $download_url]

    catch {file delete -force $dest}

    set ::download_name $name
    show_progress
    .status configure -text "Downloading $name... 0%"
    update

    set ok [download_with_progress $direct_url $dest]
    hide_progress

    if {!$ok || ![file exists $dest]} {
        set sz 0
        if {[file exists $dest]} { set sz [file size $dest] }
        .status configure -text "Error: download failed for $name (got $sz bytes)"
        catch {file delete -force $dest}
        return
    }

    if {![is_elf $dest]} {
        set sz [file size $dest]
        .status configure -text "Error: $dest is not a valid AppImage (size=$sz bytes)"
        catch {file delete -force $dest}
        return
    }

    .status configure -text "Installing $name..."
    update
    if {[catch {exec sh -c "install_appimg $dest $raw_name"} err]} {
        .status configure -text "Error installing $name: $err"
    } else {
        .status configure -text "Successfully installed $name"
    }
}

proc install_utility {} {
    if {$::busy} { return }
    if {$::current_util_data eq ""} {
        .status configure -text "No utility selected"
        return
    }

    set ::busy 1
    catch {.details.buttons.install configure -state disabled}
    update

    if {[catch {do_install_utility} err]} {
        .status configure -text "Error: $err"
    }

    set ::busy 0
    catch {.details.buttons.install configure -state normal}
}

# ---------- UI ----------

set ::win_size [setup_window_geometry]
set ::win_w [lindex $::win_size 0]

ttk::style configure Store.Horizontal.TProgressbar \
    -background [dict get $::colors success] \
    -troughcolor [dict get $::colors bg_entry] \
    -bordercolor [dict get $::colors bg_dark] \
    -lightcolor [dict get $::colors success] \
    -darkcolor [dict get $::colors success] \
    -thickness 12

# HEADER
frame .header -bg [dict get $::colors bg_dark]
pack .header -side top -fill x

label .header.title -text "ControlOC Utility Store" -font "TkDefaultFont 14 bold" \
    -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_dark]
pack .header.title -side left -padx 15 -pady 10

frame .header.modes -bg [dict get $::colors bg_dark]
pack .header.modes -side left -padx 15

button .header.modes.cutil -text "Cutil" -font "TkDefaultFont 9 bold" \
    -bg [dict get $::colors accent] -fg white -relief flat -bd 0 \
    -padx 10 -pady 4 -command {switch_mode cutil}
pack .header.modes.cutil -side left -padx 2

button .header.modes.appimage -text "AppImage" -font "TkDefaultFont 9 bold" \
    -bg [dict get $::colors bg_sidebar] -fg [dict get $::colors text_secondary] \
    -relief flat -bd 0 -padx 10 -pady 4 -command {switch_mode appimage}
pack .header.modes.appimage -side left -padx 2

frame .header.search -bg [dict get $::colors bg_dark]
pack .header.search -side right -padx 15 -pady 10

entry .header.search.box -bg [dict get $::colors bg_entry] -fg [dict get $::colors text_primary] \
    -relief flat -bd 4 -width 20
pack .header.search.box -side left -padx 5

bind .header.search.box <KeyRelease> { update_util_list }

# STATUS BAR — packed BEFORE .main so it always reserves its strip at the bottom.
frame .status_frame -bg [dict get $::colors bg_dark]
pack .status_frame -side bottom -fill x

label .status -text "Ready" -font "TkDefaultFont 8" \
    -fg [dict get $::colors text_secondary] -bg [dict get $::colors bg_dark]
pack .status -side left -padx 12 -pady 4 -anchor w

ttk::progressbar .status_frame.progress -mode determinate -maximum 100 \
    -length 180 -style Store.Horizontal.TProgressbar

# MAIN CONTAINER — packed AFTER .status_frame, so it eats only the leftover space.
frame .main -bg [dict get $::colors bg_main]
pack .main -side top -fill both -expand true

# LEFT PANEL
frame .main.list -bg [dict get $::colors bg_sidebar]
pack .main.list -side left -fill both -expand false

label .main.list.header -text "Utilities" -font "TkDefaultFont 10 bold" \
    -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_sidebar]
pack .main.list.header -fill x -padx 12 -pady 10

frame .main.list.frame -bg [dict get $::colors bg_sidebar]
pack .main.list.frame -fill both -expand true -padx 6 -pady 6

scrollbar .main.list.scroll -bg [dict get $::colors bg_dark] -activebackground [dict get $::colors accent]
pack .main.list.scroll -in .main.list.frame -side right -fill y

set ::list_chars [expr {max(18, min(32, $::win_w / 34))}]

listbox .main.list.box -bg [dict get $::colors bg_entry] -fg [dict get $::colors text_primary] \
    -font "TkDefaultFont 9" -relief flat -bd 0 -highlightthickness 0 \
    -selectbackground [dict get $::colors accent] -width $::list_chars \
    -yscrollcommand ".main.list.scroll set"
pack .main.list.box -in .main.list.frame -side left -fill both -expand true

.main.list.scroll configure -command ".main.list.box yview"

bind .main.list.box <<ListboxSelect>> {
    if {[.main.list.box curselection] ne ""} {
        select_utility [.main.list.box curselection]
    }
}

# RIGHT PANEL — order matters here:
#   1) title   (top)
#   2) buttons (bottom)  <-- packed early so the expanding box can't swallow them
#   3) box     (fill both, expand)  <-- takes whatever is left
frame .details -bg [dict get $::colors bg_main]
pack .details -side left -fill both -expand true -padx 15 -pady 15

label .details.title -text "Details" -font "TkDefaultFont 12 bold" \
    -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_main]
pack .details.title -anchor w -pady {0 10}

frame .details.buttons -bg [dict get $::colors bg_main]
pack .details.buttons -side bottom -fill x -pady {10 0}

button .details.buttons.install -text "Install" -font "TkDefaultFont 9 bold" \
    -bg [dict get $::colors success] -fg white -relief flat -bd 0 \
    -padx 15 -pady 4 -command install_utility
pack .details.buttons.install -side left -padx {0 5}

button .details.buttons.uninstall -text "Uninstall" -font "TkDefaultFont 9 bold" \
    -bg [dict get $::colors danger] -fg white -relief flat -bd 0 \
    -padx 15 -pady 4
pack .details.buttons.uninstall -side left

frame .details.box -bg [dict get $::colors bg_entry] -relief flat -bd 1
pack .details.box -fill both -expand true

canvas .details.canvas -bg [dict get $::colors bg_entry] -highlightthickness 0
scrollbar .details.scroll -orient vertical -command ".details.canvas yview"
frame .details.scrollframe -bg [dict get $::colors bg_entry]

.details.canvas create window 0 0 -window .details.scrollframe -anchor nw
.details.canvas configure -yscrollcommand ".details.scroll set"

pack .details.scroll -in .details.box -side right -fill y
pack .details.canvas -in .details.box -side left -fill both -expand true

bind .details.scrollframe <Configure> {
    .details.canvas configure -scrollregion [.details.canvas bbox all]
}

bind .details.canvas <Configure> {
    set wl [current_wraplength]
    if {[winfo exists .details.scrollframe.name]} {
        .details.scrollframe.name configure -wraplength $wl
    }
    if {[winfo exists .details.scrollframe.desc]} {
        .details.scrollframe.desc configure -wraplength $wl
    }
    .details.canvas configure -scrollregion [.details.canvas bbox all]
}

# Force one full layout pass so everything is correctly sized on first paint.
update idletasks

load_cutil_repository

wm protocol . WM_DELETE_WINDOW {exit 0}
