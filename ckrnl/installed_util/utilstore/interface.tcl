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

file mkdir "/ckrnl/data/utilstore/cache"

wm title . [_ "ControlOC Utility Store"]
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

# ---- Theme loader (Explorer-compatible) ----------------------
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
    dict set ::colors text_primary   $c2
    dict set ::colors text_secondary [mix_colors $c1 $c2 0.65]
    dict set ::colors accent         $c3
    dict set ::colors accent_hover   [shade $c3 -0.15]
    dict set ::colors danger         "#e06c75"

    puts "Theme loaded: $theme_name  ($c1 / $c2 / $c3)"
}

load_theme
# --------------------------------------------------------------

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

proc clean_description {text} {
    if {$text eq ""} { return "" }
    set text [string map {\\n "\n" \\t "  " \\r "" \\\" "\""} $text]
    set text [regsub -all {<[^>]*>} $text ""]
    set text [string map {
        &amp; &  &lt; <  &gt; >  &quot; "\""  &#39; '  &apos; '  &nbsp; " "
    } $text]
    set text [regsub -all {\n{3,}} $text "\n\n"]
    return [string trim $text]
}

# ---------- downloads ----------

set ::last_dl_error ""

proc download_file {url outfile} {
    set ::last_dl_error ""
    if {$url eq ""} { return 0 }
    puts "download_file: $url -> $outfile"
    catch {file delete -force $outfile}

    # 1) curl
    if {![catch {
        exec curl -s -S -L -f -A "Mozilla/5.0" --max-time 30 -o $outfile $url
    } err]} {
        if {[file exists $outfile] && [file size $outfile] > 0} { return 1 }
        set err "empty file"
    }
    set ::last_dl_error "curl: $err"

    # 2) fallback: wget
    if {![catch {
        exec wget -q -U "Mozilla/5.0" -O $outfile $url
    } err2]} {
        if {[file exists $outfile] && [file size $outfile] > 0} { return 1 }
        set err2 "empty file"
    }
    append ::last_dl_error " | wget: $err2"
    puts "download_file FAILED: $::last_dl_error"
    catch {file delete -force $outfile}
    return 0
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
            .status configure -text [format [_ "Downloading %s... %s%% (%s / %s)"] $::download_name $pct [format_size $cur_size] [format_size $total]]
            .status_frame.progress configure -value $pct
        } else {
            .status configure -text [format [_ "Downloading %s... %s"] $::download_name [format_size $cur_size]]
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


# ---------- cutil metadata (name_util / description / author / 1-9.png) ----------

set ::CUTIL_RAW "https://raw.githubusercontent.com/ControlOC/controloc-cutil-repo/main"

proc cutil_cache_dir {folder} {
    set d [file join "/ckrnl/data/utilstore/cache/meta" $folder]
    file mkdir $d
    return $d
}

proc read_text_file {path} {
    if {![file exists $path]} { return "" }
    set fp [open $path r]
    fconfigure $fp -encoding utf-8
    set data [string trim [read $fp]]
    close $fp
    return $data
}

# Downloads a small file into the cache once; returns 1 if it is available.
proc fetch_cached {url dest} {
    if {[file exists $dest] && [file size $dest] > 0} { return 1 }
    catch {file delete -force $dest}
    if {[download_file $url $dest] && [file exists $dest] && [file size $dest] > 0} { return 1 }
    catch {file delete -force $dest}
    return 0
}

proc fetch_cutil_name {folder} {
    set f [file join [cutil_cache_dir $folder] "name_util"]
    fetch_cached "$::CUTIL_RAW/$folder/name_util" $f
    set n [read_text_file $f]
    if {$n eq ""} { return $folder }
    return [lindex [split $n "\n"] 0]
}

# Loads description, author and screenshots 1.png ... 9.png for one folder.
proc fetch_cutil_meta {folder} {
    set d [cutil_cache_dir $folder]
    foreach f {description author} {
        fetch_cached "$::CUTIL_RAW/$folder/$f" [file join $d $f]
    }
    set shots {}
    for {set i 1} {$i <= 9} {incr i} {
        set png [file join $d "screenshot$i.png"]
        if {[fetch_cached "$::CUTIL_RAW/$folder/screenshot$i.png" $png]} {
            lappend shots $png
        } else {
            break   ;# screenshots are numbered 1..9, stop at the first gap
        }
    }
    return [dict create \
        desc   [read_text_file [file join $d description]] \
        author [read_text_file [file join $d author]] \
        screenshots $shots]
}


proc url_exists {url} {
    return [expr {![catch {exec curl -s -L -f -I -A "Mozilla/5.0" --max-time 15 $url}]}]
}

# The .cutil file name differs per folder (e.g. util-maker/util_maker.cutil).
proc find_cutil_filename {folder} {
    set under [string map {- _} $folder]
    foreach cand [list "$under.cutil" "$folder.cutil" "utility.cutil"] {
        if {[url_exists "$::CUTIL_RAW/$folder/$cand"]} { return $cand }
    }
    # fallback: read the folder page on GitHub and look for *.cutil
    set tmp "/ckrnl/data/utilstore/cache/folder_page.html"
    if {[download_file "https://github.com/ControlOC/controloc-cutil-repo/tree/main/$folder" $tmp]} {
        set fp [open $tmp r]
        set data [read $fp]
        close $fp
        if {[regexp {"path":"[^"]*/([^"/]+\.cutil)"} $data -> fname]} { return $fname }
    }
    return ""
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
            .status configure -text [format [_ "Loading %s..."] $d]
            update
            lappend ::cutil_repos [dict create name [fetch_cutil_name $d] type "cutil" raw_name $d]
        }
        .status configure -text [_ "Ready"]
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

    # cutil: lazily load description / author / screenshots for this folder
    if {$::app_mode eq "cutil" && $::current_util_data ne ""} {
        .status configure -text [_ "Loading details..."]
        update
        set meta [fetch_cutil_meta [dict get $::current_util_data raw_name]]
        set ::current_util_data [dict merge $::current_util_data $meta]
        .status configure -text [_ "Ready"]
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
        label .details.scrollframe.empty -text [_ "Select a utility to view details"] \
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

    label .details.scrollframe.type -text [format [_ "Type: %s"] $type] -font "TkDefaultFont 8" \
        -fg [dict get $::colors text_secondary] -bg [dict get $::colors bg_entry] -anchor w
    pack .details.scrollframe.type -fill x -padx 10 -pady {0 10}

    if {[dict exists $::current_util_data author] && [dict get $::current_util_data author] ne ""} {
        label .details.scrollframe.author -text [format [_ "Author: %s"] [dict get $::current_util_data author]] \
            -font "TkDefaultFont 9" -fg [dict get $::colors text_secondary] \
            -bg [dict get $::colors bg_entry] -anchor w
        pack .details.scrollframe.author -fill x -padx 10 -pady {0 5}
    }

    if {$desc ne ""} {
        label .details.scrollframe.desc_title -text [_ "Description"] -font "TkDefaultFont 10 bold" \
            -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_entry] -anchor w
        pack .details.scrollframe.desc_title -fill x -padx 10 -pady {10 2}

        label .details.scrollframe.desc -text $desc -font "TkDefaultFont 9" \
            -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_entry] \
            -wraplength [current_wraplength] -justify left -anchor w
        pack .details.scrollframe.desc -fill x -padx 10 -pady {0 15}
    }

    if {[llength $screenshots] > 0} {
        label .details.scrollframe.scr_title -text [_ "Screenshots"] -font "TkDefaultFont 10 bold" \
            -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_entry] -anchor w
        pack .details.scrollframe.scr_title -fill x -padx 10 -pady {5 5}

        frame .details.scrollframe.scr_box -bg [dict get $::colors bg_entry]
        pack .details.scrollframe.scr_box -fill x -padx 10 -pady 5

        set img_cnt 0
        foreach scr_path $screenshots {
            incr img_cnt
            catch {
                set s_img [image create photo -file $scr_path]
                set iw [image width $s_img]
                if {$iw > 420} {
                    set f [expr {int(ceil($iw / 420.0))}]
                    set small [image create photo]
                    $small copy $s_img -subsample $f $f
                    image delete $s_img
                    set s_img $small
                }
                lappend ::active_images $s_img
                label .details.scrollframe.scr_box.img_${img_cnt} -image $s_img -bg [dict get $::colors bg_entry]
                pack .details.scrollframe.scr_box.img_${img_cnt} -side left -padx 5
            }
        }
    }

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
        .status configure -text [format [_ "Downloading %s..."] $name]
        update
        set fname [find_cutil_filename $raw_name]
        if {$fname eq ""} {
            .status configure -text [format [_ "Error: no .cutil file found for %s"] $name]
            return
        }
        set url "$::CUTIL_RAW/$raw_name/$fname"
        set dest "/ckrnl/data/utilstore/cache/$fname"
        if {![download_file $url $dest]} {
            .status configure -text [format [_ "Error: failed to download %s"] $name]
            tk_messageBox -icon error -title "Download failed" \
                -message "URL: $url\nSave to: $dest\n\n$::last_dl_error"
            return
        }
        .status configure -text [format [_ "Installing %s..."] $name]
        update
        if {[catch {exec controlscript.sh --runcode "installer_util local $dest"} err]} {
            .status configure -text [format [_ "Error installing %s: %s"] $name $err]
        } else {
            .status configure -text [format [_ "Successfully installed %s"] $name]
        }
        return
    }

    set dest "/ckrnl/data/utilstore/cache/${raw_name}.AppImage"
    set download_url ""
    if {[dict exists $::current_util_data download_url]} {
        set download_url [dict get $::current_util_data download_url]
    }
    if {$download_url eq ""} {
        .status configure -text [format [_ "Error: No download URL found for %s"] $name]
        return
    }

    .status configure -text [_ "Resolving direct download link..."]
    update
    set direct_url [resolve_direct_appimage_url $download_url]

    catch {file delete -force $dest}

    set ::download_name $name
    show_progress
    .status configure -text [format [_ "Downloading %s... 0%%"] $name]
    update

    set ok [download_with_progress $direct_url $dest]
    hide_progress

    if {!$ok || ![file exists $dest]} {
        set sz 0
        if {[file exists $dest]} { set sz [file size $dest] }
        .status configure -text [format [_ "Error: download failed for %s (got %s bytes)"] $name $sz]
        catch {file delete -force $dest}
        return
    }

    if {![is_elf $dest]} {
        set sz [file size $dest]
        .status configure -text [format [_ "Error: %s is not a valid AppImage (size=%s bytes)"] $dest $sz]
        catch {file delete -force $dest}
        return
    }

    .status configure -text [format [_ "Installing %s..."] $name]
    update
    if {[catch {exec sh -c "install_appimg $dest $raw_name"} err]} {
        .status configure -text [format [_ "Error installing %s: %s"] $name $err]
    } else {
        .status configure -text [format [_ "Successfully installed %s"] $name]
    }
}

proc install_utility {} {
    if {$::busy} { return }
    if {$::current_util_data eq ""} {
        .status configure -text [_ "No utility selected"]
        return
    }

    set ::busy 1
    catch {.details.buttons.install configure -state disabled}
    update

    if {[catch {do_install_utility} err]} {
        .status configure -text [format [_ "Error: %s"] $err]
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

label .header.title -text [_ "ControlOC Utility Store"] -font "TkDefaultFont 14 bold" \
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

# STATUS BAR
frame .status_frame -bg [dict get $::colors bg_dark]
pack .status_frame -side bottom -fill x

label .status -text [_ "Ready"] -font "TkDefaultFont 8" \
    -fg [dict get $::colors text_secondary] -bg [dict get $::colors bg_dark]
pack .status -side left -padx 12 -pady 4 -anchor w

ttk::progressbar .status_frame.progress -mode determinate -maximum 100 \
    -length 180 -style Store.Horizontal.TProgressbar

# MAIN CONTAINER
frame .main -bg [dict get $::colors bg_main]
pack .main -side top -fill both -expand true

# LEFT PANEL
frame .main.list -bg [dict get $::colors bg_sidebar]
pack .main.list -side left -fill both -expand false

label .main.list.header -text [_ "Utilities"] -font "TkDefaultFont 10 bold" \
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

# RIGHT PANEL
frame .details -bg [dict get $::colors bg_main]
pack .details -side left -fill both -expand true -padx 15 -pady 15

label .details.title -text [_ "Details"] -font "TkDefaultFont 12 bold" \
    -fg [dict get $::colors text_primary] -bg [dict get $::colors bg_main]
pack .details.title -anchor w -pady {0 10}

frame .details.buttons -bg [dict get $::colors bg_main]
pack .details.buttons -side bottom -fill x -pady {10 0}

button .details.buttons.install -text [_ "Install"] -font "TkDefaultFont 9 bold" \
    -bg [dict get $::colors success] -fg white -relief flat -bd 0 \
    -padx 15 -pady 4 -command install_utility
pack .details.buttons.install -side left -padx {0 5}

button .details.buttons.uninstall -text [_ "Uninstall"] -font "TkDefaultFont 9 bold" \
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

update idletasks

load_cutil_repository

wm protocol . WM_DELETE_WINDOW {exit 0}
