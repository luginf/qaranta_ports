# Game benchmark: the engine plays itself, level 4, 10 half moves from the
# start, no shuffle, no noise. Prints the moves, the nodes and the time.
source [file join [file dirname [info script]] qaranta.tcl]
set q::shuffleOn 0
set plies 10; set lv 4
q::new-game; set q::level $lv
set moves {}; set total 0
set us [lindex [time {
    for {set i 0} {$i < $plies} {incr i} {
        set m [q::think]
        lappend moves [q::move>s $m]
        incr total $q::nodes
        q::make-move $m
    }
} 1] 0]
puts "Tcl [info patchlevel]"
puts [format "game level %d, %d plies: %.3f s  %d nodes  %s" $lv $plies [expr {$us / 1e6}] $total [join $moves " "]]
