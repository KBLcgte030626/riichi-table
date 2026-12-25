-- Riichi Table - nagashi mangan (流局满贯) rule and settlement tests
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local ns = {}
local function load(f) assert(loadfile(root .. "/RiichiTable/" .. f))("RiichiTable", ns) end
load("Core/Util.lua"); load("Core/Constants.lua"); load("Core/Hand.lua"); load("Core/Scoring.lua"); load("Core/Game.lua")
local Game, Hand, Util = ns.Game, ns.Hand, ns.Util

local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function cid(t, copy) return (t - 1) * 4 + ((copy or 1) - 1) end
local RULES = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
local function hand(spec)
  local out = {}
  for _, e in ipairs(spec) do for c = 1, (e[2] or 1) do out[#out + 1] = cid(e[1], c) end end
  table.sort(out)
  return out
end
local function dummyWall(n) local w = {}; for i = 1, n do w[i] = cid(31, (i - 1) % 4 + 1) end; return w end
local function junkHand() return hand({{1},{4},{7},{10},{13},{16},{19},{22},{25},{28},{30},{32},{33}}) end
local function tenpaiHand() return hand({{10},{11},{12},{13},{14},{15},{16},{17},{18},{25},{26},{22,2}}) end
local function discards(spec)
  local out = {}
  for i, e in ipairs(spec) do
    local t, called
    if type(e) == "table" then t = e[1]; called = e.called == true else t = e; called = false end
    out[#out + 1] = { tile = cid(t, (i - 1) % 4 + 1), tsumogiri = false, riichi = false, called = called }
  end
  return out
end
local function newG(seed) return Game.new(seed or 77117, { "A", "B", "C", "D" }, RULES) end
local function setup(g, t)
  local st = g.state
  st.phase = t.phase or "discard"; st.turnSeat = t.turnSeat or 1; st.drawnTile = t.drawnTile; st.lastDrawSource = "normal"; st.isHaitei = false
  st.roundWind = 0; st.handNumber = 1; st.dealerSeat = t.dealerSeat or 1; st.honba = t.honba or 0; st.riichiSticks = t.riichiSticks or 0
  st.scores = Util.arrayCopy(t.scores or { 25000, 25000, 25000, 25000 })
  st.hands = { Util.arrayCopy(t.hands[1]), Util.arrayCopy(t.hands[2]), Util.arrayCopy(t.hands[3]), Util.arrayCopy(t.hands[4]) }
  st.melds = Util.copy(t.melds or { {}, {}, {}, {} })
  st.discards = { t.discards[1] or {}, t.discards[2] or {}, t.discards[3] or {}, t.discards[4] or {} }
  st.liveWall = Util.arrayCopy(t.liveWall or dummyWall(10))
  st.deadWall = {}; for i = 1, 14 do st.deadWall[i] = cid(31, (i - 1) % 4 + 1) end
  st.doraIndicators = {}; st.totalKans = 0; st.rinshanUsed = 0
  st.riichi = { 0, 0, 0, 0 }; st.ippatsu = { false, false, false, false }
  st.riichiNew = { false, false, false, false }; st.riichiWaits = { nil, nil, nil, nil }
  st.tempFuriten = { false, false, false, false }; st.permFuriten = { false, false, false, false }
  st.hasDiscarded = { false, false, false, false }; st.anyCall = false; st.pending = nil; st.suukaikanPending = false
  st.handResult = nil; st.gameResult = nil; st.claimSerial = 0; st.handSerial = 1
end
local function render(label, res)
  local out = {}
  for s = 1, 4 do out[#out + 1] = tostring(s) .. ":" .. tostring(res.deltas[s] or 0) end
  return label .. " " .. table.concat(out, " ")
end

print("== nagashi mangan establishment conditions ==")
do
  local g = newG()
  local st = g.state
  st.discards = { {}, {}, {}, {} }
  eq(g:isNagashiMangan(1), false, "no discards is not nagashi mangan")
  st.discards[1] = discards({ 1, 9, 10, 18, 19, 27, 28, 29, 30, 31, 32, 33, 34 })
  eq(g:isNagashiMangan(1), true, "all terminal/honour discards, uncalled, establish nagashi")
  st.discards[2] = discards({ 1, 9, 10, 18, 19, 27, 32 })
  eq(g:isNagashiMangan(2), true, "mixed terminals from several suits + honours qualify")
  st.discards[2][#st.discards[2] + 1] = { tile = cid(2, 1), tsumogiri = false, riichi = false, called = false }
  eq(g:isNagashiMangan(2), false, "a single simple tile (2m) disqualifies")
  st.discards[3] = discards({ 1, 9, 11, 19, 21, 27, 28 })
  st.discards[3][2].called = true
  eq(g:isNagashiMangan(3), false, "a called terminal/honour discard disqualifies the seat")
  st.discards[4] = discards({ 1, 9, 10, 18, 28 })
  st.discards[4][3].called = true
  eq(g:isNagashiMangan(1), true, "another seat having a called river does not affect seat 1")
  eq(g:isNagashiMangan(4), false, "called flag on any of the seat river disqualifies it")
  -- Own melds are allowed; only the player rivers are checked.
  st.discards[2][#st.discards[2]] = nil
  st.melds = { { { kind = "pon", tiles = { cid(32, 1), cid(32, 2), cid(32, 3) } } }, {}, {}, {} }
  eq(g:isNagashiMangan(2), true, "player own calls/melds do not disqualify nagashi")
  -- Red five is a simple tile, not terminal/honour.
  st.discards[2] = { { tile = cid(5, 1), tsumogiri = false, riichi = false, called = false } }
  eq(g:isNagashiMangan(2), false, "a red five discard disqualifies (not terminal/honour)")
end

print("== single non-dealer nagashi: mangan tsumo payment, no noten penalty, no honba/sticks ==")
do
  local g = newG(1001)
  setup(g, {
    dealerSeat = 1, honba = 2, riichiSticks = 2,
    hands = { junkHand(), junkHand(), junkHand(), tenpaiHand() }, -- seat4 tenpai but must not get 3000
    discards = { discards({ 1, 4 }), discards({ 1, 9, 10, 18, 19, 27, 28, 29, 32 }), discards({ 2, 6 }), discards({ 3, 7 }) },
  })
  g:finishDraw("exhaustive")
  local res = g.state.handResult
  eq(res.type, "draw", "nagashi remains a draw-type result"); eq(res.reason, "exhaustive", "reason exhaustive"); eq(res.abortive, false, "not abortive")
  eq(res.nagashi, true, "nagashi flag set"); eq(#res.nagashiSeats, 1, "one nagashi winner"); eq(res.nagashiSeats[1], 2, "seat2 wins nagashi")
  eq(render("single nondealer", res), "single nondealer 1:-4000 2:8000 3:-2000 4:-2000", "nondealer mangan tsumo payment deltas")
  eq(res.scoresAfter[1], 21000, "dealer pays 4000 -> 21000"); eq(res.scoresAfter[2], 33000, "winner +8000 -> 33000")
  eq(res.scoresAfter[3], 23000, "other nondealer -2000"); eq(res.scoresAfter[4], 23000, "tenpai nondealer also pays 2000 (noten penalty is replaced)")
  eq(res.honba, 2, "result records honba 2"); eq(res.riichiSticks, 2, "riichi sticks on table recorded"); eq(g.state.riichiSticks, 2, "riichi sticks remain on table, not awarded")
  eq(res.tenpai[4], true, "actual tenpai still computed for result display"); eq(#res.tenpaiList, 1, "tenpai list includes seat4 only")
  eq(#res.nagashiDetails, 1, "one payment detail"); local d = res.nagashiDetails[1]
  eq(d.seat, 2, "detail seat2"); eq(d.isDealer, false, "nondealer detail"); eq(d.total, 8000, "detail total 8000")
  eq(d.pays[1], 4000, "dealer pays 4000"); eq(d.pays[3], 2000, "nondealer pays 2000"); eq(d.pays[4], 2000, "other nondealer pays 2000")
  eq(res.next.dealerSeat, 2, "dealer not tenpai rotates despite seat2 nagashi"); eq(res.next.honba, 0, "honba resets on dealer rotation")
  -- Advance carries the settled scores and sticks to the next hand.
  check(g:apply(1, { type = "advance" }), "advance after nagashi draw")
  eq(g.state.scores[1], 21000, "next hand score seat1"); eq(g.state.scores[2], 33000, "next hand score seat2"); eq(g.state.riichiSticks, 2, "next hand still has riichi sticks")
  eq(g.state.dealerSeat, 2, "next dealer seat2"); eq(g.state.handNumber, 2, "next hand number 2")
end

print("== dealer nagashi: 12000 total; dealer continuation still follows hand tenpai ==")
do
  -- Dealer noten but nagashi: wins 12000, yet rotates because draw treatment checks tenpai.
  local g = newG(1002)
  setup(g, {
    dealerSeat = 1, honba = 1, riichiSticks = 1, scores = { 24300, 25000, 25000, 25000 },
    hands = { junkHand(), junkHand(), junkHand(), junkHand() },
    discards = { discards({ 1, 9, 10, 18, 19, 27, 28, 34 }), discards({ 2, 5 }), discards({ 3, 6 }), discards({ 4, 7 }) },
  })
  g:finishDraw("exhaustive")
  local res = g.state.handResult
  eq(res.nagashi, true, "dealer nagashi established"); eq(#res.nagashiSeats, 1, "dealer only"); eq(res.nagashiSeats[1], 1, "seat1 dealer")
  eq(render("dealer noten", res), "dealer noten 1:12000 2:-4000 3:-4000 4:-4000", "dealer mangan tsumo payment deltas")
  eq(res.scoresAfter[1], 36300, "dealer +12000 -> 36300"); eq(res.scoresAfter[2], 21000, "each other pays 4000")
  eq(res.riichiSticks, 1, "stick stays"); eq(g.state.riichiSticks, 1, "sticks not awarded on draw treatment")
  eq(res.next.dealerSeat, 2, "dealer was noten: rotates even though dealer achieved nagashi"); eq(res.next.honba, 0, "honba resets on rotation")
  eq(res.nagashiDetails[1].total, 12000, "dealer detail total 12000"); eq(res.nagashiDetails[1].isDealer, true, "dealer detail flag"); eq(res.nagashiDetails[1].pays[4], 4000, "each nondealer pays 4000")

  -- Dealer tenpai + nagashi: dealer stays and honba increments (draw treatment).
  local g2 = newG(1003)
  setup(g2, {
    dealerSeat = 1, honba = 1, riichiSticks = 0,
    hands = { tenpaiHand(), junkHand(), junkHand(), junkHand() },
    discards = { discards({ 1, 9, 10, 18, 19, 27, 28, 34 }), discards({ 2 }), discards({ 3 }), discards({ 4 }) },
  })
  g2:finishDraw("exhaustive")
  local r2 = g2.state.handResult
  eq(r2.nagashi, true, "dealer tenpai nagashi"); eq(r2.tenpai[1], true, "dealer actually tenpai"); eq(r2.next.dealerSeat, 1, "dealer tenpai renchan even under draw treatment")
  eq(r2.next.honba, 2, "honba increments on renchan"); eq(g2:apply(1, { type = "advance" }), true, "advance after dealer nagashi renchan")
  eq(g2.state.dealerSeat, 1, "new hand still dealer seat1"); eq(g2.state.honba, 2, "new hand honba 2"); eq(g2.state.scores[1], 37000, "dealer score carries +12000 to next hand (25000 -> 37000)")
end

print("== multiple nagashi winners settle independently as simultaneous mangan tsumo draws ==")
do
  -- Dealer seat1 and nondealer seat3 both qualify; seats2/4 pay both.
  local g = newG(1004)
  setup(g, {
    dealerSeat = 1, honba = 2, riichiSticks = 3,
    hands = { junkHand(), junkHand(), junkHand(), junkHand() },
    discards = { discards({ 1, 9, 10, 18, 19, 27, 28 }), discards({ 2, 5 }), discards({ 1, 9, 10, 18, 19, 27, 28 }), discards({ 4, 7 }) },
  })
  g:finishDraw("exhaustive")
  local res = g.state.handResult
  eq(#res.nagashiSeats, 2, "two simultaneous nagashi winners"); eq(res.nagashiSeats[1], 1, "dealer seat1 qualifies"); eq(res.nagashiSeats[2], 3, "seat3 qualifies")
  eq(render("double", res), "double 1:8000 2:-6000 3:4000 4:-6000", "dealer+nondealer net deltas")
  eq(res.scoresAfter[1], 33000, "dealer net +8000"); eq(res.scoresAfter[2], 19000, "seat2 pays 4000+2000=6000"); eq(res.scoresAfter[3], 29000, "seat3 net +4000"); eq(res.scoresAfter[4], 19000, "seat4 pays 6000")
  eq(#res.nagashiDetails, 2, "two payment details"); eq(res.nagashiDetails[1].total, 12000, "dealer winner gross 12000"); eq(res.nagashiDetails[2].total, 8000, "nondealer winner gross 8000")
  eq(res.nagashiDetails[1].pays[3], 4000, "seat3 pays dealer winner 4000"); eq(res.nagashiDetails[2].pays[1], 4000, "dealer pays seat3 winner 4000"); eq(res.nagashiDetails[2].pays[4], 2000, "seat4 pays seat3 winner 2000")
  eq(g.state.riichiSticks, 3, "multiple nagashi sticks stay on table"); eq(res.riichiSticks, 3, "result records sticks retained")
  eq(res.tenpai[1], false, "dealer noten rotates under draw treatment"); eq(res.next.dealerSeat, 2, "next dealer rotates")

  -- Three winners: dealer + seats2 + seat3; only seat4 pays; net as wiki example.
  local g2 = newG(1005)
  setup(g2, {
    dealerSeat = 1, scores = { 25000, 25000, 25000, 25000 },
    hands = { junkHand(), junkHand(), junkHand(), junkHand() },
    discards = { discards({ 1, 9, 10, 18 }), discards({ 1, 9, 10, 18, 19, 27, 28, 29 }), discards({ 28, 29, 30, 31, 32, 33, 34 }), discards({ 4, 7 }) },
  })
  g2:finishDraw("exhaustive")
  local r2 = g2.state.handResult
  eq(#r2.nagashiSeats, 3, "three simultaneous nagashi winners"); eq(render("triple", r2), "triple 1:4000 2:2000 3:2000 4:-8000", "three-winner net deltas")
  eq(r2.scoresAfter[1], 29000, "dealer +4000 net"); eq(r2.scoresAfter[2], 27000, "seat2 +2000 net"); eq(r2.scoresAfter[3], 27000, "seat3 +2000 net"); eq(r2.scoresAfter[4], 17000, "seat4 -8000")
  eq(r2.deltas[1] + r2.deltas[2] + r2.deltas[3] + r2.deltas[4], 0, "multiple payments sum to zero")
end

print("== disqualifiers, own calls, abortive draws, and real final-discard trigger ==")
do
  -- Only candidate had one called terminal/honour discard: no nagashi, normal noten settlement applies.
  local g = newG(1006)
  setup(g, {
    dealerSeat = 1, scores = { 25000, 25000, 25000, 25000 },
    hands = { junkHand(), tenpaiHand(), junkHand(), junkHand() },
    discards = { discards({ 2 }), discards({ { 1, called = true }, 9, 10 }), discards({ 2 }), discards({ 3 }) },
  })
  g:finishDraw("exhaustive")
  local res = g.state.handResult
  eq(res.nagashi, false, "called discard cancels nagashi"); eq(#res.nagashiSeats, 0, "no nagashi players")
  eq(render("called fallback", res), "called fallback 1:-1000 2:3000 3:-1000 4:-1000", "ordinary noten penalty restored when no valid nagashi")
  eq(res.scoresAfter[2], 28000, "tenpai gets 3000 when nagashi not established")

  -- A called seat falls out while another uncalled seat still gets paid by everyone, including called seat.
  local g2 = newG(1007)
  setup(g2, {
    dealerSeat = 1,
    hands = { junkHand(), junkHand(), junkHand(), junkHand() },
    discards = { discards({ { 1, called = true }, 9 }), discards({ 2, 5 }), discards({ 1, 9, 10, 18, 19, 27 }), discards({ 3, 7 }) },
  })
  g2:finishDraw("exhaustive")
  local r2 = g2.state.handResult
  eq(r2.nagashi, true, "uncalled seat3 still establishes nagashi"); eq(#r2.nagashiSeats, 1, "one winner"); eq(r2.nagashiSeats[1], 3, "seat3 only")
  eq(render("called other", r2), "called other 1:-4000 2:-2000 3:8000 4:-2000", "called seat1 pays full dealer share to seat3")

  -- Own open meld does not disqualify.
  local g3 = newG(1008)
  local melds = { {}, { { kind = "pon", tiles = { cid(32, 1), cid(32, 2), cid(32, 3) } } }, {}, {} }
  setup(g3, {
    dealerSeat = 1, melds = melds,
    hands = { junkHand(), hand({{2},{3},{4},{5},{6},{7},{13},{14},{15},{25}}), junkHand(), junkHand() },
    discards = { discards({ 2 }), discards({ 1, 9, 10, 18, 19, 27, 28, 34 }), discards({ 3 }), discards({ 4 }) },
  })
  eq(g3:isNagashiMangan(2), true, "own pon/meld allowed for nagashi")
  g3:finishDraw("exhaustive")
  local r3 = g3.state.handResult
  eq(r3.nagashi, true, "open-hand seat2 nagashi established"); eq(r3.nagashiSeats[1], 2, "seat2 wins with own meld"); eq(r3.deltas[2], 8000, "seat2 gets full 8000 despite own meld")

  -- Abortive draw: even all-four rivers of terminals/honours never produce nagashi.
  local g4 = newG(1009)
  setup(g4, {
    dealerSeat = 1, honba = 2, riichiSticks = 1, scores = { 25000, 25000, 25000, 25000 },
    hands = { junkHand(), junkHand(), junkHand(), junkHand() },
    discards = { discards({ 28 }), discards({ 28 }), discards({ 28 }), discards({ 28 }) },
  })
  for s = 1, 4 do check(g4:isNagashiMangan(s), "all-four East discards satisfy raw river test for seat " .. s) end
  g4:finishDraw("suufon_renda")
  local r4 = g4.state.handResult
  eq(r4.abortive, true, "abortive draw result"); eq(r4.nagashi, false, "abortive draw never awards nagashi"); eq(#r4.nagashiSeats, 0, "no nagashi seats on abortive")
  eq(render("abortive", r4), "abortive 1:0 2:0 3:0 4:0", "abortive draw scores unchanged, no nagashi payments")
  eq(g4.state.riichiSticks, 1, "abortive keeps sticks"); eq(r4.next.dealerSeat, 1, "abortive repeats dealer"); eq(r4.next.honba, 3, "abortive honba +1")
  local g5 = newG(1010)
  setup(g5, { dealerSeat = 1, hands = { junkHand(), junkHand(), junkHand(), junkHand() }, discards = { discards({ 1 }), discards({ 1 }), discards({ 1 }), discards({ 1 }) } })
  g5:finishDraw("suukaikan")
  eq(g5.state.handResult.nagashi, false, "four-kans abortive also never counts nagashi")

  -- Real final-discard path: seat1 is dealer, all its prior discards are terminal/honours,
  -- it draws and discards East as the last live-wall discard, no one calls it.
  local g6 = newG(1011)
  local dealerHand = junkHand(); dealerHand[#dealerHand + 1] = cid(28, 4)
  setup(g6, {
    phase = "discard", turnSeat = 1, drawnTile = cid(28, 4), dealerSeat = 1, honba = 0, riichiSticks = 1,
    scores = { 25000, 25000, 25000, 25000 },
    hands = { dealerHand, junkHand(), junkHand(), junkHand() }, liveWall = {},
    discards = { discards({ 1, 9, 10, 18, 19, 27, 34 }), discards({ 2 }), discards({ 3 }), discards({ 4 }) },
  })
  check(g6:apply(1, { type = "discard", tile = cid(28, 4) }), "last discard applies through normal action path")
  local r6 = g6.state.handResult
  check(r6 ~= nil, "handResult exists after final discard"); eq(g6.state.phase, "handEnd", "reaches handEnd")
  eq(r6.type, "draw", "final discard gives draw result"); eq(r6.reason, "exhaustive", "exhaustive reason")
  eq(r6.nagashi, true, "actual final discard establishes nagashi"); eq(r6.nagashiSeats[1], 1, "seat1 wins nagashi on real path")
  eq(render("real path", r6), "real path 1:12000 2:-4000 3:-4000 4:-4000", "real-path dealer nagashi deltas")
  eq(g6.state.riichiSticks, 1, "actual path keeps riichi stick"); eq(r6.next.dealerSeat, 2, "real-path dealer noten rotates"); eq(r6.next.honba, 0, "honba reset on rotation")
  eq(#g6.state.discards[1], 8, "final East discard is in river and uncalled"); local last = g6.state.discards[1][#g6.state.discards[1]]
  eq(last.tile, cid(28, 4), "last river entry is drawn East"); eq(last.called, false, "last East was not called")

  -- Tobi check: nagashi payments can push a low-score payer below zero.
  local g7 = newG(1012)
  setup(g7, {
    dealerSeat = 1, scores = { 25000, 25000, 1500, 25000 }, hands = { junkHand(), junkHand(), junkHand(), junkHand() },
    discards = { discards({ 2 }), discards({ 1, 9, 10 }), discards({ 3 }), discards({ 4 }) },
  })
  g7:finishDraw("exhaustive")
  eq(g7.state.scores[3], -500, "seat3 score becomes negative after paying seat2 nagashi"); eq(g7.state.handResult.next.gameOver, true, "bankrupt triggers game over"); eq(g7.state.handResult.next.reason, "tobi", "game-over reason tobi")
end

print("NAGASHI TESTS: " .. passed .. " passed, " .. failed .. " failed")
if failed > 0 then os.exit(1) end
