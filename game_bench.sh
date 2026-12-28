#!/bin/bash
# Game benchmark: every engine plays itself, level 4, 10 half moves from the
# start, no shuffle, no noise. All must play the same moves with the same nodes.
# Counts the start of the program for the engines timed from outside (Forth, Uxn).
cd "$(dirname "$0")"; export LC_ALL=C
echo "== Tcl";   tclsh tcl/bench_game.tcl
echo "== Lua";   lua lua/bench_game.lua; luajit lua/bench_game.lua
echo "== Racket"; racket racket/bench-game.rkt
echo "== Uxn (uxncli)"
(cd uxn && uxnasm bench.tal bench.rom >/dev/null 2>&1)
s=$(date +%s.%N); out=$(echo g | uxncli uxn/bench.rom); e=$(date +%s.%N)
tot=0; for x in $out; do tot=$((tot + ${x#*:})); done
printf 'game level 4, 10 plies: %.3f s  %d nodes  %s\n' "$(echo "$e - $s" | bc -l)" $tot "$(for x in $out; do printf '%s ' ${x%%:*}; done)"
echo "== Forth (lugforth, gforth, gforth-fast, lugforth-jit)"; forth/game_bench.sh
for b in qaranta-game-bench qaranta-sys-game-bench; do
  [ -x red/$b ] || ~/src/red/bin/redc red/$b.red >/dev/null 2>&1
  echo "== red/$b"; red/$b
done
