#!/usr/bin/env wish
# QARANTA in Tk: a resizable window on the engine qaranta.tcl.
#   wish qaranta_tk.tcl
# QARANTA, its rules and pieces: (c) 2026 Steve Gardner (explaya), CC BY-NC 4.0
# (https://creativecommons.org/licenses/by-nc/4.0/). Same licence for this port.
package require Tk
source [file join [file dirname [info script]] qaranta.tcl]

namespace eval g {
    variable computer 1       ;# side of the computer: 0 white, 1 black, -1 nobody
    variable flipped 0
    variable selected -1
    variable lastMove -1
    variable cell 60
    variable busy 0
    variable status ""
    variable level 3

    proc computer-turn {} {expr {$::q::side == $g::computer && [q::outcome] == 0}}
    proc find-move {f t} {
        set n [q::legal]
        for {set i 0} {$i < $n} {incr i} {
            set m [q::legal-move $i]
            if {$f == [q::m-from $m] && $t == [q::m-to $m]} {return $m}
        }
        return -1
    }
    proc target? {sq} {
        variable selected
        if {$selected < 0} {return 0}
        set n [q::legal]
        for {set i 0} {$i < $n} {incr i} {
            set m [q::legal-move $i]
            if {$selected == [q::m-piece $m] && $sq == [q::m-to $m]} {return 1}
        }
        return 0
    }
    proc movable? {sq} {
        set p [q::piece-at $sq]
        if {$p < 0 || [q::piece-side $p] != $::q::side} {return 0}
        set n [q::legal]
        for {set i 0} {$i < $n} {incr i} {
            if {$p == [q::m-piece [q::legal-move $i]]} {return 1}
        }
        return 0
    }
    proc play-move {m} {
        variable selected; variable lastMove
        set lastMove $m
        q::make-move $m
        set selected -1
        redraw
        schedule
    }
    proc schedule {} {
        if {[computer-turn]} {after 50 g::computer-plays}
    }
    proc computer-plays {} {
        variable busy
        if {$busy || ![computer-turn]} return
        set busy 1
        set ::q::level $g::level
        set m [q::think]
        set busy 0
        if {$m != 0} {play-move $m} else {redraw}
    }
    proc click {sq} {
        variable selected
        if {[q::outcome] != 0 || [computer-turn] || $sq < 0} return
        if {[movable? $sq]} {
            set p [q::piece-at $sq]
            set selected [expr {$p == $selected ? -1 : $p}]
            redraw; return
        }
        if {$selected < 0} return
        set m [find-move [q::piece-sq $selected] $sq]
        if {$m >= 0} {play-move $m} else {set selected -1; redraw}
    }
    proc restart {} {
        variable selected; variable lastMove
        q::new-game; set selected -1; set lastMove -1
        redraw; schedule
    }
    proc take-back {} {
        variable selected; variable lastMove; variable computer
        if {$::q::nmoves == 0} return
        q::unmake-move
        if {$computer >= 0 && $::q::side == $computer && $::q::nmoves > 0} {q::unmake-move}
        set lastMove [expr {$::q::nmoves > 0 ? [lindex $::q::history [expr {$::q::nmoves - 1}]] : -1}]
        set selected -1
        redraw
    }
    proc play-as {s} {
        variable computer; variable flipped; variable selected
        variable mode; set mode ai
        set flipped [expr {$s == 1}]; set computer [expr {1 - $s}]; set selected -1
        redraw; schedule
    }
    proc change-sides {} {
        variable computer
        play-as [expr {$computer < 0 ? $::q::side : $computer}]
    }
    variable mode ai          ;# shown by the two radiobuttons: ai or two
    proc set-mode {m} {       ;# ai: the computer takes the side to move; two: nobody
        variable computer; variable mode
        set computer [expr {$m eq "two" ? -1 : ($computer < 0 ? 1 - $::q::side : $computer)}]
        set mode $m
        redraw; schedule
    }
    proc two-players {} {     ;# the key t: the other mode
        variable computer
        set-mode [expr {$computer < 0 ? "ai" : "two"}]
    }

    # ---- screen ----
    proc sq>xy {sq} {      ;# top left of a square
        variable flipped; variable cell
        set row [expr {$sq / 8}]; set col [expr {$sq % 8}]
        if {$flipped} {set row [expr {7 - $row}]; set col [expr {7 - $col}]}
        list [expr {$col * $cell}] [expr {$row * $cell}]
    }
    proc xy>sq {x y} {
        variable flipped; variable cell
        if {$x < 0 || $y < 0} {return -1}
        set col [expr {int($x / $cell)}]; set row [expr {int($y / $cell)}]
        if {$col > 7 || $row > 7} {return -1}
        if {$flipped} {set row [expr {7 - $row}]; set col [expr {7 - $col}]}
        expr {$row * 8 + $col}
    }
    proc status-text {} {
        variable computer
        set o [q::outcome]
        set names {White Black}
        if {$o != 0} {return "[lindex $names [expr {1 - $::q::side}]] wins (no move left for [string tolower [lindex $names $::q::side]])"}
        set who [lindex $names $::q::side]
        if {[computer-turn]} {return "$who (computer) is thinking..."}
        return "$who to move"
    }
    proc piece-shape {c p x y s} {
        # draws the piece p in the square at x y of size s
        set white [expr {$p < 4}]
        set fill [expr {$white ? "#f4f0e6" : "#2b2b33"}]
        set line [expr {$white ? "#3a3a3a" : "#d8d8d8"}]
        set cx [expr {$x + $s / 2.0}]; set cy [expr {$y + $s / 2.0}]
        set r [expr {$s * 0.33}]
        set w [expr {max(2, $s / 24)}]
        switch [expr {$p & 3}] {
            0 {$c create polygon $cx [expr {$cy-$r*1.15}] [expr {$cx+$r*1.15}] $cy $cx [expr {$cy+$r*1.15}] [expr {$cx-$r*1.15}] $cy -fill $fill -outline $line -width $w -tags pieces}
            1 {
                if {$white} {
                    $c create polygon $cx [expr {$cy-$r}] [expr {$cx+$r}] [expr {$cy+$r*0.8}] [expr {$cx-$r}] [expr {$cy+$r*0.8}] -fill $fill -outline $line -width $w -tags pieces
                } else {
                    $c create polygon $cx [expr {$cy+$r}] [expr {$cx+$r}] [expr {$cy-$r*0.8}] [expr {$cx-$r}] [expr {$cy-$r*0.8}] -fill $fill -outline $line -width $w -tags pieces
                }
            }
            2 {$c create rectangle [expr {$cx-$r*0.85}] [expr {$cy-$r*0.85}] [expr {$cx+$r*0.85}] [expr {$cy+$r*0.85}] -fill $fill -outline $line -width $w -tags pieces}
            3 {$c create oval [expr {$cx-$r}] [expr {$cy-$r}] [expr {$cx+$r}] [expr {$cy+$r}] -fill $fill -outline $line -width $w -tags pieces}
        }
        # stamina dots under the piece
        set left [q::stamina-left $p]
        set dr [expr {max(1.5, $s / 36.0)}]
        for {set k 0} {$k < $left} {incr k} {
            set dx [expr {$x + $s * (0.2 + 0.6 * $k / 6.0)}]
            set dy [expr {$y + $s * 0.9}]
            $c create oval [expr {$dx-$dr}] [expr {$dy-$dr}] [expr {$dx+$dr}] [expr {$dy+$dr}] -fill [expr {$white ? "#8a6d2b" : "#d9b45a"}] -outline "" -tags pieces
        }
    }
    proc redraw {} {
        variable cell; variable selected; variable lastMove; variable status
        set c .board
        $c delete all
        set s $cell
        for {set sq 0} {$sq < 64} {incr sq} {
            lassign [sq>xy $sq] x y
            set light [expr {(($sq / 8) + ($sq % 8)) % 2 == 0}]
            set col [expr {$light ? "#d9c8a0" : "#a07850"}]
            if {[q::void? $sq]} {set col "#2a2420"}
            if {$lastMove >= 0 && ($sq == [q::m-from $lastMove] || $sq == [q::m-to $lastMove])} {
                set col [expr {[q::void? $sq] ? "#4a4030" : "#c8c070"}]
            }
            $c create rectangle $x $y [expr {$x+$s}] [expr {$y+$s}] -fill $col -outline "" -tags board
            set p [q::piece-at $sq]
            if {$p >= 0} {piece-shape $c $p $x $y $s}
            if {[target? $sq]} {
                set cx [expr {$x+$s/2.0}]; set cy [expr {$y+$s/2.0}]; set r [expr {$s/8.0}]
                $c create oval [expr {$cx-$r}] [expr {$cy-$r}] [expr {$cx+$r}] [expr {$cy+$r}] -fill "#3a9a4a" -outline "" -tags pieces
            }
        }
        if {$selected >= 0} {
            lassign [sq>xy [q::piece-sq $selected]] x y
            $c create rectangle [expr {$x+2}] [expr {$y+2}] [expr {$x+$s-2}] [expr {$y+$s-2}] -outline "#e0c020" -width 3
        }
        set status [status-text]
    }
    proc resize {w h} {
        variable cell
        set n [expr {min($w, $h) / 8}]
        if {$n < 20} {set n 20}
        if {$n != $cell} {set cell $n; redraw}
    }
}

wm title . "QARANTA (Tcl/Tk)"
canvas .board -width 480 -height 480 -highlightthickness 0 -background "#222"
frame .bar
button .bar.new  -text "New"  -command g::restart
button .bar.undo -text "Undo" -command g::take-back
button .bar.flip -text "Change sides" -command g::change-sides
radiobutton .bar.ai  -text "vs computer" -variable g::mode -value ai  -indicatoron 0 -command {g::set-mode ai}
radiobutton .bar.two -text "2 players"    -variable g::mode -value two -indicatoron 0 -command {g::set-mode two}
label .bar.lv -text "Level"
foreach l {1 2 3 4 5} {radiobutton .bar.l$l -text $l -variable g::level -value $l -indicatoron 0 -width 2}
pack .bar.new .bar.undo .bar.flip .bar.ai .bar.two .bar.lv -side left -padx 2
foreach l {1 2 3 4 5} {pack .bar.l$l -side left}
label .status -textvariable g::status -anchor w
pack .bar -side top -fill x
pack .status -side bottom -fill x
pack .board -side top -fill both -expand 1
bind .board <Configure> {g::resize %w %h}
bind .board <ButtonPress-1> {g::click [g::xy>sq %x %y]}
bind . <Key-n> g::restart
bind . <Key-u> g::take-back
bind . <Key-f> g::change-sides
bind . <Key-t> g::two-players
foreach l {1 2 3 4 5} {bind . <Key-$l> [list set g::level $l]}
wm minsize . 320 360

q::new-game
g::redraw
g::schedule
