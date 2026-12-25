-- Riichi Table - settlement, exhaustive draw and final ranking overlay
local addonName, NS = ...
local Theme, Widgets, Hand, Util = NS.Theme, NS.Widgets, NS.Hand, NS.Util
local TILES = NS.TILES
local Result = {}
NS.UI.Result = Result

local WINDS = NS.WINDS

local function signed(n)
  if n > 0 then return "+" .. Util.comma(n) elseif n < 0 then return "-" .. Util.comma(-n) else return "0" end
end

function Result:Build(app)
  self.app = app
  self.session = app.session
  local root = app.root
  local frame = CreateFrame("Frame", nil, root)
  frame:SetAllPoints(root)
  frame:SetFrameLevel(30)
  frame:EnableMouse(true)
  frame:Hide()
  self.frame = frame
  Theme.Color(frame, "BACKGROUND", 0, 0, 0, 0.60, 0, 0, Theme.WIDTH, Theme.HEIGHT)

  local panel = CreateFrame("Frame", nil, frame)
  panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 132, -72)
  panel:SetSize(760, 560)
  panel:SetFrameLevel(31)
  panel:EnableMouse(true)
  self.panel = panel
  local bg = panel:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(panel); bg:SetTexture(Theme.MEDIA .. "result_bg.tga")
  self.panelX, self.panelY = 132, 72

  self.title = Theme.Label(panel, "", "BOLD", 26, Theme.C.gold, 32, 22, 696, 40, "CENTER", "MIDDLE")
  self.subtitle = Theme.Label(panel, "", "REGULAR", 14, Theme.C.cream, 32, 62, 696, 24, "CENTER", "MIDDLE")
  Theme.Divider(panel, 48, 92, 664, 0.28)

  -- Dora labels
  self.doraL1 = Theme.Label(panel, "", "REGULAR", 11, Theme.C.muted, 40, 168, 80, 29, "LEFT", "MIDDLE")
  self.doraL2 = Theme.Label(panel, "", "REGULAR", 11, Theme.C.muted, 40, 168, 80, 29, "LEFT", "MIDDLE")
  self.drawCenter = Theme.Label(panel, "", "BOLD", 19, Theme.C.gold, 48, 112, 664, 44, "CENTER", "MIDDLE")
  self.drawCenter:Hide()

  -- Yaku labels (2 columns x 7 rows)
  self.yakuLabels = {}
  for i = 1, 14 do
    local fs = Theme.Label(panel, "", "REGULAR", 12, Theme.C.cream, 50, 226, 320, 16, "LEFT", "MIDDLE")
    fs:Hide(); self.yakuLabels[i] = fs
  end
  self.yakuHeader = Theme.Label(panel, "役种与番数", "REGULAR", 11, Theme.C.goldDim, 50, 208, 300, 16, "LEFT", "MIDDLE")
  Theme.Divider(panel, 48, 204, 664, 0.16)

  self.summary = Theme.Label(panel, "", "BOLD", 18, Theme.C.goldBright, 40, 350, 680, 28, "CENTER", "MIDDLE")
  self.payment = Theme.Label(panel, "", "REGULAR", 12, Theme.C.cream, 40, 380, 680, 20, "CENTER", "MIDDLE")
  Theme.Divider(panel, 48, 402, 664, 0.22)

  -- Scoreboard: 4 columns x (name, delta, score)
  self.board = {}
  for s = 1, 4 do
    local x = 30 + (s - 1) * 176
    self.board[s] = {
      name = Theme.Label(panel, "", "BOLD", 12, Theme.C.cream, x, 410, 168, 20, "CENTER", "MIDDLE"),
      delta = Theme.Label(panel, "", "BOLD", 15, Theme.C.green, x, 430, 168, 22, "CENTER", "MIDDLE"),
      score = Theme.Label(panel, "", "REGULAR", 13, Theme.C.gold, x, 454, 168, 20, "CENTER", "MIDDLE"),
    }
  end
  self.rankBars, self.rankTexts = {}, {}
  for i = 1, 4 do
    self.rankBars[i] = Theme.Color(panel, "BACKGROUND", 0.12, 0.3, 0.27, 0.34, 46, 168 + (i - 1) * 50, 668, 42)
    self.rankBars[i]:Hide()
  end

  local function mkBtn(name, style)
    local b = Widgets.Button({ parent = panel, x = 0, y = 496, w = 160, h = 42, text = "", style = style, size = 15, font = "BOLD", name = name,
      onClick = function(btn) if btn.fn then btn.fn() end end })
    b:Hide()
    return b
  end
  self.btnPrimary = mkBtn("RiichiTableResultPrimary", "gold")
  self.btnSecondary = mkBtn("RiichiTableResultSecondary", "green")
  self.btnLeave = mkBtn("RiichiTableResultLeave", "red")
  self.note = Theme.Label(panel, "", "REGULAR", 11, Theme.C.muted, 40, 504, 240, 28, "LEFT", "MIDDLE")
  self.pool = Widgets.TilePool(panel, 34, 110)
  return self
end

function Result:Hide()
  if self.frame then self.frame:Hide() end
  if self.pool then self.pool:Begin(); self.pool:Finish() end
end

function Result:Place(label, x, y, w, h, justify, fontKey, size)
  label:ClearAllPoints()
  label:SetPoint("TOPLEFT", self.panel, "TOPLEFT", x, -y)
  label:SetSize(w, h)
  label:SetJustifyH(justify or "CENTER")
  if fontKey then label:SetFont(Theme.FONTS[fontKey], size, "") end
end

function Result:ResetBoard()
  for s = 1, 4 do
    local b = self.board[s]
    local x = 30 + (s - 1) * 176
    self:Place(b.name, x, 410, 168, 20, "CENTER", "BOLD", 12)
    self:Place(b.delta, x, 430, 168, 22, "CENTER", "BOLD", 15)
    self:Place(b.score, x, 454, 168, 20, "CENTER", "REGULAR", 13)
    b.name:SetTextColor(Theme.C.cream[1], Theme.C.cream[2], Theme.C.cream[3], 1)
    b.delta:Show()
    b.name:Show(); b.score:Show()
  end
  for i = 1, 4 do self.rankBars[i]:Hide() end
  self:Place(self.summary, 40, 350, 680, 28, "CENTER", "BOLD", 18)
  self.summary:SetTextColor(Theme.C.goldBright[1], Theme.C.goldBright[2], Theme.C.goldBright[3], 1)
  self:Place(self.payment, 40, 380, 680, 20, "CENTER", "REGULAR", 12)
  self.payment:Show(); self.summary:Show()
end

function Result:ConfigureButtons(mode, res)
  local ses = self.session
  local can = ses:CanControl()
  local localPractice = ses:IsLocalPractice()
  local p, s, l = self.btnPrimary, self.btnSecondary, self.btnLeave
  p:Hide(); s:Hide(); l:Hide()
  local function placeBtn(btn, x, y, w, text, style, fn, show)
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", self.panel, "TOPLEFT", x, -(y or 496))
    btn:SetSize(w or 160, 42)
    btn.fn = fn
    Widgets.SetButton(btn, text, true, style)
    if show then btn:Show() end
  end
  if mode == "handEnd" then
    if can then
      placeBtn(p, 214, 496, 160, "下一局", "gold", function() self.session:RequestAdvance() end, true)
      placeBtn(l, 386, 496, 160, "离开牌桌", "red", function() self.app:ShowExitConfirm() end, true)
      self.note:ClearAllPoints(); self.note:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 26, -505); self.note:SetSize(178, 28); self.note:SetJustifyH("LEFT")
      self.note:SetFont(Theme.FONTS.REGULAR, 10, "")
      self.note:SetText(localPractice and "约 6 秒后自动继续" or "约 9 秒后自动继续")
    else
      placeBtn(l, 300, 496, 160, "离开牌桌", "red", function() self.app:ShowExitConfirm() end, true)
      self.note:ClearAllPoints(); self.note:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 26, -505); self.note:SetSize(260, 28); self.note:SetJustifyH("LEFT")
      self.note:SetFont(Theme.FONTS.REGULAR, 10, "")
      self.note:SetText("等待房主 · 约 9 秒后自动继续")
    end
  elseif mode == "gameEnd" then
    self.note:SetFont(Theme.FONTS.REGULAR, 11, "")
    if can then
      placeBtn(p, 209, 496, 160, "再来一局", "gold", function() self.session:RequestRematch() end, true)
      if localPractice then
        placeBtn(s, 381, 496, 170, "结束练习", "green", function() self.session:LeaveRoom() end, true)
      else
        placeBtn(s, 381, 496, 170, "返回大厅", "green", function() self.session:ReturnToLobby() end, true)
      end
      self.note:ClearAllPoints(); self.note:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 60, -466); self.note:SetSize(640, 24); self.note:SetJustifyH("CENTER")
      self.note:SetText("房主可再来一局，或回到大厅调整规则后重新开始")
    else
      placeBtn(l, 300, 496, 160, "离开牌桌", "red", function() self.session:LeaveRoom() end, true)
      self.note:ClearAllPoints(); self.note:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 60, -466); self.note:SetSize(640, 24); self.note:SetJustifyH("CENTER")
      self.note:SetText("等待房主选择「再来一局」或「返回大厅」…")
    end
  end
end

function Result:RefreshHandEnd(res)
  local ses = self.session
  local st = ses.game.state
  local rules = st.rules
  local aka = rules.aka
  self:ResetBoard()
  self.rankBars[1]:Hide()
  local pool = self.pool
  pool:Begin()

  -- Hide all labels that depend on the result type first
  self.doraL1:Hide(); self.doraL2:Hide(); self.drawCenter:Hide()
  for i = 1, #self.yakuLabels do self.yakuLabels[i]:Hide() end
  self.payment:Show(); self.summary:Show()

  if res.type == "win" then
    self.yakuHeader:Show()
    local score = res.score
    local limit = score.limit
    self.title:SetText("和 牌")
    local winnerWind = WINDS[(res.winner - st.dealerSeat) % 4 + 1]
    local fromWind = res.from and WINDS[(res.from - st.dealerSeat) % 4 + 1] or nil
    local sub
    if res.method == "tsumo" then
      sub = winnerWind .. "家 " .. ses:GetSeatDisplayName(res.winner) .. " 自摸和牌"
    else
      sub = winnerWind .. "家 " .. ses:GetSeatDisplayName(res.winner) .. " 荣和 · 放铳：" .. (fromWind or "") .. "家 " .. ses:GetSeatDisplayName(res.from)
      if res.chankan then sub = sub .. "（抢杠）" end
    end
    if res.isDealer then sub = sub .. " · 庄家" end
    if res.honba > 0 then sub = sub .. " · " .. res.honba .. "本场" end
    self.subtitle:SetText(sub)

    -- Winning hand display
    local items = {}
    local concealed = Util.arrayCopy(res.hand or {})
    local winId = res.winTile
    local removed = false
    local rest = {}
    for i = 1, #concealed do
      if not removed and concealed[i] == winId then removed = true else rest[#rest + 1] = concealed[i] end
    end
    if not removed then rest[#rest + 1] = winId end
    local raw = {}
    for i = 1, #rest do raw[#raw + 1] = { id = rest[i], gap = (i == 1) and 0 or 2 } end
    raw[#raw + 1] = { id = winId, gap = 10, win = true }
    local melds = res.melds or {}
    for mi = 1, #melds do
      for ti = 1, #melds[mi].tiles do
        raw[#raw + 1] = { id = melds[mi].tiles[ti], gap = (ti == 1) and ((mi == 1) and 12 or 5) or 2 }
      end
    end
    -- Dora corner badges: visible dora + ura-dora indicators and any red five.
    local doraTypes = {}
    for _, list in ipairs({ res.doraIndicators or {}, res.uraIndicators or {} }) do
      for i = 1, #list do
        local nt = NS.DORA_NEXT[Hand.typeOf(list[i])]
        if nt then doraTypes[nt] = true end
      end
    end
    local gaps = 0
    for i = 1, #raw do gaps = gaps + raw[i].gap end
    local tw = math.min(42, math.floor((694 - gaps) / math.max(1, #raw)) - 0); if tw < 28 then tw = 28 end
    local th = math.floor(tw * 4 / 3 + 0.5)
    local total = gaps + #raw * tw
    local cursor = math.floor((760 - total) / 2)
    local ty = 102 + math.floor((56 - th) / 2)
    for i = 1, #raw do
      local it = raw[i]
      cursor = cursor + it.gap
      local typeDora = doraTypes[Hand.typeOf(it.id)] == true
      local isAka = aka ~= false and Hand.isRedId(it.id)
      local lines = { it.win and "和牌张" or "和牌时的手牌" }
      if typeDora and isAka then lines[#lines + 1] = "宝牌 + 赤宝牌（和牌时各 +1 番）"
      elseif typeDora then lines[#lines + 1] = "宝牌（和牌时 +1 番）"
      elseif isAka then lines[#lines + 1] = "赤宝牌（和牌时 +1 番）" end
      pool:Add({
        cell = Theme.CellForTile(it.id, aka, false), x = cursor, y = ty, w = tw, h = th, glow = it.win or false,
        dora = typeDora or isAka,
        tipTitle = Hand.tileName(it.id, aka), tipLines = lines,
      })
      cursor = cursor + tw
    end

    -- Dora / ura row
    local dInds = res.doraIndicators or {}
    local uInds = res.uraIndicators or {}
    local dlab = "宝牌"
    local ulab = #uInds > 0 and "里宝牌" or ""
    local rowW = Widgets.TextWidth(dlab, 11) + 6 + #dInds * 24
    if #uInds > 0 then rowW = rowW + 18 + Widgets.TextWidth(ulab, 11) + 6 + #uInds * 24 end
    local bx = math.floor((760 - rowW) / 2)
    local textY = 168
    self:Place(self.doraL1, bx, textY, Widgets.TextWidth(dlab, 11) + 2, 29, "LEFT")
    self.doraL1:SetText(dlab); self.doraL1:Show()
    local tx = bx + Widgets.TextWidth(dlab, 11) + 6
    for i = 1, #dInds do
      pool:Add({ cell = Theme.CellForTile(dInds[i], aka, false), x = tx, y = 168, w = 22, h = 29, tipTitle = "宝牌指示牌 · " .. Hand.tileName(dInds[i], aka) })
      tx = tx + 24
    end
    if #uInds > 0 then
      tx = tx + 12
      self:Place(self.doraL2, tx, textY, Widgets.TextWidth(ulab, 11) + 2, 29, "LEFT")
      self.doraL2:SetText(ulab); self.doraL2:Show()
      tx = tx + Widgets.TextWidth(ulab, 11) + 6
      for i = 1, #uInds do
        pool:Add({ cell = Theme.CellForTile(uInds[i], aka, false), x = tx, y = 168, w = 22, h = 29, tipTitle = "里宝牌指示牌 · " .. Hand.tileName(uInds[i], aka) })
        tx = tx + 24
      end
    end

    -- Yaku list
    local ys = score.yaku or {}
    for i = 1, math.min(#ys, 14) do
      local y = ys[i]
      local col = math.floor((i - 1) / 7)
      local row = (i - 1) % 7
      local fs = self.yakuLabels[i]
      fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 48 + col * 342, -(226 + row * 17))
      fs:SetSize(328, 16)
      local ymult = y.mult or 1
      fs:SetText(y.name .. "  " .. (y.yakuman and (ymult > 1 and (tostring(ymult) .. "倍役满") or "役满") or (tostring(y.han) .. "番")))
      if y.yakuman then fs:SetTextColor(1.0, 0.78, 0.42, 1) else fs:SetTextColor(0.94, 0.90, 0.80, 1) end
      fs:Show()
    end

    local sum
    if score.kazoe then
      sum = "累计役满 · " .. tostring(score.han) .. "番"
    elseif (score.yakuman or 0) > 0 then
      sum = score.yakuman > 1 and (tostring(score.yakuman) .. "倍役满") or "役满"
    else
      sum = tostring(score.han) .. "番 " .. tostring(score.fu) .. "符" .. (limit and (" · " .. limit) or "")
    end
    self.summary:SetText(sum)

    -- Payment description
    local payText
    if res.method == "tsumo" then
      local pays = res.payment.pays or {}
      if res.isDealer then
        local each = res.payment.dealerEach or (pays[(res.winner % 4) + 1] or 0)
        payText = "庄家自摸：三家各支付 " .. Util.comma(each) .. " 点，共收 " .. Util.comma(each * 3 + res.riichiSticksWon * 1000) .. " 点"
      else
        local dPay = pays[st.dealerSeat] or 0
        local oPay = 0
        for s = 1, 4 do if s ~= res.winner and s ~= st.dealerSeat then oPay = pays[s] or 0 end end
        local total = 0; for s = 1, 4 do total = total + (pays[s] or 0) end
        payText = "闲家自摸：庄家支付 " .. Util.comma(dPay) .. " 点，闲家各支付 " .. Util.comma(oPay) .. " 点，共收 " .. Util.comma(total + res.riichiSticksWon * 1000) .. " 点"
      end
    else
      payText = "放铳者支付 " .. Util.comma(res.payment.total or 0) .. " 点"
    end
    if res.honba > 0 and res.method == "ron" then payText = payText .. "（含 " .. res.honba .. " 本场 +" .. Util.comma(res.payment.honbaPay or 0) .. "）" end
    if res.riichiSticksWon > 0 then payText = payText .. " · 供托收入 +" .. Util.comma(res.riichiSticksWon * 1000) .. " 点" end
    self.payment:SetText(payText)

    -- Scoreboard
    for s = 1, 4 do
      local b = self.board[s]
      local w = WINDS[(s - st.dealerSeat) % 4 + 1]
      b.name:SetText(w .. " " .. ses:GetSeatDisplayName(s))
      local d = res.deltas[s] or 0
      b.delta:SetText(signed(d))
      b.delta:SetTextColor(d > 0 and Theme.C.green[1] or (d < 0 and Theme.C.red[1] or Theme.C.muted[1]), d > 0 and Theme.C.green[2] or (d < 0 and Theme.C.red[2] or Theme.C.muted[2]), d > 0 and Theme.C.green[3] or (d < 0 and Theme.C.red[3] or Theme.C.muted[3]), 1)
      local newScore = (res.scoresAfter and res.scoresAfter[s]) or 0
      b.score:SetText(Util.comma(newScore))
      b.score:SetTextColor(newScore < 0 and Theme.C.red[1] or Theme.C.gold[1], newScore < 0 and Theme.C.red[2] or Theme.C.gold[2], newScore < 0 and Theme.C.red[3] or Theme.C.gold[3], 1)
    end
  else
    -- Exhaustive draw (including Tenhou-style nagashi mangan settlement)
    self.yakuHeader:Hide()
    local reasonText = {
      kyuushu = "途中流局 · 九种九牌",
      suufon_renda = "途中流局 · 四风连打",
      suucha_riichi = "途中流局 · 四家立直",
      suukaikan = "途中流局 · 四杠散了",
    }
    local abortive = res.abortive == true or reasonText[res.reason] ~= nil
    local nagashiSeats = res.nagashiSeats or {}
    local nagashi = (not abortive) and res.nagashi == true and #nagashiSeats > 0
    local nagashiSet = {}
    for i = 1, #nagashiSeats do nagashiSet[nagashiSeats[i]] = true end
    self.title:SetText(nagashi and "流局满贯" or "流 局")
    local T = #(res.tenpaiList or {})
    if abortive then
      self.subtitle:SetText((reasonText[res.reason] or "途中流局") .. (res.honba > 0 and (" · " .. res.honba .. "本场") or ""))
    elseif nagashi then
      self.subtitle:SetText("荒牌流局 · 流局满贯 " .. #nagashiSeats .. " 人 · 听牌 " .. T .. " 人" .. (res.honba > 0 and (" · " .. res.honba .. "本场") or ""))
    else
      self.subtitle:SetText("荒牌流局 · 听牌 " .. T .. " 人 · 不听 " .. (4 - T) .. " 人" .. (res.honba > 0 and (" · " .. res.honba .. "本场") or ""))
    end
    local names = {}
    if nagashi then
      for i = 1, #nagashiSeats do names[#names + 1] = ses:GetSeatDisplayName(nagashiSeats[i]) end
    else
      for i = 1, #(res.tenpaiList or {}) do names[#names + 1] = ses:GetSeatDisplayName(res.tenpaiList[i]) end
    end
    if abortive then
      self.drawCenter:SetText("途中流局 · 不支付听牌料")
    elseif nagashi then
      self.drawCenter:SetText("流局满贯：" .. table.concat(names, "、"))
    else
      self.drawCenter:SetText(#names > 0 and ("听牌：" .. table.concat(names, "、")) or "无人听牌")
    end
    self.drawCenter:Show()
    if abortive then
      self.summary:SetText("途中流局 · 庄家连庄，本场 +1")
    elseif nagashi then
      self.summary:SetText("流局满贯 " .. #nagashiSeats .. " 人 · 满贯自摸清偿（替代听牌料）")
    else
      self.summary:SetText(T == 0 and "无人听牌 · 不支付听牌料" or (T == 4 and "全员听牌 · 不支付听牌料" or ("听牌 " .. T .. " 人 · 不听 " .. (4 - T) .. " 人")))
    end
    local payment
    if abortive then payment = "途中流局不支付听牌料、点数不变；立直供托保留至下一局"
    elseif nagashi then
      payment = "按满贯自摸清偿：子 8,000 / 庄 12,000；不计本场棒；供托保留至下一局"
      if #nagashiSeats > 1 then payment = payment .. "；多人成立分别清算相抵" end
    elseif T == 0 or T == 4 then payment = "本局不进行点数移动；立直供托保留至下一局"
    else
      local gain = math.floor(3000 / T + 0.5); local loss = math.floor(3000 / (4 - T) + 0.5)
      payment = "听牌者各 +" .. Util.comma(gain) .. " 点，不听者各 -" .. Util.comma(loss) .. " 点；立直供托保留"
    end
    self.payment:SetText(payment)
    for s = 1, 4 do
      local b = self.board[s]
      local w = WINDS[(s - st.dealerSeat) % 4 + 1]
      b.name:SetText(w .. " " .. ses:GetSeatDisplayName(s))
      local d = res.deltas[s] or 0
      local tag = abortive and "途中 " or (nagashiSet[s] and "流满 " or (res.tenpai[s] and "听牌 " or "不听 "))
      b.delta:SetText(tag .. signed(d))
      b.delta:SetTextColor(d > 0 and Theme.C.green[1] or (d < 0 and Theme.C.red[1] or Theme.C.muted[1]), d > 0 and Theme.C.green[2] or (d < 0 and Theme.C.red[2] or Theme.C.muted[2]), d > 0 and Theme.C.green[3] or (d < 0 and Theme.C.red[3] or Theme.C.muted[3]), 1)
      local newScore = (res.scoresAfter and res.scoresAfter[s]) or 0
      b.score:SetText(Util.comma(newScore))
      b.score:SetTextColor(newScore < 0 and Theme.C.red[1] or Theme.C.gold[1], newScore < 0 and Theme.C.red[2] or Theme.C.gold[2], newScore < 0 and Theme.C.red[3] or Theme.C.gold[3], 1)
    end
  end
  pool:Finish()
  self:ConfigureButtons("handEnd", res)
end

function Result:RefreshGameEnd(gr)
  local ses = self.session
  local st = ses.game.state
  self:ResetBoard()
  self.pool:Begin(); self.pool:Finish()
  self.yakuHeader:Hide()
  self.drawCenter:Hide(); self.doraL1:Hide(); self.doraL2:Hide()
  for i = 1, #self.yakuLabels do self.yakuLabels[i]:Hide() end
  self.title:SetText("牌局结束")
  local ruleTag = st.rules.length == "tonpuusen" and "东风战" or "半庄战"
  local sub = (gr.reason == "tobi" and "击飞结束" or "终局结算") .. " · " .. ruleTag
  if (gr.sticksAwarded or 0) > 0 then sub = sub .. " · 剩余供托 " .. Util.comma(gr.sticksAwarded * 1000) .. " 点归首位" end
  self.subtitle:SetText(sub)
  self:Place(self.summary, 40, 396, 680, 26, "CENTER", "BOLD", 17)
  self.summary:SetTextColor(Theme.C.goldBright[1], Theme.C.goldBright[2], Theme.C.goldBright[3], 1)
  self.summary:SetText("一位 " .. ses:GetSeatDisplayName(gr.ranking[1]) .. " · " .. Util.comma(gr.scores[gr.ranking[1]]) .. " 点")
  self:Place(self.payment, 40, 422, 680, 20, "CENTER", "REGULAR", 12)
  self.payment:SetText("按最终点数排名；同分时按座次顺序（1→2→3→4 号位）决定名次")
  -- Use name labels as ranking rows; hide delta labels; score at right
  for i = 1, 4 do
    local seat = gr.ranking[i]
    local b = self.board[i]
    self.rankBars[i]:Show()
    if i == 1 then self.rankBars[i]:SetColorTexture(0.5, 0.38, 0.16, 0.40) else self.rankBars[i]:SetColorTexture(0.13, 0.3, 0.27, 0.28) end
    self:Place(b.name, 72, 168 + (i - 1) * 50, 430, 42, "LEFT", "BOLD", 17)
    local wind = WINDS[(seat - st.dealerSeat) % 4 + 1]
    b.name:SetText("第 " .. i .. " 位     " .. wind .. " " .. ses:GetSeatDisplayName(seat))
    b.name:SetTextColor(i == 1 and 1.0 or 0.94, i == 1 and 0.86 or 0.90, i == 1 and 0.58 or 0.80, 1)
    b.delta:Hide()
    self:Place(b.score, 540, 168 + (i - 1) * 50, 158, 42, "RIGHT", "BOLD", 20)
    b.score:SetText(Util.comma(gr.scores[seat]) .. " 点")
    local neg = (gr.scores[seat] or 0) < 0
    b.score:SetTextColor(neg and Theme.C.red[1] or (i == 1 and Theme.C.goldBright[1] or Theme.C.cream[1]), neg and Theme.C.red[2] or (i == 1 and Theme.C.goldBright[2] or Theme.C.cream[2]), neg and Theme.C.red[3] or (i == 1 and Theme.C.goldBright[3] or Theme.C.cream[3]), 1)
    b.name:Show(); b.score:Show()
  end
  self:ConfigureButtons("gameEnd", nil)
end

function Result:Refresh()
  local ses = self.session
  local st = ses.game and ses.game.state
  if not st then return end
  if st.phase == "handEnd" and st.handResult then
    self:RefreshHandEnd(st.handResult)
  elseif st.phase == "gameEnd" and st.gameResult then
    self:RefreshGameEnd(st.gameResult)
  end
end

return Result
