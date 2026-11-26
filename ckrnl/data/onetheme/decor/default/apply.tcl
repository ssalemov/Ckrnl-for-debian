# /ckrnl/data/onetheme/decor/default/apply.tcl
# Default decoration — everything derived from c1/c2/c3. Zero hardcoded hex.
# Called as:  default_apply <toplevel> <c1> <c2> <c3>

proc _dflt_hex_to_rgb {hex} {
    set hex [string trim $hex]
    if {[string index $hex 0] eq "#"} { set hex [string range $hex 1 end] }
    if {[string length $hex] != 6} { return {0 0 0} }
    scan $hex "%2x%2x%2x" r g b
    return [list $r $g $b]
}

proc _dflt_rgb_to_hex {r g b} {
    return [format "#%02x%02x%02x" \
        [expr {$r < 0 ? 0 : ($r > 255 ? 255 : $r)}] \
        [expr {$g < 0 ? 0 : ($g > 255 ? 255 : $g)}] \
        [expr {$b < 0 ? 0 : ($b > 255 ? 255 : $b)}]]
}

proc _dflt_mix {c1 c2 factor} {
    lassign [_dflt_hex_to_rgb $c1] r1 g1 b1
    lassign [_dflt_hex_to_rgb $c2] r2 g2 b2
    return [_dflt_rgb_to_hex \
        [expr {int($r1 + ($r2 - $r1) * $factor)}] \
        [expr {int($g1 + ($g2 - $g1) * $factor)}] \
        [expr {int($b1 + ($b2 - $b1) * $factor)}]]
}

proc _dflt_palette {c1 c2 c3} {
    # everything is c1, c2 or c3, or a blend between them.
    return [dict create \
        bg_main        $c1 \
        bg_dark        [_dflt_mix $c1 $c2 0.08] \
        bg_sidebar     [_dflt_mix $c1 $c2 0.04] \
        bg_entry       $c1 \
        bg_disabled    [_dflt_mix $c1 $c2 0.15] \
        fg_disabled    [_dflt_mix $c1 $c2 0.50] \
        text_primary   $c2 \
        text_secondary [_dflt_mix $c1 $c2 0.70] \
        border_color   [_dflt_mix $c1 $c2 0.20] \
        accent         $c3 \
        accent_hover   [_dflt_mix $c3 $c2 0.25] \
        danger         $c3 \
        danger_hover   [_dflt_mix $c3 $c1 0.25] \
    ]
}

proc _dflt_style_tree {w P} {
    foreach child [winfo children $w] {
        set cls [winfo class $child]
        switch -- $cls {
            Button {
                catch {$child configure \
                    -bg [dict get $P accent] \
                    -activebackground [dict get $P accent_hover] \
                    -fg [dict get $P text_primary] \
                    -activeforeground [dict get $P text_primary] \
                    -disabledforeground [dict get $P fg_disabled] \
                    -relief flat -bd 0 -padx 8 -pady 4 \
                    -highlightthickness 0}
            }
            Label {
                catch {$child configure \
                    -bg [dict get $P bg_main] \
                    -fg [dict get $P text_primary] \
                    -highlightthickness 0}
            }
            Entry {
                catch {$child configure \
                    -bg [dict get $P bg_entry] \
                    -fg [dict get $P text_primary] \
                    -insertbackground [dict get $P text_primary] \
                    -relief flat -bd 4 \
                    -highlightthickness 1 \
                    -highlightbackground [dict get $P border_color] \
                    -highlightcolor [dict get $P accent]}
            }
            Text {
                catch {$child configure \
                    -bg [dict get $P bg_entry] \
                    -fg [dict get $P text_primary] \
                    -insertbackground [dict get $P text_primary] \
                    -relief flat -bd 0 -highlightthickness 0}
            }
            Frame {
                catch {$child configure \
                    -bg [dict get $P bg_main] -bd 0 -highlightthickness 0}
            }
            Toplevel {
                catch {$child configure -bg [dict get $P bg_main]}
            }
            Checkbutton {
                catch {$child configure \
                    -bg [dict get $P bg_main] \
                    -fg [dict get $P text_primary] \
                    -selectcolor [dict get $P bg_entry] \
                    -activebackground [dict get $P bg_main] \
                    -activeforeground [dict get $P text_primary] \
                    -highlightthickness 0}
            }
            Radiobutton {
                catch {$child configure \
                    -bg [dict get $P bg_main] \
                    -fg [dict get $P text_primary] \
                    -selectcolor [dict get $P bg_entry] \
                    -activebackground [dict get $P bg_main] \
                    -activeforeground [dict get $P text_primary] \
                    -highlightthickness 0}
            }
            default {
                catch {$child configure -bg [dict get $P bg_main]}
            }
        }
        _dflt_style_tree $child $P
    }
}

proc default_apply {win c1 c2 c3} {
    set P [_dflt_palette $c1 $c2 $c3]
    catch {$win configure -bg [dict get $P bg_main] -bd 0 -highlightthickness 0}
    _dflt_style_tree $win $P
}
