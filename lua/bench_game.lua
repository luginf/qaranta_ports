-- Game benchmark: the engine plays itself, level 4, 10 half moves, no shuffle.
-- usage: lua bench_game.lua   or   luajit bench_game.lua
package.path = arg[0]:gsub("[^/]*$", "") .. "?.lua;" .. package.path
local Q = require("qaranta")
Q.shuffle = false
local plies, lv = 10, 4
Q.new_game(); Q.level = lv
local moves, total = {}, 0
local t = os.clock()
for i = 1, plies do
  local m = Q.think()
  moves[#moves + 1] = Q.move2s(m)
  total = total + Q.nodes
  Q.make_move(m)
end
t = os.clock() - t
print(jit and jit.version or _VERSION)
print(string.format("game level %d, %d plies: %.3f s  %d nodes  %s", lv, plies, t, total, table.concat(moves, " ")))
