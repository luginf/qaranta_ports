# Tests of the Tcl QARANTA engine (the engine part of the Red tests).
#   tclsh qaranta_tests.tcl   -> ends with PASS
source [file join [file dirname [info script]] qaranta.tcl]
namespace eval q {
variable tn 0
variable tfail 0
proc t= {actual expected} {
    variable tn; variable tfail
    incr tn
    if {$actual ne $expected} {puts "FAIL test $tn got '$actual' expected '$expected'"; incr tfail}
}
proc sq {s} {s>sq $s}
proc move! {s} {set m [>move $s]; if {$m < 0} {return false}; make-move $m; return true}
proc none {s} {expr {[>move $s] < 0 ? "true" : "false"}}
proc tf {b} {expr {$b ? "true" : "false"}}

t= [sq a1] 56  ; t= [sq h8] 7 ; t= [sq e3] 44 ; t= [sq i1] -1 ; t= [sq a9] -1
t= [sq E3] 44
t= [sq>s 44] e3

new-game; t= $side 0; t= $nmoves 0; t= [outcome] 0
t= [piece-at [sq a1]] 0; t= [piece-at [sq c2]] 1; t= [piece-at [sq e3]] 2
t= [piece-at [sq g4]] 3; t= [piece-at [sq h8]] 4; t= [piece-at [sq f7]] 5
t= [piece-at [sq d6]] 6; t= [piece-at [sq b5]] 7; t= [piece-at [sq d4]] -1
t= [piece-kind 3] 3; t= [piece-side 5] 1; t= [stamina-left 0] 7
t= [legal] 61
proc count-of {p} {
    set n 0
    for {set i 0} {$i < [legal]} {incr i} {if {$p == [m-piece [legal-move $i]]} {incr n}}
    return $n
}
t= [count-of 0] 14; t= [count-of 1] 13; t= [count-of 2] 11; t= [count-of 3] 23

t= [move! e3-g5] true; t= $side 1; t= [tf [void? [sq e3]]] true; t= [piece-at [sq g5]] 2
t= [stamina-left 2] 6
t= [move! b5-b4] true; t= [tf [void? [sq b5]]] true
t= [none a1-b2] true
t= [none a1-a8] false
t= [none c2-c1] true
t= [none c2-a2] false
t= [none g5-e3] true
t= [none g5-d2] true
t= [none g4-g5] true
t= [move>s [>move a1-a8]] a1-a8
unmake-move; unmake-move; t= $nmoves 0; t= $side 0
t= [piece-at [sq e3]] 2; t= [tf [void? [sq e3]]] false; t= [stamina-left 2] 7; t= [legal] 61

clear-board; set-state 1 0
place 5 [sq d5] 0; place 0 [sq h1] 7
t= [none d5-d4] false; t= [none d5-d6] true; t= [none d5-a5] false

clear-board; set-state 0 0
place 3 [sq d4] 7; place 4 [sq h8] 0
t= [legal] 0; t= [outcome] 1
place 3 [sq d4] 6; t= [expr {[legal] > 0}] 1; t= [outcome] 0

clear-board; set-state 0 0
place 0 [sq a1] 0; make-void [sq a2]; make-void [sq b1]; place 4 [sq h8] 0
t= [outcome] 1; t= [think] 0
t= [piece-at [sq b1]] -1; t= [tf [void? [sq a2]]] true

set level 2
clear-board; set-state 0 0
place 0 [sq a1] 0; make-void [sq b1]; make-void [sq a3]; place 4 [sq h8] 0
t= [move>s [think]] a1-a2
clear-board; set-state 0 0
place 4 [sq a8] 0; make-void [sq b8]
place 0 [sq h1] 0; make-void [sq h2]
place 1 [sq c7] 0
t= [move>s [think]] c7-a7
new-game; t= [expr {[think] != 0}] 1; t= $nmoves 0
set level 1; new-game
while {[outcome] == 0} {make-move [think]}
t= [expr {$nmoves < 57}] 1; t= [legal] 0

if {$tfail == 0} {puts "PASS $tn tests"} else {puts "FAILED $tfail"; exit 1}
}
