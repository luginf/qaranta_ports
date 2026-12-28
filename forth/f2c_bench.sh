#!/bin/bash
# QARANTA through forth2c (lugforth turns the hot words into C, `cc` makes machine code):
# threaded code against compiled, level 2..5, no shuffle. Needs a recent lugforth
# (LUGFORTH=path/to/out/posix/lugforth) and a copy of lugforth's repository (LUGREPO).
# The two patches are against lugforth's files (not applied to its repository):
#   forth2c-locals.patch      forth2c learns {: locals :} (local@ local! local+!)
#   qaranta-for-forth2c.patch `dirs` without CASE and no ?dup (depth must not depend on the path)
export LC_ALL=C
L=${LUGFORTH:-lugforth}; R=${LUGREPO:-$HOME/src/lugforth}
d=$(mktemp -d); trap 'rm -rf "$d"' EXIT
mkdir -p "$d/examples/utils/forth2c" "$d/examples/games/qaranta"
cp "$R/examples/utils/forth2c/forth2c.fs" "$d/examples/utils/forth2c/"
cp "$R/examples/games/qaranta/qaranta.fs" "$d/examples/games/qaranta/"
here=$(cd "$(dirname "$0")" && pwd)
(cd "$d" && patch -s -p0 < "$here/forth2c-locals.patch" && patch -s -p0 < "$here/qaranta-for-forth2c.patch") || exit 1
sed -i '/^   shuffle$/d' "$d/examples/games/qaranta/qaranta.fs"
best() { b=99; for i in 1 2 3; do s=$(date +%s.%N); "$@" >/dev/null 2>&1 </dev/null; e=$(date +%s.%N)
  x=$(echo "$e - $s" | bc -l); b=$(echo "if ($x < $b) $x else $b" | bc -l); done; echo $b; }
H="include $d/examples/games/qaranta/qaranta.fs
include $d/examples/utils/forth2c/forth2c.fs"
printf '%s\nbye\n' "$H" > "$d/n.fs"
printf '%s\ncompile-c alpha-beta\nbye\n' "$H" > "$d/c.fs"
n=$(best $L "$d/n.fs"); o=$(best $L "$d/c.fs")
printf 'start %.3f s, cc compile of alpha-beta (once) %.3f s\n' $n $(echo "$o - $n" | bc -l)
for lv in 2 3 4 5; do
  printf '%s\n: go %s to level new-game think drop ; go bye\n' "$H" $lv > "$d/t.fs"
  printf '%s\ncompile-c alpha-beta\n: go %s to level new-game think drop ; go bye\n' "$H" $lv > "$d/j.fs"
  t=$(best $L "$d/t.fs"); j=$(best $L "$d/j.fs")
  printf 'level %s: threaded %.3f s   compiled %.3f s\n' $lv $(echo "$t - $n" | bc -l) $(echo "$j - $o" | bc -l)
done
