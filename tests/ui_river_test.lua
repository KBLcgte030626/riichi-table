-- Riichi Table - side-river layout UI test (upstream / downstream neighbours)
-- Verifies both side rivers use two columns of six, filled bottom-up, with a
-- partial second column bottom-aligned like the reference side-player view.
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

print("== side rivers: two columns x six rows, filled bottom-up, partial column bottom-aligned ==")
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
    D1[#D1 + 1] = discard(cid(t, 1))
    D2[#D2 + 1] = discard(cid((t + 5) % 34 + 1, 2), i == 6 or i == 11)
    D3[#D3 + 1] = discard(cid((t + 10) % 34 + 1, 3))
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
      river[#river + 1] = {
        x = math.floor(rb.left + 0.5), y = math.floor(rb.top + 0.5),
        w = b:GetWidth(), h = b:GetHeight(),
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

  local function byX(list, x)
    local out = {}
    for _, r in ipairs(list) do if r.x == x then out[#out + 1] = r end end
    table.sort(out, function(a, b) return a.y > b.y end) -- bottom (largest y) first
    return out
  end
  local lOuter, lInner = byX(left, 258), byX(left, 289)
  eq(#lOuter, 6, "left river outer column holds the first six discards"); eq(#lInner, 5, "left river inner column holds the next five discards")
  local rOuter, rInner = byX(right, 764), byX(right, 733)
  eq(#rOuter, 6, "right river outer column holds the first six discards"); eq(#rInner, 5, "right river inner column holds the next five discards")
  for _, r in ipairs(river) do check(r.w == 28 and r.h == 37, "river tile uses 28x37 upright tile card", tostring(r.w) .. "x" .. tostring(r.h)) end

  -- Expected geometry: columns read bottom -> top; second column starts at the
  -- bottom (y=431), not at the top (y=236). This mirrors the reference image.
  local ysOuter6 = { 431, 392, 353, 314, 275, 236 }
  local ysInner5 = { 431, 392, 353, 314, 275 }
  for idx, spec in ipairs({ { lOuter, ysOuter6 }, { lInner, ysInner5 } }) do
    local cols, ys = spec[1], spec[2]
    for i = 1, #ys do
      local tile = cols[i]
      check(tile ~= nil and tile.y == ys[i], "left river " .. (idx == 1 and "outer" or "inner") .. " column discard " .. i .. " y=" .. ys[i], tile and tile.y)
    end
  end
  for idx, spec in ipairs({ { rOuter, ysOuter6 }, { rInner, ysInner5 } }) do
    local cols, ys = spec[1], spec[2]
    for i = 1, #ys do
      local tile = cols[i]
      check(tile ~= nil and tile.y == ys[i], "right river " .. (idx == 1 and "outer" or "inner") .. " column discard " .. i .. " y=" .. ys[i], tile and tile.y)
    end
  end
  check(ysInner5[1] == 431 and ysOuter6[6] == 236, "second column is bottom-aligned while first column spans all six rows")

  local function markedAt(list, x, y)
    for _, r in ipairs(list) do
      if r.x == x and r.y == y and r.marked then return true end
    end
    return false
  end
  check(markedAt(left, 258, 431), "left river discard 1 sits at bottom of outer column")
  check(markedAt(left, 289, 431), "left river discard 7 starts second column at bottom, directly adjacent to discard 6 above")
  check(markedAt(right, 764, 236), "right river discard 6 sits at top of full outer column")
  check(markedAt(right, 733, 275), "right river discard 11 sits one row below the top in bottom-aligned inner column")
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
