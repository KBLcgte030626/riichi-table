-- Riichi Table - online lobby bot-fill tests (pure Session / Protocol, deterministic simulated network)
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local ns = {}
local function load(f) assert(loadfile(root .. "/RiichiTable/" .. f))("RiichiTable", ns) end
for _, f in ipairs({ "Core/Util.lua", "Core/Constants.lua", "Core/ThinkClock.lua", "Core/Hand.lua", "Core/Scoring.lua", "Core/Game.lua", "Core/AI.lua", "Net/Protocol.lua", "Net/Session.lua" }) do load(f) end
local Session, Game, AI, Protocol, Util = ns.Session, ns.Game, ns.AI, ns.Protocol, ns.Util
local Hand = ns.Hand

local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function makeNet()
  local net = { clock = 500.0, groupSet = {}, silent = {}, byId = {}, sessions = {}, nextSeed = 9000, roomCounter = 0, notify = {}, changes = {}, groupOrder = {}, echoSelf = false }
  function net:onlineIds()
    local ids = {}
    for _, id in ipairs(self.groupOrder) do if self.groupSet[id] then ids[#ids + 1] = id end end
    return ids
  end
  function net:addSession(id, opts)
    opts = opts or {}
    self.groupOrder[#self.groupOrder + 1] = id
    self.groupSet[id] = opts.inGroup ~= false and true or nil
    self.changes[id] = 0
    local env = {
      myId = id,
      clock = function() return self.clock end,
      getGroupIds = function() return self:onlineIds() end,
      inGroup = function() return self.groupSet[id] == true end,
      newSeed = function() self.nextSeed = self.nextSeed + 1; return self.nextSeed end,
      newRoomId = function() self.roomCounter = self.roomCounter + 1; return "ROOM" .. tostring(self.roomCounter) end,
      notify = function(kind, text) self.notify[#self.notify + 1] = { id = id, kind = kind, text = text } end,
      onChange = function() self.changes[id] = (self.changes[id] or 0) + 1 end,
      settings = opts.settings,
      discardPause = opts.discardPause,
      discardPauseDelay = opts.discardPauseDelay,
    }
    env.comm = {
      sendGroup = function(_, text, priority)
        if self.silent[id] or not self.groupSet[id] then return end
        for _, to in ipairs(self:onlineIds()) do
          if to ~= id and not self.silent[to] then
            local target = self.byId[to]
            if target then target:OnPacket(text, "RAID", id) end
          end
        end
        -- WoW also echoes your own addon messages back to you on live clients.
        if self.echoSelf and not self.silent[id] then
          local me = self.byId[id]
          if me then me:OnPacket(text, "RAID", id) end
        end
      end,
      sendWhisper = function() end,
    }
    local s = Session.new(env)
    self.byId[id] = s; self.sessions[#self.sessions + 1] = s
    return s
  end
  function net:notified(id, kind)
    for _, n in ipairs(self.notify) do if n.id == id and n.kind == kind then return n end end
    return nil
  end
  return net
end

local function stateSummary(s)
  local g = s.game
  if not g then return "nogame" end
  local st = g.state
  local parts = { tostring(st.phase), tostring(st.turnSeat), tostring(st.roundWind), tostring(st.handNumber), tostring(s.seq), tostring(#st.liveWall) }
  for i = 1, 4 do
    parts[#parts + 1] = tostring(st.scores[i]) .. "/" .. tostring(#st.hands[i]) .. "/" .. tostring(#st.discards[i])
  end
  return table.concat(parts, "|")
end

-- Drive a host that has a mix of human seats (isHuman[seat]=true) and AI seats (host autoSeats).
-- Human action for seat 1 is sent by the host itself, other humans via their own client session.
local function playSteps(net, host, idsBySeat, rounds, stopAfterActions)
  local actions, ticks = 0, 0
  local maxIter = 4000
  for _ = 1, maxIter do
    local st = host.game and host.game.state
    if not st or st.phase == "gameEnd" then break end
    if actions >= (stopAfterActions or 12) then break end
    if st.phase == "handEnd" then
      host:RequestAdvance()
      actions = actions + 1
    elseif st.phase == "discard" then
      local seat = st.turnSeat
      local actor = idsBySeat[seat] and net.byId[idsBySeat[seat]] or nil
      if actor then
        local act = AI.chooseAction(host.game, seat)
        if act then actor:RequestAction(act); actions = actions + 1 end
      else
        net.clock = net.clock + 0.8
        host:OnTick(net.clock)
        ticks = ticks + 1
      end
    elseif st.phase == "claim" then
      local p = st.pending
      local acted = false
      for _, s in ipairs(p.waiting) do
        if not p.responses[s] then
          local actor = idsBySeat[s] and net.byId[idsBySeat[s]] or nil
          if actor then
            local act = AI.chooseAction(host.game, s) or { type = "pass" }
            actor:RequestAction(act); actions = actions + 1; acted = true
          else
            net.clock = net.clock + 0.8
            host:OnTick(net.clock)
            ticks = ticks + 1; acted = true
          end
          break
        end
      end
      if not acted then
        net.clock = net.clock + 0.5; host:OnTick(net.clock); ticks = ticks + 1
      end
    else
      break
    end
  end
  return actions, ticks
end

print("== protocol: optional botFill field ==")
do
  local r = { length = "tonpuusen", aka = false, kuitan = true }
  eq(Protocol.encodeRules(r), "t:0:1", "rules without botFill stay 3 fields")
  local d = Protocol.decodeRules("t:0:1")
  check(d ~= nil and d.botFill == false, "3-field rules decode with botFill false")
  local rb = { length = "hanchan", aka = true, kuitan = false, botFill = true }
  eq(Protocol.encodeRules(rb), "h:1:0:1", "botFill encoded as optional 4th field")
  local db = Protocol.decodeRules("h:1:0:1")
  check(db ~= nil and db.botFill == true and db.length == "hanchan" and db.kuitan == false, "4-field rules decode botFill")
  eq(Protocol.decodeRules("h:1:0:0").botFill, false, "explicit 0 botFill false")
  eq(Protocol.decodeRules("h:1:0:2"), nil, "invalid botFill value rejected")
  eq(Protocol.decodeRules("h:1:0:1:1"), nil, "extra field rejected")
  local rules = { length = "tonpuusen", aka = true, kuitan = true, botFill = true }
  local pd = Protocol.decodeSync(Protocol.encodeSync("g1", 77, rules, 3, "0v;"))
  check(pd ~= nil and pd.rules.botFill == true, "sync payload keeps botFill rule")
end

print("== lobby: toggle bot fill, fill at start, names, return to lobby ==")
do
  local net = makeNet()
  local A = net:addSession("A"); local B = net:addSession("B"); local C = net:addSession("C"); local E = net:addSession("E")
  check(A:CreateRoom(), "host creates room")
  eq(#A.room.members, 1, "room starts with one human")
  eq(A.room.settings.botFill, false, "botFill defaults off")
  check(not A:StartGame(), "cannot start alone with botFill off")
  check(net:notified("A", "need_four") ~= nil, "need_four notified")
  eq(#A.room.members, 1, "failed start leaves humans-only lobby")
  check(A:SetLobbySetting("botFill", true), "host enables botFill")
  eq(A.room.settings.botFill, true, "host settings botFill true")
  check(B.invite ~= nil and B.invite.settings.botFill == true, "invite carries botFill setting")
  eq(#A.room.members, 1, "botFill does not occupy lobby seats before start")
  check(B:JoinInvite(), "human B can still join with botFill on")
  eq(#A.room.members, 2, "host now has two humans")
  check(B.room ~= nil and B.room.settings.botFill == true, "joined client sees botFill")
  eq(A:GetDisplayName("__bot_qinglan"), "电脑·青岚", "bot display name 1")
  eq(A:GetDisplayName("__bot_bailu"), "电脑·白露", "bot display name 2")
  eq(A:GetDisplayName("__bot_xuanshuang"), "电脑·玄霜", "bot display name 3")
  eq(A:IsBotSeat(3), false, "empty seat is not a bot seat in lobby")
  check(A:StartGame(), "host starts with 2 humans + 2 bots")
  eq(#A.room.members, 4, "start filled room to four")
  eq(A.room.members[1], "A", "seat1 human A"); eq(A.room.members[2], "B", "seat2 human B")
  eq(A.room.members[3], "__bot_qinglan", "seat3 bot qinglan"); eq(A.room.members[4], "__bot_bailu", "seat4 bot bailu")
  eq(A.room.status, "playing", "host playing after bot-fill start")
  eq(A.autoSeats[1], nil, "host human seat not auto"); eq(A.autoSeats[2], nil, "human guest seat not auto")
  eq(A.autoSeats[3], true, "bot seat3 auto on host"); eq(A.autoSeats[4], true, "bot seat4 auto on host")
  check(A.room.settings.botFill == true, "settings keep botFill")
  check(B.game ~= nil and B.room.status == "playing", "client B received start with bots")
  eq(B.mySeat, 2, "B seat 2")
  eq(#B.room.members, 4, "client B sees four members including bots")
  eq(B:GetSeatDisplayName(3), "电脑·青岚", "B sees bot name seat3")
  eq(B:GetSeatDisplayName(4), "电脑·白露", "B sees bot name seat4")
  check(B:IsBotSeat(3) and B:IsBotSeat(4) and not B:IsBotSeat(2), "B identifies bot seats")
  eq(stateSummary(B), stateSummary(A), "initial game state mirrored to B")
  check(E.invite ~= nil and E.invite.status == "playing", "spectator invite updated to playing")
  check(E:WatchInvite(), "spectator starts watching bot-fill game")
  check(E.game ~= nil and #E.room.members == 4, "spectator synced game with bots")
  eq(E:GetSeatDisplayName(3), "电脑·青岚", "spectator sees bot name")
  eq(stateSummary(E), stateSummary(A), "spectator game equals host")
  -- play a handful of actions; bots must move on host timers
  local actions, ticks = playSteps(net, A, { [1] = "A", [2] = "B" }, nil, 8)
  check(actions >= 8, "played actions with human + bot seats", actions)
  check(ticks > 0, "host timer ticks were needed for bots", ticks)
  check(A.seq > 0, "host seq advanced with bots")
  eq(stateSummary(B), stateSummary(A), "B mirrored after bot actions")
  check(not net:notified("A", "player_auto"), "bots do not trigger player_auto notices")
  -- let absent-seat scan run: bots must not be treated as missing players, no repeated auto notices
  net.clock = net.clock + 3.0
  A:OnTick(net.clock)
  check(not net:notified("A", "player_auto"), "bot seats ignored by absent scan")
  eq(A.autoSeats[3], true, "bot seat3 remains auto after scan"); eq(A.autoSeats[4], true, "bot seat4 remains auto after scan")
  -- back to lobby: bots are removed, humans and botFill setting remain
  check(A:ReturnToLobby(), "host returns to lobby from bot-fill game")
  eq(A.room.status, "lobby", "host back in lobby"); eq(A.game, nil, "host game cleared")
  eq(#A.room.members, 2, "lobby keeps only humans after return")
  eq(A.room.members[1], "A", "lobby member A"); eq(A.room.members[2], "B", "lobby member B")
  eq(A.room.settings.botFill, true, "botFill setting persists for next start")
  eq(next(A.autoSeats), nil, "host autoSeats cleared in lobby")
  check(B.room ~= nil and B.room.status == "lobby" and B.game == nil, "client B returned to lobby")
  eq(#B.room.members, 2, "client B sees humans-only lobby")
  eq(B.room.settings.botFill, true, "client B sees botFill on in lobby")
  check(E.room == nil and E.invite ~= nil and E.invite.status == "lobby", "spectator returned to lobby invite")
  eq(#E.invite.members, 2, "spectator invite humans only after return")
  -- now host alone again can start with three bots
  B:LeaveRoom()
  check(B.room == nil, "B leaves lobby")
  eq(#A.room.members, 1, "host alone in lobby")
  check(A:StartGame(), "host alone starts with three bots")
  eq(#A.room.members, 4, "three bots fill room")
  eq(A.room.members[2], "__bot_qinglan", "bot1"); eq(A.room.members[3], "__bot_bailu", "bot2"); eq(A.room.members[4], "__bot_xuanshuang", "bot3")
  eq(A.autoSeats[1], nil, "host not auto"); eq(A.autoSeats[2], true, "bot1 auto"); eq(A.autoSeats[3], true, "bot2 auto"); eq(A.autoSeats[4], true, "bot3 auto")
  eq(A:GetSeatDisplayName(2), "电脑·青岚", "solo host sees bot qinglan"); eq(A:GetSeatDisplayName(4), "电脑·玄霜", "solo host sees bot xuanshuang")
  -- turn off botFill in lobby after return, three humans remain unable to start alone etc.
  -- rematch keeps bots in the four-member room
  A.game.state.phase = "gameEnd"
  check(A:RequestRematch(), "host requests rematch with bots")
  eq(A.room.status, "playing", "rematch playing"); eq(#A.room.members, 4, "rematch keeps bot members")
  eq(A.room.members[2], "__bot_qinglan", "rematch keeps bot order"); eq(A.autoSeats[2], true, "rematch re-marks bot1 auto")
  eq(A.autoSeats[4], true, "rematch re-marks bot3 auto")
  check(A.game ~= nil and A.game.state.phase == "discard", "rematch created fresh game")
end

print("== live echo: host receiving its own L/S/A/H echoes must not freeze bots ==")
do
  local net = makeNet(); net.echoSelf = true
  local A = net:addSession("A")
  check(A:CreateRoom(), "echo: host creates room")
  check(A:SetLobbySetting("botFill", true), "echo: host enables botFill")
  check(A:StartGame(), "echo: host starts 1 human + 3 bots with self echo enabled")
  eq(#A.room.members, 4, "echo: four seats after start")
  eq(A.room.members[2], "__bot_qinglan", "echo: bot1 seated")
  eq(A.autoSeats[2], true, "echo: own S echo did not clear bot1 autoSeats")
  eq(A.autoSeats[3], true, "echo: own S echo did not clear bot2 autoSeats")
  eq(A.autoSeats[4], true, "echo: own S echo did not clear bot3 autoSeats")
  eq(A.game.state.phase, "discard", "echo: game at first discard")
  local seq0 = A.seq
  -- host human discards via AI choice; bots must then act on host ticks even though every packet echoes back
  local first = AI.chooseAction(A.game, 1)
  check(first ~= nil and A:RequestAction(first), "echo: host human discard accepted")
  check(A.seq > seq0, "echo: host seq advanced")
  local actions, ticks = playSteps(net, A, { [1] = "A" }, nil, 7)
  check(actions >= 7, "echo: played actions with human + bots despite echoes", actions)
  check(ticks > 0, "echo: bots needed host timer ticks", ticks)
  eq(A.autoSeats[2], true, "echo: bot1 still auto after actions and echoes")
  eq(A.autoSeats[3], true, "echo: bot2 still auto after actions and echoes")
  eq(A.autoSeats[4], true, "echo: bot3 still auto after actions and echoes")
  -- every host action echoed back as an A packet must be ignored even after waits
  net.clock = net.clock + 1.0; A:OnTick(net.clock)
  check(A.autoSeats[2] == true and A.autoSeats[3] == true and A.autoSeats[4] == true, "echo: periodic echo heartbeat does not disturb bots")
  eq(A.room.status, "playing", "echo: host still in playing room")
end

print("== lobby: three humans + one bot, botFill off/on, spectators & invite join ==")
do
  local net = makeNet()
  local A = net:addSession("A"); local B = net:addSession("B"); local C = net:addSession("C"); local D = net:addSession("D")
  A:CreateRoom(); B:JoinInvite(); C:JoinInvite()
  check(not A:StartGame(), "3 humans + botFill off cannot start")
  eq(#A.room.members, 3, "no bots added on failed start")
  check(A:SetLobbySetting("botFill", true), "host enables botFill with 3 humans")
  check(A:StartGame(), "3 humans + 1 bot starts")
  eq(#A.room.members, 4, "four members after start")
  eq(A.room.members[4], "__bot_qinglan", "seat4 gets first bot")
  eq(A.autoSeats[4], true, "seat4 bot auto"); eq(A.autoSeats[3], nil, "seat3 human C not auto")
  check(D.invite ~= nil and D.invite.status == "playing" and #D.invite.members == 4, "non-member D sees full playing invite with bot")
  check(D:WatchInvite() and D.game ~= nil, "D watches 3-human bot game")
  eq(D:GetSeatDisplayName(4), "电脑·青岚", "D sees bot at seat4")
end

print("== host takeover with bots: new host drives old-host and bot seats ==")
do
  local net = makeNet()
  local A = net:addSession("A"); local B = net:addSession("B"); local C = net:addSession("C")
  A:CreateRoom(); B:JoinInvite(); C:JoinInvite(); A:SetLobbySetting("botFill", true)
  check(A:StartGame(), "3 humans + bot start for takeover test")
  eq(A.room.members[4], "__bot_qinglan", "bot seat4 in takeover game")
  eq(A.autoSeats[4], true, "host A drives bot seat4")
  local oldEpoch = A.room.epoch
  net.clock = net.clock + 1.0
  -- host A vanishes from group without notice
  net.groupSet["A"] = nil; net.silent["A"] = true
  net.clock = net.clock + ns.HOST_TIMEOUT + 0.3
  B:OnTick(net.clock)
  check(B:IsHost(), "B takes over game with bots")
  eq(B.room.hostId, "B", "B hostId"); eq(B.room.epoch, oldEpoch + 1, "takeover epoch increment")
  check(C.room.hostId == "B" and C.room.epoch == B.room.epoch, "C follows new host B")
  eq(#B.room.members, 4, "takeover keeps four seats")
  eq(B.room.members[4], "__bot_qinglan", "bot still at seat4")
  eq(B.autoSeats[1], true, "old host seat1 auto on new host")
  eq(B.autoSeats[4], true, "new host drives bot seat4")
  eq(B.autoSeats[2], nil, "new host B human seat not auto"); eq(B.autoSeats[3], nil, "C human seat not auto")
  -- drive a few actions; if it is an auto seat the host must progress via timers alone
  local beforeSeq = B.seq
  local actions, ticks = playSteps(net, B, { [2] = "B", [3] = "C" }, nil, 4)
  check(B.seq > beforeSeq, "new host progressed game with auto seats", B.seq .. " vs " .. beforeSeq)
  eq(stateSummary(C), stateSummary(B), "C state mirrors new host after bot/old-host actions")
  check(ticks > 0, "auto seats advanced via host timers after takeover", ticks)
  -- new host can return to lobby and bots are stripped there too
  check(B:ReturnToLobby(), "new host returns to lobby after takeover")
  eq(B.room.status, "lobby", "new host lobby status")
  eq(#B.room.members, 3, "new host lobby drops the bot, keeping the three original humans (A offline until absent scan)")
  check(B.room.members[4] == nil, "bot member removed from lobby")
  -- absent-player scan in the lobby removes the still-missing old host A
  net.clock = net.clock + 3.0
  B:OnTick(net.clock)
  eq(#B.room.members, 2, "new host lobby absent scan keeps only in-group humans B,C")
  eq(B.room.members[1], "B", "member B"); eq(B.room.members[2], "C", "member C")
  check(C.room and C.room.status == "lobby" and #C.room.members == 2 and C.room.settings.botFill == true, "C returned to lobby with B and botFill setting")
end

print("== consideration clock: 5 s short + 20 s long for human discard and claims ==")
do
  eq(ns.SHORT_THINK_TIME, 5.0, "short consideration constant 5s")
  eq(ns.LONG_THINK_TIME, 20.0, "long consideration constant 20s")
  eq(ns.THINK_TOTAL_TIME, 25.0, "total human decision window 25s")
  eq(ns.CLAIM_TIMEOUT, 25.0, "claim timeout uses the same 25s window")

  -- 1) human discard turn: no action during short (5s) or long; auto-discard drawn tile at 25s
  local net = makeNet()
  local A = net:addSession("A")
  A:CreateRoom(); A:SetLobbySetting("botFill", true); check(A:StartGame(), "clock: host starts 1 human + 3 bots")
  local st = A.game.state
  eq(st.phase, "discard", "clock: first phase discard"); eq(st.turnSeat, 1, "clock: human seat1 to discard first")
  local drawn = st.drawnTile
  local seq0 = A.seq
  local t0 = net.clock
  net.clock = t0 + 4.9; A:OnTick(net.clock)
  eq(A.seq, seq0, "clock: host not auto-played at 4.9s (short consideration)")
  net.clock = t0 + 5.1; A:OnTick(net.clock)
  eq(A.seq, seq0, "clock: entering long consideration at 5s does not auto-play")
  eq(A.game.state.turnSeat, 1, "clock: still host turn during long consideration")
  net.clock = t0 + 24.8; A:OnTick(net.clock)
  eq(A.seq, seq0, "clock: host not auto-played at 24.8s")
  eq(#A.game.state.discards[1], 0, "clock: no discard before 25s")
  net.clock = t0 + 25.15; A:OnTick(net.clock)
  eq(A.seq, seq0 + 1, "clock: host timeout auto-discards just after 25s")
  eq(#A.game.state.discards[1], 1, "clock: one discard recorded at timeout")
  eq(A.game.state.discards[1][1].tile, drawn, "clock: timeout discards the tile just drawn (tsumogiri)")
  check(A.game.state.discards[1][1].tsumogiri == true, "clock: timeout discard flagged tsumogiri")
  -- bots continue promptly on their own AI timers (no 5s wait)
  local seqAfterDiscard = A.seq
  for _ = 1, 6 do
    net.clock = net.clock + 0.5
    A:OnTick(net.clock)
  end
  check(A.seq > seqAfterDiscard, "clock: bots acted promptly after host timeout discard", A.seq .. " vs " .. seqAfterDiscard)
  eq(A.autoSeats[2], true, "clock: bot1 still auto after timed play")

  -- 2) human claim window: still open after old 6s timeout, auto-pass at 25s
  local net2 = makeNet()
  local P = net2:addSession("P", { inGroup = false })
  check(P:CreateLocalPractice({ length = "tonpuusen", aka = true, kuitan = true }), "clock: local practice for claim timeout")
  local function cid(t, c) return (t - 1) * 4 + ((c or 1) - 1) end
  local claimed = cid(5, 1)
  local hand1 = { cid(2, 1), cid(3, 1), cid(4, 1), cid(6, 1), cid(7, 1), cid(8, 1), cid(11, 1), cid(12, 1), cid(13, 1), cid(20, 1), cid(21, 1), cid(22, 1), cid(5, 2) }
  Hand.sortHand(hand1)
  local F = { cid(1, 1), cid(1, 2), cid(1, 3), cid(1, 4), cid(9, 1), cid(9, 2), cid(9, 3), cid(9, 4), cid(10, 1), cid(10, 2), cid(10, 3), cid(10, 4), cid(18, 1) }
  local g = Game.new(990001, P.room.members, P.room.settings)
  local s = g.state
  s.phase = "discard"; s.turnSeat = 4; s.drawnTile = claimed; s.roundWind = 0; s.handNumber = 1; s.dealerSeat = 4
  s.hands = { hand1, Util.copy(F), Util.copy(F), Util.copy(F) }
  s.hands[4][#s.hands[4] + 1] = claimed
  s.melds = { {}, {}, {}, {} }; s.discards = { {}, {}, {}, {} }
  s.liveWall = {}; for i = 1, 20 do s.liveWall[i] = cid(31, (i - 1) % 4 + 1) end
  s.deadWall = { cid(31, 1), cid(31, 2), cid(31, 3), cid(31, 4), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(30, 1), cid(30, 2), cid(30, 3), cid(30, 4), cid(30, 1), cid(30, 2) }
  s.doraIndicators = { cid(4, 1) }
  s.scores = { 25000, 25000, 25000, 25000 }; s.riichi = { 0, 0, 0, 0 }; s.ippatsu = { false, false, false, false }
  s.riichiNew = { false, false, false, false }; s.riichiWaits = { nil, nil, nil, nil }; s.tempFuriten = { false, false, false, false }; s.permFuriten = { false, false, false, false }
  s.hasDiscarded = { false, false, false, false }; s.anyCall = false; s.pending = nil; s.handResult = nil; s.gameResult = nil; s.claimSerial = 0; s.totalKans = 0; s.rinshanUsed = 0
  local ok, err = g:apply(4, { type = "discard", tile = claimed })
  check(ok and g.state.phase == "claim", "clock: crafted claim state valid", tostring(err) .. " / " .. tostring(g.state.phase))
  P.game = g; P.gameId = "TIMINGCLAIM"; P.seq = 1; P.actionLog = ""; P.mySeat = 1; P.autoSeats = { [2] = true, [3] = true, [4] = true }
  P:PurgeHostTimers(); P:_OnHostStateChanged(net2.clock)
  local claimSeq = P.seq
  check(g.state.pending ~= nil and g.state.pending.responses[1] == nil, "clock: human seat1 is waiting to respond")
  net2.clock = net2.clock + 5.2; P:OnTick(net2.clock)
  eq(P.seq, claimSeq, "clock: claim still waiting after short 5s")
  check(P.game.state.phase == "claim", "clock: claim still open after 5s")
  net2.clock = net2.clock + 1.2; P:OnTick(net2.clock) -- ~6.4s since discard: old 6s timeout would have fired
  eq(P.seq, claimSeq, "clock: claim not auto-passed at old 6s timeout")
  check(P.game.state.phase == "claim", "clock: human gets the full long consideration window")
  local claimStart = net2.clock - 6.4
  net2.clock = claimStart + 24.7; P:OnTick(net2.clock)
  eq(P.seq, claimSeq, "clock: claim still open at 24.7s")
  net2.clock = claimStart + 25.15; P:OnTick(net2.clock)
  eq(P.seq, claimSeq + 1, "clock: human claim auto-passes just after 25s")
  check(P.game.state.pending == nil, "clock: pending claim resolved by timeout pass")
  eq(P.game.state.phase, "discard", "clock: play continues after claim timeout")
end

print("== online anti-leak pause: 1-3 s random host delay before reveal, clients mirror ==")
do
  -- protocol round-trip for the host-only synthetic resolve action
  eq(Protocol.encodeAction({ type = "resolve" }), "u", "resolve action encodes to u")
  local rd = Protocol.decodeAction("u")
  check(rd ~= nil and rd.type == "resolve", "u decodes to resolve")
  eq(Protocol.decodeAction("u5"), nil, "resolve action takes no value")

  -- default random delay is genuinely spread over 1-3 s
  local probe = Session.new({ myId = "probe", discardPause = true, clock = function() return 0 end, comm = { sendGroup = function() end } })
  local mn, mx, first, varied = 10, 0, nil, false
  for i = 1, 80 do
    local v = probe:DiscardPauseDelay()
    check(v >= 1.0 and v <= 3.0, "default pause delay is within 1-3 seconds", v)
    if v < mn then mn = v end
    if v > mx then mx = v end
    if first == nil then first = v elseif math.abs(v - first) > 1e-9 then varied = true end
  end
  check(varied, "default pause delay is randomized between discards")
  check(mn < 1.35, "default pause delay reaches near 1s", mn)
  check(mx > 2.65, "default pause delay reaches near 3s", mx)
  print(string.format("  default 1-3s delay sample range: %.3fs .. %.3fs", mn, mx))

  -- local practice must never inherit the online delay
  local soloNet = makeNet()
  local solo = soloNet:addSession("solo", { discardPause = true })
  check(solo:CreateLocalPractice({ length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }), "solo practice starts with discardPause env enabled")
  eq(solo.game.state.rules.discardPause, false, "online discard pause stays off in local practice")

  local net = makeNet()
  local delays = { 1.0, 1.75, 2.6, 3.0, 2.2, 1.4 }
  local delayCalls = 0
  local function nextDelay()
    delayCalls = delayCalls + 1
    return delays[(delayCalls - 1) % #delays + 1]
  end
  local opts = { discardPause = true, discardPauseDelay = nextDelay }
  local A = net:addSession("A", opts)
  local B = net:addSession("B", opts)
  local C = net:addSession("C", opts)
  local D = net:addSession("D", opts)
  local byId = { A = A, B = B, C = C, D = D }
  check(A:CreateRoom(), "pause: host creates room")
  check(B:JoinInvite(), "pause: B joins"); check(C:JoinInvite(), "pause: C joins"); check(D:JoinInvite(), "pause: D joins")
  check(A:StartGame(), "pause: four humans start")
  for _, id in ipairs({ "A", "B", "C", "D" }) do
    local s = byId[id]
    check(s.game ~= nil and s.game.state.rules.discardPause == true, id .. " online game enables discardPause")
  end
  local host = A
  local pauses, revealDiscard, revealClaim, revealOther = 0, 0, 0, 0
  local maxIter = 500
  for _ = 1, maxIter do
    if pauses >= 6 and revealClaim >= 1 then break end
    if pauses >= 24 then break end
    local st = host.game.state
    if st.phase == "gameEnd" then break end
    if st.phase == "discard" then
      -- always choose a plain discard so every iteration exercises the pause path
      local actions = host.game:getActions(st.turnSeat)
      local act
      for i = 1, #actions do if actions[i].type == "discard" then act = actions[i]; break end end
      if not act then break end
      local actor = byId[host.room.members[st.turnSeat]]
      local seat = st.turnSeat
      local beforeSeq = host.seq
      local ok, err = actor:RequestAction(act)
      check(ok, "pause: discard accepted", err)
      eq(host.game.state.phase, "discardPause", "discard enters host pause phase")
      pauses = pauses + 1
      local delay = delays[(pauses - 1) % #delays + 1]
      local pauseStart = net.clock
      local untilAt = host.discardPauseUntil
      check(math.abs((host.discardPauseAt or -1) - pauseStart) < 1e-9, "pause starts when discard is applied")
      check(math.abs((untilAt - pauseStart) - delay) < 1e-9, "pause length is the random 1-3s delay", tostring(untilAt - pauseStart) .. " vs " .. tostring(delay))
      check(delay >= 1.0 and delay <= 3.0, "sampled pause delay is within 1-3s", delay)
      eq(host.seq, beforeSeq + 1, "discard is logged/broadcast once before the pause")
      for _, id in ipairs({ "A", "B", "C", "D" }) do
        local s = byId[id]
        eq(s.game.state.phase, "discardPause", id .. " mirrors discardPause phase")
        eq(s.game.state.pending, nil, id .. " has no revealed claims during pause")
        eq(stateSummary(s), stateSummary(host), id .. " mirrors exact pause state")
      end
      local nextSeat = seat % 4 + 1
      local nextActor = byId[host.room.members[nextSeat]]
      eq(#nextActor.game:getActions(nextSeat), 0, "next player has no actions during pause")
      check(not nextActor:RequestAction({ type = "discard", tile = 0 }), "next player cannot act before reveal")
      -- still paused before the deadline
      net.clock = pauseStart + math.min(0.9, delay * 0.5)
      host:OnTick(net.clock)
      eq(host.game.state.phase, "discardPause", "host remains paused before the random delay elapses")
      eq(host.seq, beforeSeq + 1, "no resolve action is logged early")
      for _, id in ipairs({ "A", "B", "C", "D" }) do
        eq(byId[id].game.state.phase, "discardPause", id .. " still sees pause before deadline")
      end
      -- at the deadline the host applies resolve once; clients mirror it
      net.clock = untilAt + 0.05
      host:OnTick(net.clock)
      local phase = host.game.state.phase
      check(phase ~= "discardPause", "host resolves pause after the delay", phase)
      eq(host.seq, beforeSeq + 2, "discard + resolve are two logged actions")
      local token = Protocol.seatDigit(seat) .. "u"
      check(host.actionLog:sub(-#token - 1) == token .. ";", "log ends with discarder's resolve token", host.actionLog:sub(-5))
      for _, id in ipairs({ "A", "B", "C", "D" }) do
        local s = byId[id]
        eq(s.game.state.phase, phase, id .. " mirrors post-pause phase")
        eq(stateSummary(s), stateSummary(host), id .. " mirrors post-pause state")
        eq(s.seq, host.seq, id .. " has the same sequence as host")
      end
      if phase == "claim" then
        revealClaim = revealClaim + 1
        check(host.claimDeadline and math.abs(host.claimDeadline - (net.clock + ns.CLAIM_TIMEOUT)) < 1e-6, "25s claim clock starts only at reveal")
      elseif phase == "discard" then
        revealDiscard = revealDiscard + 1
        check(host.turnDeadline and math.abs(host.turnDeadline - (net.clock + ns.THINK_TOTAL_TIME)) < 1e-6, "next human turn clock starts only at reveal")
      else
        revealOther = revealOther + 1
      end
    elseif st.phase == "claim" then
      local p = st.pending
      local acted = false
      for _, s in ipairs(p.waiting) do
        if not p.responses[s] then
          local actor = byId[host.room.members[s]]
          local ok, err = actor:RequestAction({ type = "pass" })
          check(ok, "pause: pass accepted", err)
          acted = true; break
        end
      end
      if not acted then break end
    elseif st.phase == "handEnd" then
      if not host:RequestAdvance() then break end
    elseif st.phase == "discardPause" then
      -- shouldn't linger: our loop always resolves immediately after a discard
      error("unexpected lingering discardPause")
    else
      break
    end
  end
  check(pauses >= 6, "observed at least six full discard-pause-resolve cycles", pauses)
  check(revealClaim >= 1, "at least one claim window opened only after a pause", revealClaim)
  eq(host.seq > 0 and B.seq == host.seq and C.seq == host.seq and D.seq == host.seq, true, "all clients end with identical sequence")
  print(string.format("  pause cycles=%d, reveals: discard=%d claim=%d other=%d", pauses, revealDiscard, revealClaim, revealOther))
end

print(string.format("BOTFILL TESTS: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
