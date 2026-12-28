-- QARANTA engine in Lua (5.1+, LuaJIT, Love2D). It draws nothing.
-- Port of examples/games/qaranta/qaranta.fs (Lugforth), same design as ../tcl/qaranta.tcl.
-- QARANTA, its rules and pieces: (c) 2026 Steve Gardner (explaya),
-- https://qarantagame.itch.io/qaranta. This port is under the same licence as
-- the rules, CC BY-NC 4.0: https://creativecommons.org/licenses/by-nc/4.0/
--
-- Squares 0..63 (row*8+col, row 0 = rank 8, col 0 = file a). Pieces 0..7: 0-3
-- white, 4-7 black; Diamond, Triangle, Square, Circle. Inside, a 10x10 grid
-- (cells 1..100, a border around the 8x8 board); a move is
-- piece*16384 + from*128 + to (grid cells).
local Q = {}

local stamina, winScore = 7, 10000
local grid, pos, used = {}, {}, {}
local history, mlist, scores, cuts = {}, {}, {}, {}
local seen, queue = {}, {}
local mtop, ply, stampc = 0, 0, 0
local numLegal, searchDepth, noise = 0, 2, 0
local floor = math.floor
local rng = 20261210 % 65536

Q.side, Q.nmoves, Q.level, Q.nodes, Q.shuffle = 0, 0, 3, 0, true

local strengths = {{1, 40}, {1, 0}, {2, 0}, {3, 0}, {4, 0}} -- depth, noise per level

local pdirs = {}
for p = 0, 7 do
  local k = p % 4
  if k == 0 then pdirs[p] = {-10, 10, 1, -1}
  elseif k == 1 then pdirs[p] = (p >= 4) and {10, 1, -1} or {-10, 1, -1}
  elseif k == 2 then pdirs[p] = {-9, -11, 9, 11}
  else pdirs[p] = {-10, 10, 1, -1, -9, -11, 9, 11} end
end

local function sq2g(sq) return (floor(sq / 8) + 1) * 10 + sq % 8 + 2 end
local function g2sq(g) local g0 = g - 1; return (floor(g0 / 10) - 1) * 8 + g0 % 10 - 1 end
Q.sq2g, Q.g2sq = sq2g, g2sq

for i = 1, 100 do grid[i], seen[i] = 0, 0 end
for i = 0, 7 do pos[i], used[i] = 0, 0 end
for i = 1, 2000 do mlist[i], scores[i] = 0, 0 end
for i = 1, 800 do cuts[i] = 0 end
for i = 1, 70 do queue[i] = 0 end
for i = 1, 64 do history[i] = 0 end

function Q.piece_kind(p) return p % 4 end
function Q.piece_side(p) return floor(p / 4) end
function Q.piece_sq(p) return g2sq(pos[p]) end
function Q.stamina_left(p) return stamina - used[p] end
function Q.piece_at(sq) local c = grid[sq2g(sq)]; return c > 0 and c - 1 or -1 end
function Q.void(sq) return grid[sq2g(sq)] == -2 end

function Q.clear_board()
  for i = 1, 100 do grid[i] = -1 end
  for r = 0, 7 do for c = 0, 7 do grid[sq2g(r * 8 + c)] = 0 end end
  for i = 0, 7 do used[i] = stamina; pos[i] = 0 end -- absent: tired
end
function Q.place(p, sq, n) local g = sq2g(sq); pos[p] = g; grid[g] = p + 1; used[p] = n end
function Q.make_void(sq) grid[sq2g(sq)] = -2 end
function Q.set_state(s, n) Q.side, Q.nmoves = s, n end

function Q.m_piece(m) return floor(m / 16384) end
local function m_from_g(m) return floor(m / 128) % 128 end
local function m_to_g(m) return m % 128 end
function Q.m_from(m) return g2sq(m_from_g(m)) end
function Q.m_to(m) return g2sq(m_to_g(m)) end

local function gen_piece(p)
  if used[p] >= stamina then return end
  local from = pos[p]
  local base = p * 16384 + from * 128
  local dirs = pdirs[p]
  for k = 1, #dirs do
    local d = dirs[k]
    local g = from + d
    while grid[g] == 0 do
      mtop = mtop + 1; mlist[mtop] = base + g
      g = g + d
    end
  end
end
local function gen()
  local base, b = mtop, Q.side * 4
  gen_piece(b); gen_piece(b + 1); gen_piece(b + 2); gen_piece(b + 3)
  return mtop - base
end
function Q.legal() mtop = 0; return gen() end
function Q.legal_move(i) return mlist[i + 1] end

local function piece_moves(p)
  if used[p] >= stamina then return false end
  local from, dirs = pos[p], pdirs[p]
  for k = 1, #dirs do if grid[from + dirs[k]] == 0 then return true end end
  return false
end
local function can_move(s)
  local b = s * 4
  return piece_moves(b) or piece_moves(b + 1) or piece_moves(b + 2) or piece_moves(b + 3)
end
function Q.outcome() return can_move(Q.side) and 0 or 1 end

local function make_move(m)
  local n = Q.nmoves + 1; Q.nmoves = n; history[n] = m
  local p = floor(m / 16384)
  local to = m % 128
  grid[floor(m / 128) % 128] = -2
  grid[to] = p + 1; pos[p] = to; used[p] = used[p] + 1
  Q.side = 1 - Q.side
end
local function unmake_move()
  local n = Q.nmoves
  if n == 0 then return end
  local m = history[n]; Q.nmoves = n - 1
  local p = floor(m / 16384)
  local from = floor(m / 128) % 128
  grid[m % 128] = 0; grid[from] = p + 1; pos[p] = from; used[p] = used[p] - 1
  Q.side = 1 - Q.side
end
Q.make_move, Q.unmake_move = make_move, unmake_move

local start = {{0, 7, 0}, {1, 6, 2}, {2, 5, 4}, {3, 4, 6}, {4, 0, 7}, {5, 1, 5}, {6, 2, 3}, {7, 3, 1}}
function Q.new_game()
  Q.clear_board(); Q.side, Q.nmoves, mtop = 0, 0, 0
  for _, s in ipairs(start) do Q.place(s[1], s[2] * 8 + s[3], 0) end
end

-- writing and reading moves
function Q.sq2s(sq) return string.char(97 + sq % 8) .. (8 - floor(sq / 8)) end
function Q.move2s(m) return Q.sq2s(Q.m_from(m)) .. "-" .. Q.sq2s(Q.m_to(m)) end
function Q.s2sq(s) -- "e3" -> square or -1
  if #s < 2 then return -1 end
  local col = s:lower():byte(1) - 97
  local row = tonumber(s:sub(2, 2))
  if not row or col < 0 or col > 7 or row < 1 or row > 8 then return -1 end
  return (8 - row) * 8 + col
end
function Q.parse_move(s) -- "e3-g5": a legal move, or 0
  if #s < 5 then return 0 end
  local f, t = Q.s2sq(s:sub(1, 2)), Q.s2sq(s:sub(4, 5))
  if f < 0 or t < 0 then return 0 end
  for i = 0, Q.legal() - 1 do
    local m = mlist[i + 1]
    if Q.m_from(m) == f and Q.m_to(m) == t then return m end
  end
  return 0
end

-- the search
local function reach(p, limit) -- free squares p can reach, flood fill
  stampc = stampc + 1
  local start = pos[p]
  seen[start] = stampc; queue[1] = start
  local qhead, qtail = 0, 1
  local dirs = pdirs[p]
  while qhead < qtail and qtail < limit + 1 do
    local g = queue[qhead + 1]; qhead = qhead + 1
    for k = 1, #dirs do
      local d = dirs[k]
      local h = g + d
      while grid[h] == 0 do
        if seen[h] ~= stampc then
          seen[h] = stampc
          if qtail < 64 then qtail = qtail + 1; queue[qtail] = h end
        end
        h = h + d
      end
    end
  end
  local n = qtail - 1
  return n < limit and n or limit
end
local function moves_left(s)
  local n, b = 0, s * 4
  for p = b, b + 3 do
    local k = stamina - used[p]
    if k > 0 then n = n + reach(p, k) end
  end
  return n
end
local function mobility(s)
  local old, base = Q.side, mtop
  Q.side = s
  local n = gen()
  mtop = base; Q.side = old
  return n
end
local function evaluate_side()
  local s = Q.side
  return (moves_left(s) - moves_left(1 - s)) * 16 + mobility(s) - mobility(1 - s)
end

local function cut_cell(m) return floor(m / 16384) * 100 + m % 128 end
local function best_first(k, n) -- 0-based k..n-1 on mlist
  local b = k
  local bv = cuts[cut_cell(mlist[k + 1])]
  for i = k + 1, n - 1 do
    local v = cuts[cut_cell(mlist[i + 1])]
    if v > bv then bv = v; b = i end
  end
  if b ~= k then mlist[b + 1], mlist[k + 1] = mlist[k + 1], mlist[b + 1] end
end

local function alpha_beta(alpha, beta, depth)
  Q.nodes = Q.nodes + 1
  if depth == 0 then
    if can_move(Q.side) then return evaluate_side() end
    return ply - winScore
  end
  local base = mtop
  if gen() == 0 then mtop = base; return ply - winScore end
  local top = mtop
  local i = base
  while i < top do
    if depth > 1 then best_first(i, top) end
    local m = mlist[i + 1]
    make_move(m); ply = ply + 1
    local s
    if i == base then
      s = -alpha_beta(-beta, -alpha, depth - 1)
    else
      s = -alpha_beta(-alpha - 1, -alpha, depth - 1)
      if s > alpha and s < beta then s = -alpha_beta(-beta, 1 - s, depth - 1) end
    end
    ply = ply - 1; unmake_move()
    if s > alpha then alpha = s end
    if alpha >= beta then
      local c = cut_cell(m)
      cuts[c] = cuts[c] + depth * depth
      break
    end
    i = i + 1
  end
  mtop = base
  return alpha
end

local function random(n)
  if n < 2 then return 0 end
  rng = (rng * 25173 + 13849) % 65536
  return floor(rng / 16) % n
end
local function swap_both(i, j)
  mlist[i + 1], mlist[j + 1] = mlist[j + 1], mlist[i + 1]
  scores[i + 1], scores[j + 1] = scores[j + 1], scores[i + 1]
end
local function shuffle()
  for i = 0, numLegal - 2 do
    local j = random(i + 2)
    mlist[i + 1], mlist[j + 1] = mlist[j + 1], mlist[i + 1]
  end
end
local function sort_root()
  for i = 1, numLegal - 1 do
    local j = i
    while j > 0 and scores[j] < scores[j + 1] do swap_both(j - 1, j); j = j - 1 end
  end
end
local function root(depth, full)
  local alpha = -(winScore + 1)
  for i = 0, numLegal - 1 do
    make_move(mlist[i + 1]); ply = 1
    local s
    if i == 0 or full then
      s = -alpha_beta(-(winScore + 1), full and (winScore + 1) or -alpha, depth - 1)
    else
      s = -alpha_beta(-alpha - 1, -alpha, depth - 1)
      if s > alpha then s = -alpha_beta(-(winScore + 1), 1 - s, depth - 1) end
    end
    ply = 0; unmake_move()
    scores[i + 1] = s
    if s > alpha then alpha = s end
  end
end
local function choose_move()
  local s0 = scores[1]
  if noise == 0 or math.abs(s0) > winScore - 100 then return mlist[1] end
  local bestI, best = 0, -2 * winScore
  for i = 0, numLegal - 1 do
    local v = scores[i + 1] + random(noise)
    if best < v then best = v; bestI = i end
  end
  return mlist[bestI + 1]
end
function Q.think()
  local lv = strengths[Q.level]
  if lv then searchDepth, noise = lv[1], lv[2] end
  Q.nodes = 0
  for i = 1, 800 do cuts[i] = 0 end
  numLegal = Q.legal()
  if numLegal == 0 then return 0 end
  if numLegal == 1 then return mlist[1] end
  if Q.shuffle then shuffle() end
  local dmax = searchDepth > 1 and searchDepth or 1
  for d = 1, dmax do
    root(d, noise ~= 0 and d == dmax)
    sort_root()
    if math.abs(scores[1]) > winScore - 100 then break end
  end
  return choose_move()
end
function Q.seed(s) rng = s % 65536 end

return Q
