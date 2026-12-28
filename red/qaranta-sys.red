Red [
	Title:   "QARANTA engine, Red/System version"
	Purpose: "The same words as qaranta.red, the work done by qaranta.reds (machine code)"
	Notes:   {
		A drop-in replacement of qaranta.red: include this file instead of it and
		the game, the console and the window work unchanged. The search is about
		50 times faster (level 5: 0.2 s instead of 9 s).
		QARANTA, its rules and its pieces: (c) 2026 Steve Gardner (explaya);
		CC BY-NC 4.0, see qaranta.red.
	}
]

#system-global [#include %qaranta.reds]

;-- The Red words (side, nmoves, history, level) are copies, set after each
;-- change made by the engine: do not set them by hand, use set-state.
side:    0
nmoves:  0
level:   3
history: make block! 64
loop 64 [append history 0]
qaranta-seed: 20261210

;-- integer division, as in qaranta.red
idiv: func [a [integer!] b [integer!]][to integer! (a - (a % b)) / b]

sys-init:      routine [][q-init]
sys-new-game:  routine [][q-new-game]
sys-state:     routine [s [integer!] n [integer!]][q-side: s  q-nmoves: n]
sys-side:      routine [return: [integer!]][q-side]
sys-nmoves:    routine [return: [integer!]][q-nmoves]
sys-level:     routine [n [integer!]][q-level: n]
sys-seed:      routine [n [integer!]][q-seed: n]
sys-make-move: routine [m [integer!]][q-make-move m]
sys-unmake:    routine [][q-unmake-move]
sync: func [][side: sys-side  nmoves: sys-nmoves]

clear-board:   routine [][q-clear-board]
place:         routine [p [integer!] sq [integer!] n [integer!]][q-place p sq n]
make-void:     routine [sq [integer!]][q-make-void sq]
piece-at:      routine [sq [integer!] return: [integer!]][q-piece-at sq]
void?:         routine [sq [integer!] return: [logic!]][q-void? sq]
piece-sq:      routine [p [integer!] return: [integer!]][q-piece-sq p]
piece-kind:    routine [p [integer!] return: [integer!]][q-piece-kind p]
piece-side:    routine [p [integer!] return: [integer!]][q-piece-side p]
stamina-left:  routine [p [integer!] return: [integer!]][q-stamina-left p]
legal:         routine [return: [integer!]][q-legal]
legal-move:    routine [i [integer!] return: [integer!]][q-legal-move i]
m-piece:       routine [m [integer!] return: [integer!]][q-m-piece m]
m-from:        routine [m [integer!] return: [integer!]][q-m-from m]
m-to:          routine [m [integer!] return: [integer!]][q-m-to m]
outcome:       routine [return: [integer!]][q-outcome]
nodes:         routine [return: [integer!]][q-nodes]
no-shuffle:    routine [][q-shuffle-on: 0]

set-state: func [s [integer!] n [integer!]][sys-state s n  side: s  nmoves: n]
make-move: func [m [integer!]][
	sys-make-move m  sync
	poke history nmoves m
]
unmake-move: func [][sys-unmake  sync]
new-game: func [][sys-new-game  sync]
think: func [][sys-level level  sys-think]
sys-think: routine [return: [integer!]][q-think]

sys-init
sys-seed qaranta-seed
sync

#include %qaranta-moves.red
