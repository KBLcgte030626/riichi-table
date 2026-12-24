-- Riichi Table - hand shapes, waits, shanten and decomposition (pure Lua)
local addonName, NS = ...
local Hand = {}
NS.Hand = Hand

local TILES = NS.TILES

function Hand.typeOf(id) return math.floor(id / 4) + 1 end
function Hand.isRedId(id) return id == 16 or id == 52 or id == 88 end
function Hand.isRedTile(id, aka) return aka ~= false and Hand.isRedId(id) end
function Hand.suitOf(t) if t <= 9 then return 1 elseif t <= 18 then return 2 elseif t <= 27 then return 3 else return 4 end end
function Hand.numOf(t) if t <= 27 then return (t - 1) % 9 + 1 else return 0 end end
function Hand.tileFrom(suit, num) return (suit - 1) * 9 + num end
function Hand.isSimpleType(t) return t <= 27 and Hand.numOf(t) >= 2 and Hand.numOf(t) <= 8 end
function Hand.isTerminalType(t) return t <= 27 and (Hand.numOf(t) == 1 or Hand.numOf(t) == 9) end
function Hand.isHonorType(t) return t >= 28 end
function Hand.isTerminalOrHonor(t) return t >= 28 or Hand.isTerminalType(t) end
function Hand.tileName(id, aka)
  local t = Hand.typeOf(id)
  local info = TILES[t]
  if not info then return "?" end
  if Hand.isRedTile(id, aka) then return "赤" .. info.name end
  return info.name
end

function Hand.idsToCounts(ids)
  local c = {}
  for t = 1, 34 do c[t] = 0 end
  for i = 1, #ids do
    local t = Hand.typeOf(ids[i])
    c[t] = c[t] + 1
  end
  return c
end

function Hand.countsCopy(c)
  local out = {}
  for t = 1, 34 do out[t] = c[t] or 0 end
  return out
end

function Hand.copyCounts(c) return Hand.countsCopy(c) end

function Hand.countsTotal(c)
  local n = 0
  for t = 1, 34 do n = n + (c[t] or 0) end
  return n
end

function Hand.insertSorted(hand, id)
  hand[#hand + 1] = id
  local function key(x) return Hand.typeOf(x) * 4 + (x % 4) end
  table.sort(hand, function(a, b) return key(a) < key(b) end)
end

function Hand.sortHand(hand)
  local function key(x) return Hand.typeOf(x) * 4 + (x % 4) end
  table.sort(hand, function(a, b) return key(a) < key(b) end)
end

-- Remove the first matching physical tile id from an array. Returns true on success.
function Hand.removeTile(hand, id)
  for i = 1, #hand do
    if hand[i] == id then
      table.remove(hand, i)
      return true
    end
  end
  return false
end

-- Remove n copies of a type from a hand (lowest ids first). Returns array of removed ids or nil.
function Hand.removeTypeCopies(hand, t, n)
  local removed = {}
  for i = 1, #hand do
    if #removed < n and Hand.typeOf(hand[i]) == t then removed[#removed + 1] = hand[i] end
  end
  if #removed < n then return nil end
  for k = 1, #removed do Hand.removeTile(hand, removed[k]) end
  return removed
end

function Hand.countTypeInHand(hand, t)
  local n = 0
  for i = 1, #hand do if Hand.typeOf(hand[i]) == t then n = n + 1 end end
  return n
end

-- Standard (4 melds + pair) complete shape test. counts excludes meld tiles; meldCount counts fixed melds.
local function formSets(c, need)
  if need == 0 then
    for i = 1, 34 do if c[i] ~= 0 then return false end end
    return true
  end
  local i = 1
  while i <= 34 and c[i] == 0 do i = i + 1 end
  if i > 34 then return false end
  if c[i] >= 3 then
    c[i] = c[i] - 3
    if formSets(c, need - 1) then c[i] = c[i] + 3; return true end
    c[i] = c[i] + 3
  end
  local n = (i - 1) % 9 + 1
  if i <= 27 and n <= 7 and c[i + 1] > 0 and c[i + 2] > 0 then
    c[i] = c[i] - 1; c[i + 1] = c[i + 1] - 1; c[i + 2] = c[i + 2] - 1
    if formSets(c, need - 1) then
      c[i] = c[i] + 1; c[i + 1] = c[i + 1] + 1; c[i + 2] = c[i + 2] + 1
      return true
    end
    c[i] = c[i] + 1; c[i + 1] = c[i + 1] + 1; c[i + 2] = c[i + 2] + 1
  end
  return false
end

function Hand.isStandardWin(counts, meldCount)
  meldCount = meldCount or 0
  local need = 4 - meldCount
  if need < 0 then return false end
  local total = 0
  for t = 1, 34 do total = total + (counts[t] or 0) end
  if total ~= need * 3 + 2 then return false end
  local c = Hand.countsCopy(counts)
  for p = 1, 34 do
    if c[p] >= 2 then
      c[p] = c[p] - 2
      if formSets(c, need) then c[p] = c[p] + 2; return true end
      c[p] = c[p] + 2
    end
  end
  return false
end

function Hand.isChiitoi(counts)
  local pairs, total = 0, 0
  for t = 1, 34 do
    local n = counts[t] or 0
    total = total + n
    if n == 2 then pairs = pairs + 1 elseif n ~= 0 then return false end
  end
  return total == 14 and pairs == 7
end

local function isKokushiType(t)
  return t == 1 or t == 9 or t == 10 or t == 18 or t == 19 or t == 27 or (t >= 28 and t <= 34)
end

function Hand.isKokushi(counts)
  local total, kinds, hasPair = 0, 0, false
  for t = 1, 34 do
    local n = counts[t] or 0
    total = total + n
    if isKokushiType(t) then
      if n > 0 then kinds = kinds + 1 end
      if n >= 2 then hasPair = true end
      if n > 2 then return false end
    elseif n > 0 then return false end
  end
  return total == 14 and kinds == 13 and hasPair
end

function Hand.isWinningShape(counts, meldCount)
  meldCount = meldCount or 0
  if meldCount == 0 and (Hand.isChiitoi(counts) or Hand.isKokushi(counts)) then return true end
  return Hand.isStandardWin(counts, meldCount)
end

-- All tile types that complete the given concealed counts (13-tile equivalent when tenpai).
function Hand.getWaits(counts, meldCount)
  meldCount = meldCount or 0
  local waits = {}
  local total = 0
  for t = 1, 34 do total = total + (counts[t] or 0) end
  local wantTotal = 3 * (4 - meldCount) + 1
  if total ~= wantTotal then return waits end
  local c = Hand.countsCopy(counts)
  for t = 1, 34 do
    if c[t] < 4 then
      c[t] = c[t] + 1
      if Hand.isWinningShape(c, meldCount) then waits[#waits + 1] = t end
      c[t] = c[t] - 1
    end
  end
  return waits
end

function Hand.isTenpai(counts, meldCount)
  return #Hand.getWaits(counts, meldCount) > 0
end

function Hand.waitsFromIds(ids, meldCount)
  return Hand.getWaits(Hand.idsToCounts(ids), meldCount or 0)
end

function Hand.waitsNames(waits, sep)
  sep = sep or " "
  local out = {}
  for i = 1, #waits do out[#out + 1] = TILES[waits[i]].name end
  return table.concat(out, sep)
end

-- Shanten: -1 = complete (with one extra tile when 14), 0 = tenpai, higher = further away.
function Hand.shanten(counts, meldCount)
  meldCount = meldCount or 0
  local best = 8
  if meldCount < 0 or meldCount > 4 then return 8 end

  -- Regular shape (DFS over blocks)
  local c = Hand.countsCopy(counts)
  local function dfs(idx, melds, tatsu, pair)
    local totalM = meldCount + melds
    local tt = tatsu
    local cap = 4 - totalM
    if tt > cap then tt = cap end
    local val = 8 - 2 * totalM - tt - pair
    if val < best then best = val end
    if best == -1 then return end
    local i = idx
    while i <= 34 and c[i] == 0 do i = i + 1 end
    if i > 34 then return end
    -- isolated / surplus tile: ignore one copy
    c[i] = c[i] - 1
    dfs(i, melds, tatsu, pair)
    c[i] = c[i] + 1
    if best == -1 then return end
    local n = (i - 1) % 9 + 1
    -- complete triplet
    if c[i] >= 3 and totalM < 4 then
      c[i] = c[i] - 3
      dfs(i, melds + 1, tatsu, pair)
      c[i] = c[i] + 3
      if best == -1 then return end
    end
    -- complete sequence
    if i <= 27 and n <= 7 and c[i + 1] > 0 and c[i + 2] > 0 and totalM < 4 then
      c[i] = c[i] - 1; c[i + 1] = c[i + 1] - 1; c[i + 2] = c[i + 2] - 1
      dfs(i, melds + 1, tatsu, pair)
      c[i] = c[i] + 1; c[i + 1] = c[i + 1] + 1; c[i + 2] = c[i + 2] + 1
      if best == -1 then return end
    end
    -- pair as head
    if c[i] >= 2 and pair == 0 then
      c[i] = c[i] - 2
      dfs(i, melds, tatsu, 1)
      c[i] = c[i] + 2
      if best == -1 then return end
    end
    local canTaatsu = (tatsu < 4 - totalM)
    if canTaatsu then
      -- pair as an incomplete set
      if c[i] >= 2 then
        c[i] = c[i] - 2
        dfs(i, melds, tatsu + 1, pair)
        c[i] = c[i] + 2
        if best == -1 then return end
      end
      -- adjacent two-sided / edge taatsu
      if i <= 27 and n <= 8 and c[i + 1] > 0 then
        c[i] = c[i] - 1; c[i + 1] = c[i + 1] - 1
        dfs(i, melds, tatsu + 1, pair)
        c[i] = c[i] + 1; c[i + 1] = c[i + 1] + 1
        if best == -1 then return end
      end
      -- gap taatsu
      if i <= 27 and n <= 7 and c[i + 2] > 0 then
        c[i] = c[i] - 1; c[i + 2] = c[i + 2] - 1
        dfs(i, melds, tatsu + 1, pair)
        c[i] = c[i] + 1; c[i + 2] = c[i + 2] + 1
        if best == -1 then return end
      end
    end
  end
  dfs(1, 0, 0, 0)

  if meldCount == 0 then
    -- Seven pairs
    local pairs, kinds = 0, 0
    for t = 1, 34 do
      local n = counts[t] or 0
      if n >= 1 then kinds = kinds + 1 end
      if n >= 2 then pairs = pairs + 1 end
    end
    local chiitoi = 6 - pairs + math.max(0, 7 - kinds)
    if chiitoi < best then best = chiitoi end
    -- Thirteen orphans
    local kindsK, hasPairK = 0, false
    for t = 1, 34 do
      if isKokushiType(t) then
        local n = counts[t] or 0
        if n > 0 then kindsK = kindsK + 1 end
        if n >= 2 then hasPairK = true end
      end
    end
    local kokushi = 13 - kindsK - (hasPairK and 1 or 0)
    if kokushi < best then best = kokushi end
  end
  return best
end

-- Enumerate every standard decomposition of concealed counts into pair + groups.
-- Result items: { pair = type, groups = { {kind="shuntsu", start=n, types={t,t+1,t+2}}, {kind="triplet", t=type, types={t,t,t}} } }
function Hand.decomposeStandard(counts, meldCount)
  meldCount = meldCount or 0
  local need = 4 - meldCount
  local out = {}
  if need < 0 then return out end
  local total = 0
  for t = 1, 34 do total = total + (counts[t] or 0) end
  if total ~= need * 3 + 2 then return out end
  local base = Hand.countsCopy(counts)
  local function rec(c, left, groups, pair)
    if left == 0 then
      for i = 1, 34 do if c[i] ~= 0 then return end end
      local gcopy = {}
      for k = 1, #groups do gcopy[k] = groups[k] end
      out[#out + 1] = { pair = pair, groups = gcopy }
      return
    end
    local i = 1
    while i <= 34 and c[i] == 0 do i = i + 1 end
    if i > 34 then return end
    if c[i] >= 3 then
      c[i] = c[i] - 3
      groups[#groups + 1] = { kind = "triplet", t = i, types = { i, i, i } }
      rec(c, left - 1, groups, pair)
      groups[#groups] = nil
      c[i] = c[i] + 3
    end
    local n = (i - 1) % 9 + 1
    if i <= 27 and n <= 7 and c[i + 1] > 0 and c[i + 2] > 0 then
      c[i] = c[i] - 1; c[i + 1] = c[i + 1] - 1; c[i + 2] = c[i + 2] - 1
      groups[#groups + 1] = { kind = "shuntsu", start = n, types = { i, i + 1, i + 2 } }
      rec(c, left - 1, groups, pair)
      groups[#groups] = nil
      c[i] = c[i] + 1; c[i + 1] = c[i + 1] + 1; c[i + 2] = c[i + 2] + 1
    end
  end
  local c = Hand.countsCopy(base)
  for p = 1, 34 do
    if c[p] >= 2 then
      c[p] = c[p] - 2
      rec(c, need, {}, p)
      c[p] = c[p] + 2
    end
  end
  return out
end

-- Classify the wait when a sequence [start, start+1, start+2] is completed by winNum.
-- returns "ryanmen", "kanchan" or "penchan"
function Hand.sequenceWait(startNum, winNum)
  if winNum == startNum + 1 then return "kanchan" end
  if winNum == startNum + 2 then
    if startNum == 1 then return "penchan" else return "ryanmen" end
  end
  if startNum == 7 then return "penchan" else return "ryanmen" end
end

return Hand
