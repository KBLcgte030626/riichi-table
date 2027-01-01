-- Riichi Table - game state machine tests (run: lua tests/game_tests.lua)
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local ns = {}
local function load(f) assert(loadfile(root .. "/RiichiTable/" .. f))("RiichiTable", ns) end
load("Core/Util.lua"); load("Core/Constants.lua"); load("Core/Hand.lua"); load("Core/Scoring.lua"); load("Core/Game.lua")
local Game, Hand, Util = ns.Game, ns.Hand, ns.Util

local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function yaku(score, name)
  for _, y in ipairs(score.yaku or {}) do if y.name == name then return y end end
  return nil
end
local function hasYaku(score, name) return yaku(score, name) ~= nil end
local function hasAction(acts, typ, pred)
  for _, a in ipairs(acts) do if a.type == typ and (not pred or pred(a)) then return true end end
  return false
end

-- physical copies: copy 1..4 -> offsets 0..3. copy 1 of 5m/5p/5s is the red five.
local function cid(t, copy) return (t - 1) * 4 + ((copy or 1) - 1) end
-- build a list from {type,count} using physical copies 1..count (or explicit start)
local function hand(spec)
  local out = {}
  for _, e in ipairs(spec) do
    for i = 1, (e[2] or 1) do out[#out + 1] = cid(e[1], i) end
  end
  return out
end
local RULES = { length = "tonpuusen", aka = false, kuitan = true, startScore = 25000 }
local H14 = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{11},{12},{13},{23,2}}) -- 123m456m789m234p55s, wins on 4p (type 13)
local BASE13 = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{11},{12},{23,2}}) -- 123m456m789m23p55s, waits 1p/4p
local JUNK13 = hand({{1},{4},{7},{10},{13},{16},{19},{22},{25},{28},{30},{32},{33}})
local JUNK14 = hand({{1},{4},{7},{10},{13},{16},{19},{22},{25},{28},{30},{32},{33},{6}}) -- 1,4,7m 1,4,7p 1,4,7s East West White Green +6m

local function makeDead(rinshan)
  return {
    rinshan or cid(31, 1), cid(31, 2), cid(31, 3), cid(31, 4),
    cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(30, 1), cid(30, 2),
  }
end
local function dummyWall(n)
  local w = {}
  for i = 1, n do w[i] = cid(31, (i - 1) % 4 + 1) end
  return w
end

-- Reset a Game into a controlled position. Dead-wall dora indicators all point to North (no test hand contains North)
-- except in the explicit rinshan test.
local function setup(g, t)
  local st = g.state
  st.phase = t.phase or "discard"
  st.turnSeat = t.turnSeat or 1
  st.drawnTile = t.drawnTile
  st.lastDrawSource = t.lastDrawSource or "normal"
  st.isHaitei = t.isHaitei or false
  st.roundWind = t.roundWind or 0
  st.handNumber = t.handNumber or 1
  st.dealerSeat = t.dealerSeat or 1
  st.honba = t.honba or 0
  st.riichiSticks = t.riichiSticks or 0
  st.scores = Util.copy(t.scores or { 25000, 25000, 25000, 25000 })
  st.hands = Util.copy(t.hands or { {}, {}, {}, {} })
  st.melds = Util.copy(t.melds or { {}, {}, {}, {} })
  st.discards = Util.copy(t.discards or { {}, {}, {}, {} })
  st.liveWall = t.liveWall or dummyWall(8)
  st.deadWall = t.deadWall or makeDead(t.rinshan)
  st.doraIndicators = t.doraIndicators or { st.deadWall[5] }
  st.totalKans = t.totalKans or 0
  st.kanSeats = Util.copy(t.kanSeats or { 0, 0, 0, 0 })
  st.suukaikanPending = t.suukaikanPending or false
  st.rinshanUsed = t.rinshanUsed or 0
  st.ippatsu = t.ippatsu or { false, false, false, false }
  st.riichi = t.riichi or { 0, 0, 0, 0 }
  st.riichiNew = t.riichiNew or { false, false, false, false }
  st.riichiWaits = t.riichiWaits or { nil, nil, nil, nil }
  st.tempFuriten = t.tempFuriten or { false, false, false, false }
  st.permFuriten = t.permFuriten or { false, false, false, false }
  st.hasDiscarded = t.hasDiscarded or { false, false, false, false }
  st.anyCall = t.anyCall or false
  st.pending = nil
  st.handResult = nil
  st.gameResult = nil
  st.claimSerial = 0
end

local function newG(rules)
  local g = Game.new(424242, { "P1", "P2", "P3", "P4" }, rules or RULES)
  return g
end

print("== opening / win settlement ==")
do
  -- Tenhou: dealer's initial 14 tiles win immediately
  local g = newG(RULES)
  setup(g, { hands = { H14, JUNK13, JUNK13, JUNK13 }, drawnTile = cid(13, 1), lastDrawSource = "initial" })
  local acts = g:getActions(1)
  check(hasAction(acts, "tsumo"), "dealer initial winning hand offers tsumo")
  local ok, err = g:apply(1, { type = "tsumo" })
  check(ok, "tenhou tsumo applies", err)
  local res = g.state.handResult
  eq(res.type, "win", "tenhou result type"); eq(res.winner, 1, "tenhou winner"); eq(res.yakuman, 1, "tenhou yakuman count")
  check(hasYaku(res.score, "天和"), "tenhou yaku present")
  eq(res.scoresAfter[1], 73000, "dealer tenhou gain"); eq(res.scoresAfter[2], 9000, "nondealer payment 16000")
  eq(g.state.phase, "handEnd", "phase handEnd after win")
  eq(res.next.gameOver, false, "tenhou not game over"); eq(res.next.honba, 1, "honba +1 after dealer win"); eq(res.next.dealerSeat, 1, "dealer stays after win")
end
do
  -- Non-dealer tsumo with honba and riichi sticks: 4 han 20 fu, base 1280 + 2 honba + 3 sticks
  local g = newG(RULES)
  setup(g, {
    turnSeat = 2, dealerSeat = 1, honba = 2, riichiSticks = 3,
    scores = { 23000, 25000, 25000, 25000 }, -- sum 98000 + 3000 on table
    hands = { JUNK13, H14, JUNK13, JUNK13 }, drawnTile = cid(13, 1), lastDrawSource = "normal",
    hasDiscarded = { false, true, false, false },
  })
  local ok, err = g:apply(2, { type = "tsumo" })
  check(ok, "nondealer tsumo applies", err)
  local res = g.state.handResult
  eq(res.winner, 2, "nondealer winner"); eq(res.han, 4, "nondealer han"); eq(res.fu, 20, "nondealer fu")
  eq(res.payment.pays[1], 2800, "dealer pays 2600+200"); eq(res.payment.pays[3], 1500, "other pays 1300+200")
  eq(res.scoresAfter[1], 20200, "dealer score after payment"); eq(res.scoresAfter[2], 33800, "winner gets payouts + 3 sticks"); eq(res.scoresAfter[3], 23500, "other score after payment")
  eq(res.riichiSticksWon, 3, "riichi sticks won"); eq(g.state.riichiSticks, 0, "sticks cleared")
  eq(res.next.dealerSeat, 2, "dealer rotates after nondealer win"); eq(res.next.handNumber, 2, "hand number advances"); eq(res.next.honba, 0, "honba resets after nondealer win")
  eq(g.state.phase, "handEnd", "phase handEnd")
  check(g:apply(1, { type = "advance" }), "advance after win")
  eq(g.state.phase, "discard", "next hand started"); eq(g.state.dealerSeat, 2, "next dealer seat 2"); eq(g.state.handNumber, 2, "next hand number 2")
  eq(g.state.scores[2], 33800, "score carries to next hand"); eq(g.state.liveWall and #g.state.liveWall, 69, "fresh wall 69 after deal")
  eq(#g.state.hands[1] + #g.state.hands[2] + #g.state.hands[3] + #g.state.hands[4], 53, "dealer 14 + three players 13 = 53 dealt"); eq(#g.state.hands[1], 13, "dealer is seat 2 and holds 14 including the drawn tile? seat1 is nondealer 13"); eq(#g.state.hands[2], 14, "seat2 (dealer) holds 14 tiles")
end
do
  -- Exhaustive draw: T=2, dealer tenpai -> renchan, honba+1, sticks carry, 1500 exchange
  local g = newG(RULES)
  local s1 = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{11},{12},{23,2}}) -- tenpai
  local s2 = hand({{10},{11},{12},{13},{14},{15},{16},{17},{18},{25},{26},{22,2}}) -- 123p456p789p78s22m tenpai (wait 6s/9s)
  local s3 = hand({{1},{4},{7},{10},{13},{16},{19},{22},{25},{28},{30},{32},{33}}) -- noten junk
  local s4 = hand({{2},{5},{8},{11},{14},{17},{20},{23},{26},{29},{31},{33,2},{34}}) -- noten junk (33 pair? count 33 twice? invalid copy 2 -> use 34)
  s4 = hand({{2},{5},{8},{11},{14},{17},{20},{23},{26},{29},{31},{33},{34}})
  setup(g, {
    hands = { s1, s2, s3, s4 }, drawnTile = cid(28, 1), lastDrawSource = "normal",
    liveWall = {}, scores = { 24000, 25000, 25000, 25000 }, riichiSticks = 1,
    roundWind = 0, handNumber = 1, dealerSeat = 1, honba = 0,
    -- Prior simple discard keeps this fixture an ordinary exhaustive draw (not nagashi mangan).
    discards = { { { tile = cid(2, 1), tsumogiri = false, riichi = false, called = false } }, {}, {}, {} },
  })
  -- add East to player 1's hand as the tile to discard
  table.insert(g.state.hands[1], cid(28, 1))
  table.sort(g.state.hands[1], function(a, b) return Hand.typeOf(a) * 4 + (a % 4) < Hand.typeOf(b) * 4 + (b % 4) end)
  local ok, err = g:apply(1, { type = "discard", tile = cid(28, 1) })
  check(ok, "last discard applies", err)
  eq(g.state.phase, "handEnd", "exhaustive draw at empty wall")
  local res = g.state.handResult
  eq(res.type, "draw", "draw result"); eq(res.tenpai[1], true, "dealer tenpai"); eq(res.tenpai[2], true, "seat2 tenpai"); eq(res.tenpai[3], false, "seat3 noten"); eq(res.tenpai[4], false, "seat4 noten")
  eq(res.deltas[1], 1500, "tenpai +1500"); eq(res.deltas[2], 1500, "tenpai2 +1500"); eq(res.deltas[3], -1500, "noten -1500"); eq(res.deltas[4], -1500, "noten2 -1500")
  eq(res.scoresAfter[1], 25500, "dealer score after draw"); eq(res.scoresAfter[3], 23500, "noten score after draw"); eq(g.state.riichiSticks, 1, "riichi sticks carry on draw")
  eq(res.next.honba, 1, "honba +1 on dealer tenpai draw"); eq(res.next.dealerSeat, 1, "dealer stays on tenpai draw"); eq(res.next.handNumber, 1, "same hand number on renchan"); eq(res.next.gameOver, false, "game continues")
  check(g:apply(1, { type = "advance" }), "advance after draw")
  eq(g.state.honba, 1, "new hand honba 1"); eq(g.state.dealerSeat, 1, "same dealer"); eq(g.state.riichiSticks, 1, "stick carried"); eq(g.state.scores[1], 25500, "score carried")
end
do
  -- Exhaustive draw: dealer noten, sole tenpai player gets 3000; dealer rotates and honba resets
  local g = newG(RULES)
  local t1 = hand({{10},{11},{12},{13},{14},{15},{16},{17},{18},{25},{26},{22,2}}) -- seat1 (dealer) tenpai? no! this is tenpai, use junk for dealer
  local dealerNoten = hand({{1},{4},{7},{10},{13},{16},{19},{22},{25},{28},{30},{32},{33}})
  setup(g, {
    hands = { dealerNoten, t1, JUNK13, JUNK13 }, dealerSeat = 1, roundWind = 0, handNumber = 1, honba = 2,
    liveWall = dummyWall(4), drawnTile = nil,
  })
  g:finishDraw("exhaustive")
  local res = g.state.handResult
  eq(res.deltas[2], 3000, "sole tenpai +3000"); eq(res.deltas[1], -1000, "noten pays 1000"); eq(res.deltas[3], -1000, "noten3 pays 1000"); eq(res.deltas[4], -1000, "noten4 pays 1000")
  eq(res.next.dealerSeat, 2, "dealer rotates when noten"); eq(res.next.handNumber, 2, "next hand 2"); eq(res.next.honba, 0, "honba resets after dealer noten draw"); eq(res.next.gameOver, false, "not over")
end
do
  -- End of hanchan: South 4 dealer noten -> gameEnd, leftover riichi sticks to leader
  local g = newG({ length = "hanchan", aka = false, kuitan = true, startScore = 25000 })
  setup(g, {
    hands = { JUNK13, JUNK13, JUNK13, JUNK13 }, dealerSeat = 4, roundWind = 1, handNumber = 4, honba = 0,
    scores = { 29000, 30000, 25000, 14000 }, riichiSticks = 2, phase = "discard",
  })
  g:finishDraw("exhaustive")
  local res = g.state.handResult
  eq(res.next.gameOver, true, "hanchan ends after South 4 dealer rotation"); eq(res.next.reason, "roundEnd", "roundEnd reason")
  check(g:apply(1, { type = "advance" }), "advance into gameEnd")
  eq(g.state.phase, "gameEnd", "phase gameEnd")
  local gr = g.state.gameResult
  eq(gr.ranking[1], 2, "leader seat2"); eq(gr.ranking[2], 1, "second seat1"); eq(gr.scores[2], 32000, "leader gets 2 leftover sticks"); eq(gr.sticksAwarded, 2, "sticks awarded recorded"); eq(g.state.riichiSticks, 0, "sticks cleared at end")
  local sum = 0; for s = 1, 4 do sum = sum + g.state.scores[s] end; eq(sum, 100000, "final scores total 100000")
end
do
  -- planNext branches
  local g = newG({ length = "hanchan", aka = false, kuitan = true, startScore = 25000 })
  setup(g, { roundWind = 0, handNumber = 4, dealerSeat = 4 })
  local n = g:planNext(false)
  eq(n.roundWind, 1, "East4 -> South round"); eq(n.handNumber, 1, "East4 -> hand 1"); eq(n.dealerSeat, 1, "East4 -> dealer seat 1"); eq(n.gameOver, false, "hanchan continues to South")
  setup(g, { roundWind = 1, handNumber = 4, dealerSeat = 4, honba = 2 })
  n = g:planNext(true)
  eq(n.gameOver, false, "South4 renchan continues"); eq(n.roundWind, 1, "renchan same round"); eq(n.handNumber, 4, "renchan same hand number"); eq(n.honba, 3, "renchan honba+1")
  eq(n.dealerSeat, 4, "renchan same dealer")
  n = g:planNext(false)
  eq(n.gameOver, true, "South4 non-renchan ends"); eq(n.reason, "roundEnd", "roundEnd")
  local g2 = newG(RULES)
  setup(g2, { roundWind = 0, handNumber = 4, dealerSeat = 4, scores = { 25000, 25000, 25000, 25000 } })
  n = g2:planNext(false)
  eq(n.gameOver, true, "tonpuusen ends after East 4"); eq(n.reason, "roundEnd", "tonpuusen roundEnd")
  setup(g2, { scores = { -100, 25100, 25000, 25000 } })
  n = g2:planNext(true)
  eq(n.gameOver, true, "negative score triggers tobi"); eq(n.reason, "tobi", "tobi reason")
  setup(g2, { scores = { 0, 25000, 25000, 50000 } })
  n = g2:planNext(true)
  eq(n.gameOver, false, "zero score is not tobi")
end

print("== claims, priority and furiten ==")
do
  -- Atamahane: both seat2 and seat3 can ron on 9p; nearest seat2 wins even after seat3 also calls ron
  local g = newG(RULES)
  local X = cid(18, 4) -- 9p copy4
  local p1 = { X, cid(1,1),cid(1,2),cid(3,1),cid(3,2),cid(5,1),cid(5,2),cid(7,1),cid(7,2),cid(11,1),cid(11,2),cid(28,1),cid(28,2),cid(3,3) }
  local p2 = { cid(1,1),cid(2,1),cid(3,1), cid(4,1),cid(5,1),cid(6,1), cid(7,1),cid(8,1),cid(9,1), cid(16,2),cid(17,2), cid(23,1),cid(23,2) }
  local p3 = { cid(10,1),cid(11,1),cid(12,1), cid(13,3),cid(14,3),cid(15,3), cid(16,3),cid(17,3), cid(19,1),cid(20,1),cid(21,1), cid(2,3),cid(2,4) }
  -- Note p3's 456p uses copies 3 to keep clear of possible p2; its 123p/123s are fine.
  setup(g, { hands = { p1, p2, p3, JUNK13 }, drawnTile = X, liveWall = dummyWall(8) })
  local ok, err = g:apply(1, { type = "discard", tile = X })
  check(ok, "discard 9p applies", err)
  eq(g.state.phase, "claim", "claim phase opened")
  check(hasAction(g:getActions(2), "ron"), "seat2 has ron"); check(hasAction(g:getActions(3), "ron"), "seat3 has ron")
  check(g:apply(2, { type = "ron" }), "seat2 ron accepted")
  eq(g.state.phase, "claim", "still waiting for seat3 response")
  check(g:apply(3, { type = "ron" }), "seat3 ron accepted")
  eq(g.state.phase, "handEnd", "hand ends after all ron responses")
  local res = g.state.handResult
  eq(res.winner, 2, "atamahane: nearest seat2 wins"); eq(res.from, 1, "seat1 pays"); eq(res.scoresAfter[3], 25000, "far ron seat3 not paid"); eq(res.scoresAfter[1], 21100, "discarder pays 3900"); eq(res.scoresAfter[2], 28900, "winner seat2 gets 3900")
  eq(res.han, 3, "seat2 ron 3 han"); eq(res.fu, 30, "seat2 ron 30 fu"); eq(res.method, "ron", "ron method")
  check(hasYaku(res.score, "一气通贯") and hasYaku(res.score, "平和"), "seat2 ron yaku")
end
do
  -- Houtei: ron on the last discard when live wall is empty
  local g = newG(RULES)
  local X = cid(18, 4)
  local p1 = { X, cid(1,1),cid(1,2),cid(3,1),cid(3,2),cid(5,1),cid(5,2),cid(7,1),cid(7,2),cid(11,1),cid(11,2),cid(28,1),cid(28,2),cid(3,3) }
  local p2 = { cid(1,1),cid(2,1),cid(3,1), cid(4,1),cid(5,1),cid(6,1), cid(7,1),cid(8,1),cid(9,1), cid(16,2),cid(17,2), cid(23,1),cid(23,2) }
  setup(g, { hands = { p1, p2, JUNK13, JUNK13 }, drawnTile = X, liveWall = {} })
  check(g:apply(1, { type = "discard", tile = X }), "last discard applies")
  check(g:apply(2, { type = "ron" }), "ron on last discard")
  local res = g.state.handResult
  eq(res.type, "win", "houtei win"); check(hasYaku(res.score, "河底捞鱼"), "houtei yaku"); eq(res.han, 4, "houtei adds 1 han")
end
do
  -- Chi/pon priority: seat2 can chi, seat3 can pon -> pon wins
  local g = newG(RULES)
  local X = cid(5, 4) -- 5m copy4
  local p1 = { X, cid(1,1),cid(1,2),cid(9,1),cid(9,2),cid(10,1),cid(11,1),cid(18,1),cid(28,1),cid(29,1),cid(32,1),cid(33,1),cid(34,1),cid(31,1) }
  local p2 = { cid(3,1),cid(4,1), cid(7,1),cid(9,2),cid(12,1),cid(15,1),cid(17,1),cid(19,1),cid(22,1),cid(25,1),cid(29,1),cid(32,1),cid(34,1) }
  local p3 = { cid(5,1),cid(5,2), cid(1,2),cid(3,2),cid(7,2),cid(9,3),cid(11,2),cid(13,1),cid(19,2),cid(22,2),cid(25,2),cid(30,1),cid(31,2) }
  setup(g, { hands = { p1, p2, p3, JUNK13 }, drawnTile = X, ippatsu = { true, true, true, true } })
  check(g:apply(1, { type = "discard", tile = X }), "discard 5m applies")
  local a2, a3 = g:getActions(2), g:getActions(3)
  check(hasAction(a2, "chi", function(a) return a.seq == 3 or a.seq == 4 or a.seq == 5 end), "next player seat2 can chi")
  check(not hasAction(g:getActions(4), "chi"), "across player seat4 cannot chi")
  check(hasAction(a3, "pon"), "seat3 can pon")
  -- seat2 chi option seq 3 (345m), seat3 pon
  check(g:apply(2, { type = "chi", seq = 3 }), "seat2 chi response")
  eq(g.state.phase, "claim", "still waiting for seat3")
  check(g:apply(3, { type = "pon" }), "seat3 pon response")
  eq(g.state.phase, "discard", "pon resolved to discard phase")
  eq(g.state.turnSeat, 3, "pon caller seat3 takes turn")
  local m = g.state.melds[3][1]
  check(m and m.kind == "pon", "seat3 pon meld recorded"); eq(#m.tiles, 3, "pon has 3 tiles"); eq(g.state.melds[2][1], nil, "chi caller got no meld")
  eq(g.state.ippatsu[1], false, "call clears ippatsu (seat1)"); eq(g.state.ippatsu[2], false, "call clears ippatsu (seat2)"); eq(g.state.anyCall, true, "anyCall set after pon")
  eq(g.state.discards[1][1].called, true, "called discard marked"); eq(#g.state.hands[3], 11, "pon hand count 13-2=11")
  eq(g.state.drawnTile, nil, "pon caller has no drawn tile"); eq(g.state.lastDrawSource, "call", "call turn source")
  check(hasAction(g:getActions(3), "discard"), "pon caller must discard")
end
do
  -- Chi only: seat2 calls chi 345m, takes turn, anyCall, ippatsu cleared
  local g = newG(RULES)
  local X = cid(5, 4)
  local p1 = { X, cid(1,1),cid(1,2),cid(9,1),cid(9,2),cid(10,1),cid(11,1),cid(18,1),cid(28,1),cid(29,1),cid(32,1),cid(33,1),cid(34,1),cid(31,1) }
  local p2 = { cid(3,1),cid(4,1), cid(7,1),cid(9,2),cid(12,1),cid(15,1),cid(17,1),cid(19,1),cid(22,1),cid(25,1),cid(29,1),cid(32,1),cid(34,1) }
  setup(g, { hands = { p1, p2, JUNK13, JUNK13 }, drawnTile = X, ippatsu = { true, true, true, true } })
  check(g:apply(1, { type = "discard", tile = X }), "discard 5m")
  check(g:apply(2, { type = "chi", seq = 3 }), "seat2 chi 345m")
  eq(g.state.phase, "discard", "chi resolves immediately"); eq(g.state.turnSeat, 2, "chi caller takes turn")
  local m = g.state.melds[2][1]
  check(m and m.kind == "chi" and #m.tiles == 3, "chi meld recorded")
  eq(Hand.typeOf(m.tiles[1]), 3, "chi tile1 3m"); eq(Hand.typeOf(m.tiles[2]), 4, "chi tile2 4m"); eq(Hand.typeOf(m.tiles[3]), 5, "chi tile3 5m (called)"); eq(m.tiles[3], X, "called 5m in sequence")
  eq(#g.state.hands[2], 11, "chi hand count 11"); eq(g.state.discards[1][1].called, true, "chi discard marked called")
  eq(g.state.ippatsu[1], false, "chi clears ippatsu")
end
do
  -- Daiminkan: seat2 has three 5m, calls open kan on seat1's 5m; rinshan draw, extra dora, live wall shrinks
  local g = newG(RULES)
  local X = cid(5, 4)
  local p1 = { X, cid(1,1),cid(1,2),cid(9,1),cid(9,2),cid(10,1),cid(11,1),cid(18,1),cid(28,1),cid(29,1),cid(32,1),cid(33,1),cid(34,1),cid(31,1) }
  local p2 = { cid(5,1),cid(5,2),cid(5,3), cid(7,1),cid(9,2),cid(11,1),cid(13,1),cid(17,1),cid(20,1),cid(23,1),cid(25,1),cid(29,1),cid(32,1) }
  setup(g, { hands = { p1, p2, JUNK13, JUNK13 }, drawnTile = X, liveWall = dummyWall(6) })
  check(g:apply(1, { type = "discard", tile = X }), "discard 5m for daiminkan")
  local a2 = g:getActions(2)
  check(hasAction(a2, "pon") and hasAction(a2, "kan"), "seat2 sees pon and kan")
  check(g:apply(2, { type = "kan" }), "daiminkan accepted")
  eq(g.state.phase, "discard", "daiminkan resolves"); eq(g.state.turnSeat, 2, "daiminkan caller turn"); eq(g.state.totalKans, 1, "kan count 1"); eq(g.state.rinshanUsed, 1, "rinshan used 1")
  eq(#g.state.liveWall, 5, "live wall 6 -> 5 on kan"); eq(#g.state.doraIndicators, 2, "dora indicators 2")
  local m = g.state.melds[2][1]
  check(m and m.kind == "minkan" and #m.tiles == 4, "minkan meld recorded with 4 tiles")
  eq(g.state.drawnTile, g.state.deadWall[1], "rinshan tile drawn from dead wall slot 1"); eq(g.state.lastDrawSource, "rinshan", "rinshan draw source")
  eq(#g.state.hands[2], 11, "hand count 13-3+1=11"); eq(g.state.discards[1][1].called, true, "daiminkan discard marked called")
  eq(g.state.anyCall, true, "daiminkan sets anyCall")
end

print("== kan and riichi details ==")
do
  -- Ankan: four 1m; rinshan draw; dora reveal; ippatsu cleared
  local g = newG(RULES)
  local p1 = { cid(1,1), cid(1,2), cid(1,3), cid(1,4), cid(9,1), cid(10,1), cid(12,1), cid(13,1), cid(15,1), cid(18,1), cid(19,1), cid(21,1), cid(24,1), cid(27,1) }
  setup(g, { hands = { p1, JUNK13, JUNK13, JUNK13 }, drawnTile = cid(27,1), liveWall = dummyWall(6), ippatsu = { true, true, false, true } })
  local a = g:getActions(1)
  check(hasAction(a, "ankan", function(x) return x.tile == 1 end), "ankan offered for four 1m")
  check(g:apply(1, { type = "ankan", tile = 1 }), "ankan applies")
  eq(g.state.totalKans, 1, "ankan count"); eq(#g.state.melds[1], 1, "ankan meld exists"); eq(g.state.melds[1][1].kind, "ankan", "ankan kind"); eq(#g.state.melds[1][1].tiles, 4, "ankan 4 tiles")
  eq(g.state.drawnTile, g.state.deadWall[1], "rinshan tile after ankan"); eq(g.state.lastDrawSource, "rinshan", "rinshan source after ankan")
  eq(#g.state.doraIndicators, 2, "dora revealed by ankan"); eq(g.state.ippatsu[1], false, "ankan clears own ippatsu"); eq(g.state.ippatsu[2], false, "ankan clears all ippatsu"); eq(g.state.anyCall, true, "ankan sets anyCall")
  eq(g.state.turnSeat, 1, "ankan keeps turn"); eq(g.state.phase, "discard", "discard phase after ankan")
  eq(#g.state.hands[1], 11, "hand 14-4+1=11 after ankan")
end
do
  -- Kakan robbed (chankan): seat2 in riichi waits on 5p, robs seat1's added kan
  local g = newG(RULES)
  local X = cid(14, 4) -- 5p copy4
  local p1 = { X, cid(1,1),cid(1,2),cid(9,1),cid(9,2),cid(10,1),cid(11,1),cid(18,1),cid(28,1),cid(29,1),cid(32,1) } -- 11 tiles after pon
  local p2 = { cid(1,2),cid(2,2),cid(3,2), cid(4,2),cid(5,2),cid(6,2), cid(7,2),cid(8,2),cid(9,2), cid(15,1),cid(16,1), cid(23,1),cid(23,2) } -- 123m456m789m 67p 55s
  local pon = { kind = "pon", tiles = { cid(14,1), cid(14,2), cid(14,3) }, calledId = cid(14,3), from = 2, t = 14 }
  setup(g, {
    hands = { p1, p2, JUNK13, JUNK13 }, melds = { { pon }, {}, {}, {} }, drawnTile = X, liveWall = dummyWall(8),
    anyCall = true, riichi = { 0, 1, 0, 0 }, ippatsu = { false, true, false, false }, riichiWaits = { nil, { 14, 17 }, nil, nil },
    hasDiscarded = { true, true, false, false }, discards = { { { tile = cid(28, 1), tsumogiri = false, riichi = false, called = false } }, {}, {}, {} },
  })
  local a = g:getActions(1)
  check(hasAction(a, "kakan", function(x) return x.tile == X end), "kakan offered on pon with matching tile")
  check(g:apply(1, { type = "kakan", tile = X }), "kakan declaration starts chankan window")
  eq(g.state.phase, "claim", "chankan claim phase"); eq(g.state.pending.kind, "chankan", "pending kind chankan"); eq(g.state.pending.from, 1, "kakan declarer is from")
  eq(g.state.melds[1][1].kind, "pon", "pon meld unchanged during chankan window"); eq(g.state.ippatsu[2], true, "ippatsu preserved during chankan window")
  local a2 = g:getActions(2)
  check(hasAction(a2, "ron") and not hasAction(a2, "pon"), "seat2 can ron on kakan tile (no pon/chi)")
  check(g:apply(2, { type = "ron" }), "chankan ron applies")
  eq(g.state.phase, "handEnd", "chankan ends hand")
  local res = g.state.handResult
  eq(res.winner, 2, "chankan winner seat2"); eq(res.from, 1, "kakan declarer pays"); eq(res.chankan, true, "chankan flag in result")
  check(hasYaku(res.score, "抢杠") and hasYaku(res.score, "立直") and hasYaku(res.score, "一发") and hasYaku(res.score, "平和"), "chankan + riichi + ippatsu + pinfu yaku")
  eq(res.han, 6, "chankan hand 6 han"); eq(res.limit, "跳满", "chankan hand haneman"); eq(g.state.totalKans, 0, "robbed kan does not count as completed kan")
end
do
  -- Kakan not robbed: completes, reveals dora, rinshan draw
  local g = newG(RULES)
  local X = cid(14, 4)
  local p1 = { X, cid(1,1),cid(1,2),cid(9,1),cid(9,2),cid(10,1),cid(11,1),cid(18,1),cid(28,1),cid(29,1),cid(32,1) }
  local p2 = JUNK13
  local pon = { kind = "pon", tiles = { cid(14,1), cid(14,2), cid(14,3) }, calledId = cid(14,3), from = 2, t = 14 }
  setup(g, { hands = { p1, p2, JUNK13, JUNK13 }, melds = { { pon }, {}, {}, {} }, drawnTile = X, liveWall = dummyWall(6), anyCall = true })
  check(g:apply(1, { type = "kakan", tile = X }), "unrobbed kakan applies")
  eq(g.state.phase, "discard", "kakan resolves to own discard"); eq(g.state.turnSeat, 1, "kakan declarer keeps turn")
  local m = g.state.melds[1][1]
  check(m.kind == "kakan" and #m.tiles == 4, "kakan meld has 4 tiles"); eq(g.state.totalKans, 1, "kakan completes kan count"); eq(#g.state.doraIndicators, 2, "kakan reveals dora")
  eq(g.state.drawnTile, g.state.deadWall[1], "rinshan tile after kakan"); eq(g.state.lastDrawSource, "rinshan", "rinshan source after kakan"); eq(#g.state.liveWall, 5, "live wall reduced by 1")
end
do
  -- Riichi declaration: double riichi on first discard, 1000 stick, locked hand on next turn, ippatsu until next discard
  local g = newG(RULES)
  local X = cid(28, 1) -- East drawn
  local p1 = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{11},{12},{23,2}})
  table.insert(p1, X)
  setup(g, { hands = { p1, JUNK13, JUNK13, JUNK13 }, drawnTile = X, liveWall = dummyWall(8), scores = { 25000, 25000, 25000, 25000 } })
  local a = g:getActions(1)
  check(hasAction(a, "riichi", function(x) return x.tile == X end), "riichi offered on tenpai discard")
  check(g:apply(1, { type = "riichi", tile = X }), "riichi declaration applies")
  local st = g.state
  eq(st.scores[1], 24000, "riichi deducts 1000"); eq(st.riichiSticks, 1, "riichi stick on table"); eq(st.riichi[1], 2, "first uninterrupted discard is double riichi"); eq(st.ippatsu[1], true, "ippatsu set on declaration")
  eq(st.riichiWaits[1][1], 10, "riichi waits 1p"); eq(st.riichiWaits[1][2], 13, "riichi waits 4p"); eq(st.discards[1][1].riichi, true, "riichi discard flagged"); eq(st.hands[1][1] ~= nil, true, "riichi hand remains")
  eq(st.phase, "discard", "next player draws after riichi discard"); eq(st.turnSeat, 2, "seat2 to draw")
  -- put a known non-winning tile on top for seat1's next draw
  st.liveWall[#st.liveWall] = cid(29, 4) -- South
  g:nextTurnDraw(1)
  eq(st.turnSeat, 1, "seat1 draws next"); local drawn = st.drawnTile
  eq(drawn, cid(29, 4), "seat1 drew South")
  local locked = g:getActions(1)
  local discards, riichis, tsumos, ankans = 0, 0, 0, 0
  for _, x in ipairs(locked) do
    if x.type == "discard" then discards = discards + 1; eq(x.tile, drawn, "only drawn tile can be discarded in riichi") end
    if x.type == "riichi" then riichis = riichis + 1 end
    if x.type == "tsumo" then tsumos = tsumos + 1 end
    if x.type == "ankan" then ankans = ankans + 1 end
  end
  eq(discards, 1, "riichi hand has exactly one discard option"); eq(riichis, 0, "cannot riichi twice"); eq(tsumos, 0, "no tsumo on non-winning draw")
  eq(st.ippatsu[1], true, "ippatsu still active before own next discard")
  check(g:apply(1, { type = "discard", tile = drawn }), "riichi tsumogiri applies")
  eq(st.ippatsu[1], false, "ippatsu expires after own next discard"); eq(st.riichi[1], 2, "riichi remains after discard")
end
do
  -- Riichi declaration discard was called: the riichi player's next discard
  -- also carries the sideways marker; later discards return to normal.
  local g = newG(RULES)
  local X = cid(28, 1) -- East discarded for riichi
  local p1 = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{11},{12},{23,2}}); table.insert(p1, X)
  -- Seat2 holds two copies of East so it can pon the riichi declaration tile.
  local p2 = { cid(1,1), cid(4,1), cid(7,1), cid(10,1), cid(13,1), cid(16,1), cid(19,1), cid(22,1), cid(25,1), cid(28,2), cid(28,3), cid(32,1), cid(33,1) }
  setup(g, { hands = { p1, p2, JUNK13, JUNK13 }, drawnTile = X, liveWall = dummyWall(8), scores = { 25000, 25000, 25000, 25000 } })
  check(g:apply(1, { type = "riichi", tile = X }), "carry test: seat1 riichi applies")
  local st = g.state
  local decl = st.discards[1][#st.discards[1]]
  check(decl.riichi == true and decl.riichiCarry ~= true, "carry test: declaration tile is riichi, not carry")
  check(st.pending ~= nil and st.pending.from == 1, "carry test: declaration opens a claim window")
  check(g:apply(2, { type = "pon" }), "carry test: seat2 pons the riichi declaration tile")
  check(decl.called == true and decl.riichi == true, "carry test: called declaration keeps riichi flag and called=true")
  check(st.melds[2][1] and st.melds[2][1].kind == "pon", "carry test: seat2 pon meld built")

  -- Seat1's next discard (after the call) is sideways/carry.
  local nextTile = cid(29, 2) -- South copy2 (not held by seat1, no claim possible)
  table.insert(st.hands[1], nextTile)
  st.turnSeat = 1; st.phase = "discard"; st.drawnTile = nextTile
  check(g:doDiscard(1, nextTile), "carry test: riichi player's next discard applies")
  local carry = st.discards[1][#st.discards[1]]
  eq(carry.riichi, false, "carry test: next discard is not a second declaration")
  eq(carry.riichiCarry, true, "carry test: next discard is flagged sideways after called declaration")

  -- The discard after that is normal again (only one carry step, even if the
  -- carry discard itself is later called).
  carry.called = true
  local thirdTile = cid(29, 3)
  table.insert(st.hands[1], thirdTile)
  st.turnSeat = 1; st.phase = "discard"; st.drawnTile = thirdTile
  check(g:doDiscard(1, thirdTile), "carry test: subsequent discard applies")
  local third = st.discards[1][#st.discards[1]]
  eq(third.riichi, false, "carry test: third discard is not a declaration")
  eq(third.riichiCarry, false, "carry test: third discard is not sideways")

  -- A riichi declaration that is NOT called does not mark the next discard.
  local g2 = newG(RULES)
  local p1b = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{11},{12},{23,2}}); table.insert(p1b, X)
  setup(g2, { hands = { p1b, JUNK13, JUNK13, JUNK13 }, drawnTile = X, liveWall = dummyWall(8), scores = { 25000, 25000, 25000, 25000 } })
  check(g2:apply(1, { type = "riichi", tile = X }), "carry test: uncalled riichi applies")
  local st2 = g2.state
  check(st2.discards[1][#st2.discards[1]].called == false, "carry test: uncalled declaration stays in river")
  local next2 = cid(29, 2)
  table.insert(st2.hands[1], next2)
  st2.turnSeat = 1; st2.phase = "discard"; st2.drawnTile = next2
  check(g2:doDiscard(1, next2), "carry test: discard after uncalled riichi applies")
  local after2 = st2.discards[1][#st2.discards[1]]
  eq(after2.riichiCarry, false, "carry test: next discard stays normal when declaration was not called")
end
do
  -- Riichi restrictions: need >=1000 points and >=4 tiles in live wall
  local g = newG(RULES)
  local X = cid(28, 1)
  local p1 = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{11},{12},{23,2}}); table.insert(p1, X)
  setup(g, { hands = { p1, JUNK13, JUNK13, JUNK13 }, drawnTile = X, liveWall = dummyWall(8), scores = { 500, 25000, 25000, 30000 } })
  check(not hasAction(g:getActions(1), "riichi"), "no riichi with less than 1000 points")
  setup(g, { hands = { p1, JUNK13, JUNK13, JUNK13 }, drawnTile = X, liveWall = dummyWall(3), scores = { 25000, 25000, 25000, 25000 } })
  check(not hasAction(g:getActions(1), "riichi"), "no riichi with fewer than 4 tiles in live wall")
  -- after a call, the same first discard is only a normal riichi
  setup(g, { hands = { p1, JUNK13, JUNK13, JUNK13 }, drawnTile = X, liveWall = dummyWall(8), scores = { 25000, 25000, 25000, 25000 } })
  check(g:apply(1, { type = "riichi", tile = X }), "riichi after call applies")
  eq(g.state.riichi[1], 2, "first-discard double riichi")
  setup(g, { hands = { p1, JUNK13, JUNK13, JUNK13 }, drawnTile = X, liveWall = dummyWall(8), scores = { 25000, 25000, 25000, 25000 }, anyCall = true })
  check(g:apply(1, { type = "riichi", tile = X }), "riichi after anyCall applies")
  eq(g.state.riichi[1], 1, "riichi after a call is single")
  setup(g, { hands = { p1, JUNK13, JUNK13, JUNK13 }, drawnTile = X, liveWall = dummyWall(8), scores = { 25000, 25000, 25000, 25000 }, hasDiscarded = { true, false, false, false } })
  check(g:apply(1, { type = "riichi", tile = X }), "riichi on later discard applies")
  eq(g.state.riichi[1], 1, "later first riichi is single")
end
do
  -- Riichi ankan is allowed when the drawn fourth tile does not change waits
  local g = newG(RULES)
  local p1 = { cid(1,1),cid(1,2),cid(1,3),cid(1,4), cid(2,1),cid(3,1),cid(4,1), cid(5,1),cid(6,1),cid(7,1), cid(16,1),cid(17,1),cid(18,1), cid(23,1) }
  setup(g, {
    hands = { p1, JUNK13, JUNK13, JUNK13 }, drawnTile = cid(1,4), liveWall = dummyWall(8), anyCall = true,
    riichi = { 1, 0, 0, 0 }, hasDiscarded = { true, false, false, false }, riichiWaits = { { 23 }, nil, nil, nil }, ippatsu = { true, false, false, false },
  })
  local a = g:getActions(1)
  check(hasAction(a, "ankan", function(x) return x.tile == 1 end), "riichi ankan offered when waits unchanged")
  check(not hasAction(a, "riichi"), "already riichi")
  check(g:apply(1, { type = "ankan", tile = 1 }), "riichi ankan applies")
  eq(g.state.riichi[1], 1, "riichi persists through ankan"); eq(g.state.ippatsu[1], false, "ankan breaks ippatsu even in riichi"); eq(g.state.totalKans, 1, "riichi ankan counts")
end
do
  -- Furiten: own discard wait blocks ron on every wait; passing while riichi is permanent; temporary furiten blocks ron until next draw
  local g = newG(RULES)
  local waitHand = { cid(1,1),cid(2,1),cid(3,1), cid(4,1),cid(5,1),cid(6,1), cid(7,1),cid(8,1),cid(9,1), cid(16,2),cid(17,2), cid(23,1),cid(23,2) }
  setup(g, { hands = { JUNK13, waitHand, JUNK13, JUNK13 }, liveWall = dummyWall(8) })
  check(g:canRon(2, cid(18, 4), false) ~= nil, "seat2 can ron 9p without furiten")
  g.state.discards[2] = { { tile = cid(15, 1), tsumogiri = false, riichi = false, called = false } } -- discarded 6p, also a wait
  eq(g:canRon(2, cid(18, 4), false), nil, "discard furiten blocks ron on 9p after discarding 6p")
  g.state.discards[2] = { { tile = cid(15, 1), tsumogiri = false, riichi = false, called = true } }
  eq(g:canRon(2, cid(18, 4), false), nil, "called discard still counts for furiten")
  g.state.discards[2] = { { tile = cid(28, 1), tsumogiri = false, riichi = false, called = false } }
  check(g:canRon(2, cid(18, 4), false) ~= nil, "unrelated own discard does not cause furiten")
  g.state.discards[2] = {}
  g.state.tempFuriten[2] = true
  eq(g:canRon(2, cid(18, 4), false), nil, "temporary furiten blocks ron")
  g.state.tempFuriten[2] = false
  g.state.permFuriten[2] = true
  eq(g:canRon(2, cid(18, 4), false), nil, "permanent furiten blocks ron")
end
do
  -- Passing a ron while riichi makes furiten permanent; temporary furiten clears at next draw
  local g = newG(RULES)
  local X = cid(18, 4)
  local p1 = { X, cid(1,1),cid(1,2),cid(3,1),cid(3,2),cid(5,1),cid(5,2),cid(7,1),cid(7,2),cid(11,1),cid(11,2),cid(28,1),cid(28,2),cid(3,3) }
  local p2 = { cid(1,1),cid(2,1),cid(3,1), cid(4,1),cid(5,1),cid(6,1), cid(7,1),cid(8,1),cid(9,1), cid(16,2),cid(17,2), cid(23,1),cid(23,2) }
  setup(g, { hands = { p1, p2, JUNK13, JUNK13 }, drawnTile = X, liveWall = dummyWall(8), riichi = { 0, 1, 0, 0 }, anyCall = true })
  check(g:apply(1, { type = "discard", tile = X }), "discard 9p to riichi player")
  check(hasAction(g:getActions(2), "ron"), "riichi seat2 has ron")
  check(g:apply(2, { type = "pass" }), "seat2 passes ron")
  eq(g.state.phase, "discard", "no other claims -> next turn"); eq(g.state.turnSeat, 2, "next seat draws")
  eq(g.state.tempFuriten[2], false, "temporary furiten cleared by draw"); eq(g.state.permFuriten[2], true, "permanent furiten remains after riichi pass")
  eq(g:canRon(2, cid(18, 4), false), nil, "riichi pass furiten blocks future ron")
  -- Non-riichi pass: temporary furiten only
  local g2 = newG(RULES)
  setup(g2, { hands = { p1, p2, JUNK13, JUNK13 }, drawnTile = X, liveWall = dummyWall(8) })
  check(g2:apply(1, { type = "discard", tile = X }), "discard 9p")
  check(g2:apply(2, { type = "pass" }), "seat2 passes ron")
  eq(g2.state.tempFuriten[2], false, "next seat drew -> temp furiten cleared"); eq(g2.state.permFuriten[2], false, "no permanent furiten without riichi")
end

print("== haitei, rinshan, first-turn yakuman ==")
do
  -- Haitei tsumo: last live tile drawn by seat2, no calls but seat2 already discarded so no chiihou
  local g = newG(RULES)
  local winTile = cid(13, 1) -- 4p
  setup(g, {
    hands = { JUNK13, BASE13, JUNK13, JUNK13 }, dealerSeat = 1, liveWall = { winTile }, drawnTile = nil, lastDrawSource = "normal",
    hasDiscarded = { true, true, false, false }, anyCall = true, -- suppress chiihou
  })
  g:nextTurnDraw(2)
  eq(g.state.turnSeat, 2, "seat2 turn"); eq(g.state.drawnTile, winTile, "drew last live tile"); eq(g.state.isHaitei, true, "haitei flag"); eq(#g.state.liveWall, 0, "wall empty")
  local acts = g:getActions(2)
  check(hasAction(acts, "tsumo"), "haitei winning draw offers tsumo")
  check(g:apply(2, { type = "tsumo" }), "haitei tsumo applies")
  local res = g.state.handResult
  check(hasYaku(res.score, "海底摸月"), "haitei yaku present"); check(hasYaku(res.score, "门前清自摸和") and hasYaku(res.score, "平和") and hasYaku(res.score, "一气通贯"), "haitei hand other yaku")
  eq(res.han, 5, "haitei tsumo han 5 (mangan)"); eq(res.fu, 20, "haitei pinfu tsumo fu 20"); eq(res.limit, "满贯", "haitei + tsumo + pinfu + ittsu mangan")
end
do
  -- Chiihou: nondealer wins on first draw before any discard/call
  local g = newG(RULES)
  local winTile = cid(13, 1)
  setup(g, {
    hands = { JUNK13, BASE13, JUNK13, JUNK13 }, dealerSeat = 1, liveWall = { winTile }, drawnTile = nil, lastDrawSource = "normal",
    hasDiscarded = { true, false, false, false }, anyCall = false,
  })
  g:nextTurnDraw(2)
  check(g:apply(2, { type = "tsumo" }), "chiihou tsumo applies")
  local res = g.state.handResult
  eq(res.yakuman, 1, "chiihou yakuman count"); check(hasYaku(res.score, "地和"), "chiihou yaku"); eq(res.base, 8000, "chiihou base"); eq(res.payment.pays[1], 16000, "chiihou dealer pays 16000")
end
do
  -- Rinshan kaihou after ankan: hand 1111m 234m 567m 789p 5s, rinshan draw is 5s (copy2)
  local g = newG(RULES)
  local p1 = { cid(1,1),cid(1,2),cid(1,3),cid(1,4), cid(2,1),cid(3,1),cid(4,1), cid(5,2),cid(6,2),cid(7,2), cid(16,1),cid(17,1),cid(18,1), cid(23,1) }
  setup(g, {
    hands = { p1, JUNK13, JUNK13, JUNK13 }, dealerSeat = 2, drawnTile = cid(23,1), liveWall = dummyWall(5),
    rinshan = cid(23,2), lastDrawSource = "normal",
  })
  local a = g:getActions(1)
  check(hasAction(a, "ankan", function(x) return x.tile == 1 end), "ankan before rinshan win")
  check(g:apply(1, { type = "ankan", tile = 1 }), "ankan for rinshan win applies")
  eq(g.state.drawnTile, cid(23, 2), "rinshan tile 5s copy2 drawn"); eq(g.state.isHaitei, false, "rinshan not haitei")
  local a2 = g:getActions(1)
  check(hasAction(a2, "tsumo"), "rinshan tile completes hand -> tsumo offered")
  check(g:apply(1, { type = "tsumo" }), "rinshan tsumo applies")
  local res = g.state.handResult
  check(hasYaku(res.score, "岭上开花") and hasYaku(res.score, "门前清自摸和"), "rinshan + menzen tsumo yaku")
  check(not hasYaku(res.score, "海底摸月"), "rinshan win is not haitei"); eq(res.yakuman, 0, "rinshan hand not yakuman")
  eq(res.han, 2, "rinshan + menzen tsumo = 2 han"); eq(res.score.fu, 60, "rinshan fu 60 (base20+tsumo2+terminal ankan32+tanki2=56 -> 60)")
end

print("== wall / dead wall accounting ==")
do
  -- Kan dora indicators use dead wall slots 7, 9, 11, 13; ura slots 6, 8, 10, 12, 14: test by inspecting kanTransition directly on a fresh state
  local g = newG(RULES)
  setup(g, { hands = { JUNK14, JUNK13, JUNK13, JUNK13 }, drawnTile = cid(31, 1), liveWall = dummyWall(10) })
  local dead = {}
  for i = 1, 14 do dead[i] = cid(30, (i - 1) % 4 + 1).."" end
  -- use numeric distinct ids for indices (can be arbitrary physical ids; just checking which slot is read)
  for i = 1, 14 do dead[i] = cid(28, (i - 1) % 4 + 1) end -- all East copies, 14 slots
  g.state.deadWall = dead
  g.state.doraIndicators = { dead[5] }
  for k = 1, 4 do g:kanTransition(1) end
  eq(g.state.totalKans, 4, "four kans counted"); eq(#g.state.doraIndicators, 5, "five dora indicators after four kans")
  eq(g.state.doraIndicators[2], dead[7], "kan #1 reveals dead[7]"); eq(g.state.doraIndicators[3], dead[9], "kan #2 reveals dead[9]"); eq(g.state.doraIndicators[4], dead[11], "kan #3 reveals dead[11]"); eq(g.state.doraIndicators[5], dead[13], "kan #4 reveals dead[13]")
  eq(g.state.rinshanUsed, 4, "four rinshan tiles used")
end

print("== first-hand dealer is random (not fixed to host / seat 1) ==")
do
  local counts = { 0, 0, 0, 0 }
  for seed = 1, 400 do
    local g = Game.new(seed, { "P1", "P2", "P3", "P4" }, RULES)
    local st = g.state
    local d = st.dealerSeat
    check(d >= 1 and d <= 4, "dealerSeat in 1..4", d)
    counts[d] = (counts[d] or 0) + 1
    check(st.turnSeat == d, "first turn belongs to the dealer", seed .. ":" .. tostring(d) .. " vs " .. tostring(st.turnSeat))
    check(#st.hands[d] == 14, "dealer starts with 14 tiles", #st.hands[d])
    for s = 1, 4 do
      if s ~= d then check(#st.hands[s] == 13, "non-dealer starts with 13 tiles", s .. ":" .. #st.hands[s]) end
    end
    local g2 = Game.new(seed, { "P1", "P2", "P3", "P4" }, RULES)
    check(g2.state.dealerSeat == d, "random dealer is deterministic from the seed", seed)
    for s = 1, 4 do
      check(table.concat(g2.state.hands[s], ",") == table.concat(st.hands[s], ","), "deal remains deterministic from the seed", seed .. ":" .. s)
    end
  end
  for d = 1, 4 do check(counts[d] > 0, "some seeds make seat " .. d .. " the dealer", counts[d]) end
  check(counts[1] < 300, "dealer is not fixed to seat 1 (host)", counts[1])
  for d = 1, 4 do check(counts[d] > 50, "dealer random spread is broad for seat " .. d, counts[d]) end
  print("  dealer distribution over 400 seeds:", counts[1], counts[2], counts[3], counts[4])
end

print("== online discard pause phase: random delay is resolved by host 'resolve' ==")
do
  local prules = { length = "tonpuusen", aka = false, kuitan = true, startScore = 25000, discardPause = true }
  local g = newG(prules)
  check(g.state.rules.discardPause == true, "rules preserve discardPause flag")
  check(newG(RULES).state.rules.discardPause == false, "discardPause defaults off for offline games")
  setup(g, { phase = "discard", turnSeat = 1, drawnTile = cid(6, 1), hands = { JUNK14, JUNK13, JUNK13, JUNK13 } })
  local ok, err = g:apply(1, { type = "discard", tile = cid(1, 1) })
  check(ok, "discard enters pause phase", err)
  eq(g.state.phase, "discardPause", "online discard pauses before resolving")
  eq(g.state.pending, nil, "claim window not revealed during pause")
  eq(#g.state.discards[1], 1, "discarded tile is already public in the river")
  check(g.state.discardPause ~= nil and g.state.discardPause.from == 1 and g.state.discardPause.tile == cid(1, 1), "pause remembers discarder and tile")
  eq(#g:getActions(1), 0, "discarder has no actions during pause")
  eq(#g:getActions(2), 0, "next player cannot draw or act during pause")
  check(not g:apply(2, { type = "resolve" }), "wrong seat cannot resolve the pause")
  check(not g:apply(2, { type = "discard", tile = cid(4, 1) }), "normal action is illegal during pause")
  local ok2 = g:apply(1, { type = "resolve" })
  check(ok2, "discarder seat applies resolve")
  eq(g.state.phase, "discard", "no-claim pause resolves into next player's draw")
  eq(g.state.turnSeat, 2, "next player draws after pause")
  eq(#g.state.hands[2], 14, "next player has drawn their 14th tile")
  eq(g.state.discardPause, nil, "pause cleared after resolve")

  local g2 = newG(prules)
  local h2 = Util.arrayCopy(JUNK13); h2[1] = cid(5, 1); h2[2] = cid(5, 2); Hand.sortHand(h2)
  local h4 = Util.arrayCopy(JUNK13); h4[#h4 + 1] = cid(5, 3); Hand.sortHand(h4)
  setup(g2, { phase = "discard", turnSeat = 4, drawnTile = cid(5, 3), hands = { JUNK13, h2, JUNK13, h4 } })
  local okc = g2:apply(4, { type = "discard", tile = cid(5, 3) })
  check(okc, "claimable discard enters pause")
  eq(g2.state.phase, "discardPause", "claimable discard stays private during pause")
  eq(g2.state.pending, nil, "pending claims not created before reveal")
  eq(#g2:getActions(2), 0, "claimer has no action before pause resolves")
  check(g2.state.discardPause.waiting and #g2.state.discardPause.waiting == 1 and g2.state.discardPause.actions[2] ~= nil, "pause holds claim candidates privately")
  local okr = g2:apply(4, { type = "resolve" })
  check(okr, "discarder resolves pause into claim window")
  eq(g2.state.phase, "claim", "claim window opens only after pause")
  check(g2.state.pending ~= nil and g2.state.pending.from == 4 and g2.state.pending.tile == cid(5, 3), "claim pending matches the discarded tile")
  local acts = g2:getActions(2)
  local canPon = false
  for i = 1, #acts do if acts[i].type == "pon" then canPon = true end end
  check(canPon, "seat2 can pon after reveal")
end


print("== abortive draws: kyuushu kyuuhai / suufon renda / suucha riichi / suukaikan ==")
do
  -- 九种九牌 (nine terminals/honors): first uninterrupted 14-tile hand with 9+ distinct types.
  local KT14 = hand({{1},{9},{10},{18},{19},{27},{28},{29},{30},{31},{32},{33},{34},{2}})
  local K8 = hand({{1},{9},{10},{18},{19},{27},{28},{29},{2},{3},{4},{5},{6},{7}})
  local g = newG(RULES)
  setup(g, { hands = { KT14, JUNK13, JUNK13, JUNK13 }, drawnTile = cid(2, 1), scores = { 24000, 26000, 26000, 24000 }, riichiSticks = 2, liveWall = dummyWall(8) })
  check(hasAction(g:getActions(1), "kyuushu"), "dealer with 9+ terminal/honor types can declare kyuushu kyuuhai")
  local beforeScores = Util.arrayCopy(g.state.scores)
  local ok, err = g:apply(1, { type = "kyuushu" })
  check(ok, "kyuushu action applies", err)
  local res = g.state.handResult
  eq(res.type, "draw", "kyuushu is a draw"); eq(res.reason, "kyuushu", "kyuushu reason"); eq(res.abortive, true, "kyuushu abortive flag")
  eq(#res.tenpaiList, 0, "abortive draw reveals no tenpai list"); eq(res.deltas[1], 0, "kyuushu no noten payment seat1"); eq(res.deltas[2], 0, "kyuushu no noten payment seat2")
  check(table.concat(res.scoresAfter, ",") == table.concat(beforeScores, ","), "kyuushu leaves scores unchanged")
  eq(res.riichiSticks, 2, "kyuushu keeps riichi sticks on table"); eq(res.next.honba, 1, "kyuushu honba +1"); eq(res.next.dealerSeat, 1, "kyuushu dealer stays"); eq(res.next.handNumber, 1, "kyuushu repeats hand number")
  check(g:apply(1, { type = "advance" }), "advance after kyuushu works"); eq(g.state.handSerial, 2, "kyuushu advance starts next hand"); eq(g.state.honba, 1, "honba carries to next hand after abortive draw")
  -- Non-dealer first draw can also declare; riichi sticks persist on table.
  local g2 = newG(RULES); setup(g2, { turnSeat = 2, dealerSeat = 1, hands = { JUNK13, KT14, JUNK13, JUNK13 }, drawnTile = cid(2, 1), hasDiscarded = { true, false, false, false }, riichiSticks = 1, liveWall = dummyWall(8) })
  check(hasAction(g2:getActions(2), "kyuushu") and g2:apply(2, { type = "kyuushu" }), "non-dealer first draw can declare kyuushu")
  eq(g2.state.handResult.next.dealerSeat, 1, "non-dealer abortive draw does not rotate dealer"); eq(g2.state.handResult.next.gameOver, false, "kyuushu not game over"); eq(g2.state.riichiSticks, 1, "riichi stick kept after non-dealer abortive draw")
  -- Negative conditions: fewer than 9 types, after own discard, or after any call.
  local g3 = newG(RULES); setup(g3, { hands = { K8, JUNK13, JUNK13, JUNK13 }, drawnTile = cid(2, 1) })
  check(not hasAction(g3:getActions(1), "kyuushu") and not g3:apply(1, { type = "kyuushu" }), "8 terminal/honor types is not kyuushu")
  setup(g3, { hands = { KT14, JUNK13, JUNK13, JUNK13 }, drawnTile = cid(2, 1), hasDiscarded = { true, false, false, false } })
  check(not hasAction(g3:getActions(1), "kyuushu"), "kyuushu unavailable after own first discard")
  setup(g3, { hands = { KT14, JUNK13, JUNK13, JUNK13 }, drawnTile = cid(2, 1), anyCall = true })
  check(not hasAction(g3:getActions(1), "kyuushu"), "kyuushu unavailable after any call")
  setup(g3, { turnSeat = 2, hands = { KT14, JUNK13, JUNK13, JUNK13 }, drawnTile = cid(2, 1) })
  check(not hasAction(g3:getActions(1), "kyuushu"), "kyuushu unavailable when it is not your turn")

  -- 四风连打: all four first discards are the same wind with no call.
  local WBASE = hand({{2},{4},{7},{10},{13},{16},{19},{22},{25},{30},{32},{33},{28}})
  local W14 = hand({{2},{4},{7},{10},{13},{16},{19},{22},{25},{30},{32},{33},{3},{28}})
  local function eastCopy(base, copy)
    local out = Util.arrayCopy(base)
    for i = 1, #out do if Hand.typeOf(out[i]) == 28 then out[i] = cid(28, copy) end end
    return out
  end
  local function playFourWinds(lastType)
    local wg = newG(RULES)
    setup(wg, { turnSeat = 1, dealerSeat = 1, hands = { eastCopy(W14, 1), eastCopy(WBASE, 2), eastCopy(WBASE, 3), eastCopy(WBASE, 4) }, drawnTile = cid(28, 1), liveWall = dummyWall(8), scores = { 25000, 25000, 25000, 25000 } })
    local okAll = true
    for s = 1, 4 do
      local tile = cid(28, s)
      if s == 4 and lastType ~= 28 then
        tile = cid(lastType, 1)
        local h = wg.state.hands[4]
        for i = 1, #h do if Hand.typeOf(h[i]) == 28 then h[i] = tile; break end end
        Hand.sortHand(h)
      end
      local okd = wg:apply(s, { type = "discard", tile = tile })
      if not okd then okAll = false; break end
    end
    return wg, okAll
  end
  local fw, fwok = playFourWinds(28)
  check(fwok, "four first-wind discards play through")
  check(fw.state.handResult and fw.state.handResult.type == "draw" and fw.state.handResult.reason == "suufon_renda" and fw.state.handResult.abortive == true, "four identical first wind discards abort as suufon renda")
  eq(fw.state.handResult.next.honba, 1, "suufon renda honba +1"); eq(fw.state.handResult.next.dealerSeat, 1, "suufon renda dealer stays"); eq(fw.state.handResult.deltas[1], 0, "suufon renda no payment")
  local fwdiff, fwdiffok = playFourWinds(29)
  check(fwdiffok, "different fourth wind discard is legal")
  check(fwdiff.state.handResult == nil and fwdiff.state.phase == "discard" and fwdiff.state.turnSeat == 1, "different fourth wind does not abort; play continues")
  local fwcall = newG(RULES)
  setup(fwcall, { hands = { JUNK13, JUNK13, JUNK13, JUNK13 }, anyCall = true, discards = { { { tile = cid(28, 1), tsumogiri = true, riichi = false, called = false } }, { { tile = cid(28, 2), tsumogiri = true, riichi = false, called = false } }, { { tile = cid(28, 3), tsumogiri = true, riichi = false, called = false } }, { { tile = cid(28, 4), tsumogiri = true, riichi = false, called = false } } } })
  check(not fwcall:isSuufonRenda(), "suufon renda blocked after any call")
  local fwokState = newG(RULES)
  setup(fwokState, { hands = { JUNK13, JUNK13, JUNK13, JUNK13 }, anyCall = false, discards = { { { tile = cid(28, 1), tsumogiri = true, riichi = false, called = false } }, { { tile = cid(28, 2), tsumogiri = true, riichi = false, called = false } }, { { tile = cid(28, 3), tsumogiri = true, riichi = false, called = false } }, { { tile = cid(28, 4), tsumogiri = true, riichi = false, called = false } } } })
  check(fwokState:isSuufonRenda(), "isSuufonRenda recognizes four matching wind first discards")

  -- 四家立直: fourth accepted riichi with no claim aborts; riichi sticks remain.
  local g4 = newG(RULES)
  setup(g4, { phase = "claim", hands = { JUNK13, JUNK13, JUNK13, JUNK13 }, riichi = { 1, 2, 1, 1 }, riichiSticks = 4, scores = { 24000, 25000, 25000, 25000 }, honba = 1, hasDiscarded = { true, true, true, true } })
  g4:afterNoClaim(4)
  res = g4.state.handResult
  check(res and res.type == "draw" and res.reason == "suucha_riichi" and res.abortive == true, "four accepted riichi abort as suucha riichi")
  eq(res.riichiSticks, 4, "four riichi sticks remain on table after suucha riichi"); eq(res.deltas[1], 0, "suucha riichi no payments"); eq(res.next.honba, 2, "suucha riichi honba +1"); eq(res.next.dealerSeat, 1, "suucha riichi dealer stays")
  local g4b = newG(RULES)
  setup(g4b, { phase = "claim", hands = { JUNK13, JUNK13, JUNK13, JUNK13 }, riichi = { 1, 1, 1, 0 }, riichiSticks = 3, hasDiscarded = { true, true, true, false }, liveWall = dummyWall(8) })
  g4b:afterNoClaim(4)
  check(g4b.state.handResult == nil and g4b.state.phase == "discard" and g4b.state.turnSeat == 1, "only three riichi does not abort; play continues")

  -- 四杠散了 helpers: four winds/white kans across separate players, or four by one player.
  local function kanGameMulti()
    local kg = newG(RULES)
    setup(kg, { hands = { hand({{28,4},{2},{3},{5}}), hand({{29,4},{6},{7},{8}}), hand({{30,4},{11},{12},{14}}), hand({{32,4},{15},{17},{18}}) }, drawnTile = nil, liveWall = dummyWall(9) })
    check(kg:doAnkan(1, 28), "kan 1 applies"); check(kg:doAnkan(2, 29), "kan 2 applies"); check(kg:doAnkan(3, 30), "kan 3 applies"); check(kg:doAnkan(4, 32), "kan 4 applies")
    return kg
  end
  local kg = kanGameMulti()
  eq(kg.state.totalKans, 4, "four kans recorded"); eq(kg.state.kanSeats[1], 1, "seat1 has one kan"); eq(kg.state.kanSeats[2], 1, "seat2 has one kan"); eq(kg.state.kanSeats[3], 1, "seat3 has one kan"); eq(kg.state.kanSeats[4], 1, "seat4 has one kan")
  eq(kg.state.suukaikanPending, true, "fourth kan by multiple players sets four-kan abort pending"); eq(kg.state.turnSeat, 4, "fourth kan caller takes rinshan turn"); eq(kg.state.doraIndicators[#kg.state.doraIndicators], kg.state.deadWall[13], "fourth kan reveals its dora indicator")
  -- On the fourth-kan rinshan discard only ron is allowed, never pon/chi/kan, even with a pair.
  kg.state.hands[2] = hand({{15,2},{2},{3}})
  local ca, cw = kg:buildDiscardClaims(4, cid(15, 1))
  check(ca[2] == nil, "four-kan pending discard suppresses pon/chi/kan claims")
  check(kg:apply(4, { type = "discard", tile = cid(15, 1) }), "fourth kan rinshan discard applies")
  res = kg.state.handResult
  check(res and res.type == "draw" and res.reason == "suukaikan" and res.abortive == true, "no ron on fourth-kan rinshan discard triggers suukaikan abort")
  eq(res.deltas[1], 0, "suukaikan no payment seat1"); eq(res.next.honba, 1, "suukaikan honba +1"); eq(res.next.dealerSeat, 1, "suukaikan dealer stays"); eq(#res.tenpaiList, 0, "suukaikan no tenpai payments")
  -- A ron on the fourth-kan rinshan discard takes precedence over the abort.
  local kgRon = kanGameMulti()
  kgRon.state.hands[1] = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{23}}) -- 123m456m789m + 5s (ittsu wait; ankan East from earlier)
  kgRon.state.hands[4] = hand({{23,2},{2},{4},{6}}) -- discard 5s to seat1
  kgRon.state.tempFuriten = { false, false, false, false }; kgRon.state.permFuriten = { false, false, false, false }
  check(kgRon:apply(4, { type = "discard", tile = cid(23, 2) }), "fourth-kan discard that can be ronned is accepted")
  eq(kgRon.state.phase, "claim", "fourth-kan discard opens ron claim window"); check(kgRon.state.pending and kgRon.state.pending.actions[1] and kgRon.state.pending.actions[1][1].type == "ron", "seat1 has ron on fourth-kan discard")
  check(kgRon:apply(1, { type = "ron" }), "ron on fourth-kan discard applies")
  res = kgRon.state.handResult
  check(res and res.type == "win" and res.winner == 1 and res.from == 4, "ron wins before suukaikan abort")
  check(hasYaku(res.score, "一气通贯"), "fourth-kan ron win scores normally")
  -- A rinshan tsumo on the fourth kan also wins before abort.
  local kgTsumo = kanGameMulti()
  kgTsumo.state.hands[4] = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{23,2}})
  kgTsumo.state.drawnTile = cid(23, 2)
  check(hasAction(kgTsumo:getActions(4), "tsumo"), "fourth-kan rinshan tsumo is offered")
  check(kgTsumo:apply(4, { type = "tsumo" }), "fourth-kan rinshan tsumo applies")
  res = kgTsumo.state.handResult
  check(res and res.type == "win" and res.winner == 4, "rinshan tsumo beats suukaikan abort")
  -- All four kans by one player do not abort and no fifth kan is permitted.
  local ksingle = newG(RULES)
  setup(ksingle, { hands = { hand({{28,4},{29,4},{30,4},{31,4},{32,4},{2},{3}}), JUNK13, JUNK13, JUNK13 }, drawnTile = nil, liveWall = dummyWall(10) })
  check(ksingle:doAnkan(1, 28) and ksingle:doAnkan(1, 29) and ksingle:doAnkan(1, 30) and ksingle:doAnkan(1, 31), "one player can make four kans")
  eq(ksingle.state.totalKans, 4, "single player four kans recorded"); eq(ksingle.state.suukaikanPending, false, "one player four kans does not schedule abort")
  local kacts = ksingle:getActions(1)
  local hasAnkan, hasKakan = false, false
  for i = 1, #kacts do if kacts[i].type == "ankan" then hasAnkan = true elseif kacts[i].type == "kakan" then hasKakan = true end end
  check(not hasAnkan and not hasKakan and hasAction(kacts, "discard"), "fifth kan disabled; one-player four-kan hand continues")
  local ktile = cid(2, 1)
  check(ksingle:apply(1, { type = "discard", tile = ktile }), "one-player four-kan hand can discard")
  check(ksingle.state.handResult == nil and ksingle.state.phase == "discard" and ksingle.state.turnSeat == 2, "one-player four-kan hand continues to next turn")
end


print("== RNG seeding: full range, unbiased dealer, fresh full-width seed ==")
do
  -- Full 31-bit seed values are accepted and deterministic from the broadcast seed.
  for _, seed in ipairs({ 1, 2147483646, 2147483647, 0, -1, 4294967295 }) do
    local a = Game.new(seed, { "A", "B", "C", "D" }, RULES)
    local b = Game.new(seed, { "A", "B", "C", "D" }, RULES)
    eq(a.state.seed, math.floor(seed), "Game.new preserves seed " .. tostring(seed))
    eq(a.state.dealerSeat, b.state.dealerSeat, "same seed same dealer " .. tostring(seed))
    eq(table.concat(a.state.hands[1], ","), table.concat(b.state.hands[1], ","), "same seed same hand " .. tostring(seed))
  end
  local seen, distinct = {}, 0
  for seed = 1, 600 do
    local g = Game.new(seed, { "A", "B", "C", "D" }, RULES)
    local sig = tostring(g.state.dealerSeat) .. ":" .. table.concat(g.state.hands[1], ","):sub(1, 20) .. ":" .. table.concat(g.state.hands[2], ","):sub(1, 20)
    if not seen[sig] then seen[sig] = true; distinct = distinct + 1 end
  end
  check(distinct > 590, "different seeds produce different deals/dealers", distinct)
  -- Dealer should be ~uniform across seats (no modulo bias; reject tiny remainder).
  local dc = { 0, 0, 0, 0 }
  for seed = 1, 2000 do local g = Game.new(seed, { "A", "B", "C", "D" }, RULES); dc[g.state.dealerSeat] = dc[g.state.dealerSeat] + 1 end
  local okDist = true
  for s = 1, 4 do if dc[s] < 430 or dc[s] > 570 then okDist = false end end
  check(okDist, "dealer distribution over 2000 fixed seeds is balanced", table.concat(dc, ","))
  -- Full-width fresh seeds from Util.newSeed are valid and vary.
  local sset, n = {}, 0
  for i = 1, 300 do local s = ns.Util.newSeed("game-" .. i); if s >= 1 and s <= 2147483646 and not sset[s] then sset[s] = true; n = n + 1 end end
  eq(n, 300, "300 fresh 31-bit game seeds are valid and distinct")
end

print(string.format("\ngame tests: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
