-- Riichi Table - UI test for online lobby "robot fill" option, start with bots, and host exit.
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local UI = dofile(root .. "/tests/ui_mock.lua")
local App, Session = UI.App, UI.Session
local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function click(btn, label)
  if not btn then error("missing button: " .. tostring(label)) end
  local sc = btn.scripts and btn.scripts.OnClick
  if not sc then error("button has no OnClick: " .. tostring(label)) end
  sc(btn, "LeftButton")
end
local function labelOf(btn) return btn and btn.label and btn.label:GetText() or "" end

UI.time = 30000
local env = {
  myId = "HostPlayer",
  clock = function() return UI.time end,
  getGroupIds = function() return { "HostPlayer", "队友甲", "队友乙", "队友丙" } end,
  inGroup = function() return true end,
  notify = function(kind, text) end,
  onChange = function(ses) App:OnSessionChanged(ses) end,
  newRoomId = function() return "R8BOT" end,
  newSeed = function() return 24680 end,
  comm = { sendGroup = function() end, sendWhisper = function() end },
}
local ses = Session.new(env)
App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
App.helpShown = false
App.root:Show()
App:Refresh()

-- create an online room through the welcome button
click(App.lobby.createRoomBtn, "create room")
check(ses.room ~= nil and ses.room.status == "lobby", "online room created via welcome button")
check(ses.room.settings.botFill == false, "botFill defaults off in new online room")
check(App.lobby.view:IsShown() and App.lobby.mode == "active", "host lobby screen shown")
check(App.exitBtn and not App.exitBtn:IsShown(), "header exit hidden in lobby (lobby has its own buttons)")

local lobby = App.lobby
check(labelOf(lobby.startBtn) == "开始游戏（1/4）", "start label with sole human and botFill off", labelOf(lobby.startBtn))
check(lobby.startBtn.enabled == false, "start disabled with sole human and botFill off")
check(labelOf(lobby.settingBotFill.b1) == "不补位" and labelOf(lobby.settingBotFill.b2) == "补位", "bot fill buttons present")
check(lobby.settingBotFill.b2.enabled == true, "host can click bot fill")
check(lobby.roomCode:GetText():find("1 / 4") ~= nil, "room code shows one seated", lobby.roomCode:GetText())
check(lobby.seatRows[2].name:GetText() == "空位", "seat 2 shown empty with botFill off")

-- turn on bot fill via the real settings button
click(lobby.settingBotFill.b2, "botFill on")
check(ses.room.settings.botFill == true, "clicking 补位 turns botFill on")
check(labelOf(lobby.startBtn) == "开始游戏（补3电脑）", "start label shows three bots", labelOf(lobby.startBtn))
check(lobby.startBtn.enabled == true, "start enabled with botFill on")
check(lobby.roomCode:GetText():find("机器人补位") ~= nil and lobby.roomCode:GetText():find("补3") ~= nil, "room code shows bot fill", lobby.roomCode:GetText())
check(lobby.seatRows[2].name:GetText() == "空位（将补机器人）", "empty seat explains bot fill", lobby.seatRows[2].name:GetText())
check(lobby.seatRows[2].sub:GetText():find("开始后由电脑补位") ~= nil, "empty seat sub explains bot fill", lobby.seatRows[2].sub:GetText())
check(lobby.lobbyHint:GetText():find("还缺 3 个座位") ~= nil, "lobby hint explains missing seats", lobby.lobbyHint:GetText())
check(#ses.room.members == 1, "botFill does not add bot members before start")
UI:Capture("lobby_botfill")

-- toggle back off and on again
click(lobby.settingBotFill.b1, "botFill off")
check(ses.room.settings.botFill == false and lobby.startBtn.enabled == false, "turning botFill off disables start again")
check(lobby.seatRows[2].name:GetText() == "空位", "empty seat plain after botFill off")
click(lobby.settingBotFill.b2, "botFill on again")
check(ses.room.settings.botFill == true and lobby.startBtn.enabled == true, "botFill on again")

-- start the match: host + three bots
click(lobby.startBtn, "start game")
check(ses.room ~= nil and ses.room.status == "playing", "start button started online room with bots")
check(#ses.room.members == 4, "room filled to four seats", #ses.room.members)
check(ses.room.members[1] == "HostPlayer", "host seat1")
check(ses:IsBotSeat(2) and ses:IsBotSeat(3) and ses:IsBotSeat(4), "seats 2-4 are bots")
check(ses:GetSeatDisplayName(2) == "电脑·青岚" and ses:GetSeatDisplayName(3) == "电脑·白露" and ses:GetSeatDisplayName(4) == "电脑·玄霜", "bot display names resolved", ses:GetSeatDisplayName(2) .. "/" .. ses:GetSeatDisplayName(3) .. "/" .. ses:GetSeatDisplayName(4))
check(ses.autoSeats[2] == true and ses.autoSeats[3] == true and ses.autoSeats[4] == true and ses.autoSeats[1] == nil, "host AI auto seats marked")
check(App.table.view:IsShown() and not App.lobby.view:IsShown(), "table view shown after bot-fill start")
check(App.exitBtn:IsShown() and labelOf(App.exitBtn) == "离开牌桌", "header exit visible in online bot game")
check(App.headerTitle:GetText():find("东1局") ~= nil, "header shows round title", App.headerTitle:GetText())
local st = ses.game.state
local sub2 = App.table:SeatSubText(st, 2, true)
local sub1 = App.table:SeatSubText(st, 1, true)
check(sub2 == "电脑" or sub2:find("电脑") ~= nil, "bot seat sub-label shows 电脑", sub2)
check(sub1:find("电脑") == nil, "human host seat not labelled 电脑", sub1)
UI:Capture("table_botfill")

-- host exit confirmation mentions disbanding, cancel works, then confirm leaves
click(App.exitBtn, "open exit confirm")
check(App.exitFrame:IsShown() and App.exitTitle:GetText() == "离开牌桌？", "host exit confirm opens")
check(App.exitDesc:GetText():find("房主") ~= nil and App.exitDesc:GetText():find("解散") ~= nil, "host confirm explains disband", App.exitDesc:GetText())
check(labelOf(App.exitConfirm) == "离开并解散", "host confirm button label", labelOf(App.exitConfirm))
click(App.exitCancel, "cancel exit")
check(not App.exitFrame:IsShown() and ses.room ~= nil and ses.room.status == "playing", "cancel keeps bot game running")
click(App.exitBtn, "open exit confirm again")
click(App.exitConfirm, "confirm exit")
check(ses.room == nil and ses.game == nil, "confirming exit closes room and clears game")
check(App.lobby.view:IsShown() and App.lobby.mode == "welcome", "returns to welcome screen")
check(not App.exitFrame:IsShown() and not App.exitBtn:IsShown(), "dialog and exit button hidden")

-- self-echo sender detection used by CHAT_MSG_ADDON handler
App.myId = "HostPlayer"; App.myName = "HostPlayer"; App.myRealm = "金色平原"
check(App:IsOwnSender("HostPlayer") == true, "own sender detected by canonical name")
check(App:IsOwnSender("HostPlayer-金色平原") == true, "own sender detected with own realm")
check(App:IsOwnSender("队友甲") == false, "teammate sender not treated as self")
check(App:IsOwnSender("队友甲-金色平原") == false, "teammate with realm not treated as self")
check(App:IsOwnSender("HostPlayer-其他服务器") == false, "same name on another realm not treated as self")
check(App:IsOwnSender(nil) == false, "nil sender not self")

print(string.format("BOTFILL UI: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
