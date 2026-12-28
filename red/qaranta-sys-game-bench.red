Red [Title: "QARANTA game benchmark"]

#include %qaranta-sys.red
#include %qaranta-play.red

no-shuffle

;-- The engine plays itself: level 4, 10 half moves from the start, no shuffle,
;-- no noise. Same moves and nodes in every port.
game: func [/local plies lv moves total t m][
	plies: 10  lv: 4  moves: copy ""  total: 0
	new-game  level: lv
	t: now/precise
	loop plies [
		m: think
		append moves rejoin [move>s m " "]
		total: total + nodes
		make-move m
	]
	t: to float! difference now/precise t
	print rejoin ["game level " lv ", " plies " plies: " round/to t 0.001 " s  " total " nodes  " moves]
]
print "Red/System"
game
