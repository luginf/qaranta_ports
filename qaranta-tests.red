Red [
	Title:   "QARANTA tests"
	Purpose: "Tests of the engine qaranta.red and of the game qaranta-play.red"
	Notes:   {
		Port to Red of examples/games/qaranta/qaranta_tests.fs (Lugforth).
		(c) 2026 Steve Gardner (explaya) for the rules; CC BY-NC 4.0, see qaranta.red.
	}
]

;-- Tests of the QARANTA engine and of the game played by pointing:
;--   red -r -t Linux -o qaranta-tests qaranta-tests.red && ./qaranta-tests
;-- (or: red qaranta-tests.red with the console); the output ends with PASS.

#include %qaranta.red
#include %qaranta-play.red

#include %qaranta-tests-body.red
