Red [
	Title:   "QARANTA tests"
	Purpose: "Tests of the engine qaranta-sys.red and of the game qaranta-play.red"
	Notes:   {
		Port to Red of examples/games/qaranta/qaranta_tests.fs (Lugforth).
		(c) 2026 Steve Gardner (explaya) for the rules; CC BY-NC 4.0, see qaranta-sys.red.
	}
]

;-- Tests of the QARANTA engine and of the game played by pointing:
;--   red -r -t Linux -o qaranta-sys-tests qaranta-sys-tests.red && ./qaranta-sys-tests
;-- (or: red qaranta-sys-tests.red with the console); the output ends with PASS.

#include %qaranta-sys.red
#include %qaranta-play.red

#include %qaranta-tests-body.red
