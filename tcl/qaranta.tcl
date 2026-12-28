# QARANTA engine in Tcl (8.6). It draws nothing.
#
# Port of examples/games/qaranta/qaranta.fs (Lugforth), same design as the
# Red port in ../red/qaranta.red.
# QARANTA, its rules and its pieces: (c) 2026 Steve Gardner (explaya),
# https://qarantagame.itch.io/qaranta. This port is under the same licence as
# the rules, the Creative Commons Attribution-NonCommercial 4.0 International
# (CC BY-NC 4.0): https://creativecommons.org/licenses/by-nc/4.0/
#
# The rules: two players, an 8x8 board, four pieces each, no captures.
# A piece slides any number of free squares in its directions, without
# jumping over a piece or a void:
#   Diamond  orthogonally       Square   diagonally
#   Circle   all eight ways     Triangle forward, left and right (never back)
# The square a piece leaves becomes a void for good. Each piece moves 7 times
# at most (its stamina). White moves first; the side with no legal move on
# its turn loses. No draw.
#
# Squares 0..63: row*8+col, row 0 at the top (rank 8), col 0 = file a.
# Pieces 0..7: 0-3 white, 4-7 black; Diamond, Triangle, Square, Circle.
# A move is the integer piece*16384 + from*128 + to, from and to being cells
# of the 10x10 grid (8x8 board plus a border).
#
# API (namespace ::q):
#   q::new-game   q::side   q::piece-at sq   q::void? sq   q::piece-sq p
#   q::piece-kind p   q::piece-side p   q::stamina-left p
#   q::legal (number)   q::legal-move i   q::make-move m   q::unmake-move
#   q::m-piece m  q::m-from m  q::m-to m   q::>move "e3-g5"  q::move>s m
#   q::sq>s sq  q::s>sq "e3"   q::level   q::think   q::outcome
#   q::clear-board  q::place p sq used  q::make-void sq  q::set-state s n

namespace eval q {
    variable offBoard -1
    variable collapsed -2
    variable stamina 7
    variable grid [lrepeat 100 0]       ;# 0 free, 1..8 piece+1, -1 off, -2 void
    variable pos  [lrepeat 8 0]         ;# grid cell of each piece
    variable used [lrepeat 8 0]         ;# moves made by each piece
    variable side 0
    variable nmoves 0
    variable history [lrepeat 64 0]
    variable maxMoves 2000
    variable mlist [lrepeat 2000 0]
    variable mtop 0
    variable level 3
    variable ply 0
    variable nodes 0
    variable winScore 10000
    variable seen [lrepeat 100 0]
    variable stamp 0
    variable queue [lrepeat 65 0]
    variable cuts [lrepeat 800 0]
    variable numLegal 0
    variable scores [lrepeat 2000 0]
    variable searchDepth 2
    variable noise 0
    variable strengths {1 40  1 0  2 0  3 0  4 0}
    variable levels 5
    variable seed 20261210
    variable rng 0
    variable shuffleOn 1      ;# 0: keep the generation order (benchmarks)

    # directions: steps on the grid, per piece (the Triangle depends on its side)
    variable pdirs {}
    foreach p {0 1 2 3 4 5 6 7} {
        switch [expr {$p & 3}] {
            0 {lappend pdirs {-10 10 1 -1}}
            1 {lappend pdirs [expr {$p >= 4 ? {10 1 -1} : {-10 1 -1}}]}
            2 {lappend pdirs {-9 -11 9 11}}
            3 {lappend pdirs {-10 10 1 -1 -9 -11 9 11}}
        }
    }

    proc sq>g {sq} {expr {($sq / 8 + 1) * 10 + $sq % 8 + 1}}
    proc g>sq {g}  {expr {($g / 10 - 1) * 8 + ($g % 10) - 1}}

    proc piece-kind {p} {expr {$p & 3}}
    proc piece-side {p} {expr {$p >> 2}}
    proc piece-sq {p} {variable pos; g>sq [lindex $pos $p]}
    proc stamina-left {p} {variable used; variable stamina; expr {$stamina - [lindex $used $p]}}
    proc piece-at {sq} {
        variable grid
        set c [lindex $grid [sq>g $sq]]
        expr {$c > 0 ? $c - 1 : -1}
    }
    proc void? {sq} {variable grid; expr {[lindex $grid [sq>g $sq]] == -2}}

    proc clear-board {} {
        variable grid; variable used; variable pos; variable stamina
        set grid [lrepeat 100 -1]
        for {set r 0} {$r < 8} {incr r} {
            for {set c 0} {$c < 8} {incr c} {lset grid [expr {($r + 1) * 10 + $c + 1}] 0}
        }
        set used [lrepeat 8 $stamina]   ;# absent: tired
        set pos [lrepeat 8 0]
    }
    proc place {p sq n} {
        variable grid; variable pos; variable used
        set g [sq>g $sq]
        lset pos $p $g
        lset grid $g [expr {$p + 1}]
        lset used $p $n
    }
    proc make-void {sq} {variable grid; lset grid [sq>g $sq] -2}
    proc set-state {s n} {variable side; variable nmoves; set side $s; set nmoves $n}

    proc m-piece {m} {expr {$m >> 14}}
    proc m-from-g {m} {expr {($m >> 7) & 127}}
    proc m-to-g {m} {expr {$m & 127}}
    proc m-from {m} {g>sq [m-from-g $m]}
    proc m-to {m} {g>sq [m-to-g $m]}

    # ---- moves ----
    proc gen-piece {p} {      ;# pushes the moves of piece p
        variable used; variable stamina; variable pos; variable grid
        variable mlist; variable mtop; variable pdirs
        if {[lindex $used $p] >= $stamina} return
        set from [lindex $pos $p]
        set base [expr {$p << 14 | $from << 7}]
        foreach d [lindex $pdirs $p] {
            set g [expr {$from + $d}]
            while {[lindex $grid $g] == 0} {
                lset mlist $mtop [expr {$base | $g}]
                incr mtop
                incr g $d
            }
        }
    }
    proc gen {} {
        variable side; variable mtop
        set base $mtop
        set b [expr {$side * 4}]
        for {set i 0} {$i < 4} {incr i} {gen-piece [expr {$b + $i}]}
        expr {$mtop - $base}
    }
    proc legal {} {variable mtop; set mtop 0; gen}
    proc legal-move {i} {variable mlist; lindex $mlist $i}

    proc piece-moves? {p} {
        variable used; variable stamina; variable pos; variable grid; variable pdirs
        if {[lindex $used $p] >= $stamina} {return 0}
        set from [lindex $pos $p]
        foreach d [lindex $pdirs $p] {
            if {[lindex $grid [expr {$from + $d}]] == 0} {return 1}
        }
        return 0
    }
    proc can-move? {s} {
        set b [expr {$s * 4}]
        for {set i 0} {$i < 4} {incr i} {
            if {[piece-moves? [expr {$b + $i}]]} {return 1}
        }
        return 0
    }
    proc outcome {} {variable side; expr {[can-move? $side] ? 0 : 1}}

    proc make-move {m} {
        variable nmoves; variable history; variable grid; variable pos; variable used; variable side
        incr nmoves
        lset history [expr {$nmoves - 1}] $m
        set p [expr {$m >> 14}]
        set to [expr {$m & 127}]
        lset grid [expr {($m >> 7) & 127}] -2
        lset grid $to [expr {$p + 1}]
        lset pos $p $to
        lset used $p [expr {[lindex $used $p] + 1}]
        set side [expr {1 - $side}]
    }
    proc unmake-move {} {
        variable nmoves; variable history; variable grid; variable pos; variable used; variable side
        if {$nmoves == 0} return
        set m [lindex $history [expr {$nmoves - 1}]]
        incr nmoves -1
        set p [expr {$m >> 14}]
        set from [expr {($m >> 7) & 127}]
        lset grid [expr {$m & 127}] 0
        lset grid $from [expr {$p + 1}]
        lset pos $p $from
        lset used $p [expr {[lindex $used $p] - 1}]
        set side [expr {1 - $side}]
    }

    proc new-game {} {
        variable side; variable nmoves; variable mtop
        clear-board
        set side 0; set nmoves 0; set mtop 0
        foreach {p row col} {0 7 0  1 6 2  2 5 4  3 4 6  4 0 7  5 1 5  6 2 3  7 3 1} {
            place $p [expr {$row * 8 + $col}] 0
        }
    }

    # ---- writing and reading moves ----
    proc sq>s {sq} {format %c%d [expr {97 + $sq % 8}] [expr {8 - $sq / 8}]}
    proc move>s {m} {return "[sq>s [m-from $m]]-[sq>s [m-to $m]]"}
    proc s>sq {s} {          ;# "e3" -> square, or -1
        if {[string length $s] < 2} {return -1}
        scan [string tolower [string index $s 0]] %c c
        set col [expr {$c - 97}]
        set row [expr {[string index $s 1] - 1}]
        if {![string is integer -strict [string index $s 1]] || $col < 0 || $col > 7 || $row < 0 || $row > 7} {return -1}
        expr {(7 - $row) * 8 + $col}
    }
    proc >move {s} {         ;# "e3-g5": a legal move, or -1
        if {[string length $s] < 5} {return -1}
        set f [s>sq [string range $s 0 1]]
        set t [s>sq [string range $s 3 4]]
        if {$f < 0 || $t < 0} {return -1}
        set n [legal]
        for {set i 0} {$i < $n} {incr i} {
            set m [legal-move $i]
            if {$f == [m-from $m] && $t == [m-to $m]} {return $m}
        }
        return -1
    }

    # ---- the search ----
    # free squares piece p can reach (flood fill), up to limit
    proc reach {p limit} {
        variable seen; variable stamp; variable queue; variable pos; variable grid; variable pdirs
        incr stamp
        set start [lindex $pos $p]
        lset seen $start $stamp
        lset queue 0 $start
        set qhead 0; set qtail 1
        set dirs [lindex $pdirs $p]
        while {$qhead < $qtail && $qtail < $limit + 1} {
            set g [lindex $queue $qhead]
            incr qhead
            foreach d $dirs {
                set h [expr {$g + $d}]
                while {[lindex $grid $h] == 0} {
                    if {[lindex $seen $h] != $stamp} {
                        lset seen $h $stamp
                        if {$qtail < 64} {lset queue $qtail $h; incr qtail}
                    }
                    incr h $d
                }
            }
        }
        expr {min($qtail - 1, $limit)}
    }
    proc moves-left {s} {
        variable used; variable stamina
        set n 0
        set b [expr {$s * 4}]
        for {set i 0} {$i < 4} {incr i} {
            set p [expr {$b + $i}]
            set k [expr {$stamina - [lindex $used $p]}]
            if {$k > 0} {incr n [reach $p $k]}
        }
        return $n
    }
    proc mobility {s} {
        variable side; variable mtop
        set old $side; set side $s
        set base $mtop
        set n [gen]
        set mtop $base
        set side $old
        return $n
    }
    proc evaluate-side {} {
        variable side
        set o [expr {1 - $side}]
        expr {([moves-left $side] - [moves-left $o]) * 16 + [mobility $side] - [mobility $o]}
    }

    proc cut-cell {m} {expr {($m >> 14) * 100 + ($m & 127)}}
    proc clear-cuts {} {variable cuts; set cuts [lrepeat 800 0]}
    proc best-first {k n} {
        variable mlist; variable cuts
        set b $k
        set bv [lindex $cuts [cut-cell [lindex $mlist $k]]]
        for {set i [expr {$k + 1}]} {$i < $n} {incr i} {
            set v [lindex $cuts [cut-cell [lindex $mlist $i]]]
            if {$v > $bv} {set bv $v; set b $i}
        }
        if {$b != $k} {
            set v [lindex $mlist $b]
            lset mlist $b [lindex $mlist $k]
            lset mlist $k $v
        }
    }
    proc alpha-beta {alpha beta depth} {
        variable nodes; variable ply; variable winScore; variable side
        variable mtop; variable mlist; variable cuts
        incr nodes
        if {$depth == 0} {
            if {[can-move? $side]} {return [evaluate-side]}
            return [expr {$ply - $winScore}]
        }
        set base $mtop
        if {[gen] == 0} {set mtop $base; return [expr {$ply - $winScore}]}
        set top $mtop
        set i $base
        while {$i < $top} {
            if {$depth > 1} {best-first $i $top}
            set m [lindex $mlist $i]
            make-move $m
            incr ply
            if {$i == $base} {
                set s [expr {-[alpha-beta [expr {-$beta}] [expr {-$alpha}] [expr {$depth - 1}]]}]
            } else {
                set s [expr {-[alpha-beta [expr {-$alpha - 1}] [expr {-$alpha}] [expr {$depth - 1}]]}]
                if {$s > $alpha && $s < $beta} {
                    set s [expr {-[alpha-beta [expr {-$beta}] [expr {1 - $s}] [expr {$depth - 1}]]}]
                }
            }
            incr ply -1
            unmake-move
            if {$s > $alpha} {set alpha $s}
            if {$alpha >= $beta} {
                set c [cut-cell $m]
                lset cuts $c [expr {[lindex $cuts $c] + $depth * $depth}]
                break
            }
            incr i
        }
        set mtop $base
        return $alpha
    }

    # ---- the root ----
    proc random {n} {      ;# 0..n-1 (LCG, 16 high bits)
        variable rng
        if {$n < 2} {return 0}
        set rng [expr {($rng * 1103515245 + 12345) & 0x7fffffff}]
        expr {($rng >> 16) % $n}
    }
    proc swap-both {i j} {
        variable mlist; variable scores
        set t [lindex $mlist $i]; lset mlist $i [lindex $mlist $j]; lset mlist $j $t
        set t [lindex $scores $i]; lset scores $i [lindex $scores $j]; lset scores $j $t
    }
    proc shuffle {} {
        variable numLegal; variable mlist
        for {set i 0} {$i < $numLegal - 1} {incr i} {
            set j [random [expr {$i + 2}]]
            set t [lindex $mlist $i]; lset mlist $i [lindex $mlist $j]; lset mlist $j $t
        }
    }
    proc sort-root {} {
        variable numLegal; variable scores
        for {set i 1} {$i < $numLegal} {incr i} {
            set j $i
            while {$j > 0 && [lindex $scores [expr {$j - 1}]] < [lindex $scores $j]} {
                swap-both [expr {$j - 1}] $j
                incr j -1
            }
        }
    }
    proc root {depth full} {
        variable numLegal; variable ply; variable winScore; variable scores
        set alpha [expr {-($winScore + 1)}]
        for {set i 0} {$i < $numLegal} {incr i} {
            make-move [legal-move $i]
            set ply 1
            if {$i == 0 || $full} {
                set hi [expr {$full ? $winScore + 1 : -$alpha}]
                set s [expr {-[alpha-beta [expr {-($winScore + 1)}] $hi [expr {$depth - 1}]]}]
            } else {
                set s [expr {-[alpha-beta [expr {-$alpha - 1}] [expr {-$alpha}] [expr {$depth - 1}]]}]
                if {$s > $alpha} {
                    set s [expr {-[alpha-beta [expr {-($winScore + 1)}] [expr {1 - $s}] [expr {$depth - 1}]]}]
                }
            }
            set ply 0
            unmake-move
            lset scores $i $s
            if {$s > $alpha} {set alpha $s}
        }
    }
    proc strength! {} {
        variable level; variable levels; variable strengths; variable searchDepth; variable noise
        if {$level < 1 || $level > $levels} return
        set searchDepth [lindex $strengths [expr {($level - 1) * 2}]]
        set noise [lindex $strengths [expr {($level - 1) * 2 + 1}]]
    }
    proc choose-move {} {
        variable noise; variable numLegal; variable scores; variable winScore
        if {$noise == 0 || abs([lindex $scores 0]) > $winScore - 100} {return [legal-move 0]}
        set bestI 0; set best [expr {-2 * $winScore}]
        for {set i 0} {$i < $numLegal} {incr i} {
            set v [expr {[lindex $scores $i] + [random $noise]}]
            if {$best < $v} {set best $v; set bestI $i}
        }
        legal-move $bestI
    }
    proc think {} {
        variable numLegal; variable nodes; variable searchDepth; variable noise; variable scores; variable winScore; variable shuffleOn
        strength!
        set nodes 0; clear-cuts
        set numLegal [legal]
        if {$numLegal == 0} {return 0}
        if {$numLegal == 1} {return [legal-move 0]}
        if {$shuffleOn} shuffle
        set dmax [expr {max($searchDepth, 1)}]
        for {set d 1} {$d <= $dmax} {incr d} {
            root $d [expr {$noise != 0 && $d == $dmax}]
            sort-root
            if {abs([lindex $scores 0]) > $winScore - 100} break
        }
        choose-move
    }
    proc seed! {s} {variable rng; set rng $s}
    seed! $seed
}
