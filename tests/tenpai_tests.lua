-- Riichi Table - tenpai wait list and ron/tsumo han preview tests (run: lua tests/tenpai_tests.lua)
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
local rules = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
local function newGame(seed)
  local g = Game.new(seed or 12345, { "A", "B", "C", "D" }, rules)
  local st = g.state
  st.phase = "discard"; st.turnSeat = 1; st.drawnTile = nil; st.lastDrawSource = "normal"
  st.roundWind = 0; st.handNumber = 1; st.dealerSeat = 4
  st.hands = { {}, {}, {}, {} }; st.melds = { {}, {}, {}, {} }; st.discards = { {}, {}, {}, {} }
  st.liveWall = {}; for i = 1, 30 do st.liveWall[i] = cid(31, (i - 1) % 4 + 1) end
  st.deadWall = {}; for i = 1, 14 do st.deadWall[i] = cid(31, (i - 1) % 4 + 1) end
  st.doraIndicators = {}; st.totalKans = 0
  st.riichi = { 0, 0, 0, 0 }; st.ippatsu = { false, false, false, false }
  st.riichiNew = { false, false, false, false }; st.riichiWaits = { nil, nil, nil, nil }
  st.tempFuriten = { false, false, false, false }; st.permFuriten = { false, false, false, false }
  st.hasDiscarded = { false, false, false, false }; st.anyCall = false; st.pending = nil
  st.handResult = nil; st.gameResult = nil; st.scores = { 25000, 25000, 25000, 25000 }
  return g
end
local function labels(list)
  local out = {}
  for i = 1, #list do out[#out + 1] = list[i].label end
  return table.concat(out, ",")
end
local function findWait(info, tileType)
  for i = 1, #info.waits do if info.waits[i] == tileType then return i end end
  return nil
end

print("== tenpai wait and han helpers ==")
do
  -- 123m 456m 789m 55p 67s waiting 5s/8s, with a drawn 9p to discard.
  local g = newGame()
  local st = g.state
  local hand = { cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(7,1), cid(8,1), cid(9,1), cid(14,2), cid(14,3), cid(24,2), cid(25,2), cid(18,4) }
  st.hands[1] = Util.arrayCopy(hand); st.drawnTile = cid(18,4)
  st.doraIndicators = { cid(4,1) } -- dora 5m: one copy in the hand
  local info = g:getDiscardWaitInfo(1, cid(18,4))
  check(info ~= nil, "discard wait info exists on own discard turn")
  eq(#info.waits, 2, "ryanmen discard leaves two winning tile types")
  eq(findWait(info, 23) ~= nil and findWait(info, 26) ~= nil, true, "waits are 5s and 8s")
  eq(labels(info.ron), "4番,4番", "ron = pinfu 1 + ittsu 2 + dora 1")
  eq(labels(info.tsumo), "5番,5番", "tsumo adds menzen tsumo (+1) to ron count")
  check(info.ron[1].yaku ~= nil and info.tsumo[1].yaku ~= nil, "yaku details retained for each wait")
  local hasPinfu, hasIttsu = false, false
  for _, y in ipairs(info.ron[1].yaku or {}) do
    if y.name == "平和" then hasPinfu = true elseif y.name == "一气通贯" then hasIttsu = true end
  end
  check(hasPinfu and hasIttsu, "wait info scores the actual yaku (pinfu + ittsu)")

  -- Own-turn tenpai panel helper removes the freshly drawn tile and keeps the
  -- established 13-tile wait; drawing a non-wait tile therefore does not hide it.
  local own = g:getTenpaiInfo(1)
  eq(#own.waits, 2, "own turn: getTenpaiInfo evaluates the 13 tiles without the drawn tile")
  eq(own.waits[1], 23, "own turn established wait 5s"); eq(own.waits[2], 26, "own turn established wait 8s")
  local drawnWin = newGame()
  local stw = drawnWin.state
  local hand13 = { cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(7,1), cid(8,1), cid(9,1), cid(14,2), cid(14,3), cid(24,2), cid(25,2) }
  stw.hands[1] = Util.arrayCopy(hand13); stw.hands[1][#stw.hands[1] + 1] = cid(26,2); stw.drawnTile = cid(26,2)
  local winningDraw = drawnWin:getTenpaiInfo(1)
  eq(#winningDraw.waits, 2, "drawing a winning tile still reports the established waits for the panel")
  local discardInfo = drawnWin:getDiscardWaitInfo(1, cid(26,2))
  eq(findWait(discardInfo, 23) ~= nil and findWait(discardInfo, 26) ~= nil, true, "discarding drawn winning tile preview keeps both waits")

  -- Already riichi: riichi + ippatsu are included, but hidden ura dora must not leak.
  st.riichi[1] = 1; st.ippatsu[1] = true; st.riichiWaits[1] = { 23, 26 }
  st.deadWall[6] = cid(4,1) -- hypothetical ura indicator 4m -> 5m ura dora: would add 1 if leaked
  local riichiInfo = g:getTenpaiInfo(1)
  -- Wait: own turn has drawn tile; getTenpaiInfo uses the 13-tile established wait.
  eq(labels(riichiInfo.ron), "6番,6番", "riichi info: ron = pinfu 1 + ittsu 2 + dora 1 + riichi 1 + ippatsu 1 (ura excluded)")
  eq(labels(riichiInfo.tsumo), "7番,7番", "riichi info: tsumo adds menzen tsumo (+1), ura excluded")
  local hasUra = false
  for _, y in ipairs(riichiInfo.ron[1].yaku or {}) do if y.name == "里宝牌" then hasUra = true end end
  check(not hasUra, "face-down ura dora are not revealed in wait preview")
  -- After the discard, the same 13-tile hand is tenpai with no drawn tile.
  local g2 = newGame()
  local s2 = g2.state
  s2.phase = "discard"; s2.turnSeat = 2
  s2.hands[1] = { cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(7,1), cid(8,1), cid(9,1), cid(14,2), cid(14,3), cid(24,2), cid(25,2) }
  s2.riichi[1] = 1; s2.ippatsu[1] = false; s2.doraIndicators = { cid(4,1) }
  local after = g2:getTenpaiInfo(1)
  eq(labels(after.ron), "5番,5番", "after riichi discard: riichi 1 + pinfu 1 + ittsu 2 + dora 1 = 5 han ron")
  eq(labels(after.tsumo), "6番,6番", "after riichi discard: tsumo adds menzen tsumo = 6 han")

  -- Open tanyao hand with one called chi: ron and tsumo both 1 han, and melds
  -- are included in the completed hand.
  local go = newGame()
  local so = go.state
  local openHand = { cid(2,1), cid(3,2), cid(4,3), cid(5,2), cid(6,2), cid(7,3), cid(14,2), cid(14,3), cid(24,2), cid(25,2), cid(10,4) }
  -- 234m 456m 55p 67s + drawn 1p, with called 345p meld. Drawn 1p is discarded to leave 5s/8s waits.
  so.hands[1] = Util.arrayCopy(openHand)
  so.melds[1] = { { kind = "chi", tiles = { cid(12,1), cid(13,1), cid(14,4) }, start = 3 } }
  so.drawnTile = cid(10,4)
  local openInfo = go:getDiscardWaitInfo(1, cid(10,4))
  eq(#openInfo.waits, 2, "open hand discard leaves two waits (5s/8s)")
  eq(labels(openInfo.ron), "1番,1番", "open tanyao gives 1 han on ron")
  eq(labels(openInfo.tsumo), "1番,1番", "open tanyao gives 1 han on tsumo (no menzen tsumo)")
  local hasTanyao = false
  for _, y in ipairs(openInfo.ron[1].yaku or {}) do if y.name == "断幺九" then hasTanyao = true end end
  check(hasTanyao, "open wait scoring finds tanyao")
  local openTenpai = go:getTenpaiInfo(1)
  eq(#openTenpai.waits, 2, "open tenpai panel still reports waits")

  -- No-yaku ron / one-han tsumo: open or closed shape with only a kanchan wait and a
  -- non-value pair avoids pinfu and other yaku.
  local gn = newGame()
  local sn = gn.state
  local noYakuHand = { cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(16,1), cid(17,1), cid(18,1), cid(23,2), cid(23,3), cid(13,1), cid(15,2), cid(27,1) }
  -- 123m 456m 789p 55s 46p + drawn 9s; discarding 9s waits only on 5p (kanchan).
  sn.hands[1] = Util.arrayCopy(noYakuHand); sn.drawnTile = cid(27,1)
  local nInfo = gn:getDiscardWaitInfo(1, cid(27,1))
  eq(#nInfo.waits, 1, "kanchan hand waits on one tile")
  eq(nInfo.waits[1], 14, "the wait is 5p")
  eq(nInfo.ron[1].label, "无役", "closed kanchan without other yaku has no ron yaku")
  eq(nInfo.tsumo[1].label, "1番", "closed tsumo gives menzen tsumo 1 han")
  eq(nInfo.noYakuOnly, false, "closed kanchan still counts as a real wait because tsumo has yaku")
  eq(nInfo.omittedNoYaku, 0, "closed kanchan omits no winning waits")

  -- Formal keishiki tenpai whose every wait is 无役 for both ron and tsumo must
  -- not be reported as a winnable wait: the panel/hover must not call it 听牌.
  -- Open chi 123m / 789p / 123s + West pair + 67m, drawn 9s; discarding 9s
  -- leaves 5m/8m waits, but every wait is yaku-less with these open melds.
  local gny = newGame()
  local sny = gny.state
  sny.hands[1] = { cid(6,1), cid(7,1), cid(30,1), cid(30,2), cid(27,1) }
  sny.melds[1] = {
    { kind = "chi", tiles = { cid(1,2), cid(2,3), cid(3,4) }, start = 1 },
    { kind = "chi", tiles = { cid(16,2), cid(17,3), cid(18,4) }, start = 7 },
    { kind = "chi", tiles = { cid(19,2), cid(20,3), cid(21,4) }, start = 1 },
  }
  sny.drawnTile = cid(27,1); sny.anyCall = true
  local noYakuInfo = gny:getDiscardWaitInfo(1, cid(27,1))
  check(noYakuInfo ~= nil, "no-yaku discard still returns an info table for UI messaging")
  eq(#noYakuInfo.waits, 0, "all no-yaku waits are omitted from reported winning waits")
  eq(noYakuInfo.omittedNoYaku, 2, "both formal waits were yaku-less and omitted")
  eq(noYakuInfo.noYakuOnly, true, "no-yaku-only hand is flagged so UI does not say 听牌")
  eq(#gny:getTenpaiInfo(1).waits, 0, "own-turn tenpai info omits all no-yaku waits")
  eq(gny:getTenpaiInfo(1).noYakuOnly, true, "own-turn tenpai info carries the no-yaku flag")

  -- Mixed waits: open 456p / 567s / 345s + 8p pair + 23m; 1m leaves no yaku
  -- (terminal breaks tanyao), while 4m gives open tanyao. Only 4m is a real win.
  local gmx = newGame()
  local smx = gmx.state
  smx.hands[1] = { cid(2,1), cid(3,1), cid(17,1), cid(17,2), cid(27,1) }
  smx.melds[1] = {
    { kind = "chi", tiles = { cid(13,1), cid(14,2), cid(15,1) }, start = 4 },
    { kind = "chi", tiles = { cid(22,2), cid(23,3), cid(24,1) }, start = 5 },
    { kind = "chi", tiles = { cid(21,1), cid(22,3), cid(23,2) }, start = 3 },
  }
  smx.drawnTile = cid(27,1); smx.anyCall = true
  local mixedInfo = gmx:getDiscardWaitInfo(1, cid(27,1))
  eq(#mixedInfo.waits, 1, "mixed hand keeps only the winnable wait")
  eq(mixedInfo.waits[1], 4, "the kept wait is 4m (tanyao), 1m is dropped")
  eq(mixedInfo.omittedNoYaku, 1, "mixed hand counts the dropped no-yaku wait")
  eq(mixedInfo.noYakuOnly, false, "mixed hand is not flagged no-yaku-only")
  check(mixedInfo.ron[1].label ~= "无役" and mixedInfo.tsumo[1].label ~= "无役", "kept mixed wait reports its real yaku", mixedInfo.ron[1].label .. "/" .. mixedInfo.tsumo[1].label)

  -- Thirteen-sided kokushi: all 13 terminals/honours are waits (two-row panel).
  local gk = newGame()
  local sk = gk.state
  sk.phase = "discard"; sk.turnSeat = 2
  sk.hands[1] = { cid(1,1), cid(9,1), cid(10,1), cid(18,1), cid(19,1), cid(27,1), cid(28,1), cid(29,1), cid(30,1), cid(31,1), cid(32,1), cid(33,1), cid(34,1) }
  local kInfo = gk:getTenpaiInfo(1)
  eq(#kInfo.waits, 13, "kokushi 13-sided hand has 13 waits")
  check(kInfo.ron[1].yakuman >= 1 and kInfo.tsumo[1].yakuman >= 1, "kokushi waits report yakuman", kInfo.ron[1].label)
  check(kInfo.ron[1].label:find("役满", 1, true) ~= nil, "yakuman labels use 役满 text", kInfo.ron[1].label)
  eq(kInfo.ron[1].label, kInfo.tsumo[1].label, "kokushi double yakuman label same ron/tsumo")

  -- Invalid calls are harmless.
  check(gn:getDiscardWaitInfo(2, cid(27,1)) == nil, "wait info nil when not that seat discard turn")
  check(gn:getDiscardWaitInfo(1, cid(34,4)) == nil, "wait info nil when tile not held")
  local noten = newGame(); noten.state.hands[1] = { cid(1,1), cid(1,2), cid(2,1), cid(4,1), cid(7,1), cid(10,1), cid(13,1), cid(16,1), cid(19,1), cid(22,1), cid(25,1), cid(28,1), cid(31,1) }
  eq(#noten:getTenpaiInfo(1).waits, 0, "non-tenpai hand returns empty waits")
end

print("TENPAI TESTS: " .. passed .. " passed, " .. failed .. " failed")
if failed > 0 then os.exit(1) end
