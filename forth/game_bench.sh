#!/bin/bash
# Game benchmark of the Forth engine: it plays itself, level 4, 10 half moves,
# no shuffle. Timed from outside; the start of the system (same program with
# 0 half moves) is taken off. usage: ./game_bench.sh [path to qaranta.fs]
export LC_ALL=C
src=${1:-$HOME/src/lugforth/examples/games/qaranta/qaranta.fs}
d=$(mktemp -d); trap 'rm -rf "$d"' EXIT
sed '/^   shuffle$/d' "$src" > "$d/qaranta.fs"
mk() { cat > "$d/g.fs" <<FS
include $d/qaranta.fs
variable total
: game ( plies -- ) ${LEVEL:-4} to level new-game 0 total !
  0 ?do think dup move>s type ." :" nodes @ dup . total +! make-move loop
  ." total " total @ . cr ;
$1 game bye
FS
}
best() { b=99; for i in 1 2 3; do s=$(date +%s.%N); "$@" >/dev/null 2>&1 </dev/null; e=$(date +%s.%N)
  x=$(echo "$e - $s" | bc -l); b=$(echo "if ($x < $b) $x else $b" | bc -l); done; echo $b; }
for vm in ${LUGFORTH:-lugforth} gforth gforth-fast; do
  command -v $vm >/dev/null || continue
  mk 0; n=$(best $vm "$d/g.fs")
  mk 10; t=$(best $vm "$d/g.fs"); out=$($vm "$d/g.fs" 2>&1 </dev/null | tr '\n' ' ')
  printf '%s: game level %s, %s plies: %.3f s (start %.3f taken off)  %s\n' "$vm" ${LEVEL:-4} ${PLIES:-10} $(echo "$t - $n" | bc -l) $n "$out"
done

# the JIT of lugforth: the same program, no change to it, the hot words are compiled by themselves.
# The time includes the cc runs. "dirs patched": dirs without CASE (qaranta-dirs.patch), which forth2c
# can translate; with the original CASE the words that call dirs stay threaded code.
here=$(cd "$(dirname "$0")" && pwd)
# lugforth-jit (made by ninja posix in the lugforth sources), or LUGFORTH_JIT=
JIT="${LUGFORTH_JIT:-$HOME/src/lugforth/out/posix/lugforth-jit}"
# the source may already have the new dirs (lugforth 2026.12.28 and later): then the original is made by
# reversing the patch, and the one with the new dirs is the source itself
mkdir -p "$d/patch/examples/games/qaranta" && cp "$d/qaranta.fs" "$d/patch/examples/games/qaranta/qaranta.fs"
if grep -q 'no CASE' "$d/qaranta.fs"; then
  cp "$d/qaranta.fs" "$d/qaranta-dirs.fs"; r=-R
else
  cp "$d/qaranta.fs" "$d/qaranta-orig.fs"; r=
fi
(cd "$d/patch" && patch -s $r -p0 < "$here/qaranta-dirs.patch") && \
  cp "$d/patch/examples/games/qaranta/qaranta.fs" "$d/qaranta-$([ -n "$r" ] && echo orig || echo dirs).fs"
for v in orig dirs; do
  mkj() { cat > "$d/j.fs" <<FS
include $d/qaranta-$v.fs
variable total
: game ( plies -- ) ${LEVEL:-4} to level new-game 0 total !
  0 ?do think dup move>s type ." :" nodes @ dup . total +! make-move loop
  ." total " total @ . cr ;
$1 game bye
FS
  }
  mkj 0; n=$(best $JIT "$d/j.fs")
  mkj ${PLIES:-10}; t=$(best $JIT "$d/j.fs"); out=$($JIT "$d/j.fs" 2>&1 </dev/null | tr '\n' ' ')
  printf 'lugforth-jit (%s dirs): game level %s, %s plies: %.3f s (start %.3f taken off, cc included)  %s\n' "$([ $v = dirs ] && echo 'new' || echo 'original')" ${LEVEL:-4} ${PLIES:-10} $(echo "$t - $n" | bc -l) $n "$out"
done
