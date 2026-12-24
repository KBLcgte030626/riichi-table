-- Mock WoW UI framework: runs the real addon UI and records its draw list for offline previews.
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local ns = {}
local function load(f) assert(loadfile(root .. "/RiichiTable/" .. f))("RiichiTable", ns) end
for _, f in ipairs({
  "Core/Util.lua", "Core/Constants.lua", "Core/ThinkClock.lua", "Core/Sound.lua", "Core/Hand.lua", "Core/Scoring.lua", "Core/Game.lua", "Core/AI.lua",
  "Net/Protocol.lua", "Net/Comm.lua", "Net/Session.lua",
  "UI/Theme.lua", "UI/Widgets.lua", "UI/Table.lua", "UI/Result.lua", "UI/Lobby.lua", "UI/Yaku.lua", "UI/App.lua",
}) do load(f) end
local App, Theme, Session, Game, AI, Util, Hand = ns.App, ns.Theme, ns.Session, ns.Game, ns.AI, ns.Util, ns.Hand
local UI = { seq = 0, objects = {}, time = 100.0, rootFrames = {} }

local methods = {}
local function copyColor(c) return { c[1], c[2], c[3], c[4] or 1 } end
function methods:SetSize(w, h) self.width = w or self.width; self.height = h or self.height end
function methods:SetWidth(w) self.width = w end
function methods:SetHeight(h) self.height = h end
function methods:GetWidth() local b = self:Resolve(); return b and b.w or self.width or 0 end
function methods:GetHeight() local b = self:Resolve(); return b and b.h or self.height or 0 end
function methods:GetLeft() local b = self:Resolve(); return b and b.left or 0 end
function methods:GetTop() local b = self:Resolve(); return self:GetTopY() end
function methods:GetTopY() local b = self:Resolve(); return b and (704 - b.top) or 0 end
function methods:SetPoint(...)
  local args = { ... }
  local point = args[1]
  local target, relPoint, x, y
  if #args == 1 then target = self.parent; relPoint = point; x, y = 0, 0
  elseif #args == 2 then target = args[2]; relPoint = point; x, y = 0, 0
  elseif #args == 3 then target = args[2]; relPoint = point; x, y = args[3], 0
  elseif #args == 4 then target = args[2]; relPoint = args[3]; x, y = args[4], 0
  else target = args[2]; relPoint = args[3]; x, y = args[4], args[5] end
  self.points[#self.points + 1] = { point = point, target = target, relPoint = relPoint or point, x = x or 0, y = y or 0 }
  self._resolved = nil
end
function methods:ClearAllPoints() self.points = {}; self._resolved = nil end
function methods:SetAllPoints(target) self.allPointsTarget = target or self.parent; self._resolved = nil end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:SetShown(b) self.shown = b and true or false end
function methods:IsShown() return self.shown == true end
function methods:SetAlpha(a) self.alpha = a end
function methods:SetDrawLayer(layer, sub) self.layer = layer or self.layer end
function methods:SetFrameLevel(level) self.level = level end
function methods:GetFrameLevel() return self.level or 0 end
function methods:SetFrameStrata(s) self.strata = s end
function methods:SetScale(s) self.scale = s end
function methods:GetScale() return self.scale or 1 end
function methods:EnableMouse(b) self.mouseEnabled = b end
function methods:RegisterForClicks(...) end
function methods:RegisterForDrag(...) end
function methods:SetMovable(b) self.movable = b end
function methods:SetClampedToScreen(b) end
function methods:StartMoving() end
function methods:StopMovingOrSizing() end
function methods:RegisterEvent(e) self.events = self.events or {}; self.events[e] = true end
function methods:UnregisterEvent(e) if self.events then self.events[e] = nil end end
function methods:SetScript(name, fn) self.scripts = self.scripts or {}; self.scripts[name] = fn end
function methods:GetScript(name) return self.scripts and self.scripts[name] end
function methods:SetText(t) self.text = t end
function methods:GetText() return self.text end
function methods:SetFont(path, size, flags)
  self.fontPath = path; self.fontSize = size; self.flags = flags
  self.fontKey = (path and path:find("Bold")) and "bold" or "regular"
end
function methods:SetFontObject(f) self.fontObj = f end
function methods:SetTextColor(r, g, b, a) self.color = { r or 1, g or 1, b or 1, a or 1 } end
function methods:SetShadowColor(r, g, b, a) self.shadowColor = { r, g, b, a } end
function methods:SetShadowOffset(x, y) end
function methods:SetJustifyH(j) self.justifyH = j end
function methods:SetJustifyV(j) self.justifyV = j end
function methods:SetWordWrap(b) self.wordWrap = b end
function methods:SetNonSpaceWrap(b) end
function methods:SetTexture(path) self.texPath = path; self.color = nil; self.coords = { 0, 1, 0, 1 } end
function methods:SetColorTexture(r, g, b, a) self.color = { r, g, b, a or 1 }; self.texPath = nil end
function methods:SetTexCoord(u0, u1, v0, v1) self.coords = { u0, u1, v0, v1 } end
function methods:SetVertexColor(r, g, b, a) self.tint = { r, g, b, a or 1 }; self._resolved = nil end
function methods:SetDesaturated(b) self.desat = b end
function methods:SetBlendMode(m) self.blend = m end
function methods:CreateTexture(name, layer, template)
  local o = UI:NewObject("texture", self, layer)
  return o
end
function methods:CreateFontString(name, layer, template)
  local o = UI:NewObject("fontstring", self, layer)
  return o
end
function methods:GetPoint(i)
  local p = self.points[i or 1]
  if not p then return nil end
  local b = self:Resolve()
  return p.point, p.target, p.relPoint, p.x, p.y
end
function methods:SetHitRectInsets() end
function methods:SetAutoFocus() end
function methods:SetPropagateKeyboardInput() end
function methods:Resolve()
  -- no caching: parents move during refresh, and we want final positions
  local b
  if self.fixedBounds then
    b = self.fixedBounds
  elseif self.allPointsTarget then
    local t = self.allPointsTarget:Resolve()
    if not t then return nil end
    b = { left = t.left, top = t.top, w = t.w, h = t.h }
  else
    local left, top, right, bottom, cx, cy
    for _, p in ipairs(self.points) do
      local t = p.target and p.target:Resolve() or nil
      if t then
        local dx, dy = p.x, -p.y
        local pp = p.point
        if pp == "TOPLEFT" then left = t.left + dx; top = t.top + dy
        elseif pp == "TOPRIGHT" then right = t.left + t.w + dx; top = t.top + dy
        elseif pp == "BOTTOMLEFT" then left = t.left + dx; bottom = t.top + t.h + dy
        elseif pp == "BOTTOMRIGHT" then right = t.left + t.w + dx; bottom = t.top + t.h + dy
        elseif pp == "CENTER" then cx = t.left + t.w / 2 + dx; cy = t.top + t.h / 2 + dy
        elseif pp == "LEFT" then left = t.left + dx; cy = t.top + t.h / 2 + dy
        elseif pp == "RIGHT" then right = t.left + t.w + dx; cy = t.top + t.h / 2 + dy
        elseif pp == "TOP" then cx = t.left + t.w / 2 + dx; top = t.top + dy
        elseif pp == "BOTTOM" then cx = t.left + t.w / 2 + dx; bottom = t.top + t.h + dy end
      end
    end
    local w, h = self.width, self.height
    if self.kind == "fontstring" then
      if not h and self.fontSize then h = math.ceil(self.fontSize * 1.25) end
      if not w then w = 0 end
    end
    if left ~= nil and right ~= nil and w == nil then w = right - left end
    if top ~= nil and bottom ~= nil and h == nil then h = bottom - top end
    w = w or 0; h = h or 0
    if left == nil then
      if right ~= nil then left = right - w elseif cx ~= nil then left = cx - w / 2 else left = 0 end
    end
    if top == nil then
      if bottom ~= nil then top = bottom - h elseif cy ~= nil then top = cy - h / 2 else top = 0 end
    end
    b = { left = left, top = top, w = w, h = h }
  end
  self._resolved = b
  return b
end
function methods:IsEffectivelyShown()
  local o = self
  while o do
    if not o.shown then return false end
    o = o.parent
  end
  return true
end

function UI:NewObject(kind, parent, layer)
  self.seq = self.seq + 1
  local o = setmetatable({
    kind = kind, parent = parent, layer = layer or (kind == "fontstring" and "OVERLAY" or "ARTWORK"),
    seq = self.seq, shown = true, points = {}, alpha = 1, text = "", color = { 1, 1, 1, 1 }, tint = { 1, 1, 1, 1 },
    coords = { 0, 1, 0, 1 }, scripts = {},
  }, { __index = methods })
  table.insert(self.objects, o)
  return o
end

-- globals expected by the addon
UIParent = UI:NewObject("frame", nil, nil)
UIParent.shown = true
UIParent.fixedBounds = { left = 0, top = 0, w = 1024, h = 704 }
UIParent.GetWidth = function() return 1024 end
UIParent.GetHeight = function() return 704 end
function UI:CreateFrame(ftype, name, parent, template)
  if type(parent) ~= "table" or not parent.kind then parent = UIParent end
  local f = self:NewObject("frame", parent, nil)
  f.shown = true
  return f
end
CreateFrame = function(...) return UI:CreateFrame(...) end
GameTooltip = {
  owner = nil, lines = {},
  SetOwner = function(self, owner) self.owner = owner end,
  ClearLines = function(self) self.lines = {} end,
  AddLine = function(self, text) self.lines[#self.lines + 1] = text end,
  Show = function(self) end, Hide = function(self) self.owner = nil end,
  IsOwned = function(self, owner) return self.owner == owner end,
}
GetTime = function() return UI.time end
IsInInstance = function() return false, "none" end
DEFAULT_CHAT_FRAME = { messages = {}, AddMessage = function(self, msg) self.messages[#self.messages + 1] = msg end }
function UI:Advance(dt) self.time = self.time + (dt or 0) end

-- =====================================================================
-- JSON and capture
-- =====================================================================
local function jsonEscape(s)
  s = tostring(s)
  s = s:gsub("\\", "\\\\"):gsub("\"", "\\\""):gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t")
  s = s:gsub("[%z\1-\31]", function(c) return string.format("\\u%04x", c:byte()) end)
  return "\"" .. s .. "\""
end
local function jsonNumber(n)
  if n ~= n or n == math.huge or n == -math.huge then return "0" end
  if math.abs(n - math.floor(n + 0.5)) < 1e-7 then return string.format("%d", math.floor(n + 0.5)) end
  return string.format("%.4f", n)
end
local function json(v)
  local tv = type(v)
  if tv == "nil" then return "null"
  elseif tv == "boolean" then return v and "true" or "false"
  elseif tv == "number" then return jsonNumber(v)
  elseif tv == "string" then return jsonEscape(v)
  elseif tv == "table" then
    local isArray = true
    local n = 0
    for k in pairs(v) do
      if type(k) ~= "number" or k < 1 or k ~= math.floor(k) then isArray = false; break end
      if k > n then n = k end
    end
    if isArray then
      local out = {}
      for i = 1, n do out[i] = json(v[i]) end
      return "[" .. table.concat(out, ",") .. "]"
    else
      local keys = {}
      for k in pairs(v) do keys[#keys + 1] = k end
      table.sort(keys)
      local out = {}
      for _, k in ipairs(keys) do out[#out + 1] = jsonEscape(k) .. ":" .. json(v[k]) end
      return "{" .. table.concat(out, ",") .. "}"
    end
  end
  return "null"
end
UI.json = json

local LAYER_RANK = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }
local function effLevel(frame)
  if not frame or frame == UIParent then return 0 end
  if frame.kind ~= "frame" then return effLevel(frame.parent) end
  if frame.level ~= nil then return frame.level end
  return effLevel(frame.parent) + 1
end
local function objLevel(o)
  return effLevel(o.parent)
end
function UI:Capture(name)
  local items = {}
  for _, o in ipairs(self.objects) do
    if (o.kind == "texture" or o.kind == "fontstring") and o:IsEffectivelyShown() then
      local b = o:Resolve()
      if b and b.w > 0 and b.h > 0 then
        local rec = {
          kind = o.kind, x = b.left, y = b.top, w = b.w, h = b.h,
          level = objLevel(o), layer = LAYER_RANK[o.layer] or 2, seq = o.seq,
          alpha = (o.alpha or 1) * ((o.color and o.color[4]) or 1),
        }
        if o.kind == "texture" then
          if o.color then
            rec.fill = { o.color[1], o.color[2], o.color[3], (o.color[4] or 1) * (o.alpha or 1) }
            items[#items + 1] = rec
          elseif o.texPath then
            rec.file = o.texPath
            rec.coords = o.coords
            rec.tint = { o.tint[1], o.tint[2], o.tint[3], (o.tint[4] or 1) * (o.alpha or 1) }
            rec.desat = o.desat and true or false
            items[#items + 1] = rec
          end
        else
          if o.text and o.text ~= "" and o.fontSize then
            rec.text = o.text
            rec.font = o.fontKey or "regular"
            rec.fontSize = o.fontSize
            rec.color = { (o.color and o.color[1]) or 1, (o.color and o.color[2]) or 1, (o.color and o.color[3]) or 1, (o.alpha or 1) }
            rec.justifyH = o.justifyH or "LEFT"
            rec.justifyV = o.justifyV or "TOP"
            rec.wrap = o.wordWrap and true or false
            items[#items + 1] = rec
          end
        end
      end
    end
  end
  table.sort(items, function(a, b)
    if a.level ~= b.level then return a.level < b.level end
    if a.layer ~= b.layer then return a.layer < b.layer end
    return a.seq < b.seq
  end)
  local outDir = root .. "/preview/out"
  os.execute("mkdir -p '" .. outDir .. "'")
  local f = assert(io.open(outDir .. "/" .. name .. ".json", "w"))
  f:write("{\"width\":1024,\"height\":704,\"items\":", json(items), "}")
  f:close()
  print("captured " .. name .. " items=" .. #items)
end

-- =====================================================================
-- Session helpers (fake network, no comm needed)
-- =====================================================================
local function makeSeatSession(myId, names, opts)
  opts = opts or {}
  local env = {
    myId = myId,
    clock = function() return UI.time end,
    getGroupIds = function() return names end,
    inGroup = function() return true end,
    notify = function(kind, text) end,
    onChange = function() end,
    newRoomId = function() return opts.roomId or "R7K2" end,
    comm = { sendGroup = function() end, sendWhisper = function() end },
  }
  local ses = Session.new(env)
  return ses
end

local function setActiveSession(ses)
  App.session = ses
  if App.lobby then App.lobby.session = ses end
  if App.table then App.table.session = ses end
  if App.result then App.result.session = ses end
end

local function makeGame(seed, rules)
  return Game.new(seed, { "青岚", "白露", "玄霜", "听雨" }, rules)
end

-- =====================================================================
-- Scenarios
-- =====================================================================
App:InitDB()
App:BuildUI()
UI.root = App.root

-- 1) Welcome screen
do
  local ses = makeSeatSession("青岚", { "青岚", "白露", "玄霜", "听雨" }, { roomId = "R7K2" })
  setActiveSession(ses)
  App.root:Show()
  App:Refresh()
  UI:Capture("welcome")
end

-- 2) Lobby screen (host with two teammates seated)
do
  local ses = makeSeatSession("青岚", { "青岚", "白露", "玄霜", "听雨" }, { roomId = "R7K2" })
  setActiveSession(ses)
  ses:CreateRoom()
  ses.room.members = { "青岚", "白露", "玄霜" }
  ses.room.settings = { length = "hanchan", aka = true, kuitan = true, startScore = 25000 }
  ses.room.status = "lobby"
  App:ToggleHelp(false)
  App:Refresh()
  UI:Capture("lobby")
end

-- 3) Invitation screen
local function newNetSession(myId, names)
  local ses = makeSeatSession(myId, names or { "青岚", "白露", "玄霜", "听雨" }, { roomId = "R7K2" })
  return ses
end
local function cid(t, copy) return (t - 1) * 4 + ((copy or 1) - 1) end

-- shared game state reset similar to game_tests setup
local function makeDead(rinshan)
  return { rinshan or cid(31, 1), cid(31, 2), cid(31, 3), cid(31, 4), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(30, 1), cid(30, 2) }
end
local function dummyWall(n, tileType)
  local w = {}
  for i = 1, n do w[i] = cid(tileType or 31, (i - 1) % 4 + 1) end
  return w
end
local function setupState(g, t)
  local st = g.state
  st.phase = t.phase or "discard"
  st.turnSeat = t.turnSeat or 1
  st.drawnTile = t.drawnTile
  st.lastDrawSource = t.lastDrawSource or "normal"
  st.isHaitei = t.isHaitei or false
  st.roundWind = t.roundWind or 0
  st.handNumber = t.handNumber or 1
  st.dealerSeat = t.dealerSeat or 1
  st.honba = t.honba or 0
  st.riichiSticks = t.riichiSticks or 0
  st.scores = Util.copy(t.scores or { 25000, 25000, 25000, 25000 })
  st.hands = Util.copy(t.hands or { {}, {}, {}, {} })
  st.melds = Util.copy(t.melds or { {}, {}, {}, {} })
  st.discards = Util.copy(t.discards or { {}, {}, {}, {} })
  st.liveWall = Util.copy(t.liveWall or dummyWall(8))
  st.deadWall = t.deadWall or makeDead(t.rinshan)
  st.doraIndicators = t.doraIndicators or { st.deadWall[5] }
  st.totalKans = t.totalKans or 0
  st.rinshanUsed = t.rinshanUsed or 0
  st.ippatsu = t.ippatsu or { false, false, false, false }
  st.riichi = t.riichi or { 0, 0, 0, 0 }
  st.riichiNew = t.riichiNew or { false, false, false, false }
  st.riichiWaits = t.riichiWaits or { nil, nil, nil, nil }
  st.tempFuriten = t.tempFuriten or { false, false, false, false }
  st.permFuriten = t.permFuriten or { false, false, false, false }
  st.hasDiscarded = t.hasDiscarded or { false, false, false, false }
  st.anyCall = t.anyCall or false
  st.pending = nil
  st.handResult = nil
  st.gameResult = nil
  st.claimSerial = 0
end
local function makeDiscard(id, riichi, tsumo)
  return { tile = id, tsumogiri = tsumo or false, riichi = riichi or false, called = false }
end

-- 3) Invitation screen
do
  local ses = newNetSession("青岚")
  ses.invite = { roomId = "R7K2", hostId = "白露", epoch = 1, members = { "白露", "玄霜" }, settings = { length = "hanchan", aka = true, kuitan = true, startScore = 25000 }, status = "lobby", at = UI.time, lastSeen = UI.time }
  setActiveSession(ses)
  App:Refresh()
  UI:Capture("invite")
end

-- 4) Table mid-game (we are seat 1, North, East 2 with 1 honba; seat 3 riichi; seat 4 has a pon)
do
  local rules = { length = "hanchan", aka = true, kuitan = true, startScore = 25000 }
  local g = makeGame(20261224, rules)
  -- Tile types: 1-9 man, 10-18 pin, 19-27 sou, 28-31 winds, 32-34 dragons.
  -- Hand: 234m 567m 345p 678s + red 5s, with normal 5s as the drawn tile (a winning tanki wait).
  local H_ME = { cid(2, 1), cid(3, 1), cid(4, 1), cid(5, 2), cid(6, 1), cid(7, 1), cid(12, 1), cid(13, 1), cid(14, 2), cid(24, 1), cid(25, 1), cid(26, 1), cid(23, 1), cid(23, 2) }
  Hand.sortHand(H_ME)
  local H2 = { cid(1, 3), cid(2, 3), cid(6, 3), cid(9, 3), cid(11, 3), cid(15, 3), cid(18, 3), cid(21, 3), cid(25, 3), cid(27, 3), cid(29, 3), cid(32, 3), cid(34, 3) }
  local H3 = { cid(1, 4), cid(2, 4), cid(5, 4), cid(6, 4), cid(9, 4), cid(11, 4), cid(13, 4), cid(16, 4), cid(18, 4), cid(21, 4), cid(23, 4), cid(26, 4), cid(27, 4) }
  local H4 = { cid(1, 2), cid(5, 3), cid(8, 3), cid(11, 2), cid(14, 3), cid(17, 2), cid(20, 3), cid(22, 3), cid(24, 3), cid(26, 3) }
  Hand.sortHand(H2); Hand.sortHand(H3); Hand.sortHand(H4)
  local M4 = { { kind = "pon", tiles = { cid(33, 1), cid(33, 2), cid(33, 3) }, tile = cid(33, 1), calledBy = cid(33, 1), from = 3 } }
  local D1 = { makeDiscard(cid(1, 3)), makeDiscard(cid(17, 1)), makeDiscard(cid(28, 1)), makeDiscard(cid(27, 4)) }
  -- 11 discards each for the two side neighbours so the preview shows the full
  -- sideways landscape rivers: two columns, bottom-up, inner first, bottom-aligned (6 + 5 tiles).
  local D2 = { makeDiscard(cid(3, 4)), makeDiscard(cid(30, 2)), makeDiscard(cid(10, 2)), makeDiscard(cid(15, 2)), makeDiscard(cid(27, 2)),
    makeDiscard(cid(6, 4)), makeDiscard(cid(16, 1)), makeDiscard(cid(19, 1)), makeDiscard(cid(24, 2)), makeDiscard(cid(33, 4)), makeDiscard(cid(34, 1)) }
  local D3 = { makeDiscard(cid(2, 2)), makeDiscard(cid(8, 2)), makeDiscard(cid(12, 2)), makeDiscard(cid(29, 2), true), makeDiscard(cid(22, 2)), makeDiscard(cid(32, 2)) }
  local D4 = { makeDiscard(cid(7, 4)), makeDiscard(cid(13, 4)), makeDiscard(cid(19, 2)), makeDiscard(cid(26, 4)), makeDiscard(cid(31, 4)),
    makeDiscard(cid(3, 2)), makeDiscard(cid(4, 2)), makeDiscard(cid(12, 4)), makeDiscard(cid(18, 2)), makeDiscard(cid(21, 2)), makeDiscard(cid(28, 2)) }
  setupState(g, {
    hands = { H_ME, H2, H3, H4 }, melds = { {}, {}, {}, M4 }, discards = { D1, D2, D3, D4 },
    liveWall = dummyWall(46, 31), deadWall = { cid(31, 1), cid(31, 2), cid(31, 3), cid(31, 4), cid(4, 4), cid(25, 2), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4) },
    doraIndicators = { cid(4, 4), cid(25, 2) },
    drawnTile = cid(23, 2), turnSeat = 1, dealerSeat = 2, roundWind = 0, handNumber = 2, honba = 1, riichiSticks = 1,
    scores = { 26800, 24300, 32100, 15800 }, riichi = { 0, 0, 1, 0 }, hasDiscarded = { true, true, true, true }, anyCall = true,
    ippatsu = { false, false, false, false }, lastDrawSource = "normal",
  })
  local acts = g:getActions(1)
  local types = {}
  for _, a in ipairs(acts) do types[a.type] = (types[a.type] or 0) + (#("riichi") * 0 + 1) end
  local ses = newNetSession("青岚")
  ses.room = { roomId = "R7K2", hostId = "青岚", epoch = 3, members = { "青岚", "白露", "玄霜", "听雨" }, settings = rules, status = "playing", joined = true, localPractice = false, at = UI.time }
  ses.game = g; ses.gameId = "G7K2"; ses.seq = 17; ses.mySeat = 1; ses.autoSeats = {}; ses.lastHostSeen = UI.time
  setActiveSession(ses)
  function App:IsInInstance() return false end
  App:Refresh()
  UI:Capture("table")
  -- click the Riichi button through the real OnClick script to enter declaration mode
  for _, btn in ipairs(App.table.actionButtons) do
    if btn:IsShown() and btn.label.text == "立直" then
      btn.scripts.OnClick(btn, "LeftButton")
      break
    end
  end
  UI:Capture("table_riichi")
  App.table.riichiMode = false
end

-- 5) Result overlay (crafted winning hand; real engine settles it)
do
  local rules = { length = "hanchan", aka = true, kuitan = true, startScore = 25000 }
  local g = makeGame(777001, rules)
  local H_WIN = { cid(2, 1), cid(3, 1), cid(4, 1), cid(3, 2), cid(4, 2), cid(5, 2), cid(13, 1), cid(14, 1), cid(14, 2), cid(14, 3), cid(15, 1), cid(22, 1), cid(23, 1), cid(24, 1) }
  Hand.sortHand(H_WIN)
  local dead = { cid(31, 1), cid(31, 2), cid(31, 3), cid(31, 4), cid(3, 3), cid(13, 3), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(25, 3), cid(25, 4), cid(26, 3), cid(26, 4) }
  setupState(g, {
    hands = { H_WIN, { cid(1, 2), cid(6, 2), cid(9, 2), cid(12, 2), cid(16, 2), cid(19, 2), cid(21, 2), cid(27, 2), cid(28, 2), cid(29, 2), cid(32, 2), cid(33, 2), cid(34, 2) }, { cid(1, 1), cid(6, 1), cid(9, 1), cid(12, 1), cid(16, 1), cid(19, 1), cid(21, 1), cid(27, 1), cid(28, 1), cid(29, 1), cid(32, 1), cid(33, 1), cid(34, 1) }, { cid(1, 4), cid(6, 4), cid(9, 4), cid(12, 4), cid(16, 4), cid(19, 4), cid(21, 4), cid(27, 4), cid(28, 4), cid(29, 4), cid(32, 4), cid(33, 4), cid(34, 4) } },
    liveWall = dummyWall(20, 31), deadWall = dead, doraIndicators = { dead[5] },
    drawnTile = cid(13, 1), turnSeat = 1, dealerSeat = 2, roundWind = 0, handNumber = 2, honba = 1, riichiSticks = 1,
    scores = { 23000, 25000, 25000, 26000 }, riichi = { 1, 0, 0, 0 }, ippatsu = { true, false, false, false },
    hasDiscarded = { true, true, true, true }, anyCall = false, lastDrawSource = "normal",
    discards = { { makeDiscard(cid(31, 4)), makeDiscard(cid(32, 4)) }, { makeDiscard(cid(31, 1)), makeDiscard(cid(32, 1)) }, { makeDiscard(cid(31, 2)), makeDiscard(cid(32, 2)) }, { makeDiscard(cid(31, 3)), makeDiscard(cid(32, 3)) } },
  })
  local ok, err = g:apply(1, { type = "tsumo" })
  print("result tsumo:", ok, err, g.state.phase, g.state.handResult and g.state.handResult.han, g.state.handResult and g.state.handResult.fu, g.state.handResult and g.state.handResult.limit)
  local ses = newNetSession("青岚")
  ses.room = { roomId = "R7K2", hostId = "青岚", epoch = 3, members = { "青岚", "白露", "玄霜", "听雨" }, settings = rules, status = "playing", joined = true, localPractice = false, at = UI.time }
  ses.game = g; ses.gameId = "G7K2"; ses.seq = 40; ses.mySeat = 1; ses.autoSeats = {}; ses.lastHostSeen = UI.time
  setActiveSession(ses)
  App:Refresh()
  UI:Capture("result")
  -- 6) final ranking overlay (same scores, gameEnd)
  local gr = { ranking = { 1, 4, 3, 2 }, scores = g.state.scores, sticksAwarded = 0, reason = "roundEnd", rules = rules, seats = { "青岚", "白露", "玄霜", "听雨" } }
  g.state.phase = "gameEnd"; g.state.gameResult = gr; ses.room.status = "ended"
  App:Refresh()
  UI:Capture("gameend")
end

-- 7) Exhaustive draw overlay smoke (fabricated display data) and help overlay
do
  local g = makeGame(888001, { length = "hanchan", aka = true, kuitan = true, startScore = 25000 })
  setupState(g, { phase = "handEnd", hands = { {}, {}, {}, {} }, liveWall = {}, turnSeat = 1 })
  g.state.handResult = { type = "draw", reason = "exhaustive", tenpai = { [1] = true, [2] = false, [3] = true, [4] = false }, tenpaiList = { 1, 3 }, deltas = { 1500, -1500, 1500, -1500 }, scoresAfter = { 27800, 22800, 32100, 14300 }, honba = 0, riichiSticks = 1, doraIndicators = { cid(4, 4) } }
  g.state.phase = "handEnd"
  local ses = newNetSession("青岚")
  ses.room = { roomId = "R7K2", hostId = "青岚", epoch = 3, members = { "青岚", "白露", "玄霜", "听雨" }, settings = g.state.rules, status = "playing", joined = true, localPractice = false, at = UI.time }
  ses.game = g; ses.gameId = "G7K2"; ses.seq = 41; ses.mySeat = 1; ses.autoSeats = {}; ses.lastHostSeen = UI.time
  setActiveSession(ses)
  App:Refresh()
  UI:Capture("draw")
end

-- help overlay
do
  App:ToggleHelp(true)
  UI:Capture("help")
  if App.yaku then
    App.yaku:Open(1)
    UI:Capture("yaku")
    App.yaku:Open(9)
    UI:Capture("yaku_fourkans")
    App.yaku:Hide()
  end
  App:ToggleHelp(false)
end

print("UI mock ready. objects=" .. #UI.objects .. ", screens captured")
UI.App, UI.Session, UI.Game, UI.AI, UI.Util, UI.ns = App, Session, Game, AI, Util, ns
return UI
