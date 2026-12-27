-- Riichi Table - river layout UI test (all four seats)
-- Every river reads left-to-right from its owner's seat: bottom screen L→R,
-- top screen R→L, left (上家) screen top→bottom, right (下家) screen bottom→top.
-- Side rivers use two columns of six with their partial second column aligned
-- to that same starting edge (left: top-aligned; right: bottom-aligned).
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
  return { cid(1, 1), cid(1, 2), cid(1, 3), cid(1, 4), cid(9, 1), cid(9, 2), cid(9, 3), cid(9, 4), cid(10, 1), cid(10, 2), cid(10, 3), cid(10, 4), cid(18, 1) }
end
local function discard(tile, riichi) return { tile = tile, riichi = riichi and true or false } end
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

UI.time = 60000
local env = {
  myId = "你",
  clock = function() return UI.time end,
  getGroupIds = function() return {} end,
  inGroup = function() return false end,
  newRoomId = function() return "LOCAL" end,
  newSeed = function() return 880001 end,
  notify = function(kind, text) end,
  onChange = function(s) App:OnSessionChanged(s) end,
  comm = { sendGroup = function() end, sendWhisper = function() end },
}
local ses = Session.new(env)
App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
App.root:Show(); App.helpShown = false
App:Refresh()
local rules = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
check(ses:CreateLocalPractice(rules), "river test: local practice created")
App:Refresh()
local tableUI = App.table

print("== rivers: each owner reads left-to-right; left top-down, right bottom-up, top mirrored ==")
do
  local g = Game.new(990101, ses.room.members, rules)
  local f = fillerHand()
  local ownHand = { cid(1, 1), cid(1, 2), cid(9, 1), cid(9, 2), cid(10, 1), cid(10, 2), cid(18, 1), cid(18, 2), cid(19, 1), cid(19, 2), cid(27, 1), cid(28, 1), cid(29, 1), cid(5, 3) }
  Hand.sortHand(ownHand)
  -- 11 discards per seat. Mark discards 1 and 7 on the left river, and 6 and 11
  -- on the right river, to pin the fill order geometrically.
  local D1, D2, D3, D4 = {}, {}, {}, {}
  for i = 1, 11 do
    local t = (i - 1) % 34 + 1
    D1[#D1 + 1] = discard(cid(t, 1), i == 1 or i == 8)
    D2[#D2 + 1] = discard(cid((t + 5) % 34 + 1, 2), i == 6 or i == 11)
    D3[#D3 + 1] = discard(cid((t + 10) % 34 + 1, 3), i == 1 or i == 8)
    D4[#D4 + 1] = discard(cid((t + 15) % 34 + 1, 4), i == 1 or i == 7)
  end
  setupState(g, {
    phase = "discard", turnSeat = 1, drawnTile = cid(5, 3),
    hands = { ownHand, Util.arrayCopy(f), Util.arrayCopy(f), Util.arrayCopy(f) },
    discards = { D1, D2, D3, D4 },
    liveWall = dummyWall(20, 31), deadWall = makeDead(), doraIndicators = { cid(4, 1) },
  })
  g.state.handSerial = 1
  ses.game = g; ses.gameId = "GRIVER"; ses.seq = 1; ses.mySeat = 1
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  tableUI:ResetThinkClock()
  App:Refresh()

  local river = {}
  for _, item in ipairs(tableUI.pool.items) do
    local b = item.frame
    local d = b.data
    if b:IsShown() and d and d.tipLines and (d.tipLines[1] == "牌河弃牌" or d.tipLines[1] == "立直宣言牌") then
      local rb = b:Resolve()
      local tex = d.tex
      river[#river + 1] = {
        x = math.floor(rb.left + 0.5), y = math.floor(rb.top + 0.5),
        w = b:GetWidth(), h = b:GetHeight(),
        texPath = tex and tex.texPath or "", coords = tex and tex.coords or nil,
        marked = item.mark and item.mark:IsShown() or false,
        riichi = d.tipLines[1] == "立直宣言牌",
      }
    end
  end
  eq(#river, 44, "all 44 river tiles are drawn for four players with 11 discards each")

  local left, right, top, bottom = {}, {}, {}, {}
  for _, r in ipairs(river) do
    if r.x < 400 then left[#left + 1] = r
    elseif r.x > 650 then right[#right + 1] = r
    elseif r.y < 300 then top[#top + 1] = r
    else bottom[#bottom + 1] = r end
  end
  eq(#left, 11, "left neighbour river has 11 tiles"); eq(#right, 11, "right neighbour river has 11 tiles")
  eq(#top, 11, "top river remains a horizontal 7-per-row layout"); eq(#bottom, 11, "bottom river remains a horizontal 7-per-row layout")
  local function countAtY(list, y)
    local n = 0
    for _, r in ipairs(list) do if r.y == y then n = n + 1 end end
    return n
  end
  -- Horizontal rivers start against the table centre and grow outward: top's
  -- first row is y230 (seven), second y190 (four); bottom's first row is y440
  -- (seven), second y480 (four). Each row reads left-to-right for its owner:
  -- top is mirrored horizontally on screen, bottom uses normal screen order.
  eq(countAtY(top, 230), 7, "top river fills the center-side row y230 first with seven tiles")
  eq(countAtY(top, 190), 4, "top river second row y190 extends outward toward the top player")
  eq(countAtY(bottom, 440), 7, "bottom river fills the center-side row y440 first with seven tiles")
  eq(countAtY(bottom, 480), 4, "bottom river second row y480 extends outward toward the bottom player")
  eq(countAtY(top, 142), 0, "top river no longer starts in the old outer row y142")
  eq(countAtY(bottom, 520), 0, "bottom river no longer starts in the old outer row y520")

  -- Side rivers use the derived landscape tiles_river.tga atlas rotated 90 degrees:
  -- left neighbour = clockwise bank (u < 0.5), right neighbour = counter-clockwise
  -- bank (u >= 0.5). Horizontal top/bottom rivers keep upright tiles.tga.
  for _, r in ipairs(left) do
    check(r.w == 37 and r.h == 28, "left neighbour tile is a 37x28 sideways landscape tile", tostring(r.w) .. "x" .. tostring(r.h))
    check(r.texPath:find("tiles_river.tga", 1, true) ~= nil, "left neighbour uses the rotated tiles_river atlas", r.texPath)
    check(r.coords ~= nil and r.coords[1] < 0.47 and r.coords[2] <= 0.47, "left neighbour tile comes from the clockwise bank", r.coords and tostring(r.coords[1]) .. ".." .. tostring(r.coords[2]))
  end
  for _, r in ipairs(right) do
    check(r.w == 37 and r.h == 28, "right neighbour tile is a 37x28 sideways landscape tile", tostring(r.w) .. "x" .. tostring(r.h))
    check(r.texPath:find("tiles_river.tga", 1, true) ~= nil, "right neighbour uses the rotated tiles_river atlas", r.texPath)
    check(r.coords ~= nil and r.coords[1] >= 0.5 and r.coords[2] <= 0.97, "right neighbour tile comes from the counter-clockwise bank", r.coords and tostring(r.coords[1]) .. ".." .. tostring(r.coords[2]))
  end
  for _, r in ipairs(top) do
    check(r.w == 28 and r.h == 37, "top river tile remains 28x37 upright", tostring(r.w) .. "x" .. tostring(r.h))
    check(r.texPath:find("tiles.tga", 1, true) ~= nil and r.texPath:find("tiles_river.tga", 1, true) == nil, "top river uses the original upright atlas", r.texPath)
  end
  for _, r in ipairs(bottom) do
    check(r.w == 28 and r.h == 37, "bottom river tile remains 28x37 upright", tostring(r.w) .. "x" .. tostring(r.h))
    check(r.texPath:find("tiles.tga", 1, true) ~= nil and r.texPath:find("tiles_river.tga", 1, true) == nil, "bottom river uses the original upright atlas", r.texPath)
  end

  local function byX(list, x, topFirst)
    local out = {}
    for _, r in ipairs(list) do if r.x == x then out[#out + 1] = r end end
    table.sort(out, function(a, b)
      if topFirst then return a.y < b.y end -- top (smallest y) first
      return a.y > b.y -- bottom (largest y) first
    end)
    return out
  end
  -- Left neighbour (上家): inner column first, top-down on screen (= their own
  -- left-to-right), then outer column top-down; partial outer column top-aligned.
  local lInner, lOuter = byX(left, 305, true), byX(left, 265, true)
  eq(#lInner, 6, "left river inner column holds the first six sideways tiles"); eq(#lOuter, 5, "left river outer column holds the next five tiles")
  -- Right neighbour (下家): inner column first, bottom-up on screen (= their own
  -- left-to-right), then outer column bottom-up; partial outer column bottom-aligned.
  local rInner, rOuter = byX(right, 682, false), byX(right, 722, false)
  eq(#rInner, 6, "right river inner column holds the first six sideways tiles"); eq(#rOuter, 5, "right river outer column holds the next five tiles")

  -- Landscape rows y = 260 + r*31. Left: first six go top→bottom (260..415),
  -- then the outer five top→bottom (260..384). Right: first six go bottom→top
  -- (415..260), then the outer five bottom→top (415..291).
  local lYsInner6 = { 260, 291, 322, 353, 384, 415 }
  local lYsOuter5 = { 260, 291, 322, 353, 384 }
  local rYsInner6 = { 415, 384, 353, 322, 291, 260 }
  local rYsOuter5 = { 415, 384, 353, 322, 291 }
  for idx, spec in ipairs({ { lInner, lYsInner6 }, { lOuter, lYsOuter5 } }) do
    local cols, ys = spec[1], spec[2]
    for i = 1, #ys do
      local tile = cols[i]
      check(tile ~= nil and tile.y == ys[i], "left river " .. (idx == 1 and "inner" or "outer") .. " column discard " .. i .. " y=" .. ys[i], tile and tile.y)
    end
  end
  for idx, spec in ipairs({ { rInner, rYsInner6 }, { rOuter, rYsOuter5 } }) do
    local cols, ys = spec[1], spec[2]
    for i = 1, #ys do
      local tile = cols[i]
      check(tile ~= nil and tile.y == ys[i], "right river " .. (idx == 1 and "inner" or "outer") .. " column discard " .. i .. " y=" .. ys[i], tile and tile.y)
    end
  end
  check(lYsOuter5[1] == 260 and lYsInner6[6] == 415, "left outer second column is top-aligned while inner column spans all six sideways rows")
  check(rYsOuter5[1] == 415 and rYsInner6[6] == 260, "right outer second column is bottom-aligned while inner column spans all six sideways rows")

  local function markedAt(list, x, y)
    for _, r in ipairs(list) do
      if r.x == x and r.y == y and r.marked then return true end
    end
    return false
  end
  check(markedAt(left, 305, 260), "left river discard 1 sits at top of inner column (owner's visual left)")
  check(markedAt(left, 265, 260), "left river discard 7 starts top-aligned outer column at top (owner's visual left)")
  check(not markedAt(left, 305, 415) and not markedAt(left, 265, 415), "left river marks are no longer at the bottom row")
  check(markedAt(right, 682, 260), "right river discard 6 sits at top of full inner column")
  check(markedAt(right, 722, 291), "right river discard 11 sits at top of the bottom-aligned outer column, one row below the block top")
  check(markedAt(bottom, 405, 440), "bottom owner's discard 1 starts at screen left of first row")
  check(markedAt(bottom, 405, 480), "bottom owner's discard 8 starts at screen left of second row")
  check(markedAt(top, 579, 230), "top owner's discard 1 starts at screen right (their visual left) of first row")
  check(markedAt(top, 579, 190), "top owner's discard 8 starts at screen right (their visual left) of second row")
  check(not markedAt(top, 405, 230) and not markedAt(top, 405, 190), "top river discards no longer start at screen left")
  -- Re-drawing the same state must not duplicate or shift side-river tiles.
  App:Refresh()
  local again = 0
  for _, item in ipairs(tableUI.pool.items) do
    local b = item.frame; local d = b.data
    if b:IsShown() and d and d.tipLines and (d.tipLines[1] == "牌河弃牌" or d.tipLines[1] == "立直宣言牌") then again = again + 1 end
  end
  eq(again, 44, "river redraw keeps exactly 44 visible river tiles")
end

print(string.format("UI RIVER: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
