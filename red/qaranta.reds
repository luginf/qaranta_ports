Red/System [
	Title:   "QARANTA engine, in Red/System"
	Purpose: "Rules, moves and search of QARANTA, compiled to machine code; draws nothing"
	Notes:   {
		Same engine as qaranta.red (itself a port of qaranta.fs of Lugforth), written
		in Red/System: integer arrays instead of blocks. Every name starts with q-
		so that it cannot clash with the names of the Red runtime.
		QARANTA, its rules and its pieces: (c) 2026 Steve Gardner (explaya),
		https://qarantagame.itch.io/qaranta. This port is under the same licence
		as the rules, CC BY-NC 4.0: https://creativecommons.org/licenses/by-nc/4.0/
		Share and adapt it with attribution, never for a commercial purpose.
	}
]

;-- Squares 0 to 63 (row * 8 + col, row 0 at the top), pieces 0 to 7 (0-3 white,
;-- 4-7 black: Diamond, Triangle, Square, Circle), a move is one integer:
;-- piece * 16384 + from * 128 + to, where from and to are cells of the 10x10
;-- grid (a border around the 8x8). The arrays are 0-based for the callers;
;-- the pointers behind them count from 1.

#define Q-STAMINA	7
#define Q-WIN		10000
#define Q-MAXMOVES	2000
#define Q-OFF		-1
#define Q-VOID		-2

q-grid:    declare int-ptr!		;-- 100: 0 free, 1..8 piece+1, -1 off the board, -2 a void
q-pos:     declare int-ptr!		;-- 8: the grid cell of each piece
q-used:    declare int-ptr!		;-- 8: the moves each piece has made
q-mlist:   declare int-ptr!		;-- the moves generated
q-history: declare int-ptr!		;-- 64
q-seen:    declare int-ptr!		;-- 100
q-queue:   declare int-ptr!		;-- 65
q-cuts:    declare int-ptr!		;-- 800: history of the moves that cut
q-scores:  declare int-ptr!		;-- the scores of the root moves
q-dirs:    declare int-ptr!		;-- 8 pieces * 8 steps
q-ndirs:   declare int-ptr!		;-- 8

q-side:     0
q-mtop:     0
q-nmoves:   0
q-stamp:    0
q-ply:      0
q-nodes:    0
q-nlegal:   0
q-level:    3
q-depth:    2
q-noise:    0
q-seed:     20261210

q-array: func [n [integer!] return: [int-ptr!] /local p [int-ptr!] i [integer!]][
	p: as int-ptr! allocate (n + 1) * size? integer!
	i: 1
	while [i <= n][p/i: 0  i: i + 1]
	p
]

;-- ---- The board ----
q-cell-at: func [g [integer!] return: [integer!] /local k [integer!]][k: g + 1  q-grid/k]
q-cell-set: func [g [integer!] c [integer!] /local k [integer!]][k: g + 1  q-grid/k: c]
q-rc>g: func [row [integer!] col [integer!] return: [integer!]][((row + 1) * 10) + col + 1]
q-sq>g: func [sq [integer!] return: [integer!]][q-rc>g (sq / 8) (sq % 8)]
q-g>sq: func [g [integer!] return: [integer!]][(((g / 10) - 1) * 8) + ((g % 10) - 1)]

q-piece-kind: func [p [integer!] return: [integer!]][p and 3]
q-piece-side: func [p [integer!] return: [integer!]][p / 4]
q-piece-sq: func [p [integer!] return: [integer!] /local k [integer!]][k: p + 1  q-g>sq q-pos/k]
q-stamina-left: func [p [integer!] return: [integer!] /local k [integer!]][k: p + 1  Q-STAMINA - q-used/k]
q-piece-at: func [sq [integer!] return: [integer!] /local c [integer!]][
	c: q-cell-at q-sq>g sq
	either c > 0 [c - 1][-1]
]
q-void?: func [sq [integer!] return: [logic!]][(q-cell-at q-sq>g sq) = Q-VOID]

q-clear-board: func [/local i [integer!] r [integer!] c [integer!] k [integer!]][
	i: 0
	while [i < 100][q-cell-set i Q-OFF  i: i + 1]
	r: 0
	while [r < 8][
		c: 0
		while [c < 8][q-cell-set q-rc>g r c 0  c: c + 1]
		r: r + 1
	]
	i: 1
	while [i <= 8][q-used/i: Q-STAMINA  q-pos/i: 0  i: i + 1]	;-- absent: tired
]
q-place: func [p [integer!] sq [integer!] n [integer!] /local g [integer!] k [integer!]][
	g: q-sq>g sq
	k: p + 1
	q-pos/k: g
	q-cell-set g p + 1
	q-used/k: n
]
q-make-void: func [sq [integer!]][q-cell-set q-sq>g sq Q-VOID]

;-- ---- Directions: steps on the grid, a row of 8 per piece ----
q-dir!: func [p [integer!] n [integer!] d [integer!] /local k [integer!]][
	k: (p * 8) + n + 1
	q-dirs/k: d
]
q-init-dirs: func [/local p [integer!] kind [integer!] n [integer!] k [integer!]][
	p: 0
	while [p < 8][
		kind: p and 3
		n: 0
		if kind = 0 [q-dir! p 0 -10  q-dir! p 1 10  q-dir! p 2 1  q-dir! p 3 -1  n: 4]
		if kind = 1 [
			either p < 4 [q-dir! p 0 -10][q-dir! p 0 10]
			q-dir! p 1 1  q-dir! p 2 -1  n: 3
		]
		if kind = 2 [q-dir! p 0 -9  q-dir! p 1 -11  q-dir! p 2 9  q-dir! p 3 11  n: 4]
		if kind = 3 [
			q-dir! p 0 -10  q-dir! p 1 10  q-dir! p 2 1  q-dir! p 3 -1
			q-dir! p 4 -9  q-dir! p 5 -11  q-dir! p 6 9  q-dir! p 7 11  n: 8
		]
		k: p + 1
		q-ndirs/k: n
		p: p + 1
	]
]
q-dir-of: func [p [integer!] n [integer!] return: [integer!] /local k [integer!]][
	k: (p * 8) + n + 1
	q-dirs/k
]

;-- ---- Moves ----
q-m-piece:  func [m [integer!] return: [integer!]][m / 16384]
q-m-from-g: func [m [integer!] return: [integer!]][(m / 128) and 127]
q-m-to-g:   func [m [integer!] return: [integer!]][m and 127]
q-m-from:   func [m [integer!] return: [integer!]][q-g>sq q-m-from-g m]
q-m-to:     func [m [integer!] return: [integer!]][q-g>sq q-m-to-g m]
q-make-m:   func [p [integer!] src [integer!] dest [integer!] return: [integer!]][(p * 16384) + (src * 128) + dest]

q-push-move: func [m [integer!] /local k [integer!]][
	if q-mtop < Q-MAXMOVES [q-mtop: q-mtop + 1  k: q-mtop  q-mlist/k: m]
]
q-gen-piece: func [p [integer!] /local from [integer!] g [integer!] d [integer!] i [integer!] n [integer!] k [integer!]][
	k: p + 1
	if q-used/k >= Q-STAMINA [exit]
	from: q-pos/k
	n: q-ndirs/k
	i: 0
	while [i < n][
		d: q-dir-of p i
		g: from + d
		while [(q-cell-at g) = 0][q-push-move q-make-m p from g  g: g + d]
		i: i + 1
	]
]
q-gen: func [return: [integer!] /local base [integer!] i [integer!]][	;-- pushes the moves of the side to move, gives their number
	base: q-mtop
	i: 0
	while [i < 4][q-gen-piece (q-side * 4) + i  i: i + 1]
	q-mtop - base
]
q-legal: func [return: [integer!]][q-mtop: 0  q-gen]
q-legal-move: func [i [integer!] return: [integer!] /local k [integer!]][k: i + 1  q-mlist/k]

q-piece-moves?: func [p [integer!] return: [logic!] /local from [integer!] i [integer!] n [integer!] k [integer!]][
	k: p + 1
	if q-used/k >= Q-STAMINA [return false]
	from: q-pos/k
	n: q-ndirs/k
	i: 0
	while [i < n][
		if (q-cell-at from + (q-dir-of p i)) = 0 [return true]
		i: i + 1
	]
	false
]
q-can-move?: func [s [integer!] return: [logic!] /local i [integer!]][
	i: 0
	while [i < 4][
		if q-piece-moves? (s * 4) + i [return true]
		i: i + 1
	]
	false
]
q-outcome: func [return: [integer!]][either q-can-move? q-side [0][1]]

q-make-move: func [m [integer!] /local p [integer!] k [integer!]][
	q-nmoves: q-nmoves + 1
	k: q-nmoves
	q-history/k: m
	p: q-m-piece m
	q-cell-set q-m-from-g m Q-VOID
	q-cell-set q-m-to-g m p + 1
	k: p + 1
	q-pos/k: q-m-to-g m
	q-used/k: q-used/k + 1
	q-side: 1 - q-side
]
q-unmake-move: func [/local m [integer!] p [integer!] k [integer!]][
	if q-nmoves = 0 [exit]
	k: q-nmoves
	m: q-history/k
	q-nmoves: q-nmoves - 1
	p: q-m-piece m
	q-cell-set q-m-to-g m 0
	q-cell-set q-m-from-g m p + 1
	k: p + 1
	q-pos/k: q-m-from-g m
	q-used/k: q-used/k - 1
	q-side: 1 - q-side
]

q-new-game: func [/local p [integer!] i [integer!] k [integer!]][
	q-clear-board  q-side: 0  q-nmoves: 0  q-mtop: 0
	;-- piece row col
	q-place 0 (7 * 8) + 0 0   q-place 1 (6 * 8) + 2 0
	q-place 2 (5 * 8) + 4 0   q-place 3 (4 * 8) + 6 0
	q-place 4 (0 * 8) + 7 0   q-place 5 (1 * 8) + 5 0
	q-place 6 (2 * 8) + 3 0   q-place 7 (3 * 8) + 1 0
]

q-init: func [][
	q-grid: q-array 100   q-pos: q-array 8   q-used: q-array 8
	q-mlist: q-array Q-MAXMOVES   q-history: q-array 64
	q-seen: q-array 100   q-queue: q-array 65   q-cuts: q-array 800
	q-scores: q-array Q-MAXMOVES   q-dirs: q-array 64   q-ndirs: q-array 8
	q-init-dirs
	q-new-game
]

;-- ---- The search ----
q-reach: func [p [integer!] limit [integer!] return: [integer!]
	/local g [integer!] h [integer!] d [integer!] i [integer!] n [integer!] k [integer!] qhead [integer!] qtail [integer!]
][	;-- free squares p can reach, up to limit
	q-stamp: q-stamp + 1
	k: p + 1
	g: q-pos/k
	k: g + 1
	q-seen/k: q-stamp
	q-queue/1: g
	qhead: 0  qtail: 1
	k: p + 1
	n: q-ndirs/k
	while [(qhead < qtail) and (qtail < (limit + 1))][
		k: qhead + 1
		g: q-queue/k
		qhead: qhead + 1
		i: 0
		while [i < n][
			d: q-dir-of p i
			h: g + d
			while [(q-cell-at h) = 0][
				k: h + 1
				if q-seen/k <> q-stamp [
					q-seen/k: q-stamp
					if qtail < 64 [qtail: qtail + 1  k: qtail  q-queue/k: h]
				]
				h: h + d
			]
			i: i + 1
		]
	]
	either (qtail - 1) < limit [qtail - 1][limit]
]
q-moves-left: func [s [integer!] return: [integer!] /local n [integer!] i [integer!] p [integer!] k [integer!]][
	n: 0
	i: 0
	while [i < 4][
		p: (s * 4) + i
		k: q-stamina-left p
		if k > 0 [n: n + (q-reach p k)]
		i: i + 1
	]
	n
]
q-mobility: func [s [integer!] return: [integer!] /local old [integer!] base [integer!] n [integer!]][
	old: q-side  q-side: s
	base: q-mtop
	n: q-gen
	q-mtop: base
	q-side: old
	n
]
q-evaluate: func [return: [integer!]][
	(((q-moves-left q-side) - (q-moves-left 1 - q-side)) * 16)
	+ (q-mobility q-side) - (q-mobility 1 - q-side)
]

q-cut-cell: func [m [integer!] return: [integer!]][((q-m-piece m) * 100) + (q-m-to-g m) + 1]
q-clear-cuts: func [/local i [integer!]][i: 1  while [i <= 800][q-cuts/i: 0  i: i + 1]]
q-best-first: func [k [integer!] n [integer!] /local b [integer!] bv [integer!] v [integer!] i [integer!] c [integer!] t [integer!]][
	b: k
	c: k + 1
	c: q-cut-cell q-mlist/c
	bv: q-cuts/c
	i: k + 1
	while [i < n][
		c: i + 1
		c: q-cut-cell q-mlist/c
		v: q-cuts/c
		if v > bv [bv: v  b: i]
		i: i + 1
	]
	if b <> k [
		i: b + 1  c: k + 1
		t: q-mlist/i
		q-mlist/i: q-mlist/c
		q-mlist/c: t
	]
]
q-alpha-beta: func [alpha [integer!] beta [integer!] depth [integer!] return: [integer!]
	/local base [integer!] top [integer!] s [integer!] i [integer!] m [integer!] k [integer!] done [logic!]
][
	q-nodes: q-nodes + 1
	if depth = 0 [
		either q-can-move? q-side [return q-evaluate][return 0 - (Q-WIN - q-ply)]
	]
	base: q-mtop
	if (q-gen) = 0 [q-mtop: base  return 0 - (Q-WIN - q-ply)]
	top: q-mtop
	i: base
	done: false
	s: 0
	while [(i < top) and (not done)][
		if depth > 1 [q-best-first i top]
		k: i + 1
		m: q-mlist/k
		q-make-move m
		q-ply: q-ply + 1
		either i = base [
			s: 0 - (q-alpha-beta (0 - beta) (0 - alpha) (depth - 1))
		][	;-- the others with a null window: are they better at all?
			s: 0 - (q-alpha-beta (0 - (alpha + 1)) (0 - alpha) (depth - 1))
			if (s > alpha) and (s < beta) [
				s: 0 - (q-alpha-beta (0 - beta) (0 - (s - 1)) (depth - 1))
			]
		]
		q-ply: q-ply - 1
		q-unmake-move
		if s > alpha [alpha: s]
		if alpha >= beta [
			k: q-cut-cell m
			q-cuts/k: q-cuts/k + (depth * depth)
			done: true
		]
		i: i + 1
	]
	q-mtop: base
	alpha
]

q-random: func [n [integer!] return: [integer!]][	;-- 0..n-1
	q-seed: (q-seed * 1103515245) + 12345
	either n < 2 [0][((q-seed >>> 16) and 32767) % n]
]
q-swap-legal: func [i [integer!] j [integer!] /local a [integer!] b [integer!] t [integer!]][
	a: i + 1  b: j + 1
	t: q-mlist/a  q-mlist/a: q-mlist/b  q-mlist/b: t
]
q-shuffle-on: 1
q-shuffle: func [/local i [integer!]][		;-- the computer does not play the same game twice
	i: 1
	while [i < q-nlegal][q-swap-legal i q-random i + 1  i: i + 1]
]
q-score-of: func [i [integer!] return: [integer!] /local k [integer!]][k: i + 1  q-scores/k]
q-swap-both: func [i [integer!] j [integer!] /local a [integer!] b [integer!] t [integer!]][
	q-swap-legal i j
	a: i + 1  b: j + 1
	t: q-scores/a  q-scores/a: q-scores/b  q-scores/b: t
]
q-sort-root: func [/local i [integer!] j [integer!]][	;-- the best scores first, for the next depth
	i: 1
	while [i < q-nlegal][
		j: i
		while [(j > 0) and ((q-score-of j - 1) < (q-score-of j))][
			q-swap-both j - 1 j
			j: j - 1
		]
		i: i + 1
	]
]
q-root: func [depth [integer!] full [logic!] /local alpha [integer!] s [integer!] i [integer!] hi [integer!]][
	alpha: 0 - (Q-WIN + 1)
	i: 0
	while [i < q-nlegal][
		q-make-move q-legal-move i
		q-ply: 1
		either (i = 0) or full [
			hi: either full [Q-WIN + 1][0 - alpha]
			s: 0 - (q-alpha-beta (0 - (Q-WIN + 1)) hi (depth - 1))
		][
			s: 0 - (q-alpha-beta (0 - (alpha + 1)) (0 - alpha) (depth - 1))
			if s > alpha [
				s: 0 - (q-alpha-beta (0 - (Q-WIN + 1)) (0 - (s - 1)) (depth - 1))
			]
		]
		q-ply: 0
		q-unmake-move
		hi: i + 1
		q-scores/hi: s
		if s > alpha [alpha: s]
		i: i + 1
	]
]

;-- The strength of the computer (same table as the Forth version):
;-- level 1 to 5 sets the depth and the noise; level 0 keeps them as they are.
q-strength: func [][
	switch q-level [
		1 [q-depth: 1  q-noise: 40]
		2 [q-depth: 1  q-noise: 0]
		3 [q-depth: 2  q-noise: 0]
		4 [q-depth: 3  q-noise: 0]
		5 [q-depth: 4  q-noise: 0]
		default [0]
	]
]
q-abs: func [n [integer!] return: [integer!]][either n < 0 [0 - n][n]]
q-choose-move: func [return: [integer!] /local best-i [integer!] best [integer!] v [integer!] i [integer!]][
	if (q-noise = 0) or ((q-abs q-score-of 0) > (Q-WIN - 100)) [return q-legal-move 0]
	best-i: 0
	best: 0 - (2 * Q-WIN)
	i: 0
	while [i < q-nlegal][
		v: (q-score-of i) + (q-random q-noise + 1)
		if best < v [best: v  best-i: i]
		i: i + 1
	]
	q-legal-move best-i
]
q-think: func [return: [integer!] /local d [integer!] dmax [integer!] done [logic!] full [logic!]][
	q-strength
	q-nodes: 0  q-clear-cuts
	q-nlegal: q-legal
	if q-nlegal = 0 [return 0]
	if q-nlegal = 1 [return q-legal-move 0]
	if q-shuffle-on = 1 [q-shuffle]
	dmax: either q-depth > 1 [q-depth][1]
	d: 1
	done: false
	while [(d <= dmax) and (not done)][
		full: (q-noise <> 0) and (d = dmax)
		q-root d full
		q-sort-root
		if (q-abs q-score-of 0) > (Q-WIN - 100) [done: true]
		d: d + 1
	]
	q-choose-move
]
