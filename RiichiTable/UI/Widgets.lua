-- Riichi Table - reusable buttons, pooled tile buttons and text helpers
local addonName, NS = ...
local Theme, Hand = NS.Theme, NS.Hand
local Widgets = {}
NS.Widgets = Widgets

function Widgets.CharCount(text)
  local n = 0
  local s = tostring(text or "")
  for i = 1, #s do
    local b = s:byte(i)
    if b < 128 or b >= 192 then n = n + 1 end
  end
  return n
end

function Widgets.TextWidth(text, fontSize)
  return math.ceil(Widgets.CharCount(text) * fontSize * 0.96)
end

local function buttonColor(style)
  if style == "gold" or style == "big_gold" then return Theme.C.ink
  elseif style == "red" or style == "big_red" then return { 1, 0.95, 0.86, 1 }
  else return { 0.96, 0.92, 0.82, 1 } end
end

function Widgets.SetButtonStyle(btn, style)
  btn.style = style or "dark"
  btn.tex:SetTexture(Theme.MEDIA .. "btn_" .. btn.style .. ".tga")
  local c = buttonColor(btn.style)
  btn.label:SetTextColor(c[1], c[2], c[3], c[4])
end

function Widgets.SetButtonEnabled(btn, enabled)
  btn.enabled = enabled and true or false
  btn.tex:SetDesaturated(not btn.enabled)
  btn.tex:SetAlpha(btn.enabled and 1 or 0.5)
  btn.label:SetAlpha(btn.enabled and 1 or 0.55)
end

function Widgets.SetButton(btn, text, enabled, style)
  if text ~= nil then btn.label:SetText(text) end
  if style ~= nil and style ~= btn.style then Widgets.SetButtonStyle(btn, style) end
  Widgets.SetButtonEnabled(btn, enabled ~= false)
end

function Widgets.ShowTip(owner, title, lines)
  if not GameTooltip then return end
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  GameTooltip:ClearLines()
  if title then GameTooltip:AddLine(title, 0.95, 0.82, 0.55, true) end
  if lines then
    for i = 1, #lines do
      local line = lines[i]
      if type(line) == "table" then
        GameTooltip:AddLine(line[1], line[2] or 0.92, line[3] or 0.90, line[4] or 0.82, true)
      else
        GameTooltip:AddLine(tostring(line), 0.92, 0.90, 0.82, true)
      end
    end
  end
  GameTooltip:Show()
end

-- opts: parent, x, y, w, h, text, style ("gold"|"green"|"red"|"dark"), size, font ("BOLD"|"REGULAR"),
--       onClick(btn, mouseButton), tip, tipLines, enabled, name
function Widgets.Button(opts)
  local parent = opts.parent
  local btn = CreateFrame("Button", opts.name, parent)
  btn:SetSize(opts.w, opts.h)
  btn:SetPoint("TOPLEFT", parent, "TOPLEFT", opts.x, -opts.y)
  btn.tex = btn:CreateTexture(nil, "BACKGROUND")
  btn.tex:SetAllPoints(btn)
  btn.label = btn:CreateFontString(nil, "OVERLAY")
  btn.label:SetFont(Theme.FONTS[opts.font or "BOLD"], opts.size or 14, "")
  btn.label:SetShadowColor(0, 0, 0, 0.65)
  btn.label:SetShadowOffset(1, -1)
  btn.label:SetPoint("CENTER", btn, "CENTER", 0, 0)
  btn.label:SetWidth(opts.w - 12)
  btn.label:SetJustifyH("CENTER")
  btn.label:SetText(opts.text or "")
  btn.baseText = opts.text or ""
  btn.tip = opts.tip
  btn.tipLines = opts.tipLines
  btn.onClick = opts.onClick
  Widgets.SetButtonStyle(btn, opts.style or "dark")
  Widgets.SetButtonEnabled(btn, opts.enabled ~= false)
  btn:RegisterForClicks("LeftButtonUp")
  btn:SetScript("OnClick", function(self, button)
    if self.enabled and self.onClick then self.onClick(self, button) end
  end)
  btn:SetScript("OnEnter", function(self)
    if self.enabled then self.tex:SetTexture(Theme.MEDIA .. "btn_" .. self.style .. "_hover.tga") end
    if self.tip or self.tipLines then Widgets.ShowTip(self, self.tip, self.tipLines) end
  end)
  btn:SetScript("OnLeave", function(self)
    self.tex:SetTexture(Theme.MEDIA .. "btn_" .. self.style .. ".tga")
    if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
  end)
  return btn
end

-- =====================================================================
-- Tile pool: pooled Button frames that draw a 3:4 tile from the atlas.
-- =====================================================================
function Widgets.TilePool(parent, level, maxCount)
  local pool = { parent = parent, items = {}, used = 0, level = level or 5, maxCount = maxCount or 220 }
  local function createItem()
    local b = CreateFrame("Button", nil, parent)
    b:SetFrameLevel(pool.level)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local glow = b:CreateTexture(nil, "BACKGROUND")
    glow:SetColorTexture(1.0, 0.82, 0.38, 0.92)
    glow:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
    glow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
    glow:Hide()
    local tex = b:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(b)
    tex:SetTexCoord(0, 1, 0, 1)
    local mark = b:CreateTexture(nil, "OVERLAY")
    mark:SetColorTexture(0.94, 0.74, 0.36, 0.95)
    mark:SetSize(6, 2)
    mark:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    mark:Hide()
    -- Gold "宝" corner badge shown on every tile that counts as a dora (normal,
    -- red five, ura-dora in the result). Top-left, leaving the tile art's red
    -- five "赤" seal at top-right untouched.
    local dora = b:CreateTexture(nil, "OVERLAY")
    dora:SetTexture(Theme.MEDIA .. "dora_badge.tga")
    dora:SetTexCoord(0, 1, 0, 1)
    dora:SetSize(18, 18)
    dora:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
    dora:Hide()
    b:SetScript("OnEnter", function(self)
      local d = self.data
      if not d then return end
      if d.tint and d.tex then d.tex:SetVertexColor(math.min(1, d.tint[1] * 1.12), math.min(1, d.tint[2] * 1.12), math.min(1, d.tint[3] * 1.08), d.tint[4] or 1) end
      if d.onEnter then d.onEnter(self) end
      -- onEnter may Refresh the table (hover filters / wait hints) and replace
      -- self.data with freshly computed tooltip lines; show those latest lines.
      local tipData = self.data or d
      if tipData.waitPreview then
        -- The table's rich tenpai card replaces the plain GameTooltip for this hover.
        if GameTooltip then GameTooltip:Hide() end
      elseif tipData.tipTitle or tipData.tipLines then
        Widgets.ShowTip(self, tipData.tipTitle, tipData.tipLines)
      end
    end)
    b:SetScript("OnLeave", function(self)
      local d = self.data
      if d and d.tint and d.tex then d.tex:SetVertexColor(d.tint[1], d.tint[2], d.tint[3], d.tint[4] or 1) end
      if d and d.onLeave then d.onLeave(self) end
      if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    b:SetScript("OnClick", function(self, button)
      local d = self.data
      if not d then return end
      if button == "RightButton" then
        if d.onRightClick then d.onRightClick(self, button) end
      elseif d.onClick then
        d.onClick(self, button)
      end
    end)
    return { frame = b, tex = tex, glow = glow, mark = mark, dora = dora, data = nil }
  end

  function pool:Begin()
    self.used = 0
  end

  function pool:Add(opts)
    self.used = self.used + 1
    local item = self.items[self.used]
    if not item then
      item = createItem()
      self.items[self.used] = item
    end
    local b = item.frame
    local tex = item.tex
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", self.parent, "TOPLEFT", opts.x, -opts.y)
    b:SetSize(opts.w, opts.h)
    if opts.file then
      tex:SetTexture(Theme.MEDIA .. opts.file)
      tex:SetTexCoord(0, 1, 0, 1)
    elseif opts.riverRot then
      -- Side-river tile drawn from the pre-rotated landscape atlas (cw/ccw).
      Theme.SetRiverTileTexture(tex, opts.cell or Theme.CELL_BACK, opts.riverRot)
    else
      Theme.SetTileTexture(tex, opts.cell or Theme.CELL_BACK)
    end
    tex:SetDesaturated(opts.dim and true or false)
    local tint = opts.tint or { 1, 1, 1, 1 }
    tex:SetVertexColor(tint[1], tint[2], tint[3], tint[4])
    tex:SetAlpha(opts.alpha or 1)
    if opts.glow then item.glow:Show() else item.glow:Hide() end
    if opts.mark then item.mark:Show() else item.mark:Hide() end
    if opts.dora then
      local dw = opts.doraSize or math.max(9, math.min(20, math.floor((opts.w or 48) * 0.42)))
      local off = opts.doraOffset or math.max(1, math.floor(dw * 0.11))
      item.dora:ClearAllPoints()
      item.dora:SetPoint("TOPLEFT", b, "TOPLEFT", -off, off)
      item.dora:SetSize(dw, dw)
      item.dora:SetAlpha(opts.dim and 0.55 or 1)
      item.dora:Show()
    else
      item.dora:Hide()
    end
    b.data = {
      tex = tex, tint = opts.tint, onEnter = opts.onEnter, onLeave = opts.onLeave,
      onClick = opts.onClick, onRightClick = opts.onRightClick, tipTitle = opts.tipTitle, tipLines = opts.tipLines, waitPreview = opts.waitPreview,
      meta = opts.meta, tileId = opts.tileId,
    }
    if opts.onClick or opts.onRightClick or opts.tipTitle or opts.tipLines or opts.onEnter then
      b:EnableMouse(true)
    else
      b:EnableMouse(false)
    end
    b:Show()
    return item
  end

  function pool:Finish()
    for i = self.used + 1, #self.items do
      local b = self.items[i].frame
      b.data = nil
      b:Hide()
    end
  end

  return pool
end

return Widgets
