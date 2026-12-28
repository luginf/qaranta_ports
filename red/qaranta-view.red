Red [
	Title:   "QARANTA in a window"
	Purpose: "Plays QARANTA against the computer in a Red/View window"
	Needs:   'View
	Notes:   {
		(c) 2026 Steve Gardner (explaya) for the rules; CC BY-NC 4.0, see qaranta.red.
		Run:     red qaranta-view.red
		Compile: red -c qaranta-view.red
		Click one of your pieces: dots show where it can go; click a dot to move.
		Click the piece again to put it down.
	}
]

;-- compiled: the engine in Red/System (about 50 times faster); interpreted: in Red
#either all [in system 'state  system/state/interpreted?][
	#include %qaranta.red
][
	#include %qaranta-sys.red
]
#include %qaranta-play.red

cell: 60								;-- the side of a square, in pixels (changes with the window)
half: 30
set-cell: func [n [integer!]][cell: max 20 n  half: to integer! (cell / 2)]
sc: func [n [integer!]][to integer! (cell * n / 60)]	;-- a length of the 60 pixels drawing, scaled
dark:  60.90.120
light: 200.210.225
void-colour: 30.30.40
white-piece: 245.245.235
black-piece: 40.40.50
amber: 255.191.0

;-- the shape of piece p, centred on c
shape: func [p [integer!] c [pair!] /local fill pen k r q][
	fill: either p < 4 [white-piece][black-piece]
	pen:  either p < 4 [black-piece][white-piece]
	k: piece-kind p
	r: sc 22  q: sc 18
	compose [
		pen (pen) line-width (sc 3) fill-pen (fill)
		(switch k [
			0 [compose [polygon (c + as-pair 0 negate r) (c + as-pair r 0) (c + as-pair 0 r) (c + as-pair negate r 0)]]
			1 [either p < 4
				[compose [triangle (c + as-pair 0 negate r) (c + as-pair r q) (c + as-pair negate r q)]]
				[compose [triangle (c + as-pair 0 r) (c + as-pair r negate q) (c + as-pair negate r negate q)]]]
			2 [compose [box (c - as-pair q q) (c + as-pair q q)]]
			3 [compose [circle (c) (r)]]
		])
	]
]

draw-cmds: func [/local cmds sq xy c p i][
	cmds: make block! 600
	repeat i 64 [
		sq: i - 1
		xy: >screen sq cell
		append cmds compose [
			pen off
			fill-pen (either void? sq [void-colour][either 0 = (((idiv sq 8) + (sq % 8)) % 2) [light][dark]])
			box (xy) (xy + as-pair cell cell)
		]
		if last-square? sq [
			append cmds compose [pen (amber) line-width (sc 3) fill-pen off box (xy + 2x2) (xy + as-pair cell - 2 cell - 2)]
		]
		p: piece-at sq
		c: xy + as-pair half half
		if p >= 0 [append cmds shape p c]
		if all [p >= 0  p = selected][
			append cmds compose [pen 255.255.0 line-width (sc 4) fill-pen off box (xy + 3x3) (xy + as-pair cell - 3 cell - 3)]
		]
		if target? sq [append cmds compose [pen off fill-pen 40.180.60 circle (c) (sc 8)]]
	]
	cmds
]

status-text: func [][
	either 0 <> outcome [
		rejoin [pick ["White" "Black"] side + 1 " has no move left: " pick ["Black" "White"] side + 1 " wins"]
	][
		rejoin [pick ["White" "Black"] side + 1 " to move"
			either last-move <> 0 [rejoin ["  (" move>s last-move ")"]][""]]
	]
]

board: status: none
update: func [][
	if board [board/draw: draw-cmds]
	if status [status/text: status-text]
]
on-changed: [update]
new-game

;-- The board takes what room the window gives it. Done from the timer, not from
;-- the on-resizing actor: changing faces inside that event is not reliable (when
;-- the window is maximized the board kept its size).
last-size: 0x0
relayout: func [win /local w h y f][
	w: win/size/x - 20  h: win/size/y - 95
	set-cell to integer! ((min w h) / 8)
	board/size: as-pair (cell * 8) (cell * 8)
	y: (cell * 8) + 20
	foreach f next win/pane [
		f/offset: as-pair f/offset/x either f/type = 'text [y + 35][y]
	]
	update
]
check-size: func [/local win][
	win: status/parent
	if all [win  win/size <> last-size][last-size: win/size  relayout win]
]

view/flags compose [
	title "QARANTA"
	board: base (as-pair cell * 8 cell * 8) draw (reduce [draw-cmds])
		on-down [click screen> event/offset cell]
	return
	button "New"       [restart]
	button "Undo"      [take-back]
	button "Sides"     [change-sides]
	mode: drop-list 110 data ["vs computer" "2 players"] select 1 [
		if (face/selected = 2) <> (computer < 0) [two-players]
	]
	drop-list data ["level 1" "level 2" "level 3" "level 4" "level 5"] select 3 [
		level: face/selected
	]
	return
	status: text 400 (status-text) rate 4 on-time [
		check-size
		if computer-turn? [computer-plays]
	]
] 'resize
