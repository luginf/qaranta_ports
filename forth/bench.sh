#!/bin/bash
# Benchmark of the Forth engine (examples/games/qaranta/qaranta.fs of lugforth)
# with lugforth and with gforth. The only change to the source: the line that
# calls shuffle is removed, so the node counts are those of the other ports.
# usage: ./bench.sh [path to qaranta.fs]
export LC_ALL=C
src=${1:-$HOME/src/lugforth/examples/games/qaranta/qaranta.fs}
d=$(mktemp -d); trap 'rm -rf "$d"' EXIT
sed '/^   shuffle$/d' "$src" > "$d/qaranta.fs"
for vm in ${LUGFORTH:-lugforth} gforth gforth-fast; do
  command -v $vm >/dev/null || continue
  echo "== $vm"
  for l in 2 3 4 5; do
    cat > "$d/b.fs" <<FS
include $d/qaranta.fs
: run $l to level new-game think >r ." level $l: move " r> move>s type ."  nodes " nodes @ . cr bye ;
run
FS
    s=$(date +%s.%N); out=$($vm "$d/b.fs" 2>&1 | tail -1); e=$(date +%s.%N)
    printf '%s   %.3f s\n' "$out" "$(echo "$e - $s" | bc -l)"
  done
done
