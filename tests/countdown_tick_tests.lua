-- Riichi Table - forced riichi auto-tsumogiri, final-3s countdown ticks, own-turn-only timer tests
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local UI = dofile(root .. "/tests/ui_mock.lua")
local App, Session, Game, Util = UI.App, UI.Session, UI.Game, UI.Util
local ns = UI.ns
local ThinkClock, Sound, Hand = ns.ThinkClock, ns.Sound, ns.Hand
local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function near(a, b, eps) return a and b and math.abs(a - b) <= (eps or 1e-6) end
local function cid(t, copy) return (t - 1) * 4 + ((copy or 1) - 1) end
local function hasAction(actions, typ, tileType)
  for _, a in ipairs(actions or {}) do
    if a.type == typ and (tileType == nil or Hand.typeOf(a.tile or 0) == tileType) then return true end
  end
  return false
end
local rules = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
local function dummyWall(n, tileType)
  local w = {}; for i = 1, n do w[i] = cid(tileType or 31, (i - 1) % 4 + 1) end; return w
end
local function makeDead()
  local d = {}; for i = 1, 14 do d[i] = cid(31, (i - 1) % 4 + 1) end; return d
end
local function setupState(g, t)
  local st = g.state
  st.phase = t.phase or "discard"
  st.turnSeat = t.turnSeat or 1
  st.drawnTile = t.drawnTile
  st.lastDrawSource = "normal"
  st.isHaitei = false
  st.roundWind = 0; st.handNumber = 1; st.dealerSeat = t.dealerSeat or 4
  st.honba = 0; st.riichiSticks = 0
  st.scores = Util.copy(t.scores or { 25000, 25000, 25000, 25000 })
  st.hands = Util.copy(t.hands or { {}, {}, {}, {} })
  st.melds = Util.copy(t.melds or { {}, {}, {}, {} })
  st.discards = Util.copy(t.discards or { {}, {}, {}, {} })
  st.liveWall = t.liveWall or dummyWall(30)
  st.deadWall = t.deadWall or makeDead()
  st.doraIndicators = t.doraIndicators or { cid(4, 1) }
  st.totalKans = 0; st.rinshanUsed = 0
  st.ippatsu = { false, false, false, false }
  st.riichi = Util.copy(t.riichi or { 0, 0, 0, 0 })
  st.riichiNew = { false, false, false, false }
  st.riichiWaits = Util.copy(t.riichiWaits or { nil, nil, nil, nil })
  st.tempFuriten = { false, false, false, false }
  st.permFuriten = { false, false, false, false }
  st.hasDiscarded = Util.copy(t.hasDiscarded or { false, false, false, false })
  st.anyCall = false; st.pending = t.pending; st.handResult = nil; st.gameResult = nil
  st.claimSerial = 0; st.handSerial = t.handSerial or 1
end

-- Shared hand fixtures:
-- forced: riichi 14 tiles with drawn 9p, no tsumo and no legal ankan.
local H_FORCED = { cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(7,1), cid(8,1), cid(9,1), cid(14,2), cid(14,3), cid(24,2), cid(25,2), cid(18,4) }
local D_FORCED = cid(18,4)
local WAITS_FORCED = { 23, 26 }
-- winning: riichi hand whose drawn 5s completes a hand (tsumo choice must be preserved).
local H_TSUMO = { cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(7,1), cid(8,1), cid(9,1), cid(14,2), cid(14,3), cid(24,2), cid(25,2), cid(23,4) }
local D_TSUMO = cid(23,4)
-- ankan: riichi hand whose freshly drawn fourth East can legally be concealed-kanned.
local H_ANKAN = { cid(28,1), cid(28,2), cid(28,3), cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(7,1), cid(8,1), cid(9,1), cid(14,2), cid(28,4) }
local D_ANKAN = cid(28,4)
local function fillerHand()
  return { cid(1,1), cid(5,1), cid(9,1), cid(10,1), cid(14,1), cid(18,1), cid(19,1), cid(22,1), cid(26,1), cid(27,1), cid(29,1), cid(32,1), cid(34,1) }
end
local function forcedGame(seed, opts)
  opts = opts or {}
  local hand = opts.hand or H_FORCED
  local drawn = opts.drawn or D_FORCED
  local g = Game.new(seed, { "你", "队友甲", "队友乙", "队友丙" }, rules)
  setupState(g, {
    phase = "discard", turnSeat = opts.turnSeat or 1, drawnTile = drawn,
    hands = { hand, fillerHand(), fillerHand(), fillerHand() },
    riichi = opts.riichi or { 1, 0, 0, 0 },
    riichiWaits = opts.waits or { WAITS_FORCED, nil, nil, nil },
    hasDiscarded = opts.hasDiscarded or { true, false, false, false },
    handSerial = opts.handSerial or 1,
  })
  return g
end

print("== forced post-riichi tsumogiri condition =")
do
  local g = forcedGame(118001)
  check(g:isForcedRiichiTsumogiri(1) == true, "riichi draw without tsumo/ankan is forced auto-tsumogiri")
  local acts = g:getActions(1)
  check(hasAction(acts, "discard", Hand.typeOf(D_FORCED)) and not hasAction(acts, "tsumo") and not hasAction(acts, "ankan"), "forced turn exposes only drawn-tile discard", #acts)
  check(g:isForcedRiichiTsumogiri(2) == false, "forced condition is seat-specific")
  local gT = forcedGame(118002, { hand = H_TSUMO, drawn = D_TSUMO, waits = { { 23, 26 }, nil, nil, nil } })
  check(hasAction(gT:getActions(1), "tsumo"), "winning riichi draw offers manual tsumo", #gT:getActions(1))
  check(gT:isForcedRiichiTsumogiri(1) == false, "riichi tsumo choice waits instead of forced tsumogiri")
  local gA = forcedGame(118003, { hand = H_ANKAN, drawn = D_ANKAN, waits = { { 14 }, nil, nil, nil } })
  check(hasAction(gA:getActions(1), "ankan"), "riichi legal ankan draw offers manual ankan", #gA:getActions(1))
  check(gA:isForcedRiichiTsumogiri(1) == false, "riichi legal ankan choice waits instead of forced tsumogiri")
  local gN = Game.new(118004, { "你", "队友甲", "队友乙", "队友丙" }, rules)
  setupState(gN, { hands = { H_FORCED, fillerHand(), fillerHand(), fillerHand() }, drawnTile = D_FORCED })
  check(gN:isForcedRiichiTsumogiri(1) == false, "ordinary non-riichi discard turn is never forced")
  gN.state.phase = "claim"; check(gN:isForcedRiichiTsumogiri(1) == false, "claim phase is never forced discard")
  gN.state.phase = "discard"; gN.state.turnSeat = 2; gN.state.riichi[1] = 1; check(gN:isForcedRiichiTsumogiri(1) == false, "other seat's turn is never own forced discard")
  gN.state.turnSeat = 1; gN.state.drawnTile = nil; check(gN:isForcedRiichiTsumogiri(1) == false, "riichi turn without a drawn tile is not auto-discarded")
  check(Game.new(118005, { "a", "b", "c", "d" }, rules):isForcedRiichiTsumogiri(1) == false, "uninitialized game state is handled safely")
end

print("== ThinkClock.TickStage final-three-second boundaries =")
do
  eq(ThinkClock.TickStage(10.0, 3.0), 0, "far before deadline: no tick")
  eq(ThinkClock.TickStage(3.01, 3.0), 0, "just before final 3s: no tick")
  eq(ThinkClock.TickStage(3.0, 3.0), 1, "exactly 3.0s left: first tick")
  eq(ThinkClock.TickStage(2.99, 3.0), 1, "inside 2.99s: still first tick")
  eq(ThinkClock.TickStage(2.01, 3.0), 1, "inside 2.01s: first stage only once")
  eq(ThinkClock.TickStage(2.0, 3.0), 2, "exactly 2.0s left: second tick")
  eq(ThinkClock.TickStage(1.01, 3.0), 2, "inside 1.01s: second stage only once")
  eq(ThinkClock.TickStage(1.0, 3.0), 3, "exactly 1.0s left: third tick")
  eq(ThinkClock.TickStage(0.01, 3.0), 3, "inside final second: still third stage")
  eq(ThinkClock.TickStage(0.0, 3.0), 0, "at deadline: no extra tick")
  eq(ThinkClock.TickStage(-0.5, 3.0), 0, "after deadline: no tick")
  eq(ThinkClock.TickStage(nil, 3.0), 0, "missing remaining is harmless")
  eq(ThinkClock.TickStage(3.0), 1, "window defaults to three seconds")
end

print("== countdown tick asset and Sound playback controls ==========")
do
  eq(Sound.ASSETS.countdown, "countdown_tick.mp3", "countdown asset registered")
  eq(Sound.COUNTDOWN_GAIN_DB, 6.0, "countdown asset records the +6 dB 1.1.9 master gain")
  local f = assert(io.open(root .. "/RiichiTable/Media/Sounds/countdown_tick.mp3", "rb"), "countdown_tick.mp3 bundled")
  local head = f:read(3); f:seek("end"); local size = f:seek(); f:close()
  check(head == "ID3" or (head:byte(1) == 0xFF and head:byte(2) >= 0xF0), "countdown asset is a valid MP3 header", tostring(head:byte(1,3)))
  check(size > 1000, "countdown asset contains the transcoded clip", size)
  local played = {}
  local player = Sound.new({ play = function(path, channel) played[#played+1] = { path, channel }; return true end })
  check(player:PlayCountdownTick() == true, "PlayCountdownTick plays when enabled")
  eq(played[#played][1], Sound.ROOT .. "countdown_tick.mp3", "tick uses bundled countdown_tick.mp3")
  eq(played[#played][2], "SFX", "tick uses the SFX channel")
  check(player:OnCue("discard") == true, "ordinary discard click still plays")
  eq(played[#played][1], Sound.ROOT .. "tile_click.mp3", "discard cue still uses wood click")
  player:SetVoiceSetting("off")
  local before = #played
  check(player:PlayCountdownTick() == true and #played == before + 1, "countdown tick remains audible with call voices off")
  player:SetEnabled(false); before = #played
  check(player:PlayCountdownTick() == false and #played == before, "master sound off silences countdown tick")
  check(player:PlayCountdownTick(true) == true and #played == before + 1, "explicit preview may force one countdown tick while sound is off")
  local failing = Sound.new({ play = function() error("audio device unavailable") end, enabled = true })
  check(failing:PlayCountdownTick() == false, "countdown playback errors are swallowed safely")
  local noPlay = Sound.new({ enabled = true })
  check(noPlay:PlayCountdownTick() == false, "missing PlaySoundFile returns false harmlessly")
end

print("== Session host immediately auto-discards forced riichi turn without consuming clock ==========")
do
  local now = 93000
  local env = {
    myId = "你", clock = function() return now end, getGroupIds = function() return {} end, inGroup = function() return false end,
    newRoomId = function() return "LOCAL" end, newSeed = function() return 118006 end, notify = function() end, onChange = function() end,
    comm = { sendGroup = function() end, sendWhisper = function() end },
  }
  local ses = Session.new(env)
  check(ses:CreateLocalPractice(rules), "forced-riichi session: local practice started")
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  local g = forcedGame(118006, { handSerial = 7 })
  ses.game = g; ses.gameId = "GFORCED"; ses.seq = 1; ses.actionLog = ""; ses.mySeat = 1
  ses.thinkClock = ThinkClock.new()
  local hk = "GFORCED:7"
  ses.thinkClock:Update(hk, {}, now)
  ses.thinkClock.pools[1] = 12
  ses:PurgeHostTimers(); ses:_OnHostStateChanged(now)
  check(ses.turnDeadline == nil, "forced riichi turn opens no host deadline")
  check(ses.thinkClock:Entry(1) == nil, "forced riichi turn opens no short/long clock entry")
  check(near(ses.thinkClock:Pool(1), 12), "forced riichi turn does not consume the 12s remaining long pool", ses.thinkClock:Pool(1))
  local seq0 = ses.seq
  ses:OnTick(now)
  check(ses.seq == seq0 + 1, "host discards on the very first tick, no 5s short wait", tostring(ses.seq) .. " vs " .. tostring(seq0))
  local st = g.state
  eq(#(st.discards[1] or {}), 1, "forced auto-discard recorded exactly one discard")
  eq(st.discards[1][1].tile, D_FORCED, "forced auto-discard throws the freshly drawn tile")
  eq(st.discards[1][1].tsumogiri, true, "forced auto-discard is marked tsumogiri")
  check(st.handResult == nil and st.gameResult == nil, "forced auto-discard never auto-tsumos or ends the game")
  eq(#(st.melds[1] or {}), 0, "forced auto-discard never auto-ankans")
  check(near(ses.thinkClock:Pool(1), 12), "long pool is still untouched after forced auto-discard", ses.thinkClock:Pool(1))
end

-- =====================================================================
-- UI tests: real Table + App sound path
-- =====================================================================
print("== UI: tick only in final three seconds of actual deadline, once per second ==========")
do
  local played = {}
  App.sound.env.play = function(path, channel) played[#played+1] = { path, channel }; return true end
  App.sound:SetEnabled(true)
  local function resetPlays() for i = #played, 1, -1 do played[i] = nil end end
  local function tickCount()
    local n = 0; for _, p in ipairs(played) do if p[1] == Sound.ROOT .. "countdown_tick.mp3" then n = n + 1 end end; return n
  end
  UI.time = 100000
  local env = {
    myId = "你", clock = function() return UI.time end, getGroupIds = function() return {} end, inGroup = function() return false end,
    newRoomId = function() return "LOCAL" end, newSeed = function() return 118010 end, notify = function() end, onChange = function(s) App:OnSessionChanged(s) end,
    comm = { sendGroup = function() end, sendWhisper = function() end },
  }
  local ses = Session.new(env)
  App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
  App.root:Show(); App.helpShown = false; App:Refresh()
  check(ses:CreateLocalPractice(rules), "tick UI: local practice started")
  App:Refresh()
  local tableUI = App.table
  local serial = 0
  local function activate(g, gameId, t0, pool, localPractice)
    serial = serial + 1
    UI.time = t0
    ses.room.localPractice = localPractice ~= false
    if ses.room.localPractice then
      ses.room.members = { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }
      ses.autoSeats = { [2] = true, [3] = true, [4] = true }
    end
    ses.room.hostId = ses.room.localPractice and "你" or "队友甲"; ses.room.status = "playing"; ses.mySeat = 1
    ses.game = g; ses.gameId = gameId; ses.seq = 1; ses.actionLog = ""
    local hk = gameId .. ":" .. tostring(g.state.handSerial or 0)
    tableUI.riichiMode = false; tableUI.hoverType = nil; tableUI:ResetInteraction(); tableUI:ResetThinkClock()
    if pool ~= nil then
      tableUI.thinkClock:Update(hk, {}, t0)
      tableUI.thinkClock.pools[1] = pool
    end
    ses.thinkClock = ThinkClock.new()
    ses.thinkClock:Update(hk, {}, t0)
    if pool ~= nil then ses.thinkClock.pools[1] = pool end
    ses:PurgeHostTimers()
    if localPractice ~= false then ses:_OnHostStateChanged(t0) end
    App:Refresh()
    return g
  end
  local function advanceTick(t) UI.time = t; tableUI:ObserveDecision(t); tableUI:UpdateClock(t) end
  -- A) normal own turn with full 20s long pool: actual deadline is t+25; ticks happen at 22/23/24 only.
  local gN = Game.new(118011, { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }, rules)
  setupState(gN, { phase = "discard", turnSeat = 1, drawnTile = D_FORCED, hands = { H_FORCED, fillerHand(), fillerHand(), fillerHand() }, liveWall = dummyWall(30) })
  gN.state.handSerial = 1
  local t0 = 100000
  activate(gN, "GTICKNORM", t0, nil, true)
  resetPlays()
  check(tableUI.timerActive and tableUI.timerKind == "discard", "own normal turn timer active")
  eq(tableUI.hintLabel:GetText(), "你的回合 · 短考 5.0s", "own timer starts at 短考 5.0s")
  for _, dt in ipairs({ 1.9, 2.0, 2.5, 4.0, 4.9 }) do UI.time = t0 + dt; App:OnTick() end
  eq(tickCount(), 0, "no ticks during early short window or at its 3/2/1s marks when long pool continues", tickCount())
  UI.time = t0 + 21.9; App:OnTick(); eq(tickCount(), 0, "no tick before actual deadline final 3s")
  UI.time = t0 + 22.0; App:OnTick(); eq(tickCount(), 1, "first tick at remaining 3.0s before actual deadline")
  UI.time = t0 + 22.5; App:OnTick(); eq(tickCount(), 1, "no repeat within the same second")
  UI.time = t0 + 23.0; App:OnTick(); eq(tickCount(), 2, "second tick at remaining 2.0s")
  UI.time = t0 + 23.7; App:OnTick(); eq(tickCount(), 2, "still two ticks before remaining 1.0s")
  UI.time = t0 + 24.0; App:OnTick(); eq(tickCount(), 3, "third tick at remaining 1.0s")
  UI.time = t0 + 24.8; App:OnTick(); eq(tickCount(), 3, "exactly three ticks total before deadline")
  for _, p in ipairs(played) do
    if p[1] == Sound.ROOT .. "countdown_tick.mp3" then check(p[2] == "SFX", "UI tick played on SFX channel", p[2]) end
  end
  -- B) long pool exhausted -> short-only countdown ticks at 2/3/4s and host timeout at 5s.
  -- A2) local-practice pause/resume shifts the deadline; already-played ticks stay played, remaining ones resume once.
  resetPlays()
  local gP = Game.new(1180115, { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }, rules)
  setupState(gP, { phase = "discard", turnSeat = 1, drawnTile = D_FORCED, hands = { H_FORCED, fillerHand(), fillerHand(), fillerHand() }, liveWall = dummyWall(30), handSerial = 15 })
  t0 = 100500
  activate(gP, "GTICKPAUSE", t0, nil, true)
  resetPlays()
  UI.time = t0 + 22.0; App:OnTick(); eq(tickCount(), 1, "pause scenario: first tick fires before minimize")
  check(ses:PausePractice(UI.time), "pause scenario: hide pauses local practice")
  UI.time = t0 + 82.0
  local resumed, pausedDelta = ses:ResumePractice(UI.time)
  check(resumed and near(pausedDelta, 60), "pause scenario: resume reports 60s hidden", tostring(pausedDelta))
  tableUI:ShiftThinkClock(pausedDelta)
  check(near(tableUI.timerSeenAt, t0 + 60), "pause scenario: UI timer anchor shifts by hidden duration")
  UI.time = t0 + 82.0; App:OnTick(); eq(tickCount(), 1, "pause scenario: resume at same remaining 3s does not repeat first tick")
  UI.time = t0 + 82.9; App:OnTick(); eq(tickCount(), 1, "pause scenario: no burst before second tick threshold")
  UI.time = t0 + 83.0; App:OnTick(); eq(tickCount(), 2, "pause scenario: second tick fires at shifted remaining 2s")
  UI.time = t0 + 84.0; App:OnTick(); eq(tickCount(), 3, "pause scenario: third tick fires at shifted remaining 1s")
  UI.time = t0 + 84.9; App:OnTick(); eq(tickCount(), 3, "pause scenario: still exactly three ticks after resume")
  eq(#(gP.state.discards[1] or {}), 0, "pause scenario: no timeout during the paused interval")
  -- B) long pool exhausted -> short-only countdown ticks at 2/3/4s and host timeout at 5s.
  resetPlays()
  local gS = Game.new(118012, { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }, rules)
  setupState(gS, { phase = "discard", turnSeat = 1, drawnTile = D_FORCED, hands = { H_FORCED, fillerHand(), fillerHand(), fillerHand() }, liveWall = dummyWall(30), handSerial = 2 })
  t0 = 101000
  activate(gS, "GTICKSHORT", t0, 0, true)
  resetPlays()
  check(tableUI.timerActive and tableUI.hintLabel:GetText():find("短考 5.0s", 1, true) ~= nil, "short-only own turn shows short clock")
  for _, dt in ipairs({ 1.9, 2.0, 2.5, 3.0, 3.5, 4.0, 4.8, 4.99 }) do UI.time = t0 + dt; App:OnTick() end
  eq(tickCount(), 3, "short-only turn ticks exactly at remaining 3/2/1s")
  check(near(tableUI.hintLabel:GetText():find("短考", 1, true) and 1 or 0, 1), "short-only hint still shows short phase", tableUI.hintLabel:GetText())
  eq(#(gS.state.discards[1] or {}), 0, "short-only host still waits until its 5s deadline")
  UI.time = t0 + 5.0; App:OnTick()
  eq(tickCount(), 3, "deadline auto-tsumogiri produces no fourth tick")
  eq(#(gS.state.discards[1] or {}), 1, "short-only host auto-discards at the 5s deadline")
  eq(gS.state.discards[1][1].tile, D_FORCED, "short-only timeout discards the drawn tile")
  -- C) an action interrupts the countdown: no later tick after the new state; sound off silences ticks.
  resetPlays()
  local gI = Game.new(118013, { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }, rules)
  setupState(gI, { phase = "discard", turnSeat = 1, drawnTile = D_FORCED, hands = { H_FORCED, fillerHand(), fillerHand(), fillerHand() }, liveWall = dummyWall(30), handSerial = 3 })
  t0 = 102000
  activate(gI, "GTICKINTERRUPT", t0, nil, true)
  resetPlays()
  UI.time = t0 + 22.0; App:OnTick(); UI.time = t0 + 23.0; App:OnTick()
  eq(tickCount(), 2, "interrupt scenario gets first two ticks")
  local okDiscard, errDiscard = ses:RequestAction({ type = "discard", tile = D_FORCED })
  check(okDiscard, "player manually discards drawn tile during countdown", errDiscard)
  App:Refresh()
  UI.time = t0 + 24.0; App:OnTick(); UI.time = t0 + 24.6; App:OnTick()
  eq(tickCount(), 2, "no third tick after player acted before the countdown finished")
  eq(#(gI.state.discards[1] or {}), 1, "manual action recorded one discard")
  check(not tableUI.timerActive or tableUI.timerKind ~= "discard", "own timer is gone after acting")
  -- Disabled master sound: countdown time still passes, no audible playback call.
  local gM = Game.new(118014, { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }, rules)
  setupState(gM, { phase = "discard", turnSeat = 1, drawnTile = D_FORCED, hands = { H_FORCED, fillerHand(), fillerHand(), fillerHand() }, liveWall = dummyWall(30), handSerial = 4 })
  t0 = 103000
  App.sound:SetEnabled(false)
  activate(gM, "GTICKMUTE", t0, nil, true)
  resetPlays()
  UI.time = t0 + 22.0; App:OnTick(); UI.time = t0 + 23.0; App:OnTick(); UI.time = t0 + 24.0; App:OnTick()
  eq(tickCount(), 0, "master sound off suppresses all countdown ticks")
  eq(tableUI.tickStage, 3, "tick stage still advances while muted so enabling later does not burst")
  App.sound:SetEnabled(true)
end

print("== UI: forced riichi draw auto-discards with no countdown, no ticks ==========")
do
  local played = {}
  App.sound.env.play = function(path, channel) played[#played+1] = { path, channel }; return true end
  App.sound:SetEnabled(true)
  local function tickCount() local n=0; for _,p in ipairs(played) do if p[1]==Sound.ROOT.."countdown_tick.mp3" then n=n+1 end end; return n end
  local t0 = 105000; UI.time = t0
  local env = {
    myId = "你", clock = function() return UI.time end, getGroupIds = function() return {} end, inGroup = function() return false end,
    newRoomId = function() return "LOCAL" end, newSeed = function() return 118020 end, notify = function() end, onChange = function(s) App:OnSessionChanged(s) end,
    comm = { sendGroup = function() end, sendWhisper = function() end },
  }
  local ses = Session.new(env)
  App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
  App.root:Show(); App.helpShown = false; App:Refresh()
  check(ses:CreateLocalPractice(rules), "forced UI: local practice started")
  App:Refresh()
  local tableUI = App.table
  local g = forcedGame(118021)
  ses.room.localPractice = true; ses.room.members = { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }; ses.room.hostId = "你"; ses.room.status = "playing"
  ses.game = g; ses.gameId = "GFORCEDUI"; ses.seq = 1; ses.actionLog = ""; ses.mySeat = 1; ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  ses.thinkClock = ThinkClock.new()
  local hk = "GFORCEDUI:1"; ses.thinkClock:Update(hk, {}, t0); ses.thinkClock.pools[1] = 12
  ses:PurgeHostTimers(); ses:_OnHostStateChanged(t0)
  tableUI.riichiMode = false; tableUI:ResetInteraction(); tableUI:ResetThinkClock()
  App:Refresh()
  check(tableUI:IsForcedRiichiTsumogiri(1), "UI recognizes the forced riichi turn")
  check(not tableUI.timerActive and tableUI.timerKind == nil, "forced riichi turn has no active short/long timer in UI")
  eq(tableUI.hintLabel:GetText(), "立直 · 自动摸切", "forced riichi hint uses automatic wording without a clock")
  check(not tableUI.hintLabel:GetText():find("考", 1, true), "forced riichi hint contains no countdown text", tableUI.hintLabel:GetText())
  check(tableUI.prompt:GetText():find("自动摸切刚摸到的牌", 1, true) ~= nil, "forced riichi prompt explains automatic discard", tableUI.prompt:GetText())
  check(not tableUI.dock:IsShown(), "forced riichi turn has no action dock")
  check(not tableUI:ThinkClockText(t0), "forced riichi turn has no clock text")
  check(ses.turnDeadline == nil and ses.thinkClock:Entry(1) == nil and near(ses.thinkClock:Pool(1), 12), "forced riichi host/UI clocks stay inactive and preserve long pool")
  local seq0 = ses.seq; UI.time = t0 + 0.05; App:OnTick()
  check(ses.seq == seq0 + 1, "forced riichi host auto-discards on first tick despite no timer")
  eq(#(g.state.discards[1] or {}), 1, "forced riichi UI fixture recorded a discard")
  eq(g.state.discards[1][1].tile, D_FORCED, "forced riichi auto-discarded drawn tile")
  eq(g.state.discards[1][1].tsumogiri, true, "forced riichi discard is tsumogiri")
  eq(tickCount(), 0, "forced riichi turn never plays countdown ticks")
  check(near(ses.thinkClock:Pool(1), 12), "forced riichi turn preserves pool after auto-discard")
end

print("== UI: riichi with tsumo choice still shows timer, ticks three times, timeout discards ==========")
do
  local played = {}
  App.sound.env.play = function(path, channel) played[#played+1] = { path, channel }; return true end
  App.sound:SetEnabled(true)
  local function tickCount() local n=0; for _,p in ipairs(played) do if p[1]==Sound.ROOT.."countdown_tick.mp3" then n=n+1 end end; return n end
  local t0 = 108000; UI.time = t0
  local env = {
    myId = "你", clock = function() return UI.time end, getGroupIds = function() return {} end, inGroup = function() return false end,
    newRoomId = function() return "LOCAL" end, newSeed = function() return 118030 end, notify = function() end, onChange = function(s) App:OnSessionChanged(s) end,
    comm = { sendGroup = function() end, sendWhisper = function() end },
  }
  local ses = Session.new(env)
  App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
  App.root:Show(); App.helpShown = false; App:Refresh()
  check(ses:CreateLocalPractice(rules), "riichi tsumo UI: local practice started")
  App:Refresh()
  local tableUI = App.table
  local g = forcedGame(118031, { hand = H_TSUMO, drawn = D_TSUMO, waits = { { 23, 26 }, nil, nil, nil }, handSerial = 5 })
  ses.room.localPractice = true; ses.room.members = { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }; ses.room.hostId = "你"; ses.room.status = "playing"
  ses.game = g; ses.gameId = "GRIICHITSUMO"; ses.seq = 1; ses.actionLog = ""; ses.mySeat = 1; ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  ses.thinkClock = ThinkClock.new()
  local hk = "GRIICHITSUMO:5"; ses.thinkClock:Update(hk, {}, t0)
  ses:PurgeHostTimers(); ses:_OnHostStateChanged(t0)
  tableUI:ResetInteraction(); tableUI:ResetThinkClock(); App:Refresh()
  check(not tableUI:IsForcedRiichiTsumogiri(1), "riichi tsumo choice is not treated as forced")
  check(tableUI.timerActive and tableUI.timerKind == "discard", "riichi tsumo turn shows countdown")
  check(tableUI.hintLabel:GetText():find("立直 · 超时自动摸切", 1, true) ~= nil, "riichi tsumo hint explains timeout auto-tsumogiri", tableUI.hintLabel:GetText())
  check(tableUI.prompt:GetText():find("暗杠或自摸请点按钮，超时自动摸切", 1, true) ~= nil, "riichi tsumo prompt explains manual tsumo/ankan with timeout discard", tableUI.prompt:GetText())
  check(near(ses.turnDeadline, t0 + 25), "host waits 25s when tsumo/ankan choice is available", ses.turnDeadline)
  check(tableUI:ThinkClockText(t0) == "短考 5.0s", "riichi tsumo timer text starts at short 5.0s")
  UI.time = t0 + 22.0; App:OnTick(); eq(tickCount(), 1, "riichi tsumo countdown first tick at remaining 3s")
  UI.time = t0 + 23.0; App:OnTick(); eq(tickCount(), 2, "riichi tsumo countdown second tick")
  UI.time = t0 + 24.0; App:OnTick(); eq(tickCount(), 3, "riichi tsumo countdown third tick")
  check(#(g.state.discards[1] or {}) == 0 and g.state.handResult == nil, "no auto action before riichi deadline")
  UI.time = t0 + 25.0; App:OnTick()
  eq(#(g.state.discards[1] or {}), 1, "riichi tsumo timeout auto-discards at deadline")
  eq(g.state.discards[1][1].tile, D_TSUMO, "riichi tsumo timeout discards drawn winning tile")
  eq(g.state.discards[1][1].tsumogiri, true, "riichi tsumo timeout discard marked tsumogiri")
  check(g.state.handResult == nil, "riichi tsumo timeout never auto-tsumos")
  eq(tickCount(), 3, "no fourth tick at timeout")
end

print("== UI: other human/bot turns show no lower-left timer and play no countdown ticks ==========")
do
  local played = {}
  App.sound.env.play = function(path, channel) played[#played+1] = { path, channel }; return true end
  App.sound:SetEnabled(true)
  local function tickCount() local n=0; for _,p in ipairs(played) do if p[1]==Sound.ROOT.."countdown_tick.mp3" then n=n+1 end end; return n end
  local t0 = 110000; UI.time = t0
  local env = {
    myId = "你", clock = function() return UI.time end, getGroupIds = function() return {} end, inGroup = function() return false end,
    newRoomId = function() return "RROOM" end, newSeed = function() return 118040 end, notify = function() end, onChange = function(s) App:OnSessionChanged(s) end,
    comm = { sendGroup = function() end, sendWhisper = function() end },
  }
  local ses = Session.new(env)
  App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
  App.root:Show(); App.helpShown = false; App:Refresh()
  check(ses:CreateLocalPractice(rules), "other-turn UI: local practice then custom room")
  App:Refresh()
  local tableUI = App.table
  -- Human opponent (seat 2) turn in a network room: tracked silently but not displayed.
  ses.room.localPractice = false; ses.room.members = { "你", "队友甲", "队友乙", "队友丙" }; ses.room.hostId = "队友甲"; ses.room.status = "playing"; ses.mySeat = 1
  local g = Game.new(118041, ses.room.members, rules)
  setupState(g, { phase = "discard", turnSeat = 2, drawnTile = D_FORCED, hands = { fillerHand(), H_FORCED, fillerHand(), fillerHand() }, liveWall = dummyWall(30), handSerial = 1 })
  ses.game = g; ses.gameId = "GOTHERTURN"; ses.seq = 1; ses.actionLog = ""; ses.autoSeats = {}
  tableUI:ResetInteraction(); tableUI:ResetThinkClock(); App:Refresh()
  check(not tableUI.timerActive and tableUI.timerKind == nil, "other human turn has no local countdown")
  eq(tableUI.hintLabel:GetText(), "等待出牌", "other human turn hint shows only waiting label, no clock")
  check(tableUI:ThinkClockText(t0) == nil, "other human turn exposes no ThinkClockText")
  check(tableUI.thinkClock:Entry(2) ~= nil, "other human decision is still tracked silently for pool accuracy")
  played = {}; local n0 = tickCount()
  for _, dt in ipairs({ 2.0, 3.0, 4.0, 22.0, 23.0, 24.0, 24.9 }) do UI.time = t0 + dt; tableUI:ObserveDecision(UI.time); tableUI:UpdateClock(UI.time) end
  eq(tickCount(), n0, "other human turn never plays local countdown ticks")
  eq(tableUI.hintLabel:GetText(), "等待出牌", "other human turn hint remains clock-free throughout")
  -- Bot turn: no timer, no ticks, only 电脑思考中.
  UI.time = 111000; t0 = UI.time
  ses.room.localPractice = true; ses.room.members = { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }; ses.room.hostId = "你"; ses.room.status = "playing"
  local gB = Game.new(118042, ses.room.members, rules)
  setupState(gB, { phase = "discard", turnSeat = 2, drawnTile = D_FORCED, hands = { fillerHand(), H_FORCED, fillerHand(), fillerHand() }, liveWall = dummyWall(30), handSerial = 2 })
  ses.game = gB; ses.gameId = "GBOTTURN"; ses.seq = 1; ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  tableUI:ResetInteraction(); tableUI:ResetThinkClock(); App:Refresh()
  check(not tableUI.timerActive, "bot turn has no timer")
  eq(tableUI.hintLabel:GetText(), "电脑思考中", "bot turn hint shows only computer thinking")
  played = {}; n0 = tickCount()
  for _, dt in ipairs({ 2.0, 3.0, 4.0, 22.0, 23.0, 24.0 }) do UI.time = t0 + dt; tableUI:ObserveDecision(UI.time); tableUI:UpdateClock(UI.time) end
  eq(tickCount(), n0, "bot turn never plays countdown ticks")
  check(not tableUI.hintLabel:GetText():find("短考", 1, true) and not tableUI.hintLabel:GetText():find("长考", 1, true), "bot turn hint has no countdown text", tableUI.hintLabel:GetText())
  -- Own claim window still shows own 5s short timer and ticks in its final 3 seconds.
  local tc = 112000; UI.time = tc
  ses.room.localPractice = true; ses.room.members = { "你", "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }; ses.room.hostId = "你"; ses.room.status = "playing"; ses.mySeat = 1
  local hand1 = { cid(2,1), cid(3,1), cid(4,1), cid(6,1), cid(7,1), cid(8,1), cid(11,1), cid(12,1), cid(13,1), cid(20,1), cid(21,1), cid(22,1), cid(5,2) }
  local claimed = cid(5,1)
  local f = fillerHand(); local h4 = Util.copy(f); h4[#h4+1] = claimed
  local gc = Game.new(118043, ses.room.members, rules)
  setupState(gc, { phase = "discard", turnSeat = 4, drawnTile = claimed, hands = { hand1, Util.copy(f), Util.copy(f), h4 }, liveWall = dummyWall(30), handSerial = 3 })
  local okc, errc = gc:apply(4, { type = "discard", tile = claimed })
  check(okc and gc.state.phase == "claim" and gc.state.pending and gc.state.pending.waiting[1] == 1, "own claim fixture opens chi/pon response for seat1", tostring(errc) .. " / " .. tostring(gc.state.phase))
  ses.game = gc; ses.gameId = "GOWNCLAIM"; ses.seq = 1; ses.actionLog = ""; ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  ses.thinkClock = ThinkClock.new(); local hkc = "GOWNCLAIM:3"; ses.thinkClock:Update(hkc, {}, tc); ses.thinkClock.pools[1] = 0
  ses:PurgeHostTimers(); ses:_OnHostStateChanged(tc)
  tableUI:ResetInteraction(); tableUI:ResetThinkClock(); App:Refresh()
  -- keep table and host pools aligned for the short-only claim countdown
  tableUI:ResetInteraction(); tableUI:ResetThinkClock()
  tableUI.thinkClock:Update(hkc, {}, tc); tableUI.thinkClock.pools[1] = 0
  App:Refresh()
  played = {}; local beforeClaim = tickCount()
  check(tableUI.timerActive and tableUI.timerKind == "claim", "own claim window shows own short timer")
  check(tableUI.hintLabel:GetText():find("请响应", 1, true) ~= nil, "own claim hint shows responding label", tableUI.hintLabel:GetText())
  UI.time = tc + 1.9; App:OnTick(); UI.time = tc + 2.0; App:OnTick(); eq(tickCount(), beforeClaim + 1, "own claim first tick at remaining 3s")
  UI.time = tc + 3.0; App:OnTick(); eq(tickCount(), beforeClaim + 2, "own claim second tick")
  UI.time = tc + 4.0; App:OnTick(); eq(tickCount(), beforeClaim + 3, "own claim third tick")
  UI.time = tc + 4.9; App:OnTick(); eq(tickCount(), beforeClaim + 3, "own claim no fourth tick")
  UI.time = tc + 5.0; App:OnTick(); eq(tickCount(), beforeClaim + 3, "own claim timeout adds no extra tick")
  check(gc.state.phase ~= "claim" or gc.state.pending == nil, "own claim auto-resolved at its 5s timeout")
end

print(string.format("COUNTDOWN TICK TESTS: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
