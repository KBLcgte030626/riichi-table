-- Riichi Table - sound cue detection, VOICEVOX call playback, and Session emission tests (offline).
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local ns = {}
local function load(f) assert(loadfile(root .. "/RiichiTable/" .. f))("RiichiTable", ns) end
for _, f in ipairs({ "Core/Util.lua", "Core/Constants.lua", "Core/Sound.lua", "Core/Hand.lua", "Core/Scoring.lua", "Core/Game.lua", "Core/AI.lua", "Net/Protocol.lua", "Net/Session.lua" }) do load(f) end
local Sound, Session, Game = ns.Sound, ns.Session, ns.Game
local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function tail(t) return t[#t] end

-- Player / fallback behavior ----------------------------------------------------
do
  local played = {}
  local db = {}
  local player = Sound.new({ db = db, play = function(path, channel) played[#played + 1] = { path, channel }; return true end })
  check(player:IsEnabled() == true, "sound enabled by default")
  check(player:GetVoiceSetting() == "ensemble", "voice ensemble by default")
  check(db.sound == nil and db.voice == nil, "defaults are not written until changed")

  check(player:OnCue({ cue = "discard", seat = 1 }) == true, "discard cue plays")
  check(#played == 1 and played[1][1] == Sound.ROOT .. "tile_click.mp3" and played[1][2] == "SFX", "wood click uses expected asset and SFX channel", tail(played) and tail(played)[1])
  check(player:OnCue("discard") == true, "string cue name is accepted")

  -- ensemble: seat 1 kurono, seat 2 metan, seat 3 akashi, seat 4 sora
  check(player:OnCue({ cue = "chi", seat = 2 }) == true and tail(played)[1] == Sound.VOICE_ROOT .. "metan_chi.ogg", "ensemble seat 2 chi uses metan voice", tail(played) and tail(played)[1])
  check(player:OnCue({ cue = "pon", seat = 3 }) == true and tail(played)[1] == Sound.VOICE_ROOT .. "akashi_pon.ogg", "ensemble seat 3 pon uses akashi voice", tail(played) and tail(played)[1])
  check(player:OnCue({ cue = "kan", seat = 4 }) == true and tail(played)[1] == Sound.VOICE_ROOT .. "sora_kan.ogg", "ensemble seat 4 kan uses sora voice", tail(played) and tail(played)[1])
  check(player:OnCue({ cue = "riichi", seat = 1 }) == true and tail(played)[1] == Sound.VOICE_ROOT .. "kurono_riichi.ogg", "ensemble seat 1 riichi uses kurono voice", tail(played) and tail(played)[1])
  check(player:OnCue({ cue = "win", seat = 3, method = "ron" }) == true and tail(played)[1] == Sound.VOICE_ROOT .. "akashi_ron.ogg", "ron win uses winner seat voice and ron clip", tail(played) and tail(played)[1])
  check(player:OnCue({ cue = "win", seat = 2, method = "tsumo" }) == true and tail(played)[1] == Sound.VOICE_ROOT .. "metan_tsumo.ogg", "tsumo win uses winner seat voice and tsumo clip", tail(played) and tail(played)[1])
  local beforeUnknown = #played
  check(player:OnCue({ cue = "draw", seat = 1 }) == false and player:OnCue({ cue = "win", seat = 1, method = "draw" }) == false and #played == beforeUnknown, "unknown/non-win result cues stay silent")

  local beforeRiichiDiscard = #played
  check(player:OnCue({ cue = "discard", seat = 2, riichi = true }) == false and #played == beforeRiichiDiscard, "riichi discard defers wood tap to the riichi voice")
  check(player:OnCue({ cue = "riichi", seat = 2 }) == true and tail(played)[1] == Sound.VOICE_ROOT .. "metan_riichi.ogg", "riichi voice follows after deferred tap")

  check(player:SetVoiceSetting("4") == "metan" and db.voice == "metan", "voice 4 selects metan and persists")
  check(player:GetVoiceSetting() == "metan" and Sound.VoiceLabel("metan") == "めたん", "single voice setting and short label")
  check(Sound.VoiceDisplay("metan"):find("四国めたん", 1, true) ~= nil and Sound.VoiceDisplay("ensemble"):find("玄野", 1, true) ~= nil, "display names include character and ensemble cast")
  local beforeSingle = #played
  check(player:OnCue({ cue = "chi", seat = 1 }) == true and tail(played)[1] == Sound.VOICE_ROOT .. "metan_chi.ogg", "single voice ignores seat for chi")
  check(player:OnCue({ cue = "kan", seat = 4 }) == true and tail(played)[1] == Sound.VOICE_ROOT .. "metan_kan.ogg", "single voice ignores seat for kan")
  check(#played == beforeSingle + 2, "single voice calls each play once")
  check(player:SetVoiceSetting("bogus") == nil and player:GetVoiceSetting() == "metan", "invalid voice setting leaves current value")
  check(player:OnCue({ cue = "kan", seat = 99 }) == true and tail(played)[1] == Sound.VOICE_ROOT .. "metan_kan.ogg", "unknown seat still maps safely")

  check(player:SetVoiceSetting("off") == "off" and db.voice == "off", "voices can be disabled independently")
  local beforeOff = #played
  check(player:OnCue({ cue = "chi", seat = 1 }) == false and player:OnCue({ cue = "riichi", seat = 1 }) == false and player:OnCue({ cue = "win", seat = 1, method = "ron" }) == false, "voices off silences calls and wins")
  check(player:OnCue({ cue = "discard", seat = 1, riichi = true }) == true and tail(played)[1] == Sound.ROOT .. "tile_click.mp3", "voices off restores wood tap on riichi discard")
  check(#played == beforeOff + 1, "voices off does not silence the discard click")
  check(player:PlayVoice("ron", 1, true) == false, "voice test cannot play when voice setting is off")

  check(player:SetVoiceSetting("ensemble") == "ensemble", "ensemble can be restored from off")
  player:SetEnabled(false)
  local beforeDisabled = #played
  check(db.sound == false and player:OnCue("discard") == false and player:OnCue({ cue = "win", seat = 1, method = "ron" }) == false and #played == beforeDisabled, "disabled sound blocks tap and voices")
  check(player:PlayFile("tile_click.mp3", true) == true and #played == beforeDisabled + 1, "explicit sound test can force playback")
  check(player:PlayVoice("ron", 1, true) == true and tail(played)[1] == Sound.VOICE_ROOT .. "kurono_ron.ogg", "explicit voice test can preview while sound is disabled")
  check(player:PlayVoice("ron", 1, false) == false, "non-force voice playback respects disabled state")

  db.sound = true
  local restored = Sound.new({ db = db, play = function() end })
  check(restored:IsEnabled() == true and restored:GetVoiceSetting() == "ensemble", "sound and voice settings read back from db")
  check(restored:SetVoiceSetting("zundamon") == "zundamon", "voice name string is accepted")
  local seqplayer = Sound.new({ play = function() end })
  local want = { "kurono", "akashi", "kotarou", "metan", "sora", "usagi", "zunko", "zundamon", "off", "ensemble" }
  local okCycle = true
  for i = 1, #want do if seqplayer:CycleVoiceSetting() ~= want[i] then okCycle = false; break end end
  check(okCycle, "help button cycle covers ensemble, all 8 voices, off, and wraps")

  local bad = Sound.new({ play = function() error("missing audio device") end })
  check(bad:OnCue("discard") == false and bad:OnCue({ cue = "win", seat = 1, method = "ron" }) == false, "playback errors are swallowed for taps and voices")
  local off = Sound.new({ enabled = false, play = function() return true end })
  check(off:OnCue("discard") == false and off:OnCue({ cue = "chi", seat = 1 }) == false, "disabled player never calls playback")
  local missing = Sound.new({ enabled = true })
  check(missing:OnCue("discard") == false and missing:OnCue({ cue = "chi", seat = 1 }) == false, "missing PlaySoundFile is harmless")
end

-- Voice registry, bundled files and credits -------------------------------------
do
  check(#Sound.VOICE_ORDER == 8, "eight voices registered")
  local seen, okIndex = {}, true
  local credits = {}
  for _, key in ipairs(Sound.VOICE_ORDER) do
    local v = Sound.VOICES[key]
    check(v ~= nil, "voice metadata exists for " .. key)
    if v then
      if seen[key] or v.index < 1 or v.index > 8 then okIndex = false end
      seen[key] = true
      check(v.credit:match("^VOICEVOX:") ~= nil and v.credit:find(v.name, 1, true) ~= nil, "canonical credit for " .. key, v.credit)
      check(type(v.role) == "string" and v.role ~= "" and type(v.label) == "string" and v.label ~= "", "role/label present for " .. key)
      credits[#credits + 1] = v.credit
    end
  end
  check(okIndex, "voice registry keys and indices are unique")
  for seat = 1, 4 do check(Sound.ENSEMBLE[seat] ~= nil and Sound.VOICES[Sound.ENSEMBLE[seat]] ~= nil, "ensemble seat " .. seat .. " maps to a registered voice") end
  local dir = root .. "/RiichiTable/Media/Sounds/Voices/"
  for _, key in ipairs(Sound.VOICE_ORDER) do
    for call in pairs(Sound.VOICE_CALLS) do
      local f = assert(io.open(dir .. key .. "_" .. call .. ".ogg", "rb"), "missing " .. key .. "_" .. call .. ".ogg")
      local magic = f:read(4); f:close()
      check(magic == "OggS", "valid Ogg file " .. key .. "_" .. call .. ".ogg")
    end
  end
  local fc = assert(io.open(root .. "/RiichiTable/Media/Sounds/VOICE_CREDITS.txt", "r"))
  local creditsText = fc:read("*a"); fc:close()
  for _, credit in ipairs(credits) do check(creditsText:find(credit, 1, true) ~= nil, "credits file contains " .. credit) end
  check(creditsText:find("virvoxproject.com", 1, true) ~= nil and creditsText:find("zunko.jp/con_ongen_kiyaku.html", 1, true) ~= nil, "credits file links both voice library terms")
  local ft = assert(io.open(root .. "/RiichiTable/Media/Sounds/VOICEVOX_MODEL_TERMS.txt", "r"))
  local termsText = ft:read("*a"); ft:close()
  check(termsText:find("VOICEVOX", 1, true) ~= nil and termsText:find("利用規約", 1, true) ~= nil, "official VOICEVOX model terms bundled")
  check(Sound.NormalizeVoice("3") == "kotarou" and Sound.NormalizeVoice("0") == "off" and Sound.NormalizeVoice(5) == "sora" and Sound.NormalizeVoice("auto") == "ensemble", "voice aliases normalize correctly")
end

-- Snapshot / Diff pure transition rules --------------------------------------
local function baseState()
  return { handSerial = 1, phase = "discard", discards = { {}, {}, {}, {} }, riichi = { 0, 0, 0, 0 }, melds = { {}, {}, {}, {} } }
end
local function diffStates(before, after)
  return Sound.Diff(Sound.Snapshot(before), Sound.Snapshot(after), 1, { type = "discard" })
end
do
  local a = baseState(); local b = baseState(); b.discards[2][1] = { tile = 5, riichi = false }
  local cues = diffStates(a, b)
  check(#cues == 1 and cues[1].cue == "discard" and cues[1].seat == 2 and cues[1].tile == 5 and cues[1].riichi == false, "plain discard emits discard cue")

  a = baseState(); b = baseState(); b.discards[3][1] = { tile = 7, riichi = true }; b.riichi[3] = 1
  cues = diffStates(a, b)
  check(#cues == 2 and cues[1].cue == "discard" and cues[1].riichi == true and cues[2].cue == "riichi" and cues[2].seat == 3, "riichi discard emits discard then riichi cue")
  cues = diffStates(b, b)
  check(#cues == 0, "unchanged state emits no cues")

  for _, kind in ipairs({ "chi", "pon", "ankan", "minkan" }) do
    a = baseState(); b = baseState(); b.melds[2][1] = { kind = kind, t = 5 }
    cues = diffStates(a, b)
    local want = (kind == "chi" and "chi") or (kind == "pon" and "pon") or "kan"
    check(#cues == 1 and cues[1].cue == want and cues[1].seat == 2 and cues[1].kind == kind, "new meld maps " .. kind .. " to " .. want)
  end
  local pon = baseState(); pon.melds[4][1] = { kind = "pon", t = 12 }
  local kakan = baseState(); kakan.melds[4][1] = { kind = "kakan", t = 12 }
  cues = diffStates(baseState(), pon)
  check(#cues == 1 and cues[1].cue == "pon", "adding a plain pon emits pon, not kan")
  cues = Sound.Diff(Sound.Snapshot(pon), Sound.Snapshot(kakan))
  check(#cues == 1 and cues[1].cue == "kan" and cues[1].kind == "kakan" and cues[1].seat == 4, "pon to kakan upgrade emits kan cue")

  a = baseState(); b = baseState(); b.handResult = { type = "win", winner = 3, from = 2, method = "ron", chankan = false }
  cues = diffStates(a, b)
  check(#cues == 1 and cues[1].cue == "win" and cues[1].seat == 3 and cues[1].winner == 3 and cues[1].from == 2 and cues[1].method == "ron", "ron result emits win cue")
  cues = diffStates(a, baseState())
  check(#cues == 0, "normal state emits no win cue")
  local ts = baseState(); ts.handResult = { type = "win", winner = 3, from = nil, method = "tsumo", chankan = false }
  cues = diffStates(a, ts)
  check(#cues == 1 and cues[1].cue == "win" and cues[1].method == "tsumo" and cues[1].from == nil, "tsumo result emits win cue with method")
  cues = diffStates(b, baseState())
  check(#cues == 0, "win result already present is not repeated")
  local dr = baseState(); dr.handResult = { type = "draw", reason = "exhaustive" }
  check(#diffStates(a, dr) == 0, "exhaustive draw does not emit win cue")

  a = baseState(); b = baseState(); b.handSerial = 2; b.discards[1][1] = { tile = 34, riichi = false }
  cues = diffStates(a, b)
  check(#cues == 0, "handSerial change suppresses all transition cues")
  check(#Sound.Diff(nil, Sound.Snapshot(b)) == 0, "nil snapshot yields no cues")
end

-- Session live-action integration --------------------------------------------
do
  local seed
  for n = 1, 200 do
    local g = Game.new(n, { "P1", "P2", "P3", "P4" })
    if g.state.dealerSeat == 1 then seed = n; break end
  end
  check(seed ~= nil, "found deterministic seed with seat 1 initially dealing")
  local cues, played = {}, {}
  local player = Sound.new({ db = {}, play = function(path, channel) played[#played + 1] = { path, channel }; return true end })
  local ses = Session.new({
    myId = "P1",
    clock = function() return 100 end,
    newSeed = function() return seed end,
    getGroupIds = function() return { "P1" } end,
    inGroup = function() return true end,
    onChange = function() end,
    notify = function() end,
    onCue = function(cue) cues[#cues + 1] = cue; player:OnCue(cue) end,
  })
  check(ses:CreateLocalPractice({ length = "tonpuusen", aka = true, kuitan = true }) == true, "local practice session starts")
  check(#cues == 0 and #played == 0, "starting a hand emits no cues or sounds")
  local actions = ses.game:getActions(1)
  local discard
  for _, a in ipairs(actions) do if a.type == "discard" then discard = a; break end end
  check(discard ~= nil, "seat 1 has a legal discard")
  check(ses:RequestAction(discard) == true, "seat 1 discard succeeds")
  check(#cues == 1 and cues[1].cue == "discard" and cues[1].seat == 1, "live local discard emits exactly one discard cue", #cues)
  check(#played == 1 and played[1][1] == Sound.ROOT .. "tile_click.mp3", "live discard plays wood tap for a non-riichi discard", played[1] and played[1][1])
  local beforeBad = #cues
  check(ses:RequestAction({ type = "tsumo" }) == false and #cues == beforeBad, "rejected action emits no cue")

  -- A second session whose callback raises must still complete gameplay.
  local boom = Session.new({
    myId = "P1", clock = function() return 100 end, newSeed = function() return seed end,
    getGroupIds = function() return { "P1" } end, inGroup = function() return true end,
    onChange = function() end, notify = function() end,
    onCue = function() error("broken audio callback") end,
  })
  boom:CreateLocalPractice({ length = "tonpuusen", aka = true, kuitan = true })
  local a2; for _, a in ipairs(boom.game:getActions(1)) do if a.type == "discard" then a2 = a; break end end
  check(a2 ~= nil and boom:RequestAction(a2) == true and boom.seq == 1, "audio callback error cannot break gameplay")
end

print(string.format("SOUND TESTS: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
