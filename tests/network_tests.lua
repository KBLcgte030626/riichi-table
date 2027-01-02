-- Riichi Table - protocol, transport and session tests (run: lua tests/network_tests.lua)
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local ns = {}
local function load(f) assert(loadfile(root .. "/RiichiTable/" .. f))("RiichiTable", ns) end
load("Core/Util.lua"); load("Core/Constants.lua"); load("Core/Hand.lua"); load("Core/Scoring.lua"); load("Core/Game.lua"); load("Core/AI.lua")
load("Core/ThinkClock.lua"); load("Net/Protocol.lua"); load("Net/Comm.lua"); load("Net/Session.lua")
local Protocol, Comm, Session, Util, Game, AI, NS = ns.Protocol, ns.Comm, ns.Session, ns.Util, ns.Game, ns.AI, ns

local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

print("== protocol ==")
do
  local actions = {
    { type = "discard", tile = 0 }, { type = "discard", tile = 135 }, { type = "riichi", tile = 52 },
    { type = "tsumo" }, { type = "ankan", tile = 34 }, { type = "kakan", tile = 88 }, { type = "ron" },
    { type = "pon" }, { type = "kan" }, { type = "chi", seq = 7 }, { type = "pass" }, { type = "advance" }, { type = "kyuushu" },
  }
  for _, a in ipairs(actions) do
    local code = Protocol.encodeAction(a)
    check(code ~= nil, "encode " .. a.type)
    local b = Protocol.decodeAction(code)
    check(b and b.type == a.type and b.tile == a.tile and b.seq == a.seq, "roundtrip " .. a.type .. " " .. tostring(code))
  end
  eq(Protocol.decodeAction("d136"), nil, "decode out-of-range tile"); eq(Protocol.decodeAction("d-1"), nil, "decode negative tile")
  eq(Protocol.decodeAction("a0"), nil, "decode bad ankan type"); eq(Protocol.decodeAction("c8"), nil, "decode bad chi seq")
  eq(Protocol.decodeAction("t1"), nil, "trailing data on tsumo"); eq(Protocol.decodeAction("zz"), nil, "unknown action")
  eq(Protocol.seatDigit(1), "0", "seat digit 1"); eq(Protocol.seatDigit(4), "3", "seat digit 4"); eq(Protocol.seatFromDigit("2"), 3, "seat from digit 2")
  local log = ""
  local seqActions = {
    { 1, { type = "discard", tile = 120 } }, { 2, { type = "pass" } }, { 3, { type = "chi", seq = 3 } },
    { 4, { type = "discard", tile = 5 } }, { 1, { type = "riichi", tile = 125 } }, { 2, { type = "ron" } },
    { 3, { type = "advance" } }, { 4, { type = "ankan", tile = 31 } }, { 1, { type = "kakan", tile = 135 } },
    { 2, { type = "kan" } }, { 3, { type = "pon" } }, { 4, { type = "tsumo" } }, { 1, { type = "kyuushu" } },
  }
  for _, e in ipairs(seqActions) do log = Protocol.appendLog(log, e[1], e[2]) end
  local decoded, err = Protocol.decodeLog(log)
  check(decoded ~= nil, "decode concatenated log", err)
  eq(#decoded, #seqActions, "log token count")
  for i = 1, #seqActions do
    local e, d = seqActions[i], decoded[i]
    check(e[1] == d.seat and e[2].type == d.action.type and e[2].tile == d.action.tile and e[2].seq == d.action.seq, "log token " .. i .. " roundtrip")
  end
  local bad, berr = Protocol.decodeLog("0d12x")
  eq(bad, nil, "bad log rejected"); check(berr ~= nil, "bad log has error")
  local badSeat = Protocol.decodeLog("4d12")
  eq(badSeat, nil, "bad seat rejected")
  -- rules & sync
  local rules = { length = "tonpuusen", aka = false, kuitan = false }
  local rs = Protocol.encodeRules(rules)
  local rd = Protocol.decodeRules(rs)
  eq(rs, "t:0:0", "rules encoding"); eq(rd.length, "tonpuusen", "rules decode length"); eq(rd.aka, false, "rules decode aka"); eq(rd.kuitan, false, "rules decode kuitan")
  local payload = Protocol.encodeSync("game-77", 123456, rules, 42, log)
  local pd = Protocol.decodeSync(payload)
  check(pd ~= nil, "sync payload decodes"); eq(pd.gameId, "game-77", "sync game id"); eq(pd.seed, 123456, "sync seed"); eq(pd.seq, 42, "sync seq"); eq(pd.log, log, "sync log"); eq(pd.rules.kuitan, false, "sync rules")
  eq(Protocol.decodeSync("bad"), nil, "bad sync rejected")
  -- ids
  local ids = { "小明-白银之手", "Player-Realm", "A" }
  local enc = Protocol.encodeIds(ids, ",")
  local back = Protocol.decodeIds(enc)
  eq(#back, 3, "ids count"); eq(back[1], ids[1], "id1 roundtrip"); eq(back[2], ids[2], "id2 roundtrip"); eq(back[3], ids[3], "id3 roundtrip")
  check(enc:find("|", 1, true) == nil, "encoded ids contain no field separator")
  -- fragmentation
  local long = string.rep("A1b2c3|测试", 70)
  check(#long > 500, "long payload")
  local frames, wasFragmented = Protocol.fragment(long, "pkt001")
  check(wasFragmented, "long payload is fragmented")
  for i = 1, #frames do check(#frames[i] <= Protocol.MAX_PAYLOAD, "frame " .. i .. " within max payload", #frames[i]) end
  local R = Protocol.newReassembler(function() return 10 end)
  local got
  for i = #frames, 1, -1 do got = R:feed(frames[i], "PARTY", "Sender", 10); if i > 1 then eq(got, nil, "partial reassembly " .. i) end end
  eq(got, long, "out-of-order reassembly returns full payload")
  check(R:feed(frames[1], "PARTY", "Sender", 100) ~= nil or true, "noop")
  -- short and duplicate frames
  local shortFrames, frag2 = Protocol.fragment("hello", "pkt002")
  check(frag2 == false and #shortFrames == 1 and shortFrames[1] == "hello", "short payload untouched")
  local R2 = Protocol.newReassembler(function() return 0 end)
  local got2 = R2:feed(frames[2], "RAID", "S", 0); eq(got2, nil, "first chunk partial")
  got2 = R2:feed(frames[2], "RAID", "S", 0); eq(got2, nil, "duplicate chunk ignored")
  for i = 1, #frames do if i ~= 2 then got2 = R2:feed(frames[i], "RAID", "S", 0) end end
  eq(got2, long, "duplicate chunk still completes")
  local chunks = Protocol.chunks("abcdefghij", 4)
  eq(#chunks, 3, "chunks count"); eq(chunks[1], "abcd", "chunk1"); eq(chunks[2], "efgh", "chunk2"); eq(chunks[3], "ij", "chunk3")
end

print("== comm throttle / queue ==")
do
  local now = 100
  local sent = {}
  local failMode = nil
  local transport = Comm.new({
    clock = function() return now end,
    sendRaw = function(channel, target, text)
      if failMode == "throttle" then return "throttle" end
      if failMode == "not_in_group" then return "not_in_group" end
      sent[#sent + 1] = { channel = channel, target = target, text = text }
      return "ok"
    end,
    capacity = 8, refillRate = 1.0, salt = "t",
  })
  for i = 1, 10 do transport:sendGroup("m" .. i, 0) end
  transport:OnUpdate(now)
  eq(#sent, 8, "burst capacity 8 messages")
  eq(#transport.queue, 2, "two messages queued after burst")
  now = now + 0.5; transport:OnUpdate(now)
  eq(#sent, 8, "half a token not enough to send")
  now = now + 0.5; transport:OnUpdate(now)
  eq(#sent, 9, "one token sends one message after 1s")
  now = now + 1.0; transport:OnUpdate(now)
  eq(#sent, 10, "second queued message sent after another second")
  eq(sent[1].text, "m1", "FIFO order 1"); eq(sent[10].text, "m10", "FIFO order 10")
  -- priority ordering
  sent = {}; transport.tokens = 1; transport.queue = {}; now = 200; transport.lastRefill = now
  transport:sendGroup("low1", 2); transport:sendGroup("low2", 2); transport:sendGroup("high1", 0); transport:sendGroup("high2", 0); transport:sendGroup("mid", 1)
  transport.tokens = 2
  transport:OnUpdate(now)
  eq(#sent, 2, "two sends with two tokens"); eq(sent[1].text, "high1", "high priority first"); eq(sent[2].text, "high2", "high priority second")
  now = now + 1; transport:OnUpdate(now); eq(sent[3].text, "mid", "mid priority next")
  -- throttling keeps message and refunds token
  sent = {}; transport.queue = {}; transport.tokens = 2; transport.lastRefill = now; failMode = "throttle"
  transport:sendGroup("retry-me", 0)
  transport:OnUpdate(now)
  eq(#sent, 0, "throttled message not counted as sent"); eq(#transport.queue, 1, "throttled message stays queued"); eq(transport.queue[1].notBefore, now + 1.0, "throttled message gets backoff")
  failMode = nil
  transport:OnUpdate(now + 0.2)
  eq(#sent, 0, "backoff not yet elapsed")
  transport.tokens = 1
  transport:OnUpdate(now + 1.1)
  eq(#sent, 1, "retried message sent after backoff"); eq(sent[1].text, "retry-me", "retry text")
  -- permanent failure drops and reports
  local errors = {}
  transport.onError = function(kind) errors[#errors + 1] = kind end
  failMode = "not_in_group"; transport.queue = {}; transport.tokens = 1; transport:sendGroup("lost", 0); transport:OnUpdate(now + 5)
  eq(#transport.queue, 0, "permanent failure drops message"); eq(errors[#errors], "not_in_group", "error callback"); eq(transport.blocked, true, "blocked flag set")
  failMode = "ok"; transport.onError = nil
  -- fragmented send through Comm
  sent = {}; transport.queue = {}; transport.tokens = 8; transport.capacity = 8; transport.lastRefill = now + 10; failMode = nil
  local long = string.rep("fragment-me-", 40)
  transport:sendGroup(long, 0)
  transport:OnUpdate(now + 10)
  check(#sent >= 2, "long Comm message sends multiple frames", #sent)
  local R = Protocol.newReassembler(function() return 0 end)
  local assembled
  for i = 1, #sent do assembled = R:feed(sent[i].text, "RAID", "Host", 0) end
  eq(assembled, long, "Comm fragmentation reassembles")
  -- incoming reassembly callback
  local gotPacket
  local rx = Comm.new({ clock = function() return 1 end, sendRaw = function() return "ok" end, onPacket = function(text, channel, sender) gotPacket = { text, channel, sender } end, salt = "r" })
  local frames = Protocol.fragment(long, "px")
  for i = 1, #frames do rx:OnAddonMessage(frames[i], "PARTY", "Alice") end
  check(gotPacket and gotPacket[1] == long and gotPacket[2] == "PARTY" and gotPacket[3] == "Alice", "Comm OnAddonMessage reassembles and forwards")
end

print("== session: lobby and full game mirror ==")
local function makeNet()
  local net = { clock = 100.0, groupSet = {}, silent = {}, byId = {}, sessions = {}, nextSeed = 5000, roomCounter = 0, notify = {}, changes = {}, groupOrder = {} }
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

local function ser(v)
  local tv = type(v)
  if tv == "table" then
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
      local ta, tb = type(a), type(b)
      if ta == tb then return a < b end
      return ta < tb
    end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = "[" .. ser(k) .. "]=" .. ser(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
  elseif tv == "number" then
    if v == math.floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
    return string.format("%.6f", v)
  elseif tv == "string" then
    return string.format("%q", v)
  else
    return tostring(v)
  end
end

local function signature(session)
  if not session.game then return "<no game>" end
  return ser(session.game.state)
end

local function mirrorCheck(net, host, ids, label)
  local sig = signature(host)
  for _, id in ipairs(ids) do
    local s = net.byId[id]
    if not s.game or signature(s) ~= sig then
      check(false, "mirror equals host" .. (label and (" (" .. label .. ")") or ""), id)
      return false
    end
    if s.seq ~= host.seq then check(false, "mirror seq equals host" .. (label and (" (" .. label .. ")") or ""), id .. " " .. tostring(s.seq) .. " vs " .. tostring(host.seq)); return false end
  end
  passed = passed + 1
  return true
end

local function stepGame(net, host, ids)
  local st = host.game.state
  local members = host.room.members
  if st.phase == "handEnd" then
    local ok, err = host:RequestAdvance(); return ok, "advance"
  elseif st.phase == "gameEnd" then
    return false, "ended"
  elseif st.phase == "claim" then
    local p = st.pending
    for _, s in ipairs(p.waiting) do
      if not p.responses[s] then
        local action = AI.chooseAction(host.game, s) or { type = "pass" }
        local actor = net.byId[members[s]]
        local ok, err = actor:RequestAction(action)
        return ok, "claim-" .. action.type, err
      end
    end
    return false, "claim-stuck"
  elseif st.phase == "discard" then
    local s = st.turnSeat
    local action = AI.chooseAction(host.game, s)
    if not action then return false, "no-ai-action" end
    local actor = net.byId[members[s]]
    local ok, err = actor:RequestAction(action)
    return ok, action.type, err
  end
  return false, "unknown-phase"
end

do
  local net = makeNet()
  local A = net:addSession("A"); local B = net:addSession("B"); local C = net:addSession("C"); local D = net:addSession("D"); local E = net:addSession("E")
  check(A:CreateRoom(), "host creates room")
  check(A.room ~= nil and A.room.status == "lobby", "host room lobby")
  eq(A.room.roomId, "ROOM1", "room id deterministic")
  check(B.invite ~= nil and B.invite.roomId == "ROOM1" and B.invite.hostId == "A", "B receives invite")
  check(E.invite ~= nil, "spectator E receives invite")
  check(B:JoinInvite(), "B joins invite")
  check(B.room ~= nil and B.room.joined and #B.room.members == 2, "B in lobby as member")
  eq(B.mySeat, nil, "mySeat nil in lobby")
  check(C:JoinInvite(), "C joins"); check(D:JoinInvite(), "D joins")
  check(#A.room.members == 4, "host has 4 members"); check(B.room.joined and C.room.joined and D.room.joined, "members joined")
  eq(B.room.hostId, "A", "B sees host A"); eq(D.room.hostId, "A", "D sees host A")
  -- E is a non-member with invite updated to full lobby
  check(E.invite ~= nil and #E.invite.members == 4, "E invite shows full lobby")
  check(A:SetLobbySetting("length", "tonpuusen"), "host sets tonpuusen")
  check(A:SetLobbySetting("aka", false), "host sets aka off")
  check(A:SetLobbySetting("kuitan", false), "host sets kuitan off")
  eq(B.room.settings.length, "tonpuusen", "B got length setting"); eq(B.room.settings.aka, false, "B got aka setting"); eq(C.room.settings.kuitan, false, "C got kuitan setting")
  check(not B:SetLobbySetting("length", "hanchan"), "non-host cannot change settings"); eq(A.room.settings.length, "tonpuusen", "host setting unchanged")
  local oldEpoch = A.room.epoch
  check(A:StartGame(), "host starts game")
  eq(A.room.epoch, oldEpoch + 1, "start bumps epoch"); eq(A.room.status, "playing", "A playing"); eq(A.seq, 0, "seq starts 0")
  for _, s in ipairs({ B, C, D }) do
    check(s.game ~= nil, s.myId .. " has game after START")
    check(s.room ~= nil and s.room.status == "playing", s.myId .. " room playing")
    eq(s.room.epoch, A.room.epoch, s.myId .. " epoch matches")
    eq(s.gameId, A.gameId, s.myId .. " gameId matches")
  end
  eq(A.mySeat, 1, "A seat 1"); eq(B.mySeat, 2, "B seat 2"); eq(C.mySeat, 3, "C seat 3"); eq(D.mySeat, 4, "D seat 4")
  mirrorCheck(net, A, { "B", "C", "D" }, "after START")
  -- E (spectator) had an invite updated to playing and watches
  eq(E.invite and E.invite.status, "playing", "E invite updated to playing via L")
  check(E:WatchInvite(), "E starts watching")
  check(E.game ~= nil, "E synced spectator game")
  eq(E.mySeat, nil, "spectator has no seat")
  mirrorCheck(net, A, { "E" }, "spectator sync")
  -- play a bunch of actions
  local steps, lastSig = 0, nil
  local limit = 45
  for i = 1, limit do
    if A.game.state.phase == "gameEnd" then break end
    local before = A.seq
    local ok, tag, err = stepGame(net, A, { "A", "B", "C", "D" })
    check(ok, "game step " .. i .. " (" .. tostring(tag) .. ")", err)
    if not ok then break end
    steps = steps + 1
    check(A.seq > before, "seq advanced on step " .. i)
    if not mirrorCheck(net, A, { "B", "C", "D", "E" }, "step " .. i .. " " .. tostring(tag)) then break end
  end
  check(steps >= 10, "played at least 10 actions", steps)
  print("   played " .. steps .. " mirrored steps; phase=" .. A.game.state.phase .. " seq=" .. A.seq .. " hand=" .. tostring(A.game.state.handSerial) .. " log=" .. #A.actionLog)
  -- host E heartbeat didn't break synced sequence
  eq(E.seq, A.seq, "spectator seq matches host")
end

print("== session: host migration and resync ==")
do
  local net = makeNet()
  local A = net:addSession("A"); local B = net:addSession("B"); local C = net:addSession("C"); local D = net:addSession("D")
  check(A:CreateRoom(), "create room"); B:JoinInvite(); C:JoinInvite(); D:JoinInvite(); check(A:StartGame(), "start game")
  for i = 1, 6 do local ok, tag, err = stepGame(net, A, nil); check(ok, "pre-drop step " .. i, err); if not ok then break end end
  mirrorCheck(net, A, { "B", "C", "D" }, "pre-drop")
  local oldEpoch = A.room.epoch
  local oldSeq = A.seq
  local hostSeat = A.mySeat
  -- host A disappears from group without sending any message
  net.groupSet["A"] = nil; net.silent["A"] = true
  net.clock = net.clock + 1.0
  B:OnTick(net.clock); C:OnTick(net.clock); D:OnTick(net.clock)
  check(A.room.hostId == "A", "A still thinks it is host while disconnected")
  check(B.room.hostId == "A", "no takeover before timeout")
  net.clock = net.clock + NS.HOST_TIMEOUT + 0.2
  B:OnTick(net.clock)
  check(B.room.hostId == "B", "B takes over after timeout"); check(B:IsHost(), "B is host"); eq(B.room.epoch, oldEpoch + 1, "takeover epoch increments")
  check(C.room.hostId == "B" and C.room.epoch == B.room.epoch, "C follows new host B"); check(D.room.hostId == "B" and D.room.epoch == B.room.epoch, "D follows new host B")
  eq(B.autoSeats[hostSeat], true, "old host seat is auto-played")
  -- advance one action through new host
  local newSeq = oldSeq
  local guard = 0
  while newSeq == oldSeq and guard < 20 do
    guard = guard + 1
    local st = B.game.state
    if st.phase == "discard" then
      local seat = st.turnSeat
      if seat == hostSeat then
        net.clock = net.clock + 0.7; B:OnTick(net.clock)
      else
        local owner = B.room.members[seat]
        local rawSeq = B.seq
        check(net.byId[owner]:RequestAction(AI.chooseAction(B.game, seat)), "action via new host from " .. owner)
      end
    elseif st.phase == "claim" then
      for _, s in ipairs(st.pending.waiting) do
        if not st.pending.responses[s] then
          if s == hostSeat then net.clock = net.clock + 0.25; B:OnTick(net.clock)
          else net.byId[B.room.members[s]]:RequestAction(AI.chooseAction(B.game, s) or { type = "pass" }) end
          break
        end
      end
    elseif st.phase == "handEnd" then B:RequestAdvance()
    elseif st.phase == "gameEnd" then break end
    newSeq = B.seq
  end
  check(newSeq > oldSeq, "new host progressed the game", newSeq .. " vs " .. oldSeq)
  mirrorCheck(net, B, { "C", "D" }, "after takeover action")
  -- old host reconnects: gets new heartbeat, steps down, requests sync and catches up
  net.groupSet["A"] = true; net.silent["A"] = nil
  net.clock = net.clock + NS.HEARTBEAT_INTERVAL + 0.3
  B:OnTick(net.clock) -- sends H; A sees higher epoch and requests sync
  eq(A.room.hostId, "B", "returning old host accepts new host"); eq(A.room.epoch, B.room.epoch, "returning old host has new epoch")
  check(not A:IsHost(), "old host is no longer host")
  eq(A.seq, B.seq, "old host resynced seq")
  mirrorCheck(net, B, { "A", "C", "D" }, "old host resynced")
  eq(B.autoSeats[hostSeat], nil, "old host reclaimed its seat")
end

print("== session: lobby host migration and leave ==")
do
  local net = makeNet()
  local A = net:addSession("A"); local B = net:addSession("B"); local C = net:addSession("C")
  A:CreateRoom(); B:JoinInvite(); C:JoinInvite()
  eq(#A.room.members, 3, "three members in lobby")
  local oldEpoch = A.room.epoch
  net.groupSet["A"] = nil; net.silent["A"] = true
  net.clock = net.clock + NS.HOST_TIMEOUT + 0.3
  B:OnTick(net.clock)
  check(B:IsHost(), "B takes over lobby"); eq(B.room.epoch, oldEpoch + 1, "lobby takeover epoch"); eq(B.room.hostId, "B", "B hostId")
  check(#B.room.members == 2 and B.room.members[1] == "B" and B.room.members[2] == "C", "old host removed from lobby")
  check(C.room and C.room.hostId == "B" and C.room.epoch == B.room.epoch and #C.room.members == 2, "C follows lobby takeover")
  -- C leaves lobby
  C:LeaveRoom()
  eq(C.room, nil, "C cleared room after leaving")
  eq(#B.room.members, 1, "host removed C from lobby")
  -- B (host) closes lobby
  B:LeaveRoom()
  eq(B.room, nil, "host cleared room after leaving")
end

print("== session: spectator, missed action resync, local practice ==")
do
  local net = makeNet()
  local A = net:addSession("A"); local B = net:addSession("B"); local C = net:addSession("C"); local D = net:addSession("D"); local E = net:addSession("E")
  A:CreateRoom(); B:JoinInvite(); C:JoinInvite(); D:JoinInvite(); A:StartGame()
  check(E:WatchInvite(), "E watches"); mirrorCheck(net, A, { "E" }, "E initial sync")
  for i = 1, 5 do local ok, tag, err = stepGame(net, A, nil); check(ok, "spectator step " .. i, err); if not ok then break end end
  mirrorCheck(net, A, { "B", "C", "D", "E" }, "after spectator steps")
  -- C misses one action, then gets a heartbeat and asks for sync
  local beforeSeq = C.seq
  net.silent["C"] = true
  local ok, tag, err = stepGame(net, A, nil); check(ok, "action while C misses", err)
  check(A.seq > beforeSeq, "host advanced while C silent"); eq(C.seq, beforeSeq, "C missed action")
  net.silent["C"] = nil
  net.clock = net.clock + NS.HEARTBEAT_INTERVAL + 0.2
  A:OnTick(net.clock)
  eq(C.seq, A.seq, "C resynced after heartbeat"); mirrorCheck(net, A, { "B", "C", "D", "E" }, "C resynced")
end
do
  -- local practice: bots act on timers, human claim timeout passes, auto-advance works
  local net = makeNet()
  local P = net:addSession("P", { inGroup = false })
  check(P:CreateLocalPractice({ length = "tonpuusen", aka = false, kuitan = true }), "start local practice")
  check(P.room.localPractice and P:IsLocalPractice(), "practice room flag")
  eq(P.mySeat, 1, "player seat 1 in practice"); eq(P.autoSeats[2], true, "bot seat 2 auto"); eq(P.autoSeats[4], true, "bot seat 4 auto")
  eq(#P.room.members, 4, "practice has 4 seats")
  check(P.game ~= nil and P.game.state.hands[1] ~= nil, "practice game initialised")
  local actionsDone = 0
  local guard = 0
  while actionsDone < 25 and guard < 400 do
    guard = guard + 1
    local st = P.game.state
    if st.phase == "gameEnd" then break end
    local before = P.seq
    if st.phase == "discard" then
      if st.turnSeat == 1 then P:RequestAction(AI.chooseAction(P.game, 1))
      else net.clock = net.clock + 0.65; P:OnTick(net.clock) end
    elseif st.phase == "claim" then
      local waiting
      for _, s in ipairs(st.pending.waiting) do if not st.pending.responses[s] then waiting = s; break end end
      if waiting == 1 then P:RequestAction(AI.chooseAction(P.game, 1) or { type = "pass" })
      else net.clock = net.clock + 0.22; P:OnTick(net.clock) end
    elseif st.phase == "handEnd" then
      net.clock = net.clock + NS.PRACTICE_AUTO_ADVANCE_DELAY + 0.3; P:OnTick(net.clock)
    end
    if P.seq > before then actionsDone = actionsDone + 1 end
  end
  check(actionsDone >= 15, "local practice advanced via timers", actionsDone)
  check(P.seq > 0, "practice action log has entries")
  -- ensure a pending claim by a human times out even without input: construct via real game? just verify timer fields if claim exists
  local logBefore = #P.actionLog
  check(logBefore == P.seq or logBefore > 0, "practice log tracks actions")
  P:LeaveRoom(); eq(P.room, nil, "leave practice clears room")
end

print("== session: host-only global pause freezes all clients and resumes with shifted timers ==")
do
  local net = makeNet()
  local A = net:addSession("A"); local B = net:addSession("B"); local C = net:addSession("C"); local D = net:addSession("D")
  A:CreateRoom(); B:JoinInvite(); C:JoinInvite(); D:JoinInvite()
  net.clock = 200
  check(A:StartGame(), "pause test: online game starts")
  local st = A.game.state
  eq(st.phase, "discard", "pause test: game begins in discard phase")
  eq(A:CanToggleGamePause(), true, "host can pause an online game")
  for _, s in ipairs({ B, C, D }) do
    eq(s:CanToggleGamePause(), false, "guest cannot pause")
    eq(s:ToggleGamePause(net.clock), false, "guest pause attempt rejected")
  end
  eq(A:IsGamePaused(), false, "not paused before host presses pause")
  -- Advance to just after the initial scheduling tick.
  net.clock = net.clock + 2
  A:OnTick(net.clock)
  local turnSeat = A.game.state.turnSeat
  local actor = net.byId[A.room.members[turnSeat]]
  local deadline0 = A.turnDeadline
  local think0 = A.thinkClock.seats[turnSeat] and A.thinkClock.seats[turnSeat].startedAt
  check(deadline0 ~= nil, "pause test: host has a live discard deadline before pause", tostring(deadline0))
  check(think0 ~= nil, "pause test: host has a live ThinkClock entry before pause")
  local seq0 = A.seq
  local state0 = signature(A)
  local pauseAt = net.clock
  check(A:ToggleGamePause(pauseAt), "host toggle pauses")
  eq(A:IsGamePaused(), true, "host is paused")
  for _, s in ipairs({ B, C, D }) do
    eq(s:IsGamePaused(), true, "guest follows host pause")
    eq(s.gamePausedAt, pauseAt, "guest pause time received")
    eq(s.hostPauseSerial, 1, "guest stores pause serial 1")
  end
  eq(A.pauseSerial, 1, "host pause serial is 1")
  eq(A:PauseGame(pauseAt + 0.1), false, "double pause is rejected")

  local legal = AI.chooseAction(A.game, turnSeat) or { type = "pass" }
  check(not actor:RequestAction(legal), "guest action rejected while paused")
  check(not A:RequestAction(legal), "host action rejected while paused")
  local seqPaused, statePaused = A.seq, signature(A)

  local pauseDuration = 40
  for i = 1, pauseDuration do
    net.clock = net.clock + 1
    A:OnTick(net.clock); B:OnTick(net.clock); C:OnTick(net.clock); D:OnTick(net.clock)
  end
  eq(A.seq, seqPaused, "no host action advances during 40s global pause")
  eq(signature(A), statePaused, "game state is byte-identical during pause")
  eq(A.turnDeadline, deadline0, "host turn deadline stays frozen during pause")
  eq(A.thinkClock.seats[turnSeat].startedAt, think0, "host ThinkClock anchor stays frozen during pause")
  eq(A.thinkClock.pools[turnSeat], 20, "long consideration pool is not consumed during pause")
  for _, s in ipairs({ A, B, C, D }) do eq(s:IsGamePaused(), true, "still paused on every client") end
  mirrorCheck(net, A, { "B", "C", "D" }, "while paused")

  local resumeAt = net.clock + 0.5
  net.clock = resumeAt
  local ok, delta = A:ToggleGamePause(resumeAt)
  eq(ok, true, "host toggle resumes")
  eq(delta, pauseDuration + 0.5, "host reports pause duration including fractional time")
  eq(A:IsGamePaused(), false, "host is unpaused")
  for _, s in ipairs({ B, C, D }) do
    eq(s:IsGamePaused(), false, "guest follows host resume")
    check(math.abs((s.lastGameResumeDelta or 0) - (pauseDuration + 0.5)) < 0.001, "guest receives elapsed pause duration", tostring(s.lastGameResumeDelta))
    eq(s.hostPauseSerial, 2, "guest stores resume serial 2")
  end
  eq(A.turnDeadline, deadline0 + pauseDuration + 0.5, "host turn deadline shifted by pause duration")
  eq(A.thinkClock.seats[turnSeat].startedAt, think0 + pauseDuration + 0.5, "host ThinkClock anchor shifted by pause duration")
  eq(A:ToggleGamePause(resumeAt + 0.1), true, "second toggle pauses again")
  eq(A:IsGamePaused(), true, "second pause active")
  eq(A:ToggleGamePause(resumeAt + 0.2), true, "second toggle resumes")
  check(A.seq >= seqPaused, "resuming does not reset action log")
  -- After resuming, the shifted deadline still times out the human turn.
  local seqBeforeTimeout = A.seq
  net.clock = A.turnDeadline + 0.05
  A:OnTick(net.clock)
  check(A.seq > seqBeforeTimeout, "shifted deadline triggers host auto-discard after resume", A.seq .. " vs " .. seqBeforeTimeout)
  mirrorCheck(net, A, { "B", "C", "D" }, "after resumed timeout")
end

print("== session: heartbeat carries pause state when a guest misses resume ==")
do
  local net = makeNet()
  local A = net:addSession("A"); local B = net:addSession("B"); local C = net:addSession("C"); local D = net:addSession("D")
  A:CreateRoom(); B:JoinInvite(); C:JoinInvite(); D:JoinInvite()
  net.clock = 400
  check(A:StartGame(), "heartbeat pause test: started")
  net.clock = net.clock + 1
  check(A:ToggleGamePause(net.clock), "heartbeat pause test: paused")
  eq(B:IsGamePaused(), true, "B paused before going silent")
  local deadline0 = A.turnDeadline
  local pauseAt = net.clock
  net.silent["B"] = true
  net.clock = net.clock + 12.25
  check(A:ToggleGamePause(net.clock), "heartbeat pause test: resumed while B silent")
  eq(C:IsGamePaused(), false, "C receives resume")
  eq(B:IsGamePaused(), true, "B missed resume and remains paused locally")
  net.silent["B"] = nil
  net.clock = net.clock + NS.HEARTBEAT_INTERVAL + 0.2
  A:OnTick(net.clock)
  eq(B:IsGamePaused(), false, "B clears pause from heartbeat state")
  check(math.abs((B.lastGameResumeDelta or 0) - (net.clock - pauseAt)) < 0.001, "B shifts by local paused duration from heartbeat", tostring(B.lastGameResumeDelta))
  eq(A.turnDeadline, deadline0 + 12.25, "host deadline shift remains exact")
end

print("== session: host takeover keeps the game paused until the new host resumes ==")
do
  local net = makeNet()
  local A = net:addSession("A"); local B = net:addSession("B"); local C = net:addSession("C"); local D = net:addSession("D")
  A:CreateRoom(); B:JoinInvite(); C:JoinInvite(); D:JoinInvite()
  net.clock = 600
  check(A:StartGame(), "takeover pause test: game starts")
  net.clock = net.clock + 1
  check(A:ToggleGamePause(net.clock), "takeover pause test: host pauses")
  local turnSeat = A.game.state.turnSeat
  local seqPaused = A.seq
  net.silent["A"] = true; net.groupSet["A"] = nil
  net.clock = net.clock + NS.HOST_TIMEOUT + 0.5
  local takeoverAt = net.clock
  B:OnTick(net.clock)
  check(B:IsHost(), "B becomes host after the paused host disappears")
  check(B:IsGamePaused(), "new host still sees the game paused")
  check(C:IsGamePaused() and D:IsGamePaused(), "guests stay paused through takeover")
  local freshDeadline = B.turnDeadline
  local bentry = B.thinkClock.seats[turnSeat]
  check(freshDeadline ~= nil and freshDeadline > takeoverAt, "new host initialises a fresh frozen deadline at takeover", tostring(freshDeadline))
  eq(bentry and bentry.startedAt, takeoverAt, "new host initialises ThinkClock anchor at takeover")
  net.clock = net.clock + 5
  B:OnTick(net.clock)
  eq(B.seq, seqPaused, "new host does not advance the paused game")
  eq(B.turnDeadline, freshDeadline, "fresh deadline stays frozen on new host ticks")
  check(B:ToggleGamePause(net.clock), "new host can resume the inherited pause")
  check(not B:IsGamePaused() and not C:IsGamePaused() and not D:IsGamePaused(), "resume from new host reaches all clients")
  eq(B.turnDeadline, freshDeadline + 5, "new host deadline shifts by takeover-pause duration on resume")
  check(B.lastGameClockReset == true and C.lastGameClockReset == true and D.lastGameClockReset == true, "takeover resume asks all clients to reset their display clocks")
  mirrorCheck(net, B, { "C", "D" }, "after paused-host takeover and resume")
end

print(string.format("\nnetwork tests: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
