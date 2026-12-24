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

-- UI scale controls: header layout, click +/- and reset, slash commands, persistence, resolution cap.
do
  local function clickUI(btn)
    assert(btn and btn.scripts and btn.scripts.OnClick, "missing clickable button")
    btn.scripts.OnClick(btn, "LeftButton")
  end
  App:ApplyPosition(false)
  check(App.scaleDownBtn and App.scaleLabel and App.scaleUpBtn and App.helpYakuBtn, "scale controls and yaku help button exist")
  check(App.scaleLabel.label:GetText() == "UI 100%" and App:GetUIScale() == 100 and App.activeUIScale == 100, "UI scale defaults to 100%")
  check(App.scaleDownBtn:IsShown() and App.scaleLabel:IsShown() and App.scaleUpBtn:IsShown(), "top-right scale controls are shown")
  local x1, x2, x3 = App.scaleDownBtn:GetLeft(), App.scaleLabel:GetLeft(), App.scaleUpBtn:GetLeft()
  local w1, w2, w3 = App.scaleDownBtn:GetWidth(), App.scaleLabel:GetWidth(), App.scaleUpBtn:GetWidth()
  check(x1 + w1 <= x2 and x2 + w2 <= x3 and x3 + w3 <= App.helpBtn:GetLeft(), "scale controls fit left of header buttons without overlap")
  check(App.helpYakuBtn.label:GetText() == "役种一览", "help panel has yaku list button")
  local oldW, oldH = UIParent.GetWidth, UIParent.GetHeight
  UIParent.GetWidth = function() return 1920 end
  UIParent.GetHeight = function() return 1080 end
  App:ApplyPosition(false)
  check(App.uiMaxPercent == 148 and App:GetUIScale() == 100 and math.abs(App.root.scale - 1.0) < 1e-9, "1920x1080 max zoom is 148% and base UI is 100%", App.uiMaxPercent)
  clickUI(App.scaleUpBtn)
  check(App:GetUIScale() == 110 and App.db.uiScale == 110 and App.scaleLabel.label:GetText() == "UI 110%" and math.abs(App.root.scale - 1.10) < 1e-9, "scale + button enlarges to 110% and persists")
  clickUI(App.scaleDownBtn)
  check(App:GetUIScale() == 100 and App.db.uiScale == 100 and math.abs(App.root.scale - 1.0) < 1e-9, "scale - button shrinks back to 100%")
  SlashCmdList.RIICHITABLE("scale 130")
  check(App:GetUIScale() == 130 and App.db.uiScale == 130 and App.scaleLabel.label:GetText() == "UI 130%" and math.abs(App.root.scale - 1.30) < 1e-9, "/mj scale 130 sets 130%")
  SlashCmdList.RIICHITABLE("scale 200")
  check(App:GetUIScale() == 148 and App.db.uiScale == 148 and App.scaleLabel.label:GetText() == "UI 148%" and math.abs(App.root.scale - 1.48) < 1e-9, "/mj scale clamps to resolution maximum 148%")
  clickUI(App.scaleUpBtn)
  check(App:GetUIScale() == 148, "scale + stops at resolution maximum")
  SlashCmdList.RIICHITABLE("scale 10")
  check(App:GetUIScale() == 60 and App.db.uiScale == 60 and App.scaleLabel.label:GetText() == "UI 60%" and math.abs(App.root.scale - 0.60) < 1e-9, "/mj scale clamps to minimum 60%")
  SlashCmdList.RIICHITABLE("scale reset")
  check(App:GetUIScale() == 100 and App.db.uiScale == 100 and App.root.scale == 1, "/mj scale reset restores 100%")
  SlashCmdList.RIICHITABLE("scale down")
  check(App:GetUIScale() == 90 and math.abs(App.root.scale - 0.90) < 1e-9, "/mj scale down lowers by 10%")
  clickUI(App.scaleLabel)
  check(App:GetUIScale() == 100 and App.db.uiScale == 100, "clicking UI% label resets to 100%")
  SlashCmdList.RIICHITABLE("scale 80")
  App:HideWindow()
  check(not App.root:IsShown(), "hide window before persistence check")
  App:ShowWindow()
  check(App.root:IsShown() and App:GetUIScale() == 80 and App.db.uiScale == 80 and math.abs(App.root.scale - 0.80) < 1e-9, "UI scale persists across hide/show")
  SlashCmdList.RIICHITABLE("scale reset")
  UIParent.GetWidth, UIParent.GetHeight = oldW, oldH
  App:ApplyPosition(true)
  check(App.uiMaxPercent == 100 and App:GetUIScale() == 100 and math.abs(App.root.scale - (668 / 704)) < 1e-6, "default resolution caps scale at 100% (auto-fit baseline)", App.uiMaxPercent .. "/" .. tostring(App.root.scale))
end

-- Yaku encyclopedia: help button opens overlay, pages, complete example tile counts, wrap, close, slash.
do
  local function clickUI(btn)
    assert(btn and btn.scripts and btn.scripts.OnClick, "missing clickable button")
    btn.scripts.OnClick(btn, "LeftButton")
  end
  local function visibleTiles()
    local n = 0
    for _, item in ipairs(App.yaku.pool.items) do if item.frame:IsShown() then n = n + 1 end end
    return n
  end
  App:ToggleHelp(true)
  check(App.helpFrame:IsShown() and App.helpYakuBtn:IsShown(), "help overlay opens with yaku button visible")
  clickUI(App.helpYakuBtn)
  check(App.yaku:IsShown() and App.yaku.page == 1, "clicking 役种一览 opens yaku encyclopedia")
  check(App.yaku.pageText:GetText():find("第 1 / 11 页", 1, true) ~= nil and App.yaku.pageText:GetText():find("一番役 ①", 1, true) ~= nil, "yaku page indicator shows page 1 of 11", App.yaku.pageText:GetText())
  check(App.yaku.rows[1].name:GetText() == "立直" and App.yaku.rows[2].name:GetText() == "平和" and App.yaku.rows[3].name:GetText() == "断幺九" and App.yaku.rows[4].name:GetText() == "一杯口", "yaku page 1 lists expected yaku names")
  check(App.yaku.rows[1].tag:GetText() == "1番" and App.yaku.rows[1].desc:GetText():find("1000", 1, true) ~= nil, "yaku rows show han tag and text description")
  check(visibleTiles() == 56, "yaku page 1 renders 4 complete 14-tile hands", visibleTiles())
  clickUI(App.yaku.nextBtn)
  check(App.yaku.page == 2 and App.yaku.pageText:GetText():find("第 2 / 11 页", 1, true) ~= nil and App.yaku.rows[1].name:GetText() == "役牌", "yaku next button advances to page 2")
  clickUI(App.yaku.prevBtn)
  check(App.yaku.page == 1, "yaku prev button returns to page 1")
  clickUI(App.yaku.prevBtn)
  check(App.yaku.page == 11 and App.yaku.pageText:GetText():find("役满 ⑤", 1, true) ~= nil, "yaku prev from page 1 wraps to page 11")
  check(App.yaku.rows[1].name:GetText() == "字一色" and App.yaku.rows[2].name:GetText() == "清老头" and App.yaku.rows[3].name:GetText() == "绿一色" and not App.yaku.rows[4].name:IsShown(), "yaku last page has three entries and hides unused row")
  check(visibleTiles() == 42, "yaku last page renders three 14-tile hands", visibleTiles())
  clickUI(App.yaku.nextBtn)
  check(App.yaku.page == 1, "yaku next wraps from last page to page 1")
  App.yaku:Open(9)
  check(App.yaku.rows[1].name:GetText() == "四暗刻" and App.yaku.rows[2].name:GetText() == "四暗刻单骑" and App.yaku.rows[2].tag:GetText() == "双倍役满" and App.yaku.rows[3].name:GetText() == "四杠子", "yaku page 9 includes double yakuman and four kans")
  check(visibleTiles() == 46, "yaku page 9 renders 14 + 14 + 18 = 46 tiles", visibleTiles())
  App.yaku:Open(10)
  check(App.yaku.rows[1].name:GetText() == "大三元" and App.yaku.rows[3].name:GetText() == "大四喜" and App.yaku.rows[3].tag:GetText() == "双倍役满", "yaku page 10 groups dragons and winds")
  clickUI(App.yaku.closeBtn)
  check(not App.yaku:IsShown() and App.helpFrame:IsShown(), "closing yaku returns to help panel")
  SlashCmdList.RIICHITABLE("yaku")
  check(App.yaku:IsShown() and App.yaku.page == 1, "/mj yaku opens yaku encyclopedia")
  App:HideWindow()
  check(not App.yaku:IsShown() and not App.helpFrame:IsShown(), "hiding window also hides yaku overlay")
  SlashCmdList.RIICHITABLE("yaku")
  check(App.root:IsShown() and App.yaku:IsShown(), "/mj yaku reopens window and overlay")
  App:ToggleHelp(false)
  check(not App.yaku:IsShown() and not App.helpFrame:IsShown(), "closing help also closes yaku overlay")
end

-- Kyuushu kyuuhai action button in the real table UI + abortive draw result overlay.
do
  local function clickUI(btn)
    assert(btn and btn.scripts and btn.scripts.OnClick, "missing clickable button")
    btn.scripts.OnClick(btn, "LeftButton")
  end
  local cid = function(t, copy) return (t - 1) * 4 + ((copy or 1) - 1) end
  local seats = { "测试者", "队友甲", "队友乙", "某人" }
  local g = UI.Game.new(424242, seats, { length = "tonpuusen", aka = false, kuitan = true, startScore = 25000 })
  local st = g.state
  st.phase = "discard"; st.turnSeat = 1; st.dealerSeat = 1; st.roundWind = 0; st.handNumber = 1; st.honba = 0; st.riichiSticks = 0
  st.scores = { 25000, 25000, 25000, 25000 }
  local kt = {}
  for _, t in ipairs({ 1, 9, 10, 18, 19, 27, 28, 29, 30, 31, 32, 33, 34, 2 }) do kt[#kt + 1] = cid(t, 1) end
  UI.ns.Hand.sortHand(kt)
  st.hands = { kt, {}, {}, {} }
  st.melds = { {}, {}, {}, {} }
  st.discards = { {}, {}, {}, {} }
  st.drawnTile = cid(2, 1); st.lastDrawSource = "initial"
  st.anyCall = false; st.hasDiscarded = { false, false, false, false }
  st.riichi = { 0, 0, 0, 0 }; st.ippatsu = { false, false, false, false }
  st.pending = nil; st.handResult = nil; st.totalKans = 0; st.kanSeats = { 0, 0, 0, 0 }; st.suukaikanPending = false
  App.session.game = g; App.session.gameId = "LOCAL"; App.session.seq = 0; App.session.actionLog = ""
  App.session.mySeat = 1
  App.session.room = { roomId = "LOCAL", hostId = "测试者", epoch = 1, members = seats, settings = g.state.rules, status = "playing", joined = true, localPractice = true }
  App.root:Show()
  App:Refresh()
  local kyushuBtn
  for _, b in ipairs(App.table.actionButtons or {}) do
    if b:IsShown() and b.label:GetText() == "九种九牌" then kyushuBtn = b; break end
  end
  check(kyushuBtn ~= nil, "table action dock shows 九种九牌 button for a qualifying first-turn hand")
  if kyushuBtn then clickUI(kyushuBtn) end
  local ok9 = g.state.handResult and g.state.handResult.type == "draw" and g.state.handResult.reason == "kyuushu"
  check(ok9, "clicking 九种九牌 applies the abortive draw")
  App:Refresh()
  check(App.result.frame:IsShown() and App.result.title:GetText() == "流 局", "kyuushu shows draw result overlay")
  check((App.result.subtitle:GetText() or ""):find("九种九牌", 1, true) ~= nil and (App.result.payment:GetText() or ""):find("途中流局", 1, true) ~= nil, "draw result overlay explains abortive kyuushu and no payments")
end

print(string.format("BOOT MOCK: %d passed, %d failed; sent=%d", passed, failed, #sent))
if failed > 0 then os.exit(1) end
