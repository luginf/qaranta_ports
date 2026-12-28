Red [
	Title:   "QARANTA, writing and reading moves"
	Purpose: "Squares and moves as text (e3, e3-g5); shared by qaranta.red and qaranta-sys.red"
	Notes:   {
		(c) 2026 Steve Gardner (explaya) for the rules; CC BY-NC 4.0, see qaranta.red.
	}
]

;-- Needs idiv, m-from, m-to, legal and legal-move from the engine.

;-- ---- Writing and reading moves ----
sq>s: func [sq [integer!]][
	rejoin [to char! 97 + (sq % 8)  8 - (idiv sq 8)]
]
move>s: func [m [integer!]][rejoin [sq>s m-from m "-" sq>s m-to m]]
s>sq: func [s [string!] /local col row][		;-- "e3": a file a-h, a rank 1-8; the square or none
	if 2 > length? s [return none]
	col: (((to integer! first s) or 32)) - 97
	row: (to integer! second s) - 49
	if any [col < 0 col > 7 row < 0 row > 7][return none]
	((7 - row) * 8) + col
]
>move: func [s [string!] /local f t m i][		;-- "e3-g5": a legal move from e3 to g5, or none
	if 5 > length? s [return none]
	f: s>sq copy/part s 2
	t: s>sq copy/part skip s 3 2
	if any [none? f none? t][return none]
	repeat i legal [
		m: legal-move i - 1
		if all [f = m-from m  t = m-to m][return m]
	]
	none
]

