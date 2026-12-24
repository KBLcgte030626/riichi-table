-- Riichi Table - lightweight heuristic AI (practice bots and host auto-play)
local addonName, NS = ...
local Hand = NS.Hand
local AI = {}
NS.AI = AI

local function countsAfterRemoval(counts, tileType, n)
  local c = Hand.countsCopy(counts)
  c[tileType] = c[tileType] - (n or 1)
  return c
end

local function bestShantenAfterDiscard(counts, meldCount)
  local best = 9
  for t = 1, 34 do
    if counts[t] > 0 then
      local c = countsAfterRemoval(counts, t, 1)
      local s = Hand.shanten(c, meldCount)
      if s < best then best = s end
    end
  end
  return best
end

-- Number of tiles that improve the current shanten. Exact for tenpai and 1-shanten;
-- candidates at 2+ shanten are ranked by shape heuristics instead (keeps the game smooth).
local function improvingCount(counts, meldCount, shanten)
  if shanten == 0 then
    local total = 0
    local waits = Hand.getWaits(counts, meldCount)
    for i = 1, #waits do total = total + (4 - (counts[waits[i]] or 0)) end
    return total
  end
  if shanten > 1 then return 0 end
  local total = 0
  local c = Hand.countsCopy(counts)
  for t = 1, 34 do
    local rem = 4 - (c[t] or 0)
    if rem > 0 then
      c[t] = c[t] + 1
      if Hand.shanten(c, meldCount) < shanten then total = total + rem end
      c[t] = c[t] - 1
    end
  end
  return total
end

local function tileKeepValue(game, tileId)
  local st = game.state
  local typ = Hand.typeOf(tileId)
  local keep = 0
  if Hand.isRedTile(tileId, st.rules.aka) then keep = keep + 5 end
  for i = 1, #st.doraIndicators do
    if NS.DORA_NEXT[Hand.typeOf(st.doraIndicators[i])] == typ then keep = keep + 2 end
  end
  return keep
end

local function discardDisposal(tileId)
  local typ = Hand.typeOf(tileId)
  if Hand.isHonorType(typ) then return 3 end
  if Hand.isTerminalType(typ) then return 2 end
  return 1
end

local function betterDiscard(cand, best)
  if not best then return true end
  if cand.shanten ~= best.shanten then return cand.shanten < best.shanten end
  if cand.ukeire ~= best.ukeire then return cand.ukeire > best.ukeire end
  if cand.keep ~= best.keep then return cand.keep < best.keep end
  if cand.disposal ~= best.disposal then return cand.disposal > best.disposal end
  return cand.tileType < best.tileType
end

local function buildCandidates(game, seat, actions, filterType)
  local st = game.state
  local counts = Hand.idsToCounts(st.hands[seat])
  local meldCount = #st.melds[seat]
  local cache = {}
  local cands = {}
  for i = 1, #actions do
    local a = actions[i]
    if a.type == filterType then
      local typ = Hand.typeOf(a.tile)
      local info = cache[typ]
      if not info then
        local c = countsAfterRemoval(counts, typ, 1)
        info = { counts = c, shanten = Hand.shanten(c, meldCount) }
        cache[typ] = info
      end
      cands[#cands + 1] = {
        action = a, tileType = typ, counts = info.counts, shanten = info.shanten,
        keep = tileKeepValue(game, a.tile), disposal = discardDisposal(a.tile),
      }
    end
  end
  -- Only compute ukeire for candidates at the minimum shanten (and at most 2-shanten).
  local minS = 9
  for i = 1, #cands do if cands[i].shanten < minS then minS = cands[i].shanten end end
  local ukCache = {}
  for i = 1, #cands do
    local cand = cands[i]
    if cand.shanten == minS then
      local key = tostring(cand.tileType) .. ":" .. tostring(minS)
      local uk = ukCache[key]
      if uk == nil then
        uk = improvingCount(cand.counts, meldCount, minS)
        ukCache[key] = uk
      end
      cand.ukeire = uk
    else
      cand.ukeire = -1
    end
  end
  return cands
end

local function chooseBestOfType(game, seat, actions, filterType)
  local cands = buildCandidates(game, seat, actions, filterType)
  local best
  for i = 1, #cands do if betterDiscard(cands[i], best) then best = cands[i] end end
  return best and best.action or nil
end

local function simulatePon(game, seat, tileId)
  local st = game.state
  local typ = Hand.typeOf(tileId)
  local counts = Hand.idsToCounts(st.hands[seat])
  if counts[typ] < 2 then return nil end
  local c = countsAfterRemoval(counts, typ, 2)
  return bestShantenAfterDiscard(c, #st.melds[seat] + 1)
end

local function simulateChi(game, seat, tileId, seqStart)
  local st = game.state
  local typ = Hand.typeOf(tileId)
  local suit = Hand.suitOf(typ)
  local c = Hand.idsToCounts(st.hands[seat])
  for d = 0, 2 do
    local nt = Hand.tileFrom(suit, seqStart + d)
    if nt ~= typ then
      if c[nt] < 1 then return nil end
      c[nt] = c[nt] - 1
    end
  end
  return bestShantenAfterDiscard(c, #st.melds[seat] + 1)
end

local function chooseClaim(game, seat, actions)
  local st = game.state
  local byType = {}
  for i = 1, #actions do byType[actions[i].type] = actions[i] end
  if byType.ron then return byType.ron end
  if not byType.pon and not byType.chi then return byType.pass or actions[1] end
  local p = st.pending
  if not p then return byType.pass end
  local curShanten = Hand.shanten(Hand.idsToCounts(st.hands[seat]), #st.melds[seat])
  local bestAction, bestShanten = nil, curShanten
  if byType.pon then
    local s = simulatePon(game, seat, p.tile)
    if s and s < bestShanten then bestAction, bestShanten = byType.pon, s end
  end
  for i = 1, #actions do
    local a = actions[i]
    if a.type == "chi" then
      local s = simulateChi(game, seat, p.tile, a.seq)
      if s and s < bestShanten then bestAction, bestShanten = a, s end
    end
  end
  return bestAction or byType.pass or actions[1]
end

-- Returns a legal action for the given seat, or nil when the seat has nothing to do.
function AI.chooseAction(game, seat)
  local st = game.state
  local phase = st.phase
  if phase == "gameEnd" then return nil end
  if phase == "handEnd" then return { type = "advance" } end
  local actions = game:getActions(seat)
  if #actions == 0 then return nil end
  if phase == "claim" then return chooseClaim(game, seat, actions) end
  local byType = {}
  for i = 1, #actions do if not byType[actions[i].type] then byType[actions[i].type] = actions[i] end end
  if byType.tsumo then return byType.tsumo end
  -- Closed kan when it does not worsen the hand (not while riichi, to keep the hand structure intact).
  if byType.ankan and st.riichi[seat] == 0 then
    local typ = byType.ankan.tile
    local counts = Hand.idsToCounts(st.hands[seat])
    local before = bestShantenAfterDiscard(counts, #st.melds[seat])
    counts[typ] = counts[typ] - 4
    local after = Hand.shanten(counts, #st.melds[seat] + 1)
    if after <= before then return byType.ankan end
  end
  -- Declare riichi whenever a legal riichi discard exists; pick the best wait.
  local hasRiichi = false
  for i = 1, #actions do if actions[i].type == "riichi" then hasRiichi = true; break end end
  if hasRiichi then
    local pick = chooseBestOfType(game, seat, actions, "riichi")
    if pick then return pick end
  end
  local pick = chooseBestOfType(game, seat, actions, "discard")
  if pick then return pick end
  return actions[1]
end

return AI
