-- Riichi Table - UI tests for own-hand hover assistance and center-first side/horizontal rivers.
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local UI = dofile(root .. "/tests/ui_mock.lua")
local App, Session, Game, Util = UI.App, UI.Session, UI.Game, UI.Util
local ns = UI.ns
local Hand = ns.Hand

local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function cid(t, copy) return (t - 1) * 4 + ((copy or 1) - 1) end
local function makeDead()
  return { cid(31, 1), cid(31, 2), cid(31, 3), cid(31, 4), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(30, 1), cid(30, 2) }
end
local function dummyWall(n, tileType)
  local w = {}
  for i = 1, n do w[i] = cid(tileType or 31, (i - 1) % 4 + 1) end
  return w
end
local function fillerHand()
  return { cid(1, 3), cid(1, 4), cid(2, 3), cid(2, 4), cid(3, 1), cid(3, 2), cid(4, 1), cid(4, 2), cid(10, 2), cid(10, 3), cid(11, 2), cid(11, 3), cid(18, 1) }
end
local function discard(tile) return { tile = tile, riichi = false } end
local function setupState(g, t)
  local st = g.state
  st.phase = t.phase or "discard"
  st.turnSeat = t.turnSeat or 1
  st.drawnTile = t.drawnTile
  st.lastDrawSource = "normal"
  st.isHaitei = false
  st.roundWind = 0; st.handNumber = 1; st.dealerSeat = 4
  st.honba = 0; st.riichiSticks = 0
  st.scores = Util.copy(t.scores or { 25000, 25000, 25000, 25000 })
  st.hands = Util.copy(t.hands or { {}, {}, {}, {} })
  st.melds = Util.copy(t.melds or { {}, {}, {}, {} })
  st.discards = Util.copy(t.discards or { {}, {}, {}, {} })
  st.liveWall = Util.copy(t.liveWall or dummyWall(20, 31))
  st.deadWall = makeDead()
  st.doraIndicators = t.doraIndicators or { cid(4, 1) }
  st.totalKans = 0; st.rinshanUsed = 0
  st.ippatsu = { false, false, false, false }
  st.riichi = { 0, 0, 0, 0 }; st.riichiNew = { false, false, false, false }; st.riichiWaits = { nil, nil, nil, nil }
  st.tempFuriten = { false, false, false, false }; st.permFuriten = { false, false, false, false }
  st.hasDiscarded = { false, false, false, false }
  st.anyCall = false
  st.pending = nil; st.handResult = nil; st.gameResult = nil; st.claimSerial = 0
end

UI.time = 62000
local env = {
  myId = "你",
  clock = function() return UI.time end,
  getGroupIds = function() return {} end,
  inGroup = function() return false end,
  newRoomId = function() return "LOCAL" end,
  newSeed = function() return 880002 end,
  notify = function(kind, text) end,
  onChange = function(s) App:OnSessionChanged(s) end,
  comm = { sendGroup = function() end, sendWhisper = function() end },
}
local ses = Session.new(env)
App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
App.root:Show(); App.helpShown = false
App:Refresh()
local rules = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
check(ses:CreateLocalPractice(rules), "hover test: local practice created")
App:Refresh()
local tableUI = App.table

local nameToType = {}
for t = 1, 34 do nameToType[Hand.tileName(cid(t, 2), true)] = t end

print("== own-hand hover: target tile grey, same-suit adjacent ranks pale yellow, across all rivers and melds ==")
do
  local g = Game.new(990102, ses.room.members, rules)
  local ownHand = { cid(1, 1), cid(2, 1), cid(9, 1), cid(5, 2), cid(10, 1), cid(28, 1), cid(11, 1), cid(12, 1), cid(13, 1), cid(14, 1), cid(31, 1) }
  Hand.sortHand(ownHand)
  local f10 = {}
  local fullF = fillerHand()
  for i = 1, 10 do f10[i] = fullF[i] end
  -- Discards in every river: 1m (target), 2m + 9m (neighbours), and other types.
  local D1, D2, D3, D4 = {}, {}, {}, {}
  local seq = { 1, 2, 9, 5, 10, 28 }
  for i = 1, #seq do
    D1[#D1 + 1] = discard(cid(seq[i], 2))
    D2[#D2 + 1] = discard(cid(seq[i], 2))
    D3[#D3 + 1] = discard(cid(seq[i], 2))
    D4[#D4 + 1] = discard(cid(seq[i], 2))
  end
  -- Exposed melds: own pon of 1m; right chi 7-8-9m (contains neighbour 9m);
  -- top pon 1m; left chi 9m-1m-2m (target + both neighbours).
  local M1 = { { kind = "pon", tiles = { cid(1, 2), cid(1, 3), cid(1, 4) } } }
  local M2 = { { kind = "chi", tiles = { cid(7, 2), cid(8, 2), cid(9, 2) } } }
  local M3 = { { kind = "pon", tiles = { cid(1, 2), cid(1, 3), cid(1, 4) } } }
  local M4 = { { kind = "chi", tiles = { cid(9, 2), cid(1, 2), cid(2, 2) } } }
  setupState(g, {
    phase = "discard", turnSeat = 1, drawnTile = nil,
    hands = { ownHand, Util.arrayCopy(f10), Util.arrayCopy(f10), Util.arrayCopy(f10) },
    melds = { M1, M2, M3, M4 }, discards = { D1, D2, D3, D4 },
    liveWall = dummyWall(20, 31), deadWall = makeDead(), doraIndicators = { cid(4, 1) },
  })
  g.state.handSerial = 1
  ses.game = g; ses.gameId = "GHOVER"; ses.seq = 1; ses.mySeat = 1
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  tableUI:ResetThinkClock(); tableUI.hoverType = nil
  App:Refresh()

  local function snapshot()
    local out = {}
    for _, item in ipairs(tableUI.pool.items) do
      local b = item.frame; local d = b.data
      if b:IsShown() and d then
        local kind
        if d.tileId then kind = "hand"
        elseif d.tipLines and (d.tipLines[1] == "牌河弃牌" or d.tipLines[1] == "立直宣言牌") then kind = "river"
        elseif d.tipLines and d.tipLines[1] and d.tipLines[1]:find("副露", 1, true) then kind = "meld" end
        if kind then
          local typ = d.tileId and Hand.typeOf(d.tileId) or nameToType[d.tipTitle]
          local rb = b:Resolve(); local tex = d.tex
          out[#out + 1] = {
            kind = kind, typ = typ, desat = tex.desat == true, tint = tex.tint or { 1, 1, 1, 1 },
            x = math.floor(rb.left + 0.5), y = math.floor(rb.top + 0.5), w = b:GetWidth(), h = b:GetHeight(),
            texPath = tex.texPath or "",
          }
        end
      end
    end
    return out
  end
  local function near(a, b) return math.abs(a - b) < 0.015 end
  local function isNormal(r) return not r.desat and near(r.tint[1], 1) and near(r.tint[2], 1) and near(r.tint[3], 1) end
  local function isGray(r) return r.desat and near(r.tint[1], 0.66) and near(r.tint[2], 0.66) and near(r.tint[3], 0.66) end
  local function isYellow(r) return not r.desat and near(r.tint[1], 1.00) and near(r.tint[2], 0.94) and near(r.tint[3], 0.62) end
  local function handFrame(typ)
    for _, item in ipairs(tableUI.pool.items) do
      local b = item.frame; local d = b.data
      if b:IsShown() and d and d.tileId and Hand.typeOf(d.tileId) == typ then return b end
    end
  end
  local function countKinds(snap)
    local c = { river = 0, meld = 0, hand = 0 }
    for _, r in ipairs(snap) do c[r.kind] = (c[r.kind] or 0) + 1 end
    return c
  end

  local base = snapshot()
  local c0 = countKinds(base)
  check(c0.river == 24, "hover fixture: four rivers x six discards", c0.river)
  check(c0.meld == 12, "hover fixture: own meld + three opponent public melds", c0.meld)
  check(c0.hand == 11, "hover fixture: eleven concealed hand tiles", c0.hand)
  for _, r in ipairs(base) do check(isNormal(r), "hover baseline: all tiles unfiltered", r.kind .. ":" .. tostring(r.typ)) end

  -- Six discards per side river: one column of rotated 37x28 landscape tiles on
  -- the inner column, and center-first horizontal rows for top / bottom.
  local sideL, sideR, topR, bottomR = {}, {}, {}, {}
  for _, r in ipairs(base) do if r.kind == "river" then
    if r.x < 400 then sideL[#sideL + 1] = r elseif r.x > 650 then sideR[#sideR + 1] = r
    elseif r.y < 300 then topR[#topR + 1] = r else bottomR[#bottomR + 1] = r end
  end end
  eq(#sideL, 6, "six-discard left river has one sideways column"); eq(#sideR, 6, "six-discard right river has one sideways column")
  for _, r in ipairs(sideL) do
    check(r.w == 37 and r.h == 28 and r.x == 305 and r.texPath:find("tiles_river.tga", 1, true) ~= nil, "six-discard left river is a single column of clockwise landscape tiles", tostring(r.x) .. "," .. tostring(r.w) .. "x" .. tostring(r.h))
  end
  for _, r in ipairs(sideR) do
    check(r.w == 37 and r.h == 28 and r.x == 682 and r.texPath:find("tiles_river.tga", 1, true) ~= nil, "six-discard right river is a single column of counter-clockwise landscape tiles", tostring(r.x) .. "," .. tostring(r.w) .. "x" .. tostring(r.h))
  end
  for _, r in ipairs(topR) do check(r.y == 230, "six-discard top river sits on the center-side row y230", r.y) end
  for _, r in ipairs(bottomR) do check(r.y == 440, "six-discard bottom river sits on the center-side row y440", r.y) end

  -- Hover own 1-man through the actual TilePool mouse-enter script.
  local onem = handFrame(1)
  check(onem ~= nil and onem.scripts and onem.scripts.OnEnter ~= nil, "own 1m hand tile has a mouse-enter handler")
  onem.scripts.OnEnter(onem)
  check(tableUI.hoverType == 1, "hovering own 1m sets hover target type 1", tostring(tableUI.hoverType))
  local hovered = snapshot()
  local gray = { river = 0, meld = 0, hand = 0 }
  local yellow = { river = 0, meld = 0, hand = 0 }
  for _, r in ipairs(hovered) do
    if r.kind == "hand" then
      check(isNormal(r), "own hand tile stays unfiltered while hovering 1m", tostring(r.typ))
    elseif r.typ == 1 then
      check(isGray(r), "hover 1m: every river/meld 1m is grey desaturated", r.kind .. ":" .. tostring(r.typ) .. " desat=" .. tostring(r.desat))
      gray[r.kind] = gray[r.kind] + 1
    elseif r.typ == 2 or r.typ == 9 then
      check(isYellow(r), "hover 1m: adjacent 2m / 9m is pale yellow", r.kind .. ":" .. tostring(r.typ) .. " tint=" .. table.concat(r.tint, ","))
      yellow[r.kind] = yellow[r.kind] + 1
    else
      check(isNormal(r), "hover 1m: unrelated tile types stay unfiltered", r.kind .. ":" .. tostring(r.typ))
    end
  end
  eq(gray.river, 4, "hover 1m: all four rivers mark their 1m grey")
  eq(gray.meld, 7, "hover 1m: all exposed melds mark their 1m tiles grey (own pon 3 + top pon 3 + left chi 1)")
  eq(gray.hand, 0, "hover 1m: the hovered hand tile itself is not greyed")
  eq(yellow.river, 8, "hover 1m: all four rivers mark 2m and 9m pale yellow (two per river)")
  eq(yellow.meld, 3, "hover 1m: exposed melds mark 9m (right + left chi) and 2m (left chi) pale yellow")
  eq(yellow.hand, 0, "hover 1m: other own hand tiles are not yellow-filtered")
  UI:Capture("hover_1m")

  -- Leave restores every filter.
  local onemAfter = handFrame(1)
  onemAfter.scripts.OnLeave(onemAfter)
  check(tableUI.hoverType == nil, "leaving own 1m clears hover target")
  local cleared = snapshot()
  for _, r in ipairs(cleared) do check(isNormal(r), "mouse leave restores original tint/desaturation", r.kind .. ":" .. tostring(r.typ)) end

  -- Hover an honour: only exact honour copies turn grey; no suit neighbours.
  local east = handFrame(28)
  check(east ~= nil and east.scripts.OnEnter ~= nil, "own East hand tile has mouse-enter handler")
  east.scripts.OnEnter(east)
  check(tableUI.hoverType == 28, "hovering own East sets hover target 28", tostring(tableUI.hoverType))
  local honorSnap = snapshot()
  local honGray, honYellow, honOther = 0, 0, 0
  for _, r in ipairs(honorSnap) do
    if r.kind == "hand" then check(isNormal(r), "own hand unfiltered while hovering East")
    elseif r.typ == 28 then check(isGray(r), "hover East: all river East tiles are grey", r.kind); honGray = honGray + 1
    elseif isYellow(r) then honYellow = honYellow + 1
    else check(isNormal(r), "hover East: non-East river/meld tiles stay normal", r.kind .. ":" .. tostring(r.typ)); honOther = honOther + 1 end
  end
  eq(honGray, 4, "hover East: four river East tiles are grey")
  eq(honYellow, 0, "hover East: honours have no adjacent-rank yellow tiles")
  check(honOther > 0, "hover East: remaining river/meld tiles checked normal", honOther)
  local eastAfter = handFrame(28)
  eastAfter.scripts.OnLeave(eastAfter)
  check(tableUI.hoverType == nil, "leaving own East clears hover target")

  -- Stale hover target (tile no longer in hand) is discarded on the next refresh.
  tableUI.hoverType = 34 -- no red dragon in our concealed hand
  App:Refresh()
  check(tableUI.hoverType == nil, "refresh clears a stale hover type no longer present in own hand")
  for _, r in ipairs(snapshot()) do check(isNormal(r), "stale hover clears all river/meld filters") end
end

print(string.format("UI HOVER: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
