-- Riichi Table - sound cue detection, audio fallback, and Session emission tests (offline).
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

-- Player/fallback behavior ----------------------------------------------------
do
  local played = {}
  local db = {}
  local player = Sound.new({ db = db, play = function(path, channel) played[#played + 1] = { path, channel }; return true end })
  check(player:IsEnabled() == true, "sound enabled by default")
  check(player:OnCue({ cue = "discard", seat = 1 }) == true, "discard cue plays")
  check(#played == 1 and played[1][1] == Sound.ROOT .. "tile_click.mp3" and played[1][2] == "SFX", "wood click uses expected asset and SFX channel", played[1] and played[1][1])
  check(player:OnCue("discard") == true, "string cue name is accepted")
  check(player:OnCue({ cue = "chi" }) == false and player:OnCue({ cue = "pon" }) == false, "future call cues stay silent until assets exist")
  check(player:OnCue({ cue = "win" }) == false and #played == 2, "win cue stays silent until asset exists")
  player:SetEnabled(false)
  check(db.sound == false and player:OnCue("discard") == false and #played == 2, "disabled sound never calls playback")
  check(player:PlayFile("tile_click.mp3", true) == true and #played == 3, "explicit test command can force playback")
  local restored = Sound.new({ db = db, play = function() end })
  check(restored:IsEnabled() == false, "disabled setting persists through db")
  check(restored:Toggle() == true and db.sound == true, "toggle re-enables and persists")
  local bad = Sound.new({ play = function() error("missing audio device") end })
  check(bad:OnCue("discard") == false, "playback errors are swallowed")
  local missing = Sound.new({ enabled = true })
  check(missing:OnCue("discard") == false, "missing PlaySoundFile is harmless")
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
  local cues = {}
  local ses = Session.new({
    myId = "P1",
    clock = function() return 100 end,
    newSeed = function() return seed end,
    getGroupIds = function() return { "P1" } end,
    inGroup = function() return true end,
    onChange = function() end,
    notify = function() end,
    onCue = function(cue) cues[#cues + 1] = cue end,
  })
  check(ses:CreateLocalPractice({ length = "tonpuusen", aka = true, kuitan = true }) == true, "local practice session starts")
  check(#cues == 0, "starting a hand emits no cues")
  local actions = ses.game:getActions(1)
  local discard
  for _, a in ipairs(actions) do if a.type == "discard" then discard = a; break end end
  check(discard ~= nil, "seat 1 has a legal discard")
  check(ses:RequestAction(discard) == true, "seat 1 discard succeeds")
  check(#cues == 1 and cues[1].cue == "discard" and cues[1].seat == 1, "live local discard emits exactly one discard cue", #cues)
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
