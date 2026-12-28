Red [
	Title:   "QARANTA, the game played by pointing"
	Purpose: "The piece taken, the last move, taking back, sides, squares on the screen"
	Notes:   {
		Port to Red of examples/games/qaranta/qaranta_play.fs (Lugforth).
		(c) 2026 Steve Gardner (explaya) for the rules; CC BY-NC 4.0, see qaranta.red.
	}
]

;-- A game of QARANTA played by pointing at squares, for any front end that
;-- draws a board (qaranta-console.red, qaranta-view.red): the piece taken,
;-- the last move, who the computer is, taking back, changing sides. It draws
;-- nothing, on top of qaranta.red. A front end sets the two blocks
;-- on-moved (after each move: a sound, the end of the game) and on-changed
;-- (the board is to be drawn again). Squares are 0 to 63, -1 for none.

computer:  1			;-- the side of the computer, 0 white 1 black, -1 nobody
flipped:   false		;-- the board seen from black
selected: -1			;-- the piece taken, -1 for none
last-move: 0			;-- the last move played, 0 for none
on-moved:   []			;-- blocks, run with do: a front end sets them
on-changed: []

computer-turn?: func [][to logic! all [side = computer  0 = outcome]]
play-move: func [m [integer!]][
	last-move: m  make-move m  selected: -1
	do on-moved  do on-changed
]
find-move: func [f [integer!] t [integer!] /local i m][	;-- the legal move from f to t, 0 for none
	repeat i legal [
		m: legal-move i - 1
		if all [f = m-from m  t = m-to m][return m]
	]
	0
]
target?: func [sq [integer!] /local i m][		;-- a square where the piece taken can go
	if selected < 0 [return false]
	repeat i legal [
		m: legal-move i - 1
		if all [selected = m-piece m  sq = m-to m][return true]
	]
	false
]
movable?: func [sq [integer!] /local p i][		;-- a piece of the side to move with a legal move
	p: piece-at sq
	if p < 0 [return false]
	if (idiv p 4) <> side [return false]
	repeat i legal [if p = m-piece legal-move i - 1 [return true]]
	false
]
last-square?: func [sq [integer!]][			;-- the square the last move left, or reached
	if last-move = 0 [return false]
	to logic! any [sq = m-from last-move  sq = m-to last-move]
]
click: func [sq [integer!] /local p m][			;-- a square pointed at: take a piece, or move it there
	if any [0 <> outcome  computer-turn?][exit]
	if sq < 0 [exit]
	if movable? sq [
		p: piece-at sq
		selected: either p = selected [-1][p]
		do on-changed
		exit
	]
	if selected < 0 [exit]
	m: find-move (piece-sq selected) sq
	either m <> 0 [play-move m][selected: -1  do on-changed]
]
computer-plays: func [/local m][m: think  if m <> 0 [play-move m]]
last-from-history: func [][			;-- the move before, after a take back
	last-move: either nmoves > 0 [pick history nmoves][0]
]
take-back: func [][				;-- to the last position where it was your turn
	if nmoves = 0 [exit]
	unmake-move
	if computer >= 0 [
		if all [side = computer  nmoves > 0][unmake-move]
	]
	last-from-history  selected: -1  do on-changed
]
restart: func [][new-game  last-move: 0  selected: -1  do on-changed]
play-as: func [s [integer!]][				;-- you play the side s, the computer the other one
	flipped: (s = 1)  computer: 1 - s  selected: -1  do on-changed
]
change-sides: func [][play-as either computer < 0 [side][computer]]
two-players: func [][					;-- or against the computer again, which takes the other side
	computer: either computer < 0 [1 - side][-1]
	do on-changed
]

;-- ---- Squares on the screen: size is the side of a square, in pixels ----
>screen: func [sq [integer!] size [integer!] /local row col][	;-- the top left of a square, a pair
	row: idiv sq 8  col: sq % 8
	if flipped [row: 7 - row  col: 7 - col]
	as-pair (col * size) (row * size)
]
screen>: func [pt size [integer!] /local xy row col][	;-- the square at pt (a pair or a point) from the top left, -1 for none
	xy: as-pair (to integer! pt/x) (to integer! pt/y)
	if any [xy/x < 0  xy/y < 0][return -1]
	col: idiv xy/x size  row: idiv xy/y size
	if any [col > 7  row > 7][return -1]
	if flipped [row: 7 - row  col: 7 - col]
	(row * 8) + col
]
