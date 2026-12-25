-- Riichi Table - riichi auto-tsumogiri timeout and local-practice pause tests
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local ns = {}
local function load(f) assert(loadfile(root .. "/RiichiTable/" .. f))("RiichiTable", ns) end
for _, f in ipairs({ "Core/Util.lua", "Core/Constants.lua", "Core/ThinkClock.lua", "Core/Hand.lua", "Core/Scoring.lua", "Core/Game.lua", "Core/AI.lua", "Net/Protocol.lua", "Net/Session.lua" }) do load(f) end
local Session, Game, Util, ThinkClock = ns.Session, ns.Game, ns.Util, ns.ThinkClock
local nsC = ns

local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function near(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 1e-6 end
local function cid(t, copy) return (t - 1) * 4 + ((copy or 1) - 1) end
local rules = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
local envClock = 1000
local function newPractice(now)
  envClock = now or 1000
  local env = {
    myId = "P", clock = function() return envClock end,
    getGroupIds = function() return {} end, inGroup = function() return false end,
    newSeed = function() return 771100 end, newRoomId = function() return "LOCAL" end,
    notify = function() end, onChange = function() end,
    comm = { sendGroup = function() end, sendWhisper = function() end },
  }
  local ses = Session.new(env)
  assert(ses:CreateLocalPractice(rules), "practice session created")
  return ses, env
end
local function hasAction(actions, typ, tile)
  for _, a in ipairs(actions or {}) do
    if a.type == typ and (tile == nil or a.tile == tile) then return true end
  end
  return false
end
local function junkHand()
  return { cid(1,1), cid(3,1), cid(5,1), cid(7,1), cid(9,1), cid(11,1), cid(13,1), cid(15,1), cid(17,1), cid(19,1), cid(21,1), cid(23,1), cid(25,1) }
end
local function baseState(g, hand, drawn, waits, riichi)
  local st = g.state
  st.phase = "discard"; st.turnSeat = 1; st.drawnTile = drawn; st.lastDrawSource = "normal"; st.isHaitei = false
  st.roundWind = 0; st.handNumber = 1; st.dealerSeat = 4; st.honba = 0; st.riichiSticks = 0
  st.scores = { 25000, 25000, 25000, 25000 }
  st.hands = { Util.arrayCopy(hand), junkHand(), junkHand(), junkHand() }
  st.melds = { {}, {}, {}, {} }; st.discards = { {}, {}, {}, {} }
  st.liveWall = {}; for i = 1, 30 do st.liveWall[i] = cid(31, (i - 1) % 4 + 1) end
  st.deadWall = {}; for i = 1, 14 do st.deadWall[i] = cid(31, (i - 1) % 4 + 1) end
  st.doraIndicators = {}; st.totalKans = 0; st.rinshanUsed = 0
  st.riichi = { riichi or 0, 0, 0, 0 }; st.ippatsu = { false, false, false, false }
  st.riichiNew = { false, false, false, false }; st.riichiWaits = { waits, nil, nil, nil }
  st.tempFuriten = { false, false, false, false }; st.permFuriten = { false, false, false, false }
  st.hasDiscarded = { true, false, false, false }; st.anyCall = false; st.pending = nil
  st.handResult = nil; st.gameResult = nil; st.claimSerial = 0; st.handSerial = 7
end
local function attachGame(ses, g)
  ses.game = g; ses.gameId = "GR" .. tostring(math.random(100000)); ses.seq = 1; ses.mySeat = 1
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  ses.thinkClock = ThinkClock.new(ns.SHORT_THINK_TIME, ns.LONG_THINK_TIME)
  ses:PurgeGameTimers()
end

print("== riichi auto-tsumogiri timeout ==")
do
  -- A) Riichi seat can tsumo on the drawn 5s: timeout still discards (摸切) it, never tsumos.
  local ses, env = newPractice(1000)
  local g = Game.new(551, ses.room.members, rules)
  local hand = { cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(7,1), cid(8,1), cid(9,1), cid(14,2), cid(14,3), cid(24,2), cid(25,2), cid(23,4) }
  local drawn = cid(23,4)
  baseState(g, hand, drawn, { 23, 26 }, 1)
  attachGame(ses, g)
  local actions = g:getActions(1)
  check(hasAction(actions, "tsumo"), "riichi turn with winning draw offers manual tsumo", #actions)
  check(hasAction(actions, "discard", drawn), "riichi turn offers drawn-tile discard")
  local autoAct = ses:_TimeoutDiscardAction(1)
  check(autoAct and autoAct.type == "discard" and autoAct.tile == drawn, "timeout action for riichi is tsumogiri discard, not tsumo")
  -- Use a partial long pool (12s left) so this riichi turn gets 5s short + 12s long.
  local t0 = 1000
  local key = tostring(ses.gameId or "") .. ":" .. tostring(g.state.handSerial or 0)
  ses.thinkClock.handKey = key; ses.thinkClock.pools[1] = 12
  ses:_OnHostStateChanged(t0)
  check(near(ses.turnDeadline, t0 + 17), "riichi turn deadline uses short 5s + remaining long 12s", ses.turnDeadline)
  local seq0 = ses.seq
  envClock = t0 + 4.9; ses:OnTick(envClock)
  eq(ses.seq, seq0, "riichi: no auto discard during short 5s window")
  envClock = t0 + 16.8; ses:OnTick(envClock)
  eq(ses.seq, seq0, "riichi: no auto discard before remaining long pool expires")
  envClock = t0 + 17.1; ses:OnTick(envClock)
  check(ses.seq > seq0, "riichi: host auto-acts at deadline")
  local st = g.state
  eq(#st.discards[1], 1, "riichi timeout recorded one discard")
  eq(st.discards[1][1].tile, drawn, "riichi timeout discarded the freshly drawn tile")
  eq(st.discards[1][1].tsumogiri, true, "riichi timeout discard is marked tsumogiri")
  eq(st.handResult, nil, "riichi timeout did not take tsumo win")
  eq(st.gameResult, nil, "riichi timeout did not end the game")

  -- B) Riichi seat can ankan the drawn East: timeout discards East, never kants.
  local sesB, envB = newPractice(2000)
  local gB = Game.new(552, sesB.room.members, rules)
  local handB = { cid(28,1), cid(28,2), cid(28,3), cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(7,1), cid(8,1), cid(9,1), cid(14,2), cid(28,4) }
  local drawnB = cid(28,4)
  baseState(gB, handB, drawnB, { 14 }, 1)
  attachGame(sesB, gB)
  local actionsB = gB:getActions(1)
  check(hasAction(actionsB, "ankan", 28), "riichi turn with four Easts offers manual ankan", #actionsB)
  check(hasAction(actionsB, "discard", drawnB), "riichi turn offers drawn East discard")
  local autoB = sesB:_TimeoutDiscardAction(1)
  check(autoB and autoB.type == "discard" and autoB.tile == drawnB, "timeout action for riichi ankan chance is discard, not ankan")
  local tB = 2000
  sesB:_OnHostStateChanged(tB)
  check(near(sesB.turnDeadline, tB + 25), "riichi first decision gets 5s short + fresh 20s long = 25s", sesB.turnDeadline)
  envB.clock = tB + 24.8; sesB:OnTick(envB.clock)
  eq(#gB.state.melds[1], 0, "riichi: no automatic ankan before timeout")
  eq(#gB.state.discards[1], 0, "riichi: no discard before timeout")
  envB.clock = tB + 25.15; sesB:OnTick(envB.clock)
  eq(#gB.state.melds[1], 0, "riichi timeout never auto-ankans")
  eq(#gB.state.discards[1], 1, "riichi timeout with ankan opportunity discards instead")
  eq(gB.state.discards[1][1].tile, drawnB, "riichi timeout discarded drawn East")
  eq(gB.state.discards[1][1].tsumogiri, true, "riichi timeout East discard is tsumogiri")
  eq(gB.state.handResult, nil, "no win from timeout discard")
  -- Three East copies remain in hand after the drawn fourth one was discarded.
  local eastInHand = 0; for _, id in ipairs(gB.state.hands[1]) do if ns.Hand.typeOf(id) == 28 then eastInHand = eastInHand + 1 end end
  eq(eastInHand, 3, "riichi tsumogiri left the original three Easts in hand")

  -- C) Normal non-riichi fallback still works (sanity): timeout prefers drawn discard.
  local sesC = newPractice(3000)
  local gC = Game.new(553, sesC.room.members, rules)
  local handC = { cid(1,1), cid(2,1), cid(3,1), cid(4,1), cid(5,2), cid(6,1), cid(7,1), cid(8,1), cid(9,1), cid(14,2), cid(14,3), cid(24,2), cid(25,2), cid(27,1) }
  local drawnC = cid(27,1)
  baseState(gC, handC, drawnC, nil, 0)
  attachGame(sesC, gC)
  sesC:_OnHostStateChanged(3000)
  check(near(sesC.turnDeadline, 3025), "normal human turn also uses 5s short + 20s long", sesC.turnDeadline)
  envClock = 3025.1; sesC:OnTick(envClock)
  eq(gC.state.discards[1][1].tile, drawnC, "non-riichi timeout still discards drawn tile")
  eq(gC.state.discards[1][1].tsumogiri, true, "non-riichi timeout still marks tsumogiri")
end

print("== local practice pause/resume ==")
do
  -- Pause while it is the human turn: hidden time must not consume the 5s/20s clock.
  local ses, env = newPractice(5000)
  local g = ses.game
  local st = g.state
  local drawn = st.drawnTile
  check(drawn ~= nil and st.phase == "discard" and st.turnSeat == 1, "practice starts on human seat discard")
  local t0 = 5000
  envClock = t0 + 3; ses:OnTick(envClock) -- 3s of short consideration used
  local deadline0 = ses.turnDeadline
  local started0 = ses.thinkClock.seats[1] and ses.thinkClock.seats[1].startedAt
  check(near(deadline0, t0 + 25), "human turn initial deadline 25s", deadline0)
  check(near(started0, t0), "think clock started at turn reveal", started0)
  check(ses:PausePractice(t0 + 3), "local practice pauses on minimize")
  eq(ses:IsPracticePaused(), true, "session reports paused")
  eq(ses:PausePractice(t0 + 4), false, "double pause is idempotent")
  local seq0 = ses.seq
  envClock = t0 + 103; ses:OnTick(envClock); ses:OnTick(envClock + 1)
  eq(ses.seq, seq0, "while paused no host action advances")
  eq(#st.discards[1], 0, "while paused human turn does not auto-discard")
  eq(ses.turnDeadline, deadline0, "while paused deadline is frozen")
  check(near(ses.thinkClock.pools[1], 20), "while paused no long consideration is charged", ses.thinkClock.pools[1])
  local ok, delta = ses:ResumePractice(t0 + 103)
  eq(ok, true, "resume returns true"); check(near(delta, 100), "resume reports paused duration 100s", delta)
  eq(ses:IsPracticePaused(), false, "resume clears paused flag")
  check(near(ses.turnDeadline, deadline0 + 100), "turn deadline shifted by hidden duration", ses.turnDeadline)
  check(near(ses.thinkClock.seats[1].startedAt, started0 + 100), "think clock anchor shifted by hidden duration", ses.thinkClock.seats[1].startedAt)
  check(near(ses.thinkClock.pools[1], 20), "long pool untouched by hidden duration")
  envClock = t0 + 124.8; ses:OnTick(envClock)
  eq(#st.discards[1], 0, "after resume, remaining 22s preserved: no early discard at original +24.8s")
  -- Original deadline t0+25; shifted to t0+125: at t0+124.8 still 0.2s left.
  envClock = t0 + 125.15; ses:OnTick(envClock)
  eq(#st.discards[1], 1, "after resume the turn times out at shifted deadline")
  eq(st.discards[1][1].tile, drawn, "post-resume timeout discards the drawn tile")
  eq(st.discards[1][1].tsumogiri, true, "post-resume timeout is tsumogiri")
  check(near(ses.thinkClock.pools[1], 0), "only real consideration time (25s total) was charged to long pool", ses.thinkClock.pools[1])

  -- All other practice timers shift on resume: claims, bots, discard pause, auto-advance, pending.
  local s2, env2 = newPractice(6000)
  s2.claimDeadlines = { [1] = 6010, [3] = 6014 }; s2.claimDeadline = 6014
  s2.aiClaimAt = { [2] = 6002 }; s2.aiDiscardAt = 6005; s2.autoAdvanceAt = 6020
  s2.discardPauseAt = 6001; s2.discardPauseUntil = 6003; s2.pendingCreatedAt = 6000
  s2.thinkClock.seats[1] = { startedAt = 5999, deadline = 6019 }
  check(s2:PausePractice(6000), "second practice pauses")
  env2.clock = 6030
  local ok2, d2 = s2:ResumePractice(6030)
  eq(ok2, true, "second practice resumes"); check(near(d2, 30), "second pause lasting 30s", d2)
  eq(s2.claimDeadlines[1], 6040, "claim deadline seat1 shifted"); eq(s2.claimDeadlines[3], 6044, "claim deadline seat3 shifted")
  eq(s2.claimDeadline, 6044, "max claim deadline shifted"); eq(s2.aiClaimAt[2], 6032, "bot claim timer shifted")
  eq(s2.aiDiscardAt, 6035, "bot discard timer shifted"); eq(s2.autoAdvanceAt, 6050, "hand auto-advance timer shifted")
  eq(s2.discardPauseAt, 6031, "discard pause start shifted"); eq(s2.discardPauseUntil, 6033, "discard pause end shifted")
  eq(s2.pendingCreatedAt, 6030, "pending creation timestamp shifted")
  eq(s2.thinkClock.seats[1].startedAt, 6029, "think clock startedAt shifted"); eq(s2.thinkClock.seats[1].deadline, 6049, "think clock deadline shifted")

  -- Bot turn pauses too: aiDiscardAt skip verified with a real bot seat1? Seat2 bot on actual state.
  local s3, env3 = newPractice(7000)
  local g3 = Game.new(554, s3.room.members, rules)
  local f = junkHand()
  g3.state.hands = { Util.arrayCopy(f), Util.arrayCopy(f), Util.arrayCopy(f), Util.arrayCopy(f) }
  g3.state.melds = { {}, {}, {}, {} }; g3.state.discards = { {}, {}, {}, {} }
  g3.state.phase = "discard"; g3.state.turnSeat = 2; g3.state.drawnTile = nil
  g3.state.liveWall = {}; for i = 1, 30 do g3.state.liveWall[i] = cid(31, (i - 1) % 4 + 1) end
  g3.state.handSerial = 9
  attachGame(s3, g3); s3.autoSeats[2] = true
  local t3 = 7000
  s3:_OnHostStateChanged(t3)
  check(s3.aiDiscardAt and near(s3.aiDiscardAt, t3 + 0.55), "bot turn schedules auto discard", s3.aiDiscardAt)
  env3.clock = t3 + 0.1; s3:OnTick(env3.clock)
  check(s3:PausePractice(t3 + 0.1), "pause during bot turn")
  local botSeq = s3.seq
  env3.clock = t3 + 30.1; s3:OnTick(env3.clock)
  eq(s3.seq, botSeq, "bot does not act while practice paused")
  local ok3, d3 = s3:ResumePractice(t3 + 30.1)
  check(ok3 and near(d3, 30), "bot-turn pause resumes after 30s", d3)
  check(near(s3.aiDiscardAt, t3 + 30.55), "bot discard deadline shifted to preserve remaining 0.45s", s3.aiDiscardAt)
  env3.clock = t3 + 30.5; s3:OnTick(env3.clock)
  eq(s3.seq, botSeq, "bot still waits before its shifted deadline")
  env3.clock = t3 + 30.7; s3:OnTick(env3.clock)
  check(s3.seq > botSeq, "bot acts after its shifted deadline", s3.seq .. " vs " .. botSeq)

  -- Online/non-practice rooms never pause; leaving practice clears pause state.
  local s4 = newPractice(8000)
  s4.room.localPractice = false
  eq(s4:PausePractice(8001), false, "non-practice online session never pauses on minimize")
  eq(s4:IsPracticePaused(), false, "online session not marked paused")
  local s5 = newPractice(8100)
  check(s5:PausePractice(8101), "practice pauses before leaving")
  s5:LeaveRoom()
  eq(s5:IsPracticePaused(), false, "leaving practice clears paused state")
  local ok5, d5 = s5:ResumePractice(8200)
  eq(ok5, false, "resume after leaving practice is a no-op"); eq(d5, 0, "no resume delta without room")
  local s6 = Session.new({ myId = "X", clock = function() return 1 end, getGroupIds = function() return {} end, inGroup = function() return false end })
  eq(s6:PausePractice(1), false, "pause with no room is a no-op")
end

print("PRACTICE/RIICHI TESTS: " .. passed .. " passed, " .. failed .. " failed")
if failed > 0 then os.exit(1) end
