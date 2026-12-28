-- QARANTA with LOVE2D (11.x): love lua/   (resizable window)
-- Mouse: click a piece, then a green dot. Keys: n new, u undo, f change sides,
-- t two players / against the computer, 1-5 level. Buttons on the top bar too.
-- QARANTA: (c) 2026 Steve Gardner (explaya), CC BY-NC 4.0.
local Q = require("qaranta")

local computer, flipped, selected, lastMove = 1, false, -1, 0
local level, thinkWait = 3, 0
local bar, cell, ox, oy = 36, 60, 0, 0
local buttons = {}

local function computerTurn() return Q.side == computer and Q.outcome() == 0 end
local function legalList()
  local l = {}
  for i = 0, Q.legal() - 1 do l[#l + 1] = Q.legal_move(i) end
  return l
end
local function targets()
  local t = {}
  if selected < 0 then return t end
  for _, m in ipairs(legalList()) do
    if Q.m_piece(m) == selected then t[Q.m_to(m)] = true end
  end
  return t
end
local function movable(sq)
  local p = Q.piece_at(sq)
  if p < 0 or Q.piece_side(p) ~= Q.side then return false end
  for _, m in ipairs(legalList()) do if Q.m_piece(m) == p then return true end end
  return false
end
local function playMove(m) lastMove = m; Q.make_move(m); selected = -1; thinkWait = 0 end
local function restart() Q.new_game(); selected, lastMove, thinkWait = -1, 0, 0 end
local function takeBack()
  if Q.nmoves == 0 then return end
  Q.unmake_move()
  if computer >= 0 and Q.side == computer and Q.nmoves > 0 then Q.unmake_move() end
  lastMove = 0
  selected = -1
end
local function playAs(s) flipped = (s == 1); computer = 1 - s; selected = -1 end
local function changeSides() playAs(computer < 0 and Q.side or computer) end
local function twoPlayers() computer = (computer < 0) and (1 - Q.side) or -1 end
local function click(sq)
  if Q.outcome() ~= 0 or computerTurn() or sq < 0 then return end
  if movable(sq) then
    local p = Q.piece_at(sq)
    selected = (p == selected) and -1 or p
    return
  end
  if selected < 0 then return end
  local from = Q.piece_sq(selected)
  for _, m in ipairs(legalList()) do
    if Q.m_from(m) == from and Q.m_to(m) == sq then playMove(m); return end
  end
  selected = -1
end

local function layout()
  local w, h = love.graphics.getDimensions()
  local avail = h - bar * 2
  cell = math.floor(math.min(w, avail) / 8)
  ox = math.floor((w - cell * 8) / 2); oy = bar
end
local function sqXY(sq)
  local row, col = math.floor(sq / 8), sq % 8
  if flipped then row, col = 7 - row, 7 - col end
  return ox + col * cell, oy + row * cell
end
local function xySq(x, y)
  local col, row = math.floor((x - ox) / cell), math.floor((y - oy) / cell)
  if col < 0 or col > 7 or row < 0 or row > 7 then return -1 end
  if flipped then row, col = 7 - row, 7 - col end
  return row * 8 + col
end

function love.load()
  love.graphics.setLineStyle("smooth")
  Q.seed(os.time())
  Q.new_game()
  layout()
  buttons = {
    {"New", restart, 50}, {"Undo", takeBack, 50}, {"Sides", changeSides, 52}, {"vs AI", function() if computer < 0 then twoPlayers() end end, 52, nil, function() return computer >= 0 end},
    {"2 players", function() computer = -1 end, 74, nil, function() return computer < 0 end},
  }
  for n = 1, 5 do buttons[#buttons + 1] = {tostring(n), function() level = n end, 28, n} end -- level 1-5
end
function love.resize() layout() end

function love.update()
  if computerTurn() then
    thinkWait = thinkWait + 1
    if thinkWait == 2 then      -- one frame is drawn first: "thinking"
      Q.level = level
      local m = Q.think()
      if m ~= 0 then playMove(m) end
      thinkWait = 0
    end
  end
end

local function drawPiece(p, x, y)
  local white = p < 4
  local fill = white and {0.96, 0.94, 0.90} or {0.17, 0.17, 0.2}
  local line = white and {0.23, 0.23, 0.23} or {0.85, 0.85, 0.85}
  local cx, cy, r = x + cell / 2, y + cell / 2 - cell * 0.04, cell * 0.33
  local k = p % 4
  local function shape(mode)
    if k == 0 then love.graphics.polygon(mode, cx, cy - r * 1.15, cx + r * 1.15, cy, cx, cy + r * 1.15, cx - r * 1.15, cy)
    elseif k == 1 then
      if white then love.graphics.polygon(mode, cx, cy - r, cx + r, cy + r * 0.8, cx - r, cy + r * 0.8)
      else love.graphics.polygon(mode, cx, cy + r, cx + r, cy - r * 0.8, cx - r, cy - r * 0.8) end
    elseif k == 2 then love.graphics.rectangle(mode, cx - r * 0.85, cy - r * 0.85, r * 1.7, r * 1.7)
    else love.graphics.circle(mode, cx, cy, r) end
  end
  love.graphics.setColor(fill); shape("fill")
  love.graphics.setLineWidth(math.max(2, cell / 24)); love.graphics.setColor(line); shape("line")
  local dr = math.max(1.5, cell / 36)
  love.graphics.setColor(white and {0.54, 0.43, 0.17} or {0.85, 0.71, 0.35})
  for k2 = 0, Q.stamina_left(p) - 1 do
    love.graphics.circle("fill", x + cell * (0.2 + 0.6 * k2 / 6), y + cell * 0.9, dr)
  end
end

function love.draw()
  local w, h = love.graphics.getDimensions()
  love.graphics.clear(0.13, 0.13, 0.13)
  -- top bar
  local bx = 4
  for i, b in ipairs(buttons) do
    local bw = b[3] or 64
    if b[4] == 1 then   -- the level buttons: a label first
      love.graphics.setColor(1, 1, 1); love.graphics.print("Level", bx + 4, 10); bx = bx + 44
    end
    b.x, b.y, b.w, b.h = bx, 4, bw, bar - 8
    if b[4] == level or (b[5] and b[5]()) then love.graphics.setColor(0.88, 0.75, 0.12) else love.graphics.setColor(0.8, 0.8, 0.8) end
    love.graphics.rectangle("fill", b.x, b.y, bw, b.h, 4)
    love.graphics.setColor(0, 0, 0); love.graphics.printf(b[1], b.x, b.y + 6, bw, "center")
    bx = bx + bw + 4
  end
  -- board
  local tg = targets()
  for sq = 0, 63 do
    local x, y = sqXY(sq)
    local light = (math.floor(sq / 8) + sq % 8) % 2 == 0
    local c = light and {0.85, 0.78, 0.63} or {0.63, 0.47, 0.31}
    if Q.void(sq) then c = {0.16, 0.14, 0.13} end
    if lastMove ~= 0 and (sq == Q.m_from(lastMove) or sq == Q.m_to(lastMove)) then
      c = Q.void(sq) and {0.29, 0.25, 0.19} or {0.78, 0.75, 0.44}
    end
    love.graphics.setColor(c); love.graphics.rectangle("fill", x, y, cell, cell)
    local p = Q.piece_at(sq)
    if p >= 0 then drawPiece(p, x, y) end
    if tg[sq] then love.graphics.setColor(0.23, 0.6, 0.29); love.graphics.circle("fill", x + cell / 2, y + cell / 2, cell / 8) end
  end
  if selected >= 0 then
    local x, y = sqXY(Q.piece_sq(selected))
    love.graphics.setColor(0.88, 0.75, 0.12); love.graphics.setLineWidth(3)
    love.graphics.rectangle("line", x + 2, y + 2, cell - 4, cell - 4)
  end
  -- status
  local names = {"White", "Black"}
  local text
  if Q.outcome() ~= 0 then text = names[2 - Q.side] .. " wins (no move left for " .. names[Q.side + 1]:lower() .. ")"
  elseif computerTurn() then text = names[Q.side + 1] .. " (computer) is thinking..."
  else text = names[Q.side + 1] .. " to move" end
  love.graphics.setColor(1, 1, 1); love.graphics.print(text, 8, h - bar + 10)
end

function love.mousepressed(x, y, btn)
  if btn ~= 1 then return end
  for _, b in ipairs(buttons) do
    if b.x and x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then b[2](); return end
  end
  click(xySq(x, y))
end
function love.keypressed(k)
  if k == "n" then restart() elseif k == "u" then takeBack()
  elseif k == "f" then changeSides() elseif k == "t" then twoPlayers()
  elseif k:match("^[1-5]$") then level = tonumber(k) end
end
