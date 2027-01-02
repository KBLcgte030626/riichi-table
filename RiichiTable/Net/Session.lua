-- Riichi Table - lobby, host-authoritative network session, sync and local practice (pure logic)
local addonName, NS = ...
local Util, Protocol, Game, AI = NS.Util, NS.Protocol, NS.Game, NS.AI
local ThinkClock = NS.ThinkClock
local Sound = NS.Sound -- optional pure cue engine (loaded before Session in the TOC)
local Session = {}
Session.__index = Session
NS.Session = Session

local LOCAL_BOT_IDS = { "__bot_qinglan", "__bot_bailu", "__bot_xuanshuang" }
local LOCAL_NAMES = { "你", "电脑·青岚", "电脑·白露", "电脑·玄霜" }
local BOT_NAMES = {}
for i = 1, #LOCAL_BOT_IDS do BOT_NAMES[LOCAL_BOT_IDS[i]] = LOCAL_NAMES[i + 1] end

local function isBotId(id)
  return id ~= nil and BOT_NAMES[id] ~= nil
end

-- Append computer players to the empty seats, in a deterministic order shared by
-- the host and by clients that only have the seed/rules (S / sync reconstruction).
local function fillBotMembers(members, enabled)
  local out = Util.copy(members or {})
  if not enabled or #out >= 4 then return out end
  local used = {}
  for i = 1, #out do used[out[i]] = true end
  for i = 1, #LOCAL_BOT_IDS do
    if #out >= 4 then break end
    local bid = LOCAL_BOT_IDS[i]
    if not used[bid] then out[#out + 1] = bid; used[bid] = true end
  end
  return out
end

local function defaultClock()
  if type(GetTime) == "function" then return GetTime() end
  return os.clock()
end

local function takeField(s)
  local i = s:find("|", 1, true)
  if not i then return s, "" end
  return s:sub(1, i - 1), s:sub(i + 1)
end

local function plainCopy(t) return Util.copy(t or {}) end

local function actionMatches(a, b)
  if not a or not b or a.type ~= b.type then return false end
  if a.type == "chi" then return a.seq == b.seq end
  if a.type == "ankan" or a.type == "discard" or a.type == "riichi" or a.type == "kakan" then return a.tile == b.tile end
  return true
end

function Session.new(env)
  env = env or {}
  local self = setmetatable({}, Session)
  self.env = env
  self.myId = env.myId or "Player"
  self.comm = env.comm
  self.clock = env.clock or defaultClock
  self.room = nil
  self.invite = nil
  self.pendingJoin = nil
  self.game = nil
  self.gameId = nil
  self.seq = 0
  self.actionLog = ""
  self.mySeat = nil
  self.defaultSettings = plainCopy(env.settings or NS.DEFAULT_RULES)
  if self.defaultSettings.startScore == nil then self.defaultSettings.startScore = 25000 end
  self.autoSeats = {}
  self.discardPauseEnabled = env.discardPause == true
  self.discardPauseKey = nil
  self.discardPauseAt = nil
  self.discardPauseUntil = nil
  self.sync = { incoming = {}, inProgressUntil = 0, lastRequest = 0 }
  self.lastHostSeen = 0
  self.lastHeartbeatAt = 0
  self.lastAbsentCheck = 0
  self.pendingKey = nil
  self.pendingCreatedAt = nil
  self.claimDeadline = nil
  self.claimDeadlines = {}
  self.turnDeadline = nil
  self.forcedTsumogiriRetryAt = nil
  -- Per-hand consideration clock: 5 s short per decision + a 20 s long pool per seat.
  self.thinkClock = ThinkClock.new(NS.SHORT_THINK_TIME, NS.LONG_THINK_TIME)
  self.aiClaimAt = {}
  self.aiDiscardAt = nil
  self.autoAdvanceAt = nil
  self.handEndKey = nil
  self.practicePausedAt = nil
  -- Online host-authoritative global pause (separate from local-practice hide pause).
  self.gamePausedAt = nil
  self.pauseSerial = 0
  self.hostPauseSerial = 0
  self.lastGameResumeDelta = nil
  self.lastGameClockReset = nil
  self.restartClockOnResume = nil
  self.syncCounter = 0
  self.pendingActionAt = 0
  self.lastJoinReject = nil
  return self
end

function Session:Now() return self.clock() end
function Session:Changed() if self.env.onChange then self.env.onChange(self) end end
function Session:Notify(kind, text) if self.env.notify then self.env.notify(kind, text) end end

-- Audio cues are derived only from live, successful action application, never from
-- a sync/reconnect replay. Sound is optional so headless rule tests need not load it.
function Session:_CueSnapshot()
  if not Sound or not self.env.onCue or not self.game then return nil end
  local ok, snap = pcall(Sound.Snapshot, self.game.state)
  if ok then return snap end
  return nil
end

function Session:_EmitCues(before, seat, action)
  if not before or not Sound or not self.env.onCue or not self.game then return end
  local ok, after = pcall(Sound.Snapshot, self.game.state)
  if not ok then return end
  local okDiff, cues = pcall(Sound.Diff, before, after, seat, action)
  if not okDiff or type(cues) ~= "table" then return end
  for i = 1, #cues do pcall(self.env.onCue, cues[i], seat, action) end
end

function Session:GetGroupList()
  if type(self.env.getGroupIds) ~= "function" then return { self.myId } end
  local ok, res = pcall(self.env.getGroupIds)
  if ok and type(res) == "table" then return res end
  return {}
end

function Session:GetGroupSet()
  local set = {}
  local list = self:GetGroupList()
  for i = 1, #list do set[list[i]] = true end
  return set, list
end

function Session:InGroup()
  if type(self.env.inGroup) == "function" then return self.env.inGroup() and true or false end
  return #self:GetGroupList() >= 1
end

function Session:NewSeed()
  if type(self.env.newSeed) == "function" then
    local v = tonumber(self.env.newSeed()) or 1
    return (math.floor(math.abs(v)) % 2147483646) + 1
  end
  -- Fresh per-hand seed from mixed client entropy + rolling state; never a
  -- predictable clock-only formula. App injects env.newSeed = Util.newSeed.
  return Util.newSeed()
end

function Session:NewRoomId()
  if type(self.env.newRoomId) == "function" then return tostring(self.env.newRoomId()) end
  local now = self:Now()
  local n = (math.floor((now % 20) * 100000) + math.random(0, 99999)) % 1679616
  return "R" .. Util.base36(n)
end

function Session:_SendGroup(text, priority)
  if self.room and self.room.localPractice then return end
  if self.comm and self.comm.sendGroup then self.comm:sendGroup(text, priority or 0) end
end

function Session:Contains(list, value)
  if not list then return false end
  for i = 1, #list do if list[i] == value then return true end end
  return false
end

function Session:GetSeatId(seat)
  return self.room and self.room.members and self.room.members[seat] or nil
end

function Session:_SeatOf(id)
  local members = self.room and self.room.members
  if not members then return nil end
  for i = 1, #members do if members[i] == id then return i end end
  return nil
end

function Session:GetMySeat() return self.mySeat end
function Session:IsBotId(id) return isBotId(id) end
function Session:IsBotSeat(seat) return isBotId(self:GetSeatId(seat)) end

-- Host-side bookkeeping: seats occupied by computer players are AI-driven.
function Session:_MarkBotSeatsAuto()
  local room = self.room
  if not room then return end
  if not self.autoSeats then self.autoSeats = {} end
  for s = 1, #room.members do
    if isBotId(room.members[s]) then self.autoSeats[s] = true end
  end
end
function Session:IsLocalPractice() return self.room ~= nil and self.room.localPractice == true end
function Session:IsHost()
  return self.room ~= nil and self.room.localPractice ~= true and self.room.hostId == self.myId
end
function Session:CanControl() return self.room ~= nil and (self.room.localPractice == true or self.room.hostId == self.myId) end
function Session:GetRoomCode() return self.room and self.room.roomId or nil end
function Session:GetInvite() return self.invite end
function Session:GetSettings() return self.room and self.room.settings or self.defaultSettings end

function Session:GetDisplayName(id)
  if not id then return "?" end
  if not self:IsLocalPractice() and BOT_NAMES[id] then return BOT_NAMES[id] end
  if self:IsLocalPractice() then
    for s = 1, 4 do if self.room.members[s] == id then return LOCAL_NAMES[s] end end
  end
  local base = id:match("^([^%-]+)") or id
  local list = (self.room and self.room.members) or (self.invite and self.invite.members) or {}
  local dupe = false
  for i = 1, #list do
    local other = list[i]
    if other ~= id and (other:match("^([^%-]+)") or other) == base then dupe = true; break end
  end
  if dupe then return base .. "·" .. (id:match("%-(.+)$") or "?") end
  return base
end

function Session:GetSeatDisplayName(seat)
  local id = self:GetSeatId(seat)
  if not id then return "空位" end
  return self:GetDisplayName(id)
end

function Session:GetHostName()
  local id = (self.room and self.room.hostId) or (self.invite and self.invite.hostId)
  return id and self:GetDisplayName(id) or nil
end

-- Online-only anti-leak pause: after every discard, wait a random 1-3 s on the host
-- before revealing claim choices or drawing the next tile. Off for local practice
-- and offline tests; enabled by the App env / tests via env.discardPause = true.
function Session:UseDiscardPause(room)
  return self.discardPauseEnabled == true and not (room and room.localPractice)
end

function Session:DiscardPauseDelay()
  if type(self.env.discardPauseDelay) == "function" then
    local v = tonumber(self.env.discardPauseDelay())
    if v then return math.max(0.01, v) end
  end
  return 1.0 + math.random() * 2.0
end

function Session:PurgeHostTimers()
  self.pendingKey = nil; self.pendingCreatedAt = nil; self.claimDeadline = nil; self.claimDeadlines = {}
  self.aiClaimAt = {}; self.aiDiscardAt = nil; self.turnDeadline = nil; self.autoAdvanceAt = nil; self.handEndKey = nil
  self.forcedTsumogiriRetryAt = nil
  self.discardPauseKey = nil; self.discardPauseAt = nil; self.discardPauseUntil = nil
end

function Session:PurgeGameTimers()
  self:PurgeHostTimers()
  self.sync.incoming = {}
  self.sync.inProgressUntil = 0
end

-- Local-practice pause: hiding/minimizing the addon window calls PausePractice;
-- showing it again calls ResumePractice, which shifts every live deadline by the
-- hidden duration. No time is charged to the 5 s short / 20 s long clock, bot
-- timers, claim windows, auto-advance or discard pauses while hidden.
function Session:IsPracticePaused()
  return self.practicePausedAt ~= nil
end

-- Shift every scheduled host/decision timestamp forward by delta. Used both by
-- the local-practice hide pause and by online global pause/resume.
function Session:_ShiftScheduledTimes(delta)
  delta = tonumber(delta) or 0
  if delta <= 0 then return end
  local fields = { "turnDeadline", "claimDeadline", "pendingCreatedAt", "discardPauseAt", "discardPauseUntil", "aiDiscardAt", "autoAdvanceAt", "forcedTsumogiriRetryAt" }
  for i = 1, #fields do
    local k = fields[i]
    if type(self[k]) == "number" then self[k] = self[k] + delta end
  end
  for s, t in pairs(self.claimDeadlines or {}) do
    if type(t) == "number" then self.claimDeadlines[s] = t + delta end
  end
  for s, t in pairs(self.aiClaimAt or {}) do
    if type(t) == "number" then self.aiClaimAt[s] = t + delta end
  end
  local clock = self.thinkClock
  if clock and clock.seats then
    for _, entry in pairs(clock.seats) do
      if type(entry.startedAt) == "number" then entry.startedAt = entry.startedAt + delta end
      if type(entry.deadline) == "number" then entry.deadline = entry.deadline + delta end
    end
  end
end

function Session:PausePractice(now)
  local room = self.room
  if not room or not room.localPractice or self.practicePausedAt then return false end
  self.practicePausedAt = tonumber(now) or self:Now()
  return true
end

function Session:ResumePractice(now)
  local pausedAt = self.practicePausedAt
  if not pausedAt then return false, 0 end
  self.practicePausedAt = nil
  local room = self.room
  if not room or not room.localPractice then return false, 0 end
  now = tonumber(now) or self:Now()
  local delta = now - pausedAt
  if delta <= 0 then return true, 0 end
  self:_ShiftScheduledTimes(delta)
  return true, delta
end

-- =====================================================================
-- Online global pause (host only, freezes every client's game/timers/AI)
-- =====================================================================
function Session:IsGamePaused()
  return self.gamePausedAt ~= nil
end

function Session:CanToggleGamePause()
  local room = self.room
  if not room or room.localPractice or room.hostId ~= self.myId then return false end
  if not self.game or room.status ~= "playing" then return false end
  local phase = self.game.state.phase
  return phase ~= "gameEnd" and phase ~= "handEnd"
end

-- Host presses 暂停: freeze immediately, bump the pause serial and broadcast it.
function Session:PauseGame(now)
  local room = self.room
  if not room or room.localPractice or room.hostId ~= self.myId then return false, "not host" end
  if not self.game or room.status ~= "playing" then return false, "not playing" end
  local phase = self.game.state.phase
  if phase == "gameEnd" or phase == "handEnd" then return false, "not in play" end
  if self.gamePausedAt then return false, "already paused" end
  now = tonumber(now) or self:Now()
  self.gamePausedAt = now
  self.restartClockOnResume = nil
  self.pauseSerial = (self.pauseSerial or 0) + 1
  self.hostPauseSerial = self.pauseSerial
  self:_SendGroup("P|" .. room.roomId .. "|" .. tostring(room.epoch) .. "|" .. tostring(self.gameId) .. "|1|" .. tostring(self.pauseSerial), 0)
  self:Notify("game_paused", self:GetDisplayName(self.myId))
  self:Changed()
  return true
end

-- Host presses 恢复: shift every frozen deadline by the pause duration, broadcast
-- resume + duration and hand the shift to the table UI via lastGameResumeDelta.
function Session:ResumeGame(now)
  local room = self.room
  if not room or room.localPractice or room.hostId ~= self.myId then return false, "not host" end
  local pausedAt = self.gamePausedAt
  if not pausedAt then return false, "not paused" end
  now = tonumber(now) or self:Now()
  local elapsed = math.max(0, now - pausedAt)
  local resetClock = self.restartClockOnResume == true
  self.restartClockOnResume = nil
  self.gamePausedAt = nil
  self.pauseSerial = (self.pauseSerial or 0) + 1
  self.hostPauseSerial = self.pauseSerial
  self:_ShiftScheduledTimes(elapsed)
  self.lastGameResumeDelta = elapsed
  self.lastGameClockReset = resetClock and true or nil
  self:_SendGroup("P|" .. room.roomId .. "|" .. tostring(room.epoch) .. "|" .. tostring(self.gameId) .. "|0|" .. tostring(self.pauseSerial) .. "|" .. string.format("%.3f", elapsed) .. (resetClock and "|reset" or ""), 0)
  self:Notify("game_resumed", self:GetDisplayName(self.myId))
  self:Changed()
  return true, elapsed
end

function Session:ToggleGamePause(now)
  local room = self.room
  if not room or room.localPractice or room.hostId ~= self.myId then return false, "not host" end
  if self.gamePausedAt then return self:ResumeGame(now) end
  return self:PauseGame(now)
end

-- Non-host clients receive the host's pause/resume (packet P or heartbeat state).
-- serial gates out stale/out-of-order state; elapsed comes from the host on P.
function Session:_ApplyHostPauseState(paused, serial, elapsed, now, resetClock)
  local room = self.room
  if not room or room.localPractice or room.hostId == self.myId then return false end
  serial = tonumber(serial) or 0
  if serial < (self.hostPauseSerial or 0) then return false end
  self.hostPauseSerial = serial
  now = tonumber(now) or self:Now()
  local changed = false
  if paused then
    if not self.gamePausedAt then
      self.gamePausedAt = now
      changed = true
      self:Notify("game_paused", self:GetHostName())
    end
  else
    local wasPaused = self.gamePausedAt ~= nil
    local d = tonumber(elapsed)
    if not d or d < 0 then d = wasPaused and math.max(0, now - self.gamePausedAt) or 0 end
    if wasPaused then
      self.gamePausedAt = nil
      changed = true
      self:Notify("game_resumed", self:GetHostName())
    end
    if d > 0 then
      self:_ShiftScheduledTimes(d)
      self.lastGameResumeDelta = d
    end
    self.lastGameClockReset = resetClock and true or nil
  end
  if changed then self:Changed() end
  return changed
end

function Session:ClearRoomInternal()
  self.room = nil; self.game = nil; self.gameId = nil; self.seq = 0; self.actionLog = ""
  self.mySeat = nil; self.autoSeats = {}; self.pendingJoin = nil
  self.practicePausedAt = nil
  self.gamePausedAt = nil; self.pauseSerial = 0; self.hostPauseSerial = 0; self.lastGameResumeDelta = nil; self.lastGameClockReset = nil; self.restartClockOnResume = nil
  self.lastGameClockReset = nil; self.restartClockOnResume = nil
  self:PurgeGameTimers()
  self.lastHostSeen = 0; self.lastHeartbeatAt = 0; self.lastAbsentCheck = 0
end

function Session:ClearAll()
  self:ClearRoomInternal()
  self.invite = nil
  self:Changed()
end

-- =====================================================================
-- Local practice
-- =====================================================================
function Session:CreateLocalPractice(settings)
  if self.room then return false end
  local now = self:Now()
  local seed = self:NewSeed()
  local members = { self.myId, LOCAL_BOT_IDS[1], LOCAL_BOT_IDS[2], LOCAL_BOT_IDS[3] }
  local rules = plainCopy(settings or self.defaultSettings)
  rules.startScore = 25000
  rules.discardPause = false
  self.invite = nil
  self.room = {
    roomId = "LOCAL", hostId = self.myId, epoch = 1, members = members, settings = rules,
    status = "playing", joined = true, localPractice = true, at = now,
  }
  self.game = Game.new(seed, members, rules)
  self.gameId = tostring(seed)
  self.seq = 0; self.actionLog = ""; self.mySeat = 1
  self.autoSeats = { [2] = true, [3] = true, [4] = true }
  self.lastHostSeen = now
  self.practicePausedAt = nil
  self.thinkClock = ThinkClock.new(NS.SHORT_THINK_TIME, NS.LONG_THINK_TIME)
  self:PurgeGameTimers()
  self:_OnHostStateChanged(now)
  self:Notify("practice_started", nil)
  self:Changed()
  return true
end

-- =====================================================================
-- Lobby actions (UI -> Session)
-- =====================================================================
function Session:CreateRoom()
  if self.room then return false end
  if not self:InGroup() then self:Notify("need_group", nil); return false end
  local now = self:Now()
  local roomId = self:NewRoomId()
  local rules = plainCopy(self.defaultSettings)
  rules.startScore = 25000
  rules.botFill = rules.botFill and true or false
  self.room = {
    roomId = roomId, hostId = self.myId, epoch = 1, members = { self.myId }, settings = rules,
    status = "lobby", joined = true, localPractice = false, at = now,
  }
  self.invite = nil; self.pendingJoin = nil
  self.game = nil; self.gameId = nil; self.seq = 0; self.actionLog = ""; self.mySeat = nil
  self.autoSeats = {}
  self.lastHostSeen = now; self.lastHeartbeatAt = now; self.lastAbsentCheck = now
  self:PurgeGameTimers()
  self:_BroadcastLobby(0)
  self:_SendHeartbeat(now)
  self:Notify("room_created", roomId)
  self:Changed()
  return true
end

function Session:JoinInvite()
  local inv = self.invite
  if not inv or self.room then return false end
  if inv.status ~= "lobby" then return self:WatchInvite() end
  if #inv.members >= 4 then self:Notify("room_full", nil); return false end
  local now = self:Now()
  self.room = {
    roomId = inv.roomId, hostId = inv.hostId, epoch = inv.epoch, members = plainCopy(inv.members),
    settings = plainCopy(inv.settings), status = inv.status, joined = false, localPractice = false, at = now,
  }
  self.lastHostSeen = now
  self.pendingJoin = inv.roomId
  self.invite = nil
  self:_SendGroup("J|" .. inv.roomId .. "|" .. Util.urlEncode(self.myId), 0)
  self:Changed()
  return true
end

function Session:JoinCurrentRoom()
  -- previewing a lobby (invite-like) without an active room is handled by JoinInvite
  return self:JoinInvite()
end

function Session:WatchInvite()
  local inv = self.invite
  if not inv or self.room then return false end
  local now = self:Now()
  if inv.status == "lobby" and #inv.members >= 4 then
    -- can watch, but host only syncs during play; move to skeleton and request state
  end
  self.room = {
    roomId = inv.roomId, hostId = inv.hostId, epoch = inv.epoch, members = plainCopy(inv.members),
    settings = plainCopy(inv.settings), status = inv.status, joined = false, localPractice = false, at = now,
  }
  self.lastHostSeen = now
  self.invite = nil; self.pendingJoin = nil
  self:RequestSync(now, true)
  self:Changed()
  return true
end

function Session:IgnoreInvite()
  if self.invite then self.invite = nil; self:Changed() end
end

function Session:LeaveRoom()
  local room = self.room
  if not room then return end
  if room.localPractice then
    self:ClearRoomInternal(); self:Changed(); return
  end
  local now = self:Now()
  if room.hostId == self.myId then
    self:_SendGroup("X|" .. room.roomId .. "|" .. tostring(room.epoch) .. "|" .. Util.urlEncode(self.myId) .. "|closed", 0)
  else
    self:_SendGroup("Q|" .. room.roomId .. "|" .. tostring(room.epoch) .. "|" .. Util.urlEncode(self.myId), 0)
  end
  self:ClearRoomInternal()
  self:Notify("left_room", nil)
  self:Changed()
end

function Session:SetLobbySetting(key, value)
  local room = self.room
  if not room or room.localPractice or room.status ~= "lobby" or room.hostId ~= self.myId then return false end
  if key == "length" then room.settings.length = value == "tonpuusen" and "tonpuusen" or "hanchan"
  elseif key == "aka" then room.settings.aka = value and true or false
  elseif key == "kuitan" then room.settings.kuitan = value and true or false
  elseif key == "botFill" then room.settings.botFill = value and true or false
  else return false end
  self.defaultSettings = plainCopy(room.settings)
  self:_BroadcastLobby(1)
  self:Changed()
  return true
end

function Session:StartGame()
  local room = self.room
  if not room or room.localPractice or room.status ~= "lobby" or room.hostId ~= self.myId then return false end
  if #room.members > 4 then return false end
  if #room.members < 4 and not (room.settings and room.settings.botFill) then
    self:Notify("need_four", nil); return false
  end
  if not self:InGroup() then self:Notify("need_group", nil); return false end
  if #room.members < 4 then
    -- Fill the empty seats only when the match actually starts. Lobby invitations
    -- keep targeting humans, so friends can still join until the host presses start.
    room.members = fillBotMembers(room.members, true)
  end
  if #room.members ~= 4 then self:Notify("need_four", nil); return false end
  return self:_StartNewGame(self:NewSeed())
end

function Session:_StartNewGame(seed)
  local room = self.room
  if not room then return false end
  local now = self:Now()
  local rules = plainCopy(room.settings)
  rules.startScore = 25000
  rules.discardPause = self:UseDiscardPause(room)
  self.autoSeats = {}
  self.gamePausedAt = nil; self.pauseSerial = 0; self.hostPauseSerial = 0; self.lastGameResumeDelta = nil; self.lastGameClockReset = nil; self.restartClockOnResume = nil
  if room.localPractice then
    for s = 2, 4 do self.autoSeats[s] = true end
  end
  self:_MarkBotSeatsAuto()
  self.game = Game.new(seed, room.members, rules)
  self.gameId = tostring(seed)
  self.seq = 0; self.actionLog = ""
  self.mySeat = self:_SeatOf(self.myId)
  if not room.localPractice then room.epoch = room.epoch + 1 end
  room.status = "playing"; room.joined = true
  self.lastHostSeen = now; self.lastHeartbeatAt = now - NS.HEARTBEAT_INTERVAL + 0.4
  self:PurgeGameTimers()
  self.lastSyncRequest = 0
  self.sync.lastRequest = 0
  if not room.localPractice then
    self:_BroadcastLobby(0)
    self:_SendGroup("S|" .. room.roomId .. "|" .. tostring(room.epoch) .. "|" .. Util.urlEncode(self.myId) .. "|" .. self.gameId .. "|" .. tostring(seed) .. "|" .. Protocol.encodeRules(rules), 0)
  end
  self:_OnHostStateChanged(now)
  self:_SendHeartbeat(now)
  self:Notify("game_started", nil)
  self:Changed()
  return true
end

function Session:RequestRematch()
  local room = self.room
  if not room or room.hostId ~= self.myId then return false end
  if not self.game or self.game.state.phase ~= "gameEnd" then return false end
  return self:_StartNewGame(self:NewSeed())
end

function Session:InviteAgain()
  local room = self.room
  if not room or room.localPractice or room.status ~= "lobby" or room.hostId ~= self.myId then return false end
  self:_BroadcastLobby(0)
  self:_SendHeartbeat(self:Now())
  self:Notify("invite_sent", nil)
  return true
end

function Session:CancelJoin()
  if not self.pendingJoin then return false end
  self.pendingJoin = nil
  local room = self.room
  if room and not room.joined and not room.localPractice and not room.game then
    self:_MoveRoomToInvite(self:Now())
  end
  self:Changed()
  return true
end

function Session:OnGroupChanged()
  local room = self.room
  if not room or room.localPractice then return end
  if not self:InGroup() then
    self:ClearRoomInternal()
    self:Notify("left_group", nil)
    self:Changed()
    return
  end
  if room.hostId == self.myId then
    self.lastAbsentCheck = 0
    self:_CheckAbsentPlayers(self:Now())
    self:Changed()
  end
end

function Session:ReturnToLobby()
  local room = self.room
  if not room or room.hostId ~= self.myId then return false end
  if room.localPractice then return false end
  if not self.game then return false end
  local now = self:Now()
  self.game = nil; self.gameId = nil; self.seq = 0; self.actionLog = ""; self.mySeat = nil
  self.autoSeats = {}
  self.gamePausedAt = nil; self.lastGameResumeDelta = nil; self.lastGameClockReset = nil; self.restartClockOnResume = nil
  self:PurgeGameTimers()
  -- Computer players only live for one match; back in the lobby the room again holds
  -- just the human members, while settings.botFill stays on for the next start.
  local humans = {}
  for i = 1, #room.members do
    if not isBotId(room.members[i]) then humans[#humans + 1] = room.members[i] end
  end
  room.members = humans
  room.epoch = room.epoch + 1
  room.status = "lobby"
  self:_BroadcastLobby(0)
  self:_SendHeartbeat(now)
  self:Changed()
  return true
end

-- =====================================================================
-- Outgoing game actions
-- =====================================================================
function Session:RequestAction(action)
  local room = self.room
  if not room or not self.game then return false, "no game" end
  local seat = self.mySeat
  if not seat then return false, "not seated" end
  local phase = self.game.state.phase
  if phase == "gameEnd" then return false, "game ended" end
  if self.gamePausedAt then return false, "game paused" end
  local allowed = self.game:getActions(seat)
  local okLocal = false
  for i = 1, #allowed do if actionMatches(allowed[i], action) then okLocal = true; break end end
  if not okLocal then return false, "action not available" end
  local now = self:Now()
  if room.localPractice or room.hostId == self.myId then
    return self:_HostApply(seat, action, "local", now)
  end
  local code = Protocol.encodeAction(action)
  if not code then return false, "cannot encode action" end
  self.pendingActionAt = now
  self:_SendGroup("C|" .. room.roomId .. "|" .. tostring(room.epoch) .. "|" .. tostring(self.gameId) .. "|" .. Util.urlEncode(self.myId) .. "|" .. Protocol.seatDigit(seat) .. "|" .. code, 0)
  return true
end

function Session:RequestAdvance()
  local room = self.room
  if not room or not self.game or not self:CanControl() then return false end
  if self.game.state.phase ~= "handEnd" then return false end
  if self.gamePausedAt then return false, "game paused" end
  local seat = self.mySeat or 1
  return self:_HostApply(seat, { type = "advance" }, "host", self:Now())
end

function Session:_HostApply(seat, action, source, now)
  if not self.game then return false, "no game" end
  if self.gamePausedAt then return false, "game paused" end
  local cueBefore = self:_CueSnapshot()
  local ok, err = self.game:apply(seat, action)
  if not ok then return false, err end
  self.seq = self.seq + 1
  self.actionLog = Protocol.appendLog(self.actionLog, seat, action)
  local room = self.room
  if room and not room.localPractice then
    local code = Protocol.encodeAction(action)
    self:_SendGroup("A|" .. room.roomId .. "|" .. tostring(room.epoch) .. "|" .. tostring(self.gameId) .. "|" .. tostring(self.seq) .. "|" .. Protocol.seatDigit(seat) .. "|" .. code, 0)
  end
  self.lastHostSeen = now
  if room and self.game.state.phase == "gameEnd" and room.status ~= "ended" then
    room.status = "ended"
    if not room.localPractice then self:_BroadcastLobby(1) end
  end
  self:_OnHostStateChanged(now)
  self:_EmitCues(cueBefore, seat, action)
  self:Changed()
  return true
end

-- =====================================================================
-- Host scheduling (bots, auto-seats, claim timeout, auto advance)
-- =====================================================================
function Session:_OnHostStateChanged(now)
  if not self.game or not self.room then self:PurgeHostTimers(); return end
  local st = self.game.state
  now = now or self:Now()
  self.forcedTsumogiriRetryAt = nil
  if not self.autoSeats then self.autoSeats = {} end
  local function isAuto(seat) return self.autoSeats[seat] == true end
  local clock = self.thinkClock
  local handKey = tostring(self.gameId or "") .. ":" .. tostring(st.handSerial or 0)
  local active = {}
  if st.phase == "discard" and st.turnSeat then
    local s = st.turnSeat
    -- A forced post-riichi tsumogiri is not a decision: do not open a clock
    -- entry, do not consume the per-hand long pool, and do not show a timer.
    if not isAuto(s) and not self.game:isForcedRiichiTsumogiri(s) then
      local ds = st.discards[s] or {}
      local key = "d:" .. tostring(st.handSerial or 0) .. ":" .. tostring(s) .. ":" .. tostring(#(st.liveWall or {})) .. ":" .. tostring(st.drawnTile or "-") .. ":" .. tostring(#ds)
      active[s] = { key = key, kind = "discard" }
    end
  elseif st.phase == "claim" and st.pending then
    local p = st.pending
    local key = "c:" .. tostring(st.claimSerial) .. ":" .. tostring(p.kind) .. ":" .. tostring(p.from) .. ":" .. tostring(p.tile)
    for i = 1, #(p.waiting or {}) do
      local s = p.waiting[i]
      if not isAuto(s) and not (p.responses and p.responses[s]) then active[s] = { key = key, kind = "claim" } end
    end
  end
  local _, entries = clock:Update(handKey, active, now)
  self.claimDeadlines = {}
  self.turnDeadline = nil
  if st.phase ~= "discardPause" then
    self.discardPauseKey = nil; self.discardPauseAt = nil; self.discardPauseUntil = nil
  end
  if st.phase == "discardPause" and st.discardPause then
    local dp = st.discardPause
    self.pendingKey = nil; self.pendingCreatedAt = nil; self.claimDeadline = nil; self.aiClaimAt = {}
    self.aiDiscardAt = nil; self.autoAdvanceAt = nil; self.handEndKey = nil
    local key = tostring(st.handSerial or 0) .. ":" .. tostring(dp.from) .. ":" .. tostring(dp.tile) .. ":" .. tostring(#(st.discards[dp.from] or {}))
    if key ~= self.discardPauseKey then
      self.discardPauseKey = key
      self.discardPauseAt = now
      self.discardPauseUntil = now + self:DiscardPauseDelay()
    end
  elseif st.phase == "claim" and st.pending then
    local p = st.pending
    local key = tostring(st.claimSerial) .. ":" .. tostring(p.kind) .. ":" .. tostring(p.from) .. ":" .. tostring(p.tile)
    if key ~= self.pendingKey then
      self.pendingKey = key
      self.pendingCreatedAt = now
      self.aiClaimAt = {}
    end
    for i = 1, #p.waiting do
      local s = p.waiting[i]
      if p.responses and p.responses[s] then
        -- already answered: no active clock
      elseif isAuto(s) then
        self.aiClaimAt[s] = self.aiClaimAt[s] or (now + 0.35 + 0.15 * (s - 1))
      else
        self.aiClaimAt[s] = nil
        local e = entries[s]
        if e then self.claimDeadlines[s] = e.deadline end
      end
    end
    local maxD
    for _, d in pairs(self.claimDeadlines) do if not maxD or d > maxD then maxD = d end end
    self.claimDeadline = maxD
    self.aiDiscardAt = nil; self.autoAdvanceAt = nil; self.handEndKey = nil
  elseif st.phase == "discard" then
    self.pendingKey = nil; self.pendingCreatedAt = nil; self.claimDeadline = nil; self.aiClaimAt = {}
    self.autoAdvanceAt = nil; self.handEndKey = nil
    local s = st.turnSeat
    if isAuto(s) then
      self.aiDiscardAt = now + 0.55; self.turnDeadline = nil
    elseif self.game:isForcedRiichiTsumogiri(s) then
      self.aiDiscardAt = nil; self.turnDeadline = nil
    else
      self.aiDiscardAt = nil
      local e = entries[s]
      -- 5 s short each decision + only this hand's remaining long pool.
      self.turnDeadline = e and e.deadline or (now + clock.short + (clock.pools[s] or 0))
    end
  elseif st.phase == "handEnd" then
    self.pendingKey = nil; self.pendingCreatedAt = nil; self.claimDeadline = nil; self.aiClaimAt = {}; self.aiDiscardAt = nil
    local key = tostring(st.handSerial) .. ":" .. tostring(st.handResult and st.handResult.type or "") .. ":" .. tostring(st.honba)
    if key ~= self.handEndKey then
      self.handEndKey = key
      local delay = self.room.localPractice and NS.PRACTICE_AUTO_ADVANCE_DELAY or NS.AUTO_ADVANCE_DELAY
      self.autoAdvanceAt = now + delay
    end
  else
    self.pendingKey = nil; self.pendingCreatedAt = nil; self.claimDeadline = nil; self.aiClaimAt = {}
    self.aiDiscardAt = nil; self.autoAdvanceAt = nil; self.handEndKey = nil
  end
end

-- Timeout discard for a human seat: tsumogiri (the tile just drawn) whenever legal,
-- otherwise the first legal discard. Riichi turns only allow the drawn tile anyway.
function Session:_TimeoutDiscardAction(seat)
  if not self.game then return nil end
  local st = self.game.state
  if st.phase ~= "discard" or st.turnSeat ~= seat then return nil end
  local ok, actions = pcall(self.game.getActions, self.game, seat)
  if not ok or type(actions) ~= "table" then return nil end
  local drawn = st.drawnTile
  -- After riichi the turn deadline auto-plays tsumogiri only. Tsumo (and ankan)
  -- remain manual clicks, so timeout never picks those even when they are legal.
  if (st.riichi[seat] or 0) > 0 then
    if not drawn then return nil end
    for i = 1, #actions do
      local a = actions[i]
      if a.type == "discard" and a.tile == drawn then return a end
    end
    return nil
  end
  local fallback
  for i = 1, #actions do
    local a = actions[i]
    if a.type == "discard" then
      if drawn and a.tile == drawn then return a end
      if not fallback then fallback = a end
    end
  end
  return fallback
end

function Session:_HostTick(now)
  if not self.game or not self.room then return end
  if self.gamePausedAt then return end
  local st = self.game.state
  local function isAuto(seat) return self.autoSeats[seat] == true end
  if st.phase == "discardPause" and st.discardPause then
    if self.discardPauseUntil and now >= self.discardPauseUntil then
      local dp = st.discardPause
      local ok = self:_HostApply(dp.from, { type = "resolve" }, "auto", now)
      if not ok then self.discardPauseUntil = now + 0.5 end
    end
    return
  end
  if st.phase == "claim" and st.pending then
    local p = st.pending
    for i = 1, #p.waiting do
      local s = p.waiting[i]
      if not p.responses[s] and isAuto(s) and now >= (self.aiClaimAt[s] or 0) then
        local act = AI.chooseAction(self.game, s) or { type = "pass" }
        local ok = self:_HostApply(s, act, "ai", now)
        if not ok then self:_HostApply(s, { type = "pass" }, "ai", now) end
        return
      end
    end
    if st.phase == "claim" and st.pending == p then
      for i = 1, #p.waiting do
        local s = p.waiting[i]
        if not p.responses[s] then
          local deadline = self.claimDeadlines and self.claimDeadlines[s]
          if deadline and now >= deadline then
            self:_HostApply(s, { type = "pass" }, "timeout", now)
            return
          end
        end
      end
    end
  elseif st.phase == "discard" then
    local s = st.turnSeat
    if isAuto(s) and self.aiDiscardAt and now >= self.aiDiscardAt then
      local act = AI.chooseAction(self.game, s)
      if act then
        local ok = self:_HostApply(s, act, "ai", now)
        if not ok then self.aiDiscardAt = now + 0.5 end
      else
        self.aiDiscardAt = now + 0.5
      end
    elseif self.game:isForcedRiichiTsumogiri(s) then
      if not self.forcedTsumogiriRetryAt or now >= self.forcedTsumogiriRetryAt then
        local act = self:_TimeoutDiscardAction(s)
        local ok = act and self:_HostApply(s, act, "auto", now) or false
        if not ok then self.forcedTsumogiriRetryAt = now + 0.5 end
      end
    elseif self.turnDeadline and now >= self.turnDeadline then
      local act = self:_TimeoutDiscardAction(s)
      local ok = act and self:_HostApply(s, act, "timeout", now) or false
      if not ok then self.turnDeadline = now + 0.5 end
    end
  elseif st.phase == "handEnd" then
    if self.autoAdvanceAt and now >= self.autoAdvanceAt then
      local seat = self.mySeat or 1
      self:_HostApply(seat, { type = "advance" }, "auto", now)
    end
  end
end

function Session:_CheckAbsentPlayers(now)
  local room = self.room
  if not room or room.localPractice or room.hostId ~= self.myId then return end
  if self.gamePausedAt then return end
  if now - (self.lastAbsentCheck or 0) < 2.5 then return end
  self.lastAbsentCheck = now
  local groupSet = self:GetGroupSet()
  if room.status == "lobby" then
    local kept, changed = {}, false
    for i = 1, #room.members do
      local id = room.members[i]
      if id == self.myId or groupSet[id] or isBotId(id) then kept[#kept + 1] = id else changed = true end
    end
    if changed then
      room.members = kept
      self:_BroadcastLobby(0)
      self:Changed()
    end
    return
  end
  local changed = false
  for s = 1, #room.members do
    local id = room.members[s]
    if id ~= self.myId and not isBotId(id) and not groupSet[id] and not self.autoSeats[s] then
      self.autoSeats[s] = true
      changed = true
      self:Notify("player_auto", self:GetDisplayName(id))
    end
  end
  if changed then
    self:_OnHostStateChanged(now)
    self:Changed()
  end
end

-- =====================================================================
-- Host outgoing snapshots
-- =====================================================================
function Session:_LobbyMessage()
  local room = self.room
  return "L|" .. room.roomId .. "|" .. tostring(room.epoch) .. "|" .. Util.urlEncode(room.hostId) .. "|" .. room.status .. "|" .. Protocol.encodeIds(room.members, ",") .. "|" .. Protocol.encodeRules(room.settings)
end

function Session:_BroadcastLobby(priority)
  if not self.room or self.room.localPractice then return end
  self:_SendGroup(self:_LobbyMessage(), priority or 0)
end

function Session:_SendHeartbeat(now)
  local room = self.room
  if not room or room.localPractice or room.hostId ~= self.myId then return end
  self.lastHeartbeatAt = now
  self:_SendGroup("H|" .. room.roomId .. "|" .. tostring(room.epoch) .. "|" .. Util.urlEncode(self.myId) .. "|" .. room.status .. "|" .. tostring(self.gameId or "-") .. "|" .. tostring(self.game and self.seq or 0) .. "|" .. (self.gamePausedAt and "1" or "0") .. "|" .. tostring(self.pauseSerial or 0), 1)
end

function Session:_SendSync(targetId, now)
  local room = self.room
  if not room or not self.game then return end
  local payload = Protocol.encodeSync(self.gameId, self.game.state.seed, self.game.state.rules, self.seq, self.actionLog)
  local encTarget = Util.urlEncode(targetId)
  local syncId = Util.base36((self.syncCounter or 0) + 1) .. Util.base36(math.floor(now * 10) % 1296)
  self.syncCounter = (self.syncCounter or 0) + 1
  local overhead = 2 + #room.roomId + 1 + #encTarget + 1 + #syncId + 1 + 3 + 1 + 3 + 1
  local dataMax = Protocol.MAX_PAYLOAD - overhead
  if dataMax > 200 then dataMax = 200 end
  if dataMax < 60 then dataMax = 60 end
  local chunks = Protocol.chunks(payload, dataMax)
  for i = 1, #chunks do
    self:_SendGroup("Y|" .. room.roomId .. "|" .. encTarget .. "|" .. tostring(room.epoch) .. "|" .. syncId .. "|" .. tostring(self.gameId) .. "|" .. tostring(i) .. "|" .. tostring(#chunks) .. "|" .. chunks[i], 2)
  end
end

function Session:RequestSync(now, force)
  local room = self.room
  if not room or room.localPractice or room.hostId == self.myId then return end
  if not self.comm then return end
  now = now or self:Now()
  if now < (self.sync.inProgressUntil or 0) then return end
  if not force and now - self.sync.lastRequest < 2.0 then return end
  self.sync.lastRequest = now
  self:_SendGroup("Z|" .. room.roomId .. "|" .. Util.urlEncode(self.myId) .. "|" .. tostring(self.gameId or "-") .. "|" .. tostring(self.seq or 0), 0)
end

-- =====================================================================
-- Incoming packets
-- =====================================================================
function Session:OnPacket(text, channel, sender)
  if type(text) ~= "string" or text == "" then return end
  local code, rest = takeField(text)
  local now = self:Now()
  if code == "L" then self:_OnLobby(rest, now, channel, sender)
  elseif code == "S" then self:_OnStart(rest, now)
  elseif code == "A" then self:_OnAction(rest, now)
  elseif code == "C" then self:_OnClientAction(rest, now)
  elseif code == "H" then self:_OnHeartbeat(rest, now)
  elseif code == "P" then self:_OnPause(rest, now, sender)
  elseif code == "J" then self:_OnJoin(rest, now)
  elseif code == "Q" then self:_OnLeaveNotice(rest, now)
  elseif code == "Z" then self:_OnSyncRequest(rest, now)
  elseif code == "Y" then self:_OnSyncChunk(rest, now)
  elseif code == "G" then self:_OnTakeoverNotice(rest, now)
  elseif code == "X" then self:_OnCloseNotice(rest, now)
  elseif code == "R" then self:_OnRejectNotice(rest, now)
  end
end

function Session:_MoveRoomToInvite(now)
  local room = self.room
  if not room or room.joined or room.localPractice or room.game then return end
  self.invite = {
    roomId = room.roomId, hostId = room.hostId, epoch = room.epoch, members = plainCopy(room.members),
    settings = plainCopy(room.settings), status = room.status, at = now, lastSeen = self.lastHostSeen or now,
  }
  self:ClearRoomInternal()
end

function Session:_OnLobby(rest, now)
  if self:IsLocalPractice() then return end
  local f = Util.split(rest, "|")
  if #f < 6 then return end
  local roomId, epoch, hostId, status, membersCsv = f[1], tonumber(f[2]), Util.urlDecode(f[3]), f[4], f[5]
  local settings = Protocol.decodeLobbySettings(f[6])
  local members = Protocol.decodeIds(membersCsv)
  if not epoch or not hostId or not settings then return end
  if status ~= "lobby" and status ~= "playing" and status ~= "ended" then return end
  if status ~= "lobby" and settings.botFill and #members < 4 then members = fillBotMembers(members, true) end
  if #members > 4 then return end
  local room = self.room
  if room and room.roomId == roomId then
    if epoch < room.epoch then return end
    if epoch == room.epoch and hostId ~= room.hostId then return end
    local hostChanged = (epoch > room.epoch) or (hostId ~= room.hostId)
    if hostChanged and room.hostId == self.myId then self:PurgeHostTimers() end
    room.epoch = epoch; room.hostId = hostId; room.members = members; room.settings = settings; room.status = status
    if status == "lobby" then self.gamePausedAt = nil; self.lastGameResumeDelta = nil; self.lastGameClockReset = nil; self.restartClockOnResume = nil end
    room.joined = self:Contains(members, self.myId)
    self.lastHostSeen = now
    if status == "lobby" then
      if not room.joined then
        self.invite = { roomId = roomId, hostId = hostId, epoch = epoch, members = plainCopy(members), settings = plainCopy(settings), status = status, at = now, lastSeen = now }
        self:ClearRoomInternal()
        self:Changed()
        return
      end
      if self.game then
        self.game = nil; self.gameId = nil; self.seq = 0; self.actionLog = ""; self.mySeat = nil; self.autoSeats = {}
        self:PurgeGameTimers()
      end
      self.pendingJoin = nil; self.invite = nil
      self:Changed()
      return
    end
    self.pendingJoin = nil; self.invite = nil
    self.mySeat = self:Contains(members, self.myId) and self:_SeatOf(self.myId) or nil
    -- Joined players receive the new game via S/Y; only spectators need to pull state.
    if (not self.game or self.gameId == nil) and not room.joined then self:RequestSync(now) end
    self:Changed()
    return
  end
  -- pending join -> active lobby
  if self.pendingJoin and self.pendingJoin == roomId then
    if self:Contains(members, self.myId) then
      self.room = { roomId = roomId, hostId = hostId, epoch = epoch, members = plainCopy(members), settings = plainCopy(settings), status = status, joined = true, localPractice = false, at = now }
      self.pendingJoin = nil; self.invite = nil; self.lastHostSeen = now
      self.mySeat = self:_SeatOf(self.myId)
      if status == "lobby" then
        self.game = nil; self.gameId = nil; self.seq = 0; self.actionLog = ""; self.mySeat = nil
        self:PurgeGameTimers()
      end
      -- if the room already moved to playing, state arrives through S or Y
      self:Notify("joined", self:GetDisplayName(hostId))
      self:Changed()
    else
      self.invite = { roomId = roomId, hostId = hostId, epoch = epoch, members = plainCopy(members), settings = plainCopy(settings), status = status, at = now, lastSeen = now }
    end
    return
  end
  if self.invite and self.invite.roomId == roomId then
    if epoch < self.invite.epoch then return end
    self.invite = { roomId = roomId, hostId = hostId, epoch = epoch, members = plainCopy(members), settings = plainCopy(settings), status = status, at = now, lastSeen = now }
    self:Changed()
    return
  end
  if self.room then return end -- already busy with another room
  if self:Contains(members, self.myId) then
    self.room = { roomId = roomId, hostId = hostId, epoch = epoch, members = plainCopy(members), settings = plainCopy(settings), status = status, joined = true, localPractice = false, at = now }
    self.lastHostSeen = now; self.invite = nil; self.pendingJoin = nil
    self.mySeat = self:_SeatOf(self.myId)
    if status == "lobby" then
      self.game = nil; self.gameId = nil; self.seq = 0; self.actionLog = ""; self.mySeat = nil
      self:PurgeGameTimers()
    end
    self:Changed()
    return
  end
  if status == "lobby" then
    self.invite = { roomId = roomId, hostId = hostId, epoch = epoch, members = plainCopy(members), settings = plainCopy(settings), status = status, at = now, lastSeen = now }
    self:Notify("invite", self:GetDisplayName(hostId))
    self:Changed()
  end
end

function Session:_OnStart(rest, now)
  local room = self.room
  if not room or room.localPractice then return end
  local f = Util.split(rest, "|")
  if #f < 6 then return end
  if f[1] ~= room.roomId then return end
  local epoch, hostId, gameId, seed = tonumber(f[2]), Util.urlDecode(f[3]), f[4], tonumber(f[5])
  local rules = Protocol.decodeRules(f[6])
  if not epoch or not hostId or not gameId or not seed or not rules then return end
  rules.discardPause = self:UseDiscardPause(room)
  -- The host already owns this start; an echo of its own S packet must not reset
  -- the freshly marked bot autoSeats or rebuild the game from scratch.
  if hostId == self.myId then return end
  if epoch < room.epoch then return end
  if epoch == room.epoch and hostId ~= room.hostId then return end
  if epoch > room.epoch or (hostId ~= room.hostId) then
    local oldHost = room.hostId
    room.epoch = epoch; room.hostId = hostId
    if oldHost == self.myId then self:PurgeHostTimers() end
  end
  self.lastHostSeen = now
  room.status = "playing"
  room.joined = self:Contains(room.members, self.myId)
  self.pendingJoin = nil; self.invite = nil
  if #room.members < 4 and rules.botFill then room.members = fillBotMembers(room.members, true) end
  if #room.members ~= 4 then
    self:RequestSync(now, true)
    return
  end
  self.game = Game.new(seed, room.members, rules)
  self.gameId = tostring(gameId); self.seq = 0; self.actionLog = ""
  self.mySeat = self:Contains(room.members, self.myId) and self:_SeatOf(self.myId) or nil
  self.autoSeats = {}
  self.gamePausedAt = nil; self.pauseSerial = 0; self.hostPauseSerial = 0; self.lastGameResumeDelta = nil; self.lastGameClockReset = nil; self.restartClockOnResume = nil
  self:PurgeGameTimers()
  self.sync.lastRequest = 0
  self:Changed()
end

function Session:_OnAction(rest, now)
  local room = self.room
  if not room or room.localPractice then return end
  local f = Util.split(rest, "|")
  if #f < 6 or f[1] ~= room.roomId then return end
  local epoch = tonumber(f[2])
  if not epoch or epoch ~= room.epoch then return end
  if room.hostId == self.myId then return end
  local gameId, seq, seat = f[3], tonumber(f[4]), Protocol.seatFromDigit(f[5])
  local action = Protocol.decodeAction(f[6])
  if not seq or not seat or not action then return end
  if not self.game or self.gameId ~= gameId then self:RequestSync(now); return end
  if seq <= self.seq then return end
  if seq > self.seq + 1 then self:RequestSync(now); return end
  local cueBefore = self:_CueSnapshot()
  local ok = self.game:apply(seat, action)
  if not ok then self:RequestSync(now); return end
  self.seq = seq
  self.actionLog = Protocol.appendLog(self.actionLog, seat, action)
  self.lastHostSeen = now
  if self.game.state.phase == "gameEnd" then room.status = "ended" end
  self:_EmitCues(cueBefore, seat, action)
  self:Changed()
end

function Session:_OnClientAction(rest, now)
  local room = self.room
  if not room or room.localPractice or room.hostId ~= self.myId or not self.game then return end
  if self.gamePausedAt then return end
  local f = Util.split(rest, "|")
  if #f < 6 or f[1] ~= room.roomId then return end
  if tonumber(f[2]) ~= room.epoch or f[3] ~= self.gameId then return end
  local id = Util.urlDecode(f[4]); local seat = Protocol.seatFromDigit(f[5]); local action = Protocol.decodeAction(f[6])
  if not id or not seat or not action then return end
  if room.members[seat] ~= id then return end
  if isBotId(id) then return end
  if self.autoSeats[seat] then
    self.autoSeats[seat] = nil
    self:Notify("player_back", self:GetDisplayName(id))
  end
  self:_HostApply(seat, action, "remote", now)
end

function Session:_OnHeartbeat(rest, now)
  local f = Util.split(rest, "|")
  if #f < 6 then return end
  local roomId, epoch, hostId = f[1], tonumber(f[2]), Util.urlDecode(f[3])
  local status, gameId, seq = f[4], f[5], tonumber(f[6]) or 0
  if not epoch or not hostId then return end
  if self.invite and self.invite.roomId == roomId and not self.room then
    self.invite.lastSeen = now
    if epoch >= self.invite.epoch then
      if epoch > self.invite.epoch or hostId == self.invite.hostId then
        self.invite.epoch = epoch; self.invite.hostId = hostId
      end
      if status == "playing" or status == "ended" then self.invite.status = status end
    end
    return
  end
  local room = self.room
  if not room or room.localPractice or room.roomId ~= roomId then return end
  if epoch < room.epoch then return end
  if epoch == room.epoch and hostId ~= room.hostId then return end
  if epoch > room.epoch then
    if room.hostId == self.myId then self:PurgeHostTimers() end
    room.epoch = epoch; room.hostId = hostId
  end
  self.lastHostSeen = now
  local hs = (status == "lobby" and "lobby") or (status == "ended" and "ended") or "playing"
  if hs == "lobby" then
    self.gamePausedAt = nil; self.lastGameResumeDelta = nil; self.lastGameClockReset = nil; self.restartClockOnResume = nil
    if room.status ~= "lobby" then
      room.status = "lobby"; self.game = nil; self.gameId = nil; self.seq = 0; self.actionLog = ""; self.mySeat = nil; self.autoSeats = {}
      self:PurgeGameTimers(); self:Changed()
    end
    return
  end
  room.status = hs
  -- Heartbeat also carries the host pause flag + pause serial so late joiners,
  -- or clients that missed P, converge on the global pause state.
  if f[7] ~= nil and not self:IsHost() then
    self:_ApplyHostPauseState(f[7] == "1", tonumber(f[8]) or 0, nil, now)
  end
  if not self.game or gameId ~= tostring(self.gameId) or seq > self.seq then
    if now >= (self.sync.inProgressUntil or 0) then self:RequestSync(now) end
  end
end

function Session:_OnJoin(rest, now)
  local room = self.room
  if not room or room.localPractice or room.hostId ~= self.myId then return end
  local f = Util.split(rest, "|")
  if #f < 2 or f[1] ~= room.roomId then return end
  local id = Util.urlDecode(f[2])
  if not id or id == "" or isBotId(id) then return end
  local enc = Util.urlEncode(id)
  local function reject(code) self:_SendGroup("R|" .. room.roomId .. "|" .. enc .. "|" .. code, 1) end
  if room.status ~= "lobby" then reject(room.status == "playing" and "playing" or "ended"); return end
  if self:Contains(room.members, id) then self:_BroadcastLobby(1); return end
  if #room.members >= 4 then reject("full"); return end
  local groupSet = self:GetGroupSet()
  if not groupSet[id] and id ~= self.myId then reject("not_in_group"); return end
  room.members[#room.members + 1] = id
  self:_BroadcastLobby(0)
  self:Notify("player_joined", self:GetDisplayName(id))
  self:Changed()
end

-- Host-authoritative global pause packet: P|roomId|epoch|gameId|paused(1/0)|serial[|elapsed]
function Session:_OnPause(rest, now, sender)
  local room = self.room
  if not room or room.localPractice then return end
  if room.hostId == self.myId then return end
  if sender ~= nil and sender ~= room.hostId then return end
  local f = Util.split(rest, "|")
  if #f < 5 or f[1] ~= room.roomId then return end
  local epoch = tonumber(f[2])
  if not epoch or epoch ~= room.epoch then return end
  if f[3] ~= tostring(self.gameId) then return end
  local paused = f[4] == "1"
  local serial = tonumber(f[5]) or 0
  local elapsed = tonumber(f[6])
  local resetClock = f[7] == "reset"
  self.lastHostSeen = now
  self:_ApplyHostPauseState(paused, serial, elapsed, now, resetClock)
end

function Session:_OnLeaveNotice(rest, now)
  local room = self.room
  if not room or room.localPractice then return end
  local f = Util.split(rest, "|")
  -- Q|roomId|epoch|identity
  if #f < 3 or f[1] ~= room.roomId then return end
  local id = Util.urlDecode(f[3])
  if not id then return end
  if room.hostId ~= self.myId then return end
  if room.status == "lobby" then
    local found
    for i = 1, #room.members do if room.members[i] == id then found = i; break end end
    if found then
      table.remove(room.members, found)
      self:_BroadcastLobby(0)
      self:Notify("player_left", self:GetDisplayName(id))
      self:Changed()
    end
  else
    local seat = self:_SeatOf(id)
    if seat and not self.autoSeats[seat] then
      self.autoSeats[seat] = true
      self:_OnHostStateChanged(now)
      self:Notify("player_auto", self:GetDisplayName(id))
      self:Changed()
    end
  end
end

function Session:_OnSyncRequest(rest, now)
  local room = self.room
  if not room or room.localPractice or room.hostId ~= self.myId then return end
  local f = Util.split(rest, "|")
  if #f < 4 or f[1] ~= room.roomId then return end
  local id = Util.urlDecode(f[2])
  if not id then return end
  local groupSet = self:GetGroupSet()
  if not groupSet[id] and id ~= self.myId then return end
  if room.status == "lobby" then
    self:_BroadcastLobby(0)
    return
  end
  if not self.game then
    self:_BroadcastLobby(1)
    return
  end
  local seat = self:_SeatOf(id)
  if seat and self.autoSeats[seat] then
    self.autoSeats[seat] = nil
    if not self.gamePausedAt then self:_OnHostStateChanged(now) end
    self:Notify("player_back", self:GetDisplayName(id))
  end
  self:_BroadcastLobby(0)
  self:_SendSync(id, now)
  self:_SendHeartbeat(now)
  self:Changed()
end

function Session:_OnSyncChunk(rest, now)
  local room = self.room
  if not room or room.localPractice then return end
  local roomId, toEnc, epochS, syncId, syncGameId, idxS, totalS, data = rest:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|(.*)$")
  if not roomId or roomId ~= room.roomId then return end
  if Util.urlDecode(toEnc) ~= self.myId then return end
  if tonumber(epochS) ~= room.epoch then return end
  if self.gameId ~= nil and syncGameId ~= self.gameId then return end
  local idx, total = tonumber(idxS), tonumber(totalS)
  if not idx or not total or total < 1 or total > 200 or idx < 1 or idx > total then return end
  if syncId == nil or syncId == "" then return end
  local key = roomId .. "|" .. syncId
  local entry = self.sync.incoming[key]
  if not entry then
    entry = { total = total, got = 0, chunks = {} }
    self.sync.incoming[key] = entry
  end
  if entry.total ~= total then entry = { total = total, got = 0, chunks = {} }; self.sync.incoming[key] = entry end
  if entry.chunks[idx] == nil then
    entry.chunks[idx] = data or ""
    entry.got = entry.got + 1
  end
  self.sync.inProgressUntil = now + 25
  if entry.got < entry.total then return end
  local pieces = {}
  for i = 1, entry.total do pieces[i] = entry.chunks[i] or "" end
  self.sync.incoming[key] = nil
  local payload = table.concat(pieces)
  local ok = self:_ApplySyncPayload(payload, now)
  if ok then
    self.sync.inProgressUntil = 0
    self:Notify("sync_done", nil)
    self:Changed()
  else
    self.sync.inProgressUntil = 0
    self.sync.lastRequest = 0
    self:RequestSync(now, true)
  end
end

function Session:_ApplySyncPayload(payload, now)
  local room = self.room
  if not room then return false end
  local parsed = Protocol.decodeSync(payload)
  if not parsed then return false end
  if #room.members < 4 and parsed.rules and parsed.rules.botFill then room.members = fillBotMembers(room.members, true) end
  if #room.members ~= 4 then return false end
  local items, err = Protocol.decodeLog(parsed.log)
  if not items then return false end
  local gameRules = plainCopy(parsed.rules)
  gameRules.discardPause = self:UseDiscardPause(room)
  local game = Game.new(parsed.seed, room.members, gameRules)
  for i = 1, #items do
    local ok = game:apply(items[i].seat, items[i].action)
    if not ok then return false end
  end
  if #items ~= parsed.seq then return false, "seq mismatch" end
  self.game = game
  self.gameId = parsed.gameId
  self.seq = parsed.seq
  self.actionLog = parsed.log
  self.mySeat = self:Contains(room.members, self.myId) and self:_SeatOf(self.myId) or nil
  self.autoSeats = {}
  room.settings = plainCopy(parsed.rules)
  room.status = (game.state.phase == "gameEnd") and "ended" or "playing"
  room.joined = self:Contains(room.members, self.myId)
  self.lastHostSeen = now
  self:PurgeGameTimers()
  return true
end

function Session:_OnTakeoverNotice(rest, now)
  local room = self.room
  if not room or room.localPractice then return end
  local f = Util.split(rest, "|")
  if #f < 3 or f[1] ~= room.roomId then return end
  local epoch, newHost = tonumber(f[2]), Util.urlDecode(f[3])
  if not epoch or not newHost or epoch <= room.epoch then return end
  local oldHost = room.hostId
  room.epoch = epoch; room.hostId = newHost
  self.lastHostSeen = now
  if oldHost == self.myId then self:PurgeHostTimers() end
  self:Changed()
end

function Session:_OnCloseNotice(rest, now)
  local f = Util.split(rest, "|")
  if #f < 3 then return end
  local roomId, epoch = f[1], tonumber(f[2])
  if self.room and self.room.roomId == roomId and (not epoch or epoch >= self.room.epoch) then
    self:ClearRoomInternal()
    if self.invite and self.invite.roomId == roomId then self.invite = nil end
    self:Notify("room_closed", nil)
    self:Changed()
  elseif self.invite and self.invite.roomId == roomId then
    self.invite = nil; self:Changed()
  end
end

function Session:_OnRejectNotice(rest, now)
  local f = Util.split(rest, "|")
  if #f < 3 then return end
  local roomId, id, code = f[1], Util.urlDecode(f[2]), f[3]
  if id ~= self.myId then return end
  if self.pendingJoin == roomId then
    self.pendingJoin = nil
    if self.room and self.room.roomId == roomId and not self.room.joined then self:_MoveRoomToInvite(now) end
    self.lastJoinReject = code or "full"
    self:Notify("join_denied", code)
    self:Changed()
  end
end

-- =====================================================================
-- Takeover when the host goes away
-- =====================================================================
function Session:_AttemptTakeover(now)
  local room = self.room
  if not room or room.localPractice or room.hostId == self.myId then return end
  if now - self.lastHostSeen <= NS.HOST_TIMEOUT then return end
  local groupSet = self:GetGroupSet()
  if not groupSet[self.myId] then
    self:ClearRoomInternal(); self:Notify("left_group", nil); self:Changed(); return
  end
  local candidate
  for i = 1, #room.members do
    local id = room.members[i]
    if groupSet[id] then candidate = id; break end
  end
  if candidate ~= self.myId then return end
  local oldHost = room.hostId
  if room.status == "playing" or room.status == "ended" then
    if not self.game then
      -- We never received the game state; the table cannot be recovered from this client.
      self:ClearRoomInternal(); self:Notify("host_lost", nil); self:Changed(); return
    end
    room.hostId = self.myId
    room.epoch = room.epoch + 1
    room.joined = true
    self.mySeat = self:_SeatOf(self.myId)
    self.lastHostSeen = now; self.lastHeartbeatAt = now
    local oldSeat = self:_SeatOf(oldHost)
    if oldSeat and oldSeat ~= self.mySeat then self.autoSeats[oldSeat] = true end
    self:_MarkBotSeatsAuto()
    self.lastAbsentCheck = 0
    local wasPaused = self.gamePausedAt ~= nil
    self.pauseSerial = self.hostPauseSerial or self.pauseSerial or 0
    self.hostPauseSerial = self.pauseSerial
    self:PurgeHostTimers()
    -- A promoted host cannot know earlier clients' per-hand long usage; restart the
    -- long pool for this hand so the new scheduler never shortens decisions unfairly.
    self.thinkClock = ThinkClock.new(NS.SHORT_THINK_TIME, NS.LONG_THINK_TIME)
    if wasPaused then
      -- Keep the game frozen, but rebuild the active decision timers at this
      -- takeover instant. On resume the host sends elapsed-since-takeover plus
      -- a reset flag, so every client restarts its displayed clock in step.
      self.gamePausedAt = now
      self.restartClockOnResume = true
    end
    self.sync.inProgressUntil = 0
    self:_SendGroup("G|" .. room.roomId .. "|" .. tostring(room.epoch) .. "|" .. Util.urlEncode(self.myId), 0)
    self:_BroadcastLobby(0)
    self:_SendHeartbeat(now)
    self:_OnHostStateChanged(now)
    self:Notify("host_takeover", self:GetDisplayName(oldHost))
    self:Changed()
  elseif room.status == "lobby" then
    self.gamePausedAt = nil; self.lastGameResumeDelta = nil; self.lastGameClockReset = nil; self.restartClockOnResume = nil
    local kept = {}
    for i = 1, #room.members do
      local id = room.members[i]
      if id ~= oldHost and groupSet[id] then kept[#kept + 1] = id end
    end
    if #kept == 0 then return end
    room.members = kept
    room.hostId = self.myId
    room.epoch = room.epoch + 1
    room.joined = true
    self.mySeat = nil
    self.lastHostSeen = now; self.lastHeartbeatAt = now; self.lastAbsentCheck = 0
    self.game = nil; self.gameId = nil; self.seq = 0; self.actionLog = ""
    self:_SendGroup("G|" .. room.roomId .. "|" .. tostring(room.epoch) .. "|" .. Util.urlEncode(self.myId), 0)
    self:_BroadcastLobby(0)
    self:_SendHeartbeat(now)
    self:Notify("host_takeover", self:GetDisplayName(oldHost))
    self:Changed()
  end
end

-- =====================================================================
-- Tick: heartbeats, timers, takeover, sync retries, invite expiry
-- =====================================================================
function Session:OnTick(now)
  now = now or self:Now()
  -- Local-practice pause: no timers, bots or auto-advance run while hidden.
  if self.practicePausedAt then return end
  local room = self.room
  if not room then
    if self.invite and now - (self.invite.lastSeen or self.invite.at or now) > 15 then
      self.invite = nil
      self:Changed()
    end
    return
  end
  if room.localPractice then
    self:_HostTick(now)
    return
  end
  if room.hostId == self.myId then
    if now - self.lastHeartbeatAt >= NS.HEARTBEAT_INTERVAL then self:_SendHeartbeat(now) end
    if not self.gamePausedAt then
      self:_CheckAbsentPlayers(now)
      self:_HostTick(now)
    end
    return
  end
  -- non-host
  if now < (self.sync.inProgressUntil or 0) and now > (self.sync.inProgressUntil or 0) - 25 then
    -- receiving chunks; do not request again
  elseif (not self.game or room.status == "playing" or room.status == "ended") and now - self.lastHostSeen <= NS.HOST_TIMEOUT then
    if not self.game and room.status ~= "lobby" then self:RequestSync(now) end
  end
  if now - self.lastHostSeen > NS.HOST_TIMEOUT then
    if now - (self.lastTakeoverAttempt or 0) > 1.0 then
      self.lastTakeoverAttempt = now
      self:_AttemptTakeover(now)
    end
  end
end

return Session
