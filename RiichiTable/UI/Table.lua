-- Riichi Table - in-game table view (tile pool, rivers, players, hand, action bar)
local addonName, NS = ...
local Theme, Widgets, Hand, Util, Protocol = NS.Theme, NS.Widgets, NS.Hand, NS.Util, NS.Protocol
local ThinkClock = NS.ThinkClock
local TILES = NS.TILES
local Table = {}
NS.UI = NS.UI or {}
NS.UI.Table = Table

local PANEL_BG = { 0.015, 0.07, 0.06, 0.56 }
local HAND_W, HAND_H, HAND_STEP = 52, 69, 54
local RIVER_W, RIVER_H = 28, 37
local MELD_W, MELD_H, MELD_STEP = 36, 48, 38
local CLAIM_TILE_W, CLAIM_TILE_H, CLAIM_TILE_STEP = 24, 32, 25
-- Floating action dock: sits in the open lower-table felt above the hand.
local DOCK_X, DOCK_Y, DOCK_W, DOCK_H = 8, 468, 1008, 88
local DOCK_TIMER_W = 160
local ACTION_BUTTON_H = 64
local CLAIM_BUTTON_H = 66
-- Compact dock in the guaranteed blank lower-right felt (right of the bottom river,
-- below the right-hand panel). Used whenever one or two big controls fit there, so
-- the river stays visible; wider sets expand into the full-width dock above the hand.
local DOCK_COMPACT_X, DOCK_COMPACT_Y, DOCK_COMPACT_W, DOCK_COMPACT_H = 610, 472, 250, 84
local DOCK_COMPACT_AVAIL = 238
local COMPACT_BUTTON_H = 56

-- Mahjong Soul-style table layout, derived from the user-supplied
-- riichi_table_clean.png (1600 x 1600, table_layout.json) scaled to 704 px
-- high and centred in the 1024 x 704 view (x = 160 + original * 0.44).
-- The centre console occupies x413..611 / y253..451 and already carries the
-- four wind, four score and centre-info slots in the supplied table art.
local SOUL_DORA = { x = 26, y = 72, w = 40, h = 54, gap = 4, count = 5 }
local SOUL_RIICHI_SLOTS = {
  bottom = { x = 468, y = 459, w = 88, h = 13, vertical = false },
  top = { x = 468, y = 232, w = 88, h = 13, vertical = false },
  left = { x = 392, y = 308, w = 13, h = 88, vertical = true },
  right = { x = 619, y = 308, w = 13, h = 88, vertical = true },
}
local SOUL_CENTER_WIND = {
  bottom = { 432, 406, 26, 26 }, right = { 566, 406, 26, 26 },
  top = { 566, 272, 26, 26 }, left = { 432, 272, 26, 26 },
}
local SOUL_CENTER_SCORE = {
  bottom = { 470, 407, 84, 24, 18, false }, top = { 470, 272, 84, 24, 18, false },
  left = { 430, 309, 30, 84, 18, true }, right = { 564, 309, 30, 84, 18, true },
}
-- Rotated digit cells are generated from 42px bold text and displayed at 22x11:
-- 11/26 = 22/52 = 0.423, i.e. the same 18px font size as the horizontal
-- top/bottom FontString scores. 7 glyphs (e.g. -100000 or 1000000) occupy 77px
-- inside the 84px tall side boxes; 8 slots are available.
local SOUL_SCORE_DIGIT_W, SOUL_SCORE_DIGIT_H, SOUL_SCORE_DIGIT_STEP, SOUL_SCORE_DIGIT_MAX = 22, 11, 11, 8
-- Rivers around the smaller central console: top/bottom 8 per row x 3 rows
-- (24 discards) in compact 22x30 tiles, leaving the riichi-stick slots clear;
-- side rivers stay 6 rows x up to 4 sideways columns (24 discards).
local SOUL_RIVER = {
  top = { kind = "h", x0 = 582, y0 = 201, dx = -23, dy = -31, perRow = 8, w = 22, h = 30, max = 24, riichiBank = "ccw" },
  bottom = { kind = "h", x0 = 421, y0 = 476, dx = 23, dy = 31, perRow = 8, w = 22, h = 30, max = 24, riichiBank = "cw" },
  left = { kind = "v", x0 = 350, y0 = 260, dx = -40, dy = 31, rot = "cw", fromTop = true, max = 24 },
  right = { kind = "v", x0 = 638, y0 = 260, dx = 40, dy = 31, rot = "ccw", max = 24 },
}

-- Rich own-hand tenpai preview: real wait tile faces with per-wait ron/tsumo
-- han, shown in place of the plain GameTooltip while hovering a discard that
-- leaves tenpai. Up to 13 waits fit in one or two rows.
local HOVER_CARD_ITEM_W = 102
local HOVER_CARD_TILE_W, HOVER_CARD_TILE_H = 48, 64
local HOVER_CARD_LABEL_H = 15
local HOVER_CARD_ROW_PITCH = 108
local HOVER_CARD_MAX_WAITS = 13

local function hoverBox(fs, parent, x, y, w, h)
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
  fs:SetSize(w, h)
end

local MELD_LABEL = { chi = "吃", pon = "碰", ankan = "暗杠", minkan = "明杠", kakan = "加杠" }

-- Own-hand hover assistance: hovering one of your hand tiles tints every river
-- and exposed-meld copy of that tile type grey (desaturated + dimmed), and the
-- adjacent ranks within the same suit pale yellow. Neighbours wrap 1<->9 inside
-- each number suit (e.g. hovering 1m marks 1m grey and 9m + 2m pale yellow, per
-- the requested table convention). Honour tiles have no adjacent-rank group.
local HOVER_MATCH_TINT = { 0.66, 0.66, 0.66, 1 }
local HOVER_NEAR_TINT = { 1.00, 0.94, 0.62, 1 }
local function hoverClass(tileType, hoverType)
  if not hoverType or not tileType then return nil end
  if tileType == hoverType then return "match" end
  if tileType <= 27 and hoverType <= 27 then
    local suitT = math.floor((tileType - 1) / 9)
    local suitH = math.floor((hoverType - 1) / 9)
    if suitT == suitH then
      local rankT = (tileType - 1) % 9 + 1
      local rankH = (hoverType - 1) % 9 + 1
      if rankT == (rankH % 9) + 1 or rankT == ((rankH - 2) % 9) + 1 then return "adjacent" end
    end
  end
  return nil
end
local function hoverOpts(tileType, hoverType)
  local rel = hoverClass(tileType, hoverType)
  if rel == "match" then return { dim = true, tint = HOVER_MATCH_TINT } end
  if rel == "adjacent" then return { tint = HOVER_NEAR_TINT } end
  return {}
end

-- Dora corner marks: every tile that counts as a dora (dora type from the visible
-- indicators, or any red five / 赤宝牌) gets the gold 宝 badge. Ura-dora types are
-- added by the result screen.
local function buildDoraTypes(indicators)
  local set = {}
  for i = 1, #(indicators or {}) do
    local nt = NS.DORA_NEXT[Hand.typeOf(indicators[i])]
    if nt then set[nt] = true end
  end
  return set
end

local function doraMark(tileId, aka, doraTypes)
  local isTypeDora = doraTypes and doraTypes[Hand.typeOf(tileId)] == true
  local isAka = aka ~= false and Hand.isRedId(tileId)
  return isTypeDora or isAka, isTypeDora, isAka
end

local function doraTip(isTypeDora, isAka)
  if isTypeDora and isAka then return "宝牌 + 赤宝牌（和牌时各 +1 番）" end
  if isTypeDora then return "宝牌（和牌时 +1 番）" end
  if isAka then return "赤宝牌（和牌时 +1 番）" end
  return nil
end

local function relSeat(base, offset)
  return (base - 1 + offset) % 4 + 1
end

local function roundName(st)
  local names = { [0] = "东", [1] = "南", [2] = "西", [3] = "北" }
  return (names[st.roundWind] or "东") .. tostring(st.handNumber) .. "局"
end

function Table:Build(app)
  self.app = app
  self.session = app.session
  self.thinkClock = ThinkClock.new(NS.SHORT_THINK_TIME, NS.LONG_THINK_TIME)
  self.timerKey = nil; self.timerSeenAt = nil; self.timerLongAtStart = nil
  self.timerActive = false; self.timerKind = nil
  self.tickKey = nil; self.tickStage = 0
  local root = app.root
  local view = CreateFrame("Frame", nil, root)
  view:SetAllPoints(root)
  view:SetFrameLevel(3)
  view:EnableMouse(false)
  self.view = view

  -- User-supplied table art (scaled to the view) replaces the old flat green
  -- felt and hand-painted centre console.  It already contains the console,
  -- wind boxes, score boxes, info box and the four riichi-stick slots.
  Theme.Tex(view, "BACKGROUND", "table_soul.tga", 0, 0, 1024, 704)
  -- Subtle nameplates over the table; seats' winds and scores now live in the
  -- central console, so the old oversized top/left/right info panels are gone.
  Theme.Color(view, "BACKGROUND", 0.012, 0.03, 0.028, 0.58, 336, 62, 118, 38)
  Theme.Color(view, "BACKGROUND", PANEL_BG[1], PANEL_BG[2], PANEL_BG[3], PANEL_BG[4], 12, 174, 152, 296)
  Theme.Color(view, "BACKGROUND", 0.84, 0.7, 0.44, 0.28, 22, 174, 132, 1)
  Theme.Color(view, "BACKGROUND", PANEL_BG[1], PANEL_BG[2], PANEL_BG[3], PANEL_BG[4], 860, 174, 152, 296)
  Theme.Color(view, "BACKGROUND", 0.84, 0.7, 0.44, 0.28, 870, 174, 132, 1)
  Theme.Color(view, "BACKGROUND", PANEL_BG[1], PANEL_BG[2], PANEL_BG[3], PANEL_BG[4], 14, 562, 190, 40)
  -- Top-left dora panel, like the reference crop: five 3:4 slots (real dora
  -- indicators plus orange tile-backs for as-yet-unflipped kan slots), with
  -- 100-point honba and 1000-point riichi-stick counters below.
  Theme.Tex(view, "BACKGROUND", "dora_panel.tga", 14, 64, 250, 100)

  -- Seat panels: labels and badges
  self.pos = {}
  local function makeSeat(pos, cfg)
    local s = {}
    s.windTex = Theme.Color(view, "BACKGROUND", 0.08, 0.3, 0.27, 0.92, cfg.windX, cfg.windY, cfg.windSize, cfg.windSize)
    s.wind = Theme.Label(view, "东", "BOLD", cfg.windSize >= 32 and 18 or 15, Theme.C.cream, cfg.windX, cfg.windY, cfg.windSize, cfg.windSize, "CENTER", "MIDDLE")
    s.name = Theme.Label(view, "", "BOLD", cfg.nameSize or 14, Theme.C.cream, cfg.nameX, cfg.nameY, cfg.nameW, 20, cfg.align or "LEFT", "MIDDLE")
    s.score = Theme.Label(view, "", "BOLD", cfg.scoreSize or 16, Theme.C.gold, cfg.scoreX, cfg.scoreY, cfg.scoreW, 22, cfg.align or "LEFT", "MIDDLE")
    s.sub = Theme.Label(view, "", "REGULAR", cfg.subSize or 10, Theme.C.muted, cfg.subX, cfg.subY, cfg.subW, 16, cfg.align or "LEFT", "MIDDLE")
    self.pos[pos] = s
  end
  makeSeat("top", { windX = 302, windY = 77, windSize = 34, nameX = 344, nameY = 65, nameW = 106, scoreX = 344, scoreY = 97, scoreW = 106, subX = 344, subY = 82, subW = 112 })
  makeSeat("left", { windX = 22, windY = 184, windSize = 34, nameX = 62, nameY = 181, nameW = 94, scoreX = 62, scoreY = 200, scoreW = 94, subX = 22, subY = 224, subW = 134, nameSize = 13, scoreSize = 15 })
  makeSeat("right", { windX = 978, windY = 184, windSize = 34, nameX = 868, nameY = 181, nameW = 102, scoreX = 868, scoreY = 200, scoreW = 102, subX = 866, subY = 224, subW = 134, nameSize = 13, scoreSize = 15 })
  makeSeat("bottom", { windX = 20, windY = 566, windSize = 30, nameX = 56, nameY = 563, nameW = 112, scoreX = 170, scoreY = 564, scoreW = 124, subX = 56, subY = 580, subW = 112, nameSize = 13, scoreSize = 17, subSize = 9 })
  for _, s in pairs(self.pos) do
    s.align = nil
    -- Seat winds and scores are drawn in the centre console instead.
    s.windTex:Hide(); s.wind:Hide(); s.score:Hide()
  end

  -- Mahjong Soul-style centre console: winds in the four corners, scores on
  -- the four sides (left/right = whole number rotated 90 degrees, read top to
  -- bottom), round/wall/counters inside the supplied centre-info box.
  self.centerWind = {}
  self.centerScore = {}
  for _, pos in ipairs({"bottom", "right", "top", "left"}) do
    local b = SOUL_CENTER_WIND[pos]
    self.centerWind[pos] = Theme.Label(view, "", "BOLD", 17, Theme.C.cream, b[1], b[2], b[3], b[4], "CENTER", "MIDDLE")
    local c = SOUL_CENTER_SCORE[pos]
    self.centerScore[pos] = Theme.Label(view, "", "BOLD", c[5], Theme.C.gold, c[1], c[2], c[3], c[4], "CENTER", "MIDDLE")
  end
  -- Left/right scores are pre-rotated digit textures rather than FontStrings:
  -- WoW FontStrings cannot be rotated reliably, and newline-stacked digits
  -- were clipped to the first glyph in the live client.  Each glyph below is
  -- the same bold RiichiSans digit turned 90 degrees clockwise; stacking the
  -- cells top-to-bottom makes the full number read from top to bottom.
  self.centerScoreDigits = { left = {}, right = {} }
  for _, pos in ipairs({ "left", "right" }) do
    self.centerScore[pos]:SetText("")
    self.centerScore[pos]:Hide()
    for i = 1, SOUL_SCORE_DIGIT_MAX do
      local tex = view:CreateTexture(nil, "ARTWORK")
      tex:SetSize(SOUL_SCORE_DIGIT_W, SOUL_SCORE_DIGIT_H)
      tex:Hide()
      self.centerScoreDigits[pos][i] = tex
    end
  end
  self.roundLabel = Theme.Label(view, "", "BOLD", 20, Theme.C.goldBright, 464, 314, 96, 28, "CENTER", "MIDDLE")
  self.wallLabel = Theme.Label(view, "", "REGULAR", 12, Theme.C.cream, 464, 342, 96, 18, "CENTER", "MIDDLE")
  self.centerMeta = Theme.Label(view, "", "REGULAR", 9, Theme.C.muted, 462, 362, 100, 16, "CENTER", "MIDDLE")

  -- Top-left dora panel counters (the stick icons are static; counts update).
  Theme.Tex(view, "ARTWORK", "riichi_100.tga", 28, 136, 44, 11, 0.98)
  Theme.Tex(view, "ARTWORK", "riichi_1000.tga", 136, 136, 44, 11, 0.98)
  self.honbaLabel = Theme.Label(view, "×0", "BOLD", 13, Theme.C.cream, 74, 130, 44, 20, "LEFT", "MIDDLE")
  self.sticksLabel = Theme.Label(view, "×0", "BOLD", 13, Theme.C.cream, 182, 130, 44, 20, "LEFT", "MIDDLE")

  -- Gold backlight behind a declared riichi stick so it reads immediately.
  self.riichiGlow = {}
  for pos, s in pairs(SOUL_RIICHI_SLOTS) do
    local g = Theme.Color(view, "ARTWORK", 1.0, 0.86, 0.42, 0.28, s.x - 2, s.y - 2, s.w + 4, s.h + 4)
    g:Hide()
    self.riichiGlow[pos] = g
  end

  -- Footer labels
  self.footerLeft = Theme.Label(view, "", "REGULAR", 11, Theme.C.muted, 20, 678, 700, 18, "LEFT", "MIDDLE")
  self.footerRight = Theme.Label(view, "", "REGULAR", 11, Theme.C.goldDim, 650, 678, 354, 18, "RIGHT", "MIDDLE")

  -- Prompt strip below the dock; all gameplay actions now live in the big dock above.
  local bar = CreateFrame("Frame", nil, view)
  bar:SetPoint("TOPLEFT", view, "TOPLEFT", 302, -563)
  bar:SetSize(420, 36)
  bar:SetFrameLevel(10)
  bar:EnableMouse(false)
  self.bar = bar
  self.prompt = Theme.Label(bar, "", "REGULAR", 13, Theme.C.cream, 0, 0, 420, 36, "CENTER", "MIDDLE")
  -- Remaining-time / turn-status card moved to the left side of the felt (large,
  -- bold, left aligned) so it is immediately noticeable; when the wide dock is
  -- open, the same large clock appears at the left end of that dock instead.
  self.hintBg = Theme.Color(view, "BACKGROUND", 0.015, 0.07, 0.06, 0.74, 14, 500, 374, 46)
  self.hintAccent = Theme.Color(view, "ARTWORK", 0.93, 0.80, 0.52, 0.62, 14, 500, 3, 46)
  self.hintLabel = Theme.Label(view, "", "BOLD", 24, Theme.C.goldBright, 24, 500, 352, 46, "LEFT", "MIDDLE")

  -- Large floating action dock in the blank lower-table felt above the hand.
  -- Both ordinary turn actions (自摸 / 立直 / 杠 / 取消立直) and claim choices
  -- (荣和 / 碰 / 杠 / 吃顺子 / 跳过) use this prominent area with big buttons.
  local dock = CreateFrame("Frame", nil, view)
  dock:SetPoint("TOPLEFT", view, "TOPLEFT", DOCK_X, -DOCK_Y)
  dock:SetSize(DOCK_W, DOCK_H)
  dock:SetFrameLevel(11)
  dock:EnableMouse(false)
  dock:Hide()
  self.dock = dock
  self.dockCompact = false
  self.dockBg = Theme.Tex(dock, "BACKGROUND", "action_dock.tga", 0, 0, DOCK_W, DOCK_H)
  self.dockTimerLabel = Theme.Label(dock, "", "BOLD", 24, Theme.C.goldBright, 14, 0, DOCK_TIMER_W, DOCK_H, "LEFT", "MIDDLE")
  self.dockTimerLabel:Hide()
  self.actionButtons = {}
  for i = 1, 8 do
    local b = Widgets.Button({
      parent = dock, x = 0, y = 12, w = 150, h = ACTION_BUTTON_H, text = "", style = "big_dark", size = 20, font = "BOLD",
      name = "RiichiTableActionButton" .. i,
      onClick = function(btn) if btn.fn then btn.fn(btn) end end,
    })
    b:Hide()
    self.actionButtons[i] = b
  end
  self.claimButtons = {}
  for i = 1, 8 do
    local b = Widgets.Button({
      parent = dock, x = 0, y = 11, w = 113, h = CLAIM_BUTTON_H, text = "", style = "big_green", size = 16, font = "BOLD",
      name = "RiichiTableClaimButton" .. i,
      onClick = function(btn) self:OnClaimOption(btn) end,
    })
    b.label:SetFont(Theme.FONTS.BOLD, 16, "")
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", b, "LEFT", 10, 0)
    b.label:SetWidth(32)
    b.label:SetJustifyH("LEFT")
    b.tiles = {}
    for t = 1, 4 do
      local dt = b:CreateTexture(nil, "ARTWORK")
      dt:SetTexture(Theme.MEDIA .. "tiles.tga")
      dt:SetTexCoord(0, 1, 0, 1)
      dt:SetSize(CLAIM_TILE_W, CLAIM_TILE_H)
      dt:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -17)
      dt:Hide()
      b.tiles[t] = dt
    end
    b.claimSpec = nil
    b:Hide()
    self.claimButtons[i] = b
  end

  -- Tenpai wait panel: shown in the lower-right compact blank-felt slot when
  -- it is not occupied by an action/claim dock. Wait tile faces are drawn into
  -- the tile pool above this compact-dock background. Hidden until needed.
  self.tenpaiBg = Theme.Tex(view, "BACKGROUND", "action_dock_compact.tga", DOCK_COMPACT_X, DOCK_COMPACT_Y, DOCK_COMPACT_W, DOCK_COMPACT_H)
  self.tenpaiTitle = Theme.Label(view, "听牌", "BOLD", 16, Theme.C.goldBright, 628, 477, 76, 18, "LEFT", "MIDDLE")
  self.tenpaiCount = Theme.Label(view, "", "REGULAR", 11, Theme.C.muted, 704, 477, 138, 18, "RIGHT", "MIDDLE")
  self.tenpaiBg:Hide(); self.tenpaiTitle:Hide(); self.tenpaiCount:Hide()
  self.tenpaiShown = false
  self.tenpaiWaits = {}

  self.pool = Widgets.TilePool(view, 6, 240)

  -- Online global pause/resume button (host only; refreshed every table
  -- refresh). Sits in the free top-right corner above the right nameplate.
  self.pauseBtn = Widgets.Button({
    parent = view, x = 906, y = 68, w = 92, h = 34, text = "暂停", style = "green", size = 15, font = "BOLD",
    name = "RiichiTablePauseButton",
    tip = "暂停对局",
    tipLines = { "仅房主可操作", "点击后所有玩家立即暂停行动与计时", "按钮会自动变为「恢复」" },
    onClick = function() self:OnPauseButton() end,
  })
  self.pauseBtn:SetFrameLevel(45)
  self.pauseBtn:Hide()

  -- Rich tenpai hover card. It is a mouse-transparent overlay above the table:
  -- each wait gets its actual tile face, followed by ron and tsumo han labels.
  local hoverCard = CreateFrame("Frame", nil, view)
  hoverCard:SetSize(300, 180)
  hoverCard:SetPoint("TOPLEFT", view, "TOPLEFT", 362, -260)
  hoverCard:SetFrameLevel(30)
  hoverCard:EnableMouse(false)
  hoverCard:Hide()
  self.hoverCard = hoverCard
  local hoverBg = hoverCard:CreateTexture(nil, "BACKGROUND")
  hoverBg:SetColorTexture(0.012, 0.061, 0.051, 0.975)
  hoverBg:SetAllPoints(hoverCard)
  self.hoverBg = hoverBg
  self.hoverBorder = {}
  for i = 1, 4 do
    local tex = hoverCard:CreateTexture(nil, "BORDER")
    tex:SetColorTexture(0.93, 0.80, 0.52, 0.72)
    self.hoverBorder[i] = tex
  end
  self.hoverTitle = Theme.Label(hoverCard, "", "BOLD", 16, Theme.C.goldBright, 16, 10, 290, 20, "LEFT", "MIDDLE")
  self.hoverCount = Theme.Label(hoverCard, "", "REGULAR", 12, Theme.C.muted, 16, 10, 120, 18, "RIGHT", "MIDDLE")
  self.hoverHint = Theme.Label(hoverCard, "", "REGULAR", 12, Theme.C.cream, 16, 10, 280, HOVER_CARD_LABEL_H, "LEFT", "MIDDLE")
  self.hoverNote = Theme.Label(hoverCard, "", "REGULAR", 12, Theme.C.gold, 16, 10, 280, HOVER_CARD_LABEL_H, "LEFT", "MIDDLE")
  self.hoverRonLabels = {}
  self.hoverTsumoLabels = {}
  for i = 1, HOVER_CARD_MAX_WAITS do
    local rl = Theme.Label(hoverCard, "", "BOLD", 12, Theme.C.goldBright, 0, 0, HOVER_CARD_ITEM_W, HOVER_CARD_LABEL_H, "CENTER", "MIDDLE")
    local tl = Theme.Label(hoverCard, "", "REGULAR", 12, Theme.C.cream, 0, 0, HOVER_CARD_ITEM_W, HOVER_CARD_LABEL_H, "CENTER", "MIDDLE")
    rl:Hide(); tl:Hide()
    self.hoverRonLabels[i] = rl
    self.hoverTsumoLabels[i] = tl
  end
  self.hoverPool = Widgets.TilePool(hoverCard, 40, HOVER_CARD_MAX_WAITS)
  self.hoverPreview = nil

  self.riichiMode = false
  self.timerKey = nil
  self.timerSeenAt = nil
  self.timerActive = false
  self.timerKind = nil
  self.tickKey = nil; self.tickStage = 0
  self.hintBase = ""
  self.seatByPos = {}
  self.view:Hide()
  return self
end

function Table:Show()
  if self.view then self.view:Show() end
end

function Table:Hide()
  if self.view then self.view:Hide() end
  self.riichiMode = false
end

function Table:OnPauseButton()
  local ses = self.session
  if not ses or not ses.ToggleGamePause then return end
  local ok = ses:ToggleGamePause(self.app:Now())
  if not ok then return end
  self:Refresh()
end

function Table:ResetInteraction()
  self.riichiMode = false
  self.timerKey = nil
  self.timerSeenAt = nil
  self.timerActive = false
  self.timerKind = nil
  self.tickKey = nil; self.tickStage = 0
  if self.dock then self:LayoutDock(nil) end
end

function Table:OnActionButton(btn)
  if btn.actionSpec and btn.actionSpec.action then
    self.riichiMode = false
    self.session:RequestAction(btn.actionSpec.action)
    self:Refresh()
  end
end

local function setBadge(seatInfo, windChar, dealer)
  seatInfo.wind:SetText(windChar)
  if dealer then
    seatInfo.windTex:SetColorTexture(0.58, 0.22, 0.16, 0.96)
    seatInfo.wind:SetTextColor(1.0, 0.88, 0.62, 1)
  else
    seatInfo.windTex:SetColorTexture(0.07, 0.29, 0.25, 0.92)
    seatInfo.wind:SetTextColor(0.96, 0.92, 0.82, 1)
  end
end

function Table:IsSeatComputer(seat)
  local ses = self.session
  if not ses or not seat then return false end
  local room = ses.room
  if room and room.localPractice and seat ~= 1 then return true end
  if ses.IsBotSeat and ses:IsBotSeat(seat) then return true end
  if ses.autoSeats and ses.autoSeats[seat] then return true end
  return false
end

function Table:IsSeatHumanDecision(seat)
  return not self:IsSeatComputer(seat)
end

-- True when the seat is in riichi and this draw offers no tsumo/ankan choice:
-- the host immediately discards the drawn tile, so no countdown is shown or ticked.
function Table:IsForcedRiichiTsumogiri(seat)
  local ses = self.session
  local g = ses and ses.game
  if not g or not g.isForcedRiichiTsumogiri then return false end
  local ok, forced = pcall(g.isForcedRiichiTsumogiri, g, seat)
  return ok and forced == true
end

function Table:OnClaimOption(btn)
  local sp = btn and btn.claimSpec
  if not sp or not sp.action then return end
  self.riichiMode = false
  self.session:RequestAction(sp.action)
  self:Refresh()
end

local function bigButtonStyle(style)
  if style == "gold" then return "big_gold"
  elseif style == "red" then return "big_red"
  elseif style == "green" then return "big_green" end
  return "big_dark"
end

-- Switch the dock between the compact right-blank panel (250x84, 56px tall controls;
-- the countdown stays in the large left-side hint card) and the wide 1008x88 panel
-- (when many options need more room; its countdown sits at the left end of the dock).
function Table:SetDockMode(compact)
  self.dockCompact = compact and true or false
  if not self.dock then return end
  local x, y, w, h, bg
  if compact then
    x, y, w, h, bg = DOCK_COMPACT_X, DOCK_COMPACT_Y, DOCK_COMPACT_W, DOCK_COMPACT_H, "action_dock_compact.tga"
  else
    x, y, w, h, bg = DOCK_X, DOCK_Y, DOCK_W, DOCK_H, "action_dock.tga"
  end
  self.dock:ClearAllPoints()
  self.dock:SetPoint("TOPLEFT", self.view, "TOPLEFT", x, -y)
  self.dock:SetSize(w, h)
  self.dockBg:SetTexture(Theme.MEDIA .. bg)
  self.dockBg:ClearAllPoints()
  self.dockBg:SetPoint("TOPLEFT", self.dock, "TOPLEFT", 0, 0)
  self.dockBg:SetSize(w, h)
  local tl = self.dockTimerLabel
  tl:ClearAllPoints()
  if compact then
    tl:SetPoint("TOPLEFT", self.dock, "TOPLEFT", 14, -3)
    tl:SetSize(DOCK_TIMER_W, 20)
    tl:SetFont(Theme.FONTS.BOLD, 20, "")
  else
    tl:SetPoint("TOPLEFT", self.dock, "TOPLEFT", 14, 0)
    tl:SetSize(DOCK_TIMER_W, DOCK_H)
    tl:SetFont(Theme.FONTS.BOLD, 24, "")
  end
  tl:SetJustifyH("LEFT")
  tl:SetJustifyV("MIDDLE")
end

-- Hide every dock button and the dock itself.
function Table:LayoutDock()
  for i = 1, #self.actionButtons do self.actionButtons[i]:Hide() end
  for i = 1, #self.claimButtons do self.claimButtons[i]:Hide(); self.claimButtons[i].claimSpec = nil end
  if self.dock then self.dock:Hide() end
  if self.dockTimerLabel then self.dockTimerLabel:Hide() end
  return false
end

-- Ordinary turn actions (自摸 / 立直 / 取消立直 / 暗杠 / 加杠): big centred buttons.
function Table:LayoutDockActions(specs)
  local buttons = self.actionButtons
  local n = #specs
  if n == 0 then return self:LayoutDock() end
  for i = 1, #self.claimButtons do self.claimButtons[i]:Hide(); self.claimButtons[i].claimSpec = nil end
  local compact = false
  local fontSize, gap, widths, total = 20, 10, {}, 0
  -- Try the compact right-blank dock first (one button at 20px font, two at 18px).
  if n <= 2 then
    local tryFont = (n == 1) and 20 or 18
    local tryMin = (n == 1) and 136 or 115
    local tryGap = (n == 1) and 0 or 8
    local cw, ctotal = {}, 0
    for i = 1, n do
      local w = math.max(tryMin, 26 + Widgets.TextWidth(specs[i].text or "", tryFont))
      cw[i] = w; ctotal = ctotal + w
    end
    if ctotal + (n - 1) * tryGap <= DOCK_COMPACT_AVAIL then
      compact = true; fontSize = tryFont; gap = tryGap; widths = cw; total = ctotal
    end
  end
  local x, top, buttonH
  if compact then
    self:SetDockMode(true)
    top = 14; buttonH = COMPACT_BUTTON_H
    x = math.floor((DOCK_COMPACT_W - (total + (n - 1) * gap)) / 2)
  else
    self:SetDockMode(false)
    top = 12; buttonH = ACTION_BUTTON_H
    local timerReserve = self.timerActive and (DOCK_TIMER_W + 14) or 8
    local avail = DOCK_W - 24 - timerReserve
    -- Keep buttons as large as possible; step down font/size only when many actions exist.
    local presets = { { 20, 140, 10 }, { 18, 118, 9 }, { 16, 102, 8 }, { 15, 94, 6 } }
    local presetGap
    for _, preset in ipairs(presets) do
      fontSize, presetGap = preset[1], preset[3]
      widths, total = {}, 0
      for i = 1, n do
        local sp = specs[i]
        local w = math.max(preset[2], 26 + Widgets.TextWidth(sp.text or "", fontSize))
        widths[i] = w; total = total + w
      end
      gap = presetGap
      if total + (n - 1) * gap <= avail then break end
    end
    if total + (n - 1) * gap > avail then
      gap = math.max(2, math.floor((avail - total) / math.max(1, n - 1)))
    end
    x = 12 + (self.timerActive and (DOCK_TIMER_W + 14) or 0) + math.max(0, math.floor((avail - (total + (n - 1) * gap)) / 2))
  end
  for i = 1, n do
    local btn = buttons[i]
    local sp = specs[i]
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", self.dock, "TOPLEFT", x, -top)
    btn:SetSize(widths[i], buttonH)
    btn.label:SetFont(Theme.FONTS.BOLD, fontSize, "")
    btn.label:SetWidth(widths[i] - 14)
    btn.actionSpec = sp
    if sp.fn then
      btn.fn = sp.fn
    else
      btn.fn = function()
        if not sp.action then return end
        self.riichiMode = false
        self.session:RequestAction(sp.action)
        self:Refresh()
      end
    end
    Widgets.SetButton(btn, sp.text, sp.enabled ~= false, bigButtonStyle(sp.style))
    btn:Show()
    x = x + widths[i] + gap
  end
  for i = n + 1, #buttons do buttons[i]:Hide() end
  self.dock:Show()
  if self.timerActive and not compact then self.dockTimerLabel:Show() else self.dockTimerLabel:Hide() end
  return true
end

-- Claim choices (荣和 / 碰 / 杠 / each chi sequence / 跳过): big cards with actual
-- tile faces (24x32) in the same dock.
function Table:LayoutDockClaims(options)
  local buttons = self.claimButtons
  if not buttons then return false end
  if not options or #options == 0 then return self:LayoutDock() end
  for i = 1, #self.actionButtons do self.actionButtons[i]:Hide() end
  local n = #options
  local gap = 6
  local widths, total = {}, 0
  for i = 1, n do
    local opt = options[i]
    local labelW = Widgets.TextWidth(opt.text or "", 16)
    local cells = opt.cells or {}
    local cellsW = #cells > 0 and (#cells * CLAIM_TILE_STEP - (CLAIM_TILE_STEP - CLAIM_TILE_W)) or 0
    local w = 10 + labelW + (#cells > 0 and (5 + cellsW) or 0) + 10
    if #cells > 0 then w = math.max(w, 86) else w = math.max(w, 94) end
    widths[i] = w; total = total + w
  end
  local compact = n <= 2 and (total + (n - 1) * gap) <= DOCK_COMPACT_AVAIL
  local x, top, buttonH, tileTop
  if compact then
    self:SetDockMode(true)
    top = 14; buttonH = COMPACT_BUTTON_H; tileTop = 12
    x = math.floor((DOCK_COMPACT_W - (total + (n - 1) * gap)) / 2)
  else
    self:SetDockMode(false)
    top = 11; buttonH = CLAIM_BUTTON_H; tileTop = 17
    local timerReserve = self.timerActive and (DOCK_TIMER_W + 14) or 8
    local avail = DOCK_W - 24 - timerReserve
    if total + (n - 1) * gap > avail then
      gap = math.max(2, math.floor((avail - total) / math.max(1, n - 1)))
    end
    x = 12 + (self.timerActive and (DOCK_TIMER_W + 14) or 0) + math.max(0, math.floor((avail - (total + (n - 1) * gap)) / 2))
  end
  for i = 1, n do
    local opt = options[i]
    local btn = buttons[i]
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", self.dock, "TOPLEFT", x, -top)
    btn:SetSize(widths[i], buttonH)
    local labelW = Widgets.TextWidth(opt.text or "", 16)
    btn.label:SetFont(Theme.FONTS.BOLD, 16, "")
    btn.label:ClearAllPoints()
    btn.label:SetPoint("LEFT", btn, "LEFT", 10, 0)
    btn.label:SetWidth(math.max(20, labelW + 2))
    btn.claimSpec = opt
    btn.tip = opt.tipTitle or opt.text
    btn.tipLines = opt.tipLines
    local cells = opt.cells or {}
    for t = 1, 4 do
      local tex = btn.tiles[t]
      if cells[t] then
        local u0, u1, v0, v1 = Theme.Coords(cells[t])
        tex:SetTexCoord(u0, u1, v0, v1)
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", btn, "TOPLEFT", 10 + labelW + 5 + (t - 1) * CLAIM_TILE_STEP, -tileTop)
        tex:Show()
      else
        tex:Hide()
      end
    end
    Widgets.SetButton(btn, opt.text, true, bigButtonStyle(opt.style))
    btn:Show()
    x = x + widths[i] + gap
  end
  for i = n + 1, #buttons do buttons[i]:Hide(); buttons[i].claimSpec = nil end
  self.dock:Show()
  if self.timerActive and not compact then self.dockTimerLabel:Show() else self.dockTimerLabel:Hide() end
  return true
end

function Table:SeatSubText(st, seat, absolute)
  local ses = self.session
  local room = ses.room
  local parts = {}
  if (room.localPractice and seat ~= 1) or (ses.IsBotSeat and ses:IsBotSeat(seat)) then parts[#parts + 1] = "电脑"
  elseif ses.autoSeats and ses.autoSeats[seat] then parts[#parts + 1] = "托管" end
  if (st.riichi[seat] or 0) > 0 then parts[#parts + 1] = st.riichi[seat] == 2 and "两立直" or "立直" end
  if st.phase == "discard" and st.turnSeat == seat and not (self.session and self.session.IsGamePaused and self.session:IsGamePaused()) then parts[#parts + 1] = "行动中" end
  -- Never label other seats as "响应中": knowing somebody is considering a call
  -- would leak hand information. Only the public discarder is marked.
  if st.phase == "claim" and st.pending and st.pending.from == seat then parts[#parts + 1] = "出牌" end
  if st.dealerSeat == seat then parts[#parts + 1] = "庄" end
  if not room.localPractice and room.hostId == room.members[seat] then parts[#parts + 1] = "房主" end
  return table.concat(parts, " · ")
end

-- Opponents' concealed hands and exposed melds.
--
-- Top/opposite: one upright horizontal row of backs. Melds get their own
-- horizontal row underneath (toward the top player's river), centred beneath
-- the hand row and never wrapped back into the hand line.
-- Left/right neighbours: a single vertical line (one row from that player's
-- seat) of sideways backs using the same river atlas/bank as their rivers.
-- Their melds sit in a sideways column on the river/centre side of the hand,
-- also in one line, with compact sizes only when many kan tiles need to fit.
function Table:DrawMiniTiles(st, seat, pos, aka, pool, doraTypes)
  local function addBack(x, y, w, h, rot)
    pool:Add({
      cell = Theme.CELL_BACK, x = x, y = y, w = w, h = h, riverRot = rot,
      tipTitle = "手牌", tipLines = { "对手的暗牌" },
    })
  end
  local function addMeld(id, m, x, y, w, h, rot)
    local badge, isTypeDora, isAka = doraMark(id, aka, doraTypes)
    local lines = { "副露 · " .. (MELD_LABEL[m.kind] or "鸣牌") }
    local dtip = doraTip(isTypeDora, isAka)
    if dtip then lines[#lines + 1] = dtip end
    local hopt = hoverOpts(Hand.typeOf(id), self.hoverType)
    pool:Add({
      cell = Theme.CellForTile(id, aka, false), x = x, y = y, w = w, h = h, riverRot = rot,
      dora = badge, dim = hopt.dim, tint = hopt.tint,
      tipTitle = Hand.tileName(id, aka), tipLines = lines,
    })
  end
  local melds = st.melds[seat] or {}
  local backs = #st.hands[seat]
  local meldTiles = 0
  for mi = 1, #melds do meldTiles = meldTiles + #melds[mi].tiles end

  if pos == "top" then
    local hx, hy, mw, mh, step = 452, 71, 20, 27, 21
    local rightLimit = 724
    if backs > 1 then
      step = math.max(18, math.min(step, math.floor((rightLimit - hx - mw) / (backs - 1))))
    end
    for i = 1, backs do addBack(hx + (i - 1) * step, hy, mw, mh) end
    if meldTiles > 0 then
      local gap, mmw, mmh = 4, 20, 27
      local avail = rightLimit - hx
      local total = meldTiles * mmw + gap * (#melds - 1)
      if total > avail then
        local scale = avail / total
        mmw = math.max(12, math.floor(20 * scale))
        mmh = math.max(16, math.floor(27 * scale))
        gap = 3
        total = meldTiles * mmw + gap * (#melds - 1)
        while total > avail and mmw > 12 do
          mmw = mmw - 1; mmh = math.max(14, math.floor(mmw * 27 / 20))
          total = meldTiles * mmw + gap * (#melds - 1)
        end
      end
      local handRight = backs > 0 and (hx + (backs - 1) * step + mw) or hx
      local mx = math.floor((hx + handRight) / 2 - total / 2)
      mx = math.max(hx, math.min(rightLimit - total, mx))
      local my = 102
      for mi = 1, #melds do
        local m = melds[mi]
        for ti = 1, #m.tiles do
          addMeld(m.tiles[ti], m, mx, my, mmw, mmh)
          mx = mx + mmw
        end
        if mi < #melds then mx = mx + gap end
      end
    end
    return
  end

  local rot = pos == "left" and "cw" or "ccw"
  local availH = 226
  local hpitch = backs > 0 and math.min(17, math.floor(availH / backs)) or 17
  local hh = math.min(20, hpitch + 3)
  local hw = math.max(18, math.floor(hh * 27 / 20))
  local hx = pos == "left" and 30 or (1024 - 30 - hw)
  local hy = 242
  for i = 1, backs do addBack(hx, hy + (i - 1) * hpitch, hw, hh, rot) end
  if meldTiles > 0 then
    local gap = 3
    local mpitch = math.min(17, math.floor((availH - gap * (#melds - 1) - 3) / math.max(1, meldTiles)))
    mpitch = math.max(1, mpitch)
    local mmh = math.min(20, mpitch + 3)
    local mmw = math.max(16, math.floor(mmh * 27 / 20))
    local total = (meldTiles - 1) * mpitch + gap * (#melds - 1) + mmh
    local handExtent = backs > 0 and ((backs - 1) * hpitch + hh) or 0
    local my = math.floor(hy + handExtent / 2 - total / 2)
    my = math.max(hy, math.min(468 - total, my))
    local mx = pos == "left" and (hx + hw + 8) or (hx - mmw - 8)
    for mi = 1, #melds do
      local m = melds[mi]
      for ti = 1, #m.tiles do
        addMeld(m.tiles[ti], m, mx, my, mmw, mmh, rot)
        my = my + mpitch
      end
      if mi < #melds then my = my + gap end
    end
  end
end

function Table:Refresh()
  local ses = self.session
  local st = ses.game and ses.game.state
  local room = ses.room
  if not st or not room then return end
  local mySeat = ses.mySeat
  local base = mySeat or 1
  local posSeat = { bottom = base, right = relSeat(base, 1), top = relSeat(base, 2), left = relSeat(base, 3) }
  self.seatByPos = posSeat
  local paused = ses.IsGamePaused and ses:IsGamePaused() or false
  if paused then self.riichiMode = false end
  -- Validate a retained hover target against our current concealed hand; clear
  -- stale highlights when the tile was discarded, the hand ended or we left.
  local hoverType = self.hoverType
  if hoverType then
    local present = false
    if mySeat and st.hands and st.hands[mySeat] then
      for _, id in ipairs(st.hands[mySeat]) do
        if Hand.typeOf(id) == hoverType then present = true; break end
      end
    end
    if not present then self.hoverType = nil; hoverType = nil end
  end
  local aka = st.rules.aka
  local doraTypes = buildDoraTypes(st.doraIndicators)
  local pool = self.pool
  pool:Begin()

  -- Host-only online pause button: 暂停 -> 恢复, hidden for guests, local
  -- practice, lobby and the result/hand-end phases (the result modal covers
  -- the table there).
  if self.pauseBtn then
    local canPause = ses.CanToggleGamePause and ses:CanToggleGamePause() or false
    if canPause then
      Widgets.SetButton(self.pauseBtn, paused and "恢复" or "暂停", true, paused and "gold" or "green")
      self.pauseBtn.tip = paused and "恢复对局" or "暂停对局"
      if paused then
        self.pauseBtn.tipLines = { "仅房主可操作", "点击后所有玩家继续对局并恢复计时", "按钮会自动变回「暂停」" }
      else
        self.pauseBtn.tipLines = { "仅房主可操作", "点击后所有玩家立即暂停行动与计时", "按钮会自动变为「恢复」" }
      end
      self.pauseBtn:Show()
    else
      self.pauseBtn:Hide()
    end
  end

  -- Centre console: round / remaining wall / honba & riichi counters, with the
  -- four seat winds and scores filled in the supplied table-art slots below.
  self.roundLabel:SetText(roundName(st))
  self.wallLabel:SetText("余牌 " .. tostring(#st.liveWall))
  self.centerMeta:SetText("本场 " .. tostring(st.honba) .. " · 供托 " .. tostring(st.riichiSticks))
  self.honbaLabel:SetText("×" .. tostring(st.honba))
  self.sticksLabel:SetText("×" .. tostring(st.riichiSticks))

  -- Player nameplates (winds/scores live in the centre console now).
  for _, pos in ipairs({ "top", "left", "right", "bottom" }) do
    local seat = posSeat[pos]
    local info = self.pos[pos]
    local windIdx = (seat - st.dealerSeat) % 4 + 1
    info.name:SetText(ses:GetSeatDisplayName(seat))
    info.sub:SetText(self:SeatSubText(st, seat, true))
    local cw = self.centerWind[pos]
    cw:SetText(NS.WINDS[windIdx])
    local activeSeat = (not paused and st.phase == "discard" and st.turnSeat == seat)
    if windIdx == 1 then
      cw:SetTextColor(1.0, 0.42, 0.34, 1)
    elseif activeSeat then
      cw:SetTextColor(1.0, 0.90, 0.52, 1)
    else
      cw:SetTextColor(0.58, 0.86, 0.82, 1)
    end
    local score = st.scores[seat] or 0
    local cs = self.centerScore[pos]
    local num = tostring(score)
    local color
    if score < 0 then color = Theme.C.red
    elseif activeSeat then color = Theme.C.goldBright
    else color = Theme.C.cream end
    if pos == "left" or pos == "right" then
      -- Whole score rotated 90 degrees clockwise: each digit texture reads
      -- from top to bottom, centred vertically/horizontally inside its slot.
      local box = SOUL_CENTER_SCORE[pos]
      local digits = self.centerScoreDigits[pos]
      local total = #num * SOUL_SCORE_DIGIT_STEP
      local dx = box[1] + math.floor((box[3] - SOUL_SCORE_DIGIT_W) / 2)
      local dy = box[2] + math.floor((box[4] - total) / 2)
      for i = 1, SOUL_SCORE_DIGIT_MAX do
        local tex = digits[i]
        local ch = num:sub(i, i)
        if i <= #num and Theme.IsScoreDigitChar(ch) then
          Theme.SetScoreDigitTexture(tex, ch)
          tex:ClearAllPoints()
          tex:SetPoint("TOPLEFT", self.view, "TOPLEFT", dx, -(dy + (i - 1) * SOUL_SCORE_DIGIT_STEP))
          tex:SetSize(SOUL_SCORE_DIGIT_W, SOUL_SCORE_DIGIT_H)
          tex:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
          tex:Show()
        else
          tex:Hide()
        end
      end
      cs:SetText("")
    else
      cs:SetText(num)
      cs:SetTextColor(color[1], color[2], color[3], color[4] or 1)
    end
    if pos ~= "bottom" then self:DrawMiniTiles(st, seat, pos, aka, pool, doraTypes) end
  end

  -- Top-left dora indicator panel: real visible indicators fill the first
  -- slots; unused kan-dora slots show the orange tile-back art from the theme.
  local dora = st.doraIndicators or {}
  local dn = math.min(#dora, SOUL_DORA.count)
  for slot = 1, SOUL_DORA.count do
    local dx = SOUL_DORA.x + (slot - 1) * (SOUL_DORA.w + SOUL_DORA.gap)
    if slot <= dn then
      local id = dora[slot]
      local typ = Hand.typeOf(id)
      pool:Add({
        cell = Theme.CellForTile(id, aka, false), x = dx, y = SOUL_DORA.y, w = SOUL_DORA.w, h = SOUL_DORA.h,
        tipTitle = "宝牌指示牌 · " .. Hand.tileName(id, aka),
        tipLines = { "宝牌为 " .. TILES[NS.DORA_NEXT[typ]].name .. "；每张加 1 番（里宝牌仅立直和牌时翻开）" },
      })
    else
      pool:Add({
        file = "dora_slot.tga", x = dx, y = SOUL_DORA.y, w = SOUL_DORA.w, h = SOUL_DORA.h,
        tipTitle = "宝牌指示牌（未翻开）",
        tipLines = { "杠后依次翻开；当前显示的宝牌指示牌已计算入宝牌。" },
      })
    end
  end

  -- Rivers
  local function drawRiver(seat, cfg)
    local list, col = {}, 0
    local entries = st.discards[seat] or {}
    for i = 1, #entries do if not entries[i].called then list[#list + 1] = entries[i] end end
    for i = 1, math.min(#list, cfg.max) do
      local e = list[i]
      local idx = i - 1
      local x, y, w, h, rot
      if cfg.kind == "h" then
        local perRow = cfg.perRow or 7
        local c, r = idx % perRow, math.floor(idx / perRow)
        x = cfg.x0 + c * (cfg.dx or 29)
        y = cfg.y0 + r * cfg.dy
        w, h = cfg.w or RIVER_W, cfg.h or RIVER_H
      else
        -- Sideways side rivers (left / right neighbours): landscape tiles rotated
        -- 90 degrees toward that neighbour's seat (left neighbour clockwise, right
        -- neighbour counter-clockwise), in two columns of six. Inner (center-side)
        -- column first, then the outer column. The right neighbour reads bottom-up
        -- on screen (= their own left-to-right); the left neighbour reads top-down
        -- on screen (= their own left-to-right), with a partial outer column aligned
        -- to that same starting edge.
        local c, r = math.floor(idx / 6), idx % 6
        if not cfg.fromTop then r = 5 - r end
        x = cfg.x0 + c * cfg.dx
        y = cfg.y0 + r * cfg.dy
        w, h = RIVER_H, RIVER_W
        rot = cfg.rot
      end
      local badge, isTypeDora, isAka = doraMark(e.tile, aka, doraTypes)
      local sideways = e.riichi == true or e.riichiCarry == true
      local drawX, drawY, drawW, drawH, drawRot = x, y, w, h, rot
      local lines
      if e.riichi then lines = { "立直宣言牌" }
      elseif e.riichiCarry then lines = { "立直宣言牌（被鸣后的下一张，横摆）" }
      else lines = { "牌河弃牌" } end
      if sideways then
        if cfg.kind == "h" then
          -- Bottom/top normal river tiles are upright portrait (22x30); the
          -- riichi tile turns sideways to 28x21 landscape (cw bottom, ccw top).
          drawW, drawH = 28, 21
          drawX = x + math.floor((w - drawW) / 2)
          drawY = y + math.floor((h - drawH) / 2)
          drawRot = cfg.riichiBank or "cw"
        else
          -- Left/right normal river tiles are already sideways 37x28; their
          -- riichi tile turns to an upright portrait tile 28x37 instead.
          drawW, drawH = 28, 37
          drawX = x + math.floor((w - drawW) / 2)
          drawY = y + math.floor((h - drawH) / 2)
          drawRot = nil
        end
      end
      local dtip = doraTip(isTypeDora, isAka)
      if dtip then lines[#lines + 1] = dtip end
      local hopt = hoverOpts(Hand.typeOf(e.tile), hoverType)
      pool:Add({
        cell = Theme.CellForTile(e.tile, aka, false), x = drawX, y = drawY, w = drawW, h = drawH, riverRot = drawRot,
        mark = (e.riichi or e.riichiCarry or e.mark) or false,
        dora = badge, dim = hopt.dim, tint = hopt.tint,
        tipTitle = Hand.tileName(e.tile, aka),
        tipLines = lines,
        meta = { kind = "river", seat = seat, sideways = sideways, riichiDecl = e.riichi == true, riichiCarry = e.riichiCarry == true },
      })
      col = col + 1
    end
  end
  -- Rivers around the Soul-style centre console from the supplied table art.
  -- Top/bottom use 8-per-row compact 22x30 tiles (3 rows = 24 discards), kept
  -- clear of the 28px-high riichi-stick slots just outside the console.
  -- Sideways neighbours keep 37x28 landscape tiles in up to four columns of
  -- six, now starting outside the stick slots (left x350.., right x638..).
  drawRiver(posSeat.top, SOUL_RIVER.top)
  drawRiver(posSeat.bottom, SOUL_RIVER.bottom)
  drawRiver(posSeat.left, SOUL_RIVER.left)
  drawRiver(posSeat.right, SOUL_RIVER.right)

  -- Riichi sticks physically on the table: each active riichi declarer gets
  -- a 1000-point stick in its supplied slot (bottom/top/left/right), with a
  -- gold backlight. Leftover sticks carried from previous drawn hands are
  -- stacked in the bottom slot so the visible count matches st.riichiSticks.
  local activeRiichi = 0
  local function addStick(pos, seat, dy, extraNo)
    local slot = SOUL_RIICHI_SLOTS[pos]
    local w, h = slot.vertical and 12 or 52, slot.vertical and 52 or 12
    local x = math.floor(slot.x + (slot.w - w) / 2)
    local y = math.floor(slot.y + (slot.h - h) / 2) + (dy or 0)
    local lines
    if extraNo then
      lines = { "此前留下、尚未被领取的供托立直棒（1000 点）。", "和牌者收取全部供托；荒牌流局时留在牌桌上。" }
    else
      lines = { "立直宣言者供托在牌桌上的 1000 点立直棒。", "和牌者收取全部供托；荒牌流局时留在牌桌上。" }
    end
    pool:Add({
      file = slot.vertical and "riichi_1000_v.tga" or "riichi_1000.tga",
      x = x, y = y, w = w, h = h,
      tipTitle = "立直棒 · 1000 点", tipLines = lines,
      meta = { kind = "riichi_stick", seat = seat, pos = pos, extra = extraNo or false },
    })
  end
  for _, pos in ipairs({ "bottom", "right", "top", "left" }) do
    local seat = posSeat[pos]
    if (st.riichi[seat] or 0) > 0 then
      activeRiichi = activeRiichi + 1
      addStick(pos, seat, 0, nil)
    end
  end
  local carried = math.max(0, (st.riichiSticks or 0) - activeRiichi)
  local carriedShown = math.min(carried, 4)
  for k = 1, carriedShown do addStick("bottom", nil, 2 + (k - 1) * 2, k) end
  self.riichiStickCount = activeRiichi + carried
  for pos, g in pairs(self.riichiGlow) do
    local seat = posSeat[pos]
    g:SetShown(((st.riichi[seat] or 0) > 0) or (pos == "bottom" and carried > 0))
  end

  -- Interaction state
  local allowed = (not paused and mySeat) and ses.game:getActions(mySeat) or {}
  local discardSet, riichiSet, riichiList, tsumoAction, kyuushuAction, ankanList, kakanList = {}, {}, {}, nil, nil, {}, {}
  local claimActions, hasPass = {}, false
  for i = 1, #allowed do
    local a = allowed[i]
    if a.type == "discard" then discardSet[a.tile] = a
    elseif a.type == "riichi" then riichiSet[a.tile] = a; riichiList[#riichiList + 1] = a
    elseif a.type == "tsumo" then tsumoAction = a
    elseif a.type == "kyuushu" then kyuushuAction = a
    elseif a.type == "ankan" then ankanList[#ankanList + 1] = a
    elseif a.type == "kakan" then kakanList[#kakanList + 1] = a
    elseif st.phase == "claim" and (a.type == "ron" or a.type == "pon" or a.type == "kan" or a.type == "chi" or a.type == "pass") then
      claimActions[#claimActions + 1] = a
      if a.type == "pass" then hasPass = true end
    end
  end
  if self.riichiMode and (st.phase ~= "discard" or st.turnSeat ~= mySeat or #riichiList == 0) then self.riichiMode = false end

  local specs = {}
  local hoverRichPreview = nil
  local promptText, hintBase = "", ""
  local now = self.app:Now()

  -- Hand tiles and own melds
  if mySeat and st.hands[mySeat] then
    local hand = Util.arrayCopy(st.hands[mySeat])
    local melds = st.melds[mySeat] or {}
    local drawnId = nil
    if st.phase == "discard" and st.turnSeat == mySeat and st.drawnTile then
      for i = 1, #hand do if hand[i] == st.drawnTile then table.remove(hand, i); drawnId = st.drawnTile; break end end
    end
    -- compute widths
    local meldCount = #melds
    local meldTotal = 0
    for i = 1, meldCount do
      meldTotal = meldTotal + #melds[i].tiles * MELD_STEP - (MELD_STEP - MELD_W)
      if i > 1 then meldTotal = meldTotal + 6 end
    end
    local handTotal = 0
    for i = 1, #hand do handTotal = handTotal + HAND_STEP end
    if drawnId then handTotal = handTotal + 12 + HAND_W end
    if #hand > 0 and not drawnId then handTotal = handTotal - (HAND_STEP - HAND_W) end
    local gap = (meldCount > 0 and handTotal > 0) and 16 or 0
    local total = meldTotal + gap + handTotal
    local cursor = math.floor(512 - total / 2)
    local handY = 601
    local meldY = 610
    -- melds
    for mi = 1, meldCount do
      local m = melds[mi]
      for ti = 1, #m.tiles do
        local id = m.tiles[ti]
        local badge, isTypeDora, isAka = doraMark(id, aka, doraTypes)
        local lines = { "副露 · " .. (MELD_LABEL[m.kind] or "鸣牌") }
        local dtip = doraTip(isTypeDora, isAka)
        if dtip then lines[#lines + 1] = dtip end
        local hopt = hoverOpts(Hand.typeOf(id), hoverType)
        pool:Add({
          cell = Theme.CellForTile(id, aka, false), x = cursor, y = meldY, w = MELD_W, h = MELD_H,
          dora = badge, dim = hopt.dim, tint = hopt.tint,
          tipTitle = Hand.tileName(id, aka), tipLines = lines,
        })
        cursor = cursor + MELD_STEP
      end
      cursor = cursor - (MELD_STEP - MELD_W) + 6
    end
    if meldCount > 0 then cursor = cursor - 6 + gap end
    -- hand
    local meldCountAll = #melds
    local function addHandTile(id, x, isDrawn)
      local canDiscard = discardSet[id] ~= nil and not self.riichiMode
      local canRiichi = riichiSet[id] ~= nil and self.riichiMode
      local clickable = canDiscard or canRiichi
      local action = canRiichi and riichiSet[id] or discardSet[id]
      local lines = {}
      local myDiscardTurn = st.phase == "discard" and st.turnSeat == mySeat
      local tileType = Hand.typeOf(id)
      local hovered = self.hoverType == tileType
      local waitInfo = nil
      -- Wait/han scoring is only needed for the tile currently under the mouse
      -- (hovering sets hoverType and refreshes this tile's tooltip data), keeping
      -- normal table refreshes cheap.
      if hovered and myDiscardTurn and (canDiscard or (self.riichiMode and canRiichi)) and ses.game.getDiscardWaitInfo then
        waitInfo = ses.game:getDiscardWaitInfo(mySeat, id)
      end
      local richWait = nil
      if waitInfo and #waitInfo.waits > 0 then
        richWait = true
        hoverRichPreview = {
          info = waitInfo, tileId = id, tileName = Hand.tileName(id, aka),
          riichiMode = self.riichiMode, riichiSet = riichiSet[id] ~= nil,
          riichiBonus = ((not st.anyCall) and (not st.hasDiscarded[mySeat])) and 2 or 1,
          alreadyRiichi = (st.riichi[mySeat] or 0) > 0,
        }
      end
      local function appendWaitHints(info)
        if not info or #info.waits == 0 then return false end
        lines[#lines + 1] = "打出后听：" .. Hand.waitsNames(info.waits, "、")
        local ronParts, tsumoParts = {}, {}
        for wi = 1, #info.waits do
          local nm = TILES[info.waits[wi]] and TILES[info.waits[wi]].name or "?"
          local re, te = info.ron[wi], info.tsumo[wi]
          ronParts[#ronParts + 1] = nm .. " " .. ((re and re.label) or "无役")
          tsumoParts[#tsumoParts + 1] = nm .. " " .. ((te and te.label) or "无役")
        end
        lines[#lines + 1] = "荣和番数：" .. table.concat(ronParts, "、")
        lines[#lines + 1] = "自摸番数：" .. table.concat(tsumoParts, "、")
        if riichiSet[id] then
          -- A first uncalled turn is double riichi (+2); otherwise riichi adds +1.
          local bonus = ((not st.anyCall) and (not st.hasDiscarded[mySeat])) and 2 or 1
          lines[#lines + 1] = "立直后各 +" .. bonus .. " 番（另计一发、里宝牌）"
        elseif (st.riichi[mySeat] or 0) > 0 then
          lines[#lines + 1] = "（以上未计里宝牌）"
        end
        return true
      end
      if self.riichiMode then
        if canRiichi then
          lines[#lines + 1] = "点击立直并打出此牌"
          appendWaitHints(waitInfo)
        else
          lines[#lines + 1] = "不能以此牌立直"
        end
      elseif canDiscard then
        lines[#lines + 1] = "点击打出"
        -- Show winning tiles and ron/tsumo han when this discard reaches tenpai.
        if myDiscardTurn then
          if not appendWaitHints(waitInfo) then
            -- Formal keishiki tenpai with no yaku on any wait cannot actually win:
            -- never label it 听牌; explain that the discard is yaku-less instead.
            if waitInfo and waitInfo.noYakuOnly then lines[#lines + 1] = "打出后无役，不能和牌"
            else lines[#lines + 1] = "打出后不听牌" end
          end
        end
      else
        lines[#lines + 1] = st.riichi[mySeat] > 0 and "立直中：仅能摸切刚摸到的牌" or "当前不能打出此牌"
      end
      if not self.riichiMode and riichiSet[id] and st.phase == "discard" and st.turnSeat == mySeat then lines[#lines + 1] = "可立直" end
      local badge, isTypeDora, isAka = doraMark(id, aka, doraTypes)
      local dtip = doraTip(isTypeDora, isAka)
      if dtip then lines[#lines + 1] = dtip end
      local onClick, onRight
      if clickable then
        onClick = function()
          if not action then return end
          if canRiichi then self.riichiMode = false end
          ses:RequestAction(action)
          self:Refresh()
        end
      end
      if self.riichiMode then
        onRight = function() self.riichiMode = false; self:Refresh() end
      end
      local hoverT = Hand.typeOf(id)
      local onEnter = function()
        if self.hoverType == hoverT then return end
        self.hoverType = hoverT
        self:Refresh()
      end
      local onLeave = function()
        if self.hoverType ~= hoverT then return end
        self.hoverType = nil
        self:Refresh()
      end
      pool:Add({
        cell = Theme.CellForTile(id, aka, false), x = x, y = handY, w = HAND_W, h = HAND_H,
        dora = badge,
        glow = canRiichi and self.riichiMode or false,
        dim = (self.riichiMode and not canRiichi) or false,
        alpha = (self.riichiMode and not canRiichi) and 0.55 or 1,
        tipTitle = Hand.tileName(id, aka), tipLines = lines,
        waitPreview = richWait,
        onClick = onClick, onRightClick = onRight,
        onEnter = onEnter, onLeave = onLeave,
        meta = action, tileId = id,
      })
    end
    for i = 1, #hand do
      addHandTile(hand[i], cursor, false)
      cursor = cursor + HAND_STEP
    end
    if drawnId then
      cursor = cursor + 12
      addHandTile(drawnId, cursor, true)
    end
  end

  -- Action bar and prompts
  local claimOptions = {}
  if paused then
    promptText = "对局已暂停"
    hintBase = ses:IsHost() and "已暂停 · 点击「恢复」继续对局" or "已暂停 · 等待房主恢复"
  elseif st.phase == "discard" and mySeat and st.turnSeat == mySeat then
    if tsumoAction then specs[#specs + 1] = { text = "自摸", style = "gold", action = tsumoAction } end
    if kyuushuAction then specs[#specs + 1] = { text = "九种九牌", style = "green", action = kyuushuAction } end
    if #riichiList > 0 then
      if not self.riichiMode then
        specs[#specs + 1] = { text = "立直", style = "green", fn = function() self.riichiMode = true; self.prompt:SetText("立直：点击发光的牌打出"); self:Refresh() end }
      else
        specs[#specs + 1] = { text = "取消立直", style = "dark", fn = function() self.riichiMode = false; self:Refresh() end }
      end
    end
    for i = 1, #ankanList do
      local a = ankanList[i]
      specs[#specs + 1] = { text = "暗杠 " .. TILES[a.tile].name, style = "green", action = a }
    end
    for i = 1, #kakanList do
      local a = kakanList[i]
      specs[#specs + 1] = { text = "加杠 " .. Hand.tileName(a.tile, aka), style = "green", action = a }
    end
    local inRiichi = (st.riichi[mySeat] or 0) > 0
    if self.riichiMode then promptText = "立直模式：点击发光的牌打出 · 右键取消"
    elseif inRiichi then
      if #specs > 0 then promptText = "立直中：暗杠或自摸请点按钮，超时自动摸切"
      else promptText = "立直中：自动摸切刚摸到的牌（无可暗杠/自摸）" end
    elseif #specs > 0 then promptText = "选择操作，或点击手牌打出"
    else promptText = "请选择一张手牌打出" end
    hintBase = self.riichiMode and "立直中" or (inRiichi and (#specs > 0 and "立直 · 超时自动摸切" or "立直 · 自动摸切") or "你的回合")
  elseif st.phase == "claim" then
    if #claimActions > 0 then
      local by = {}
      for i = 1, #claimActions do by[claimActions[i].type] = claimActions[i] end
      local p = st.pending
      local claimedTile = p and p.tile or 0
      local claimedTyp = Hand.typeOf(claimedTile)
      local claimedName = TILES[claimedTyp] and TILES[claimedTyp].name or "?"
      local claimedCell = Theme.CellForTile(claimedTile, aka, false)
      if by.ron then
        claimOptions[#claimOptions + 1] = {
          text = "荣和", style = "gold", action = by.ron, cells = { claimedCell },
          tipTitle = "荣和 · " .. claimedName,
          tipLines = { "点击荣和：" .. claimedName .. "（放铳者的弃牌）" },
        }
      end
      if by.pon then
        claimOptions[#claimOptions + 1] = {
          text = "碰", style = "green", action = by.pon, cells = { claimedCell, claimedCell, claimedCell },
          tipTitle = "碰 · " .. claimedName .. " ×3",
          tipLines = { "点击用手中两张 " .. claimedName .. " 碰出（三张同牌）" },
        }
      end
      if by.kan then
        claimOptions[#claimOptions + 1] = {
          text = "杠", style = "green", action = by.kan, cells = { claimedCell, claimedCell, claimedCell, claimedCell },
          tipTitle = "明杠 · " .. claimedName .. " ×4",
          tipLines = { "点击用手中三张 " .. claimedName .. " 开明杠（四张同牌）" },
        }
      end
      local chis = {}
      for i = 1, #claimActions do if claimActions[i].type == "chi" then chis[#chis + 1] = claimActions[i] end end
      table.sort(chis, function(a, b) return a.seq < b.seq end)
      local claimedSuit, claimedNum = Hand.suitOf(claimedTyp), Hand.numOf(claimedTyp)
      for i = 1, #chis do
        local a = chis[i]
        local cells, names = {}, {}
        for n = a.seq, a.seq + 2 do
          local typ = Hand.tileFrom(claimedSuit, n)
          cells[#cells + 1] = (n == claimedNum) and claimedCell or Theme.CellForType(typ, false, aka)
          names[#names + 1] = TILES[typ] and TILES[typ].name or "?"
        end
        claimOptions[#claimOptions + 1] = {
          text = "吃", style = "green", action = a, cells = cells,
          tipTitle = "吃 · " .. table.concat(names, " "),
          tipLines = { "点击选择此顺子：" .. table.concat(names, " ") .. "（含 " .. claimedName .. "）" },
        }
      end
      claimOptions[#claimOptions + 1] = {
        text = "跳过", style = "dark", action = { type = "pass" }, cells = {},
        tipTitle = "跳过 / 不鸣牌",
        tipLines = { "放弃本次吃、碰、杠、荣和" },
      }
      promptText = "可以鸣牌：请选择"
      hintBase = "请响应"
    else
      -- I have no pending call choice: show nothing at all. No waiting-for-other-
      -- players / bot text, no call clock and no dock; calls stay private.
      promptText = ""; hintBase = ""
    end
  elseif st.phase == "discardPause" then
    -- Host-timed 1-3 s pause after every discard: neutral state, nothing revealed.
    promptText = ""; hintBase = ""
  elseif st.phase == "discard" then
    promptText = "等待 " .. ses:GetSeatDisplayName(st.turnSeat) .. " 出牌…"
    if self:IsSeatComputer(st.turnSeat) then
      local bot = ses.IsBotSeat and ses:IsBotSeat(st.turnSeat) or false
      hintBase = bot and "电脑思考中" or "托管思考中"
    else
      hintBase = "等待出牌"
    end
  elseif st.phase == "handEnd" then
    promptText = ""; hintBase = "本局结束"
  elseif st.phase == "gameEnd" then
    promptText = ""; hintBase = "终局"
  else
    promptText = ""; hintBase = ""
  end
  if not mySeat and not paused then
    promptText = "观战中 · 仅显示公开信息"
    hintBase = "观战"
  end
  self.hintBase = hintBase

  -- Decision clock tracking uses the per-hand ThinkClock pool; see ObserveDecision.
  self:ObserveDecision(now)

  local hasClaimDock = #claimOptions > 0 and mySeat ~= nil
  if hasClaimDock then
    self:LayoutDockClaims(claimOptions)
  elseif #specs > 0 then
    self:LayoutDockActions(specs)
  else
    self:LayoutDock()
  end
  local showHint = not (self.dock:IsShown() and not self.dockCompact)
  self.hintLabel:SetShown(showHint)
  if self.hintBg then self.hintBg:SetShown(showHint) end
  if self.hintAccent then self.hintAccent:SetShown(showHint) end
  self.prompt:SetText(promptText)
  if promptText ~= "" then self.prompt:Show() else self.prompt:Hide() end

  -- Lower-right tenpai wait panel: only when no action/claim dock occupies the
  -- compact blank-felt slot. Wait tile faces are added to the pool above it.
  local tenpaiInfo
  if mySeat and st.phase ~= "handEnd" and st.phase ~= "gameEnd" and not self.dock:IsShown() then
    local ok, info = pcall(ses.game.getTenpaiInfo, ses.game, mySeat)
    if ok and info and #info.waits > 0 then tenpaiInfo = info end
  end
  local showTenpai = tenpaiInfo ~= nil
  if self.tenpaiBg then
    self.tenpaiBg:SetShown(showTenpai)
    self.tenpaiTitle:SetShown(showTenpai)
    self.tenpaiCount:SetShown(showTenpai)
  end
  if showTenpai then
    local waits = tenpaiInfo.waits
    local n = #waits
    self.tenpaiCount:SetText("可胡 " .. n .. " 种")
    local many = n > 8
    local titleY = many and 475 or 483
    self.tenpaiTitle:ClearAllPoints()
    self.tenpaiTitle:SetPoint("TOPLEFT", self.view, "TOPLEFT", 628, -titleY)
    self.tenpaiCount:ClearAllPoints()
    self.tenpaiCount:SetPoint("TOPLEFT", self.view, "TOPLEFT", 704, -titleY)
    local function addWaitTile(w, idx, x, y, tw, th)
      local nm = TILES[w] and TILES[w].name or "?"
      local lines = { "听牌张：胡此牌可和" }
      local re, te = tenpaiInfo.ron[idx], tenpaiInfo.tsumo[idx]
      if re or te then
        local note = (st.riichi[mySeat] or 0) > 0 and "，未计里宝牌" or ""
        lines[#lines + 1] = "荣和 " .. ((re and re.label) or "无役") .. " · 自摸 " .. ((te and te.label) or "无役") .. "（当前状态" .. note .. "）"
      end
      pool:Add({
        cell = Theme.CellForType(w, false, aka), x = x, y = y, w = tw, h = th,
        tipTitle = "听牌：" .. nm, tipLines = lines,
        meta = { kind = "tenpai_wait", tileType = w },
      })
    end
    if not many then
      local tw, th, gap = 24, 32, 3
      local totalW = n * tw + (n - 1) * gap
      local x0 = DOCK_COMPACT_X + math.floor((DOCK_COMPACT_W - totalW) / 2)
      local y = 510
      for i = 1, n do addWaitTile(waits[i], i, x0 + (i - 1) * (tw + gap), y, tw, th) end
    else
      local tw, th, gap = 20, 27, 3
      local first = math.ceil(n / 2)
      local rows = {
        { y = 496, start = 1, count = first },
        { y = 525, start = first + 1, count = n - first },
      }
      for _, row in ipairs(rows) do
        local totalW = row.count * tw + (row.count - 1) * gap
        local x0 = DOCK_COMPACT_X + math.floor((DOCK_COMPACT_W - totalW) / 2)
        for j = 0, row.count - 1 do
          local i = row.start + j
          addWaitTile(waits[i], i, x0 + j * (tw + gap), row.y, tw, th)
        end
      end
    end
    self.tenpaiShown = true
    self.tenpaiWaits = waits
  else
    self.tenpaiShown = false
    self.tenpaiWaits = {}
  end

  -- Footer
  self.footerLeft:SetText(mySeat and "左键出牌 · 立直模式右键取消 · 立直后自动摸切（暗杠/自摸手点）" or "观战模式 · 只显示公开牌河、副露与牌数")
  local ruleTag = st.rules.length == "tonpuusen" and "东风战" or "半庄战"
  if room.localPractice then
    self.footerRight:SetText("单机练习 · " .. ruleTag .. " · 最小化自动暂停，/mj 继续")
  else
    self.footerRight:SetText("房间 " .. room.roomId .. " · 房主 " .. ses:GetHostName() .. " · " .. ruleTag)
  end

  self:DrawHoverPreview(hoverRichPreview, st, aka)
  pool:Finish()
  self:UpdateClock(now)
end

function Table:DrawHoverPreview(preview, st, aka)
  local card = self.hoverCard
  if not card then return end
  self.hoverPool:Begin()
  if not preview or not preview.info or #(preview.info.waits or {}) == 0 then
    self.hoverPreview = nil
    self.hoverPool:Finish()
    card:Hide()
    return
  end
  local info = preview.info
  local waits = info.waits
  local n = #waits
  local cols = n <= 7 and n or math.ceil(n / 2)
  local rows = math.ceil(n / cols)
  local gridW = cols * HOVER_CARD_ITEM_W
  local cardW = math.max(300, gridW + 36)
  local gridTop = 40
  local gridH = (rows - 1) * HOVER_CARD_ROW_PITCH + HOVER_CARD_TILE_H + 36
  local hintY = gridTop + gridH + 6
  local note = nil
  if preview.riichiSet then
    note = "立直后各 +" .. tostring(preview.riichiBonus or 1) .. " 番（另计一发、里宝牌）"
  elseif preview.alreadyRiichi then
    note = "（以上未计里宝牌）"
  end
  local noteY = hintY + 17
  local cardH = note and (noteY + HOVER_CARD_LABEL_H + 12) or (hintY + HOVER_CARD_LABEL_H + 11)
  local x = math.floor((Theme.WIDTH - cardW) / 2)
  local y = 456 - cardH
  card:ClearAllPoints()
  card:SetPoint("TOPLEFT", self.view, "TOPLEFT", x, -y)
  card:SetSize(cardW, cardH)
  local top = self.hoverBorder[1]
  top:ClearAllPoints(); top:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0); top:SetSize(cardW, 2)
  local bottom = self.hoverBorder[2]
  bottom:ClearAllPoints(); bottom:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -(cardH - 2)); bottom:SetSize(cardW, 2)
  local left = self.hoverBorder[3]
  left:ClearAllPoints(); left:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -2); left:SetSize(2, cardH - 4)
  local right = self.hoverBorder[4]
  right:ClearAllPoints(); right:SetPoint("TOPLEFT", card, "TOPLEFT", cardW - 2, -2); right:SetSize(2, cardH - 4)

  local title = (preview.riichiMode and "立直并打出 " or "打出 ") .. (preview.tileName or "?") .. " 后听牌"
  hoverBox(self.hoverTitle, card, 16, 10, cardW - 140, 20)
  Theme.SetLabel(self.hoverTitle, title, Theme.C.goldBright)
  self.hoverCount:ClearAllPoints()
  self.hoverCount:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -11)
  self.hoverCount:SetSize(120, 18)
  self.hoverCount:SetJustifyH("RIGHT")
  Theme.SetLabel(self.hoverCount, "可胡 " .. tostring(n) .. " 种", Theme.C.muted)

  local hint
  if preview.riichiMode then
    hint = "点击立直并打出此牌"
  else
    hint = "点击打出此牌" .. (preview.riichiSet and " · 可立直" or "")
  end
  hoverBox(self.hoverHint, card, 16, hintY, cardW - 32, HOVER_CARD_LABEL_H)
  Theme.SetLabel(self.hoverHint, hint, Theme.C.cream)
  if note then
    hoverBox(self.hoverNote, card, 16, noteY, cardW - 32, HOVER_CARD_LABEL_H)
    Theme.SetLabel(self.hoverNote, note, Theme.C.gold)
    self.hoverNote:Show()
  else
    self.hoverNote:Hide()
  end

  local startX = math.floor((cardW - gridW) / 2)
  for i = 1, n do
    local col = (i - 1) % cols
    local row = math.floor((i - 1) / cols)
    local ix = startX + col * HOVER_CARD_ITEM_W
    local iy = gridTop + row * HOVER_CARD_ROW_PITCH
    local tx = ix + math.floor((HOVER_CARD_ITEM_W - HOVER_CARD_TILE_W) / 2)
    self.hoverPool:Add({
      cell = Theme.CellForType(waits[i], false, aka),
      x = tx, y = iy, w = HOVER_CARD_TILE_W, h = HOVER_CARD_TILE_H,
      meta = { kind = "hover_wait", waitType = waits[i], index = i },
    })
    local re, te = info.ron[i], info.tsumo[i]
    local rlabel = (re and re.label) or "无役"
    local tlabel = (te and te.label) or "无役"
    local rl, tl = self.hoverRonLabels[i], self.hoverTsumoLabels[i]
    hoverBox(rl, card, ix, iy + HOVER_CARD_TILE_H + 2, HOVER_CARD_ITEM_W, HOVER_CARD_LABEL_H)
    hoverBox(tl, card, ix, iy + HOVER_CARD_TILE_H + 17, HOVER_CARD_ITEM_W, HOVER_CARD_LABEL_H)
    rl:SetJustifyH("CENTER"); tl:SetJustifyH("CENTER")
    Theme.SetLabel(rl, "荣和 " .. rlabel, rlabel == "无役" and Theme.C.muted or Theme.C.goldBright)
    Theme.SetLabel(tl, "自摸 " .. tlabel, tlabel == "无役" and Theme.C.muted or Theme.C.cream)
    rl:Show(); tl:Show()
  end
  for i = n + 1, HOVER_CARD_MAX_WAITS do
    self.hoverRonLabels[i]:Hide()
    self.hoverTsumoLabels[i]:Hide()
  end
  self.hoverPool:Finish()
  card:Show()
  self.hoverPreview = preview
end

function Table:ResetThinkClock()
  self.thinkClock = ThinkClock.new(NS.SHORT_THINK_TIME, NS.LONG_THINK_TIME)
  self.timerKey = nil; self.timerSeenAt = nil; self.timerLongAtStart = nil
  self.timerActive = false; self.timerKind = nil; self.tickKey = nil; self.tickStage = 0
end

-- Local-practice pause/resume: shift this view's displayed decision anchors by
-- the hidden duration so resuming continues with the same remaining clock.
function Table:ShiftThinkClock(delta)
  delta = tonumber(delta) or 0
  if delta <= 0 then return end
  if self.timerSeenAt then self.timerSeenAt = self.timerSeenAt + delta end
  local clock = self.thinkClock
  if clock and clock.seats then
    for _, entry in pairs(clock.seats) do
      if entry.startedAt then entry.startedAt = entry.startedAt + delta end
      if entry.deadline then entry.deadline = entry.deadline + delta end
    end
  end
end

-- Lightweight clock tracking called every tick even while the window is hidden.
-- Each seat has a fresh 5 s short window per decision; only time beyond that is
-- charged to its 20 s long pool for the current hand. The pool carries across
-- that seat's turns and claim windows until the next deal (handSerial changes).
function Table:ObserveDecision(now)
  local ses = self.session
  if not ses or not ses.game or not ses.room then return end
  if ses.IsGamePaused and ses:IsGamePaused() then return end
  local st = ses.game.state
  local mySeat = ses.mySeat
  now = tonumber(now) or self.app:Now()
  local handKey = tostring(ses.gameId or "") .. ":" .. tostring(st.handSerial or 0)
  local active = {}
  if st.phase == "discard" and st.turnSeat and self:IsSeatHumanDecision(st.turnSeat) then
    local s = st.turnSeat
    if not self:IsForcedRiichiTsumogiri(s) then
      local ds = st.discards[s] or {}
      local key = "d:" .. tostring(st.handSerial or 0) .. ":" .. tostring(s) .. ":" .. tostring(#(st.liveWall or {})) .. ":" .. tostring(st.drawnTile or "-") .. ":" .. tostring(#ds)
      active[s] = { key = key, kind = "discard" }
    end
  elseif st.phase == "claim" and st.pending then
    local p = st.pending
    local key = "c:" .. tostring(st.claimSerial) .. ":" .. tostring(p.kind) .. ":" .. tostring(p.from) .. ":" .. tostring(p.tile)
    for i = 1, #(p.waiting or {}) do
      local s = p.waiting[i]
      if self:IsSeatHumanDecision(s) and p.actions and p.actions[s] and not (p.responses and p.responses[s]) then
        active[s] = { key = key, kind = "claim" }
      end
    end
  end
  local clock = self.thinkClock or ThinkClock.new(NS.SHORT_THINK_TIME, NS.LONG_THINK_TIME)
  self.thinkClock = clock
  local _, entries = clock:Update(handKey, active, now)
  -- Only the local player's own decision is shown and ticked. Other humans'
  -- discard/claim clocks are still tracked silently so their per-hand pools stay
  -- accurate, but never appear in the lower-left timer or make countdown sound.
  local disp
  if st.phase == "discard" and st.turnSeat == mySeat then
    disp = entries[mySeat]
  elseif st.phase == "claim" and mySeat then
    disp = entries[mySeat]
  end
  if disp then
    if self.timerKey ~= disp.key or not self.timerSeenAt then
      self.timerKey = disp.key
      self.timerSeenAt = disp.startedAt
      self.timerLongAtStart = disp.longAtStart
    end
    self.timerKind = disp.kind
    self.timerActive = true
  else
    self.timerKey = nil; self.timerSeenAt = nil; self.timerLongAtStart = nil
    self.timerKind = nil; self.timerActive = false
  end
end

-- Returns both the countdown text and its phase ("short" | "long" | "over").
-- Once this hand's 20 s long pool is spent, later decisions show only the short
-- window and report "短考 0.0s" / over when that expires.
function Table:ThinkClockText(now)
  if not self.timerActive or not self.timerSeenAt then return nil end
  local clock = self.thinkClock or ThinkClock.new(NS.SHORT_THINK_TIME, NS.LONG_THINK_TIME)
  local entry = { startedAt = self.timerSeenAt, longAtStart = self.timerLongAtStart or 0 }
  return clock:Read(entry, now)
end

function Table:UpdateClock(now)
  if not self.view or not self.view:IsShown() then return end
  local ses = self.session
  if ses and ses.IsGamePaused and ses:IsGamePaused() then
    self.hintLabel:SetText(self.hintBase ~= "" and self.hintBase or "对局已暂停")
    self.hintLabel:SetTextColor(Theme.C.goldBright[1], Theme.C.goldBright[2], Theme.C.goldBright[3], 1)
    if self.dockTimerLabel then self.dockTimerLabel:Hide() end
    return
  end
  local text, phase = self:ThinkClockText(now)
  local hint = self.hintBase or ""
  if text then hint = (hint ~= "" and (hint .. " · " .. text) or text) end
  local color = Theme.C.cream
  if phase == "long" then color = Theme.C.orange elseif phase == "over" then color = Theme.C.red end
  self.hintLabel:SetText(hint)
  self.hintLabel:SetTextColor(color[1], color[2], color[3], 1)
  local wideDock = self.dock and self.dock:IsShown() and not self.dockCompact
  if wideDock then
    if self.timerActive and text then
      self.dockTimerLabel:SetText(text)
      local c = Theme.C.goldBright
      if phase == "long" then c = Theme.C.orange elseif phase == "over" then c = Theme.C.red end
      self.dockTimerLabel:SetTextColor(c[1], c[2], c[3], 1)
      self.dockTimerLabel:Show()
    else
      self.dockTimerLabel:Hide()
    end
  elseif self.dockTimerLabel then
    self.dockTimerLabel:Hide()
  end
  self:UpdateCountdownTick(now)
end

-- One audible tick per second during the last 3 seconds before the local
-- player's own decision deadline. The stage is tied to the actual deadline
-- (short + remaining long pool), so there are exactly three ticks before
-- timeout when no action interrupts the countdown. Returns true if a tick played.
function Table:UpdateCountdownTick(now)
  if not self.timerActive or not self.timerSeenAt then
    self.tickKey = nil; self.tickStage = 0
    return false
  end
  if self.tickKey ~= self.timerKey then
    self.tickKey = self.timerKey; self.tickStage = 0
  end
  local clock = self.thinkClock or ThinkClock.new(NS.SHORT_THINK_TIME, NS.LONG_THINK_TIME)
  local short = tonumber(clock.short) or NS.SHORT_THINK_TIME
  local totalLong = tonumber(self.timerLongAtStart) or 0
  local deadline = self.timerSeenAt + short + totalLong
  now = tonumber(now) or self.app:Now()
  local remaining = deadline - now
  local window = NS.COUNTDOWN_TICK_WINDOW or 3.0
  if remaining <= 0 or remaining > window then return false end
  local stage = ThinkClock.TickStage and ThinkClock.TickStage(remaining, window) or 0
  if stage <= (self.tickStage or 0) then return false end
  self.tickStage = stage
  if self.app and self.app.PlayCountdownTick then self.app:PlayCountdownTick() end
  return true
end

return Table
