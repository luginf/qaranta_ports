Red [
	Title:   "QARANTA engine"
	Purpose: "Rules, moves and search of QARANTA; draws nothing"
	Notes:   {
		Port to Red of examples/games/qaranta/qaranta.fs (Lugforth).
		QARANTA, its rules and its pieces: (c) 2026 Steve Gardner (explaya),
		https://qarantagame.itch.io/qaranta. This port is under the same licence
		as the rules, the Creative Commons Attribution-NonCommercial 4.0
		International (CC BY-NC 4.0): https://creativecommons.org/licenses/by-nc/4.0/
		Share and adapt it with attribution, never for a commercial purpose.
	}
]

;-- An engine for QARANTA. It draws nothing: qaranta-console.red and
;-- qaranta-view.red are two front ends on it.
;--
;-- The rules: two players, an 8x8 board, four pieces each, no captures.
;-- A piece slides any number of free squares in its directions, without
;-- jumping over a piece or a void:
;--   Diamond (+)   orthogonally         Square (x)   diagonally
;--   Circle (o)    in all eight         Triangle     forward, left and right
;--                 directions                        (never backward)
;-- The square a piece leaves becomes a void for good: nothing enters it or
;-- crosses it again. Each piece moves 7 times at most (its stamina). White
;-- moves first; the side that has no legal move on its turn loses. A game
;-- lasts 56 half moves at most and cannot be drawn.
;-- Start: white Diamond a1, Triangle c2, Square e3, Circle g4; black
;-- Diamond h8, Triangle f7, Square d6, Circle b5 (the board turned round).
;--
;-- Squares are numbered 0 to 63: row * 8 + col, row 0 at the top (rank 8),
;-- col 0 on the left (file a). Pieces are 0 to 7: 0-3 white, 4-7 black, in
;-- the order Diamond, Triangle, Square, Circle. Moves are written e3-g5.
;-- Like the Forth original, the words count from 0 (pieces, squares, the
;-- i-th legal move); the blocks behind them count from 1, as Red does.
;--
;-- The words for a front end:
;--   new-game                  the starting position, white to move
;--   side                      who is to move: 0 white, 1 black
;--   piece-at sq               the piece on a square, -1 for none
;--   void? sq                  a square that has collapsed
;--   piece-sq p                where a piece stands
;--   piece-kind p              0 Diamond, 1 Triangle, 2 Square, 3 Circle
;--   piece-side p              its owner
;--   stamina-left p            the moves it has left, 7 to 0
;--   legal                     the legal moves (their number); legal-move i
;--   make-move m               plays a move; unmake-move takes back the last one
;--   m-piece m, m-from m, m-to m   the parts of a move
;--   >move "e3-g5"             reads a legal move: the move, or none
;--   move>s m                  writes it;  sq>s sq writes "e3";  s>sq "e3"
;--   level                     the strength, 1 to 5 (3 at first; strengths)
;--   think                     the move of the computer, 0 when there is none
;--   outcome                   0 the game goes on, 1 the side to move has lost
;--   nmoves                    half moves played;   qaranta-seed
;--   clear-board, place p sq used, make-void sq    to set a position
;--                             (a piece not placed is off the board and never moves)

;-- ---- The board: a 10x10 grid, a border around the 8x8 ----
;-- a cell: 0 free, 1..8 the piece 0..7 plus one, -1 off the board, -2 a void
off-board: -1
collapsed: -2
stamina:    7
grid: make block! 100
loop 100 [append grid 0]

cell-at:  func [g [integer!]][pick grid g + 1]
cell-set: func [g [integer!] c [integer!]][poke grid g + 1 c]
rc>g: func [row [integer!] col [integer!]][((row + 1) * 10) + col + 1]
;-- integer division (in this Red, / on integers gives a float)
idiv: func [a [integer!] b [integer!]][to integer! (a - (a % b)) / b]
sq>g: func [sq [integer!]][rc>g (idiv sq 8) (sq % 8)]
g>sq: func [g [integer!]][(((idiv g 10) - 1) * 8) + ((g % 10) - 1)]

pos:  make block! 8				;-- the grid cell of each piece
used: make block! 8				;-- the moves each piece has made
loop 8 [append pos 0  append used 0]
side: 0
piece-kind:   func [p [integer!]][p and 3]
piece-side:   func [p [integer!]][idiv p 4]
piece-sq:     func [p [integer!]][g>sq pick pos p + 1]
stamina-left: func [p [integer!]][stamina - pick used p + 1]
piece-at: func [sq [integer!] /local c][
	c: cell-at sq>g sq
	either c > 0 [c - 1][-1]
]
void?: func [sq [integer!]][collapsed = cell-at sq>g sq]

clear-board: func [/local i r c][
	repeat i 100 [poke grid i off-board]
	repeat r 8 [repeat c 8 [cell-set rc>g (r - 1) (c - 1) 0]]
	repeat i 8 [poke used i stamina  poke pos i 0]		;-- absent: tired
]
place: func [p [integer!] sq [integer!] n [integer!] /local g][
	g: sq>g sq
	poke pos p + 1 g
	cell-set g p + 1
	poke used p + 1 n
]
make-void: func [sq [integer!]][cell-set sq>g sq collapsed]

;-- ---- Directions: steps on the grid ----
diamond-dirs: [-10 10 1 -1]				;-- orthogonal
square-dirs:  [-9 -11 9 11]				;-- diagonal
circle-dirs:  [-10 10 1 -1 -9 -11 9 11]
up-dirs:      [-10 1 -1]				;-- the white Triangle: forward, right, left
down-dirs:    [10 1 -1]					;-- the black one
dirs-of: func [p [integer!]][
	switch piece-kind p [
		0 [diamond-dirs]
		1 [either 1 = piece-side p [down-dirs][up-dirs]]
		2 [square-dirs]
		3 [circle-dirs]
	]
]

;-- ---- Moves: piece * 16384 + from * 128 + to, on the grid ----
m-piece:  func [m [integer!]][idiv m 16384]
m-from-g: func [m [integer!]][(idiv m 128) and 127]
m-to-g:   func [m [integer!]][m and 127]
m-from:   func [m [integer!]][g>sq m-from-g m]
m-to:     func [m [integer!]][g>sq m-to-g m]
make-m:   func [p [integer!] src [integer!] dest [integer!]][(p * 16384) + (src * 128) + dest]

max-moves: 2000
mlist: make block! max-moves
loop max-moves [append mlist 0]
mtop: 0
push-move: func [m [integer!]][
	if mtop < max-moves [mtop: mtop + 1  poke mlist mtop m]
]
gen-piece: func [p [integer!] /local from g d][		;-- pushes the moves of the piece p
	if (pick used p + 1) >= stamina [exit]
	from: pick pos p + 1
	foreach d dirs-of p [
		g: from
		while [g: g + d  0 = cell-at g][push-move make-m p from g]
	]
]
gen: func [/local base i][		;-- pushes the moves of the side to move, gives their number
	base: mtop
	repeat i 4 [gen-piece (side * 4) + i - 1]
	mtop - base
]
legal: func [][mtop: 0  gen]
legal-move: func [i [integer!]][pick mlist i + 1]

piece-moves?: func [p [integer!] /local from d][	;-- has the piece p a move now?
	if (pick used p + 1) >= stamina [return false]
	from: pick pos p + 1
	foreach d dirs-of p [if 0 = cell-at from + d [return true]]
	false
]
can-move?: func [s [integer!] /local i][
	repeat i 4 [if piece-moves? (s * 4) + i - 1 [return true]]
	false
]
outcome: func [][either can-move? side [0][1]]

history: make block! 64
loop 64 [append history 0]
nmoves: 0
make-move: func [m [integer!] /local p][
	nmoves: nmoves + 1
	poke history nmoves m
	p: m-piece m
	cell-set m-from-g m collapsed
	cell-set m-to-g m p + 1
	poke pos p + 1 m-to-g m
	poke used p + 1 (pick used p + 1) + 1
	side: 1 - side
]
unmake-move: func [/local m p][
	if nmoves = 0 [exit]
	m: pick history nmoves
	nmoves: nmoves - 1
	p: m-piece m
	cell-set m-to-g m 0
	cell-set m-from-g m p + 1
	poke pos p + 1 m-from-g m
	poke used p + 1 (pick used p + 1) - 1
	side: 1 - side
]

set-state: func [s [integer!] n [integer!]][side: s  nmoves: n]	;-- to set a position (with the Red/System engine, side is not a Red word)

new-game: func [/local p row col start][
	clear-board  side: 0  nmoves: 0  mtop: 0
	start: [0 7 0  1 6 2  2 5 4  3 4 6  4 0 7  5 1 5  6 2 3  7 3 1]	;-- piece row col
	foreach [p row col] start [place p (row * 8) + col 0]
]

#include %qaranta-moves.red

;-- ---- The search ----
;-- A piece that cannot move now never will: its neighbours are voids, the
;-- border, or pieces that leave voids behind. So a side has at most, for
;-- each piece, the smaller of its stamina and the free squares it can reach
;-- in several moves: the evaluation compares these counts, the moves left.
seen: make block! 100
loop 100 [append seen 0]
stamp: 0
queue: make block! 65
loop 65 [append queue 0]
reach: func [p [integer!] limit [integer!] /local g h d qhead qtail][	;-- free squares p can reach, up to limit
	stamp: stamp + 1
	poke seen (pick pos p + 1) + 1 stamp
	poke queue 1 pick pos p + 1
	qhead: 0  qtail: 1
	while [all [qhead < qtail  qtail < (limit + 1)]][
		g: pick queue qhead + 1
		qhead: qhead + 1
		foreach d dirs-of p [
			h: g
			while [h: h + d  0 = cell-at h][
				if (pick seen h + 1) <> stamp [
					poke seen h + 1 stamp
					if qtail < 64 [qtail: qtail + 1  poke queue qtail h]
				]
			]
		]
	]
	min (qtail - 1) limit
]
moves-left: func [s [integer!] /local n i p k][		;-- the moves a side may still make
	n: 0
	repeat i 4 [
		p: (s * 4) + i - 1
		k: stamina-left p
		if k > 0 [n: n + reach p k]
	]
	n
]
mobility: func [s [integer!] /local old base n][		;-- the moves of a side now
	old: side  side: s
	base: mtop
	n: gen
	mtop: base
	side: old
	n
]
win-score: 10000
evaluate-side: func [][			;-- for the side to move
	(((moves-left side) - (moves-left 1 - side)) * 16)
	+ (mobility side) - (mobility 1 - side)
]

level: 3			;-- the strength of think, 1 to 5 (strengths below); 0: as set
ply: 0
nodes: 0
;-- the history of the moves that cut the search, by piece and square: they
;-- are tried first, so that alpha-beta cuts sooner
cuts: make block! 800
loop 800 [append cuts 0]
cut-cell: func [m [integer!]][((m-piece m) * 100) + (m-to-g m) + 1]
clear-cuts: func [/local i][repeat i 800 [poke cuts i 0]]
best-first: func [k [integer!] n [integer!] /local b bv i v][	;-- the move with the best history from k to n, to k
	b: k
	bv: pick cuts cut-cell pick mlist k + 1
	i: k + 1
	while [i < n][
		v: pick cuts cut-cell pick mlist i + 1
		if v > bv [bv: v  b: i]
		i: i + 1
	]
	if b <> k [
		v: pick mlist b + 1
		poke mlist b + 1 pick mlist k + 1
		poke mlist k + 1 v
	]
]
alpha-beta: func [alpha [integer!] beta [integer!] depth [integer!] /local base top s i m][
	nodes: nodes + 1
	if depth = 0 [
		return either can-move? side [evaluate-side][0 - (win-score - ply)]
	]
	base: mtop
	if 0 = gen [mtop: base  return 0 - (win-score - ply)]
	top: mtop
	i: base
	while [i < top][
		if depth > 1 [best-first i top]
		m: pick mlist i + 1
		make-move m
		ply: ply + 1
		either i = base [
			s: 0 - alpha-beta (0 - beta) (0 - alpha) (depth - 1)
		][	;-- the others with a null window: are they better at all?
			s: 0 - alpha-beta (0 - (alpha + 1)) (0 - alpha) (depth - 1)
			if all [s > alpha  s < beta][
				s: 0 - alpha-beta (0 - beta) (0 - (s - 1)) (depth - 1)
			]
		]
		ply: ply - 1
		unmake-move
		if s > alpha [alpha: s]
		if alpha >= beta [
			poke cuts cut-cell m (pick cuts cut-cell m) + (depth * depth)
			break
		]
		i: i + 1
	]
	mtop: base
	alpha
]

qaranta-seed: 20261210
random/seed qaranta-seed
qaranta-random: func [n [integer!]][either n < 2 [0][(random n) - 1]]	;-- 0..n-1
num-legal: 0
swap-legal: func [i [integer!] j [integer!] /local t][
	t: pick mlist i + 1
	poke mlist i + 1 pick mlist j + 1
	poke mlist j + 1 t
]
shuffle-on: true			;-- false: keep the generation order (benchmarks)
shuffle: func [/local i][		;-- the computer does not play the same game twice
	if num-legal > 1 [
		repeat i num-legal - 1 [swap-legal i qaranta-random i + 1]
	]
]
scores: make block! max-moves
loop max-moves [append scores 0]
score-of: func [i [integer!]][pick scores i + 1]
swap-both: func [i [integer!] j [integer!] /local t][	;-- two moves of mlist and their scores
	swap-legal i j
	t: pick scores i + 1
	poke scores i + 1 pick scores j + 1
	poke scores j + 1 t
]
sort-root: func [/local i j][	;-- the best scores first, for the next depth
	if num-legal > 1 [
		repeat i num-legal - 1 [
			j: i
			while [all [j > 0  (score-of j - 1) < (score-of j)]][
				swap-both j - 1 j
				j: j - 1
			]
		]
	]
]
root: func [depth [integer!] full [logic!] /local alpha s i][	;-- scores the moves of mlist; full: each one exactly
	alpha: 0 - (win-score + 1)
	i: 0
	while [i < num-legal][
		make-move legal-move i
		ply: 1
		either any [i = 0 full][
			s: 0 - alpha-beta (0 - (win-score + 1))
				(either full [win-score + 1][0 - alpha])
				(depth - 1)
		][
			s: 0 - alpha-beta (0 - (alpha + 1)) (0 - alpha) (depth - 1)
			if s > alpha [
				s: 0 - alpha-beta (0 - (win-score + 1)) (0 - (s - 1)) (depth - 1)
			]
		]
		ply: 0
		unmake-move
		poke scores i + 1 s
		if s > alpha [alpha: s]
		i: i + 1
	]
]

;-- The strength of the computer: how deep it looks (half moves), and how much
;-- it blurs its choice (noise, in 16ths of a move left: a move within about
;-- that much of the best may be played instead). level 1 to 5 takes a line of
;-- the table; level 0 keeps the values as they are set. The table comes from
;-- matches between them (README, "The levels").
search-depth: 2
noise: 0
strengths: [	;-- depth noise
	1 40		;-- 1
	1  0		;-- 2
	2  0		;-- 3
	3  0		;-- 4
	4  0		;-- 5
]
levels: 5
strength!: func [][			;-- the values of level
	if any [level < 1 level > levels][exit]
	search-depth: pick strengths (level - 1) * 2 + 1
	noise: pick strengths (level - 1) * 2 + 2
]
choose-move: func [/local best-i best v i][	;-- the best move, or one near it with noise
	if any [noise = 0  (absolute score-of 0) > (win-score - 100)][return legal-move 0]	;-- a won game: no blur
	best-i: 0
	best: 0 - (2 * win-score)
	repeat i num-legal [
		v: (score-of i - 1) + qaranta-random noise + 1
		if best < v [best: v  best-i: i - 1]
	]
	legal-move best-i
]
think: func [/local d dmax][		;-- the move of the computer for side, 0 when there is none
	strength!
	nodes: 0  clear-cuts
	num-legal: legal
	if num-legal = 0 [return 0]
	if num-legal = 1 [return legal-move 0]
	if shuffle-on [shuffle]
	dmax: max search-depth 1
	d: 1
	while [d <= dmax][
		root d (to logic! all [noise <> 0  d = dmax])
		sort-root
		if (absolute score-of 0) > (win-score - 100) [break]
		d: d + 1
	]
	choose-move
]
