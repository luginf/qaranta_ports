Red [
	Title:   "QARANTA in a terminal"
	Purpose: "Plays QARANTA against the computer, with moves typed as e3-g5"
	Notes:   {
		(c) 2026 Steve Gardner (explaya) for the rules; CC BY-NC 4.0, see qaranta.red.
		Compile: red -r -t Linux -o qaranta-console qaranta-console.red
	}
]

;-- compiled: the engine in Red/System (about 50 times faster); interpreted: in Red
#either all [in system 'state  system/state/interpreted?][
	#include %qaranta.red
][
	#include %qaranta-sys.red
]
#include %qaranta-play.red

letters: "DTSCdtsc"		;-- white upper case, black lower case
show-board: func [/local r c sq p ch rows cols][
	print ""
	repeat r 8 [
		row: either flipped [r - 1][8 - r]		;-- rank shown, 0-based from the bottom
		line: rejoin [row + 1 "  "]
		repeat c 8 [
			sq: either flipped [(7 - (r - 1)) * 8 + (8 - c)][(r - 1) * 8 + (c - 1)]
			p: piece-at sq
			ch: case [
				p >= 0      [pick letters p + 1]
				void? sq    [#"#"]
				true        [#"."]
			]
			append line ch  append line #" "
		]
		print line
	]
	print either flipped ["   h g f e d c b a"]["   a b c d e f g h"]
	print ""
	line: copy "moves left:"
	repeat p 8 [append line rejoin [" " pick letters p ":" stamina-left p - 1]]
	print line
]
row: 0  line: ""

describe: func [][
	either 0 <> outcome [
		print rejoin [pick ["White" "Black"] side + 1 " has no move left: " pick ["Black" "White"] side + 1 " wins."]
	][
		print rejoin [pick ["White" "Black"] side + 1 " to move"
			either last-move <> 0 [rejoin [" (last move " move>s last-move ")"]][""]]
	]
]

help: func [][
	print {Commands: e3-g5 a move, n new game, u take back, f change sides,
 t two players on/off, 1-5 level, ? this help, q quit.
 D T S C: Diamond, Triangle, Square, Circle (white); d t s c (black); # a void.}
]

print "QARANTA, a game by Steve Gardner (explaya), CC BY-NC 4.0"
help
new-game
computer: 1
forever [
	show-board
	describe
	if computer-turn? [
		print "thinking..."
		computer-plays
		continue
	]
	prin "> "
	cmd: trim input
	case [
		any [cmd = "q" cmd = "quit"][break]
		cmd = "n" [restart]
		cmd = "u" [take-back]
		cmd = "f" [change-sides]
		cmd = "t" [two-players  print either computer < 0 ["two players"]["against the computer"]]
		find ["1" "2" "3" "4" "5"] cmd [level: to integer! cmd  print ["level" level]]
		cmd = "?" [help]
		true [
			either m: >move cmd [play-move m][print "not a legal move"]
		]
	]
]
