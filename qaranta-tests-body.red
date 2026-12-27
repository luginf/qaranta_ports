Red [
	Title:   "QARANTA tests, the cases"
	Notes:   {Included by qaranta-tests.red (engine in Red) and qaranta-sys-tests.red (engine in Red/System).}
]

tn: 0
tfail: 0
t=: func [actual expected][
	tn: tn + 1
	if actual <> expected [
		print ["FAIL test" tn "got" mold actual "expected" mold expected]
		tfail: tfail + 1
	]
]

;-- ---- Squares and names ----
sq: func [s /local r][r: s>sq s  either none? r [-1][r]]
t= sq "a1" 56   t= sq "h8" 7   t= sq "e3" 44   t= sq "i1" -1   t= sq "a9" -1
t= sq "E3" 44
t= sq>s 44 "e3"

;-- ---- The start ----
new-game  t= side 0  t= nmoves 0  t= outcome 0
t= piece-at sq "a1" 0   t= piece-at sq "c2" 1   t= piece-at sq "e3" 2
t= piece-at sq "g4" 3   t= piece-at sq "h8" 4   t= piece-at sq "f7" 5
t= piece-at sq "d6" 6   t= piece-at sq "b5" 7   t= piece-at sq "d4" -1
t= piece-kind 3 3   t= piece-side 5 1   t= stamina-left 0 7
t= legal 61        ;-- Diamond 14, Triangle 13, Square 11, Circle 23
count-of: func [p /local n i][
	n: 0
	repeat i legal [if p = m-piece legal-move i - 1 [n: n + 1]]
	n
]
t= count-of 0 14   t= count-of 1 13   t= count-of 2 11   t= count-of 3 23

;-- ---- Moves, voids, stamina ----
move!: func [s /local m][either m: >move s [make-move m  true][false]]
t= move! "e3-g5" true   t= side 1   t= void? sq "e3" true   t= piece-at sq "g5" 2
t= stamina-left 2 6
t= move! "b5-b4" true   t= void? sq "b5" true
;-- nothing enters a void, nothing crosses one
t= none? >move "a1-b2" true          ;-- not the way of a Diamond
t= none? >move "a1-a8" false         ;-- the Diamond slides up the file
t= none? >move "c2-c1" true          ;-- the white Triangle never goes back
t= none? >move "c2-a2" false         ;-- but sideways
t= none? >move "g5-e3" true          ;-- the void e3 cannot be entered
t= none? >move "g5-d2" true          ;-- nor crossed
t= none? >move "g4-g5" true          ;-- nor a piece
t= move>s >move "a1-a8" "a1-a8"
unmake-move unmake-move   t= nmoves 0   t= side 0
t= piece-at sq "e3" 2   t= void? sq "e3" false   t= stamina-left 2 7   t= legal 61

;-- ---- The black Triangle goes down the board ----
clear-board  set-state 1 0
place 5 sq "d5" 0   place 0 sq "h1" 7
t= none? >move "d5-d4" false   t= none? >move "d5-d6" true   t= none? >move "d5-a5" false

;-- ---- Stamina: a piece moves 7 times ----
clear-board  set-state 0 0
place 3 sq "d4" 7   place 4 sq "h8" 0
t= legal 0   t= outcome 1          ;-- the Circle is tired: white has lost
place 3 sq "d4" 6   t= legal > 0 true   t= outcome 0

;-- ---- The end: walled in ----
clear-board  set-state 0 0
place 0 sq "a1" 0   make-void sq "a2"   make-void sq "b1"   place 4 sq "h8" 0
t= outcome 1   t= think 0
t= piece-at sq "b1" -1   t= void? sq "a2" true

;-- ---- The computer ----
level: 2
;-- the only move
clear-board  set-state 0 0
place 0 sq "a1" 0  make-void sq "b1"  make-void sq "a3"  place 4 sq "h8" 0
t= move>s think "a1-a2"
;-- a win at once: the white Triangle shuts the only way out of black
clear-board  set-state 0 0
place 4 sq "a8" 0  make-void sq "b8"       ;-- black: the Diamond can only go down, to a7
place 0 sq "h1" 0  make-void sq "h2"       ;-- white: the Diamond, along the first row
place 1 sq "c7" 0                          ;-- the Triangle slides left to a7
t= move>s think "c7-a7"
new-game  t= 0 <> think true   t= nmoves 0
;-- a whole game ends, in 56 half moves at most, with no move left
level: 1  new-game
while [0 = outcome][make-move think]
t= nmoves < 57 true   t= legal 0

;-- ---- The game played by pointing ----
redraws: 0   plays: 0
on-moved:   [plays: plays + 1]
on-changed: [redraws: redraws + 1]
computer: -1  restart  plays: 0
click sq "e3"   t= selected 2   t= target? sq "g5" true   t= target? sq "e2" false
click sq "e3"   t= selected -1          ;-- again: put it down
click sq "h8"   t= selected -1          ;-- not the side to move
click sq "e3"   click sq "g5"   t= plays 1   t= side 1   t= move>s last-move "e3-g5"
t= last-square? sq "e3" true   t= last-square? sq "g5" true   t= last-square? sq "a1" false
click sq "f7"   click sq "f6"   t= nmoves 2
take-back  t= nmoves 1   t= move>s last-move "e3-g5"
take-back  t= nmoves 0   t= last-move 0
;-- against the computer: taking back goes to your last turn
computer: 1  restart
click sq "e3"  click sq "g5"  t= computer-turn? true  computer-plays  t= nmoves 2
take-back  t= nmoves 0   t= side 0
play-as 1  t= computer 0   t= flipped true   t= computer-turn? true
two-players  t= computer -1   two-players  t= computer 1   ;-- it takes the side not to move
;-- the screen, seen from white and from black
flipped: false  t= >screen sq "a8" 50 0x0   t= >screen sq "h1" 50 350x350
t= screen> 10x360 50 sq "a1"   t= screen> -1x5 50 -1   t= screen> 400x5 50 -1
flipped: true   t= >screen sq "a8" 50 350x350   t= screen> 10x360 50 sq "h8"
flipped: false

either tfail = 0 [print ["PASS" tn "tests"]][print ["FAILED" tfail]]
