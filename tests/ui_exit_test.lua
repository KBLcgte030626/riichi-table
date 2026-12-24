-- Riichi Table - exit-flow UI test: header exit button, confirmation dialog, hand-end exit, local/host/guest/spectator variants.
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local UI = dofile(root .. "/tests/ui_mock.lua")
local App, Session, Game = UI.App, UI.Session, UI.Game
local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end

UI.time = 20000
local env = {
  myId = "ExitTester",
  clock = function() return UI.time end,
  getGroupIds = function() return { "ExitTester", "队友甲", "队友乙" } end,
  inGroup = function() return true end,
  notify = function(kind, text) end,
  onChange = function(ses) App:OnSessionChanged(ses) end,
  newRoomId = function() return "REXIT" end,
  newSeed = function() return 777001 end,
  comm = { sendGroup = function() end, sendWhisper = function() end },
}
local ses = Session.new(env)
ses.defaultSettings.length = "tonpuusen"
ses.defaultSettings.aka = true
ses.defaultSettings.kuitan = true
App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
App.helpShown = false
App.root:Show()
App:Refresh()

local function click(btn, label)
  if not btn then error("missing button: " .. tostring(label)) end
  local sc = btn.scripts and btn.scripts.OnClick
  if not sc then error("button has no OnClick: " .. tostring(label)) end
  sc(btn, "LeftButton")
end
local function labelOf(btn) return btn and btn.label and btn.label:GetText() or "" end
local function hidden(frame) return frame == nil or not frame:IsShown() end

-- ---------------------------------------------------------------
-- local practice: exit during our discard turn, cancel then confirm
-- ---------------------------------------------------------------
check(App.lobby.view:IsShown() and hidden(App.exitBtn), "welcome hides header exit button")
click(App.lobby.practiceBtn, "practice")
check(ses.room ~= nil and ses.room.localPractice == true, "practice started")
check(App.table.view:IsShown(), "table view shown in practice")
check(App.exitBtn:IsShown(), "header exit button visible during practice")
check(labelOf(App.exitBtn) == "退出练习", "practice exit button label", labelOf(App.exitBtn))
check(hidden(App.exitFrame), "confirm dialog starts hidden")

click(App.exitBtn, "header exit")
check(App.exitFrame:IsShown() and App.exitShown == true, "confirm dialog opens from header")
check(App.exitTitle:GetText() == "退出练习？", "practice confirm title", App.exitTitle:GetText())
check(string.find(App.exitDesc:GetText(), "单机练习") ~= nil and string.find(App.exitDesc:GetText(), "进度") ~= nil, "practice confirm explains lost progress", App.exitDesc:GetText())
check(labelOf(App.exitConfirm) == "退出练习", "practice confirm button label", labelOf(App.exitConfirm))
check(labelOf(App.exitCancel) == "继续游戏", "cancel button label", labelOf(App.exitCancel))
UI:Capture("exit_confirm")

click(App.exitCancel, "cancel exit")
check(hidden(App.exitFrame) and App.exitShown == false, "cancel closes confirm")
check(ses.room ~= nil and App.table.view:IsShown(), "cancel keeps the game running")

click(App.exitBtn, "header exit again")
check(App.exitFrame:IsShown(), "confirm reopens")
click(App.exitConfirm, "confirm exit")
check(ses.room == nil and ses.game == nil, "confirming practice exit clears room and game")
check(App.lobby.view:IsShown() and App.lobby.mode == "welcome", "practice exit returns to welcome screen")
check(hidden(App.table.view) and hidden(App.result.frame) and hidden(App.exitBtn), "table, result and exit button hidden after exit")
check(hidden(App.exitFrame) and App.exitShown == false, "confirm dialog hidden after exit")

-- ---------------------------------------------------------------
-- practice handEnd draw overlay: explicit leave button + confirm
-- ---------------------------------------------------------------
click(App.lobby.practiceBtn, "practice again")
check(ses.room ~= nil and ses.game ~= nil, "second practice started")
local drawOk = ses.game:finishDraw("exhaustive")
check(drawOk == true and ses.game.state.phase == "handEnd", "forced exhaustive draw handEnd for UI test")
App:Refresh()
check(App.result.frame:IsShown(), "result overlay shown at handEnd")
check(App.exitBtn:IsShown(), "header exit still visible above result overlay")
check(App.result.btnLeave:IsShown() and labelOf(App.result.btnLeave) == "离开牌桌", "hand-end panel offers leave button", labelOf(App.result.btnLeave))
check(App.result.btnPrimary:IsShown() and labelOf(App.result.btnPrimary) == "下一局", "hand-end panel still offers next hand")
check(App.result.note:GetText() == "约 6 秒后自动继续", "practice hand-end auto note", App.result.note:GetText())
click(App.result.btnLeave, "handEnd leave")
check(App.exitFrame:IsShown() and App.exitTitle:GetText() == "退出练习？", "hand-end leave opens practice confirm")
click(App.exitConfirm, "confirm from result")
check(ses.room == nil and App.lobby.view:IsShown() and hidden(App.result.frame), "confirm from handEnd returns to welcome")

-- ---------------------------------------------------------------
-- network variants: host / guest / spectator confirm texts and leave
-- ---------------------------------------------------------------
local rules = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
local function fakeNetworkRoom(hostId, members, mySeat, joined)
  local g = Game.new(424242, { "甲", "乙", "丙", "丁" }, rules)
  ses.room = { roomId = "RTEST", hostId = hostId, epoch = 2, members = members, settings = rules, status = "playing", joined = joined, localPractice = false, at = UI.time }
  ses.game = g; ses.gameId = "GTEST"; ses.seq = 0; ses.actionLog = ""; ses.mySeat = mySeat; ses.autoSeats = {}; ses.lastHostSeen = UI.time
  App:Refresh()
end

fakeNetworkRoom("ExitTester", { "ExitTester", "队友甲", "队友乙", "队友丙" }, 1, true)
check(App.table.view:IsShown(), "network table view shown (host)")
check(App.exitBtn:IsShown() and labelOf(App.exitBtn) == "离开牌桌", "network header exit label")
click(App.exitBtn, "host exit")
check(App.exitFrame:IsShown() and App.exitTitle:GetText() == "离开牌桌？", "host confirm title")
check(string.find(App.exitDesc:GetText(), "房主") ~= nil and string.find(App.exitDesc:GetText(), "解散") ~= nil, "host confirm explains room disband", App.exitDesc:GetText())
check(labelOf(App.exitConfirm) == "离开并解散", "host confirm button label", labelOf(App.exitConfirm))
click(App.exitCancel, "host cancel")
check(hidden(App.exitFrame) and ses.room ~= nil and ses.room.hostId == "ExitTester", "host cancel keeps room")

-- guest (non-host, seated)
fakeNetworkRoom("队友甲", { "队友甲", "ExitTester", "队友乙", "队友丙" }, 2, true)
check(App.table.view:IsShown(), "network table view shown (guest)")
click(App.exitBtn, "guest exit")
check(App.exitFrame:IsShown() and App.exitTitle:GetText() == "离开牌桌？", "guest confirm title")
check(string.find(App.exitDesc:GetText(), "托管") ~= nil, "guest confirm explains AI takeover", App.exitDesc:GetText())
check(labelOf(App.exitConfirm) == "离开牌桌", "guest confirm button label", labelOf(App.exitConfirm))
click(App.exitCancel, "guest cancel")
check(hidden(App.exitFrame) and ses.room ~= nil, "guest cancel keeps room")

-- spectator
fakeNetworkRoom("队友甲", { "队友甲", "队友乙", "队友丙" }, nil, false)
check(App.table.view:IsShown(), "spectator table view shown")
click(App.exitBtn, "spectator exit")
check(App.exitFrame:IsShown() and App.exitTitle:GetText() == "离开牌桌？", "spectator confirm title")
check(string.find(App.exitDesc:GetText(), "观战") ~= nil, "spectator confirm explains spectating", App.exitDesc:GetText())
check(labelOf(App.exitConfirm) == "离开牌桌", "spectator confirm button label", labelOf(App.exitConfirm))
click(App.exitConfirm, "spectator confirm leave")
check(ses.room == nil and ses.game == nil, "spectator leave clears room")
check(App.lobby.view:IsShown() and App.lobby.mode == "welcome", "spectator leave returns to welcome")
check(hidden(App.exitFrame) and hidden(App.exitBtn), "dialog and exit button hidden after spectator leave")

-- hidden window should also close any open confirmation without leaking state
fakeNetworkRoom("队友甲", { "队友甲", "ExitTester", "队友乙", "队友丙" }, 2, true)
click(App.exitBtn, "open confirm before hide")
check(App.exitFrame:IsShown(), "confirm open before hiding window")
App:HideWindow()
check(hidden(App.exitFrame) and App.exitShown == false, "hiding window closes confirm and clears state")
App:ShowWindow()
check(hidden(App.exitFrame) and App.root:IsShown(), "showing window again does not resurrect confirm")

print(string.format("EXIT UI: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
