-- Riichi Table - throttled AddOn-message transport with fragmentation and quiet handling
local addonName, NS = ...
local Util, Protocol = NS.Util, NS.Protocol
local Comm = {}
Comm.__index = Comm
NS.Comm = Comm

local function clockNow()
  if type(GetTime) == "function" then return GetTime() end
  return os.clock()
end

local function resolveResult(res)
  local enum = _G.Enum and _G.Enum.SendAddonMessageResult
  if enum then
    if res == enum.Success or res == 0 then return "ok" end
    if res == enum.AddonMessageThrottle or res == enum.ChannelThrottle then return "throttle" end
    if res == enum.NotInGroup then return "not_in_group" end
    if res == enum.AddonMessageLockdown then return "lockdown" end
    if res == enum.ChannelThrottle then return "throttle" end
    return "error"
  end
  if res == true or res == nil or res == 0 then return "ok" end
  if res == false then return "error" end
  if res == 3 or res == 8 then return "throttle" end
  if res == 5 then return "not_in_group" end
  return "error"
end

-- Default raw sender talking to the WoW client. Returns "ok" | "throttle" | "not_in_group" | "lockdown" | "error".
local function wowSendRaw(channel, target, text)
  local prefix = NS.PROTOCOL_PREFIX
  local ok, res
  local ch = "PARTY"
  if channel ~= "WHISPER" then
    if type(IsInRaid) == "function" and IsInRaid() then ch = "RAID"; channel = "GROUP" else ch = "PARTY"; channel = "GROUP" end
  end
  if type(C_ChatInfo) == "table" and type(C_ChatInfo.SendAddonMessage) == "function" then
    if channel == "WHISPER" then ok, res = pcall(C_ChatInfo.SendAddonMessage, prefix, text, "WHISPER", target)
    else ok, res = pcall(C_ChatInfo.SendAddonMessage, prefix, text, ch) end
  elseif type(SendAddonMessage) == "function" then
    if channel == "WHISPER" then ok, res = pcall(SendAddonMessage, prefix, text, "WHISPER", target)
    else ok, res = pcall(SendAddonMessage, prefix, text, ch) end
  else
    return "error"
  end
  if not ok then return "error" end
  return resolveResult(res)
end

function Comm.new(opts)
  opts = opts or {}
  local self = setmetatable({}, Comm)
  self.clock = opts.clock or clockNow
  self.sendRaw = opts.sendRaw or wowSendRaw
  self.onPacket = opts.onPacket
  self.onError = opts.onError
  self.capacity = opts.capacity or 8
  self.refillRate = opts.refillRate or 1.0
  self.tokens = self.capacity
  self.lastRefill = self.clock()
  self.queue = {}
  self.seq = 0
  self.frameSeq = 0
  self.reassembler = Protocol.newReassembler(self.clock)
  self.salt = opts.salt or Util.base36(math.floor(self.clock() * 1000) % 46656)
  self.lastError = nil
  self.blocked = false
  self.sent = 0
  self.dropped = 0
  return self
end

function Comm:nextPktId()
  self.frameSeq = self.frameSeq + 1
  return Util.base36(self.frameSeq) .. self.salt
end

function Comm:_enqueue(channel, target, text, priority)
  priority = priority or 0
  local frames = Protocol.fragment(text, self:nextPktId())
  for i = 1, #frames do
    self.seq = self.seq + 1
    self.queue[#self.queue + 1] = {
      channel = channel, target = target, text = frames[i], priority = priority,
      seq = self.seq, notBefore = 0,
    }
  end
end

function Comm:sendGroup(text, priority)
  self:_enqueue("GROUP", nil, text, priority or 0)
end

function Comm:sendWhisper(targetName, text, priority)
  if targetName == nil or targetName == "" then return end
  self:_enqueue("WHISPER", targetName, text, priority or 0)
end

function Comm:_refill(now)
  if now > self.lastRefill then
    self.tokens = math.min(self.capacity, self.tokens + (now - self.lastRefill) * self.refillRate)
    self.lastRefill = now
  end
end

function Comm:_pick(now)
  local bestIdx, best = nil, nil
  for i = 1, #self.queue do
    local item = self.queue[i]
    if item.notBefore <= now then
      if not best or item.priority < best.priority or (item.priority == best.priority and item.seq < best.seq) then
        best, bestIdx = item, i
      end
    end
  end
  return bestIdx, best
end

function Comm:_fail(kind, item)
  self.lastError = kind
  if kind == "not_in_group" or kind == "lockdown" or kind == "error" then self.blocked = true else self.blocked = false end
  if self.onError then self.onError(kind, item and item.text or nil) end
end

function Comm:OnUpdate(now)
  now = now or self.clock()
  self:_refill(now)
  while self.tokens >= 1 and #self.queue > 0 do
    local idx, item = self:_pick(now)
    if not idx then break end
    self.tokens = self.tokens - 1
    local result = self.sendRaw(item.channel, item.target, item.text)
    if result == "ok" then
      table.remove(self.queue, idx)
      self.sent = self.sent + 1
      self.blocked = false
    elseif result == "throttle" then
      self.tokens = math.min(self.capacity, self.tokens + 1)
      item.notBefore = now + 1.0
      self:_fail("throttle", item)
      break
    else
      table.remove(self.queue, idx)
      self.dropped = self.dropped + 1
      self:_fail(result, item)
      break
    end
    now = self.clock()
    self:_refill(now)
  end
end

-- Called by the UI event frame for CHAT_MSG_ADDON after prefix filtering.
function Comm:OnAddonMessage(text, channel, sender)
  if type(text) ~= "string" then return end
  local now = self.clock()
  local full = self.reassembler:feed(text, channel, sender, now)
  if not full then return end
  if self.onPacket then self.onPacket(full, channel, sender) end
end

function Comm:GetQueueLength() return #self.queue end

return Comm
