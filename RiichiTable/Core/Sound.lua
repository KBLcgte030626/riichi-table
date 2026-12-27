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
  countdown = "countdown_tick.mp3", -- user-supplied countdown_tick_1s.wav, transcoded without gain changes
}

-- WoW's PlaySoundFile(path, channel) has no per-sound volume argument, so the
-- base loudness boost is baked into the bundled audio itself. Since 1.1.4 the
-- wood click and all 48 VOICEVOX call clips carry a shared +3 dB master gain
-- (voice peaks soft-limited). Since 1.1.5 the wood click alone gets a further
-- +3 dB (total +6 dB vs the source preview; mean about -22.3 dB, peak -1.1 dB),
-- while voice clips keep the +3 dB setting. Playback remains on the client SFX
-- channel and respects the game's sound-effects slider.
Sound.BASE_GAIN_DB = 3.0
Sound.DISCARD_EXTRA_GAIN_DB = 3.0
Sound.DISCARD_TOTAL_GAIN_DB = 6.0
Sound.COUNTDOWN_GAIN_DB = 6.0 -- baked into countdown_tick.mp3 in 1.1.9 (peak-limited at -0.45 dBFS)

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
-- Manual fallback "ensemble": four different voices around the table by seat.
-- Every client knows the seat number, so no extra network field is needed.
Sound.ENSEMBLE = { [1] = "kurono", [2] = "metan", [3] = "akashi", [4] = "sora" }

-- Default "auto": pick a voice from the seat owner's WoW race + sex. This uses
-- only client-side public unit information (UnitRace / UnitSex); there is no
-- extra network field. If a unit/race/sex cannot be read (spectator not in the
-- group, pet/bot seat, unknown future race, restricted secret value), auto mode
-- falls back to the deterministic ensemble above.
-- The rows are an original style match, NOT Blizzard's official race voices.
Sound.RACE_VOICES = {
  human = { male = "kurono", female = "metan" },          -- Human 人类
  orc = { male = "akashi", female = "metan" },            -- Orc 兽人
  dwarf = { male = "kurono", female = "zunko" },          -- Dwarf 矮人
  nightelf = { male = "akashi", female = "sora" },       -- Night Elf 暗夜精灵
  scourge = { male = "akashi", female = "usagi" },       -- Undead 亡灵
  tauren = { male = "akashi", female = "zunko" },        -- Tauren 牛头人
  gnome = { male = "kotarou", female = "zundamon" },     -- Gnome 侏儒
  troll = { male = "kurono", female = "metan" },         -- Troll 巨魔
  goblin = { male = "kotarou", female = "zundamon" },    -- Goblin 地精
  bloodelf = { male = "kurono", female = "sora" },       -- Blood Elf 血精灵
  draenei = { male = "akashi", female = "zunko" },       -- Draenei 德莱尼
  worgen = { male = "akashi", female = "metan" },        -- Worgen 狼人
  pandaren = { male = "kurono", female = "zunko" },      -- Pandaren 熊猫人
  nightborne = { male = "akashi", female = "sora" },    -- Nightborne 夜之子
  highmountain = { male = "akashi", female = "zunko" },  -- Highmountain Tauren 至高岭牛头人
  voidelf = { male = "akashi", female = "usagi" },       -- Void Elf 虚空精灵
  lightforged = { male = "kurono", female = "metan" },   -- Lightforged Draenei 光铸德莱尼
  zandalari = { male = "akashi", female = "sora" },      -- Zandalari Troll 赞达拉巨魔
  kultiran = { male = "kurono", female = "metan" },      -- Kul Tiran 库尔提拉斯人
  vulpera = { male = "kotarou", female = "zundamon" },   -- Vulpera 狐人
  maghar = { male = "akashi", female = "metan" },       -- Mag'har Orc 玛格汉兽人
  darkiron = { male = "kurono", female = "metan" },      -- Dark Iron Dwarf 黑铁矮人
  mechagnome = { male = "kotarou", female = "zundamon" },-- Mechagnome 机械侏儒
  dracthyr = { male = "kurono", female = "usagi" },      -- Dracthyr 龙希尔
  earthen = { male = "akashi", female = "zunko" },       -- Earthen 土灵
  harronir = { male = "akashi", female = "usagi" },      -- Harronir/Haranir 哈籁尼尔
}

-- English raceFile / alternate spellings / zhCN localized race names. Keys are
-- normalized with NormalizeRaceToken (lowercase, no whitespace or punctuation).
Sound.RACE_ALIASES = {
  human = "human", ["人类"] = "human",
  orc = "orc", ["兽人"] = "orc",
  dwarf = "dwarf", ["矮人"] = "dwarf",
  nightelf = "nightelf", ["暗夜精灵"] = "nightelf",
  scourge = "scourge", undead = "scourge", forsaken = "scourge", ["亡灵"] = "scourge", ["被遗忘者"] = "scourge",
  tauren = "tauren", ["牛头人"] = "tauren",
  gnome = "gnome", ["侏儒"] = "gnome",
  troll = "troll", ["巨魔"] = "troll",
  goblin = "goblin", ["地精"] = "goblin",
  bloodelf = "bloodelf", ["血精灵"] = "bloodelf",
  draenei = "draenei", ["德莱尼"] = "draenei",
  worgen = "worgen", ["狼人"] = "worgen",
  pandaren = "pandaren", ["熊猫人"] = "pandaren",
  nightborne = "nightborne", ["夜之子"] = "nightborne",
  highmountaintauren = "highmountain", highmountain = "highmountain", ["至高岭牛头人"] = "highmountain",
  voidelf = "voidelf", ["虚空精灵"] = "voidelf",
  lightforgeddraenei = "lightforged", lightforged = "lightforged", ["光铸德莱尼"] = "lightforged",
  zandalaritroll = "zandalari", zandalari = "zandalari", ["赞达拉巨魔"] = "zandalari",
  kultiran = "kultiran", kultiranhuman = "kultiran", ["库尔提拉斯人"] = "kultiran",
  vulpera = "vulpera", ["狐人"] = "vulpera",
  magharorc = "maghar", maghar = "maghar", ["玛格汉兽人"] = "maghar",
  darkirondwarf = "darkiron", darkiron = "darkiron", ["黑铁矮人"] = "darkiron",
  mechagnome = "mechagnome", mechagnom = "mechagnome", ["机械侏儒"] = "mechagnome",
  dracthyr = "dracthyr", ["龙希尔"] = "dracthyr",
  earthen = "earthen", ["土灵"] = "earthen",
  harronir = "harronir", haranir = "harronir", ["哈籁尼尔"] = "harronir", ["哈拉尼尔"] = "harronir",
}

-- numeric fallback when a client returns no raceFile/localized name (base races are stable).
Sound.RACE_IDS = {
  [1] = "human", [2] = "orc", [3] = "dwarf", [4] = "nightelf", [5] = "scourge", [6] = "tauren",
  [7] = "gnome", [8] = "troll", [9] = "goblin", [10] = "bloodelf", [11] = "draenei", [22] = "worgen",
  [24] = "pandaren", [25] = "pandaren", [26] = "pandaren", [31] = "zandalari", [32] = "kultiran",
  [34] = "darkiron", [52] = "dracthyr", [70] = "dracthyr", [84] = "earthen", [85] = "earthen",
  [86] = "harronir", [87] = "harronir",
}

function Sound.NormalizeRaceToken(raw)
  if raw == nil then return nil end
  local s = string.lower(tostring(raw)):gsub("[%s%p]", "")
  if s == "" then return nil end
  return s
end

-- Accept either a canonical key or a profile table from App:GetSeatProfile
-- ({ english=..., localized=..., id=..., sex=... }, or similar test tables).
function Sound.RaceKey(profile)
  if type(profile) == "string" then
    local n = Sound.NormalizeRaceToken(profile)
    return n and Sound.RACE_ALIASES[n] or nil
  end
  if type(profile) ~= "table" then return nil end
  for _, field in ipairs({ "english", "race", "localized", "name" }) do
    local raw = profile[field]
    if type(raw) == "string" then
      local n = Sound.NormalizeRaceToken(raw)
      local key = n and Sound.RACE_ALIASES[n] or nil
      if key then return key end
    end
  end
  local id = tonumber(profile.id or profile.raceID or profile.raceId)
  return id and Sound.RACE_IDS[id] or nil
end

function Sound.NormalizeSex(sex)
  if type(sex) == "string" then sex = string.lower(sex) end
  if sex == 3 or sex == "3" or sex == "female" or sex == "f" or sex == "女" then return "female" end
  if sex == 2 or sex == "2" or sex == "male" or sex == "m" or sex == "男" then return "male" end
  return nil
end

-- Resolve a race + sex profile to a built-in voice key. Unknown future races
-- still get a gender-appropriate voice; unknown sex falls back to the row's male
-- voice; unknown race+sex returns nil so the caller can use ensemble rotation.
function Sound.VoiceForProfile(profile, seat)
  if type(profile) ~= "table" then return nil end
  local sex = Sound.NormalizeSex(profile.sex)
  local s = tonumber(seat) or 1
  local raceKey = Sound.RaceKey(profile)
  local row = raceKey and Sound.RACE_VOICES[raceKey] or nil
  if row then
    if sex == "female" then return row.female or row.male end
    if sex == "male" then return row.male or row.female end
    return row.male or row.female
  end
  if sex == "male" then return ({ "kurono", "akashi" })[((math.floor(s) - 1) % 2) + 1] end
  if sex == "female" then return ({ "metan", "sora", "usagi", "zunko" })[((math.floor(s) - 1) % 4) + 1] end
  return nil
end

function Sound.NormalizeVoice(value)
  if value == nil or value == "" then return "auto" end
  if type(value) == "number" then value = tostring(value) end
  value = string.lower(tostring(value))
  if value == "auto" or value == "race" or value == "gender" or value == "on" then return "auto" end
  if value == "ensemble" or value == "seat" then return "ensemble" end
  if value == "off" or value == "none" or value == "0" then return "off" end
  local n = tonumber(value)
  if n and Sound.VOICE_ORDER[n] then return Sound.VOICE_ORDER[n] end
  if Sound.VOICES[value] then return value end
  return nil
end

function Sound.VoiceLabel(value)
  value = Sound.NormalizeVoice(value) or "auto"
  if value == "auto" then return "自动" end
  if value == "ensemble" then return "轮换" end
  if value == "off" then return "关" end
  return (Sound.VOICES[value] and Sound.VOICES[value].label) or "轮换"
end

function Sound.VoiceDisplay(value)
  value = Sound.NormalizeVoice(value) or "auto"
  if value == "auto" then return "自动（按角色种族与性别；读不到时按座位轮换）" end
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
  self.voice = Sound.NormalizeVoice(env.voice or (self.db and self.db.voice)) or "auto"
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

-- Final-seconds consideration warning. It is intentionally independent of the
-- voice preset (voice off still keeps sound effects), but respects master SFX.
function Sound:PlayCountdownTick(force)
  return self:PlayFile(Sound.ASSETS.countdown, force)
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
  local seq = { "auto", "ensemble" }
  for i = 1, #Sound.VOICE_ORDER do seq[#seq + 1] = Sound.VOICE_ORDER[i] end
  seq[#seq + 1] = "off"
  local at = 1
  for i = 1, #seq do if seq[i] == self.voice then at = i; break end end
  return self:SetVoiceSetting(seq[at % #seq + 1])
end

function Sound:VoiceForSeat(seat)
  if self.voice == "off" then return nil end
  if self.voice == "auto" then
    local profile
    if type(self.env.profile) == "function" then
      local ok, p = pcall(self.env.profile, seat, self)
      if ok and type(p) == "table" then profile = p end
    end
    if profile then
      local key = Sound.VoiceForProfile(profile, seat)
      if key then return key end
    end
    local s = ((math.floor(tonumber(seat) or 1) - 1) % 4) + 1
    return Sound.ENSEMBLE[s] or Sound.ENSEMBLE[1]
  end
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
