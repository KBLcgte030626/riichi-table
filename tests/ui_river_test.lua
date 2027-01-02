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
local function discard(tile, marked) return { tile = tile, riichi = false, mark = marked and true or false } end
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
    if r.x < 413 then left[#left + 1] = r
    elseif r.x >= 611 then right[#right + 1] = r
    elseif r.y < 300 then top[#top + 1] = r
    else bottom[#bottom + 1] = r end
  end
  eq(#left, 11, "left neighbour river has 11 tiles"); eq(#right, 11, "right neighbour river has 11 tiles")
  eq(#top, 11, "top river uses the compact 8-per-row horizontal layout"); eq(#bottom, 11, "bottom river uses the compact 8-per-row horizontal layout")
  local function countAtY(list, y)
    local n = 0
    for _, r in ipairs(list) do if r.y == y then n = n + 1 end end
    return n
  end
  -- Compact Soul-style horizontal rivers sit between the top/bottom dora and
  -- riichi-stick slots: 8 tiles per row, 3 rows max, 22x30 upright tiles.
  -- Top's center-side row is y201 (above riichi slot y232); bottom's is y476
  -- (below riichi slot y459..472). Each row reads left-to-right for its owner:
  -- top is mirrored horizontally on screen, bottom uses normal screen order.
  eq(countAtY(top, 201), 8, "top river fills its center-side row y201 first with eight tiles")
  eq(countAtY(top, 170), 3, "top river second row y170 extends outward toward the top player")
  eq(countAtY(bottom, 476), 8, "bottom river fills its center-side row y476 first with eight tiles")
  eq(countAtY(bottom, 507), 3, "bottom river second row y507 extends outward toward the bottom player")
  eq(countAtY(top, 139), 0, "top river keeps its third row y139 clear for this 11-discard fixture")
  eq(countAtY(bottom, 538), 0, "bottom river keeps its third row y538 clear for this 11-discard fixture")
  eq(countAtY(top, 232), 0, "top river leaves the riichi-stick slot row y232 clear")
  eq(countAtY(bottom, 476) + countAtY(bottom, 507) + countAtY(bottom, 538), 11, "bottom river uses at most three compact rows")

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
    check(r.w == 22 and r.h == 30, "top river tile is a compact 22x30 upright tile", tostring(r.w) .. "x" .. tostring(r.h))
    check(r.texPath:find("tiles.tga", 1, true) ~= nil and r.texPath:find("tiles_river.tga", 1, true) == nil, "top river uses the original upright atlas", r.texPath)
  end
  for _, r in ipairs(bottom) do
    check(r.w == 22 and r.h == 30, "bottom river tile is a compact 22x30 upright tile", tostring(r.w) .. "x" .. tostring(r.h))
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
  local lInner, lOuter = byX(left, 350, true), byX(left, 310, true)
  eq(#lInner, 6, "left river inner column holds the first six sideways tiles"); eq(#lOuter, 5, "left river outer column holds the next five tiles")
  -- Right neighbour (下家): inner column first, bottom-up on screen (= their own
  -- left-to-right), then outer column bottom-up; partial outer column bottom-aligned.
  local rInner, rOuter = byX(right, 638, false), byX(right, 678, false)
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
  check(markedAt(left, 350, 260), "left river discard 1 sits at top of inner column (owner's visual left)")
  check(markedAt(left, 310, 260), "left river discard 7 starts top-aligned outer column at top (owner's visual left)")
  check(not markedAt(left, 350, 415) and not markedAt(left, 310, 384), "left river marks are no longer at the bottom row")
  check(markedAt(right, 638, 260), "right river discard 6 sits at top of full inner column")
  check(markedAt(right, 678, 291), "right river discard 11 sits at top of the bottom-aligned outer column, one row below the block top")
  check(markedAt(bottom, 421, 476), "bottom owner's discard 1 starts at screen left of first row")
  check(markedAt(bottom, 582, 476), "bottom owner's discard 8 is the eighth tile of the first 8-wide row")
  check(markedAt(top, 582, 201), "top owner's discard 1 starts at screen right (their visual left) of first row")
  check(markedAt(top, 421, 201), "top owner's discard 8 is the eighth tile of the first 8-wide row at screen left")
  check(not markedAt(top, 421, 170) and not markedAt(top, 582, 170), "top second row does not start at the first-row edges")
  -- Re-drawing the same state must not duplicate or shift side-river tiles.
  App:Refresh()
  local again = 0
  for _, item in ipairs(tableUI.pool.items) do
    local b = item.frame; local d = b.data
    if b:IsShown() and d and d.tipLines and (d.tipLines[1] == "牌河弃牌" or d.tipLines[1] == "立直宣言牌") then again = again + 1 end
  end
  eq(again, 44, "river redraw keeps exactly 44 visible river tiles")
end

print("== Soul-style table chrome: top-left dora, central winds/scores, riichi sticks on table ==")
do
  local g = Game.new(990103, ses.room.members, rules)
  local own14 = fillerHand(); own14[#own14 + 1] = cid(34, 1)
  local f = fillerHand()
  setupState(g, {
    phase = "discard", turnSeat = 1, drawnTile = nil,
    hands = { own14, Util.arrayCopy(f), Util.arrayCopy(f), Util.arrayCopy(f) },
    discards = { {}, {}, {}, {} }, doraIndicators = { cid(4, 1), cid(13, 1), cid(22, 1) },
    scores = { 25000, 35000, 15000, 5000 }, liveWall = dummyWall(20, 31),
  })
  g.state.roundWind = 1; g.state.handNumber = 3; g.state.dealerSeat = 2
  g.state.honba = 1; g.state.riichiSticks = 4
  g.state.riichi = { 1, 2, 0, 1 }
  g.state.handSerial = 3
  ses.game = g; ses.gameId = "GSOULTABLE"; ses.seq = 1; ses.mySeat = 1
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  tableUI:ResetThinkClock(); tableUI.hoverType = nil
  App:Refresh()

  -- Centre console: round / wall / counters and all four seat winds+scores.
  eq(tableUI.roundLabel:GetText(), "南3局", "centre console shows the round and hand number")
  eq(tableUI.wallLabel:GetText(), "余牌 20", "centre console shows the remaining wall")
  eq(tableUI.centerMeta:GetText(), "本场 1 · 供托 4", "centre console shows honba and riichi-stick pot")
  eq(tableUI.honbaLabel:GetText(), "×1", "top-left dora panel shows the honba count")
  eq(tableUI.sticksLabel:GetText(), "×4", "top-left dora panel shows the riichi-stick count")
  -- Relative to bottom seat1: right=seat2 (dealer), top=seat3, left=seat4.
  eq(tableUI.centerWind.bottom:GetText(), "北", "bottom centre wind is North for seat1 vs dealer seat2")
  eq(tableUI.centerWind.right:GetText(), "东", "right centre wind is East for the dealer")
  eq(tableUI.centerWind.top:GetText(), "南", "top centre wind is South")
  eq(tableUI.centerWind.left:GetText(), "西", "left centre wind is West")
  eq(tableUI.centerScore.bottom:GetText(), "25000", "bottom centre score")
  eq(tableUI.centerScore.top:GetText(), "15000", "top centre score")
  eq(tableUI.centerScore.bottom.fontSize, 18, "bottom centre score uses the unified 18px font")
  eq(tableUI.centerScore.top.fontSize, 18, "top centre score uses the unified 18px font")
  for _, pos in ipairs({"top", "left", "right", "bottom"}) do
    check(not tableUI.pos[pos].wind:IsShown() and not tableUI.pos[pos].score:IsShown(), "old " .. pos .. " panel wind/score are replaced by the centre console")
  end
  -- Left/right scores are a whole horizontal number rotated 90 degrees; the
  -- glyphs are stacked top-to-bottom as pre-rotated textures (no FontStrings,
  -- no newline or custom-field reliance that can clip in the live client).
  local digitChars = "0123456789-"
  local function visibleScoreDigits(pos)
    local out = {}
    for i, tex in ipairs(tableUI.centerScoreDigits[pos] or {}) do
      if tex:IsShown() then
        local rb = tex:Resolve()
        local coords = tex.coords or { 0, 1, 0, 1 }
        local idx = math.floor(coords[1] * 11 + 0.5)
        out[#out + 1] = {
          char = digitChars:sub(idx + 1, idx + 1), index = i,
          x = math.floor(rb.left + 0.5), y = math.floor(rb.top + 0.5), w = tex:GetWidth(), h = tex:GetHeight(),
          texPath = tex.texPath or "", tint = tex.tint or { 1, 1, 1, 1 },
        }
      end
    end
    return out
  end
  local function digitsText(list)
    local chars = {}
    for _, d in ipairs(list) do chars[#chars + 1] = d.char end
    return table.concat(chars)
  end
  check(not tableUI.centerScore.left:IsShown() and not tableUI.centerScore.right:IsShown(), "left/right score FontStrings are hidden (no clipped line breaks)")
  eq(#tableUI.centerScoreDigits.left, 8, "eight rotated digit slots exist for the left score")
  eq(#tableUI.centerScoreDigits.right, 8, "eight rotated digit slots exist for the right score")
  local leftDigits, rightDigits = visibleScoreDigits("left"), visibleScoreDigits("right")
  eq(digitsText(leftDigits), "5000", "left score reads top-to-bottom as 5000")
  eq(digitsText(rightDigits), "35000", "right score reads top-to-bottom as 35000")
  eq(#leftDigits, 4, "left score uses four visible glyph cells, extras hidden"); eq(#rightDigits, 5, "right score uses five visible glyph cells, extras hidden")
  check(leftDigits[4].index == 4 and not tableUI.centerScoreDigits.left[5]:IsShown(), "left score hides unused digit cells after the number")
  for i, d in ipairs(leftDigits) do
    check(d.texPath:find("score_digits.tga", 1, true) ~= nil, "left score glyph " .. i .. " uses the rotated digit atlas")
    eq(d.x, 434, "left score glyph " .. i .. " is centred in the left score box")
    eq(d.y, 329 + (i - 1) * 11, "left score glyph " .. i .. " stacks top-to-bottom at 11px steps")
    check(d.w == 22 and d.h == 11, "left score glyph " .. i .. " is 22x11 (same 18px font, rotated)")
    check(math.abs(d.tint[1] - 0.96) < 0.01 and math.abs(d.tint[2] - 0.92) < 0.01, "left score glyph uses cream colour by default")
  end
  for i, d in ipairs(rightDigits) do
    check(d.texPath:find("score_digits.tga", 1, true) ~= nil, "right score glyph " .. i .. " uses the rotated digit atlas")
    eq(d.x, 568, "right score glyph " .. i .. " is centred in the right score box")
    eq(d.y, 323 + (i - 1) * 11, "right score glyph " .. i .. " stacks top-to-bottom at 11px steps")
    check(d.w == 22 and d.h == 11, "right score glyph " .. i .. " is 22x11 (same 18px font, rotated)")
  end

  -- Negative scores use the rotated minus glyph and red tint, then restore.
  g.state.scores[2] = -2500
  App:Refresh()
  local negDigits = visibleScoreDigits("right")
  eq(digitsText(negDigits), "-2500", "negative right score reads top-to-bottom including the rotated minus")
  eq(#negDigits, 5, "negative right score uses five glyphs")
  eq(negDigits[1].char, "-", "minus glyph is first (top) for a negative score")
  check(math.abs(negDigits[1].tint[1] - 0.93) < 0.01 and negDigits[1].tint[2] < 0.5, "negative score glyphs are red")
  g.state.scores[2] = 35000
  App:Refresh()

  -- Six-digit scores fit on all four seats; side boxes stay within their 84px height.
  g.state.scores = { 123456, 987654, 250000, 654321 }
  App:Refresh()
  eq(tableUI.centerScore.bottom:GetText(), "123456", "six-digit bottom score is not clipped")
  eq(tableUI.centerScore.top:GetText(), "250000", "six-digit top score is not clipped")
  local left6, right6 = visibleScoreDigits("left"), visibleScoreDigits("right")
  eq(digitsText(left6), "654321", "six-digit left score reads top-to-bottom")
  eq(digitsText(right6), "987654", "six-digit right score reads top-to-bottom")
  eq(#left6, 6, "six-digit left score uses six glyphs"); eq(#right6, 6, "six-digit right score uses six glyphs")
  for i, d in ipairs(left6) do
    eq(d.x, 434, "six-digit left glyph " .. i .. " is horizontally centred")
    eq(d.y, 318 + (i - 1) * 11, "six-digit left glyph " .. i .. " stacks top-to-bottom at 11px steps")
    check(d.w == 22 and d.h == 11 and d.y + d.h <= 393, "six-digit left glyph " .. i .. " stays inside the side score box")
  end
  for i, d in ipairs(right6) do
    eq(d.x, 568, "six-digit right glyph " .. i .. " is horizontally centred")
    eq(d.y, 318 + (i - 1) * 11, "six-digit right glyph " .. i .. " stacks top-to-bottom at 11px steps")
    check(d.w == 22 and d.h == 11 and d.y + d.h <= 393, "six-digit right glyph " .. i .. " stays inside the side score box")
  end
  check(not tableUI.centerScoreDigits.left[7]:IsShown() and not tableUI.centerScoreDigits.right[7]:IsShown(), "unused eighth/ninth slots stay hidden for six-digit scores")
  UI:Capture("score_six")

  -- Negative six-digit score uses seven glyphs and still fits the 84px side box.
  g.state.scores[2] = -123456
  App:Refresh()
  local neg6 = visibleScoreDigits("right")
  eq(digitsText(neg6), "-123456", "negative six-digit right score reads top-to-bottom")
  eq(#neg6, 7, "negative six-digit score uses seven glyphs (minus + six digits)")
  eq(neg6[1].y, 312, "negative six-digit score starts at y312 inside the box")
  check(neg6[7].y + neg6[7].h <= 393, "negative six-digit score bottom stays inside the score box")
  g.state.scores = { 25000, 35000, 15000, 5000 }
  App:Refresh()

  -- Top-left dora panel: 3 actual indicators + 2 orange unflipped slots.
  local realDora, backDora, sticks = {}, {}, {}
  for _, item in ipairs(tableUI.pool.items) do
    local b = item.frame; local d = b.data
    if b:IsShown() and d then
      local rb = b:Resolve()
      local rec = {
        x = math.floor(rb.left + 0.5), y = math.floor(rb.top + 0.5), w = math.floor(b:GetWidth() + 0.5), h = math.floor(b:GetHeight() + 0.5),
        texPath = d.tex and d.tex.texPath or "", title = d.tipTitle, meta = d.meta,
      }
      if d.tipTitle and d.tipTitle:find("^宝牌指示牌 · ") then realDora[#realDora + 1] = rec
      elseif d.tipTitle == "宝牌指示牌（未翻开）" then backDora[#backDora + 1] = rec
      elseif d.meta and d.meta.kind == "riichi_stick" then sticks[#sticks + 1] = rec end
    end
  end
  table.sort(realDora, function(a, b) return a.x < b.x end)
  table.sort(backDora, function(a, b) return a.x < b.x end)
  eq(#realDora, 3, "three visible dora indicators are drawn")
  eq(#backDora, 2, "the two unused kan-dora slots show orange backs")
  local expectedDoraX = { 26, 70, 114, 158, 202 }
  for i, r in ipairs(realDora) do
    eq(r.x, expectedDoraX[i], "visible dora indicator " .. i .. " sits in the top-left panel")
    eq(r.y, 72, "visible dora indicator " .. i .. " is at y72")
    check(r.w == 40 and r.h == 54, "visible dora indicator " .. i .. " is a 40x54 tile", tostring(r.w) .. "x" .. tostring(r.h))
    check(r.texPath:find("tiles.tga", 1, true) ~= nil, "visible dora indicator uses the tile atlas")
    check(r.x >= 14 and r.x + r.w <= 264 and r.y >= 64 and r.y + r.h <= 164, "visible dora indicator stays inside the top-left panel")
  end
  for i, r in ipairs(backDora) do
    eq(r.x, expectedDoraX[3 + i], "orange kan-dora slot " .. i .. " follows the visible indicators")
    eq(r.y, 72, "orange kan-dora slot " .. i .. " is aligned at y72")
    check(r.w == 40 and r.h == 54 and r.texPath:find("dora_slot.tga", 1, true) ~= nil, "unused dora slot uses the orange tile-back art")
  end

  -- Riichi sticks: active seat1 (bottom), seat2 (right), seat4 (left), plus one
  -- carried extra in the bottom slot; no top stick because seat3 is not riichi.
  eq(#sticks, 4, "four 1000-point riichi sticks are rendered on the table")
  eq(tableUI.riichiStickCount, 4, "visible stick count matches the game's riichi-stick total")
  local byPos, extras = {}, 0
  for _, s in ipairs(sticks) do
    byPos[s.meta.pos] = byPos[s.meta.pos] or {}
    table.insert(byPos[s.meta.pos], s)
    if s.meta.extra then extras = extras + 1 end
    eq(s.title, "立直棒 · 1000 点", "stick tooltip title")
  end
  eq(#(byPos.bottom or {}), 2, "bottom slot shows seat1's stick plus the carried extra")
  eq(#(byPos.right or {}), 1, "right slot shows seat2's riichi stick")
  eq(#(byPos.left or {}), 1, "left slot shows seat4's riichi stick")
  eq(#(byPos.top or {}), 0, "top slot has no stick because seat3 is not riichi")
  eq(extras, 1, "one carried extra stick is stacked in the bottom slot")
  check(tableUI.riichiGlow.bottom:IsShown() and tableUI.riichiGlow.right:IsShown() and tableUI.riichiGlow.left:IsShown(), "gold backlight shows under active riichi slots and carried bottom pile")
  check(not tableUI.riichiGlow.top:IsShown(), "no gold backlight in an inactive riichi slot")
  for _, s in ipairs(byPos.right or {}) do
    eq(s.x, 619, "right riichi stick is centred in its vertical slot")
    check(s.w == 12 and s.h == 52 and s.texPath:find("riichi_1000_v.tga", 1, true) ~= nil, "right riichi stick is vertical")
    check(s.y >= 308 and s.y + s.h <= 396, "right stick stays within the right slot")
  end
  for _, s in ipairs(byPos.left or {}) do
    eq(s.x, 392, "left riichi stick is centred in its vertical slot")
    check(s.w == 12 and s.h == 52 and s.texPath:find("riichi_1000_v.tga", 1, true) ~= nil, "left riichi stick is vertical")
    check(s.y >= 308 and s.y + s.h <= 396, "left stick stays within the left slot")
  end
  for _, s in ipairs(byPos.bottom or {}) do
    eq(s.x, 486, "bottom riichi stick is centred horizontally in its slot")
    check(s.w == 52 and s.h == 12 and s.texPath:find("riichi_1000.tga", 1, true) ~= nil, "bottom riichi stick is horizontal")
    check(s.y >= 459 and s.y + s.h <= 475, "bottom stick stays in the bottom slot area")
  end
  UI:Capture("soul_table")

  -- With no riichi declared / no carried sticks, no stick or glow remains.
  g.state.riichi = { 0, 0, 0, 0 }; g.state.riichiSticks = 0
  App:Refresh()
  local zero = 0
  for _, item in ipairs(tableUI.pool.items) do
    local b = item.frame; local d = b.data
    if b:IsShown() and d and d.meta and d.meta.kind == "riichi_stick" then zero = zero + 1 end
  end
  eq(zero, 0, "no riichi sticks are drawn when the pot is empty")
  eq(tableUI.riichiStickCount, 0, "table stick counter is zero with no riichi")
  for pos, glow in pairs(tableUI.riichiGlow) do check(not glow:IsShown(), "riichi glow " .. pos .. " is hidden with no riichi") end
end

print("== riichi declaration discards are sideways; a called declaration's next discard is sideways too ==")
do
  local g = Game.new(990104, ses.room.members, rules)
  local f = fillerHand(); local own = fillerHand(); own[#own + 1] = cid(34, 1)
  local D1, D2, D3, D4 = {}, {}, {}, {}
  for i = 1, 9 do
    -- Discard 2 = riichi declaration; discard 4 = sideways continuation after
    -- that declaration was called; all others are ordinary discards.
    D1[i] = { tile = cid(i, 1), riichi = (i == 2), riichiCarry = (i == 4), called = false }
    D2[i] = { tile = cid(i + 9, 2), riichi = (i == 2), riichiCarry = (i == 4), called = false }
    D3[i] = { tile = cid(i + 18, 3), riichi = (i == 2), riichiCarry = (i == 4), called = false }
    D4[i] = { tile = cid(i, 4), riichi = (i == 2), riichiCarry = (i == 4), called = false }
  end
  setupState(g, {
    phase = "discard", turnSeat = 2, drawnTile = nil,
    hands = { own, Util.arrayCopy(f), Util.arrayCopy(f), Util.arrayCopy(f) },
    discards = { D1, D2, D3, D4 }, liveWall = dummyWall(20, 31),
  })
  g.state.handSerial = 4
  ses.game = g; ses.gameId = "GRIICHI_SIDE"; ses.seq = 1; ses.mySeat = 1
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  tableUI:ResetThinkClock(); tableUI.hoverType = nil
  App:Refresh()

  local rivers, sideCount = {}, {}
  for _, item in ipairs(tableUI.pool.items) do
    local b = item.frame; local d = b.data
    if b:IsShown() and d and d.meta and d.meta.kind == "river" then
      local rb = b:Resolve()
      local rec = {
        seat = d.meta.seat, x = math.floor(rb.left + 0.5), y = math.floor(rb.top + 0.5),
        w = math.floor(b:GetWidth() + 0.5), h = math.floor(b:GetHeight() + 0.5),
        texPath = d.tex and d.tex.texPath or "", coords = d.tex and d.tex.coords,
        meta = d.meta, tip = d.tipLines or {}, title = d.tipTitle,
      }
      rivers[d.meta.seat] = rivers[d.meta.seat] or {}
      table.insert(rivers[d.meta.seat], rec)
      if d.meta.sideways then sideCount[d.meta.seat] = (sideCount[d.meta.seat] or 0) + 1 end
    end
  end
  eq(#(rivers[1] or {}), 9, "bottom has nine discards"); eq(#(rivers[2] or {}), 9, "right has nine discards")
  eq(#(rivers[3] or {}), 9, "top has nine discards"); eq(#(rivers[4] or {}), 9, "left has nine discards")
  for seat = 1, 4 do eq(sideCount[seat], 2, "seat " .. seat .. " has exactly two sideways discards (declaration + carry)") end

  local function pick(seat, kind)
    local out = nil
    for _, r in ipairs(rivers[seat] or {}) do
      if kind == "decl" and r.meta.riichiDecl then out = r end
      if kind == "carry" and r.meta.riichiCarry then out = r end
    end
    return out
  end

  -- Bottom: upright normal, sideways declaration/carry are 28x21 landscape using cw river atlas, centred on slots.
  local bd, bc = pick(1, "decl"), pick(1, "carry")
  check(bd and bd.x == 441 and bd.y == 480 and bd.w == 28 and bd.h == 21, "bottom riichi declaration is a 28x21 sideways tile", bd and (bd.x .. "," .. bd.y .. " " .. bd.w .. "x" .. bd.h))
  check(bc and bc.x == 487 and bc.y == 480 and bc.w == 28 and bc.h == 21, "bottom called-riichi carry discard is also sideways at the next slot", bc and (bc.x .. "," .. bc.y .. " " .. bc.w .. "x" .. bc.h))
  for _, r in ipairs({bd, bc}) do
    check(r.texPath:find("tiles_river.tga", 1, true) ~= nil and r.coords[1] < 0.47, "bottom riichi tiles use the clockwise sideways bank")
    check(r.tip[1] == (r.meta.riichiDecl and "立直宣言牌" or "立直宣言牌（被鸣后的下一张，横摆）"), "bottom riichi tile tooltip names declaration / carry")
  end

  -- Top: mirrored bank (ccw), same 28x21 size.
  local td, tc = pick(3, "decl"), pick(3, "carry")
  check(td and td.x == 556 and td.y == 205 and td.w == 28 and td.h == 21, "top riichi declaration is sideways at 28x21", td and (td.x .. "," .. td.y .. " " .. td.w .. "x" .. td.h))
  check(tc and tc.x == 510 and tc.y == 205 and tc.w == 28 and tc.h == 21, "top called-riichi carry discard is sideways too", tc and (tc.x .. "," .. tc.y .. " " .. tc.w .. "x" .. tc.h))
  for _, r in ipairs({td, tc}) do
    check(r.texPath:find("tiles_river.tga", 1, true) ~= nil and r.coords[1] >= 0.5, "top riichi tiles use the counter-clockwise sideways bank")
  end

  -- Right/left: normal discards are landscape 37x28; riichi makes them portrait 28x37 upright.
  local rd, rc = pick(2, "decl"), pick(2, "carry")
  check(rd and rd.x == 642 and rd.y == 379 and rd.w == 28 and rd.h == 37, "right riichi declaration is a 28x37 upright portrait tile", rd and (rd.x .. "," .. rd.y .. " " .. rd.w .. "x" .. rd.h))
  check(rc and rc.x == 642 and rc.y == 317 and rc.w == 28 and rc.h == 37, "right called-riichi carry discard is also portrait", rc and (rc.x .. "," .. rc.y .. " " .. rc.w .. "x" .. rc.h))
  local ld, lc = pick(4, "decl"), pick(4, "carry")
  check(ld and ld.x == 354 and ld.y == 286 and ld.w == 28 and ld.h == 37, "left riichi declaration is a 28x37 upright portrait tile", ld and (ld.x .. "," .. ld.y .. " " .. ld.w .. "x" .. ld.h))
  check(lc and lc.x == 354 and lc.y == 348 and lc.w == 28 and lc.h == 37, "left called-riichi carry discard is also portrait", lc and (lc.x .. "," .. lc.y .. " " .. lc.w .. "x" .. lc.h))
  for _, r in ipairs({rd, rc, ld, lc}) do
    check(r.texPath:find("tiles.tga", 1, true) ~= nil and r.texPath:find("tiles_river.tga", 1, true) == nil, "left/right riichi tiles use the upright portrait atlas")
  end

  -- All riichi tiles stay clear of their riichi-stick slots and neighbouring normal tiles remain normal.
  check(td.y + td.h <= 226 and tc.y + tc.h <= 226, "top riichi tiles stay above the top stick slot y232")
  check(bd.y >= 480 and bc.y >= 480, "bottom riichi tiles stay below the bottom stick slot y472")
  check(ld.x + ld.w <= 382 and rd.x >= 642, "side riichi tiles stay outside the left/right stick slots")
  local bottomNormal, sideNormal = 0, 0
  for _, r in ipairs(rivers[1] or {}) do
    if not r.meta.sideways then
      bottomNormal = bottomNormal + 1
      check(r.w == 22 and r.h == 30 and r.texPath:find("tiles.tga", 1, true) ~= nil and r.tip[1] == "牌河弃牌", "bottom ordinary discard stays 22x30 upright")
    end
  end
  for _, r in ipairs(rivers[4] or {}) do
    if not r.meta.sideways then
      sideNormal = sideNormal + 1
      check(r.w == 37 and r.h == 28 and r.texPath:find("tiles_river.tga", 1, true) ~= nil and r.tip[1] == "牌河弃牌", "left ordinary discard stays a 37x28 landscape tile")
    end
  end
  eq(bottomNormal, 7, "bottom has seven ordinary discards"); eq(sideNormal, 7, "left has seven ordinary discards")
  UI:Capture("riichi_sideways")
end

print(string.format("UI RIVER: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
