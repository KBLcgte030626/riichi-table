-- Riichi Table - application shell: root frame, events, session wiring, minimap, slash commands
local addonName, NS = ...
local Theme, Widgets, Util, Hand, Comm, Session, Protocol, AI = NS.Theme, NS.Widgets, NS.Util, NS.Hand, NS.Comm, NS.Session, NS.Protocol, NS.AI
local Sound = NS.Sound
local TILES = NS.TILES
local App = {}
NS.App = App

local function normalizedRealm()
  if type(GetNormalizedRealmName) == "function" then
    local r = GetNormalizedRealmName()
    if r and r ~= "" then return r end
  end
  local r = type(GetRealmName) == "function" and GetRealmName() or ""
  return (r:gsub("%s+", ""))
end

local function canonicalUnitId(unit, myRealm)
  local name, realm
  if type(UnitFullName) == "function" then name, realm = UnitFullName(unit) end
  if not name and type(UnitName) == "function" then name, realm = UnitName(unit) end
  if not name then return nil end
  realm = realm and realm:gsub("%s+", "") or ""
  if realm == "" or realm == myRealm then return name end
  return name .. "-" .. realm
end

local function isSecretValue(v)
  if type(issecretvalue) == "function" then
    local ok, res = pcall(issecretvalue, v)
    return ok and res == true
  end
  return false
end

function App:Now()
  if type(GetTime) == "function" then return GetTime() end
  return os.clock()
end

function App:IsInGroup()
  if type(IsInRaid) == "function" and IsInRaid() then return true end
  if type(IsInGroup) == "function" then return IsInGroup() and true or false end
  return false
end

function App:IsInInstance()
  if type(IsInInstance) ~= "function" then return false end
  local inInstance, instanceType = IsInInstance()
  if not inInstance then return false end
  return instanceType ~= nil and instanceType ~= "none"
end

-- True on WoW Forever / 无限服 (engine 12.1.x reporting interface 16001 / 1.60.x).
function App:GetInterface()
  if type(GetBuildInfo) ~= "function" then return nil end
  local ok, version, build, date, iface = pcall(GetBuildInfo)
  if ok and type(iface) == "number" then return iface end
  return nil
end

function App:IsForever()
  local iface = self:GetInterface()
  return iface ~= nil and iface >= 16000 and iface < 20000
end

-- Contexts where the 12.x client (retail and WoW Forever) blocks / throttles addon
-- messages: active encounters, Mythic+ runs and PvP battlefields (plus instanced chat,
-- which the client also treats as restricted). Purely advisory for our UI hints.
function App:IsCommRestricted()
  if type(IsEncounterInProgress) == "function" then
    local ok, active = pcall(IsEncounterInProgress)
    if ok and active == true then return true end
  end
  if type(C_MythicPlus) == "table" and type(C_MythicPlus.IsRunActive) == "function" then
    local ok, active = pcall(C_MythicPlus.IsRunActive)
    if ok and active == true then return true end
  end
  if type(C_PvP) == "table" and type(C_PvP.IsActiveBattlefield) == "function" then
    local ok, active = pcall(C_PvP.IsActiveBattlefield)
    if ok and active == true then return true end
  end
  return false
end

function App:GetGroupIds()
  local ids, seen = {}, {}
  local function add(unit)
    if type(UnitExists) == "function" then
      local ok, exists = pcall(UnitExists, unit)
      if ok and exists == false then return end
    end
    if type(UnitIsConnected) == "function" then
      -- pcall + type guard: on the 12.1 engine some unit APIs can return secret values in
      -- restricted combat contexts; UnitIsConnected is normally a plain boolean.
      local ok, connected = pcall(UnitIsConnected, unit)
      if ok and type(connected) == "boolean" and connected == false then return end
    end
    local id = canonicalUnitId(unit, self.myRealm)
    if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
  end
  add("player")
  if type(IsInRaid) == "function" and IsInRaid() then
    local n = type(GetNumGroupMembers) == "function" and GetNumGroupMembers() or 0
    for i = 1, n do add("raid" .. i) end
  elseif type(IsInGroup) == "function" and IsInGroup() then
    local n = type(GetNumGroupMembers) == "function" and GetNumGroupMembers() or 0
    for i = 1, n - 1 do add("party" .. i) end
  end
  return ids
end

-- Same roster as GetGroupIds, but returns unit tokens in scan order. Used only
-- to read public UnitRace/UnitSex for automatic call-voice casting.
function App:GetGroupUnitTokens()
  local units = {}
  local function add(unit)
    if type(UnitExists) == "function" then
      local ok, exists = pcall(UnitExists, unit)
      if ok and exists == false then return end
    end
    units[#units + 1] = unit
  end
  add("player")
  if type(IsInRaid) == "function" and IsInRaid() then
    local n = type(GetNumGroupMembers) == "function" and GetNumGroupMembers() or 0
    for i = 1, n do add("raid" .. i) end
  elseif type(IsInGroup) == "function" and IsInGroup() then
    local n = type(GetNumGroupMembers) == "function" and GetNumGroupMembers() or 0
    for i = 1, n - 1 do add("party" .. i) end
  end
  return units
end

-- Public client-side race/sex for a game seat. Returns nil when the seat is a
-- bot/offline/spectator not in the group, or when the client hides the values
-- (12.x secret values in restricted contexts). Never compare a secret value.
function App:GetSeatProfile(seat)
  local ses = self.session
  if not ses or not self.myRealm then return nil end
  local id = (ses.game and ses.game.seats and ses.game.seats[seat])
    or (ses.room and ses.room.members and ses.room.members[seat])
  if type(id) ~= "string" or id == "" then return nil end
  local unit
  for _, u in ipairs(self:GetGroupUnitTokens()) do
    if canonicalUnitId(u, self.myRealm) == id then unit = u; break end
  end
  if not unit then return nil end
  local localized, english, raceID
  if type(UnitRace) == "function" then
    local ok, a, b, c = pcall(UnitRace, unit)
    if ok then localized, english, raceID = a, b, c end
  end
  if isSecretValue(localized) then localized = nil end
  if isSecretValue(english) then english = nil end
  if isSecretValue(raceID) then raceID = nil end
  local sex
  if type(UnitSex) == "function" then
    local ok, s = pcall(UnitSex, unit)
    if ok and not isSecretValue(s) then sex = s end
  end
  if type(localized) ~= "string" then localized = nil end
  if type(english) ~= "string" then english = nil end
  if type(raceID) ~= "number" then raceID = type(raceID) == "string" and tonumber(raceID) or nil end
  if type(sex) ~= "number" then sex = type(sex) == "string" and tonumber(sex) or nil end
  if not localized and not english and not raceID then return nil end
  return { localized = localized, english = english, id = raceID, sex = sex }
end

function App:AddChat(text)
  local msg = "|cffd9b56c【雀友日麻】|r " .. tostring(text)
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then DEFAULT_CHAT_FRAME:AddMessage(msg)
  else print(msg) end
end

-- =====================================================================
-- Notifications / comm errors
-- =====================================================================
function App:OnNotify(kind, text)
  local msg
  if kind == "invite" then msg = tostring(text) .. " 创建了日麻牌桌。输入 /mj 打开面板，可加入或观战。"
  elseif kind == "room_created" then msg = "已创建房间 " .. tostring(text) .. "，等待队友加入。"
  elseif kind == "joined" then msg = "已加入房间，房主：" .. tostring(text) .. "。"
  elseif kind == "player_joined" then msg = tostring(text) .. " 已入座。"
  elseif kind == "join_denied" then
    local reason = (text == "full" and "房间已满" or text == "playing" and "牌局已开始" or text == "not_in_group" and "你不在同一队伍 / 团队中" or tostring(text))
    msg = "入座申请被拒绝：" .. reason .. "。"
  elseif kind == "room_closed" then msg = "房主已解散房间。"
  elseif kind == "left_group" then msg = "你已离开队伍 / 团队，牌桌已关闭。"
  elseif kind == "host_takeover" then msg = "原房主 " .. tostring(text) .. " 已离线，已自动接管牌桌。"
  elseif kind == "host_lost" then msg = "房主已离线且本机没有牌局数据，牌桌已关闭。"
  elseif kind == "player_auto" then msg = "玩家 " .. tostring(text) .. " 已离开或掉线，后续由电脑托管。"
  elseif kind == "player_back" then msg = "玩家 " .. tostring(text) .. " 已重新连接，取消托管。"
  elseif kind == "player_left" then msg = "玩家 " .. tostring(text) .. " 已离开房间。"
  elseif kind == "invite_sent" then msg = "已再次向队伍 / 团队成员广播房间邀请。"
  elseif kind == "game_started" then msg = "牌局开始，祝大家好运。"
  elseif kind == "need_group" then msg = "请先加入队伍或团队，再创建房间；也可以使用单机练习。"
  elseif kind == "need_four" then msg = "至少需要 4 名玩家入座才能开始游戏；人少时房主可在大厅开启「机器人补位」。"
  elseif kind == "room_full" then msg = "房间已满 4 人。"
  elseif kind == "game_paused" then msg = "对局已暂停，等待房主恢复。"
  elseif kind == "game_resumed" then msg = "对局已恢复，继续出牌。"
  end
  if msg then self:AddChat(msg) end
end

function App:OnCommError(kind, payload)
  local now = self:Now()
  if self.lastCommErrorAt and now - self.lastCommErrorAt < 15 then return end
  self.lastCommErrorAt = now
  if kind == "not_in_group" then self:AddChat("插件消息发送失败：当前不在队伍 / 团队中。")
  elseif kind == "lockdown" or kind == "error" then self:AddChat("插件消息发送失败：当前可能处于副本、战斗、大秘境或 PvP 等受限场景（无限服 / 正式服 12.x 会屏蔽插件消息）。请回到安全的非战斗区域再联机；单机练习不受影响。")
  end
end

function App:OnPacket(text, channel, sender)
  if not self.session then return end
  local ok, err = pcall(self.session.OnPacket, self.session, text, channel, sender)
  if not ok and not self.packetErrorShown then
    self.packetErrorShown = true
    if type(err) == "string" then self:AddChat("收到无法解析的插件消息：已忽略（" .. err:sub(1, 80) .. "）。") end
  end
end

-- =====================================================================
-- DB and positioning
-- =====================================================================
function App:InitDB()
  if type(RiichiTableDB) ~= "table" then RiichiTableDB = {} end
  self.db = RiichiTableDB
  if type(self.db.pos) ~= "table" then self.db.pos = nil end
  self.db.version = NS.VERSION
  if self.db.sound == nil then self.db.sound = true end
  if type(self.db.uiScale) ~= "number" then self.db.uiScale = nil end
  if Sound then
    self.sound = Sound.new({
      enabled = self.db.sound ~= false, db = self.db,
      profile = function(seat) return self:GetSeatProfile(seat) end,
    })
  end
end

function App:SavePosition()
  if not self.root or not self.db then return end
  local left, top = self.root:GetLeft(), self.root:GetTop()
  if left and top then self.db.pos = { x = left, y = top } end
end

function App:ApplyPosition(center)
  local root = self.root
  local uiW, uiH = UIParent:GetWidth(), UIParent:GetHeight()
  local fitW, fitH = (uiW - 36) / Theme.WIDTH, (uiH - 36) / Theme.HEIGHT
  local baseFit = Util.clamp(math.min(1.0, fitW, fitH), 0.55, 1.0)
  local maxFit = math.max(0.4, math.min(fitW, fitH))
  self.uiMaxPercent = math.max(60, math.min(150, math.floor(maxFit / baseFit * 100 + 1e-6)))
  local pct = Util.clamp(math.floor(tonumber(self.db and self.db.uiScale) or 100), 60, self.uiMaxPercent)
  local scale = baseFit * pct / 100
  self.scale = scale
  self.activeUIScale = pct
  root:SetScale(scale)
  local w, h = Theme.WIDTH * scale, Theme.HEIGHT * scale
  root:ClearAllPoints()
  if not center and self.db and self.db.pos then
    local x = Util.clamp(tonumber(self.db.pos.x) or 0, 0, math.max(0, uiW - w))
    local top = Util.clamp(tonumber(self.db.pos.y) or uiH, h, uiH)
    root:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, top)
  else
    root:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
  self:RefreshScaleButtons()
end

function App:GetUIScale()
  return self.activeUIScale or Util.clamp(math.floor(tonumber(self.db and self.db.uiScale) or 100), 60, 150)
end

function App:RefreshScaleButtons()
  if self.scaleLabel then
    Widgets.SetButton(self.scaleLabel, "UI " .. tostring(self:GetUIScale()) .. "%", true, "dark")
  end
end

function App:SetUIScale(value, silent)
  local n = tonumber(value)
  if not n or n ~= n then return nil end
  n = math.floor(n + 0.5)
  if self.root then self:ApplyPosition(false) end
  local maxPct = self.uiMaxPercent or 150
  n = Util.clamp(n, 60, maxPct)
  if self.db then self.db.uiScale = n end
  self.activeUIScale = n
  if self.root then self:ApplyPosition(false) end
  self:RefreshScaleButtons()
  if not silent then
    local note = (n == maxPct and maxPct < 150) and ("（当前分辨率最高 UI " .. tostring(maxPct) .. "%）") or ""
    self:AddChat("界面缩放已设为 UI " .. tostring(n) .. "%" .. note .. "。可用右上角 − / UI% / + 调整。")
  end
  return n
end

function App:AdjustUIScale(delta, silent)
  local cur = self:GetUIScale()
  local maxPct = self.uiMaxPercent or 150
  local target = Util.clamp(cur + (tonumber(delta) or 0), 60, maxPct)
  if target == cur then
    if not silent then
      local msg = (cur == maxPct and maxPct < 150) and ("当前分辨率下界面最大为 UI " .. tostring(maxPct) .. "%。") or (cur == 60 and "界面已是最小 UI 60%。" or "界面缩放已是 UI 100%。")
      self:AddChat(msg)
    end
    self:RefreshScaleButtons()
    return cur
  end
  return self:SetUIScale(target, silent)
end

-- =====================================================================
-- UI construction
-- =====================================================================
function App:BuildHeader()
  local root = self.root
  Theme.Tex(root, "ARTWORK", "table_bg.tga", 0, 0, Theme.WIDTH, Theme.HEIGHT)
  -- Header lives on its own higher frame level so it stays crisp and usable above the result modal.
  local header = CreateFrame("Frame", nil, root)
  header:SetAllPoints(root)
  header:SetFrameLevel(60)
  header:EnableMouse(false)
  self.header = header
  Theme.Tex(header, "ARTWORK", "logo.tga", 18, 3, 240, 60)
  self.headerTitle = Theme.Label(header, "好友日麻桌", "BOLD", 17, Theme.C.gold, 272, 12, 398, 36, "CENTER", "MIDDLE")
  local drag = CreateFrame("Frame", nil, header)
  drag:SetPoint("TOPLEFT", header, "TOPLEFT", 270, -10)
  drag:SetSize(392, 42)
  drag:SetFrameLevel(61)
  drag:EnableMouse(true)
  drag:RegisterForDrag("LeftButton")
  drag:SetScript("OnDragStart", function()
    if App.root then App.root:StartMoving() end
  end)
  drag:SetScript("OnDragStop", function()
    if App.root then App.root:StopMovingOrSizing(); App:SavePosition() end
  end)
  self.drag = drag
  self.scaleDownBtn = Widgets.Button({ parent = header, x = 670, y = 17, w = 28, h = 28, text = "−", style = "dark", size = 15,
    tip = "界面缩放", tipLines = { "点击缩小 10%（最低 60%）", "也可以拖动窗口或输入 /mj scale 80" },
    onClick = function() App:AdjustUIScale(-10) end })
  self.scaleLabel = Widgets.Button({ parent = header, x = 700, y = 17, w = 66, h = 28, text = "UI 100%", style = "dark", size = 12,
    tip = "界面缩放比例", tipLines = { "点击恢复 UI 100%", "用两侧 − / + 每次调整 10%", "/mj scale 60～150 任意百分比" },
    onClick = function() App:SetUIScale(100) end })
  self.scaleUpBtn = Widgets.Button({ parent = header, x = 768, y = 17, w = 28, h = 28, text = "+", style = "dark", size = 15,
    tip = "界面缩放", tipLines = { "点击放大 10%（受分辨率限制）", "也可以输入 /mj scale 120" },
    onClick = function() App:AdjustUIScale(10) end })
  self.helpBtn = Widgets.Button({ parent = header, x = 890, y = 17, w = 60, h = 28, text = "玩法", style = "dark", size = 12,
    onClick = function() App:ToggleHelp() end })
  self.minBtn = Widgets.Button({ parent = header, x = 956, y = 17, w = 42, h = 28, text = "—", style = "dark", size = 15,
    onClick = function() App:HideWindow() end })
  self.exitBtn = Widgets.Button({ parent = header, x = 802, y = 17, w = 82, h = 28, text = "离开牌桌", style = "red", size = 12,
    onClick = function() App:ShowExitConfirm() end })
  self.scaleDownBtn:SetFrameLevel(62)
  self.scaleLabel:SetFrameLevel(62)
  self.scaleUpBtn:SetFrameLevel(62)
  self.helpBtn:SetFrameLevel(62)
  self.minBtn:SetFrameLevel(62)
  self.exitBtn:SetFrameLevel(62)
  self.exitBtn:Hide()
end

local HELP_LEFT = {
  { heading = "操作" },
  { text = "• 点击手牌打出；立直先点「立直」再点发光牌，右键取消。" },
  { text = "• 思考钟：短考 5 秒；长考 20 秒本局共享，用尽只剩短考，下局恢复；超时自动摸切。立直无暗杠/自摸立即摸切；仅自己回合显示倒计时，最后 3 秒每秒提示音，共 3 声。" },
  { text = "• 自摸 / 立直 / 杠 / 鸣牌 / 跳过都在上方大操作台，点整张组合卡；1～2 项停右下。" },
  { text = "• 暗杠 / 加杠在出牌前点击；加杠可被抢杠。首巡 9 种以上幺九时，操作台出现「九种九牌」按钮。" },
  { text = "• 退出：右上红钮或结算「离开牌桌」；房主离开解散。人少可在房主大厅「机器人补位」。" },
  { heading = "流程与鸣牌" },
  { text = "• 吃只能吃上家；碰 / 明杠任意家；荣和优先。立直需门清、≥1000 点、牌山至少 4 张。" },
  { text = "• 杠后翻新宝牌并摸岭上牌；一人四杠可继续至四杠子，多人合计四杠即四杠散了。" },
  { text = "• 途中流局：九种九牌 / 四风连打 / 四家立直 / 四杠散了。不付听牌料、点数不变；庄家连庄且本场 +1，供托保留。" },
  { text = "• 荒牌：听牌者共收 3000 点（均分均摊）；流满按满贯清偿替代听牌料。庄家听牌连庄，本场 +1。" },
  { text = "• 双倍役满：大四喜 / 四暗刻单骑 / 纯正九莲宝灯 / 国士十三面，可叠加；累计 13 番以上为单倍累计役满。" },
}
local HELP_RIGHT = {
  { heading = "计分与牌型" },
  { text = "• 宝牌 / 赤宝牌 / 里宝牌（立直和牌时翻开）每张 +1 番，不能作为唯一役；左上角金色「宝」角标提示。" },
  { text = "• 闲家荣和：满贯 8000 / 跳满 12000 / 倍满 16000 / 三倍满 24000 / 役满 32000；庄家 1.5 倍；每本场 +300（自摸每家 +100）；立直供托归和牌者。" },
  { text = "• 规则：头跳；开放食断；赤宝牌 3 张；不设切上满贯；流局满贯按天凤式满贯清偿（不计本场棒/供托）。" },
  { heading = "界面与帮助" },
  { text = "• 界面缩放：右上 − / UI% / + 调 60～150%（受分辨率限制），点 UI% 恢复 100%；也可 /mj scale 80。" },
  { text = "• 役种一览：点底部「役种一览」或 /mj yaku，分 11 页查看各役文字说明与完整牌型示例。" },
  { heading = "联机与房主" },
  { text = "• 同队 / 团自动发现房间；入座者都需启用插件；房主主持，每步同步。" },
  { text = "• 房主掉线约 12 秒后由首位仍在队 / 团的入座者接管；掉线座位由电脑托管。" },
  { text = "• 12.x 在副本、战斗、大秘境、PvP 等受限场景可能屏蔽插件消息；请回安全区联机，单机练习不受影响。" },
  { text = "• 请与信任的队友玩，不要修改插件作弊。" },
}

function App:BuildHelp()
  local hf = CreateFrame("Frame", nil, self.root)
  hf:SetAllPoints(self.root)
  hf:SetFrameLevel(80)
  hf:EnableMouse(true)
  hf:Hide()
  Theme.Color(hf, "BACKGROUND", 0, 0, 0, 0.68, 0, 0, Theme.WIDTH, Theme.HEIGHT)
  local panel = CreateFrame("Frame", nil, hf)
  panel:SetPoint("TOPLEFT", hf, "TOPLEFT", 132, -72)
  panel:SetSize(760, 560)
  panel:SetFrameLevel(81)
  Theme.Tex(panel, "BACKGROUND", "result_bg.tga", 0, 0, 760, 560)
  Theme.Label(panel, "玩法与规则", "BOLD", 25, Theme.C.gold, 32, 20, 696, 38, "CENTER", "MIDDLE")
  Theme.Label(panel, "日麻（立直麻将）· 四人一桌 · 队伍 / 团队联机", "REGULAR", 12, Theme.C.muted, 32, 58, 696, 22, "CENTER", "MIDDLE")
  Theme.Divider(panel, 48, 86, 664, 0.28)
  local close = Widgets.Button({ parent = panel, x = 554, y = 496, w = 150, h = 42, text = "知道了", style = "gold", size = 15,
    onClick = function() self.helpShown = false; self.helpFrame:Hide(); if self.yaku then self.yaku:Hide() end end })
  close:SetFrameLevel(84)
  self.helpSoundBtn = Widgets.Button({ parent = panel, x = 56, y = 496, w = 150, h = 42, text = "音效：开", style = "dark", size = 14,
    onClick = function() self:SetSoundEnabled(not (self.sound and self.sound:IsEnabled())) end })
  self.helpSoundBtn:SetFrameLevel(84)
  self.helpYakuBtn = Widgets.Button({ parent = panel, x = 222, y = 496, w = 150, h = 42, text = "役种一览", style = "green", size = 14,
    onClick = function() if self.yaku then self.yaku:Open(1) end end })
  self.helpYakuBtn:SetFrameLevel(84)
  self.helpVoiceBtn = Widgets.Button({ parent = panel, x = 388, y = 496, w = 150, h = 42, text = "语音：轮换", style = "dark", size = 14,
    onClick = function() self:CycleVoiceSetting() end })
  self.helpVoiceBtn:SetFrameLevel(84)
  self:RefreshSoundButton()
  local function addColumn(x, w, items)
    local y = 98
    for _, it in ipairs(items) do
      if it.heading then
        y = y + 2
        Theme.Label(panel, it.heading, "BOLD", 13, Theme.C.gold, x, y, w, 19, "LEFT", "TOP")
        y = y + 21
      else
        local per = math.max(8, math.floor(w / 11.2))
        local chars = Widgets.CharCount(it.text)
        local lines = math.max(1, math.ceil(chars / per))
        local h = lines * 15 + 3
        local fs = Theme.Label(panel, it.text, "REGULAR", 11, Theme.C.cream, x, y, w, h, "LEFT", "TOP", true)
        y = y + h
      end
    end
    return y
  end
  local yl = addColumn(48, 328, HELP_LEFT)
  local yr = addColumn(396, 328, HELP_RIGHT)
  self.helpFrame = hf
  self.helpShown = false
  self.helpY = { yl, yr }
end


function App:BuildExitConfirm()
  local f = CreateFrame("Frame", nil, self.root)
  f:SetAllPoints(self.root)
  f:SetFrameLevel(95)
  f:EnableMouse(true)
  f:Hide()
  Theme.Color(f, "BACKGROUND", 0, 0, 0, 0.68, 0, 0, Theme.WIDTH, Theme.HEIGHT)
  local panel = CreateFrame("Frame", nil, f)
  panel:SetPoint("TOPLEFT", f, "TOPLEFT", 252, -212)
  panel:SetSize(520, 280)
  panel:SetFrameLevel(96)
  panel:EnableMouse(true)
  Theme.Color(panel, "BACKGROUND", 0.025, 0.095, 0.085, 0.985, 0, 0, 520, 280)
  Theme.Color(panel, "BORDER", 0.84, 0.70, 0.44, 0.65, 0, 0, 520, 2)
  Theme.Color(panel, "BORDER", 0.84, 0.70, 0.44, 0.35, 0, 278, 520, 2)
  Theme.Color(panel, "BORDER", 0.84, 0.70, 0.44, 0.35, 0, 0, 2, 280)
  Theme.Color(panel, "BORDER", 0.84, 0.70, 0.44, 0.35, 518, 0, 2, 280)
  Theme.Color(panel, "ARTWORK", 0.84, 0.70, 0.44, 0.16, 16, 16, 488, 1)
  Theme.Color(panel, "ARTWORK", 0.84, 0.70, 0.44, 0.16, 16, 263, 488, 1)
  self.exitTitle = Theme.Label(panel, "", "BOLD", 22, Theme.C.gold, 32, 30, 456, 34, "CENTER", "MIDDLE")
  self.exitDesc = Theme.Label(panel, "", "REGULAR", 13, Theme.C.cream, 46, 82, 428, 96, "CENTER", "MIDDLE", true)
  self.exitCancel = Widgets.Button({ parent = panel, x = 74, y = 208, w = 170, h = 42, text = "继续游戏", style = "green", size = 15,
    onClick = function() App:HideExitConfirm() end })
  self.exitConfirm = Widgets.Button({ parent = panel, x = 276, y = 208, w = 170, h = 42, text = "离开牌桌", style = "red", size = 15,
    onClick = function() App:ConfirmExit() end })
  self.exitFrame = f
  self.exitShown = false
end

function App:GetExitConfirmTexts()
  local ses = self.session
  local room = ses and ses.room
  if not room then return nil end
  if room.localPractice then
    return "退出练习？", "退出后，当前单机练习的牌局进度将丢失，并返回欢迎页。", "退出练习"
  elseif room.hostId == ses.myId then
    return "离开牌桌？", "你是房主。现在离开会让房间解散，其他玩家也会退出当前牌局并返回欢迎页。", "离开并解散"
  elseif ses.mySeat == nil then
    return "离开牌桌？", "你正在观战。离开后会返回欢迎页，牌局仍由房主和其他玩家继续。", "离开牌桌"
  else
    return "离开牌桌？", "离开后，你在本局的座位会由房主交给电脑托管；当前界面将返回欢迎页。", "离开牌桌"
  end
end

function App:UpdateExitButton(showIt)
  if not self.exitBtn then return end
  if not showIt or not self.session or not self.session.room then self.exitBtn:Hide(); return end
  local localPractice = self.session:IsLocalPractice()
  Widgets.SetButton(self.exitBtn, localPractice and "退出练习" or "离开牌桌", true, "red")
  self.exitBtn.label:SetFont(Theme.FONTS.BOLD, 12, "")
  self.exitBtn:Show()
end

function App:ShowExitConfirm()
  if not self.exitFrame then return end
  local title, desc, label = self:GetExitConfirmTexts()
  if not title then return end
  if self.helpShown then
    self.helpShown = false
    if self.helpFrame then self.helpFrame:Hide() end
  end
  if self.yaku then self.yaku:Hide() end
  self.exitTitle:SetText(title)
  self.exitDesc:SetText(desc)
  Widgets.SetButton(self.exitConfirm, label, true, "red")
  self.exitShown = true
  self.exitFrame:Show()
end

function App:HideExitConfirm()
  self.exitShown = false
  if self.exitFrame then self.exitFrame:Hide() end
  if self.root and self.root:IsShown() and self.session then self:Refresh() end
end

function App:ConfirmExit()
  self.exitShown = false
  if self.exitFrame then self.exitFrame:Hide() end
  if not self.session or not self.session.room then return end
  self.session:LeaveRoom()
  if self.root and self.root:IsShown() then self:Refresh() end
end

function App:BuildUI()
  if self.root then return end
  local root = CreateFrame("Frame", "RiichiTableMainFrame", UIParent)
  root:SetSize(Theme.WIDTH, Theme.HEIGHT)
  root:SetFrameStrata("HIGH")
  root:SetFrameLevel(0)
  root:SetMovable(true)
  root:SetClampedToScreen(true)
  root:EnableMouse(true)
  root:Hide()
  self.root = root
  self:BuildHeader()
  -- Subviews. Header buttons stay above lobby/table (levels 60+), while result/help are modal overlays.
  self.lobby = NS.UI.Lobby:Build(self)
  self.table = NS.UI.Table:Build(self)
  self.result = NS.UI.Result:Build(self)
  if NS.UI.Yaku then self.yaku = NS.UI.Yaku.Build(self) end
  self:BuildHelp()
  self:BuildExitConfirm()
  self.lobby.session = self.session
  self.table.session = self.session
  self.result.session = self.session
  self:ApplyPosition(false)
end

function App:CreateMinimapButton()
  if self.minimapButton or type(CreateFrame) ~= "function" or not Minimap then return end
  local b = CreateFrame("Button", "RiichiTableMinimapButton", Minimap)
  b:SetSize(32, 32)
  b:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 52, -22)
  b:SetFrameStrata("MEDIUM")
  local icon = b:CreateTexture(nil, "BACKGROUND")
  icon:SetAllPoints(b)
  icon:SetTexture(Theme.MEDIA .. "icon.tga")
  b:RegisterForClicks("LeftButtonUp")
  b:SetScript("OnClick", function() App:Toggle() end)
  b:SetScript("OnEnter", function(self)
    Widgets.ShowTip(self, "雀友日麻", { "左键：打开 / 收起牌桌", "聊天框输入 /mj 也可以打开" })
  end)
  b:SetScript("OnLeave", function(self)
    if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
  end)
  self.minimapButton = b
end

-- =====================================================================
-- Help overlay
-- =====================================================================
function App:ToggleHelp(force)
  if not self.helpFrame then return end
  local show
  if force ~= nil then show = force else show = not self.helpShown end
  self.helpShown = show
  if show then
    if self.root and not self.root:IsShown() then self:ShowWindow() end
    if self.root then self.root:Show() end
    if self.yaku then self.yaku:Hide() end
    self.helpFrame:Show()
  else
    self.helpFrame:Hide()
    if self.yaku then self.yaku:Hide() end
    if self.root and self.root:IsShown() then self:Refresh() end
  end
end

-- =====================================================================
-- Refresh / view switching
-- =====================================================================
function App:RoundTitle(st)
  local names = { [0] = "东", [1] = "南", [2] = "西", [3] = "北" }
  return (names[st.roundWind] or "东") .. tostring(st.handNumber) .. "局 · " .. tostring(st.honba) .. "本场"
end

function App:UpdateHeaderTitle()
  local ses, root = self.session, self.root
  if not ses or not ses.room or not root then return end
  local room = ses.room
  if ses.game and room.status ~= "lobby" then
    local st = ses.game.state
    if st.phase == "gameEnd" then root.title = "终局 · 最终顺位"
    elseif st.phase == "handEnd" then root.title = (room.localPractice and "练习 · " or "") .. self:RoundTitle(st) .. " · 结算"
    else root.title = (room.localPractice and "练习 · " or "") .. self:RoundTitle(st) end
    self.headerTitle:SetText(root.title or "")
  elseif room.status == "lobby" then
    self.headerTitle:SetText("牌桌大厅 · 房间 " .. room.roomId)
  else
    self.headerTitle:SetText("同步牌局…")
  end
end

function App:Refresh()
  if not self.root then return end
  self.dirty = false
  if not self.root:IsShown() then return end
  local ses = self.session
  if not ses then return end
  self:ConsumeGameResumeDelta()
  if not self.lobby then return end
  local room = ses.room
  if self.exitShown and not room then
    self.exitShown = false
    if self.exitFrame then self.exitFrame:Hide() end
  end
  if not room then
    self.table:Hide(); self.result:Hide(); self.lobby:Show(); self.lobby:Refresh()
    self.headerTitle:SetText("好友日麻桌")
    self:UpdateExitButton(false)
    if self.helpFrame then self.helpFrame:SetShown(self.helpShown and true or false) end
    return
  end
  local showTable = false
  if room.localPractice then
    showTable = ses.game ~= nil
  elseif room.status == "lobby" and room.joined and not ses.pendingJoin then
    showTable = false
  else
    showTable = ses.game ~= nil
  end
  if showTable then
    self.lobby:Hide()
    self.table:Show()
    self.table:Refresh()
    local phase = ses.game.state.phase
    if phase == "handEnd" or phase == "gameEnd" then
      self.result.frame:Show()
      self.result:Refresh()
    else
      self.result:Hide()
    end
    self:UpdateHeaderTitle()
    self:UpdateExitButton(true)
  else
    self.table:Hide(); self.result:Hide(); self.lobby:Show(); self.lobby:Refresh()
    if room.status == "lobby" and room.joined then self.headerTitle:SetText("牌桌大厅 · 房间 " .. room.roomId)
    else self.headerTitle:SetText("同步牌局…") end
    self:UpdateExitButton(false)
  end
  if self.helpFrame then self.helpFrame:SetShown(self.helpShown and true or false) end
end

function App:OnSessionChanged(ses)
  self.dirty = true
  if self.root and self.root:IsShown() then
    self:Refresh()
  end
end

-- =====================================================================
-- Window control
-- =====================================================================
function App:ShowWindow()
  if not self.root then return end
  if self.session and self.session.ResumePractice then
    local resumed, delta = self.session:ResumePractice(self:Now())
    if resumed and delta and delta > 0 and self.table and self.table.ShiftThinkClock then
      self.table:ShiftThinkClock(delta)
    end
  end
  self:ApplyPosition(false)
  self.root:Show()
  if self.session then
    self:Refresh()
  end
end

function App:HideWindow()
  if not self.root then return end
  -- Local practice auto-pauses whenever the addon window is minimized/hidden;
  -- reopening it resumes with all clocks and bot timers shifted forward.
  if self.session and self.session.PausePractice then self.session:PausePractice(self:Now()) end
  self:SavePosition()
  self.helpShown = false
  if self.helpFrame then self.helpFrame:Hide() end
  if self.yaku then self.yaku:Hide() end
  self.exitShown = false
  if self.exitFrame then self.exitFrame:Hide() end
  if self.table then self.table.hoverType = nil end
  self.root:StopMovingOrSizing()
  self.root:Hide()
end

function App:Toggle()
  if not self.root then
    self:AddChat("界面尚未初始化，请稍候再试。")
    return
  end
  if self.root:IsShown() then self:HideWindow() else self:ShowWindow() end
end

function App:ResetPosition()
  if self.db then self.db.pos = nil end
  if self.root then
    self:ApplyPosition(true)
    if self.root:IsShown() then self:Refresh() end
  end
  self:AddChat("窗口位置已重置。拖动标题区域可移动窗口。")
end

function App:RefreshSoundButton()
  if self.helpSoundBtn and self.sound then
    Widgets.SetButton(self.helpSoundBtn, self.sound:IsEnabled() and "音效：开" or "音效：关", true, "dark")
  end
  if self.helpVoiceBtn and self.sound and Sound then
    Widgets.SetButton(self.helpVoiceBtn, "语音：" .. Sound.VoiceLabel(self.sound:GetVoiceSetting()), true, "dark")
  end
end

function App:SetSoundEnabled(on, silent)
  if not self.sound then return end
  self.sound:SetEnabled(on and true or false)
  self:RefreshSoundButton()
  if not silent then
    if self.sound:IsEnabled() then
      self:AddChat("打牌音效已开启：每次打出牌会播放轻木点击声。")
    else
      self:AddChat("打牌音效已关闭。再次输入 |cffffffcc/mj sound|r 或点「玩法」底部按钮可重新开启。")
    end
  end
end

-- Audible final-seconds countdown for the local player's own decision timer.
-- Respects the add-on's master sound toggle and the game's SFX channel.
function App:PlayCountdownTick()
  if not self.sound or not Sound then return false end
  return self.sound:PlayCountdownTick()
end

function App:VoiceListText()
  if not Sound then return "" end
  local parts = {}
  for i = 1, #Sound.VOICE_ORDER do
    local v = Sound.VOICES[Sound.VOICE_ORDER[i]]
    if v then parts[#parts + 1] = tostring(i) .. "." .. v.name end
  end
  return table.concat(parts, "、")
end

function App:SetVoiceSetting(value, silent)
  if not self.sound or not Sound then return false end
  local normalized = self.sound:SetVoiceSetting(value)
  if not normalized then return false end
  self:RefreshSoundButton()
  if not silent then
    self:AddChat("鸣牌语音已设为：" .. Sound.VoiceDisplay(normalized) .. "。")
  end
  return true
end

function App:CycleVoiceSetting()
  if not self.sound or not Sound then return end
  self.sound:CycleVoiceSetting()
  self:RefreshSoundButton()
  self:AddChat("鸣牌语音：" .. Sound.VoiceDisplay(self.sound:GetVoiceSetting()) .. "（|cffffffcc/mj voice test|r 试听）。")
end

function App:OnSlash(msg)
  local m = string.lower(Util.trim(msg or ""))
  if m == "reset" then
    self:ResetPosition()
  elseif m == "leave" then
    if self.session then self.session:LeaveRoom() end
  elseif m == "sound" then
    if self.sound then self:SetSoundEnabled(not self.sound:IsEnabled()) else self:AddChat("音效模块尚未初始化。") end
  elseif m == "sound on" then
    self:SetSoundEnabled(true, true)
    self:AddChat("打牌音效已开启。")
  elseif m == "sound off" then
    self:SetSoundEnabled(false, true)
    self:AddChat("打牌音效已关闭。")
  elseif m == "sound test" then
    if self.sound and Sound and self.sound:PlayFile(Sound.ASSETS.discard, true) then
      self:AddChat("正在播放打牌音效试听。")
    else
      self:AddChat("试听播放失败：请确认客户端已开启音效，或在游戏内重试。")
    end
  elseif m == "voice" or m == "voices" or m == "voice list" then
    if self.sound and Sound then
      self:AddChat("当前鸣牌语音：" .. Sound.VoiceDisplay(self.sound:GetVoiceSetting()) .. "。可选编号：" .. self:VoiceListText() .. "。")
      self:AddChat("切换：|cffffffcc/mj voice auto|r 按角色种族与性别自动；|cffffffcc/mj voice ensemble|r 按座位轮换；|cffffffcc/mj voice 1～8|r 固定声线；|cffffffcc/mj voice off|r 关闭；|cffffffcc/mj voice test|r 试听。")
    else
      self:AddChat("语音模块尚未初始化。")
    end
  elseif m == "voice test" then
    if not self.sound or not Sound then
      self:AddChat("语音模块尚未初始化。")
    elseif self.sound:GetVoiceSetting() == "off" then
      self:AddChat("当前鸣牌语音已关闭；输入 |cffffffcc/mj voice auto|r、|cffffffcc/mj voice 1～8|r 或 |cffffffcc/mj voice ensemble|r 开启后再试听。")
    else
      local seat = (self.session and self.session.mySeat) or 1
      if self.sound:PlayVoice("ron", seat, true) then
        self:AddChat("正在试听当前语音（ロン）：" .. Sound.VoiceDisplay(self.sound:GetVoiceSetting()) .. "。")
      else
        self:AddChat("语音试听播放失败：请确认客户端已开启音效，或在游戏内重试。")
      end
    end
  elseif m == "seed" or m == "rng" then
    local g = self.session and self.session.game
    if g and g.state then
      self:AddChat("当前牌谱种子：" .. tostring(g.state.seed) .. "（第 " .. tostring(g.state.handSerial or 1) .. " 手；同局客户端用同一种子复现，新开一局自动重新随机）。")
    else
      self:AddChat("当前没有进行中的牌局。")
    end
  elseif m == "yaku" or m == "yakus" or m == "役种" then
    if self.yaku then
      if self.root and not self.root:IsShown() then self:ShowWindow() end
      self.yaku:Open(1)
    else
      self:AddChat("役种一览尚未初始化。")
    end
  elseif m == "scale" or m == "ui" or m == "uiscale" then
    self:ApplyPosition(false)
    self:AddChat("当前界面缩放：UI " .. tostring(self:GetUIScale()) .. "%（本分辨率可用 60%～" .. tostring(self.uiMaxPercent or 150) .. "%）。用右上角 − / UI% / + 调整，或输入 |cffffffcc/mj scale 80|r ～ |cffffffcc/mj scale 150|r；|cffffffcc/mj scale 100|r 复位。")
  elseif m == "scale up" or m == "scale +" or m == "ui up" then
    self:AdjustUIScale(10)
  elseif m == "scale down" or m == "scale -" or m == "ui down" then
    self:AdjustUIScale(-10)
  elseif m == "scale reset" or m == "scale 100" or m == "ui reset" then
    self:SetUIScale(100)
  elseif m:match("^scale%s+") or m:match("^ui%s+") then
    local arg = m:match("^scale%s+(.+)$") or m:match("^ui%s+(.+)$")
    local n = tonumber(arg)
    if not n then
      self:AddChat("无效的界面缩放：「" .. tostring(arg) .. "」。输入 |cffffffcc/mj scale 80|r～|cffffffcc/mj scale 150|r 的整数百分比。")
    else
      self:SetUIScale(n)
    end
  elseif m:match("^voice%s+") then
    local arg = m:match("^voice%s+(.+)$")
    if not self:SetVoiceSetting(arg) then
      self:AddChat("无效的语音设置：「" .. tostring(arg) .. "」。输入 |cffffffcc/mj voice|r 查看编号。")
    end
  elseif m == "help" then
    if self.root then self:ToggleHelp(true) end
  else
    self:Toggle()
  end
end

-- =====================================================================
-- Runtime setup: comm + session
-- =====================================================================
function App:SetupRuntime()
  if self.session then return end
  self.myRealm = normalizedRealm()
  self.myName = (type(UnitName) == "function" and UnitName("player")) or self.myId or "Player"
  self.myId = canonicalUnitId("player", self.myRealm) or "Player"
  if type(C_ChatInfo) == "table" and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
    pcall(C_ChatInfo.RegisterAddonMessagePrefix, NS.PROTOCOL_PREFIX)
  elseif type(RegisterAddonMessagePrefix) == "function" then
    pcall(RegisterAddonMessagePrefix, NS.PROTOCOL_PREFIX)
  end
  self.comm = Comm.new({
    onPacket = function(text, channel, sender) self:OnPacket(text, channel, sender) end,
    onError = function(kind, payload) self:OnCommError(kind, payload) end,
  })
  local env = {
    myId = self.myId,
    discardPause = true,
    clock = function() return self:Now() end,
    getGroupIds = function() return self:GetGroupIds() end,
    inGroup = function() return self:IsInGroup() end,
    newSeed = function() return Util.newSeed() end,
    newRoomId = function() return "R" .. string.upper(Util.base36(math.random(0, 1679615))) end,
    notify = function(kind, text) self:OnNotify(kind, text) end,
    onChange = function(ses) self:OnSessionChanged(ses) end,
    onCue = function(cue, seat, action) if self.sound then self.sound:OnCue(cue, seat) end end,
    comm = self.comm,
  }
  self.session = Session.new(env)
  if self.lobby then self.lobby.session = self.session end
  if self.table then self.table.session = self.session end
  if self.result then self.result.session = self.session end
  self:CreateMinimapButton()
end

-- =====================================================================
-- Events / tick
-- =====================================================================
-- True when an addon-message sender is this client (WoW echoes own messages back).
function App:IsOwnSender(sender)
  if type(sender) ~= "string" then return false end
  if sender == self.myId or sender == self.myName then return true end
  local sname, srealm = sender:match("^([^%-]+)%-(.+)$")
  if sname and self.myRealm and srealm == self.myRealm and (sname == self.myName or sname == self.myId) then return true end
  return false
end

function App:OnEvent(event, ...)
  if event == "ADDON_LOADED" then
    local name = ...
    if name ~= NS.ADDON_NAME then return end
    self:InitDB()
    self:BuildUI()
  elseif event == "PLAYER_LOGIN" then
    if not self.root then self:InitDB(); self:BuildUI() end
    self:SetupRuntime()
    self:AddChat("输入 |cffffffcc/mj|r 打开好友日麻桌。组队或进团后与队友联机，也可单机练习。")
  elseif event == "CHAT_MSG_ADDON" then
    local prefix, text, channel, sender = ...
    if type(issecretvalue) == "function" and (issecretvalue(prefix) or issecretvalue(text) or issecretvalue(sender)) then return end
    if prefix ~= NS.PROTOCOL_PREFIX then return end
    -- WoW also delivers a copy of our own addon messages back to this client.
    -- Feeding that echo back into the session made the host process its own S
    -- start packet (resetting autoSeats, so online bots never discarded) and is
    -- never useful: every packet we receive from ourselves is one we just sent.
    if self:IsOwnSender(sender) then return end
    if self.comm and type(text) == "string" then self.comm:OnAddonMessage(text, channel, sender) end
  elseif event == "GROUP_ROSTER_UPDATE" or event == "RAID_ROSTER_UPDATE" then
    if self.session then
      pcall(self.session.OnGroupChanged, self.session)
      if self.root and self.root:IsShown() then self:Refresh() else self.dirty = true end
    end
  elseif event == "PLAYER_ENTERING_WORLD" then
    if self.session then
      pcall(self.session.OnGroupChanged, self.session)
      if self.root and self.root:IsShown() then self:Refresh() else self.dirty = true end
    end
  elseif event == "PLAYER_LOGOUT" then
    self:SavePosition()
  elseif event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
    if self.root then
      self:ApplyPosition(false)
      if self.root:IsShown() and self.Refresh then self:Refresh() end
    end
  end
end

-- Shift the table's own display ThinkClock once when an online global pause ends.
-- Session stores the host-supplied pause duration (or local elapsed for heartbeat).
function App:ConsumeGameResumeDelta()
  local ses = self.session
  if not ses then return end
  local delta = tonumber(ses.lastGameResumeDelta) or 0
  local resetClock = ses.lastGameClockReset == true
  if ses.lastGameResumeDelta == nil and not resetClock then return end
  ses.lastGameResumeDelta = nil
  ses.lastGameClockReset = nil
  if resetClock then
    if self.table and self.table.ResetThinkClock then self.table:ResetThinkClock() end
  elseif delta > 0 and self.table and self.table.ShiftThinkClock then
    self.table:ShiftThinkClock(delta)
  end
end

function App:OnTick()
  if not self.session then return end
  if self.session.IsPracticePaused and self.session:IsPracticePaused() then return end
  local now = self:Now()
  if self.comm then pcall(self.comm.OnUpdate, self.comm, now) end
  pcall(self.session.OnTick, self.session, now)
  self:ConsumeGameResumeDelta()
  if self.session.IsGamePaused and self.session:IsGamePaused() then
    -- Frozen globally: network/heartbeats/takeover continue above, but the local
    -- ThinkClock and countdown must not advance or consume long-consideration time.
    if self.root and self.root:IsShown() and self.table and self.table.view and self.table.view:IsShown() then
      self.table:UpdateClock(now)
    end
    return
  end
  if self.table and self.table.view then self.table:ObserveDecision(now) end
  if self.root and self.root:IsShown() and self.table and self.table.view and self.table.view:IsShown() then
    self.table:UpdateClock(now)
  end
end

function App:Bootstrap()
  if self.bootstrapped then return end
  self.bootstrapped = true
  local ef = CreateFrame("Frame")
  self.eventFrame = ef
  ef:RegisterEvent("ADDON_LOADED")
  ef:RegisterEvent("PLAYER_LOGIN")
  ef:RegisterEvent("PLAYER_ENTERING_WORLD")
  ef:RegisterEvent("GROUP_ROSTER_UPDATE")
  ef:RegisterEvent("RAID_ROSTER_UPDATE")
  ef:RegisterEvent("CHAT_MSG_ADDON")
  ef:RegisterEvent("PLAYER_LOGOUT")
  ef:SetScript("OnEvent", function(_, event, ...) App:OnEvent(event, ...) end)
  local elapsed = 0
  ef:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + (dt or 0)
    if elapsed < 0.1 then return end
    elapsed = 0
    App:OnTick()
  end)
  SLASH_RIICHITABLE1 = "/mj"
  SLASH_RIICHITABLE2 = "/riichi"
  SlashCmdList = SlashCmdList or {}
  SlashCmdList["RIICHITABLE"] = function(msg) App:OnSlash(msg) end
end

return App
