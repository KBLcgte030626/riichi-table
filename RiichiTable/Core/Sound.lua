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

-- VOICEVOX call voices (generated with VOICEVOX CORE 0.17.1; audio only, not models).
-- Credit strings follow the official VOICEVOX VVM README. See VOICE_CREDITS.txt.
Sound.VOICE_ROOT = Sound.ROOT .. "Voices\\"
Sound.VOICE_ORDER = { "kurono", "akashi", "kotarou", "metan", "sora", "usagi", "zunko", "zundamon" }
Sound.VOICE_CALLS = { chi = true, pon = true, kan = true, riichi = true, ron = true, tsumo = true }
Sound.VOICES = {
  kurono = { index = 1, name = "玄野武宏", role = "爽朗青年", label = "玄野", credit = "VOICEVOX:玄野武宏" },
  akashi = { index = 2, name = "雀松朱司", role = "沉稳青年", label = "朱司", credit = "VOICEVOX:雀松朱司" },
  kotarou = { index = 3, name = "白上虎太郎", role = "少年声", label = "虎太郎", credit = "VOICEVOX:白上虎太郎" },
  metan = { index = 4, name = "四国めたん", role = "凛然女声", label = "めたん", credit = "VOICEVOX:四国めたん" },
  sora = { index = 5, name = "九州そら", role = "优雅女声", label = "そら", credit = "VOICEVOX:九州そら" },
  usagi = { index = 6, name = "中国うさぎ", role = "幽玄少女", label = "うさぎ", credit = "VOICEVOX:中国うさぎ" },
  zunko = { index = 7, name = "東北ずん子", role = "温柔女声", label = "ずん子", credit = "VOICEVOX:東北ずん子" },
  zundamon = { index = 8, name = "ずんだもん", role = "元气童声", label = "ずんだもん", credit = "VOICEVOX:ずんだもん" },
}
-- Default "ensemble": four different voices around the table by seat. Every
-- client knows the seat number, so no extra network field is needed.
Sound.ENSEMBLE = { [1] = "kurono", [2] = "metan", [3] = "akashi", [4] = "sora" }

function Sound.NormalizeVoice(value)
  if value == nil or value == "" then return "ensemble" end
  if type(value) == "number" then value = tostring(value) end
  value = string.lower(tostring(value))
  if value == "ensemble" or value == "auto" or value == "on" then return "ensemble" end
  if value == "off" or value == "none" or value == "0" then return "off" end
  local n = tonumber(value)
  if n and Sound.VOICE_ORDER[n] then return Sound.VOICE_ORDER[n] end
  if Sound.VOICES[value] then return value end
  return nil
end

function Sound.VoiceLabel(value)
  value = Sound.NormalizeVoice(value) or "ensemble"
  if value == "ensemble" then return "轮换" end
  if value == "off" then return "关" end
  return (Sound.VOICES[value] and Sound.VOICES[value].label) or "轮换"
end

function Sound.VoiceDisplay(value)
  value = Sound.NormalizeVoice(value) or "ensemble"
  if value == "ensemble" then return "轮换（东家玄野 / 南家めたん / 西家朱司 / 北家そら）" end
  if value == "off" then return "关闭（保留木击牌声）" end
  local v = Sound.VOICES[value]
  return v and (v.name .. "（" .. v.role .. "）") or "轮换"
end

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
  self.voice = Sound.NormalizeVoice(env.voice or (self.db and self.db.voice)) or "ensemble"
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
function Sound:PlayPath(path, force)
  if type(path) ~= "string" or path == "" then return false end
  if not force and not self:IsEnabled() then return false end
  local play = self.env.play
  if not play and type(PlaySoundFile) == "function" then play = PlaySoundFile end
  if not play then return false end
  local ok, result = pcall(play, path, Sound.CHANNEL)
  return ok and result ~= false
end

function Sound:PlayFile(file, force)
  if type(file) ~= "string" or file == "" then return false end
  return self:PlayPath(Sound.ROOT .. file, force)
end

function Sound:GetVoiceSetting() return self.voice end

function Sound:SetVoiceSetting(value)
  local normalized = Sound.NormalizeVoice(value)
  if not normalized then return nil end
  self.voice = normalized
  if self.db then self.db.voice = normalized end
  return normalized
end

function Sound:CycleVoiceSetting()
  local seq = { "ensemble" }
  for i = 1, #Sound.VOICE_ORDER do seq[#seq + 1] = Sound.VOICE_ORDER[i] end
  seq[#seq + 1] = "off"
  local at = 1
  for i = 1, #seq do if seq[i] == self.voice then at = i; break end end
  return self:SetVoiceSetting(seq[at % #seq + 1])
end

function Sound:VoiceForSeat(seat)
  if self.voice == "off" then return nil end
  if self.voice == "ensemble" then
    local s = tonumber(seat) or 1
    s = ((math.floor(s) - 1) % 4) + 1
    return Sound.ENSEMBLE[s] or Sound.ENSEMBLE[1]
  end
  if Sound.VOICES[self.voice] then return self.voice end
  return nil
end

function Sound:VoiceFileForSeat(seat, callName)
  if not Sound.VOICE_CALLS[callName] then return nil end
  local key = self:VoiceForSeat(seat)
  if not key then return nil end
  return Sound.VOICE_ROOT .. key .. "_" .. callName .. ".ogg"
end

-- Plays a specific call ("chi", "pon", "kan", "riichi", "ron", "tsumo") in
-- the voice selected for a seat. force is only for the /mj voice test preview.
function Sound:PlayVoice(callName, seat, force)
  if not force and not self:IsEnabled() then return false end
  local path = self:VoiceFileForSeat(seat, callName)
  if not path then return false end
  return self:PlayPath(path, true)
end

function Sound:OnCue(cue, seat)
  if not self:IsEnabled() then return false end
  local key = type(cue) == "table" and cue.cue or cue
  local cueSeat = type(cue) == "table" and (cue.seat or seat) or seat
  if key == "discard" then
    -- On a riichi declaration the voice announces the call; skip the wood tap
    -- so the two SFX-channel clips do not start on top of each other. With
    -- voices off (or no voice for the seat), keep the wood tap on every discard.
    local riichi = type(cue) == "table" and cue.riichi == true
    if riichi and self:VoiceForSeat(cueSeat) then return false end
    local file = Sound.ASSETS[key]
    return file ~= nil and self:PlayFile(file) or false
  end
  if key == "win" then
    local method = type(cue) == "table" and cue.method or nil
    if method == "ron" or method == "tsumo" then return self:PlayVoice(method, cueSeat) end
    return false
  end
  if Sound.VOICE_CALLS[key] then return self:PlayVoice(key, cueSeat) end
  return false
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
