-- Riichi Table - UI tests for tenpai wait panel and own-hand wait/han hover tooltips
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local UI = dofile(root .. "/tests/ui_mock.lua")
local App, Session, Game, Util = UI.App, UI.Session, UI.Game, UI.Util
local Hand = UI.ns.Hand
local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function cid(t, copy) return (t - 1) * 4 + ((copy or 1) - 1) end
local function discard(tile) return { tile = tile, tsumogiri = false, riichi = false, called = false } end
local function dummyWall(n, tileType)
  local w = {}; for i = 1, n do w[i] = cid(tileType or 31, (i - 1) % 4 + 1) end; return w
end
local function makeDead()
  local d = {}; for i = 1, 14 do d[i] = cid(31, (i - 1) % 4 + 1) end; return d
end
local function junkHand()
  return { cid(1,1), cid(1,2), cid(2,2), cid(2,3), cid(4,2), cid(4,3), cid(10,2), cid(10,3), cid(11,2), cid(11,3), cid(18,2), cid(18,3), cid(33,2) }
end
local function hasLine(lines, prefix)
  for _, line in ipairs(lines or {}) do if line == prefix or line:find(prefix, 1, true) ~= nil then return true end end
  return false
end
local function waitFrames(tableUI)
  local out = {}
  for _, item in ipairs(tableUI.pool.items) do
    local b = item.frame; local d = b.data
    if b:IsShown() and d and d.meta and d.meta.kind == "tenpai_wait" then out[#out + 1] = { b = b, d = d, item = item } end
  end
  return out
end
local function hoverFrames(tableUI)
  local out = {}
  for _, item in ipairs(tableUI.hoverPool.items) do
    local b = item.frame; local d = b.data
    if b:IsShown() and d and d.meta and d.meta.kind == "hover_wait" then out[#out + 1] = { b = b, d = d, item = item } end
  end
  table.sort(out, function(a, b) return a.d.meta.index < b.d.meta.index end)
  return out
end
local function handFrameForType(tableUI, typ)
  for _, item in ipairs(tableUI.pool.items) do
    local b = item.frame; local d = b.data
    if b:IsShown() and d and d.tileId and Hand.typeOf(d.tileId) == typ then return b end
  end
end

UI.time = 72000
local env = {
  myId = "你", clock = function() return UI.time end,
  getGroupIds = function() return {} end, inGroup = function() return false end,
  newRoomId = function() return "LOCAL" end, newSeed = function() return 880021 end,
  notify = function() end, onChange = function(s) App:OnSessionChanged(s) end,
  comm = { sendGroup = function() end, sendWhisper = function() end },
}
local ses = Session.new(env)
App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
App.root:Show(); App.helpShown = false; App:Refresh()
local rules = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
check(ses:CreateLocalPractice(rules), "tenpai UI: local practice started")
App:Refresh()
local tableUI = App.table
local stateSerial = 0
local function applyState(t)
  stateSerial = stateSerial + 1
  local g = Game.new(990100 + stateSerial, ses.room.members, rules)
  local st = g.state
  st.phase = "discard"; st.turnSeat = t.turnSeat or 1; st.drawnTile = t.drawnTile; st.lastDrawSource = "normal"; st.isHaitei = false
  st.roundWind = 0; st.handNumber = 2; st.dealerSeat = 4; st.honba = 1; st.riichiSticks = 0
  st.scores = { 25000, 25000, 25000, 25000 }
  st.hands = { Util.arrayCopy(t.hand), Util.arrayCopy(t.opponents or junkHand()), Util.arrayCopy(t.opponents or junkHand()), Util.arrayCopy(t.opponents or junkHand()) }
  if t.opponents then for s = 2, 4 do st.hands[s] = Util.arrayCopy(t.opponents) end end
  st.melds = { {}, {}, {}, {} }; st.discards = { {}, {}, {}, {} }
  if t.melds then for s = 1, 4 do st.melds[s] = t.melds[s] or {} end end
  if t.discards then for s = 1, 4 do st.discards[s] = Util.copy(t.discards[s] or {}) end end
  st.liveWall = dummyWall(t.wallCount or 30, 31); st.deadWall = t.deadWall or makeDead()
  st.doraIndicators = t.doraIndicators or { cid(4,1) }; st.totalKans = 0; st.rinshanUsed = 0
  st.ippatsu = t.ippatsu or { false, false, false, false }
  st.riichi = t.riichi or { 0, 0, 0, 0 }; st.riichiNew = { false, false, false, false }; st.riichiWaits = t.riichiWaits or { nil, nil, nil, nil }
  st.tempFuriten = { false, false, false, false }; st.permFuriten = { false, false, false, false }
  st.hasDiscarded = t.hasDiscarded or { false, false, false, false }; st.anyCall = t.anyCall or false; st.pending = nil
  st.handResult = nil; st.gameResult = nil; st.claimSerial = 0; st.handSerial = stateSerial
  ses.game = g; ses.gameId = "GTENPAI" .. tostring(stateSerial); ses.seq = 1; ses.mySeat = 1
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  tableUI.hoverType = nil; tableUI.riichiMode = false; tableUI:ResetThinkClock()
  App:Refresh()
  return g
end

local hand14 = { cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(7,1), cid(8,1), cid(9,1), cid(14,2), cid(14,3), cid(24,2), cid(25,2), cid(18,4) }
local hand13 = { cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(7,1), cid(8,1), cid(9,1), cid(14,2), cid(14,3), cid(24,2), cid(25,2) }
local drawn = cid(18,4)

print("== own-turn hover: discard reaching tenpai shows wait tiles and ron/tsumo han ==")
do
  local g = applyState({ hand = hand14, drawnTile = drawn, turnSeat = 1 })
  check(tableUI.dock:IsShown(), "own turn with riichi action shows compact dock")
  eq(tableUI.tenpaiShown, false, "tenpai panel hidden while action dock occupies the lower-right slot")
  eq(#waitFrames(tableUI), 0, "no visible tenpai wait tiles under an open dock")
  local f = handFrameForType(tableUI, 18)
  check(f and f.scripts and f.scripts.OnEnter, "drawn 9p hand tile has hover handler")
  f.scripts.OnEnter(f)
  eq(tableUI.hoverType, 18, "hovering 9p sets hover target")
  local hf = handFrameForType(tableUI, 18)
  local lines = hf and hf.data and hf.data.tipLines or {}
  check(hasLine(lines, "点击打出"), "hover line: click to discard", table.concat(lines, " | "))
  check(hasLine(lines, "打出后听：五索、八索"), "hover line lists both winning tiles", table.concat(lines, " | "))
  check(hasLine(lines, "荣和番数：五索 4番、八索 4番"), "hover line shows per-wait ron han", table.concat(lines, " | "))
  check(hasLine(lines, "自摸番数：五索 5番、八索 5番"), "hover line shows per-wait tsumo han", table.concat(lines, " | "))
  check(hasLine(lines, "立直后各 +2 番"), "hover notes double-riichi +2 when available (first uncalled turn)", table.concat(lines, " | "))
  check(hasLine(lines, "可立直"), "riichi option still shown after info lines")
  -- Rich hover card: the same tenpai preview uses actual wait tile faces plus
  -- per-wait ron / tsumo han labels instead of the plain text GameTooltip.
  check(tableUI.hoverCard:IsShown(), "rich tenpai hover card is shown")
  check(hf.data.waitPreview == true, "hand tile data flags the rich wait preview")
  eq(tableUI.hoverTitle:GetText(), "打出 九筒 后听牌", "hover card title names discard and tenpai")
  eq(tableUI.hoverCount:GetText(), "可胡 2 种", "hover card reports wait type count")
  eq(tableUI.hoverHint:GetText(), "点击打出此牌 · 可立直", "hover card keeps action hint")
  eq(tableUI.hoverNote:GetText(), "立直后各 +2 番（另计一发、里宝牌）", "hover card keeps riichi bonus note")
  local hw = hoverFrames(tableUI)
  eq(#hw, 2, "two visual wait tiles in the hover card")
  eq(hw[1] and hw[1].d.meta.waitType, 23, "first hover wait tile is 5s")
  eq(hw[2] and hw[2].d.meta.waitType, 26, "second hover wait tile is 8s")
  for i, w in ipairs(hw) do
    eq(w.b:GetWidth(), 48, "hover wait tile width 48"); eq(w.b:GetHeight(), 64, "hover wait tile height 64")
    check(w.d.tex.texPath and w.d.tex.texPath:find("tiles.tga", 1, true) ~= nil, "hover wait tile draws the real tile atlas face")
    local rb = w.b:Resolve()
    check(rb.left >= 0 and rb.left + w.b:GetWidth() <= 1024 and rb.top >= 0 and rb.top + w.b:GetHeight() <= 456, "hover wait tile fits inside card above dock")
  end
  eq(tableUI.hoverRonLabels[1]:GetText(), "荣和 4番", "first wait ron han label")
  eq(tableUI.hoverTsumoLabels[1]:GetText(), "自摸 5番", "first wait tsumo han label")
  eq(tableUI.hoverRonLabels[2]:GetText(), "荣和 4番", "second wait ron han label")
  eq(tableUI.hoverTsumoLabels[2]:GetText(), "自摸 5番", "second wait tsumo han label")
  check(not tableUI.hoverRonLabels[3]:IsShown(), "unused wait label slots stay hidden")
  local crb = tableUI.hoverCard:Resolve()
  check(crb.left >= 0 and crb.left + crb.w <= 1024 and crb.top >= 0 and crb.top + crb.h <= 456, "hover card stays on screen above the dock/hand")
  eq(GameTooltip.owner, nil, "plain text GameTooltip is not shown for the rich wait preview")
  UI:Capture("tenpai_hover")
  -- Hovering a tile whose discard does not leave tenpai says so, without wait/han lines.
  local notenId, notenType
  for _, item in ipairs(tableUI.pool.items) do
    local b = item.frame; local d = b.data
    if b:IsShown() and d and d.tileId then
      local info = g:getDiscardWaitInfo(1, d.tileId)
      if info and #info.waits == 0 then notenId = d.tileId; notenType = Hand.typeOf(d.tileId); break end
    end
  end
  check(notenId ~= nil, "fixture has a discard that breaks tenpai")
  if notenId then
    local hf0 = handFrameForType(tableUI, 18); if hf0 and hf0.scripts.OnLeave then hf0.scripts.OnLeave(hf0) end
    local nf = handFrameForType(tableUI, notenType)
    nf.scripts.OnEnter(nf)
    check(GameTooltip.owner ~= nil, "non-tenpai hover still uses the normal GameTooltip")
    local nlines = handFrameForType(tableUI, notenType).data.tipLines or {}
    check(hasLine(nlines, "打出后不听牌"), "non-tenpai discard hover says 打出后不听牌", table.concat(nlines, " | "))
    check(not hasLine(nlines, "荣和番数："), "non-tenpai discard hover omits han lines")
    local nf2 = handFrameForType(tableUI, notenType); nf2.scripts.OnLeave(nf2)
    eq(GameTooltip.owner, nil, "normal GameTooltip hides when leaving the non-tenpai tile")
    check(not tableUI.hoverCard:IsShown(), "hover card hides on a non-tenpai discard")
    eq(#hoverFrames(tableUI), 0, "hover wait tiles hidden on a non-tenpai discard")
  end
  -- Riichi declaration mode hover uses the same wait+han preview.
  tableUI.riichiMode = true; App:Refresh()
  local rf = handFrameForType(tableUI, 18)
  rf.scripts.OnEnter(rf)
  local rlines = handFrameForType(tableUI, 18).data.tipLines or {}
  check(hasLine(rlines, "点击立直并打出此牌"), "riichi mode hover explains declaration")
  check(hasLine(rlines, "打出后听：五索、八索") and hasLine(rlines, "荣和番数：五索 4番、八索 4番"), "riichi mode hover also shows waits and han", table.concat(rlines, " | "))
  check(tableUI.hoverCard:IsShown(), "rich hover card is shown in riichi declaration mode")
  eq(tableUI.hoverTitle:GetText(), "立直并打出 九筒 后听牌", "riichi hover card title reflects declaration")
  eq(tableUI.hoverHint:GetText(), "点击立直并打出此牌", "riichi hover card hint names declaration click")
  eq(#hoverFrames(tableUI), 2, "riichi-mode rich card still has both wait tile faces")
  local rf2 = handFrameForType(tableUI, 18); rf2.scripts.OnLeave(rf2)
  check(not tableUI.hoverCard:IsShown(), "hover card hides after leaving riichi-mode hover")
  tableUI.riichiMode = false; App:Refresh()
end

print("== formal no-yaku waits are not shown as 听牌 or a rich win preview ==")
do
  -- Open chi 123m / 789p / 123s + West pair + 67m, drawn 9s. Discarding 9s
  -- leaves formal 5m / 8m waits but every wait is 无役 for both ron and tsumo.
  local noYakuMelds = {
    { kind = "chi", tiles = { cid(1,2), cid(2,3), cid(3,4) }, start = 1 },
    { kind = "chi", tiles = { cid(16,2), cid(17,3), cid(18,4) }, start = 7 },
    { kind = "chi", tiles = { cid(19,2), cid(20,3), cid(21,4) }, start = 1 },
  }
  local g = applyState({ hand = { cid(6,1), cid(7,1), cid(30,1), cid(30,2), cid(27,1) }, melds = { noYakuMelds }, turnSeat = 1, drawnTile = cid(27,1), anyCall = true })
  check(not tableUI.tenpaiShown, "no-yaku formal tenpai does not set tenpaiShown")
  eq(#waitFrames(tableUI), 0, "no-yaku waits draw no tiles in the lower-right tenpai panel")
  local rawInfo = g:getTenpaiInfo(1)
  eq(#rawInfo.waits, 0, "own-turn wait info drops all no-yaku waits")
  eq(rawInfo.omittedNoYaku, 2, "both formal no-yaku waits are counted as omitted")
  eq(rawInfo.noYakuOnly, true, "own-turn wait info flags the no-yaku-only shape")
  local hf = handFrameForType(tableUI, 27)
  check(hf ~= nil, "open no-yaku fixture has the drawn 9s hand tile")
  hf.scripts.OnEnter(hf)
  local hf2 = handFrameForType(tableUI, 27)
  check(not tableUI.hoverCard:IsShown(), "no-yaku discard does not show the rich tenpai hover card")
  check(hf2.data.waitPreview == nil, "no-yaku hand tile carries no wait preview flag")
  local lines = hf2.data.tipLines or {}
  check(hasLine(lines, "打出后无役，不能和牌"), "no-yaku discard explains it is yaku-less, not 不听牌", table.concat(lines, " | "))
  check(not hasLine(lines, "打出后听") and not hasLine(lines, "荣和番数") and not hasLine(lines, "自摸番数"), "no-yaku hover omits all 听牌 / winning-wait text", table.concat(lines, " | "))
  check(GameTooltip.owner ~= nil, "normal GameTooltip carries the no-yaku explanation")
  hf2.scripts.OnLeave(hf2)

  -- Same open no-yaku shape after the discard (other player's turn) still must
  -- not show the lower-right 听牌 panel or wait tile faces.
  applyState({ hand = { cid(6,1), cid(7,1), cid(30,1), cid(30,2) }, melds = { noYakuMelds }, turnSeat = 2, drawnTile = nil, anyCall = true })
  check(not tableUI.tenpaiShown, "open no-yaku shape hides 听牌 after discard too")
  eq(#waitFrames(tableUI), 0, "open no-yaku shape renders no wait tile faces")
  check(not tableUI.tenpaiBg:IsShown() and not tableUI.tenpaiTitle:IsShown() and not tableUI.tenpaiCount:IsShown(), "no-yaku shape hides panel background, title and count")
end

print("== mixed waits keep only genuinely winnable tiles in panel and hover ==")
do
  -- Open 456p / 567s / 345s + 8p pair + 23m, drawn 9s: 1m wait has no yaku
  -- (terminal breaks tanyao); 4m wait gives open tanyao and must stay visible.
  local mixedMelds = {
    { kind = "chi", tiles = { cid(13,1), cid(14,2), cid(15,1) }, start = 4 },
    { kind = "chi", tiles = { cid(22,2), cid(23,3), cid(24,1) }, start = 5 },
    { kind = "chi", tiles = { cid(21,1), cid(22,3), cid(23,2) }, start = 3 },
  }
  local g = applyState({ hand = { cid(2,1), cid(3,1), cid(17,1), cid(17,2), cid(27,1) }, melds = { mixedMelds }, turnSeat = 1, drawnTile = cid(27,1), anyCall = true })
  local info = g:getTenpaiInfo(1)
  eq(#info.waits, 1, "mixed hand filters out the no-yaku 1m wait")
  eq(info.waits[1], 4, "mixed hand keeps the 4m tanyao wait")
  eq(info.omittedNoYaku, 1, "mixed hand records one omitted no-yaku wait")
  eq(info.noYakuOnly, false, "mixed hand is a real winning wait")
  eq(tableUI.tenpaiShown, true, "mixed hand with at least one real wait still shows 听牌 panel")
  local wf = waitFrames(tableUI)
  eq(#wf, 1, "mixed-hand panel draws only the winnable wait tile")
  eq(wf[1] and wf[1].d.meta.tileType, 4, "mixed-hand panel tile is 4m, not no-yaku 1m")
  local hf = handFrameForType(tableUI, 27)
  check(hf ~= nil, "mixed-hand fixture has the drawn 9s to hover")
  hf.scripts.OnEnter(hf)
  local hf2 = handFrameForType(tableUI, 27)
  check(tableUI.hoverCard:IsShown(), "mixed-hand rich hover card shown for the real wait")
  eq(tableUI.hoverCount:GetText(), "可胡 1 种", "mixed-hand hover count only counts the winning wait")
  local hw = hoverFrames(tableUI)
  eq(#hw, 1, "mixed-hand hover card draws only the winning wait face")
  eq(hw[1] and hw[1].d.meta.waitType, 4, "mixed-hand hover face is 4m")
  eq(tableUI.hoverRonLabels[1]:GetText(), "荣和 1番", "mixed-hand 4m ron label is open tanyao 1 han")
  eq(tableUI.hoverTsumoLabels[1]:GetText(), "自摸 1番", "mixed-hand 4m tsumo label is open tanyao 1 han")
  check(not tableUI.hoverRonLabels[2]:IsShown(), "no second wait label is shown for the filtered no-yaku wait")
  UI:Capture("tenpai_hover_mixed")
  hf2.scripts.OnLeave(hf2)
end

print("== after discard: lower-right tenpai panel in the blank-felt slot ==")
do
  local g = applyState({ hand = hand13, turnSeat = 2, drawnTile = nil, riichi = { 1,0,0,0 }, ippatsu = { true,false,false,false }, riichiWaits = { {23,26}, nil, nil, nil }, hasDiscarded = { true,false,false,false } })
  g.state.melds = { {}, {}, {}, {} }
  g.state.deadWall[6] = cid(4,1) -- hidden ura indicator 4m -> ura dora 5m must NOT be counted in preview
  g.state.discards[1] = { discard(drawn) }
  App:Refresh()
  check(not tableUI.dock:IsShown(), "no action dock while other players act")
  eq(tableUI.tenpaiShown, true, "tenpai panel shown after discard leaves tenpai")
  check(tableUI.tenpaiBg:IsShown() and tableUI.tenpaiTitle:IsShown() and tableUI.tenpaiCount:IsShown(), "panel background, title and count visible")
  eq(tableUI.tenpaiTitle:GetText(), "听牌", "panel title 听牌")
  eq(tableUI.tenpaiCount:GetText(), "可胡 2 种", "panel count reports two winning tile types")
  local wf = waitFrames(tableUI)
  eq(#wf, 2, "two wait tiles drawn in panel")
  local seen = {}
  for _, w in ipairs(wf) do
    local d = w.d; local rb = w.b:Resolve()
    seen[d.meta.tileType] = true
    check(rb.left >= 610 and rb.left + w.b:GetWidth() <= 860 and rb.top >= 472 and rb.top + w.b:GetHeight() <= 556, "wait tile sits inside lower-right tenpai panel", tostring(rb.left) .. "," .. tostring(rb.top))
    eq(w.b:GetWidth(), 24, "single-row wait tile width 24"); eq(w.b:GetHeight(), 32, "single-row wait tile height 32")
    eq(math.floor(rb.top + 0.5), 510, "single-row wait tiles vertically aligned at y510")
    check(d.tipTitle == "听牌：五索" or d.tipTitle == "听牌：八索", "wait tile tooltip names the tile", d.tipTitle)
    check(hasLine(d.tipLines, "荣和 6番 · 自摸 7番"), "wait tile tooltip shows riichi+ippatsu han for current state", table.concat(d.tipLines or {}, " | "))
    check(hasLine(d.tipLines, "未计里宝牌"), "wait tile tooltip notes hidden ura dora excluded")
  end
  check(seen[23] and seen[26], "panel tiles are exactly 5s and 8s")
  UI:Capture("tenpai_waits")

  -- Panel disappears when a dock opens (e.g. own turn tsumo/ankan choices) and returns when closed.
  g.state.phase = "discard"; g.state.turnSeat = 1; g.state.drawnTile = cid(23,4); g.state.hands[1][#g.state.hands[1] + 1] = cid(23,4); g.state.riichi[1] = 1; g.state.ippatsu[1] = false
  App:Refresh()
  check(tableUI.dock:IsShown(), "riichi winning draw opens compact dock for manual 自摸")
  eq(tableUI.tenpaiShown, false, "wait panel hides while the 自摸 dock occupies the slot")
  eq(#waitFrames(tableUI), 0, "wait tile faces hidden while dock is open")
  local df = tableUI.dockTimerLabel:IsShown()
  check(tableUI.hintLabel:IsShown() and tableUI.hintLabel:GetText():find("立直 · 超时自动摸切", 1, true) ~= nil, "riichi turn hint names auto-tsumogiri at timeout", tableUI.hintLabel:GetText())
end

print("== already-riichi own turn: auto-tsumogiri hint, panel remains, ura dora still hidden ==")
do
  local g = applyState({ hand = hand14, drawnTile = drawn, turnSeat = 1, riichi = { 1,0,0,0 }, ippatsu = { false,false,false,false }, riichiWaits = { {23,26}, nil, nil, nil }, hasDiscarded = { true,false,false,false } })
  g.state.deadWall[6] = cid(4,1)
  App:Refresh()
  check(not tableUI.dock:IsShown(), "riichi turn with only drawn-tile discard needs no action dock")
  eq(tableUI.tenpaiShown, true, "riichi own turn keeps tenpai panel visible in blank lower-right area")
  check(hasLine({ tableUI.prompt:GetText() }, "立直中：自动摸切刚摸到的牌（无可暗杠/自摸）"), "prompt explains immediate auto-tsumogiri when there is no ankan/tsumo choice", tableUI.prompt:GetText())
  check(tableUI.footerLeft:GetText():find("立直后自动摸切（暗杠/自摸手点）", 1, true) ~= nil, "footer summarizes automatic tsumogiri with manual ankan/tsumo", tableUI.footerLeft:GetText())
  check(not tableUI.timerActive and tableUI.timerKind == nil, "forced riichi draw shows no short/long countdown")
  eq(tableUI.hintLabel:GetText(), "立直 · 自动摸切", "riichi hint says automatic tsumogiri (no timeout/clock wording)")
  check(not tableUI:ThinkClockText(UI.time), "forced riichi draw has no clock text")
  check(tableUI.footerRight:GetText():find("最小化自动暂停", 1, true) ~= nil, "practice footer mentions minimize auto-pause", tableUI.footerRight:GetText())
  local hf = handFrameForType(tableUI, 18); hf.scripts.OnEnter(hf)
  local lines = handFrameForType(tableUI, 18).data.tipLines or {}
  check(hasLine(lines, "点击打出"), "riichi drawn tile is still clickable for immediate tsumogiri")
  check(hasLine(lines, "荣和番数：五索 5番、八索 5番"), "riichi own-turn han includes riichi but not hidden ura dora", table.concat(lines, " | "))
  check(hasLine(lines, "自摸番数：五索 6番、八索 6番"), "riichi own-turn tsumo han includes riichi + menzen tsumo, no ura", table.concat(lines, " | "))
  check(hasLine(lines, "（以上未计里宝牌）"), "riichi own-turn tooltip notes ura dora excluded", table.concat(lines, " | "))
  check(not hasLine(lines, "7番") and not hasLine(lines, "8番"), "hidden ura dora never inflates preview han")
  check(tableUI.hoverCard:IsShown(), "rich hover card shown for an already-riichi own turn")
  eq(tableUI.hoverTitle:GetText(), "打出 九筒 后听牌", "already-riichi hover card title")
  eq(tableUI.hoverNote:GetText(), "（以上未计里宝牌）", "rich card notes hidden ura dora when already riichi")
  eq(#hoverFrames(tableUI), 2, "already-riichi rich card has two wait tile faces")
  eq(tableUI.hoverRonLabels[1]:GetText(), "荣和 5番", "already-riichi rich card ron han includes riichi only")
  eq(tableUI.hoverTsumoLabels[1]:GetText(), "自摸 6番", "already-riichi rich card tsumo han includes riichi + tsumo")
  UI:Capture("tenpai_hover_riichi")
  UI:Capture("tenpai_riichi_turn")
end

print("== many waits: 13-sided kokushi uses compact two-row layout inside panel ==")
do
  local kokushi = { cid(1,1), cid(9,1), cid(10,1), cid(18,1), cid(19,1), cid(27,1), cid(28,1), cid(29,1), cid(30,1), cid(31,1), cid(32,1), cid(33,1), cid(34,1) }
  applyState({ hand = kokushi, turnSeat = 2, drawnTile = nil, doraIndicators = {} })
  eq(tableUI.tenpaiShown, true, "13-wait hand shows panel")
  eq(tableUI.tenpaiCount:GetText(), "可胡 13 种", "13-sided kokushi count label")
  local wf = waitFrames(tableUI)
  eq(#wf, 13, "all 13 winning tiles rendered")
  local row1, row2 = 0, 0
  local xs = {}
  for _, w in ipairs(wf) do
    local rb = w.b:Resolve()
    check(rb.left >= 610 and rb.left + w.b:GetWidth() <= 860 and rb.top >= 472 and rb.top + w.b:GetHeight() <= 556, "many-wait tile fits inside panel", tostring(rb.left) .. "," .. tostring(rb.top))
    eq(w.b:GetWidth(), 20, "many-wait tile width20"); eq(w.b:GetHeight(), 27, "many-wait tile height27")
    local y = math.floor(rb.top + 0.5); xs[#xs + 1] = rb.left
    if y == 496 then row1 = row1 + 1 elseif y == 525 then row2 = row2 + 1 end
    check(hasLine(w.d.tipLines, "役满"), "kokushi wait tooltip carries yakuman label", table.concat(w.d.tipLines or {}, " | "))
  end
  eq(row1, 7, "first many-wait row has 7 tiles"); eq(row2, 6, "second many-wait row has 6 tiles")
  table.sort(xs)
  check(xs[1] >= 610 and xs[#xs] <= 840, "many-wait tiles horizontally centered", tostring(xs[1]) .. ".." .. tostring(xs[#xs]))
  UI:Capture("tenpai_waits_many")

  -- Non-tenpai hand hides panel entirely.
  local noten = { cid(1,1), cid(4,2), cid(7,3), cid(10,1), cid(13,2), cid(16,3), cid(19,1), cid(22,2), cid(25,3), cid(28,1), cid(30,2), cid(32,3), cid(34,4) }
  applyState({ hand = noten, turnSeat = 2, drawnTile = nil })
  eq(tableUI.tenpaiShown, false, "non-tenpai hand hides wait panel")
  check(not tableUI.tenpaiBg:IsShown() and not tableUI.tenpaiTitle:IsShown() and not tableUI.tenpaiCount:IsShown(), "panel background/title/count hidden when not tenpai")
  eq(#waitFrames(tableUI), 0, "no wait tiles rendered when not tenpai")
end

print("== rich hover card for 13-sided kokushi waits uses two rows and real tile faces ==")
do
  local kokushi14 = { cid(1,1), cid(1,2), cid(9,1), cid(10,1), cid(18,1), cid(19,1), cid(27,1), cid(28,1), cid(29,1), cid(30,1), cid(31,1), cid(32,1), cid(33,1), cid(34,1) }
  applyState({ hand = kokushi14, turnSeat = 1, drawnTile = cid(1,2), doraIndicators = {} })
  local f = handFrameForType(tableUI, 1)
  check(f ~= nil, "14-tile kokushi fixture has a 1m frame to hover")
  f.scripts.OnEnter(f)
  check(tableUI.hoverCard:IsShown(), "13-wait rich hover card shown")
  eq(tableUI.hoverCount:GetText(), "可胡 13 种", "hover card count for 13-sided kokushi")
  eq(tableUI.hoverTitle:GetText(), "打出 一万 后听牌", "hover card title for kokushi discard")
  local hw = hoverFrames(tableUI)
  eq(#hw, 13, "all 13 wait tile faces drawn in rich hover")
  local crb = tableUI.hoverCard:Resolve()
  local row1, row2 = 0, 0
  for i, w in ipairs(hw) do
    local rb = w.b:Resolve()
    local relY = math.floor(rb.top - crb.top + 0.5)
    if relY == 40 then row1 = row1 + 1 elseif relY == 148 then row2 = row2 + 1 end
    check(tableUI.hoverRonLabels[i]:IsShown() and tableUI.hoverTsumoLabels[i]:IsShown(), "kokushi wait " .. i .. " has both han labels")
    check(tableUI.hoverRonLabels[i]:GetText():find("荣和 ", 1, true) == 1 and tableUI.hoverRonLabels[i]:GetText():find("役满", 1, true) ~= nil, "kokushi ron label shows yakuman", tableUI.hoverRonLabels[i]:GetText())
    check(tableUI.hoverTsumoLabels[i]:GetText():find("自摸 ", 1, true) == 1 and tableUI.hoverTsumoLabels[i]:GetText():find("役满", 1, true) ~= nil, "kokushi tsumo label shows yakuman", tableUI.hoverTsumoLabels[i]:GetText())
    check(w.d.tex.texPath and w.d.tex.texPath:find("tiles.tga", 1, true) ~= nil, "kokushi wait tile draws real atlas face")
  end
  eq(row1, 7, "first hover row has 7 kokushi wait faces")
  eq(row2, 6, "second hover row has 6 kokushi wait faces")
  check(crb.left >= 0 and crb.left + crb.w <= 1024 and crb.top >= 0 and crb.top + crb.h <= 456, "13-wait hover card fits on screen")
  UI:Capture("tenpai_hover_many")
  local f2 = handFrameForType(tableUI, 1); f2.scripts.OnLeave(f2)
  check(not tableUI.hoverCard:IsShown(), "rich hover card hides after leaving 13-wait hover")
end

print(string.format("UI TENPAI: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
