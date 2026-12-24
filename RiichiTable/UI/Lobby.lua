-- Riichi Table - welcome, invitation, lobby and sync screens
local addonName, NS = ...
local Theme, Widgets, Util, Protocol = NS.Theme, NS.Widgets, NS.Util, NS.Protocol
local Lobby = {}
NS.UI.Lobby = Lobby

local WINDS = NS.WINDS

function Lobby:Build(app)
  self.app = app
  self.session = app.session
  self.root = app.root
  local view = CreateFrame("Frame", nil, app.root)
  view:SetAllPoints(app.root)
  view:SetFrameLevel(4)
  view:EnableMouse(false)
  view:Hide()
  self.view = view
  self.panelBg = Theme.Tex(view, "BACKGROUND", "lobby_bg.tga", 92, 78, 840, 590)

  local function modeFrame(name)
    local f = CreateFrame("Frame", nil, view)
    f:SetAllPoints(view)
    f:EnableMouse(false)
    f:Hide()
    return f
  end

  -- ===================================================================
  -- Welcome
  -- ===================================================================
  local wf = modeFrame("welcome")
  self.welcome = wf
  Theme.Label(wf, "好友日麻桌", "BOLD", 28, Theme.C.gold, 132, 106, 390, 40, "LEFT", "MIDDLE")
  Theme.Label(wf, "和同一队伍 / 团队的伙伴，围一桌立直麻将", "REGULAR", 14, Theme.C.cream, 134, 148, 430, 24, "LEFT", "MIDDLE")
  local steps = {
    { "组队", "拉上 3 位伙伴，组成同一队伍或团队。团队里任意 4 人入座，其余成员可观战。" },
    { "入座", "任意一人点击「创建房间」，其余人输入 /mj 打开面板，再点击「加入牌桌」。" },
    { "开局", "房主选择东风战或半庄战；人少时可开启「机器人补位」，由电脑牌友补满空位后开始。" },
  }
  for i = 1, 3 do
    local y = 188 + (i - 1) * 58
    Theme.Color(wf, "BACKGROUND", 0.50, 0.38, 0.18, 0.55, 134, y, 24, 24)
    Theme.Label(wf, tostring(i), "BOLD", 13, Theme.C.goldBright, 134, y, 24, 24, "CENTER", "MIDDLE")
    Theme.Label(wf, steps[i][1], "BOLD", 15, Theme.C.gold, 168, y - 2, 340, 22, "LEFT", "MIDDLE")
    Theme.Label(wf, steps[i][2], "REGULAR", 12, Theme.C.cream, 168, y + 19, 354, 34, "LEFT", "TOP", true)
  end
  self.instanceWarn = Theme.Label(wf, "", "REGULAR", 11, Theme.C.orange, 134, 366, 384, 36, "LEFT", "TOP", true)
  self.createRoomBtn = Widgets.Button({ parent = wf, x = 134, y = 426, w = 176, h = 44, text = "创建房间", style = "gold", size = 16,
    onClick = function() self.session:CreateRoom() end })
  self.practiceBtn = Widgets.Button({ parent = wf, x = 322, y = 426, w = 176, h = 44, text = "单机练习", style = "green", size = 16,
    onClick = function() self.session:CreateLocalPractice() end })
  self.groupHint = Theme.Label(wf, "", "REGULAR", 12, Theme.C.muted, 134, 480, 390, 22, "LEFT", "MIDDLE")
  self.practiceHint = Theme.Label(wf, "单机练习：你 + 3 名电脑牌友，无需组队，适合熟悉规则与界面。", "REGULAR", 11, Theme.C.faint, 134, 502, 384, 34, "LEFT", "TOP", true)
  -- User-provided table preview on the right
  Theme.Tex(wf, "ARTWORK", "table_preview.tga", 570, 116, 310, 310)
  Theme.Color(wf, "ARTWORK", 0.84, 0.7, 0.44, 0.22, 570, 116, 310, 1)
  Theme.Color(wf, "ARTWORK", 0.84, 0.7, 0.44, 0.22, 570, 425, 310, 1)
  Theme.Label(wf, "牌桌预览", "REGULAR", 11, Theme.C.muted, 570, 434, 310, 18, "CENTER", "MIDDLE")
  Theme.Label(wf, "完整立直麻将规则 · 队伍 / 团队联机 · 无外部库依赖", "REGULAR", 12, Theme.C.cream, 566, 470, 318, 24, "CENTER", "MIDDLE")
  Theme.Label(wf, "支持立直、一发、里宝牌、鸣牌、杠、抢杠、流局听牌料与役满。", "REGULAR", 11, Theme.C.muted, 552, 496, 346, 34, "CENTER", "TOP", true)

  -- ===================================================================
  -- Invitation
  -- ===================================================================
  local inv = modeFrame("invite")
  self.inviteFrame = inv
  Theme.Label(inv, "收到牌桌邀请", "BOLD", 24, Theme.C.gold, 132, 106, 400, 36, "LEFT", "MIDDLE")
  self.invSub = Theme.Label(inv, "", "REGULAR", 13, Theme.C.cream, 134, 144, 460, 22, "LEFT", "MIDDLE")
  self.invSlots = {}
  for i = 1, 4 do
    local col = (i - 1) % 2
    local row = math.floor((i - 1) / 2)
    local x = 132 + col * 214
    local y = 186 + row * 58
    local bg = Theme.Color(inv, "BACKGROUND", 0.02, 0.09, 0.08, 0.45, x, y, 204, 48)
    local wbg = Theme.Color(inv, "BACKGROUND", 0.07, 0.29, 0.25, 0.92, x + 10, y + 10, 28, 28)
    local wind = Theme.Label(inv, WINDS[i], "BOLD", 15, Theme.C.cream, x + 10, y + 10, 28, 28, "CENTER", "MIDDLE")
    local name = Theme.Label(inv, "", "BOLD", 13, Theme.C.cream, x + 48, y + 4, 148, 20, "LEFT", "MIDDLE")
    local sub = Theme.Label(inv, "", "REGULAR", 10, Theme.C.muted, x + 48, y + 24, 148, 16, "LEFT", "MIDDLE")
    self.invSlots[i] = { bg = bg, wbg = wbg, wind = wind, name = name, sub = sub }
  end
  self.invStatus = Theme.Label(inv, "", "REGULAR", 13, Theme.C.cream, 134, 314, 430, 42, "LEFT", "TOP", true)
  self.invJoin = Widgets.Button({ parent = inv, x = 134, y = 446, w = 164, h = 42, text = "加入牌桌", style = "gold", size = 15,
    onClick = function() self.session:JoinInvite() end })
  self.invWatch = Widgets.Button({ parent = inv, x = 310, y = 446, w = 142, h = 42, text = "观战", style = "green", size = 15,
    onClick = function() self.session:WatchInvite() end })
  self.invIgnore = Widgets.Button({ parent = inv, x = 464, y = 446, w = 110, h = 42, text = "忽略", style = "dark", size = 14,
    onClick = function() self.session:IgnoreInvite() end })
  Theme.Label(inv, "入座要求：你仍在同一队伍 / 团队中，且房间未满、尚未开局。开局后非入座成员可点击「观战」。", "REGULAR", 11, Theme.C.muted, 134, 502, 440, 34, "LEFT", "TOP", true)
  Theme.Tex(inv, "ARTWORK", "table_preview.tga", 622, 122, 250, 250)
  Theme.Label(inv, "牌桌预览", "REGULAR", 11, Theme.C.muted, 622, 380, 250, 18, "CENTER", "MIDDLE")

  -- ===================================================================
  -- Active lobby
  -- ===================================================================
  local af = modeFrame("active")
  self.activeFrame = af
  self.activeTitle = Theme.Label(af, "牌桌大厅", "BOLD", 24, Theme.C.gold, 132, 104, 260, 36, "LEFT", "MIDDLE")
  self.roomCode = Theme.Label(af, "", "REGULAR", 13, Theme.C.cream, 420, 108, 480, 26, "RIGHT", "MIDDLE")
  self.seatRows = {}
  for i = 1, 4 do
    local y = 152 + (i - 1) * 56
    local bg = Theme.Color(af, "BACKGROUND", 0.02, 0.09, 0.08, 0.45, 124, y, 432, 48)
    local wbg = Theme.Color(af, "BACKGROUND", 0.07, 0.29, 0.25, 0.92, 134, y + 8, 32, 32)
    local wind = Theme.Label(af, WINDS[i], "BOLD", 17, Theme.C.cream, 134, y + 8, 32, 32, "CENTER", "MIDDLE")
    local name = Theme.Label(af, "", "BOLD", 14, Theme.C.cream, 178, y + 5, 360, 20, "LEFT", "MIDDLE")
    local sub = Theme.Label(af, "", "REGULAR", 10, Theme.C.muted, 178, y + 25, 360, 16, "LEFT", "MIDDLE")
    self.seatRows[i] = { bg = bg, wbg = wbg, wind = wind, name = name, sub = sub }
  end
  self.lobbyHint = Theme.Label(af, "", "REGULAR", 11, Theme.C.muted, 130, 388, 426, 36, "LEFT", "TOP", true)
  self.activeInstanceWarn = Theme.Label(af, "", "REGULAR", 11, Theme.C.orange, 130, 440, 426, 32, "LEFT", "TOP", true)
  Theme.Divider(af, 130, 456, 422, 0.16)
  Theme.Label(af, "• 4 人齐，或开启「机器人补位」后，房主即可点「开始游戏」。\n• 补位不占邀请名额：真人队友仍可入座；机器人只在开局时补足空位。\n• 未入座的队友开局后可「观战」；入座玩家都要启用本插件。", "REGULAR", 11, Theme.C.muted, 130, 470, 426, 66, "LEFT", "TOP", true)

  Theme.Color(af, "BACKGROUND", 0.015, 0.07, 0.06, 0.50, 578, 148, 320, 316)
  Theme.Color(af, "BACKGROUND", 0.84, 0.7, 0.44, 0.28, 590, 148, 296, 1)
  Theme.Label(af, "对局设置", "BOLD", 15, Theme.C.gold, 594, 160, 200, 24, "LEFT", "MIDDLE")
  local function settingRow(index, labelText, descText, leftText, rightText, key, leftValue, rightValue)
    local y = 192 + (index - 1) * 62
    Theme.Label(af, labelText, "BOLD", 13, Theme.C.cream, 594, y, 112, 30, "LEFT", "MIDDLE")
    local b1 = Widgets.Button({ parent = af, x = 714, y = y, w = 84, h = 30, text = leftText, style = "dark", size = 12,
      onClick = function() self:OnSetting(key, leftValue) end })
    local b2 = Widgets.Button({ parent = af, x = 804, y = y, w = 84, h = 30, text = rightText, style = "dark", size = 12,
      onClick = function() self:OnSetting(key, rightValue) end })
    Theme.Label(af, descText, "REGULAR", 10, Theme.C.muted, 594, y + 34, 292, 16, "LEFT", "MIDDLE")
    return { b1 = b1, b2 = b2 }
  end
  self.settingLength = settingRow(1, "对局长度", "东风战：东1～东4；半庄战：东+南共八局", "东风战", "半庄战", "length", "tonpuusen", "hanchan")
  self.settingAka = settingRow(2, "赤宝牌", "有赤：三张赤五，每张加 1 番", "有赤", "无赤", "aka", true, false)
  self.settingKuitan = settingRow(3, "食断", "食断开：允许副露断幺九和牌", "食断开", "食断关", "kuitan", true, false)
  self.settingBotFill = settingRow(4, "机器人补位", "补位：空位由电脑牌友补齐，1～3 人也能开始测试", "不补位", "补位", "botFill", false, true)
  self.settingNote = Theme.Label(af, "仅房主可修改设置", "REGULAR", 10, Theme.C.faint, 594, 440, 290, 16, "LEFT", "MIDDLE")
  Theme.Divider(af, 594, 472, 292, 0.16)
  Theme.Label(af, "本桌规则", "BOLD", 12, Theme.C.gold, 594, 482, 292, 18, "LEFT", "MIDDLE")
  Theme.Label(af, "• 头跳：多家荣和时，离放铳者最近者和牌\n• 赤宝牌 3 张 · 开放食断 · 无途中流局\n• 庄家和牌 / 听牌流局连庄，本场 +1\n• 剩余立直供托归最终首位", "REGULAR", 11, Theme.C.muted, 594, 506, 292, 76, "LEFT", "TOP", true)

  self.startBtn = Widgets.Button({ parent = af, x = 606, y = 596, w = 196, h = 44, text = "开始游戏", style = "gold", size = 16,
    onClick = function() self.session:StartGame() end })
  self.inviteAgainBtn = Widgets.Button({ parent = af, x = 462, y = 596, w = 132, h = 44, text = "再次邀请", style = "green", size = 14,
    onClick = function() self.session:InviteAgain() end })
  self.closeRoomBtn = Widgets.Button({ parent = af, x = 124, y = 596, w = 126, h = 44, text = "解散房间", style = "red", size = 14,
    onClick = function() self.session:LeaveRoom() end })
  self.leaveLobbyBtn = Widgets.Button({ parent = af, x = 124, y = 596, w = 126, h = 44, text = "离开房间", style = "red", size = 14,
    onClick = function() self.session:LeaveRoom() end })
  self.waitHost = Theme.Label(af, "", "REGULAR", 14, Theme.C.cream, 300, 600, 508, 34, "RIGHT", "MIDDLE")

  -- ===================================================================
  -- Pending join / watching sync
  -- ===================================================================
  local sf = modeFrame("sync")
  self.syncFrame = sf
  self.syncTitle = Theme.Label(sf, "正在同步牌局…", "BOLD", 24, Theme.C.gold, 132, 106, 500, 36, "LEFT", "MIDDLE")
  self.syncBody = Theme.Label(sf, "", "REGULAR", 14, Theme.C.cream, 134, 156, 460, 84, "LEFT", "TOP", true)
  self.syncBtn = Widgets.Button({ parent = sf, x = 134, y = 268, w = 164, h = 42, text = "取消", style = "red", size = 14,
    onClick = function() if self.session.pendingJoin then self.session:CancelJoin() else self.session:LeaveRoom() end end })
  self.syncHint = Theme.Label(sf, "观战只显示公开牌河、副露、宝牌与点数；不会看到其他玩家的暗牌。", "REGULAR", 11, Theme.C.muted, 134, 326, 460, 34, "LEFT", "TOP", true)
  Theme.Tex(sf, "ARTWORK", "table_preview.tga", 622, 140, 250, 250)

  self.mode = nil
  return self
end

function Lobby:OnSetting(key, value)
  local ses = self.session
  if not ses:IsHost() then return end
  ses:SetLobbySetting(key, value)
  self:Refresh()
end

function Lobby:Show()
  if self.view then self.view:Show() end
end

function Lobby:Hide()
  if self.view then self.view:Hide() end
end

function Lobby:SetMode(mode)
  self.welcome:SetShown(mode == "welcome")
  self.inviteFrame:SetShown(mode == "invite")
  self.activeFrame:SetShown(mode == "active")
  self.syncFrame:SetShown(mode == "sync")
  self.mode = mode
end

function Lobby:InstanceWarning()
  local app = self.app
  if app.IsCommRestricted and app:IsCommRestricted() then
    return "提示：当前处于战斗 / 副本 / PvP 等受限场景，无限服与正式服 12.x 可能屏蔽插件消息；请回到安全的非战斗区域再联机（单机练习不受影响）。"
  end
  if app.IsInInstance and app:IsInInstance() then
    return "提示：当前位于副本 / 团队副本等场景，客户端可能限制插件频道通信；建议回主城或大世界再联机（单机练习不受影响）。"
  end
  return ""
end

function Lobby:Refresh()
  if not self.view or not self.view:IsShown() then return end
  local ses = self.session
  local room, inv = ses.room, ses.invite
  local mode
  if room then
    if room.localPractice then mode = "sync"
    elseif ses.pendingJoin then mode = "joining"
    elseif room.joined and room.status == "lobby" then mode = "active"
    else mode = "sync" end
  elseif inv then mode = "invite"
  else mode = "welcome" end
  -- "joining" is displayed through the sync frame
  local showMode = mode == "joining" and "sync" or mode
  self:SetMode(showMode)
  local warn = self:InstanceWarning()
  local inGroup = ses:InGroup()
  local groupCount = #ses:GetGroupList()

  if showMode == "welcome" then
    Widgets.SetButton(self.createRoomBtn, "创建房间", inGroup, "gold")
    self.createRoomBtn.tip = inGroup and nil or "请先加入队伍或团队"
    self.instanceWarn:SetText(warn)
    if inGroup then
      local extra = groupCount >= 4 and " · 人数已满足" or (" · 还需 " .. math.max(0, 4 - groupCount) .. " 人入座")
      self.groupHint:SetText("当前队伍 / 团队人数：" .. groupCount .. " 人" .. extra)
      self.groupHint:SetTextColor(0.68, 0.82, 0.70, 1)
    else
      self.groupHint:SetText("当前未加入队伍或团队；可先使用「单机练习」")
      self.groupHint:SetTextColor(Theme.C.orange[1], Theme.C.orange[2], Theme.C.orange[3], 1)
    end
  elseif showMode == "invite" then
    if not inv then return end
    self.invSub:SetText("房主：" .. ses:GetDisplayName(inv.hostId) .. "  ·  房间 " .. inv.roomId .. "  ·  点击下方按钮响应")
    for i = 1, 4 do
      local row = self.invSlots[i]
      local id = inv.members[i]
      row.name:SetText(id and ses:GetDisplayName(id) or "空位")
      row.name:SetTextColor(id and Theme.C.cream[1] or Theme.C.faint[1], id and Theme.C.cream[2] or Theme.C.faint[2], id and Theme.C.cream[3] or Theme.C.faint[3], 1)
      row.sub:SetText(id and (id == inv.hostId and "房主" or (id == ses.myId and "你" or "已入座")) or "等待加入…")
      row.wind:SetText(WINDS[i])
      local mine = id == ses.myId
      row.wbg:SetColorTexture(mine and 0.5 or 0.07, mine and 0.38 or 0.29, mine and 0.18 or 0.25, 0.92)
    end
    local n = #inv.members
    local statusText, statusColor = "", Theme.C.cream
    if inv.status == "lobby" then
      if n >= 4 then statusText = "等待开局 · 房间已满（4/4）。房主开始后，非入座成员可点击「观战」。"; statusColor = Theme.C.gold
      elseif inv.settings and inv.settings.botFill then statusText = "等待开局 · 已入座 " .. n .. " / 4（房主已开启机器人补位，你仍可加入）。"; statusColor = Theme.C.cream
      else statusText = "等待开局 · 已入座 " .. n .. " / 4。入座后请等待房主开始游戏。"; statusColor = Theme.C.cream end
    elseif inv.status == "playing" then
      statusText = "牌局进行中 · 非入座成员可以点击「观战」实时查看公开牌局。"; statusColor = Theme.C.green
    else
      statusText = "牌局已结束 · 可以点击「观战」查看终局结算。"; statusColor = Theme.C.muted
    end
    self.invStatus:SetText(statusText); self.invStatus:SetTextColor(statusColor[1], statusColor[2], statusColor[3], 1)
    local canJoin = inv.status == "lobby" and n < 4 and inGroup
    Widgets.SetButton(self.invJoin, "加入牌桌", canJoin, "gold")
    self.invJoin.tip = (not canJoin) and (not inGroup and "请先加入同一队伍 / 团队" or (n >= 4 and "房间已满" or (inv.status ~= "lobby" and "牌局已开始")) or nil) or nil
    Widgets.SetButton(self.invWatch, "观战", inv.status == "playing" or inv.status == "ended", "green")
    self.invWatch.tip = (inv.status == "lobby") and "开局后可观战" or nil
    Widgets.SetButton(self.invIgnore, "忽略", true, "dark")
  elseif showMode == "active" then
    if not room then return end
    local host = ses:IsHost()
    local st = room.settings
    local botFill = st.botFill == true
    local n = #room.members
    local missing = math.max(0, 4 - n)
    local codeText = "房间号 " .. room.roomId .. "  ·  " .. n .. " / 4 已入座"
    if botFill then codeText = codeText .. "  ·  机器人补位" .. (missing > 0 and ("（补" .. missing .. "）") or "") end
    self.roomCode:SetText(codeText)
    for i = 1, 4 do
      local row = self.seatRows[i]
      local id = room.members[i]
      row.wind:SetText(WINDS[i])
      if id then
        local tags = {}
        if id == room.hostId then tags[#tags + 1] = "房主" end
        if id == ses.myId then tags[#tags + 1] = "你" end
        if #tags == 0 then tags[#tags + 1] = "已入座 · 准备中" end
        row.name:SetText(ses:GetDisplayName(id))
        row.sub:SetText(table.concat(tags, " · "))
        row.name:SetTextColor(Theme.C.cream[1], Theme.C.cream[2], Theme.C.cream[3], 1)
        local mine = id == ses.myId
        row.bg:SetColorTexture(mine and 0.16 or 0.02, mine and 0.26 or 0.09, mine and 0.23 or 0.08, 0.48)
        row.wbg:SetColorTexture(0.07, 0.29, 0.25, 0.92)
      else
        row.name:SetText(botFill and "空位（将补机器人）" or "空位")
        row.sub:SetText(botFill and "等待队友加入 · 开始后由电脑补位" or "等待队友打开 /mj 加入…")
        row.name:SetTextColor(Theme.C.faint[1], Theme.C.faint[2], Theme.C.faint[3], 1)
        row.bg:SetColorTexture(0.02, 0.07, 0.06, 0.28)
        row.wbg:SetColorTexture(0.10, 0.20, 0.18, 0.80)
      end
    end
    if n >= 4 then
      self.lobbyHint:SetText("四位玩家已入座，房主可以开始游戏；未入座的队友开局后可点击「观战」。")
    elseif botFill then
      self.lobbyHint:SetText("已开启「机器人补位」：还缺 " .. missing .. " 个座位，开始时由电脑牌友补齐；队友仍可继续加入。")
    else
      self.lobbyHint:SetText("同一队伍 / 团队的成员打开 /mj 会看到邀请；已入座 " .. n .. " / 4 人。")
    end
    self.activeInstanceWarn:SetText(warn)
    -- settings
    local function stylePair(pair, leftActive, rightActive, enabled)
      Widgets.SetButton(pair.b1, nil, enabled, leftActive and "gold" or "dark")
      Widgets.SetButton(pair.b2, nil, enabled, rightActive and "gold" or "dark")
    end
    stylePair(self.settingLength, st.length == "tonpuusen", st.length ~= "tonpuusen", host)
    stylePair(self.settingAka, st.aka ~= false, st.aka == false, host)
    stylePair(self.settingKuitan, st.kuitan ~= false, st.kuitan == false, host)
    stylePair(self.settingBotFill, not botFill, botFill, host)
    local tip = host and "点击更改；会立即同步给所有成员" or "仅房主可修改设置"
    for _, pair in ipairs({ self.settingLength, self.settingAka, self.settingKuitan, self.settingBotFill }) do pair.b1.tip = tip; pair.b2.tip = tip end
    self.settingNote:SetText(host and "更改会立即同步给所有成员" or "仅房主可修改设置")
    self.startBtn:SetShown(host)
    self.inviteAgainBtn:SetShown(host)
    self.closeRoomBtn:SetShown(host)
    self.leaveLobbyBtn:SetShown(not host)
    self.waitHost:SetShown(not host)
    if host then
      local canStart = inGroup and (n >= 4 or (botFill and missing > 0))
      local label
      if n >= 4 then label = "开始游戏"
      elseif botFill then label = "开始游戏（补" .. missing .. "电脑）"
      else label = "开始游戏（" .. n .. "/4）" end
      Widgets.SetButton(self.startBtn, label, canStart, "gold")
      if canStart then self.startBtn.tip = nil
      elseif not inGroup then self.startBtn.tip = "你已不在队伍 / 团队中"
      else self.startBtn.tip = "还需 " .. missing .. " 名玩家入座；可点右侧「机器人补位」的「补位」" end
    else
      local wait = "等待房主开始游戏…（" .. n .. " / 4）"
      if n < 4 and botFill then wait = "等待房主开始游戏…（已入座 " .. n .. "/4，空位将由机器人补齐）" end
      self.waitHost:SetText(wait)
    end
  else -- sync / joining
    if ses.pendingJoin then
      self.syncTitle:SetText("正在申请入座…")
      local r = room
      local hostName = r and ses:GetDisplayName(r.hostId) or "房主"
      self.syncBody:SetText("已发送入座申请，等待房主确认。\n房间：" .. tostring(ses.pendingJoin) .. "  ·  房主：" .. hostName)
      Widgets.SetButton(self.syncBtn, "取消申请", true, "red")
      self.syncHint:SetText("若房间已满或已开局，房主会拒绝入座；你也可以在收到开局后选择观战。")
    elseif room then
      local statusText = room.status == "playing" and "正在同步牌局…" or (room.status == "ended" and "正在获取终局结果…" or "正在同步房间…")
      self.syncTitle:SetText(statusText)
      local lines = { "正在从房主处获取当前牌局数据，请稍候。" }
      if not room.joined then lines[#lines + 1] = "你当前是观战者：只显示公开牌河、副露、宝牌与点数。" end
      if ses.sync and (ses.sync.inProgressUntil or 0) > 0 then lines[#lines + 1] = "状态：正在接收数据…" else lines[#lines + 1] = "状态：等待房主响应…" end
      self.syncBody:SetText(table.concat(lines, "\n"))
      Widgets.SetButton(self.syncBtn, "离开牌桌", true, "red")
      self.syncHint:SetText("如果房主长时间没有响应，请确认你们仍在同一队伍 / 团队且房主未掉线。")
    end
  end
end

return Lobby
