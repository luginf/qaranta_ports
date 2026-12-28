Red [Title: "QARANTA benchmark"]

#include %qaranta-sys.red
#include %qaranta-play.red

no-shuffle

;-- Benchmark: think time from the starting position, levels 2..5, no
;-- shuffle (same nodes in every port). Best of 3 runs, level 5 once.
bench: func [/local lv best r t m][
	foreach lv [2 3 4 5][
		best: 1e9
		repeat r 3 [
			new-game  level: lv
			t: now/precise
			m: think
			t: to float! difference now/precise t
			if t < best [best: t]
			if all [lv = 5 r = 1][break]
		]
		print rejoin ["level " lv ": " round/to best 0.001 " s  " nodes " nodes  move " move>s m]
	]
]

print "Red/System"
bench
