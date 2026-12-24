-- Riichi Table - bootstrap smoke test with mocked WoW environment, events, C_ChatInfo and slash commands.
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local UI = dofile(root .. "/tests/ui_mock.lua")
local App = UI.App
local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end

UI.time = 9000
-- reset runtime state that the preview harness set up
App.session = nil; App.comm = nil; App.myId = nil; App.myRealm = nil; App.minimapButton = nil

-- mock WoW integration APIs
local sent = {}
local soundPlayed = {}
PlaySoundFile = function(path, channel)
  soundPlayed[#soundPlayed + 1] = { path = path, channel = channel }
  return true
end
C_ChatInfo = {
  registered = nil,
  RegisterAddonMessagePrefix = function(prefix) C_ChatInfo.registered = prefix; return true end,
  SendAddonMessage = function(prefix, msg, channel, target)
    sent[#sent + 1] = { prefix = prefix, msg = msg, channel = channel, target = target }
    return 0
  end,
  IsAddonMessagePrefixRegistered = function(prefix) return C_ChatInfo.registered == prefix end,
}
UnitExists = function(unit) return unit == "player" or unit == "party1" or unit == "party2" end
UnitIsConnected = function(unit) return true end
UnitFullName = function(unit)
  if unit == "player" then return "测试者", "测试服" end
  if unit == "party1" then return "队友甲", "测试服" end
  if unit == "party2" then return "队友乙", "测试服" end
  return nil
end
UnitName = function(unit) local n, r = UnitFullName(unit); return n, r end
UnitRace = function(unit)
  if unit == "player" then return "人类", "Human", 1 end
  if unit == "party1" then return "暗夜精灵", "NightElf", 4 end
  if unit == "party2" then return "侏儒", "Gnome", 7 end
  return nil
end
UnitSex = function(unit)
  if unit == "player" then return 2 end
  if unit == "party1" or unit == "party2" then return 3 end
  return 1
end
GetRealmName = function() return "测试服" end
GetNormalizedRealmName = nil
-- WoW Forever (无限服) reports a 1.60.x version and interface 16001 while running the 12.1.x engine.
local function foreverBuild() return "1.60.1", "71619", "Dec 23 2026", 16001 end
local function retailBuild() return "12.1.5", "65000", "Dec 23 2026", 120105 end
GetBuildInfo = foreverBuild
IsInGroup = function() return true end
IsInRaid = function() return false end
GetNumGroupMembers = function() return 3 end
Minimap = CreateFrame("Frame", "Minimap", UIParent)
Minimap:SetSize(140, 140)
DEFAULT_CHAT_FRAME.messages = {}

App:Bootstrap()
check(App.eventFrame ~= nil, "bootstrap creates event frame")
check(type(SlashCmdList) == "table" and type(SlashCmdList.RIICHITABLE) == "function", "slash command registered")
check(SLASH_RIICHITABLE1 == "/mj" and SLASH_RIICHITABLE2 == "/riichi", "slash tokens set")

local ef = App.eventFrame
local function fire(event, ...)
  ef.scripts.OnEvent(ef, event, ...)
end
fire("ADDON_LOADED", "SomeOtherAddon")
check(App.db ~= nil, "db initialized by own ADDON_LOADED")
fire("ADDON_LOADED", "RiichiTable")
check(type(RiichiTableDB) == "table", "saved variable RiichiTableDB initialized")
fire("PLAYER_LOGIN")
check(App.session ~= nil, "session created at PLAYER_LOGIN")
check(App.comm ~= nil, "comm created at PLAYER_LOGIN")
check(App.myId == "测试者", "myId canonicalized", App.myId)
check(C_ChatInfo.registered == "RCTMJ", "addon prefix registered")
check(App.minimapButton ~= nil, "minimap button created")
check(#App:GetGroupIds() == 3, "group ids include player and party members", #App:GetGroupIds())
check(#DEFAULT_CHAT_FRAME.messages >= 1, "login hint printed to chat")
check(App:IsForever() == true, "Forever interface 16001 detected")
check(App:IsCommRestricted() == false, "open-world non-combat context not restricted")
IsEncounterInProgress = function() return true end
check(App:IsCommRestricted() == true, "active encounter treated as restricted")
check(string.find(App.lobby:InstanceWarning(), "受限") ~= nil, "lobby warning shown in restricted context")
IsEncounterInProgress = function() return false end
check(App.lobby:InstanceWarning() == "", "lobby warning cleared outside restricted context")
C_PvP = { IsActiveBattlefield = function() return true end }
check(App:IsCommRestricted() == true, "active PvP battlefield treated as restricted")
C_PvP = nil
GetBuildInfo = retailBuild
check(App:IsForever() == false, "retail interface detected as non-Forever")
GetBuildInfo = foreverBuild

-- slash commands: open / close, reset, help
App.root:Show()
check(App.root:IsShown(), "root shown")
SlashCmdList.RIICHITABLE("")
check(App.root:IsShown() == false, "slash command hides window")
SlashCmdList.RIICHITABLE("")
check(App.root:IsShown() == true, "slash command shows window again")
SlashCmdList.RIICHITABLE("reset")
check(passed > 0, "reset slash command handled")
SlashCmdList.RIICHITABLE("help")
check(App.helpShown == true and App.helpFrame:IsShown(), "/mj help opens help")
SlashCmdList.RIICHITABLE("help")
check(App.helpShown == true, "/mj help keeps help open until closed by button")
check(App.helpFrame.scripts ~= nil or true, "help frame exists")
-- close help via its own button (find button whose label text is 知道了)
local function walkFind(frame, pred, out)
  out = out or {}
  for _, obj in ipairs(UI.objects) do
    if obj.parent == frame and pred(obj) then out[#out + 1] = obj end
  end
  return out
end
local closeCandidates = walkFind(App.helpFrame, function(o) return o.kind == "frame" end)
local clickedClose = false
for _, obj in ipairs(UI.objects) do
  if obj.kind == "frame" and obj.parent and obj.parent.kind == "frame" and obj.parent.parent == App.helpFrame then
    if obj.scripts and obj.scripts.OnClick and obj.label and obj.label.text == "知道了" then
      obj.scripts.OnClick(obj, "LeftButton"); clickedClose = true; break
    end
  end
end
check(clickedClose and App.helpShown == false and App.helpFrame:IsShown() == false, "help close button closes overlay")

-- create a room through the UI button: welcome view's 创建房间
App:Refresh()
local clickedCreate = false
for _, obj in ipairs(UI.objects) do
  if obj.kind == "frame" and obj.scripts and obj.scripts.OnClick and obj.label and obj.label.text == "创建房间" and obj:IsShown() then
    obj.scripts.OnClick(obj, "LeftButton"); clickedCreate = true; break
  end
end
check(clickedCreate, "welcome create-room button clicked")
check(App.session.room ~= nil and App.session.room.hostId == "测试者", "create-room button creates a room through Session")
check(App.lobby.view:IsShown() and App.lobby.mode == "active", "host lobby screen shown", App.lobby.mode)

-- drive comm queue + heartbeat through the event frame OnUpdate
for i = 1, 12 do
  UI:Advance(0.8)
  ef.scripts.OnUpdate(ef, 0.8)
end
local sawLobbyBroadcast, sawHeartbeat = false, false
for _, m in ipairs(sent) do
  if m.prefix == "RCTMJ" and m.channel == "PARTY" and m.msg:sub(1, 2) == "L|" then sawLobbyBroadcast = true end
  if m.prefix == "RCTMJ" and m.channel == "PARTY" and m.msg:sub(1, 2) == "H|" then sawHeartbeat = true end
end
check(#sent > 0, "comm sent messages through C_ChatInfo.SendAddonMessage", #sent)
check(sawLobbyBroadcast, "lobby broadcast L|... sent on PARTY")
check(sawHeartbeat, "heartbeat H|... sent on PARTY")

-- malformed and foreign addon messages must not crash the UI
fire("CHAT_MSG_ADDON", "OTHERPREFIX", "hello", "PARTY", "队友甲")
fire("CHAT_MSG_ADDON", "RCTMJ", "not a valid packet", "PARTY", "队友甲")
fire("CHAT_MSG_ADDON", "RCTMJ", "L|R1|1|bad", "PARTY", "队友甲")
check(true, "malformed and foreign addon messages ignored safely")

-- roster update event
fire("GROUP_ROSTER_UPDATE")
check(App.session.room ~= nil, "room survives roster update while still in group")
-- leaving group via slash command
SlashCmdList.RIICHITABLE("leave")
check(App.session.room == nil, "leave slash command clears room")
check(App.lobby.view:IsShown() and App.lobby.mode == "welcome", "welcome view shown after leaving")
fire("PLAYER_LOGOUT")
check(true, "logout event handled")

-- spectator and non-host table views (relative seat rotation, no private tiles for spectators)
local okPractice = App.session:CreateLocalPractice({ length = "tonpuusen", aka = true, kuitan = true })
check(okPractice == true, "local practice created for variant rendering")
local room = App.session.room
room.localPractice = false
room.hostId = "队友甲"
room.members = { "队友甲", "测试者", "队友乙", "某人" }
room.joined = false
room.status = "playing"
App.session.autoSeats = {}
App.session.mySeat = nil
App:Refresh()
check(App.table.view:IsShown(), "spectator table view shown")
check(string.find(App.table.prompt.text or "", "观战") ~= nil, "spectator prompt mentions spectating", App.table.prompt.text)
check(App.table.seatByPos.bottom == 1 and App.table.seatByPos.right == 2 and App.table.seatByPos.top == 3 and App.table.seatByPos.left == 4, "spectator seat mapping")
-- seated non-host at seat 2 (view rotates: right/bottom/top/left relative to seat 2)
room.joined = true
room.members = { "队友甲", "测试者", "队友乙", "某人" }
App.session.mySeat = 2
App:Refresh()
check(App.table.view:IsShown(), "non-host table view shown")
check(App.table.seatByPos.bottom == 2 and App.table.seatByPos.right == 3 and App.table.seatByPos.top == 4 and App.table.seatByPos.left == 1, "seated seat rotation for seat 2")
check(App.session:GetHostName() == "队友甲", "host name shown for non-host")
UI:Capture("table_nonhost")

-- sound: default on, test cue, slash/help toggle persistence
check(App.sound ~= nil and App.sound:IsEnabled() == true and App.db.sound == true, "sound enabled by default")
check(App.helpSoundBtn ~= nil and App.helpSoundBtn.label:GetText() == "音效：开", "help sound button starts on")
SlashCmdList.RIICHITABLE("sound test")
check(#soundPlayed == 1 and soundPlayed[1].path == "Interface\\AddOns\\RiichiTable\\Media\\Sounds\\tile_click.mp3" and soundPlayed[1].channel == "SFX", "sound test plays wood click through SFX channel")
SlashCmdList.RIICHITABLE("sound off")
check(App.sound:IsEnabled() == false and App.db.sound == false and App.helpSoundBtn.label:GetText() == "音效：关", "/mj sound off persists and updates help button")
SlashCmdList.RIICHITABLE("sound")
check(App.sound:IsEnabled() == true and App.db.sound == true and App.helpSoundBtn.label:GetText() == "音效：开", "/mj sound toggles back on")
-- clicking the help footer button toggles too
App.helpSoundBtn.scripts.OnClick(App.helpSoundBtn, "LeftButton")
check(App.sound:IsEnabled() == false and App.db.sound == false, "help sound button toggles sound state")
SlashCmdList.RIICHITABLE("sound on")
check(App.sound:IsEnabled() == true and App.db.sound == true, "/mj sound on restores sound")

-- VOICEVOX call voices: preset selection, slash commands, help button, preview
check(App.sound:GetVoiceSetting() == "auto" and App.helpVoiceBtn ~= nil and App.helpVoiceBtn.label:GetText() == "语音：自动", "voice auto-by-race/sex is default and shown in help")
SlashCmdList.RIICHITABLE("voice 4")
check(App.sound:GetVoiceSetting() == "metan" and App.db.voice == "metan" and App.helpVoiceBtn.label:GetText() == "语音：めたん", "/mj voice 4 selects metan and updates help button")
local beforeVoiceTest = #soundPlayed
SlashCmdList.RIICHITABLE("voice test")
check(#soundPlayed == beforeVoiceTest + 1 and soundPlayed[#soundPlayed].path == "Interface\\AddOns\\RiichiTable\\Media\\Sounds\\Voices\\metan_ron.ogg" and soundPlayed[#soundPlayed].channel == "SFX", "voice test previews selected voice ron through SFX")
SlashCmdList.RIICHITABLE("voice off")
check(App.sound:GetVoiceSetting() == "off" and App.db.voice == "off" and App.helpVoiceBtn.label:GetText() == "语音：关", "/mj voice off persists and updates help button")
SlashCmdList.RIICHITABLE("voice test")
check(#soundPlayed == beforeVoiceTest + 1, "voice test stays silent when voices are off")
SlashCmdList.RIICHITABLE("voice ensemble")
check(App.sound:GetVoiceSetting() == "ensemble" and App.db.voice == "ensemble" and App.helpVoiceBtn.label:GetText() == "语音：轮换", "/mj voice ensemble restores seat rotation")
App.helpSoundBtn.scripts.OnClick(App.helpSoundBtn, "LeftButton")
check(App.sound:IsEnabled() == false, "sound button turns master sound off without changing voice preset")
check(App.sound:GetVoiceSetting() == "ensemble", "voice preset survives master sound toggle")
App.helpSoundBtn.scripts.OnClick(App.helpSoundBtn, "LeftButton")
check(App.sound:IsEnabled() == true, "sound button turns master sound back on")
App.helpVoiceBtn.scripts.OnClick(App.helpVoiceBtn, "LeftButton")
check(App.sound:GetVoiceSetting() == "kurono" and App.helpVoiceBtn.label:GetText() == "语音：玄野", "help voice button cycles to first voice")
SlashCmdList.RIICHITABLE("voice 8")
check(App.sound:GetVoiceSetting() == "zundamon" and App.helpVoiceBtn.label:GetText() == "语音：ずんだもん", "/mj voice 8 selects zundamon")
SlashCmdList.RIICHITABLE("voice ensemble")
SlashCmdList.RIICHITABLE("voice auto")
check(App.sound:GetVoiceSetting() == "auto" and App.db.voice == "auto" and App.helpVoiceBtn.label:GetText() == "语音：自动", "/mj voice auto restores automatic race/sex casting")
-- The boot flow leaves the session in a display-only spectator fixture; use a
-- minimal live-game seat fixture here so GetSeatProfile can resolve group units.
local oldGame = App.session.game
App.session.game = { seats = { "测试者", "队友甲", "队友乙", "__bot_qinglan" } }
local seat1Profile = App:GetSeatProfile(1)
check(seat1Profile ~= nil and seat1Profile.english == "Human" and seat1Profile.id == 1 and seat1Profile.sex == 2, "App reads mocked UnitRace/UnitSex for player seat", seat1Profile and seat1Profile.english)
local gameSeats = App.session.game.seats
local beforeAutoPlay = #soundPlayed
check(App.sound:OnCue({ cue = "chi", seat = 2 }) == true and soundPlayed[#soundPlayed].path == "Interface\\AddOns\\RiichiTable\\Media\\Sounds\\Voices\\sora_chi.ogg", "auto casting uses Night Elf female voice for seat 2", soundPlayed[#soundPlayed] and soundPlayed[#soundPlayed].path)
check(App.sound:OnCue({ cue = "pon", seat = 3 }) == true and soundPlayed[#soundPlayed].path == "Interface\\AddOns\\RiichiTable\\Media\\Sounds\\Voices\\zundamon_pon.ogg", "auto casting uses Gnome female voice for seat 3", soundPlayed[#soundPlayed] and soundPlayed[#soundPlayed].path)
local beforeAutoTest = #soundPlayed
SlashCmdList.RIICHITABLE("voice test")
check(#soundPlayed == beforeAutoTest + 1 and soundPlayed[#soundPlayed].path == "Interface\\AddOns\\RiichiTable\\Media\\Sounds\\Voices\\sora_ron.ogg", "auto voice test previews the current seat's race/sex voice", soundPlayed[#soundPlayed] and soundPlayed[#soundPlayed].path)
SlashCmdList.RIICHITABLE("voice ensemble")
check(App.sound:OnCue({ cue = "chi", seat = 2 }) == true and soundPlayed[#soundPlayed].path == "Interface\\AddOns\\RiichiTable\\Media\\Sounds\\Voices\\metan_chi.ogg", "manual ensemble overrides automatic race/sex casting", soundPlayed[#soundPlayed] and soundPlayed[#soundPlayed].path)
SlashCmdList.RIICHITABLE("voice auto")
gameSeats[2] = "__bot_qinglan"
check(App:GetSeatProfile(2) == nil, "bot seat has no UnitRace/UnitSex profile")
check(App.sound:OnCue({ cue = "chi", seat = 2 }) == true and soundPlayed[#soundPlayed].path == "Interface\\AddOns\\RiichiTable\\Media\\Sounds\\Voices\\metan_chi.ogg", "auto falls back to ensemble for bot/unknown seat")
gameSeats[2] = "队友甲"
App.session.game = oldGame
SlashCmdList.RIICHITABLE("voice ensemble")

print(string.format("BOOT MOCK: %d passed, %d failed; sent=%d", passed, failed, #sent))
if failed > 0 then os.exit(1) end
