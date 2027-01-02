-- Riichi Table - UI tests for the host-only online global pause / resume button
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local UI = dofile(root .. "/tests/ui_mock.lua")
local App, Session, Game, Util = UI.App, UI.Session, UI.Game, UI.Util
local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function near(a, b, eps) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < (eps or 1e-6) end
local rules = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
local sentPackets, notifications = {}, {}
local function makeEnv(id, seed)
  return {
    myId = id, clock = function() return UI.time end,
    getGroupIds = function() return { "你", "白露", "青岚", "玄霜", "Host", "Guest" } end, inGroup = function() return true end,
    newRoomId = function() return "ROOMUI" end, newSeed = function() return seed end,
    notify = function(kind, text) notifications[#notifications + 1] = { id = id, kind = kind, text = text } end,
    onChange = function(s) App:OnSessionChanged(s) end,
    comm = { sendGroup = function(_, text) sentPackets[#sentPackets + 1] = { id = id, text = text } end, sendWhisper = function() end },
  }
end
local function bind(ses)
  App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
  App:Refresh()
end
local function buttonClick(btn) btn.scripts.OnClick(btn, "LeftButton") end
local function handFramesShown()
  local out = {}
  for _, item in ipairs(App.table.pool.items) do
    local b = item.frame; local d = b.data
    if b:IsShown() and d and d.tileId then out[#out + 1] = { b = b, d = d } end
  end
  return out
end

UI.time = 100000
App.root:Show(); App.helpShown = false
-- Host: start from a valid practice deal then convert the room to an online host room.
local host = Session.new(makeEnv("你", 880031))
bind(host)
check(host:CreateLocalPractice(rules), "online pause UI: seeded deal created")
host.room.localPractice = false; host.room.roomId = "ROOMUI"; host.room.hostId = "你"; host.room.members = { "你", "白露", "青岚", "玄霜" }; host.room.epoch = 1
host.room.settings = Util.copy(rules); host.autoSeats = {}; host.mySeat = 1
host:PurgeGameTimers(); host.thinkClock = UI.ns.ThinkClock.new(UI.ns.SHORT_THINK_TIME, UI.ns.LONG_THINK_TIME)
host:_OnHostStateChanged(UI.time)
bind(host); App:OnTick()
local tableUI = App.table
local st = host.game.state
check(st.phase == "discard" and st.turnSeat == 1 and st.drawnTile ~= nil, "online pause UI: host starts on own discard turn")
check(host:IsHost() and not host:IsLocalPractice(), "online pause UI: host is in an online game")
check(host:CanToggleGamePause(), "online pause UI: host may pause")
check(tableUI.pauseBtn ~= nil and tableUI.pauseBtn:IsShown(), "pause button visible for the online host")
eq(tableUI.pauseBtn.label:GetText(), "暂停", "button starts as 暂停")
eq(tableUI.pauseBtn.style, "green", "pause button starts green")
eq(tableUI.pauseBtn.tip, "暂停对局", "pause button tooltip title")
check(tableUI.timerActive and tableUI.timerSeenAt ~= nil, "host countdown is active before pause")
local deadline0, think0 = host.turnDeadline, host.thinkClock.seats[1].startedAt
local tableSeen0, tableThink0 = tableUI.timerSeenAt, tableUI.thinkClock.seats[1].startedAt

print("== host presses 暂停: global freeze, button flips to 恢复, all actions/dock blocked ==")
UI.time = UI.time + 2.0; App:OnTick()
local hintBeforePause = tableUI.hintLabel:GetText()
check(hintBeforePause:find("短考 3.0s", 1, true) ~= nil, "countdown shows 3.0s before pause", hintBeforePause)
local seq0, discards0 = host.seq, #st.discards[1]
local sentBeforePause = #sentPackets
local pauseAt = UI.time
buttonClick(tableUI.pauseBtn)
eq(host:IsGamePaused(), true, "button click globally pauses the host session")
check(#sentPackets > sentBeforePause and sentPackets[#sentPackets].text:find("^P|ROOMUI|1|", 1) ~= nil, "pause sends a P packet to other clients")
eq(tableUI.pauseBtn:IsShown(), true, "pause button remains visible while paused")
eq(tableUI.pauseBtn.label:GetText(), "恢复", "button automatically switches to 恢复")
eq(tableUI.pauseBtn.style, "gold", "resume button is gold for prominence")
eq(tableUI.pauseBtn.tip, "恢复对局", "button tooltip changes to 恢复对局")
check(tableUI.pauseBtn.tipLines and tableUI.pauseBtn.tipLines[2]:find("继续对局", 1, true) ~= nil, "resume tooltip explains continuing the game")
eq(tableUI.prompt:GetText(), "对局已暂停", "prompt says 对局已暂停")
check(tableUI.hintLabel:GetText():find("已暂停", 1, true) ~= nil and tableUI.hintLabel:GetText():find("恢复", 1, true) ~= nil, "host hint says paused and tells host to resume", tableUI.hintLabel:GetText())
check(not tableUI.dock:IsShown(), "action/claim dock hidden during pause")
local shownActions, shownClaims = 0, 0
for _, b in ipairs(tableUI.actionButtons) do if b:IsShown() then shownActions = shownActions + 1 end end
for _, b in ipairs(tableUI.claimButtons) do if b:IsShown() then shownClaims = shownClaims + 1 end end
eq(shownActions, 0, "no action buttons shown while paused"); eq(shownClaims, 0, "no claim buttons shown while paused")
local clickable = 0
for _, h in ipairs(handFramesShown()) do if h.d.onClick or h.d.onRightClick or h.d.meta then clickable = clickable + 1 end end
eq(clickable, 0, "no own hand tile is clickable while paused")
check(not tableUI.riichiMode, "riichi mode is cleared while paused")
check(not host:RequestAction({ type = "discard", tile = st.drawnTile }), "host RequestAction is rejected while paused")

print("== 30 paused seconds: state and both host/UI clocks stay frozen ==")
for i = 1, 3 do UI.time = UI.time + 10; App:OnTick() end
eq(host.seq, seq0, "no host action during 30s pause")
eq(#st.discards[1], discards0, "no auto-discard during 30s pause")
eq(host.turnDeadline, deadline0, "host turn deadline is frozen")
eq(host.thinkClock.seats[1].startedAt, think0, "host ThinkClock anchor is frozen")
eq(tableUI.timerSeenAt, tableSeen0, "table display timer anchor is frozen")
eq(tableUI.thinkClock.seats[1].startedAt, tableThink0, "table ThinkClock anchor is frozen")
check(near(host.thinkClock.pools[1], 20), "long-consideration pool was not consumed while paused", host.thinkClock.pools[1])
check(tableUI.hintLabel:GetText():find("已暂停", 1, true) ~= nil, "hint keeps showing paused instead of a countdown", tableUI.hintLabel:GetText())
eq(tableUI.pauseBtn.label:GetText(), "恢复", "button stays 恢复 throughout pause")
UI:Capture("online_paused")

print("== host presses 恢复: clocks shift by paused duration, button flips back, timeout works ==")
UI.time = UI.time + 0.5
local resumeAt = UI.time
buttonClick(tableUI.pauseBtn)
eq(host:IsGamePaused(), false, "second button click resumes the game")
eq(tableUI.pauseBtn.label:GetText(), "暂停", "button switches back to 暂停")
eq(tableUI.pauseBtn.style, "green", "button returns to green style")
eq(tableUI.pauseBtn.tip, "暂停对局", "tooltip returns to 暂停对局")
local elapsed = resumeAt - pauseAt
near(host.turnDeadline, deadline0 + elapsed, 1e-6); check(near(host.turnDeadline, deadline0 + elapsed), "host deadline shifted by 30.5s", tostring(host.turnDeadline))
check(near(host.thinkClock.seats[1].startedAt, think0 + elapsed), "host ThinkClock anchor shifted by 30.5s")
check(near(tableUI.timerSeenAt, tableSeen0 + elapsed), "table display timer anchor shifted by 30.5s", tostring(tableUI.timerSeenAt))
check(near(tableUI.thinkClock.seats[1].startedAt, tableThink0 + elapsed), "table ThinkClock anchor shifted by 30.5s")
check(host.lastGameResumeDelta == nil and host.lastGameClockReset == nil, "resume delta was consumed by the app refresh")
check(tableUI.hintLabel:GetText():find("短考 3.0s", 1, true) ~= nil, "resumed countdown continues from 3.0s remaining", tableUI.hintLabel:GetText())
eq(tableUI.prompt:GetText() ~= "对局已暂停", true, "paused prompt clears after resume")
local seqBeforeTimeout = host.seq
UI.time = host.turnDeadline + 0.05; App:OnTick()
check(host.seq > seqBeforeTimeout and #st.discards[1] > discards0, "shifted host deadline fires auto-tsumogiri after resume")

print("== guest UI: no pause button; P packet pauses, blocks input, and resume shifts its timer ==")
UI.time = UI.time + 1.0
local guest = Session.new(makeEnv("Guest", 880041))
local members = { "Host", "Guest", "C", "D" }
guest.room = { roomId = "ROOMUI", hostId = "Host", epoch = 1, members = members, settings = Util.copy(rules), status = "playing", joined = true, localPractice = false, at = UI.time }
guest.game = Game.new(880041, members, rules); guest.gameId = "880041"; guest.seq = 0; guest.actionLog = ""; guest.mySeat = 2; guest.autoSeats = {}
local gst = guest.game.state; gst.phase = "discard"; gst.turnSeat = 2; gst.drawnTile = gst.hands[2][#gst.hands[2]]
guest.lastHostSeen = UI.time; guest.lastHeartbeatAt = UI.time
guest:PurgeGameTimers(); guest.thinkClock = UI.ns.ThinkClock.new(UI.ns.SHORT_THINK_TIME, UI.ns.LONG_THINK_TIME)
bind(guest); App:OnTick()
tableUI = App.table
check(not tableUI.pauseBtn:IsShown(), "pause button hidden for a non-host guest")
eq(guest:CanToggleGamePause(), false, "guest cannot toggle pause"); eq(guest:ToggleGamePause(UI.time), false, "guest ToggleGamePause rejected")
check(tableUI.timerActive and tableUI.timerSeenAt ~= nil, "guest countdown active before host pauses")
local guestSeen0, guestThink0 = tableUI.timerSeenAt, tableUI.thinkClock.seats[2].startedAt
guest:OnPacket("P|ROOMUI|1|880041|1|1", "RAID", "Host")
eq(guest:IsGamePaused(), true, "guest follows host pause via P packet")
App:Refresh(); App:OnTick()
check(not tableUI.pauseBtn:IsShown(), "guest still sees no pause/resume button while paused")
eq(tableUI.prompt:GetText(), "对局已暂停", "guest prompt shows paused")
check(tableUI.hintLabel:GetText():find("已暂停", 1, true) ~= nil and tableUI.hintLabel:GetText():find("等待房主恢复", 1, true) ~= nil, "guest hint says waiting for host", tableUI.hintLabel:GetText())
check(not tableUI.dock:IsShown(), "guest action dock hidden while paused")
local guestClickable = 0
for _, h in ipairs(handFramesShown()) do if h.d.onClick or h.d.onRightClick or h.d.meta then guestClickable = guestClickable + 1 end end
eq(guestClickable, 0, "guest hand tiles are not clickable while paused")
local guestPauseAt = UI.time
UI.time = UI.time + 8; App:OnTick()
eq(tableUI.timerSeenAt, guestSeen0, "guest table timer anchor frozen during pause")
eq(tableUI.thinkClock.seats[2].startedAt, guestThink0, "guest ThinkClock anchor frozen during pause")
eq(tableUI.pauseBtn:IsShown(), false, "guest never gets a pause button")
-- Host sends resume with elapsed 8s; the app shifts the guest's display anchors.
guest:OnPacket("P|ROOMUI|1|880041|0|2|8.000", "RAID", "Host")
eq(guest:IsGamePaused(), false, "guest resumes on P packet")
App:Refresh(); App:OnTick()
check(near(tableUI.timerSeenAt, guestSeen0 + 8), "guest table timer anchor shifted by host elapsed 8s", tostring(tableUI.timerSeenAt))
check(near(tableUI.thinkClock.seats[2].startedAt, guestThink0 + 8), "guest ThinkClock anchor shifted by host elapsed 8s")
check(tableUI.hintLabel:GetText():find("短考", 1, true) ~= nil and not tableUI.hintLabel:GetText():find("已暂停", 1, true), "guest hint returns to its countdown after resume", tableUI.hintLabel:GetText())
check(near(guest.lastGameResumeDelta or -1, 0) or guest.lastGameResumeDelta == nil, "resume delta consumed by the app")

print("== local practice has no online pause button ==")
guest:LeaveRoom()
UI.time = UI.time + 1.0
local practice = Session.new(makeEnv("你", 880051))
bind(practice)
check(practice:CreateLocalPractice(rules), "UI online pause test: local practice starts")
bind(practice); App:OnTick()
tableUI = App.table
check(not tableUI.pauseBtn:IsShown(), "pause button hidden in local practice")
eq(practice:CanToggleGamePause(), false, "local practice cannot use online pause")
eq(practice:PauseGame(UI.time), false, "PauseGame rejects local practice")

print(string.format("UI ONLINE PAUSE: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end