#!/bin/bash
# Compares the speed of the ports: same positions, same levels, no shuffle,
# so every port must find the same moves with the same node counts.
# usage: ./bench.sh        (builds what needs building; Red needs ~/src/red)
cd "$(dirname "$0")"; export LC_ALL=C
echo "== Forth (lugforth, gforth)"; forth/bench.sh
echo "== Lua";  lua lua/bench.lua; luajit lua/bench.lua
echo "== Racket"; racket racket/bench.rkt
echo "== Tcl";        tclsh tcl/bench.tcl
echo "== Uxn (uxncli)"
(cd uxn && uxnasm bench.tal bench.rom >/dev/null 2>&1)
for l in 2 3 4 5; do
  s=$(date +%s.%N); out=$(echo $l | uxncli uxn/bench.rom); e=$(date +%s.%N)
  printf '%s   %.3f s\n' "$out" "$(echo "$e - $s" | bc -l)"
done
for b in qaranta-bench qaranta-sys-bench; do
  [ -x red/$b ] || ~/src/red/bin/redc red/$b.red >/dev/null 2>&1
  echo "== red/$b"; red/$b
done
