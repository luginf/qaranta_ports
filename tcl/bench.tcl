# Benchmark: think time from the starting position, levels 2..5 (no noise).
# Same protocol in every port: best of 3 runs, nodes of the last run.
source [file join [file dirname [info script]] qaranta.tcl]
set q::shuffleOn 0   ;# deterministic: same nodes in every port
puts "Tcl [info patchlevel]"
foreach lv {2 3 4 5} {
    set best 1e9
    for {set r 0} {$r < 3} {incr r} {
        q::new-game; set q::level $lv
        set t [lindex [time {set m [q::think]} 1] 0]
        if {$t < $best} {set best $t}
        if {$lv == 5 && $r == 0} break  ;# level 5 is slow: once
    }
    puts [format "level %d: %9.3f s  %9d nodes  move %s" $lv [expr {$best / 1e6}] $q::nodes [q::move>s $m]]
}
