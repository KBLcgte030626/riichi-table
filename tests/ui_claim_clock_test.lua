-- Riichi Table - UI tests for tile-combination claim chooser and per-hand 5s short + 20s long consideration pools.
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local UI = dofile(root .. "/tests/ui_mock.lua")
local App, Session, Game, AI, Util = UI.App, UI.Session, UI.Game, UI.AI, UI.Util
local ns = UI.ns
local Theme, Hand = ns.Theme, ns.Hand
local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function click(btn, label)
  if not btn then error("missing button: " .. tostring(label)) end
  local sc = btn.scripts and btn.scripts.OnClick
  if not sc then error("button has no OnClick: " .. tostring(label)) end
  sc(btn, "LeftButton")
end
local function cid(t, copy) return (t - 1) * 4 + ((copy or 1) - 1) end
local function makeDead()
  return { cid(31, 1), cid(31, 2), cid(31, 3), cid(31, 4), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(30, 1), cid(30, 2) }
end
local function dummyWall(n, tileType)
  local w = {}
  for i = 1, n do w[i] = cid(tileType or 31, (i - 1) % 4 + 1) end
  return w
end
local function fillerHand()
  return { cid(1, 1), cid(1, 2), cid(1, 3), cid(1, 4), cid(9, 1), cid(9, 2), cid(9, 3), cid(9, 4), cid(10, 1), cid(10, 2), cid(10, 3), cid(10, 4), cid(18, 1) }
end
local function setupState(g, t)
  local st = g.state
  st.phase = t.phase or "discard"
  st.turnSeat = t.turnSeat or 1
  st.drawnTile = t.drawnTile
  st.lastDrawSource = t.lastDrawSource or "normal"
  st.isHaitei = false
  st.roundWind = t.roundWind or 0
  st.handNumber = t.handNumber or 1
  st.dealerSeat = t.dealerSeat or 4
  st.honba = 0
  st.riichiSticks = 0
  st.scores = Util.copy(t.scores or { 25000, 25000, 25000, 25000 })
  st.hands = Util.copy(t.hands or { {}, {}, {}, {} })
  st.melds = Util.copy(t.melds or { {}, {}, {}, {} })
  st.discards = Util.copy(t.discards or { {}, {}, {}, {} })
  st.liveWall = Util.copy(t.liveWall or dummyWall(20, 31))
  st.deadWall = makeDead()
  st.doraIndicators = t.doraIndicators or { cid(4, 1) } -- dora is 5m/5p/5s -> badges visible in preview
  st.totalKans = 0
  st.rinshanUsed = 0
  st.ippatsu = { false, false, false, false }
  st.riichi = { 0, 0, 0, 0 }
  st.riichiNew = { false, false, false, false }
  st.riichiWaits = { nil, nil, nil, nil }
  st.tempFuriten = { false, false, false, false }
  st.permFuriten = { false, false, false, false }
  st.hasDiscarded = { false, false, false, false }
  st.anyCall = false
  st.pending = nil
  st.handResult = nil
  st.gameResult = nil
  st.claimSerial = 0
end

UI.time = 50000
local env = {
  myId = "你",
  clock = function() return UI.time end,
  getGroupIds = function() return {} end,
  inGroup = function() return false end,
  newRoomId = function() return "LOCAL" end,
  newSeed = function() return 880001 end,
  notify = function(kind, text) end,
  onChange = function(s) App:OnSessionChanged(s) end,
  comm = { sendGroup = function() end, sendWhisper = function() end },
}
local ses = Session.new(env)
App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
App.root:Show(); App.helpShown = false
App:Refresh()
local lobby = App.lobby
local rules = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
check(ses:CreateLocalPractice(rules), "local practice started for claim UI tests")
App:Refresh()
check(App.table.view:IsShown(), "table visible for claim UI")
local tableUI = App.table

local gameSerial = 0
local function initClaim(hand1, claimed)
  gameSerial = gameSerial + 1
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  local g = Game.new(880100 + gameSerial, ses.room.members, rules)
  local f = fillerHand()
  local h4 = Util.arrayCopy(f); h4[#h4 + 1] = claimed
  Hand.sortHand(hand1)
  setupState(g, {
    phase = "discard", turnSeat = 4, drawnTile = claimed,
    hands = { hand1, Util.arrayCopy(f), Util.arrayCopy(f), h4 },
    liveWall = dummyWall(20, 31), deadWall = makeDead(), doraIndicators = { cid(4, 1) },
  })
  local ok, err = g:apply(4, { type = "discard", tile = claimed })
  if not ok or g.state.phase ~= "claim" then error("failed to create claim state: " .. tostring(err) .. " phase=" .. tostring(g.state.phase)) end
  ses.game = g; ses.gameId = "GCLAIM" .. gameSerial; ses.seq = 1; ses.actionLog = ""; ses.mySeat = 1
  tableUI.riichiMode = false; tableUI:ResetThinkClock()
  ses:PurgeHostTimers()
  ses:_OnHostStateChanged(UI.time)
  App:Refresh()
  return g
end

local function shownClaimButtons()
  local out = {}
  for _, b in ipairs(tableUI.claimButtons) do if b:IsShown() then out[#out + 1] = b end end
  return out
end
local function claimOf(actType, seq)
  for _, b in ipairs(shownClaimButtons()) do
    local sp = b.claimSpec
    if sp and sp.action and sp.action.type == actType and (seq == nil or sp.action.seq == seq) then return b, sp end
  end
  return nil
end
local function cellsOf(sp)
  local out = {}
  for i = 1, #(sp.cells or {}) do out[#out + 1] = sp.cells[i] end
  return out
end
local function checkLayout(label)
  local shown = shownClaimButtons()
  check(#shown > 0, label .. ": claim buttons shown", #shown)
  local compact = tableUI.dockCompact == true
  local bar = tableUI.dock
  local expW, expH = compact and 250 or 1008, compact and 84 or 88
  local expBtnH = compact and 56 or 66
  local expTimerFont = compact and 20 or 24
  local barLeft, barRight = bar:GetLeft(), bar:GetLeft() + bar:GetWidth()
  check(bar:GetWidth() == expW and bar:GetHeight() == expH, label .. ": dock size matches mode", tostring(bar:GetWidth()) .. "x" .. tostring(bar:GetHeight()))
  if compact then
    check(barLeft >= 608 and barRight <= 860 and bar:GetTop() <= 560, label .. ": compact dock sits in the blank lower-right felt", tostring(barLeft) .. "," .. tostring(barRight))
  else
    check(barLeft <= 10 and barRight >= 1014, label .. ": wide dock spans the lower table", tostring(barLeft) .. "," .. tostring(barRight))
  end
  for _, b in ipairs(shown) do
    check(b:GetHeight() == expBtnH, label .. ": claim card height matches dock mode", b:GetHeight())
    check(b:GetWidth() >= 86, label .. ": claim card is wide (>=86px)", b:GetWidth())
    check(b.label.fontSize == 16, label .. ": claim card label uses large 16px bold font", b.label.fontSize)
    local tints = b.tiles or {}
    if tints[1] and tints[1]:IsShown() then
      check(tints[1]:GetWidth() == 24 and tints[1]:GetHeight() == 32, label .. ": claim card tile faces are enlarged to 24x32", tostring(tints[1]:GetWidth()) .. "x" .. tostring(tints[1]:GetHeight()))
    end
  end
  check(tableUI.dockTimerLabel.fontSize == expTimerFont, label .. ": dock countdown font matches dock mode", tableUI.dockTimerLabel.fontSize)
  local prevRight = -math.huge
  for i, b in ipairs(shown) do
    local left, right = b:GetLeft(), b:GetLeft() + b:GetWidth()
    check(left >= barLeft - 0.01, label .. ": button " .. i .. " inside dock left", left)
    check(right <= barRight + 0.01, label .. ": button " .. i .. " inside dock right", right)
    check(left >= prevRight - 0.01, label .. ": button " .. i .. " does not overlap previous", left .. " vs " .. prevRight)
    prevRight = right
  end
  if compact then
    -- Compact dock no longer owns a countdown: the large left-side hint card shows it.
    check(not tableUI.dockTimerLabel:IsShown(), label .. ": compact dock hides its internal timer label")
    check(tableUI.hintLabel:IsShown() and tableUI.hintLabel:GetText():find("考") ~= nil, label .. ": compact mode shows the countdown in the left hint card", tableUI.hintLabel:GetText())
    local hb = tableUI.hintLabel:Resolve()
    check(tableUI.hintLabel.fontSize == 24 and tableUI.hintLabel.justifyH == "LEFT", label .. ": left hint clock is 24px bold and left-aligned", tostring(tableUI.hintLabel.fontSize) .. " " .. tostring(tableUI.hintLabel.justifyH))
    check(hb.left <= 30 and hb.left + hb.w <= 400 and hb.top >= 480 and hb.top + hb.h <= 555, label .. ": left hint clock sits on the lower-left felt", hb.left .. "," .. hb.top .. " " .. hb.w .. "x" .. hb.h)
  elseif tableUI.timerActive and tableUI.timerKind == "claim" then
    check(tableUI.dockTimerLabel:IsShown() and tableUI.dockTimerLabel:GetText():find("考") ~= nil, label .. ": wide dock countdown shown")
    check(tableUI.dockTimerLabel.fontSize == 24, label .. ": wide dock countdown is 24px bold", tableUI.dockTimerLabel.fontSize)
    local timerLeft = tableUI.dockTimerLabel:GetLeft()
    local timerRight = timerLeft + tableUI.dockTimerLabel:GetWidth()
    local firstLeft = shown[1]:GetLeft()
    check(timerLeft <= barLeft + 26, label .. ": wide dock countdown anchored at the left inside the dock", timerLeft)
    check(timerRight <= firstLeft - 2, label .. ": wide claim buttons start to the right of the large timer", timerRight .. " vs " .. firstLeft)
  end
end

print("== claim chooser: ron + three chi combinations + pass (valid winning hand) ==")
do
  -- 234m 678m (waiting on 5m to pair) + 234p + 234s + single 5m; opponent discards red 5m
  local hand1 = { cid(2, 1), cid(3, 1), cid(4, 1), cid(6, 1), cid(7, 1), cid(8, 1), cid(11, 1), cid(12, 1), cid(13, 1), cid(20, 1), cid(21, 1), cid(22, 1), cid(5, 2) }
  local claimed = cid(5, 1) -- red 5m
  local g = initClaim(hand1, claimed)
  check(tableUI.dock:IsShown(), "ron claim: big floating action dock shown")
  check(tableUI.prompt:IsShown() and tableUI.prompt:GetText():find("选择") ~= nil, "ron claim: prompt strip below dock explains choosing")
  check(not tableUI.hintLabel:IsShown(), "ron claim: wide dock countdown replaces the left hint card")
  for _, b in ipairs(tableUI.actionButtons) do check(not b:IsShown(), "ron claim: normal action buttons hidden") end
  local shown = shownClaimButtons()
  eq(#shown, 5, "ron claim: 荣和 + 吃3-4-5 + 吃4-5-6 + 吃5-6-7 + 跳过")
  local ron, rsp = claimOf("ron")
  check(ron ~= nil and rsp.style == "gold", "ron option exists and is gold")
  local cells = cellsOf(rsp)
  eq(#cells, 1, "ron option shows one winning tile"); eq(cells[1], Theme.CellForTile(claimed, true, false), "ron tile is the red 5m cell")
  check(rsp.cells[1] == 35, "ron cell uses derived red five atlas cell", rsp.cells[1])
  local chi3, c3 = claimOf("chi", 3); local chi4, c4 = claimOf("chi", 4); local chi5, c5 = claimOf("chi", 5)
  check(chi3 and chi4 and chi5, "all three chi sequence options present")
  check(table.concat(cellsOf(c3), ",") == "2,3,35", "chi 3-4-5 shows 3m 4m 赤5m", table.concat(cellsOf(c3), ","))
  check(table.concat(cellsOf(c4), ",") == "3,35,5", "chi 4-5-6 shows 4m 赤5m 6m", table.concat(cellsOf(c4), ","))
  check(table.concat(cellsOf(c5), ",") == "35,5,6", "chi 5-6-7 shows 赤5m 6m 7m", table.concat(cellsOf(c5), ","))
  eq(#c3.cells, 3, "chi displays three actual tiles")
  check(c3.tipTitle:find("三万") ~= nil and c3.tipTitle:find("四万") ~= nil and c3.tipTitle:find("五万") ~= nil, "chi tooltip names actual sequence", c3.tipTitle)
  local c3u = Theme.Coords(2); local tex1 = chi3.tiles[1]
  check(math.abs(tex1.coords[1] - c3u) < 1e-9 and tex1:IsShown(), "chi button tile texture drawn with matching atlas coords")
  check(chi3.tiles[4]:IsShown() == false, "unused fourth tile texture hidden")
  local pass, psp = claimOf("pass")
  check(pass ~= nil and #cellsOf(psp) == 0 and pass.label:GetText() == "跳过", "pass option present without tiles")
  check(tableUI.timerActive and tableUI.timerKind == "claim", "ron claim: human claim clock active")
  UI.time = UI.time + 0.0
  tableUI:UpdateClock(UI.time)
  check(tableUI.dockTimerLabel:IsShown() and tableUI.dockTimerLabel:GetText() == "短考 5.0s", "claim clock starts at 短考 5.0s", tableUI.dockTimerLabel:GetText())
  checkLayout("ron claim")
  -- dora corner badges: the discarded 5m (dora type from indicator 4m) in the river and dora hand tiles
  local riverDora, handDora = 0, 0
  for _, item in ipairs(tableUI.pool.items) do
    local f = item.frame
    if f:IsShown() and item.dora then
      check(item.dora.texPath and item.dora.texPath:find("dora_badge.tga") ~= nil, "dora badge uses dora_badge.tga texture")
      if item.dora:IsShown() then
        if f.data and f.data.tipLines and f.data.tipLines[1] == "牌河弃牌" then riverDora = riverDora + 1 end
        if f.data and f.data.tileId then handDora = handDora + 1 end
      end
    end
  end
  eq(riverDora, 1, "discarded red 5m shows a dora corner badge in the river")
  check(handDora >= 1, "hand tiles that are dora (normal/red 5m) show corner badges", handDora)
  UI:Capture("claim_all")
  tableUI:UpdateClock(UI.time + 4.9)
  eq(tableUI.dockTimerLabel:GetText(), "短考 0.1s", "claim clock shows 0.1s left in short phase")
  tableUI:UpdateClock(UI.time + 5.0)
  eq(tableUI.dockTimerLabel:GetText(), "长考 20.0s", "claim clock enters long phase after 5s")
  check(tableUI.dockTimerLabel.color[1] > 0.9 and tableUI.dockTimerLabel.color[2] < 0.8, "long phase timer uses orange color")
  tableUI:UpdateClock(UI.time + 20.5)
  eq(tableUI.dockTimerLabel:GetText(), "长考 4.5s", "claim clock counts down long phase")
  tableUI:UpdateClock(UI.time + 25.0)
  eq(tableUI.dockTimerLabel:GetText(), "长考 0.0s", "claim clock reaches zero")
  check(tableUI.dockTimerLabel.color[2] < 0.5, "expired claim clock turns red")
  tableUI:UpdateClock(UI.time)
  click(ron, "荣和")
  eq(ses.game.state.phase, "handEnd", "clicking tile-pictured 荣和 wins the hand")
  eq(ses.game.state.handResult.type, "win", "ron result type win")
  eq(ses.game.state.handResult.winner, 1, "seat 1 is the winner")
  check(not tableUI.dock:IsShown(), "claim chooser closes after ron")
  check(App.result.frame:IsShown(), "result overlay shown after ron")
  local resultBadges = 0
  for _, item in ipairs(App.result.pool.items) do
    if item.frame:IsShown() and item.dora and item.dora:IsShown() then
      resultBadges = resultBadges + 1
      check(item.dora.texPath and item.dora.texPath:find("dora_badge.tga") ~= nil, "result dora badge texture is dora_badge.tga")
    end
  end
  check(resultBadges >= 1, "winning hand in the result overlay marks its dora tiles with corner badges", resultBadges)
end

print("== claim chooser: ron / pon / kan / three chi / pass (all option cards) ==")
do
  -- three 5m in hand + 3m4m + 6m7m + 234p + 234s: pon, kan and all three chis are possible; adding 5m also completes pair+345+567
  local hand1 = { cid(5, 2), cid(5, 3), cid(5, 4), cid(3, 1), cid(4, 1), cid(6, 1), cid(7, 1), cid(11, 1), cid(12, 1), cid(13, 1), cid(20, 1), cid(21, 1), cid(22, 1) }
  local claimed = cid(5, 1)
  local g = initClaim(hand1, claimed)
  local shown = shownClaimButtons()
  eq(#shown, 7, "all claim types: ron + pon + kan + 3 chi + pass")
  local ron = claimOf("ron"); local pon, psp = claimOf("pon"); local kan, ksp = claimOf("kan")
  local chi3 = claimOf("chi", 3); local chi4 = claimOf("chi", 4); local chi5 = claimOf("chi", 5)
  check(ron and pon and kan and chi3 and chi4 and chi5 and claimOf("pass"), "all seven options present")
  eq(#psp.cells, 3, "pon shows three tile faces"); eq(psp.cells[1], 35, "pon shows called red five"); eq(psp.cells[2], 35, "pon second copy"); eq(psp.cells[3], 35, "pon third copy")
  eq(#ksp.cells, 4, "kan shows four tile faces"); eq(ksp.cells[4], 35, "kan fourth tile is called red five")
  check(ksp.tipTitle:find("明杠") ~= nil and psp.tipTitle:find("碰") ~= nil, "pon/kan tooltips explain meld")
  checkLayout("all options")
  UI:Capture("claim_all")
  click(kan, "明杠")
  eq(ses.game.state.phase, "discard", "after kan the caller must discard")
  eq(ses.game.state.turnSeat, 1, "seat 1 turn after kan")
  check(#ses.game.state.melds[1] >= 1 and ses.game.state.melds[1][1].kind == "minkan", "kan created an open kan meld")
  check(not tableUI.dock:IsShown(), "claim chooser closes after kan")
  local meldDora = false
  for _, item in ipairs(tableUI.pool.items) do
    local f = item.frame
    if f:IsShown() and item.dora and item.dora:IsShown() and f.data and f.data.tipLines and f.data.tipLines[1] and f.data.tipLines[1]:find("明杠") ~= nil then meldDora = true end
  end
  check(meldDora, "own open meld containing red 5m shows the dora corner badge")
end

print("== claim chooser: pon ==")
do
  local hand1 = { cid(5, 2), cid(5, 3), cid(3, 1), cid(4, 1), cid(6, 1), cid(7, 1), cid(11, 1), cid(12, 1), cid(13, 1), cid(20, 1), cid(21, 1), cid(22, 1), cid(28, 1) }
  initClaim(hand1, cid(5, 1))
  local pon = claimOf("pon")
  check(pon ~= nil, "pon option present")
  click(pon, "碰")
  eq(ses.game.state.turnSeat, 1, "seat 1 turn to discard after pon")
  local m = ses.game.state.melds[1][1]
  check(m and m.kind == "pon" and #m.tiles == 3, "pon created three-tile pon meld")
  check(not tableUI.dock:IsShown(), "claim chooser closes after pon")
end

print("== claim chooser: chi sequence pick ==")
do
  -- hand has 3m4m and 6m7m but no 5m: only chi 3-4-5, 4-5-6, 5-6-7 + pass
  local hand1 = { cid(3, 1), cid(4, 1), cid(6, 1), cid(7, 1), cid(11, 1), cid(12, 1), cid(13, 1), cid(20, 1), cid(21, 1), cid(22, 1), cid(28, 1), cid(29, 1), cid(30, 1) }
  initClaim(hand1, cid(5, 1))
  local shown = shownClaimButtons()
  eq(#shown, 4, "chi-only: three chi options + pass")
  check(claimOf("pon") == nil and claimOf("kan") == nil and claimOf("ron") == nil, "chi-only: no pon/kan/ron")
  check(claimOf("chi", 3) and claimOf("chi", 4) and claimOf("chi", 5), "chi-only: all three sequences present")
  local chi4 = claimOf("chi", 4)
  checkLayout("chi only")
  tableUI:UpdateClock(UI.time)
  UI:Capture("claim_chi")
  click(chi4, "吃 4-5-6")
  eq(ses.game.state.turnSeat, 1, "seat 1 turn to discard after chi")
  local m = ses.game.state.melds[1][1]
  check(m and m.kind == "chi" and m.start == 4 and #m.tiles == 3, "clicking chosen tile combination makes the 4-5-6 chi meld", m and m.start)
  check(Hand.typeOf(m.tiles[1]) == 4 and Hand.typeOf(m.tiles[2]) == 5 and Hand.typeOf(m.tiles[3]) == 6, "chi meld tile types are 4m 5m 6m")
  check(not tableUI.dock:IsShown(), "claim chooser closes after chi")
end

print("== compact blank-area dock: single chi + pass (the common 2-choice call) ==")
do
  -- 6m7m in hand (plus unrelated terminals/honours), opponent discards red 5m:
  -- only chi 5-6-7 is possible, no pon / kan / ron -> just 吃 + 跳过.
  local hand1 = { cid(6, 1), cid(7, 1), cid(1, 1), cid(1, 2), cid(9, 1), cid(9, 2), cid(10, 1), cid(10, 2), cid(18, 1), cid(18, 2), cid(27, 1), cid(27, 2), cid(28, 1) }
  initClaim(hand1, cid(5, 1))
  local shown = shownClaimButtons()
  eq(#shown, 2, "compact claim: only one 吃 combination + 跳过")
  local chi5, c5 = claimOf("chi", 5); local pass = claimOf("pass")
  check(chi5 and pass and claimOf("chi", 3) == nil and claimOf("chi", 4) == nil, "compact claim: exactly one chi sequence")
  check(tableUI.dockCompact == true, "two big cards use the compact blank-area dock")
  check(tableUI.dock:GetWidth() == 250 and tableUI.dock:GetHeight() == 84, "compact dock is 250x84")
  check(tableUI.dock:GetLeft() >= 608 and tableUI.dock:GetLeft() + 250 <= 860, "compact dock sits entirely in the lower-right blank felt", tableUI.dock:GetLeft())
  local db = tableUI.dock:Resolve()
  check(db.top >= 468 and db.top + db.h <= 560, "compact dock is above the hand and below the side panels", db.top)
  tableUI:UpdateClock(UI.time)
  eq(tableUI.hintLabel:GetText(), "请响应 · 短考 5.0s", "compact mode shows short clock in the large left hint")
  check(not tableUI.dockTimerLabel:IsShown(), "compact dock has no small internal countdown")
  check(tableUI.hintLabel.fontSize == 24 and tableUI.hintLabel.justifyH == "LEFT", "compact hint clock is 24px bold and left-aligned")
  checkLayout("compact chi+pass")
  UI:Capture("claim_compact")
  tableUI:UpdateClock(UI.time + 5.0)
  eq(tableUI.hintLabel:GetText(), "请响应 · 长考 20.0s", "compact mode left hint enters long phase after short")
  check(tableUI.hintLabel.color[2] < 0.8, "compact long-phase left hint is orange")
  tableUI:UpdateClock(UI.time)
  click(chi5, "吃 5-6-7")
  local m = ses.game.state.melds[1][1]
  check(m and m.kind == "chi" and m.start == 5 and #m.tiles == 3, "clicking compact chi card makes the 5-6-7 chi meld")
  check(not tableUI.dock:IsShown(), "compact dock closes after chi")
end

print("== claim chooser: skip ==")
do
  local hand1 = { cid(5, 2), cid(5, 3), cid(3, 1), cid(4, 1), cid(6, 1), cid(7, 1), cid(11, 1), cid(12, 1), cid(13, 1), cid(20, 1), cid(21, 1), cid(22, 1), cid(28, 1) }
  initClaim(hand1, cid(5, 1))
  local seqBefore = ses.seq
  click(claimOf("pass"), "跳过")
  check(ses.seq > seqBefore, "skip action applied")
  check(#shownClaimButtons() == 0, "claim cards close after skip")
  for _, bb in ipairs(tableUI.actionButtons) do
    if bb:IsShown() then check(bb.label:GetText() == "立直", "after skipping a tenpai hand only the big 立直 action may show", bb.label:GetText()) end
  end
  check(#ses.game.state.melds[1] == 0, "skip leaves hand without melds")
end

print("== discard-turn clock in the table UI (own turn / human opponent / bot) ==")
do
  ses.room.localPractice = true
  local g = ses.game
  -- 14 scattered terminals / honours: no tsumo, riichi, kan or kakan, so the dock stays hidden
  -- 8 distinct terminal/honour types (no kyuushu), plus a simple 5m; no tsumo/riichi/kan/kakan -> dock stays hidden.
  local ownHand = { cid(1, 1), cid(1, 2), cid(9, 1), cid(9, 2), cid(10, 1), cid(10, 2), cid(18, 1), cid(18, 2), cid(19, 1), cid(19, 2), cid(27, 1), cid(28, 1), cid(29, 1), cid(5, 3) }
  local f = fillerHand()
  setupState(g, {
    phase = "discard", turnSeat = 1, drawnTile = cid(22, 1), hands = { ownHand, Util.arrayCopy(f), Util.arrayCopy(f), Util.arrayCopy(f) },
    liveWall = dummyWall(20, 31), deadWall = makeDead(), doraIndicators = { cid(4, 1) },
  })
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }; ses.mySeat = 1; ses.seq = 3; ses.gameId = "GDISCARD"
  tableUI.timerKey = nil; tableUI.timerSeenAt = nil; App:Refresh()
  check(tableUI.timerActive and tableUI.timerKind == "discard", "own discard turn clock active")
  check(not tableUI.dock:IsShown(), "no dock when no extra action buttons are available")
  check(tableUI.hintLabel:IsShown(), "large left hint visible when dock hidden")
  check(tableUI.hintLabel.fontSize == 24 and tableUI.hintLabel.justifyH == "LEFT", "left hint clock is 24px bold, left-aligned", tostring(tableUI.hintLabel.fontSize) .. " " .. tostring(tableUI.hintLabel.justifyH))
  do
    local hb = tableUI.hintLabel:Resolve()
    check(hb.left <= 30 and hb.left + hb.w <= 400 and hb.top >= 480 and hb.top + hb.h <= 555, "left hint clock sits on the lower-left felt", hb.left .. "," .. hb.top .. " " .. hb.w .. "x" .. hb.h)
  end
  -- reopening / refreshing must keep the original observation time (hidden-window tracking)
  local ownSeenAt = tableUI.timerSeenAt
  UI.time = UI.time + 2.0
  tableUI:ObserveDecision(UI.time)
  App:Refresh()
  check(tableUI.timerSeenAt == ownSeenAt, "refresh keeps clock start recorded by hidden observation")
  tableUI:UpdateClock(UI.time)
  eq(tableUI.hintLabel:GetText(), "你的回合 · 短考 3.0s", "clock continues from original start after refresh")
  UI.time = ownSeenAt
  tableUI.timerKey = nil; tableUI.timerSeenAt = nil; App:Refresh()
  tableUI:UpdateClock(UI.time)
  check(tableUI.hintLabel:IsShown() and tableUI.hintLabel:GetText() == "你的回合 · 短考 5.0s", "own turn hint shows short clock", tableUI.hintLabel:GetText())
  tableUI:UpdateClock(UI.time + 5.0)
  check(tableUI.hintLabel:GetText() == "你的回合 · 长考 20.0s", "own turn hint enters long clock after 5s", tableUI.hintLabel:GetText())
  tableUI:UpdateClock(UI.time + 24.5)
  check(tableUI.hintLabel:GetText() == "你的回合 · 长考 0.5s", "own turn hint counts down long clock", tableUI.hintLabel:GetText())
  -- all hand tiles still use the enlarged 52x69 size
  local big = 0
  for _, item in ipairs(tableUI.pool.items) do
    local b = item.frame
    if b:IsShown() and b.data and b.data.tileId then
      if b:GetWidth() == 52 and b:GetHeight() == 69 then big = big + 1 end
      check(item.dora ~= nil, "tile pool item has dora badge texture")
    end
  end
  eq(big, 14, "all 14 hand tiles use enlarged 52x69 size")
  -- a bot's turn: no human clock, hint says computer thinking
  setupState(g, {
    phase = "discard", turnSeat = 2, drawnTile = cid(22, 1), hands = { Util.arrayCopy(f), ownHand, Util.arrayCopy(f), Util.arrayCopy(f) },
    liveWall = dummyWall(20, 31), deadWall = makeDead(), doraIndicators = { cid(4, 1) },
  })
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  tableUI.timerKey = nil; tableUI.timerSeenAt = nil; App:Refresh()
  tableUI:UpdateClock(UI.time + 1.0)
  check(not tableUI.timerActive, "bot discard turn has no human clock")
  check(tableUI.hintLabel:GetText() == "电脑思考中", "bot turn hint shows 电脑思考中", tableUI.hintLabel:GetText())
  -- a human opponent's turn in a network room: no local countdown is shown
  ses.room.localPractice = false
  ses.room.members = { "你", "队友甲", "队友乙", "队友丙" }
  ses.room.hostId = "队友甲"
  ses.mySeat = 1
  ses.autoSeats = {}
  tableUI.timerKey = nil; tableUI.timerSeenAt = nil; App:Refresh()
  check(not tableUI.timerActive and tableUI.timerKind == nil, "human opponent turn has no local countdown")
  check(tableUI:ThinkClockText(UI.time) == nil, "human opponent turn exposes no ThinkClockText")
  check(tableUI.thinkClock:Entry(2) ~= nil, "opponent clock still tracked silently for their long pool")
  tableUI:UpdateClock(UI.time)
  check(tableUI.hintLabel:GetText() == "等待出牌", "human opponent hint shows no countdown text", tableUI.hintLabel:GetText())
  tableUI:UpdateClock(UI.time + 6.2)
  check(tableUI.hintLabel:GetText() == "等待出牌", "human opponent hint still has no long clock after 6s", tableUI.hintLabel:GetText())
  check(not tableUI.hintLabel:GetText():find("考", 1, true), "opponent turn hint never contains a consideration countdown")
end

print("== big floating action dock: 自摸 / 立直 buttons are large and in the blank felt ==")
do
  ses.room.localPractice = true
  ses.room.members = { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }
  ses.room.hostId = "你"; ses.mySeat = 1; ses.autoSeats = { [2] = true, [3] = true, [4] = true }; ses.room.status = "playing"
  local g = ses.game
  local f = fillerHand()
  -- 234m 678m 234p 234s + 5m, drawn normal 5m: tsumo is available and discarding a 5m leaves tanki tenpai for riichi
  local ownHand = { cid(2, 1), cid(3, 1), cid(4, 1), cid(6, 1), cid(7, 1), cid(8, 1), cid(11, 1), cid(12, 1), cid(13, 1), cid(20, 1), cid(21, 1), cid(22, 1), cid(5, 1), cid(5, 2) }
  Hand.sortHand(ownHand)
  setupState(g, {
    phase = "discard", turnSeat = 1, drawnTile = cid(5, 2), hands = { ownHand, Util.arrayCopy(f), Util.arrayCopy(f), Util.arrayCopy(f) },
    liveWall = dummyWall(20, 31), deadWall = makeDead(), doraIndicators = { cid(4, 1) },
  })
  ses.seq = 7; ses.gameId = "GDOCK"; ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  tableUI.timerKey = nil; tableUI.timerSeenAt = nil; tableUI.riichiMode = false; App:Refresh()
  check(tableUI.dock:IsShown(), "action dock shown for tsumo/riichi turn")
  check(tableUI.dockCompact == true, "two actions fit the compact blank-area dock")
  check(tableUI.dock:GetWidth() == 250 and tableUI.dock:GetHeight() == 84, "compact action dock is 250x84")
  check(tableUI.dock:GetLeft() >= 608 and tableUI.dock:GetLeft() + 250 <= 860, "compact action dock sits in the lower-right blank felt")
  check(not tableUI.dockTimerLabel:IsShown(), "compact action dock has no small internal countdown")
  check(tableUI.hintLabel:IsShown(), "large left hint stays visible beside compact action dock")
  check(tableUI.prompt:IsShown(), "prompt strip below dock still visible")
  local shown = {}
  local tsumoBtn, riichiBtn
  for _, b in ipairs(tableUI.actionButtons) do
    if b:IsShown() then
      shown[#shown + 1] = b
      if b.label:GetText() == "自摸" then tsumoBtn = b elseif b.label:GetText() == "立直" then riichiBtn = b end
    end
  end
  check(tsumoBtn ~= nil and riichiBtn ~= nil, "dock shows 自摸 and 立直 for this hand", #shown)
  check(#shown == 2, "exactly two large action buttons in this turn", #shown)
  local dockLeft, dockRight = tableUI.dock:GetLeft(), tableUI.dock:GetLeft() + tableUI.dock:GetWidth()
  local prevRight = -math.huge
  for _, b in ipairs(shown) do
    local l, r = b:GetLeft(), b:GetLeft() + b:GetWidth()
    check(b:GetHeight() == 56, "compact action button is 56px tall (old bar was 34px)", b:GetHeight())
    check(b:GetWidth() >= 108, "compact action button is at least 108px wide", b:GetWidth())
    check(b.label.fontSize == 18, "compact action label uses 18px bold font", b.label.fontSize)
    check(b.style == "big_gold" or b.style == "big_green" or b.style == "big_dark", "action button uses big skin texture", b.style)
    check(l >= dockLeft and r <= dockRight, "action button sits inside floating dock", l .. "," .. r)
    check(l >= prevRight - 0.01, "action buttons do not overlap")
    prevRight = r
  end
  check(tsumoBtn.style == "big_gold", "自摸 uses big gold skin")
  check(riichiBtn.style == "big_green", "立直 uses big green skin")
  check(tableUI.hintLabel.fontSize == 24, "compact-dock mode uses the 24px left hint clock")
  tableUI:UpdateClock(UI.time)
  eq(tableUI.hintLabel:GetText(), "你的回合 · 短考 5.0s", "compact action dock starts at 短考 5.0s in the left hint")
  tableUI:UpdateClock(UI.time + 5.1)
  eq(tableUI.hintLabel:GetText(), "你的回合 · 长考 19.9s", "compact action dock left hint enters long phase after short")
  tableUI:UpdateClock(UI.time)
  -- enlarged hand + dora corner badges (normal 5m and red 5m; indicator 4m)
  local big, badgeCount = 0, 0
  for _, item in ipairs(tableUI.pool.items) do
    local b = item.frame
    if b:IsShown() and b.data and b.data.tileId then
      if b:GetWidth() == 52 and b:GetHeight() == 69 then big = big + 1 end
      if item.dora and item.dora:IsShown() then badgeCount = badgeCount + 1 end
    end
  end
  eq(big, 14, "all 14 hand tiles use 52x69 size")
  eq(badgeCount, 2, "normal 5m and red 5m both carry gold dora badges")
  UI:Capture("action_dock")
  -- big 立直 toggles riichi mode and shows a big 取消立直 button
  click(riichiBtn, "立直")
  check(tableUI.riichiMode == true, "clicking big 立直 enters riichi mode")
  local cancelBtn
  for _, b in ipairs(tableUI.actionButtons) do if b:IsShown() and b.label:GetText() == "取消立直" then cancelBtn = b end end
  check(cancelBtn ~= nil and cancelBtn:GetHeight() == 56 and cancelBtn.style == "big_dark" and cancelBtn.label.fontSize == 18, "cancel riichi also shown as a large dock button")
  check(tableUI.prompt:IsShown() and tableUI.prompt:GetText():find("立直") ~= nil, "prompt explains riichi declaration mode")
  click(cancelBtn, "取消立直")
  check(tableUI.riichiMode == false, "clicking big 取消立直 leaves riichi mode")
end

print("== wide dock: many turn actions stay large, inside the dock and non-overlapping ==")
do
  tableUI:ResetThinkClock()
  tableUI.timerActive = true; tableUI.timerKind = "discard"
  tableUI.timerKey = "wide-test"; tableUI.timerSeenAt = UI.time; tableUI.timerLongAtStart = 20
  local specs = {
    { text = "自摸", style = "gold" }, { text = "立直", style = "green" },
    { text = "暗杠 五万", style = "green" }, { text = "暗杠 九筒", style = "green" },
    { text = "加杠 五万", style = "green" }, { text = "加杠 九筒", style = "green" },
    { text = "取消立直", style = "dark" }, { text = "自摸", style = "gold" },
  }
  tableUI:LayoutDockActions(specs)
  check(tableUI.dockCompact == false, "three or more actions expand to the wide dock")
  check(tableUI.dock:GetWidth() == 1008 and tableUI.dock:GetHeight() == 88, "wide dock is 1008x88")
  local dockLeft, dockRight = tableUI.dock:GetLeft(), tableUI.dock:GetLeft() + tableUI.dock:GetWidth()
  local prevRight = -math.huge
  local shownActions = 0
  local firstActionLeft
  for _, b in ipairs(tableUI.actionButtons) do
    if b:IsShown() then
      shownActions = shownActions + 1
      local l, r = b:GetLeft(), b:GetLeft() + b:GetWidth()
      if not firstActionLeft then firstActionLeft = l end
      check(b:GetHeight() == 64, "wide action button stays 64px tall even with 8 actions", b:GetHeight())
      check(b:GetWidth() >= 94, "wide action button stays at least 94px wide", b:GetWidth())
      check(b.label.fontSize and b.label.fontSize >= 15, "wide action font stays >=15px", b.label.fontSize)
      check(l >= dockLeft - 0.01 and r <= dockRight + 0.01, "wide action inside dock")
      check(l >= prevRight - 0.01, "wide actions do not overlap", l .. " vs " .. prevRight)
      prevRight = r
    end
  end
  eq(shownActions, 8, "all eight large action buttons shown")
  check(tableUI.dockTimerLabel.fontSize == 24 and tableUI.dockTimerLabel:IsShown(), "wide dock timer visible at 24px bold")
  check(tableUI.dockTimerLabel:GetLeft() <= dockLeft + 26, "wide dock timer sits on the left inside the dock", tableUI.dockTimerLabel:GetLeft())
  check(tableUI.dockTimerLabel:GetLeft() + tableUI.dockTimerLabel:GetWidth() <= firstActionLeft - 2, "wide actions clear the left countdown column", tostring(tableUI.dockTimerLabel:GetLeft() + tableUI.dockTimerLabel:GetWidth()) .. " vs " .. tostring(firstActionLeft))
  tableUI:UpdateClock(UI.time)
  check(tableUI.dockTimerLabel:GetText() == "短考 5.0s", "wide dock timer still updates", tableUI.dockTimerLabel:GetText())
  tableUI:LayoutDock()
  check(not tableUI.dock:IsShown(), "LayoutDock hides dock and buttons")
end

print("== privacy: non-claimers see no waiting-other-players / response labels or claim clock ==")
do
  UI.time = 51000
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  local g = Game.new(881500, ses.room.members, rules)
  local h1 = fillerHand()
  local h2 = fillerHand(); h2[12] = cid(5, 1); h2[13] = cid(5, 2); Hand.sortHand(h2)
  local h4 = fillerHand(); h4[#h4 + 1] = cid(5, 3); Hand.sortHand(h4)
  setupState(g, { phase = "discard", turnSeat = 4, drawnTile = cid(5, 3), hands = { h1, h2, fillerHand(), h4 },
    liveWall = dummyWall(20, 31), deadWall = makeDead(), doraIndicators = { cid(4, 1) } })
  local okc, errc = g:apply(4, { type = "discard", tile = cid(5, 3) })
  check(okc and g.state.phase == "claim", "privacy setup: seat2 has a pon claim waiting", errc)
  check(#g.state.pending.waiting == 1 and g.state.pending.waiting[1] == 2 and g.state.pending.actions[2] ~= nil, "privacy setup: only seat2 is considering a call")
  ses.game = g; ses.gameId = "GPRIVACY"; ses.seq = 1; ses.actionLog = ""; ses.mySeat = 1
  tableUI.riichiMode = false; tableUI.timerKey = nil; tableUI.timerSeenAt = nil; tableUI.timerActive = false; tableUI.timerKind = nil
  ses:PurgeHostTimers(); ses:_OnHostStateChanged(UI.time)
  App:Refresh()
  -- Seat 1 cannot call: the table must reveal nothing about seat 2's private decision.
  check(not tableUI.prompt:IsShown() and tableUI.prompt:GetText() == "", "no waiting-for-other-players prompt for a non-claimer", tableUI.prompt:GetText())
  check(tableUI.hintLabel:GetText() == "", "no waiting-response / waiting-bot hint for a non-claimer", tableUI.hintLabel:GetText())
  check(not tableUI.dock:IsShown(), "no action / claim dock for a non-claimer")
  eq(#shownClaimButtons(), 0, "no claim cards for a non-claimer")
  local actionShown = 0
  for _, b in ipairs(tableUI.actionButtons) do if b:IsShown() then actionShown = actionShown + 1 end end
  eq(actionShown, 0, "no action buttons for a non-claimer")
  local wl = tableUI.wallLabel:GetText()
  check(not wl:find("鸣牌") and not wl:find("等待"), "center wall label does not expose an open call window", wl)
  local sub2 = tableUI:SeatSubText(g.state, 2, false)
  check(not sub2:find("响应") and not sub2:find("等待"), "other claimant is not labeled 响应中 / 等待", sub2)
  check(tableUI:SeatSubText(g.state, 4, false):find("出牌") ~= nil, "public discarder tag still shown")
  UI:Capture("privacy_claim")
  check(tableUI.timerActive == false and tableUI.timerKind == nil, "non-claimer receives no claim decision clock")
  check(tableUI:ThinkClockText(UI.time) == nil, "non-claimer has no ThinkClockText")
  tableUI:UpdateClock(UI.time)
  eq(tableUI.hintLabel:GetText(), "", "clock update leaves non-claimer hint empty")
  tableUI:ObserveDecision(UI.time + 3.0)
  check(tableUI.timerActive == false and tableUI.timerKey == nil, "ObserveDecision keeps claim clock private to the claimant")
  tableUI:UpdateClock(UI.time + 3.0)
  eq(tableUI.hintLabel:GetText(), "", "no countdown appears for a non-claimer after observe")
  check(not tableUI.prompt:IsShown(), "non-claimer prompt stays hidden while observing")

  -- The online 1-3s pause phase is equally neutral (no pending / waiting / 鸣牌中 labels).
  g.state.phase = "discardPause"; g.state.pending = nil; g.state.discardPause = { from = 4, tile = cid(5, 3), actions = {}, waiting = {} }
  tableUI.timerKey = nil; tableUI.timerSeenAt = nil; tableUI.timerActive = false; tableUI.timerKind = nil
  App:Refresh()
  tableUI:ObserveDecision(UI.time + 3.1); tableUI:UpdateClock(UI.time + 3.1)
  check(not tableUI.prompt:IsShown() and tableUI.prompt:GetText() == "", "discardPause prompt stays blank")
  eq(tableUI.hintLabel:GetText(), "", "discardPause hint stays blank")
  check(not tableUI.dock:IsShown(), "discardPause dock stays hidden")
  wl = tableUI.wallLabel:GetText()
  check(not wl:find("鸣牌") and not wl:find("等待"), "discardPause center label does not leak", wl)
  sub2 = tableUI:SeatSubText(g.state, 2, false)
  check(not sub2:find("响应") and not sub2:find("等待"), "discardPause seat tag does not leak", sub2)
  check(tableUI.timerActive == false, "discardPause has no decision clock")
end

print("== per-hand long pool in table UI: carries across decisions, stops at short-only when empty, resets on redeal ==")
do
  UI.time = 70000
  local t0 = UI.time
  ses.room.localPractice = true
  ses.room.members = { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }
  ses.room.hostId = "你"; ses.room.status = "playing"; ses.mySeat = 1
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  local g = Game.new(990001, ses.room.members, rules)
  local f = fillerHand()
  local ownHand = { cid(1, 1), cid(1, 2), cid(9, 1), cid(9, 2), cid(10, 1), cid(10, 2), cid(18, 1), cid(18, 2), cid(19, 1), cid(19, 2), cid(27, 1), cid(28, 1), cid(29, 1), cid(5, 3) }
  Hand.sortHand(ownHand)
  setupState(g, {
    phase = "discard", turnSeat = 1, drawnTile = cid(22, 1),
    hands = { ownHand, Util.arrayCopy(f), Util.arrayCopy(f), Util.arrayCopy(f) },
    liveWall = dummyWall(20, 31), deadWall = makeDead(), doraIndicators = { cid(4, 1) },
  })
  g.state.handSerial = 1
  ses.game = g; ses.gameId = "GPOOLUI"; ses.seq = 1; ses.actionLog = ""
  ses.thinkClock = ns.ThinkClock.new(); tableUI:ResetThinkClock()
  ses:PurgeHostTimers(); ses:_OnHostStateChanged(t0); App:Refresh()
  check(tableUI.hintLabel:IsShown() and tableUI.hintLabel.fontSize == 24, "pool UI: left hint is the visible 24px clock")
  check(tableUI.hintBg:IsShown() and tableUI.hintAccent:IsShown(), "pool UI: left clock background card visible with hint")
  eq(tableUI.hintLabel:GetText(), "你的回合 · 短考 5.0s", "pool UI: first decision starts at short 5.0s")
  check(math.abs(ses.turnDeadline - (t0 + 25.0)) < 1e-6, "pool host: first decision of hand gets 25s (5s short + 20s long)", tostring(ses.turnDeadline))
  -- Next own decision at t0+8: previous lasted 8s -> 3s beyond short -> long pool 17s.
  local function nextOwnDecision(now)
    UI.time = now
    local st = g.state
    st.phase = "discard"; st.turnSeat = 1; st.pending = nil; st.handResult = nil
    st.discards[1] = st.discards[1] or {}
    st.discards[1][#st.discards[1] + 1] = { tile = cid(5, 3) }
    st.drawnTile = cid(27, 1)
    st.liveWall = dummyWall(20 - #st.discards[1], 31)
    ses:_OnHostStateChanged(now)
    App:Refresh()
  end
  nextOwnDecision(t0 + 8.0)
  check(math.abs(ses.thinkClock.pools[1] - 17.0) < 1e-6, "pool host: 8s decision consumes 3s of long pool", tostring(ses.thinkClock.pools[1]))
  check(math.abs(tableUI.thinkClock.pools[1] - 17.0) < 1e-6, "pool UI: same 3s consumption tracked for display", tostring(tableUI.thinkClock.pools[1]))
  check(math.abs(ses.turnDeadline - (t0 + 8.0 + 22.0)) < 1e-6, "pool host: next decision budget is 22s (5s short + 17s remaining long)", tostring(ses.turnDeadline))
  eq(tableUI.hintLabel:GetText(), "你的回合 · 短考 5.0s", "pool UI: fresh short 5.0s for the next decision")
  tableUI:UpdateClock(t0 + 13.0)
  eq(tableUI.hintLabel:GetText(), "你的回合 · 长考 17.0s", "pool UI: long phase shows carried 17.0s remaining, not 20.0s")
  nextOwnDecision(t0 + 20.0) -- previous lasted 12s -> used 7s -> pool 10s
  check(math.abs(ses.thinkClock.pools[1] - 10.0) < 1e-6 and math.abs(tableUI.thinkClock.pools[1] - 10.0) < 1e-6, "pool: a 12s decision consumes 7s, leaving 10s in both host and UI clocks", tostring(ses.thinkClock.pools[1]) .. "/" .. tostring(tableUI.thinkClock.pools[1]))
  check(math.abs(ses.turnDeadline - (t0 + 35.0)) < 1e-6, "pool host: remaining 10s long + 5s short gives 15s budget", tostring(ses.turnDeadline))
  tableUI:UpdateClock(t0 + 25.0)
  eq(tableUI.hintLabel:GetText(), "你的回合 · 长考 10.0s", "pool UI: long phase now shows the remaining 10.0s hand pool")
  nextOwnDecision(t0 + 35.0) -- previous lasted 15s -> used 10s -> pool 0s
  check(math.abs(ses.thinkClock.pools[1]) < 1e-6 and math.abs(tableUI.thinkClock.pools[1]) < 1e-6, "pool: long allowance reaches zero after 20s total across decisions", tostring(ses.thinkClock.pools[1]) .. "/" .. tostring(tableUI.thinkClock.pools[1]))
  check(math.abs(ses.turnDeadline - (t0 + 40.0)) < 1e-6, "pool host: exhausted seat gets only 5s short deadline", tostring(ses.turnDeadline))
  eq(tableUI.hintLabel:GetText(), "你的回合 · 短考 5.0s", "pool UI: exhausted seat still gets a fresh short 5.0s")
  tableUI:UpdateClock(t0 + 38.0)
  eq(tableUI.hintLabel:GetText(), "你的回合 · 短考 2.0s", "pool UI: exhausted seat counts down short only")
  local overText, overPhase = tableUI:ThinkClockText(t0 + 40.0)
  eq(overText, "短考 0.0s", "pool UI: exhausted seat expiry reports 短考 0.0s, not 长考 0.0s")
  eq(overPhase, "over", "pool UI: exhausted expiry is over phase")
  tableUI:UpdateClock(t0 + 40.0)
  eq(tableUI.hintLabel:GetText(), "你的回合 · 短考 0.0s", "pool UI: hint at exhausted expiry stays short-only")
  check(tableUI.hintLabel.color[1] > 0.9 and tableUI.hintLabel.color[2] < 0.5, "pool UI: expired short clock turns red")
  check(not tableUI.hintLabel:GetText():find("长考"), "pool UI: no long-phase text once the pool is spent")
  -- Next hand (same game, new handSerial): all long pools return to 20s.
  UI.time = t0 + 45.0
  local st = g.state
  st.handSerial = 2; st.phase = "discard"; st.turnSeat = 1; st.pending = nil; st.handResult = nil
  st.discards = { {}, {}, {}, {} }; st.drawnTile = cid(9, 1); st.liveWall = dummyWall(20, 31)
  ses:_OnHostStateChanged(UI.time); App:Refresh()
  check(math.abs(ses.thinkClock.pools[1] - 20.0) < 1e-6 and math.abs(tableUI.thinkClock.pools[1] - 20.0) < 1e-6, "pool reset: redeal restores 20s long pool for host and UI", tostring(ses.thinkClock.pools[1]) .. "/" .. tostring(tableUI.thinkClock.pools[1]))
  check(math.abs(ses.turnDeadline - (UI.time + 25.0)) < 1e-6, "pool reset: first decision of new hand gets the full 25s again", tostring(ses.turnDeadline))
  eq(tableUI.hintLabel:GetText(), "你的回合 · 短考 5.0s", "pool reset: new hand starts a fresh short clock")
  tableUI:UpdateClock(UI.time + 5.0)
  eq(tableUI.hintLabel:GetText(), "你的回合 · 长考 20.0s", "pool reset: new hand long clock is back to 20.0s")
end

print("== host timeout after exhaustion: auto-discard at short deadline, slower than 5s does nothing ==")
do
  local t = 80000; UI.time = t
  ses.room.localPractice = true
  ses.room.members = { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }
  ses.room.hostId = "你"; ses.room.status = "playing"; ses.mySeat = 1
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  local g = Game.new(990002, ses.room.members, rules)
  local f = fillerHand()
  local ownHand = { cid(1, 1), cid(1, 2), cid(9, 1), cid(9, 2), cid(10, 1), cid(10, 2), cid(18, 1), cid(18, 2), cid(19, 1), cid(19, 2), cid(27, 1), cid(28, 1), cid(29, 1), cid(5, 3) }
  Hand.sortHand(ownHand)
  setupState(g, {
    phase = "discard", turnSeat = 1, drawnTile = cid(5, 3),
    hands = { ownHand, Util.arrayCopy(f), Util.arrayCopy(f), Util.arrayCopy(f) },
    liveWall = dummyWall(20, 31), deadWall = makeDead(), doraIndicators = { cid(4, 1) },
  })
  g.state.handSerial = 1
  ses.game = g; ses.gameId = "GHOSTSHORT"; ses.seq = 1; ses.actionLog = ""
  ses.thinkClock = ns.ThinkClock.new()
  ses.thinkClock:Update("GHOSTSHORT:1", {}, t)
  ses.thinkClock.pools[1] = 0
  ses:PurgeHostTimers(); ses:_OnHostStateChanged(t)
  check(math.abs(ses.turnDeadline - (t + 5.0)) < 1e-6, "exhausted host deadline is exactly 5s", tostring(ses.turnDeadline))
  local seq0 = ses.seq
  UI.time = t + 4.99; ses:_HostTick(UI.time)
  check(ses.seq == seq0 and g.state.phase == "discard" and g.state.turnSeat == 1 and #(g.state.discards[1] or {}) == 0, "exhausted host waits through the 5s short window")
  UI.time = t + 5.0; ses:_HostTick(UI.time)
  check(ses.seq > seq0, "at t+5.0 host applies automatic timeout discard", tostring(ses.seq) .. " vs " .. tostring(seq0))
  eq(#(g.state.discards[1] or {}), 1, "timeout discard landed in seat 1 river")
  check(math.abs(ses.thinkClock.pools[1]) < 1e-6, "exhausted pool stays zero after timeout discard", tostring(ses.thinkClock.pools[1]))
end

print("== per-seat claim deadlines follow each seat's own remaining long pool ==")
do
  local t = 80500
  ses.room.localPractice = false
  ses.room.members = { "你", "队友乙", "__bot_bailu", "__bot_xuanshuang" }
  ses.room.hostId = "你"; ses.room.status = "playing"; ses.mySeat = 1
  ses.autoSeats = { [3] = true, [4] = true }; ses.gameId = "GHOSTMULTI"; ses.seq = 1
  local p = { kind = "pon", from = 4, tile = cid(5, 1), waiting = { 1, 2 }, responses = {}, actions = { [1] = { { type = "pass" } }, [2] = { { type = "pass" } } } }
  ses.game = { state = { phase = "claim", handSerial = 1, claimSerial = 9, pending = p } }
  ses.thinkClock = ns.ThinkClock.new()
  ses.thinkClock:Update("GHOSTMULTI:1", {}, t)
  ses.thinkClock.pools[1] = 0
  ses.thinkClock.pools[2] = 7
  ses:PurgeHostTimers(); ses:_OnHostStateChanged(t)
  check(math.abs((ses.claimDeadlines[1] or -1) - (t + 5.0)) < 1e-6, "claim seat 1 (pool 0) gets a 5s short-only deadline", tostring(ses.claimDeadlines[1]))
  check(math.abs((ses.claimDeadlines[2] or -1) - (t + 12.0)) < 1e-6, "claim seat 2 (7s long left) gets a 12s deadline", tostring(ses.claimDeadlines[2]))
  check(math.abs((ses.claimDeadline or -1) - (t + 12.0)) < 1e-6, "legacy claimDeadline is the latest human deadline", tostring(ses.claimDeadline))
  check(ses.claimDeadlines[3] == nil and ses.claimDeadlines[4] == nil, "auto seats do not get human claim deadlines")
  p.responses[1] = { type = "pass" }
  ses:_OnHostStateChanged(t + 1.0)
  check(ses.claimDeadlines[1] == nil, "responded seat 1 has no deadline while seat 2 still deciding")
  check(math.abs((ses.claimDeadlines[2] or -1) - (t + 12.0)) < 1e-6, "remaining claimer 2 keeps original deadline")
  check(math.abs(ses.thinkClock.pools[1]) < 1e-6 and math.abs(ses.thinkClock.pools[2] - 7.0) < 1e-6, "responding under short does not consume seat 2's long pool", tostring(ses.thinkClock.pools[1]) .. "/" .. tostring(ses.thinkClock.pools[2]))
end

print("== claim window after pool exhaustion: host auto-passes claimant at 5s short deadline ==")
do
  local t = 81000; UI.time = t
  ses.room.localPractice = true
  ses.room.members = { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }
  ses.room.hostId = "你"; ses.room.status = "playing"; ses.mySeat = 1
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  local hand1 = { cid(2, 1), cid(3, 1), cid(4, 1), cid(6, 1), cid(7, 1), cid(8, 1), cid(11, 1), cid(12, 1), cid(13, 1), cid(20, 1), cid(21, 1), cid(22, 1), cid(5, 2) }
  Hand.sortHand(hand1)
  local claimed = cid(5, 1)
  local f = fillerHand()
  local h4 = Util.arrayCopy(f); h4[#h4 + 1] = claimed
  local g = Game.new(990003, ses.room.members, rules)
  setupState(g, {
    phase = "discard", turnSeat = 4, drawnTile = claimed,
    hands = { hand1, Util.arrayCopy(f), Util.arrayCopy(f), h4 },
    liveWall = dummyWall(20, 31), deadWall = makeDead(), doraIndicators = { cid(4, 1) },
  })
  g.state.handSerial = 1
  local ok, err = g:apply(4, { type = "discard", tile = claimed })
  check(ok and g.state.phase == "claim" and g.state.pending ~= nil, "claim timeout setup: seat 4 discard opens call window", tostring(err) .. " phase=" .. tostring(g.state.phase))
  local p = g.state.pending
  check(p and p.waiting and p.waiting[1] == 1, "claim timeout setup: human seat 1 is the only waiting caller")
  ses.game = g; ses.gameId = "GHOSTCLAIM"; ses.seq = 1; ses.actionLog = ""
  ses.thinkClock = ns.ThinkClock.new()
  ses.thinkClock:Update("GHOSTCLAIM:1", {}, t)
  ses.thinkClock.pools[1] = 0
  ses:PurgeHostTimers(); ses:_OnHostStateChanged(t)
  check(math.abs((ses.claimDeadlines[1] or -1) - (t + 5.0)) < 1e-6, "exhausted claim deadline is exactly 5s", tostring(ses.claimDeadlines[1]))
  local seq0 = ses.seq
  UI.time = t + 4.99; ses:_HostTick(UI.time)
  check(ses.seq == seq0 and g.state.phase == "claim" and not p.responses[1], "exhausted claimant is not auto-passed before the 5s short window ends")
  UI.time = t + 5.0; ses:_HostTick(UI.time)
  check(ses.seq > seq0, "at t+5.0 host auto-passes the exhausted claimant", tostring(ses.seq) .. " vs " .. tostring(seq0))
  check(p.responses[1] == "pass" or g.state.pending ~= p or g.state.phase ~= "claim", "claim timeout recorded a pass for seat 1", tostring(p.responses and p.responses[1]))
end

print(string.format("CLAIM+CLOCK UI: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
