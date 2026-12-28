-- Benchmark: think time from the starting position, levels 2..5, no shuffle
-- (same nodes as every port). Best of 3 runs, level 5 once.
-- usage: lua bench.lua   or   luajit bench.lua
package.path = arg[0]:gsub("[^/]*$", "") .. "?.lua;" .. package.path
local Q = require("qaranta")
Q.shuffle = false
print(jit and jit.version or _VERSION)
for lv = 2, 5 do
  local best = 1e9
  for r = 1, (lv == 5) and 1 or 3 do
    Q.new_game(); Q.level = lv
    local t = os.clock()
    local m = Q.think()
    t = os.clock() - t
    if t < best then best = t end
    if r == 1 and lv == 5 then end
    Q.last = m
  end
  print(string.format("level %d: %9.3f s  %9d nodes  move %s", lv, best, Q.nodes, Q.move2s(Q.last)))
end
