-- Riichi Table - sound cue detection and lightweight WoW audio playback
-- Pure Lua (no WoW APIs in Snapshot/Diff) so the cue rules are unit-testable offline.
local addonName, NS = ...
local Sound = {}
NS.Sound = Sound

Sound.ROOT = "Interface\\AddOns\\RiichiTable\\Media\\Sounds\\"
Sound.CHANNEL = "SFX"

-- Logical cue name -> bundled audio file. Cues without an entry are silent for now;
-- future voice / call packs can add files here without touching game logic.
Sound.ASSETS = {
  discard = "tile_click.mp3", -- UI Click Soft Wood V04 by zenosounds (CC BY 4.0)
}

-- Sound player ---------------------------------------------------------------
-- env: enabled (boolean, optional), db (SavedVariables table, optional),
--      play (function(path, channel), optional; defaults to WoW PlaySoundFile).
function Sound.new(env)
  env = env or {}
  local self = setmetatable({ env = env }, { __index = Sound })
  self.db = env.db
  self.enabled = env.enabled
  if self.enabled == nil then self.enabled = not (self.db and self.db.sound == false) end
  self.enabled = self.enabled and true or false
  return self
end

function Sound:IsEnabled() return self.enabled == true end

function Sound:SetEnabled(on)
  self.enabled = on and true or false
  if self.db then self.db.sound = self.enabled end
  return self.enabled
end

function Sound:Toggle() return self:SetEnabled(not self:IsEnabled()) end

-- force=true is used only by the explicit /mj sound test command.
function Sound:PlayFile(file, force)
  if type(file) ~= "string" or file == "" then return false end
  if not force and not self:IsEnabled() then return false end
  local play = self.env.play
  if not play and type(PlaySoundFile) == "function" then play = PlaySoundFile end
  if not play then return false end
  local ok, result = pcall(play, Sound.ROOT .. file, Sound.CHANNEL)
  return ok and result ~= false
end

function Sound:OnCue(cue)
  if not self:IsEnabled() then return false end
  local key = type(cue) == "table" and cue.cue or cue
  local file = key and Sound.ASSETS[key]
  if not file then return false end
  return self:PlayFile(file)
end

-- State snapshots and transition cues ---------------------------------------
-- Only facts visible in the public Game state are compared. This avoids emitting
-- cues for a player's private decision until the action actually resolves.
local function copyMeld(m)
  return { kind = m.kind, t = m.t, calledId = m.calledId, from = m.from }
end

function Sound.Snapshot(state)
  if type(state) ~= "table" then return nil end
  local snap = { handSerial = state.handSerial or 0, phase = state.phase, discards = {}, riichi = {}, melds = {} }
  for s = 1, 4 do
    local ds = (state.discards and state.discards[s]) or {}
    local last = ds[#ds]
    snap.discards[s] = {
      count = #ds,
      last = last and { tile = last.tile, riichi = last.riichi == true } or nil,
    }
    snap.riichi[s] = (state.riichi and state.riichi[s]) or 0
    local ms = {}
    local src = (state.melds and state.melds[s]) or {}
    for i = 1, #src do ms[i] = copyMeld(src[i]) end
    snap.melds[s] = ms
  end
  local hr = state.handResult
  if hr then
    snap.handResult = {
      type = hr.type, winner = hr.winner, from = hr.from,
      method = hr.method, chankan = hr.chankan == true,
    }
  end
  return snap
end

local function meldCue(kind)
  if kind == "chi" then return "chi" end
  if kind == "pon" then return "pon" end
  if kind == "ankan" or kind == "minkan" or kind == "kakan" then return "kan" end
  return nil
end

-- Return cues in a stable order: discards, then melds, then wins.
-- before/after are snapshots from Sound.Snapshot; a different handSerial is a
-- fresh deal/advance and intentionally produces no cues.
function Sound.Diff(before, after, seat, action)
  local cues = {}
  if type(before) ~= "table" or type(after) ~= "table" then return cues end
  if (before.handSerial or 0) ~= (after.handSerial or 0) then return cues end

  for s = 1, 4 do
    local b = before.discards[s] or { count = 0 }
    local a = after.discards[s] or { count = 0 }
    local n = (a.count or 0) - (b.count or 0)
    if n > 0 then
      local d = a.last or b.last or {}
      local riichi = d.riichi == true
      cues[#cues + 1] = { cue = "discard", seat = s, tile = d.tile, riichi = riichi, count = n }
      if riichi and (after.riichi[s] or 0) > (before.riichi[s] or 0) then
        cues[#cues + 1] = { cue = "riichi", seat = s, tile = d.tile }
      end
    end
  end

  for s = 1, 4 do
    local bm = before.melds[s] or {}
    local am = after.melds[s] or {}
    for i = #bm + 1, #am do
      local kind = am[i].kind
      local cue = meldCue(kind)
      if cue then cues[#cues + 1] = { cue = cue, seat = s, kind = kind, meld = i } end
    end
    for i = 1, math.min(#bm, #am) do
      if bm[i].kind == "pon" and am[i].kind == "kakan" then
        cues[#cues + 1] = { cue = "kan", seat = s, kind = "kakan", meld = i }
      end
    end
  end

  local bhr, ahr = before.handResult, after.handResult
  if ahr and ahr.type == "win" and not (bhr and bhr.type == "win") then
    cues[#cues + 1] = {
      cue = "win", seat = ahr.winner, winner = ahr.winner, from = ahr.from,
      method = ahr.method, chankan = ahr.chankan == true,
    }
  end
  return cues
end

return Sound
