-- Riichi Table - palette, fonts, texture and label helpers
local addonName, NS = ...
local Hand = NS.Hand
local Theme = {}
NS.Theme = Theme

Theme.WIDTH = 1024
Theme.HEIGHT = 704
Theme.MEDIA = "Interface\\AddOns\\RiichiTable\\Media\\"
Theme.FONTS = {
  REGULAR = Theme.MEDIA .. "fonts\\RiichiSans-Regular.ttf",
  BOLD = Theme.MEDIA .. "fonts\\RiichiSans-Bold.ttf",
}

-- 8 x 5 atlas, 120 x 160 pixel cells inside a 1024 x 1024 texture.
-- 0..33 normal tiles, 34 tile back, 35..37 derived red fives (5m, 5p, 5s).
-- Keep these indices in sync with tools/import_user_assets.py build_atlas().
Theme.TILE_COLS = 8
Theme.TILE_ROWS = 5
Theme.TILE_PX_W = 120
Theme.TILE_PX_H = 160
Theme.ATLAS_SIZE = 1024
Theme.CELL_BACK = 34
Theme.CELL_RED = { [5] = 35, [14] = 36, [23] = 37 }

Theme.C = {
  gold = { 0.93, 0.80, 0.52, 1 },
  goldBright = { 1.00, 0.88, 0.60, 1 },
  goldDim = { 0.72, 0.60, 0.40, 1 },
  cream = { 0.96, 0.92, 0.82, 1 },
  white = { 1, 1, 1, 1 },
  muted = { 0.64, 0.70, 0.65, 1 },
  faint = { 0.45, 0.53, 0.50, 1 },
  red = { 0.93, 0.38, 0.34, 1 },
  green = { 0.48, 0.86, 0.62, 1 },
  teal = { 0.17, 0.58, 0.52, 1 },
  tealDark = { 0.05, 0.24, 0.22, 1 },
  ink = { 0.15, 0.10, 0.05, 1 },
  orange = { 0.95, 0.68, 0.36, 1 },
  dim = { 0.11, 0.18, 0.17, 1 },
}

function Theme.Coords(cell)
  local col = cell % Theme.TILE_COLS
  local row = math.floor(cell / Theme.TILE_COLS)
  local u0 = col * Theme.TILE_PX_W / Theme.ATLAS_SIZE
  local v0 = row * Theme.TILE_PX_H / Theme.ATLAS_SIZE
  return u0, u0 + Theme.TILE_PX_W / Theme.ATLAS_SIZE, v0, v0 + Theme.TILE_PX_H / Theme.ATLAS_SIZE
end

function Theme.SetTileTexture(tex, cell)
  tex:SetTexture(Theme.MEDIA .. "tiles.tga")
  local u0, u1, v0, v1 = Theme.Coords(cell)
  tex:SetTexCoord(u0, u1, v0, v1)
end

-- Sideways river atlas: 80x60 landscape cells derived from the upright atlas by
-- tools/build_river_atlas.py. Bank "cw" (x 0..479) rotates the face clockwise for
-- the left neighbour; bank "ccw" (x 512..991) rotates it counter-clockwise for the
-- right neighbour. 6 columns x 7 rows per bank inside a 1024x512 texture.
Theme.RIVER_ATLAS_W = 1024
Theme.RIVER_ATLAS_H = 512
Theme.RIVER_CELL_W = 80
Theme.RIVER_CELL_H = 60
Theme.RIVER_COLS = 6
Theme.RIVER_BANK_X = { cw = 0, ccw = 512 }

function Theme.RiverCoords(cell, rot)
  local baseX = Theme.RIVER_BANK_X[rot or "ccw"] or Theme.RIVER_BANK_X.ccw
  local col = cell % Theme.RIVER_COLS
  local row = math.floor(cell / Theme.RIVER_COLS)
  local u0 = (baseX + col * Theme.RIVER_CELL_W) / Theme.RIVER_ATLAS_W
  local v0 = row * Theme.RIVER_CELL_H / Theme.RIVER_ATLAS_H
  return u0, u0 + Theme.RIVER_CELL_W / Theme.RIVER_ATLAS_W, v0, v0 + Theme.RIVER_CELL_H / Theme.RIVER_ATLAS_H
end

function Theme.SetRiverTileTexture(tex, cell, rot)
  tex:SetTexture(Theme.MEDIA .. "tiles_river.tga")
  local u0, u1, v0, v1 = Theme.RiverCoords(cell, rot)
  tex:SetTexCoord(u0, u1, v0, v1)
end

function Theme.CellForTile(tileId, aka, faceDown)
  if faceDown then return Theme.CELL_BACK end
  local typ = Hand.typeOf(tileId)
  if aka ~= false and Hand.isRedId(tileId) then
    local red = Theme.CELL_RED[typ]
    if red then return red end
  end
  return typ - 1
end

function Theme.CellForType(typ, isRed, aka)
  if isRed and aka ~= false then
    local red = Theme.CELL_RED[typ]
    if red then return red end
  end
  return typ - 1
end

-- Textures and labels are positioned in top-left pixel coordinates of root (1024 x 704).
function Theme.Tex(parent, layer, file, x, y, w, h, alpha, coords)
  local tex = parent:CreateTexture(nil, layer or "ARTWORK")
  tex:SetTexture(Theme.MEDIA .. file)
  if coords then tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) end
  tex:SetSize(w, h)
  tex:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
  if alpha then tex:SetAlpha(alpha) end
  return tex
end

function Theme.Color(parent, layer, r, g, b, a, x, y, w, h)
  local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
  tex:SetColorTexture(r, g, b, a or 1)
  tex:SetSize(w, h)
  tex:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
  return tex
end

function Theme.Label(parent, text, fontKey, size, color, x, y, w, h, justifyH, justifyV, wrap, flags)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFont(Theme.FONTS[fontKey or "REGULAR"], size, flags or "")
  fs:SetShadowColor(0, 0, 0, 0.85)
  fs:SetShadowOffset(1, -1)
  fs:SetTextColor(color[1], color[2], color[3], color[4] or 1)
  fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
  fs:SetSize(w, h)
  fs:SetJustifyH(justifyH or "LEFT")
  fs:SetJustifyV(justifyV or "TOP")
  fs:SetWordWrap(wrap and true or false)
  fs:SetText(text or "")
  return fs
end

function Theme.SetLabel(fs, text, color)
  fs:SetText(text or "")
  if color then fs:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
end

-- Horizontal soft rule used inside panels.
function Theme.Divider(parent, x, y, w, alpha)
  local tex = Theme.Color(parent, "ARTWORK", 0.86, 0.72, 0.46, alpha or 0.35, x, y, w, 1)
  return tex
end

return Theme
