-- Riichi Table - UI tests for local-practice minimize auto-pause and reopen resume
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local UI = dofile(root .. "/tests/ui_mock.lua")
local App, Session, Util = UI.App, UI.Session, UI.Util
local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function near(a, b, eps) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < (eps or 1e-6) end

UI.time = 80000
local env = {
  myId = "你", clock = function() return UI.time end,
  getGroupIds = function() return {} end, inGroup = function() return false end,
  newRoomId = function() return "LOCAL" end, newSeed = function() return 880031 end,
  notify = function() end, onChange = function(s) App:OnSessionChanged(s) end,
  comm = { sendGroup = function() end, sendWhisper = function() end },
}
local ses = Session.new(env)
App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
App.root:Show(); App.helpShown = false; App:Refresh()
local rules = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
check(ses:CreateLocalPractice(rules), "pause UI: local practice started")
App:Refresh()
local tableUI = App.table
local t0 = UI.time
local st = ses.game.state
check(st.phase == "discard" and st.turnSeat == 1 and st.drawnTile ~= nil, "practice begins on human seat discard")
local drawn = st.drawnTile
check(ses.room.localPractice == true, "room is local practice")
check(near(ses.turnDeadline, t0 + 25), "host practice turn deadline starts at +25s", ses.turnDeadline)
check(tableUI.timerActive and tableUI.timerSeenAt ~= nil, "table countdown is active")

print("== minimize auto-pauses practice; clocks freeze while hidden ==")
UI.time = t0 + 3.0
App:OnTick()
check(tableUI.hintLabel:IsShown() and tableUI.hintLabel:GetText():find("短考 2.0s", 1, true) ~= nil, "after 3s real play hint shows short consideration 2.0s remaining", tableUI.hintLabel:GetText())
local deadlineBefore = ses.turnDeadline
local startedBefore = ses.thinkClock.seats[1] and ses.thinkClock.seats[1].startedAt
local tableSeenBefore = tableUI.timerSeenAt
local tableStartedBefore = tableUI.thinkClock.seats[1] and tableUI.thinkClock.seats[1].startedAt
check(near(deadlineBefore, t0 + 25), "deadline unchanged during real play", deadlineBefore)
-- Press the existing minimize button (no new pause button).
local minBtn = App.minBtn
check(minBtn ~= nil and minBtn.scripts and minBtn.scripts.OnClick, "header minimize button exists")
minBtn.scripts.OnClick(minBtn, "LeftButton")
eq(App.root:IsShown(), false, "minimize hides addon window")
eq(ses:IsPracticePaused(), true, "minimize auto-pauses local practice")
local seqPaused = ses.seq
local discardCountPaused = #st.discards[1]
UI.time = t0 + 63.0 -- 60 hidden seconds
for _ = 1, 12 do App:OnTick() end
eq(ses.seq, seqPaused, "hidden practice: no session actions during 60 paused seconds")
eq(#st.discards[1], discardCountPaused, "hidden practice: no auto discard while paused")
eq(ses.turnDeadline, deadlineBefore, "hidden practice: host deadline frozen while paused")
check(near(ses.thinkClock.seats[1].startedAt, startedBefore), "hidden practice: think clock anchor frozen")
check(near(tableUI.timerSeenAt, tableSeenBefore), "hidden practice: table clock anchor frozen")
check(near(tableUI.thinkClock.seats[1].startedAt, tableStartedBefore), "hidden practice: UI ThinkClock anchor frozen")
check(near(ses.thinkClock.pools[1], 20), "hidden practice: long pool not consumed")

print("== reopen resumes from the same remaining time ==")
-- `/mj` (empty slash message) toggles the window open again.
App:OnSlash("")
eq(App.root:IsShown(), true, "/mj reopens the practice window")
eq(ses:IsPracticePaused(), false, "reopen clears practice pause")
check(near(ses.turnDeadline, deadlineBefore + 60), "host deadline shifted by 60 hidden seconds", ses.turnDeadline)
check(near(ses.thinkClock.seats[1].startedAt, startedBefore + 60), "host think clock anchor shifted by hidden seconds", ses.thinkClock.seats[1].startedAt)
check(near(tableUI.timerSeenAt, tableSeenBefore + 60), "table clock anchor shifted by hidden seconds", tableUI.timerSeenAt)
check(near(tableUI.thinkClock.seats[1].startedAt, tableStartedBefore + 60), "UI ThinkClock anchor shifted by hidden seconds", tableUI.thinkClock.seats[1].startedAt)
local display = tableUI:ThinkClockText(t0 + 63.0)
eq(display, "短考 2.0s", "reopened at 2.0s remaining in short consideration, not 0s or expired")
check(tableUI.hintLabel:GetText():find("短考 2.0s", 1, true) ~= nil, "reopened hint card shows preserved 2.0s", tableUI.hintLabel:GetText())
check(tableUI.dockTimerLabel:GetText() == "" or not tableUI.dockTimerLabel:IsShown(), "compact no-action turn uses left hint, not dock timer")

print("== resume continues to short, long, and timeout auto-tsumogiri ==")
UI.time = t0 + 64.8; App:OnTick()
eq(#st.discards[1], 0, "no discard 0.2s before preserved short window ends")
check(tableUI.hintLabel:GetText():find("短考 0.2s", 1, true) ~= nil, "short countdown reaches 0.2s after resume", tableUI.hintLabel:GetText())
UI.time = t0 + 65.2; App:OnTick()
eq(#st.discards[1], 0, "entering long consideration after resume does not auto-discard immediately")
check(tableUI.hintLabel:GetText():find("长考", 1, true) ~= nil, "resumed clock enters long consideration", tableUI.hintLabel:GetText())
UI.time = t0 + 84.8; App:OnTick()
eq(#st.discards[1], 0, "still no auto discard 0.2s before shifted 25s deadline")
check(tableUI.hintLabel:GetText():find("长考 0.2s", 1, true) ~= nil, "long countdown shows 0.2s left before timeout", tableUI.hintLabel:GetText())
UI.time = t0 + 85.2; App:OnTick()
check(#st.discards[1] == 1, "timeout auto-tsumogiri fires at shifted deadline after resume", #st.discards[1])
if #st.discards[1] == 1 then
  eq(st.discards[1][1].tile, drawn, "post-resume timeout discarded drawn tile")
  eq(st.discards[1][1].tsumogiri, true, "post-resume timeout discard is tsumogiri")
end
check(ses.thinkClock.pools[1] ~= nil and ses.thinkClock.pools[1] < 0.05, "only 20s real long consideration was charged (hidden time excluded)", ses.thinkClock.pools[1])
check(ses.seq > seqPaused, "practice advance resumed after reopen", ses.seq .. " vs " .. seqPaused)

print("== /mj hide also pauses; only local practice pauses ==")
do
  -- Use a fresh practice so it starts from a clean human turn.
  ses:LeaveRoom()
  UI.time = 90000
  check(ses:CreateLocalPractice(rules), "second practice started for /mj hide test")
  App.root:Show(); App:Refresh()
  local s2 = ses.game.state; local d2 = s2.drawnTile; local t2 = UI.time
  App:Refresh()
  -- `/mj` with empty message toggles closed; locally it must pause.
  App:OnSlash("")
  eq(App.root:IsShown(), false, "/mj hides practice window")
  eq(ses:IsPracticePaused(), true, "/mj hide auto-pauses practice")
  local seq2 = ses.seq
  UI.time = t2 + 40; for _ = 1, 8 do App:OnTick() end
  eq(ses.seq, seq2, "/mj hidden practice does not advance")
  eq(#s2.discards[1], 0, "/mj hidden practice does not timeout")
  App:OnSlash("")
  eq(App.root:IsShown(), true, "second /mj reopens")
  check(near(ses.turnDeadline, t2 + 25 + 40), "second reopen preserves remaining 25s from new time", ses.turnDeadline)
  UI.time = t2 + 64.5; App:OnTick()
  eq(#s2.discards[1], 0, "second practice still not timed out before shifted deadline")
  UI.time = t2 + 65.3; App:OnTick()
  eq(#s2.discards[1], 1, "second practice times out at shifted deadline")
  eq(s2.discards[1][1].tile, d2, "second practice discards drawn tile at timeout")
end
do
  -- Non-practice rooms keep running normally when the window is hidden.
  ses:LeaveRoom()
  ses.room = { roomId = "ROOM", hostId = "你", epoch = 1, members = { "你" }, settings = Util.copy(rules), status = "playing", joined = true, localPractice = false, at = UI.time }
  App.root:Show(); App:Refresh()
  eq(ses:PausePractice(UI.time), false, "non-local room cannot pause")
  App:OnSlash("")
  eq(App.root:IsShown(), false, "online window hides")
  eq(ses:IsPracticePaused(), false, "online window hide does not pause")
  App:OnSlash("")
  eq(App.root:IsShown(), true, "online window reopens")
end

print(string.format("UI PRACTICE PAUSE: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
