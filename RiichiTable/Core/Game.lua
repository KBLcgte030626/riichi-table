-- Riichi Table - authoritative hand / game state machine (pure Lua, deterministic)
local addonName, NS = ...
local Hand = NS.Hand
local Scoring = NS.Scoring
local Util = NS.Util

local Game = {}
Game.__index = Game
NS.Game = Game

-- 途中流局 (abortive draws): no tenpai payments, dealer stays and honba +1.
-- The riichi sticks stay on the table for the next hand.
local ABORTIVE_DRAW = {
  kyuushu = true,       -- 九种九牌
  suufon_renda = true,  -- 四风连打
  suucha_riichi = true, -- 四家立直
  suukaikan = true,     -- 四杠散了
}

local function nextSeatOf(seat) return seat % 4 + 1 end
local function actionMatches(a, b)
  if not a or not b or a.type ~= b.type then return false end
  if a.type == "chi" then return a.seq == b.seq end
  if a.type == "ankan" then return a.tile == b.tile end
  if a.type == "discard" or a.type == "riichi" or a.type == "kakan" then return a.tile == b.tile end
  return true
end

local RNG_MOD = 2147483647
local SEED_MOD = 2147483646

local function normalizeSeed(seed)
  return (math.floor(math.abs(tonumber(seed) or 1)) % SEED_MOD) + 1
end

-- Unbiased integer in 0..n-1 from the Park-Miller stream: reject the tiny
-- remainder so every outcome has exactly equal probability (no modulo bias).
local function uniformInt(rand, n)
  if n <= 1 then return 0 end
  local accept = math.floor((RNG_MOD - 1) / n) * n
  while true do
    local x = rand() - 1 -- 0 .. RNG_MOD-2
    if x < accept then return x % n end
  end
end

local function makeRng(seed, salt)
  local s = normalizeSeed(seed)
  s = (s + (salt or 0) * 48271) % 2147483646 + 1
  return function()
    s = (s * 16807) % 2147483647
    return s
  end
end

local function dealHash(seed, serial)
  local s = normalizeSeed(seed)
  local x = (serial or 0) * 2654435761 % 2147483647
  s = (s + x) % 2147483646 + 1
  return s
end

function Game.new(seed, seats, rules)
  -- Keep the broadcast seed verbatim (sync rebuild must reproduce the same
  -- hand); internal RNG streams normalize/hash it only when seeding.
  seed = math.floor(tonumber(seed) or 1)
  rules = rules or {}
  local st = {
    seed = seed,
    rules = {
      length = rules.length == "tonpuusen" and "tonpuusen" or "hanchan",
      aka = rules.aka ~= false,
      kuitan = rules.kuitan ~= false,
      startScore = tonumber(rules.startScore) or 25000,
      -- Online-only option (set by Session): every discard pauses 1-3 s on the host
      -- before the claim window is revealed or the next player draws, so the pause
      -- never tells observers whether somebody could call. Off in offline games/tests.
      discardPause = rules.discardPause == true,
    },
    seats = { tostring(seats and seats[1] or "P1"), tostring(seats and seats[2] or "P2"), tostring(seats and seats[3] or "P3"), tostring(seats and seats[4] or "P4") },
    roundWind = 0, handNumber = 1, honba = 0, riichiSticks = 0,
    dealerSeat = 1,
    scores = {},
    handSerial = 0,
    phase = "setup",
    claimSerial = 0,
  }
  for s = 1, 4 do st.scores[s] = st.rules.startScore end
  -- First-hand dealer is random among the four seats (reproducible from the seed),
  -- not always the host / seat 1. Later hands still follow renchan / rotation rules.
  local seatRand = makeRng(st.seed, dealHash(st.seed, 0))
  st.dealerSeat = uniformInt(seatRand, 4) + 1
  local self = setmetatable({ state = st }, Game)
  self:prepareHand()
  return self
end

function Game:prepareHand()
  local st = self.state
  st.handSerial = st.handSerial + 1
  local rand = makeRng(st.seed, dealHash(st.seed, st.handSerial))
  local deck = {}
  for i = 1, 136 do deck[i] = i - 1 end
  for i = 136, 2, -1 do
    local j = uniformInt(rand, i) + 1
    deck[i], deck[j] = deck[j], deck[i]
  end
  local dead = {}
  for i = 1, 14 do dead[i] = deck[122 + i] end
  local live = {}
  for i = 1, 122 do live[i] = deck[i] end
  st.deadWall = dead
  st.liveWall = live
  st.hands = { {}, {}, {}, {} }
  st.melds = { {}, {}, {}, {} }
  st.discards = { {}, {}, {}, {} }
  st.drawnTile = nil
  st.turnSeat = st.dealerSeat
  st.phase = "discard"
  st.lastDrawSource = "initial"
  st.isHaitei = false
  st.totalKans = 0
  st.kanSeats = { 0, 0, 0, 0 }
  st.suukaikanPending = false
  st.rinshanUsed = 0
  st.doraIndicators = { dead[5] }
  st.ippatsu = { false, false, false, false }
  st.riichi = { 0, 0, 0, 0 }
  st.riichiNew = { false, false, false, false }
  st.riichiWaits = { nil, nil, nil, nil }
  st.tempFuriten = { false, false, false, false }
  st.permFuriten = { false, false, false, false }
  st.hasDiscarded = { false, false, false, false }
  st.anyCall = false
  st.pending = nil
  st.discardPause = nil
  st.handResult = nil
  st.gameResult = nil
  -- deal: 3 rounds of 4 to everyone, one extra to each non-dealer, dealer draws the 14th
  local function take() return table.remove(live) end
  for round = 1, 3 do
    for s = 1, 4 do
      for k = 1, 4 do Hand.insertSorted(st.hands[s], take()) end
    end
  end
  for s = 1, 4 do
    if s ~= st.dealerSeat then Hand.insertSorted(st.hands[s], take()) end
  end
  -- dealer receives two more tiles (14 total); the second is the initial drawn tile
  Hand.insertSorted(st.hands[st.dealerSeat], take())
  local last = take()
  Hand.insertSorted(st.hands[st.dealerSeat], last)
  st.drawnTile = last
  return true
end

function Game:isMenzen(seat)
  local melds = self.state.melds[seat]
  for i = 1, #melds do
    local k = melds[i].kind
    if k == "chi" or k == "pon" or k == "minkan" or k == "kakan" then return false end
  end
  return true
end

function Game:seatWindIndex(seat)
  return (seat - self.state.dealerSeat) % 4 + 1
end

function Game:roundWindIndex() return self.state.roundWind + 1 end

function Game:clearIppatsuAll()
  local st = self.state
  for s = 1, 4 do st.ippatsu[s] = false end
end

local function findDiscardEntry(st, seat, tileId)
  local list = st.discards[seat]
  for i = #list, 1, -1 do
    local e = list[i]
    if e.tile == tileId and not e.called then return e end
  end
  return nil
end

-- Build the scoring options for a prospective win. tileId is the winning tile (drawn for tsumo).
function Game:buildScoringOpts(seat, tileId, isTsumo, isChankan)
  local st = self.state
  local tileType = Hand.typeOf(tileId)
  local concealed = {}
  for i = 1, #st.hands[seat] do concealed[i] = st.hands[seat][i] end
  if not isTsumo then concealed[#concealed + 1] = tileId end
  local riichi = st.riichi[seat] or 0
  local doraIndicators = {}
  for i = 1, #st.doraIndicators do doraIndicators[i] = st.doraIndicators[i] end
  local uraIndicators = {}
  if riichi > 0 then
    for k = 0, st.totalKans do uraIndicators[#uraIndicators + 1] = st.deadWall[6 + 2 * k] end
  end
  local haitei = isTsumo and st.isHaitei and st.lastDrawSource == "normal"
  local houtei = (not isTsumo) and (not isChankan) and (#st.liveWall == 0)
  local rinshan = isTsumo and st.lastDrawSource == "rinshan"
  local tenhou = isTsumo and seat == st.dealerSeat and st.lastDrawSource == "initial" and not st.anyCall
  local chiihou = isTsumo and seat ~= st.dealerSeat and st.lastDrawSource == "normal" and not st.anyCall and not st.hasDiscarded[seat]
  local opts = {
    concealed = concealed,
    melds = st.melds[seat],
    winTileId = tileId,
    winTileType = tileType,
    isTsumo = isTsumo and true or false,
    isDealer = seat == st.dealerSeat,
    seatWindType = 27 + self:seatWindIndex(seat),
    roundWindType = 28 + st.roundWind,
    riichi = riichi,
    ippatsu = (st.ippatsu[seat] and riichi > 0) and true or false,
    haitei = haitei,
    houtei = houtei,
    rinshan = rinshan,
    chankan = isChankan and true or false,
    tenhou = tenhou,
    chiihou = chiihou,
    doraIndicators = doraIndicators,
    uraIndicators = uraIndicators,
    aka = st.rules.aka,
    kuitan = st.rules.kuitan,
  }
  return opts
end

-- Summarize one winning wait candidate for the wait/han hover preview. The
-- score uses the current hand context (riichi/ippatsu if already declared,
-- current dora indicators) plus a representative non-red winning tile. Future
-- situational yaku (haitei/houtei/rinshan/chankan/tenhou/chiihou) are not
-- assumed because the preview is shown before the tile is discarded or won.
local function waitScoreEntry(score, tileType)
  local entry = { tileType = tileType, han = 0, yakuman = 0, limit = nil, label = "无役", canWin = false }
  if score then
    entry.han = score.han or 0
    entry.yakuman = score.yakuman or 0
    entry.limit = score.limit
    entry.points = score.points
    entry.yaku = score.yaku
    if entry.yakuman > 0 then entry.label = score.limit or "役满"
    else entry.label = tostring(entry.han) .. "番" end
    entry.canWin = entry.yakuman > 0 or entry.han > 0
  end
  return entry
end

-- handAfter is the concealed hand after the prospective discard (the waiting
-- hand, without the winning tile). Each wait is scored once as ron and once as
-- tsumo using the same tile shape so the tooltip can show both han counts.
-- A wait that is 无役 for both ron and tsumo is a formal (keishiki) tenpai shape
-- only: it cannot actually win, so UI callers must not label it 听牌 or 可胡.
-- Filter such waits out and record how many were omitted; mixed hands keep only
-- their real winning waits. A wait that can win by tsumo only (e.g. closed
-- kanchan with menzen tsumo) is retained and still shows 荣和 无役 / 自摸 1番.
function Game:getWaitSummaries(seat, handAfter, waits)
  local st = self.state
  local out = { waits = {}, ron = {}, tsumo = {}, omittedNoYaku = 0, noYakuOnly = false }
  if not st or not handAfter or not waits then return out end
  local riichi = st.riichi[seat] or 0
  local ippatsu = riichi > 0 and st.ippatsu and st.ippatsu[seat] and true or false
  local melds = st.melds[seat] or {}
  local doraIndicators = {}
  for i = 1, #(st.doraIndicators or {}) do doraIndicators[i] = st.doraIndicators[i] end
  local function scoreOne(waitType, isTsumo)
    -- Copy #2 is never one of the red-five ids, keeping the preview deterministic.
    local winId = (waitType - 1) * 4 + 1
    local concealed = {}
    for i = 1, #handAfter do concealed[i] = handAfter[i] end
    concealed[#concealed + 1] = winId
    local opts = {
      concealed = concealed, melds = melds, winTileId = winId, winTileType = waitType,
      isTsumo = isTsumo and true or false, isDealer = seat == st.dealerSeat,
      seatWindType = 27 + self:seatWindIndex(seat), roundWindType = 28 + st.roundWind,
      riichi = riichi, ippatsu = ippatsu,
      haitei = false, houtei = false, rinshan = false, chankan = false, tenhou = false, chiihou = false,
      doraIndicators = doraIndicators, uraIndicators = {}, -- face-down ura dora are never revealed in previews
      aka = st.rules.aka, kuitan = st.rules.kuitan,
    }
    return Scoring.scoreWin(opts)
  end
  for i = 1, #waits do
    local w = waits[i]
    local re = waitScoreEntry(scoreOne(w, false), w)
    local te = waitScoreEntry(scoreOne(w, true), w)
    if re.canWin or te.canWin then
      out.waits[#out.waits + 1] = w
      out.ron[#out.ron + 1] = re
      out.tsumo[#out.tsumo + 1] = te
    else
      out.omittedNoYaku = out.omittedNoYaku + 1
    end
  end
  out.noYakuOnly = (#out.waits == 0 and out.omittedNoYaku > 0)
  return out
end

-- Waits after discarding one exact tile from the current 14-tile turn hand.
-- Returns nil when it is not a discard turn for this seat / tile is not held.
function Game:getDiscardWaitInfo(seat, discardId)
  local st = self.state
  if not st or st.phase ~= "discard" or seat ~= st.turnSeat or not st.hands[seat] or discardId == nil then return nil end
  local after, removed = {}, false
  for i = 1, #st.hands[seat] do
    local id = st.hands[seat][i]
    if not removed and id == discardId then removed = true else after[#after + 1] = id end
  end
  if not removed then return nil end
  local waits = Hand.getWaits(Hand.idsToCounts(after), #(st.melds[seat] or {}))
  if #waits == 0 then return { waits = {}, ron = {}, tsumo = {}, omittedNoYaku = 0, noYakuOnly = false } end
  return self:getWaitSummaries(seat, after, waits)
end

-- Current tenpai waits for a seat, including during their own discard turn:
-- if the freshly drawn tile is still in hand, evaluate the remaining 13-tile
-- shape (the established wait), so the lower-right wait panel stays visible
-- while choosing whether to tsumo/ankan or auto-tsumogiri. Returns an info
-- table { waits, ron, tsumo } (empty waits when not tenpai).
function Game:getTenpaiInfo(seat)
  local st = self.state
  if not st or not seat or not st.hands[seat] then return { waits = {}, ron = {}, tsumo = {} } end
  local handAfter = {}
  for i = 1, #st.hands[seat] do handAfter[i] = st.hands[seat][i] end
  if st.phase == "discard" and st.turnSeat == seat and st.drawnTile then
    for i = #handAfter, 1, -1 do
      if handAfter[i] == st.drawnTile then table.remove(handAfter, i); break end
    end
  end
  local waits = Hand.getWaits(Hand.idsToCounts(handAfter), #(st.melds[seat] or {}))
  if #waits == 0 then return { waits = {}, ron = {}, tsumo = {}, omittedNoYaku = 0, noYakuOnly = false } end
  return self:getWaitSummaries(seat, handAfter, waits)
end

function Game:getTsumoScore(seat)
  local st = self.state
  if st.phase ~= "discard" or seat ~= st.turnSeat or not st.drawnTile then return nil end
  local opts = self:buildScoringOpts(seat, st.drawnTile, true, false)
  local score = Scoring.scoreWin(opts)
  return score, opts
end

-- Can seat ron on tileId? Returns score (or nil). Enforces furiten.
function Game:canRon(seat, tileId, isChankan)
  local st = self.state
  if not seat then return nil end
  if st.tempFuriten[seat] or st.permFuriten[seat] then return nil end
  local t = Hand.typeOf(tileId)
  local counts = Hand.idsToCounts(st.hands[seat])
  local waits = Hand.getWaits(counts, #st.melds[seat])
  local inWaits = false
  for i = 1, #waits do if waits[i] == t then inWaits = true; break end end
  if not inWaits then return nil end
  -- discard furiten: any tile in our own discards (including called ones) that is one of our waits
  local disc = st.discards[seat]
  for i = 1, #disc do
    local dt = Hand.typeOf(disc[i].tile)
    for w = 1, #waits do
      if waits[w] == dt then return nil end
    end
  end
  local opts = self:buildScoringOpts(seat, tileId, false, isChankan)
  local score = Scoring.scoreWin(opts)
  return score, opts
end

function Game:getActions(seat)
  local st = self.state
  local acts = {}
  if st.phase == "discard" then
    if seat ~= st.turnSeat then return acts end
    local hand = st.hands[seat]
    local meldCount = #st.melds[seat]
    local counts = Hand.idsToCounts(hand)
    -- Tsumo
    if st.drawnTile and self:getTsumoScore(seat) then acts[#acts + 1] = { type = "tsumo" } end
    -- 九种九牌: own first turn, no calls yet, at least 9 distinct terminal/honor types.
    if self:canKyuushu(seat) then acts[#acts + 1] = { type = "kyuushu" } end
    -- Closed kan
    if st.totalKans < 4 and #st.liveWall > 0 then
      for t = 1, 34 do
        if counts[t] >= 4 then
          local ok = true
          if st.riichi[seat] > 0 then
            if not st.drawnTile or Hand.typeOf(st.drawnTile) ~= t or not self:isMenzen(seat) then ok = false end
            if ok then
              local c2 = Hand.countsCopy(counts); c2[t] = c2[t] - 4
              local w2 = Hand.getWaits(c2, meldCount + 1)
              local orig = st.riichiWaits[seat] or {}
              if #w2 ~= #orig then ok = false
              else
                for i = 1, #orig do if orig[i] ~= w2[i] then ok = false; break end end
              end
            end
          end
          if ok then acts[#acts + 1] = { type = "ankan", tile = t } end
        end
      end
    end
    -- Added kan (only from an existing pon)
    if st.riichi[seat] == 0 and st.totalKans < 4 and #st.liveWall > 0 then
      local seen = {}
      for mi = 1, #st.melds[seat] do
        local m = st.melds[seat][mi]
        if m.kind == "pon" then
          local mt = Hand.typeOf(m.tiles[1])
          if not seen[mt] then
            for i = 1, #hand do
              if Hand.typeOf(hand[i]) == mt then
                acts[#acts + 1] = { type = "kakan", tile = hand[i] }
                seen[mt] = true
                break
              end
            end
          end
        end
      end
    end
    -- Riichi declaration (choose a tile to discard that leaves tenpai)
    if st.riichi[seat] == 0 and self:isMenzen(seat) and st.scores[seat] >= 1000 and #st.liveWall >= 4 then
      for i = 1, #hand do
        local id = hand[i]
        local t = Hand.typeOf(id)
        local c2 = Hand.countsCopy(counts); c2[t] = c2[t] - 1
        if #Hand.getWaits(c2, meldCount) > 0 then
          acts[#acts + 1] = { type = "riichi", tile = id }
        end
      end
    end
    -- Discards
    if st.riichi[seat] > 0 then
      if st.drawnTile then acts[#acts + 1] = { type = "discard", tile = st.drawnTile } end
    else
      for i = 1, #hand do acts[#acts + 1] = { type = "discard", tile = hand[i] } end
    end
  elseif st.phase == "claim" then
    local p = st.pending
    if p and p.actions[seat] and not p.responses[seat] then
      for i = 1, #p.actions[seat] do acts[#acts + 1] = Util.copy(p.actions[seat][i]) end
      acts[#acts + 1] = { type = "pass" }
    end
  elseif st.phase == "handEnd" then
    acts[#acts + 1] = { type = "advance" }
  end
  return acts
end

-- True on a riichi draw when discarding the freshly drawn tile is the only
-- legal choice (no tsumo, no legal ankan). Such turns are auto-tsumogiri
-- without consuming consideration time; turns with a real choice still wait.
function Game:isForcedRiichiTsumogiri(seat)
  local st = self.state
  if not st or st.phase ~= "discard" or st.turnSeat ~= seat then return false end
  if (st.riichi[seat] or 0) <= 0 or not st.drawnTile then return false end
  local acts = self:getActions(seat)
  local hasDrawnDiscard = false
  for i = 1, #acts do
    local a = acts[i]
    if a.type == "discard" and a.tile == st.drawnTile then
      hasDrawnDiscard = true
    else
      -- tsumo / ankan (or any other choice) requires waiting for the player.
      return false
    end
  end
  return hasDrawnDiscard
end

-- 九种九牌 (nine terminals/honors): may declare an abortive draw on the first
-- uninterrupted turn before discarding, when 14 tiles contain 9+ distinct
-- terminal/honor types. Bots ignore it; human players get the action button.
function Game:canKyuushu(seat)
  local st = self.state
  if st.phase ~= "discard" or st.turnSeat ~= seat then return false end
  if st.anyCall or st.hasDiscarded[seat] then return false end
  if (st.riichi[seat] or 0) > 0 or #(st.melds[seat] or {}) > 0 then return false end
  local seen, distinct = {}, 0
  for _, id in ipairs(st.hands[seat] or {}) do
    local t = Hand.typeOf(id)
    if Hand.isTerminalOrHonor(t) and not seen[t] then seen[t] = true; distinct = distinct + 1 end
  end
  return distinct >= 9
end

-- 四风连打: all four first discards are the same wind, with no call having
-- happened. Checked only after nobody claims the fourth discard.
function Game:isSuufonRenda()
  local st = self.state
  if st.anyCall then return false end
  local first
  for s = 1, 4 do
    local ds = st.discards[s] or {}
    if #ds ~= 1 then return false end
    local t = Hand.typeOf(ds[1].tile)
    if t < 28 or t > 31 then return false end
    if first == nil then first = t elseif t ~= first then return false end
  end
  return first ~= nil
end

-- 四家立直: all four players have an accepted riichi declaration, and nobody
-- has won/called; checked when the fourth riichi discard passes with no claim.
function Game:isSuuchaRiichi()
  local st = self.state
  for s = 1, 4 do if (st.riichi[s] or 0) <= 0 then return false end end
  return true
end

function Game:buildDiscardClaims(from, tileId)
  local st = self.state
  local t = Hand.typeOf(tileId)
  local actions, waiting = {}, {}
  -- After a fourth kan spread across multiple players, the rinshan discard may
  -- only be won by ron or declared a draw; it cannot be called for pon/chi/kan.
  if st.suukaikanPending then
    for offset = 1, 3 do
      local s = (from - 1 + offset) % 4 + 1
      if self:canRon(s, tileId, false) then actions[s] = { { type = "ron" } }; waiting[#waiting + 1] = s end
    end
    return actions, waiting
  end
  local suit, num = Hand.suitOf(t), Hand.numOf(t)
  for offset = 1, 3 do
    local s = (from - 1 + offset) % 4 + 1
    local list = {}
    if self:canRon(s, tileId, false) then list[#list + 1] = { type = "ron" } end
    if st.riichi[s] == 0 then
      local n = Hand.countTypeInHand(st.hands[s], t)
      if n >= 2 then list[#list + 1] = { type = "pon" } end
      if n >= 3 and st.totalKans < 4 and #st.liveWall > 0 then list[#list + 1] = { type = "kan" } end
      if s == nextSeatOf(from) and suit <= 3 then
        local counts = Hand.idsToCounts(st.hands[s])
        for seqStart = math.max(1, num - 2), math.min(7, num) do
          local a = Hand.tileFrom(suit, seqStart)
          local ok = true
          for _, nt in ipairs({ a, a + 1, a + 2 }) do
            if nt ~= t and (counts[nt] or 0) < 1 then ok = false; break end
          end
          if ok then list[#list + 1] = { type = "chi", seq = seqStart } end
        end
      end
    end
    if #list > 0 then actions[s] = list; waiting[#waiting + 1] = s end
  end
  return actions, waiting
end

function Game:buildChankanClaims(from, tileId)
  local actions, waiting = {}, {}
  for offset = 1, 3 do
    local s = (from - 1 + offset) % 4 + 1
    if self:canRon(s, tileId, true) then
      actions[s] = { { type = "ron" } }
      waiting[#waiting + 1] = s
    end
  end
  return actions, waiting
end

function Game:startClaim(kind, from, tileId, actions, waiting, extra)
  local st = self.state
  st.pending = { kind = kind, from = from, tile = tileId, actions = actions, waiting = waiting, responses = {} }
  if extra then for k, v in pairs(extra) do st.pending[k] = v end end
  st.phase = "claim"
  st.claimSerial = st.claimSerial + 1
end

function Game:afterNoClaim(from)
  local st = self.state
  st.pending = nil
  st.turnSeat = from
  if st.suukaikanPending then
    st.suukaikanPending = false
    self:finishDraw("suukaikan")
    return
  end
  if self:isSuuchaRiichi() then
    self:finishDraw("suucha_riichi")
    return
  end
  if self:isSuufonRenda() then
    self:finishDraw("suufon_renda")
    return
  end
  if #st.liveWall == 0 then
    self:finishDraw("exhaustive")
  else
    self:nextTurnDraw(nextSeatOf(from))
  end
end

function Game:nextTurnDraw(seat)
  local st = self.state
  if #st.liveWall == 0 then self:finishDraw("exhaustive"); return end
  local tile = table.remove(st.liveWall)
  Hand.insertSorted(st.hands[seat], tile)
  st.turnSeat = seat
  st.drawnTile = tile
  st.phase = "discard"
  st.pending = nil
  st.lastDrawSource = "normal"
  st.isHaitei = (#st.liveWall == 0)
  st.tempFuriten[seat] = false
end

-- Resolve what follows a discard. In online pause mode the discard is already in
-- the river but claims / the next draw wait for a host-timed 1-3 s pause; the host
-- later applies the synthetic "resolve" action and every client transitions together.
function Game:afterDiscard(seat, tileId, actions, waiting)
  local st = self.state
  if st.rules.discardPause then
    st.discardPause = { from = seat, tile = tileId, actions = actions or {}, waiting = waiting or {} }
    st.pending = nil
    st.phase = "discardPause"
    return
  end
  if #waiting > 0 then
    self:startClaim("discard", seat, tileId, actions, waiting)
  else
    self:afterNoClaim(seat)
  end
end

function Game:resolveDiscardPause()
  local st = self.state
  local dp = st.discardPause
  if st.phase ~= "discardPause" or not dp then return false, "no discard pause" end
  st.discardPause = nil
  if #dp.waiting > 0 then
    self:startClaim("discard", dp.from, dp.tile, dp.actions, dp.waiting)
  else
    self:afterNoClaim(dp.from)
  end
  return true
end

function Game:doDiscard(seat, tileId)
  local st = self.state
  local hand = st.hands[seat]
  local wasDrawn = (st.drawnTile == tileId)
  if not Hand.removeTile(hand, tileId) then return false, "tile not in hand" end
  if st.riichi[seat] > 0 then
    st.ippatsu[seat] = false
    st.riichiNew[seat] = false
  end
  -- If this seat's riichi declaration discard was called by another player,
  -- the next discard is also placed sideways (riichi continuation marker).
  local prior = st.discards[seat][#st.discards[seat]]
  local riichiCarry = prior ~= nil and prior.riichi == true and prior.called == true
  st.discards[seat][#st.discards[seat] + 1] = { tile = tileId, tsumogiri = wasDrawn, riichi = false, riichiCarry = riichiCarry, called = false }
  st.hasDiscarded[seat] = true
  st.drawnTile = nil
  st.isHaitei = false
  st.lastDrawSource = nil
  local actions, waiting = self:buildDiscardClaims(seat, tileId)
  self:afterDiscard(seat, tileId, actions, waiting)
  return true
end

function Game:doRiichi(seat, tileId)
  local st = self.state
  local hand = st.hands[seat]
  local wasDrawn = (st.drawnTile == tileId)
  local t = Hand.typeOf(tileId)
  local c2 = Hand.idsToCounts(hand); c2[t] = c2[t] - 1
  local waits = Hand.getWaits(c2, #st.melds[seat])
  if #waits == 0 then return false, "not tenpai" end
  local double = (not st.anyCall) and (not st.hasDiscarded[seat])
  if not Hand.removeTile(hand, tileId) then return false, "tile not in hand" end
  st.scores[seat] = st.scores[seat] - 1000
  st.riichiSticks = st.riichiSticks + 1
  st.riichi[seat] = double and 2 or 1
  st.ippatsu[seat] = true
  st.riichiNew[seat] = true
  st.riichiWaits[seat] = waits
  st.discards[seat][#st.discards[seat] + 1] = { tile = tileId, tsumogiri = wasDrawn, riichi = true, called = false }
  st.hasDiscarded[seat] = true
  st.drawnTile = nil
  st.isHaitei = false
  st.lastDrawSource = nil
  local actions, waiting = self:buildDiscardClaims(seat, tileId)
  self:afterDiscard(seat, tileId, actions, waiting)
  return true
end

function Game:doClaim(seat, action)
  local st = self.state
  local p = st.pending
  if not p or not p.actions[seat] or p.responses[seat] then return false, "no pending claim" end
  local ronAvailable = false
  for i = 1, #p.actions[seat] do if p.actions[seat][i].type == "ron" then ronAvailable = true end end
  if action.type ~= "ron" and ronAvailable then
    st.tempFuriten[seat] = true
    if st.riichi[seat] > 0 then st.permFuriten[seat] = true end
  end
  p.responses[seat] = Util.copy(action)
  local allDone = true
  for i = 1, #p.waiting do
    if not p.responses[p.waiting[i]] then allDone = false; break end
  end
  if allDone then self:resolvePending() end
  return true
end

function Game:resolvePending()
  local st = self.state
  local p = st.pending
  if not p then return end
  if p.kind == "discard" then
    local from, tile = p.from, p.tile
    local winner
    for offset = 1, 3 do
      local s = (from - 1 + offset) % 4 + 1
      local r = p.responses[s]
      if r and r.type == "ron" then winner = s; break end
    end
    if winner then
      local e = findDiscardEntry(st, from, tile)
      if e then e.called = true; e.ron = true end
      st.pending = nil
      self:finishWin({ winner = winner, from = from, tile = tile, method = "ron", chankan = false })
      return
    end
    local caller, ctype
    for offset = 1, 3 do
      local s = (from - 1 + offset) % 4 + 1
      local r = p.responses[s]
      if r and (r.type == "pon" or r.type == "kan") then caller = s; ctype = r.type; break end
    end
    if caller then self:applyCall(caller, ctype, from, tile); return end
    local chooser, chiAction
    for i = 1, #p.waiting do
      local s = p.waiting[i]
      local r = p.responses[s]
      if r and r.type == "chi" then chooser = s; chiAction = r; break end
    end
    if chooser then self:applyCall(chooser, "chi", from, tile, chiAction.seq); return end
    st.pending = nil
    self:afterNoClaim(from)
  elseif p.kind == "chankan" then
    local from, tile = p.from, p.tile
    local winner
    for offset = 1, 3 do
      local s = (from - 1 + offset) % 4 + 1
      local r = p.responses[s]
      if r and r.type == "ron" then winner = s; break end
    end
    local meldIndex = p.kakanMeldIndex
    st.pending = nil
    if winner then
      self:finishWin({ winner = winner, from = from, tile = tile, method = "ron", chankan = true })
    else
      self:completeKakan(from, tile, meldIndex)
    end
  end
end

function Game:applyCall(caller, ctype, from, tileId, seqStart)
  local st = self.state
  local hand = st.hands[caller]
  local t = Hand.typeOf(tileId)
  local e = findDiscardEntry(st, from, tileId)
  if e then e.called = true end
  local meld
  if ctype == "pon" then
    local removed = Hand.removeTypeCopies(hand, t, 2)
    if not removed then return false end
    meld = { kind = "pon", tiles = { removed[1], removed[2], tileId }, calledId = tileId, from = from, t = t }
    st.melds[caller][#st.melds[caller] + 1] = meld
  elseif ctype == "chi" then
    local suit = Hand.suitOf(t)
    local tiles = {}
    for d = 0, 2 do
      local nt = Hand.tileFrom(suit, seqStart + d)
      if nt == t then tiles[#tiles + 1] = tileId
      else
        local removed = Hand.removeTypeCopies(hand, nt, 1)
        if not removed then return false end
        tiles[#tiles + 1] = removed[1]
      end
    end
    meld = { kind = "chi", tiles = tiles, calledId = tileId, from = from, start = seqStart, t = t, suit = suit }
    st.melds[caller][#st.melds[caller] + 1] = meld
  elseif ctype == "kan" then
    local removed = Hand.removeTypeCopies(hand, t, 3)
    if not removed then return false end
    meld = { kind = "minkan", tiles = { removed[1], removed[2], removed[3], tileId }, calledId = tileId, from = from, t = t }
    st.melds[caller][#st.melds[caller] + 1] = meld
    st.pending = nil
    st.anyCall = true
    self:clearIppatsuAll()
    st.turnSeat = caller
    st.drawnTile = nil
    st.phase = "discard"
    st.lastDrawSource = "call"
    st.isHaitei = false
    self:kanTransition(caller)
    return true
  else
    return false
  end
  st.pending = nil
  st.anyCall = true
  self:clearIppatsuAll()
  st.turnSeat = caller
  st.drawnTile = nil
  st.phase = "discard"
  st.lastDrawSource = "call"
  st.isHaitei = false
  return true
end

function Game:kanTransition(seat)
  local st = self.state
  st.totalKans = st.totalKans + 1
  st.kanSeats[seat] = (st.kanSeats[seat] or 0) + 1
  local kanPlayers = 0
  for s = 1, 4 do if (st.kanSeats[s] or 0) > 0 then kanPlayers = kanPlayers + 1 end end
  -- 四杠散了: four kans total but not all by the same player. The hand does not
  -- abort immediately: the fourth kan's rinshan win/ron still takes precedence;
  -- it aborts after its discard passes without ron. One player's four kans
  -- continue the hand (aiming for 四杠子) and no fifth kan is allowed.
  st.suukaikanPending = (st.totalKans >= 4 and kanPlayers >= 2)
  local idx = 5 + 2 * st.totalKans
  st.doraIndicators[#st.doraIndicators + 1] = st.deadWall[idx]
  table.remove(st.liveWall) -- tile transferred to the dead wall
  st.rinshanUsed = st.rinshanUsed + 1
  local draw = st.deadWall[st.rinshanUsed]
  Hand.insertSorted(st.hands[seat], draw)
  st.turnSeat = seat
  st.drawnTile = draw
  st.phase = "discard"
  st.lastDrawSource = "rinshan"
  st.isHaitei = false
  st.tempFuriten[seat] = false
end

function Game:doAnkan(seat, tileType)
  local st = self.state
  local removed = Hand.removeTypeCopies(st.hands[seat], tileType, 4)
  if not removed then return false, "not enough tiles" end
  st.melds[seat][#st.melds[seat] + 1] = { kind = "ankan", tiles = removed, t = tileType, from = seat, calledId = nil }
  st.pending = nil
  st.drawnTile = nil
  st.anyCall = true
  self:clearIppatsuAll()
  st.riichiNew[seat] = false
  self:kanTransition(seat)
  return true
end

function Game:doKakan(seat, tileId)
  local st = self.state
  local t = Hand.typeOf(tileId)
  local meldIndex
  for mi = 1, #st.melds[seat] do
    local m = st.melds[seat][mi]
    if m.kind == "pon" and Hand.typeOf(m.tiles[1]) == t then meldIndex = mi; break end
  end
  if not meldIndex then return false, "no pon to add" end
  local hand = st.hands[seat]
  local has = false; for i = 1, #hand do if hand[i] == tileId then has = true; break end end
  if not has then return false, "tile not in hand" end
  Hand.removeTile(hand, tileId)
  st.drawnTile = nil
  local actions, waiting = self:buildChankanClaims(seat, tileId)
  if #waiting == 0 then
    self:completeKakan(seat, tileId, meldIndex)
  else
    self:startClaim("chankan", seat, tileId, actions, waiting, { kakanMeldIndex = meldIndex })
  end
  return true
end

function Game:completeKakan(seat, tileId, meldIndex)
  local st = self.state
  local m = st.melds[seat][meldIndex]
  if not m then return false end
  m.kind = "kakan"
  Hand.sortHand(m.tiles)
  m.tiles[#m.tiles + 1] = tileId
  st.pending = nil
  st.anyCall = true
  self:clearIppatsuAll()
  st.turnSeat = seat
  st.phase = "discard"
  st.isHaitei = false
  self:kanTransition(seat)
  return true
end

function Game:planNext(renchan)
  local st = self.state
  local bankrupt = false
  for s = 1, 4 do if st.scores[s] < 0 then bankrupt = true end end
  local function snap()
    return { roundWind = st.roundWind, handNumber = st.handNumber, dealerSeat = st.dealerSeat, honba = st.honba }
  end
  if bankrupt then
    local n = snap(); n.gameOver = true; n.reason = "tobi"; n.honba = 0; return n
  end
  if renchan then
    local n = snap(); n.honba = st.honba + 1; n.gameOver = false; return n
  end
  local newRound = st.roundWind
  local newHand = st.handNumber + 1
  local newDealer = st.dealerSeat % 4 + 1
  if newHand > 4 then newHand = 1; newRound = newRound + 1 end
  local maxRound = (st.rules.length == "tonpuusen") and 0 or 1
  if newRound > maxRound then
    local n = snap(); n.gameOver = true; n.reason = "roundEnd"; n.honba = 0; return n
  end
  return { roundWind = newRound, handNumber = newHand, dealerSeat = newDealer, honba = 0, gameOver = false }
end

function Game:finishWin(info)
  local st = self.state
  local winner, from, tile = info.winner, info.from, info.tile
  local isTsumo = (info.method == "tsumo")
  local isChankan = info.chankan and true or false
  local opts = self:buildScoringOpts(winner, tile, isTsumo, isChankan)
  local score = Scoring.scoreWin(opts)
  if not score then
    return false, "winning hand has no yaku"
  end
  local isDealer = (winner == st.dealerSeat)
  local honba = st.honba
  local sticksWon = st.riichiSticks
  local deltas = { 0, 0, 0, 0 }
  local payment = { method = info.method, honba = honba, riichiSticks = sticksWon, pays = {} }
  local paid = 0
  if isTsumo then
    if isDealer then
      local each = score.points.tsumoDealerEach + 100 * honba
      for s = 1, 4 do
        if s ~= winner then st.scores[s] = st.scores[s] - each; deltas[s] = deltas[s] - each; paid = paid + each; payment.pays[s] = each end
      end
      payment.dealerEach = each
    else
      for s = 1, 4 do
        if s ~= winner then
          local pay = (s == st.dealerSeat and (score.points.tsumoNonDealerDealerPay + 100 * honba)) or (score.points.tsumoNonDealerOtherPay + 100 * honba)
          st.scores[s] = st.scores[s] - pay; deltas[s] = deltas[s] - pay; paid = paid + pay; payment.pays[s] = pay
        end
      end
    end
    local gain = paid + sticksWon * 1000
    st.scores[winner] = st.scores[winner] + gain; deltas[winner] = deltas[winner] + gain
    payment.from = nil
  else
    local basePay = isDealer and score.points.ronDealer or score.points.ronNonDealer
    local total = basePay + 300 * honba
    st.scores[from] = st.scores[from] - total; deltas[from] = deltas[from] - total
    local gain = total + sticksWon * 1000
    st.scores[winner] = st.scores[winner] + gain; deltas[winner] = deltas[winner] + gain
    payment.from = from; payment.basePay = basePay; payment.honbaPay = 300 * honba; payment.total = total
    paid = total
  end
  st.riichiSticks = 0
  local uraUsed = {}
  if (st.riichi[winner] or 0) > 0 then
    for k = 0, st.totalKans do uraUsed[#uraUsed + 1] = st.deadWall[6 + 2 * k] end
  end
  local res = {
    type = "win", winner = winner, from = from, method = info.method, chankan = isChankan, isDealer = isDealer,
    winTile = tile, winTileType = Hand.typeOf(tile), hand = opts.concealed, melds = Util.copy(st.melds[winner]),
    score = score, han = score.han, fu = score.fu, yakuman = score.yakuman, kazoe = score.kazoe,
    limit = score.limit, base = score.base, yaku = score.yaku, points = score.points,
    payment = payment, deltas = deltas, scoresAfter = Util.copy(st.scores), honba = honba, riichiSticksWon = sticksWon,
    doraIndicators = Util.copy(st.doraIndicators), uraIndicators = uraUsed,
    riichi = st.riichi[winner], winSource = st.lastDrawSource,
  }
  st.handResult = res
  st.pending = nil
  st.suukaikanPending = false
  st.phase = "handEnd"
  st.turnSeat = nil
  st.drawnTile = nil
  res.next = self:planNext(winner == st.dealerSeat)
  return true
end

-- 流局满贯 (nagashi mangan), Tenhou/Mahjong Soul style:
-- at an exhaustive draw, a seat with at least one discard establishes it when
-- every tile in its own river is a terminal or honour and none of those discards
-- was called by another player. The seat's own calls and its hand shape do not
-- matter; called discards disqualify. Abortive draws never count.
function Game:isNagashiMangan(seat)
  local st = self.state
  local list = st and st.discards and st.discards[seat]
  if not list or #list == 0 then return false end
  for i = 1, #list do
    local e = list[i]
    if e.called then return false end
    if not Hand.isTerminalOrHonor(Hand.typeOf(e.tile)) then return false end
  end
  return true
end

function Game:finishDraw(reason)
  local st = self.state
  reason = reason or "exhaustive"
  local abortive = ABORTIVE_DRAW[reason] == true
  local tenpai, tenpaiList = {}, {}
  if not abortive then
    for s = 1, 4 do
      local w = Hand.getWaits(Hand.idsToCounts(st.hands[s]), #st.melds[s])
      tenpai[s] = #w > 0
      if tenpai[s] then tenpaiList[#tenpaiList + 1] = s end
    end
  end
  local T = #tenpaiList
  local deltas = { 0, 0, 0, 0 }
  -- Nagashi mangan is a special exhaustive-draw result, not an abortive one.
  local nagashiSeats, nagashiDetails = {}, {}
  if not abortive and reason == "exhaustive" then
    for s = 1, 4 do
      if self:isNagashiMangan(s) then nagashiSeats[#nagashiSeats + 1] = s end
    end
  end
  local nagashi = #nagashiSeats > 0
  if not abortive and nagashi then
    -- Treat every qualifying seat as winning a mangan tsumo: non-dealer gets
    -- 2000/2000/4000 (8000 total), dealer gets 4000 from each (12000). Multiple
    -- qualifiers settle against each other; net deltas are summed. Draw-style:
    -- honba, riichi sticks and ordinary noten penalties are not applied here.
    for _, w in ipairs(nagashiSeats) do
      local isDealer = (w == st.dealerSeat)
      local pays = {}
      for s = 1, 4 do
        if s ~= w then
          local pay = (isDealer or s == st.dealerSeat) and 4000 or 2000
          pays[s] = pay
          deltas[s] = deltas[s] - pay
          deltas[w] = deltas[w] + pay
        end
      end
      nagashiDetails[#nagashiDetails + 1] = { seat = w, isDealer = isDealer, total = isDealer and 12000 or 8000, pays = pays }
    end
  elseif not abortive and (T == 1 or T == 2 or T == 3) then
    local gain = math.floor(3000 / T + 0.5)
    local loss = math.floor(3000 / (4 - T) + 0.5)
    for s = 1, 4 do
      if tenpai[s] then deltas[s] = gain else deltas[s] = -loss end
    end
  end
  for s = 1, 4 do st.scores[s] = st.scores[s] + deltas[s] end
  local res = {
    type = "draw", reason = reason, abortive = abortive, tenpai = tenpai, tenpaiList = tenpaiList,
    nagashi = nagashi, nagashiSeats = nagashiSeats, nagashiDetails = nagashiDetails,
    deltas = deltas, scoresAfter = Util.copy(st.scores), honba = st.honba, riichiSticks = st.riichiSticks,
    doraIndicators = Util.copy(st.doraIndicators),
  }
  st.handResult = res
  st.pending = nil
  st.suukaikanPending = false
  st.phase = "handEnd"
  st.turnSeat = nil
  st.drawnTile = nil
  -- Draw treatment: dealer continues only when tenpai (same as an ordinary
  -- exhaustive draw), and honba increments through planNext.
  res.next = self:planNext(abortive or (tenpai[st.dealerSeat] and true or false))
  return true
end

function Game:finalizeGame()
  local st = self.state
  local sticks = st.riichiSticks
  local leader = 1
  for s = 2, 4 do if st.scores[s] > st.scores[leader] then leader = s end end
  if sticks > 0 then
    st.scores[leader] = st.scores[leader] + sticks * 1000
    st.riichiSticks = 0
  end
  local ranking = { 1, 2, 3, 4 }
  table.sort(ranking, function(a, b)
    if st.scores[a] ~= st.scores[b] then return st.scores[a] > st.scores[b] end
    return a < b
  end)
  local reason = st.handResult and st.handResult.next and st.handResult.next.reason or "roundEnd"
  st.gameResult = {
    ranking = ranking, scores = Util.copy(st.scores), sticksAwarded = sticks, leader = leader,
    reason = reason, rules = Util.copy(st.rules), seats = Util.copy(st.seats),
  }
  st.phase = "gameEnd"
  return true
end

function Game:doAdvance()
  local st = self.state
  if st.phase ~= "handEnd" or not st.handResult or not st.handResult.next then return false, "nothing to advance" end
  local nxt = st.handResult.next
  if nxt.gameOver then return self:finalizeGame() end
  st.roundWind = nxt.roundWind
  st.handNumber = nxt.handNumber
  st.dealerSeat = nxt.dealerSeat
  st.honba = nxt.honba
  self:prepareHand()
  return true
end

function Game:apply(seat, action)
  if not action or not action.type then return false, "bad action" end
  if action.type == "resolve" then
    local st = self.state
    if st.phase ~= "discardPause" or not st.discardPause then return false, "no discard pause" end
    if seat ~= st.discardPause.from then return false, "resolve must come from discarder seat" end
    return self:resolveDiscardPause()
  end
  local allowed = self:getActions(seat)
  local ok = false
  for i = 1, #allowed do if actionMatches(allowed[i], action) then ok = true; break end end
  if not ok then return false, "illegal action" end
  local t = action.type
  if t == "discard" then return self:doDiscard(seat, action.tile)
  elseif t == "riichi" then return self:doRiichi(seat, action.tile)
  elseif t == "tsumo" then return self:finishWin({ winner = seat, from = nil, tile = self.state.drawnTile, method = "tsumo", chankan = false })
  elseif t == "ankan" then return self:doAnkan(seat, action.tile)
  elseif t == "kakan" then return self:doKakan(seat, action.tile)
  elseif t == "kyuushu" then
    if not self:canKyuushu(seat) then return false, "cannot declare nine terminals" end
    self:finishDraw("kyuushu")
    return true
  elseif t == "pass" then return self:doClaim(seat, { type = "pass" })
  elseif t == "ron" or t == "pon" or t == "kan" or t == "chi" then return self:doClaim(seat, action)
  elseif t == "advance" then return self:doAdvance()
  end
  return false, "unknown action"
end

return Game
