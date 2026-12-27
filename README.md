# QARANTA in Red

A port to [Red](https://www.red-lang.org/) of the Lugforth version
(`examples/games/qaranta`). QARANTA is a game for two players invented by
Steve Gardner (explaya): <https://qarantagame.itch.io/qaranta>. This is a
non-commercial port, against the computer.

> Qaranta Game Rules & Pen-and-Paper Sheet (c) 2026 Steve Gardner
> (explaya) - Licensed under CC BY-NC 4.0.

The folder is under the licence of the rules, CC BY-NC 4.0
(<https://creativecommons.org/licenses/by-nc/4.0/>): share and adapt it with
attribution, never for a commercial purpose.

| file | what |
|---|---|
| `qaranta.red` | the engine: rules, moves, alpha-beta search, the five levels; draws nothing |
| `qaranta.reds` | the same engine in Red/System (machine code, integer arrays): about 50 times faster |
| `qaranta-sys.red` | the glue: the words of `qaranta.red`, done by `qaranta.reds` through routines (compiled programs only) |
| `qaranta-moves.red` | squares and moves as text, shared by the two engines |
| `qaranta-play.red` | the game played by pointing: piece taken, last move, taking back, sides, squares on the screen |
| `qaranta-console.red` | a terminal front end: moves typed as `e3-g5` |
| `qaranta-view.red` | a Red/View window, resizable (the board is redrawn with vector commands at any size): click a piece, then a dot |
| `qaranta-tests.red`, `qaranta-sys-tests.red` | the same tests (`qaranta-tests-body.red`, a port of `qaranta_tests.fs`) on each engine, ending with `PASS` |

The rules, the engine and the levels are described in the README of the
Lugforth version; the port follows `qaranta.fs` word for word (squares 0 to
63, pieces 0 to 7, a move as one integer, same evaluation, same table of
levels).

## Running

```sh
red qaranta-console.red                      # with the Red console (interpreted)
red qaranta-view.red                         # the window (needs red-view and GTK 3)

red -r -t Linux -o qaranta-tests qaranta-tests.red && ./qaranta-tests
red -r -t Linux -o qaranta-sys-tests qaranta-sys-tests.red && ./qaranta-sys-tests
```

With the Red console or `red-view` (interpreted) the engine is `qaranta.red`;
a compiled front end takes `qaranta-sys.red` (a routine cannot run in the
interpreter).

Console commands: `e3-g5` a move, `n` new game, `u` take back, `f` change
sides, `t` two players, `1`-`5` level, `?` help, `q` quit. Letters: `D T S C`
Diamond, Triangle, Square, Circle (white), `d t s c` (black), `#` a void.

## Differences from the Forth version

* Red's `/` on integers gives a float here: `idiv` does the integer division.
* The two hooks of the game, `moved` and `changed` in Forth, are the blocks
  `on-moved` and `on-changed`, run with `do` (a front end sets them). They
  are blocks, not functions, because the compiler binds calls to a function
  where it is defined.
* Random numbers for the noise and the shuffle come from Red's `random`,
  seeded from `qaranta-seed`: games differ from the Forth ones.
* `>move` gives the move or `none`; `think` gives `0` when there is none.
* Speed, first reply at the start, compiled (`-r`), engine in Red / engine in
  Red/System: level 3 0.11 s / 0.002 s, level 4 2.3 s / 0.035 s, level 5
  9 s / 0.155 s (the Forth version: 0.02, 0.4, 1.5 s). The interpreted console
  is much slower at levels 4 and 5.
* The Red/System engine has its own random numbers (a linear congruence on 32
  bits), so its games differ from the other two. Its tests, the same 97, pass.

## State

Tested: the two engines, the game and the console front end (97 tests PASS on each engine,
compiled with Red 0.6.6; the console played through the Red console).

`qaranta-view.red` works, interpreted (`red-view qaranta-view.red`, the clicks
checked by hand) and compiled (it opens and draws; resized by script to 900x800,
the board, the pieces and the buttons follow). Mouse events simulated with
`xdotool` did nothing, so the clicks of the compiled one were not tried.

Red/View is 32 bits: it needs `libgtk-3-0t64:i386` (Debian/Ubuntu). The first
compilation of a View program takes about 2 minutes.
