-- Tests of the Lua engine:  lua tests.lua  (ends with PASS)
package.path = arg[0]:gsub("[^/]*$", "") .. "?.lua;" .. package.path
local Q = require("qaranta")
local tn, tfail = 0, 0
local function t(a, e)
  tn = tn + 1
  if a ~= e then print("FAIL test " .. tn .. " got " .. tostring(a) .. " expected " .. tostring(e)); tfail = tfail + 1 end
end
local function sq(s) return Q.s2sq(s) end
local function mv(s) local m = Q.parse_move(s); if m == 0 then return false end; Q.make_move(m); return true end
local function none(s) return Q.parse_move(s) == 0 end

t(sq "a1", 56); t(sq "h8", 7); t(sq "e3", 44); t(sq "i1", -1); t(sq "a9", -1); t(sq "E3", 44)
t(Q.sq2s(44), "e3")
Q.new_game(); t(Q.side, 0); t(Q.nmoves, 0); t(Q.outcome(), 0)
t(Q.piece_at(sq "a1"), 0); t(Q.piece_at(sq "c2"), 1); t(Q.piece_at(sq "e3"), 2); t(Q.piece_at(sq "g4"), 3)
t(Q.piece_at(sq "h8"), 4); t(Q.piece_at(sq "f7"), 5); t(Q.piece_at(sq "d6"), 6); t(Q.piece_at(sq "b5"), 7)
t(Q.piece_at(sq "d4"), -1); t(Q.piece_kind(3), 3); t(Q.piece_side(5), 1); t(Q.stamina_left(0), 7)
t(Q.legal(), 61)
local function count(p) local n = 0; for i = 0, Q.legal() - 1 do if Q.m_piece(Q.legal_move(i)) == p then n = n + 1 end end; return n end
t(count(0), 14); t(count(1), 13); t(count(2), 11); t(count(3), 23)
t(mv "e3-g5", true); t(Q.side, 1); t(Q.void(sq "e3"), true); t(Q.piece_at(sq "g5"), 2); t(Q.stamina_left(2), 6)
t(mv "b5-b4", true); t(Q.void(sq "b5"), true)
t(none "a1-b2", true); t(none "a1-a8", false); t(none "c2-c1", true); t(none "c2-a2", false)
t(none "g5-e3", true); t(none "g5-d2", true); t(none "g4-g5", true)
t(Q.move2s(Q.parse_move "a1-a8"), "a1-a8")
Q.unmake_move(); Q.unmake_move(); t(Q.nmoves, 0); t(Q.side, 0)
t(Q.piece_at(sq "e3"), 2); t(Q.void(sq "e3"), false); t(Q.stamina_left(2), 7); t(Q.legal(), 61)
Q.clear_board(); Q.set_state(1, 0); Q.place(5, sq "d5", 0); Q.place(0, sq "h1", 7)
t(none "d5-d4", false); t(none "d5-d6", true); t(none "d5-a5", false)
Q.clear_board(); Q.set_state(0, 0); Q.place(3, sq "d4", 7); Q.place(4, sq "h8", 0)
t(Q.legal(), 0); t(Q.outcome(), 1); Q.place(3, sq "d4", 6); t(Q.legal() > 0, true); t(Q.outcome(), 0)
Q.clear_board(); Q.set_state(0, 0); Q.place(0, sq "a1", 0); Q.make_void(sq "a2"); Q.make_void(sq "b1"); Q.place(4, sq "h8", 0)
t(Q.outcome(), 1); t(Q.think(), 0); t(Q.piece_at(sq "b1"), -1); t(Q.void(sq "a2"), true)
Q.level = 2
Q.clear_board(); Q.set_state(0, 0); Q.place(0, sq "a1", 0); Q.make_void(sq "b1"); Q.make_void(sq "a3"); Q.place(4, sq "h8", 0)
t(Q.move2s(Q.think()), "a1-a2")
Q.clear_board(); Q.set_state(0, 0); Q.place(4, sq "a8", 0); Q.make_void(sq "b8")
Q.place(0, sq "h1", 0); Q.make_void(sq "h2"); Q.place(1, sq "c7", 0)
t(Q.move2s(Q.think()), "c7-a7")
Q.new_game(); t(Q.think() ~= 0, true); t(Q.nmoves, 0)
Q.level = 1; Q.new_game()
while Q.outcome() == 0 do Q.make_move(Q.think()) end
t(Q.nmoves < 57, true); t(Q.legal(), 0)
if tfail == 0 then print("PASS " .. tn .. " tests") else print("FAILED " .. tfail); os.exit(1) end
