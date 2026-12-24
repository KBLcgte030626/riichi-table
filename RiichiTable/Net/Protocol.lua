-- Riichi Table - wire protocol helpers: actions, logs, fragmentation, rules (pure Lua)
local addonName, NS = ...
local Util = NS.Util
local Protocol = {}
NS.Protocol = Protocol

Protocol.MAX_PAYLOAD = 240
Protocol.FRAG_DATA = 198
Protocol.FRAG_TTL = 20

local VALUE_ACTIONS = { d = { "discard", 0, 135 }, r = { "riichi", 0, 135 }, k = { "kakan", 0, 135 },
  a = { "ankan", 1, 34 }, c = { "chi", 1, 7 } }
local SINGLE_ACTIONS = { t = "tsumo", n = "ron", p = "pon", m = "kan", x = "pass", v = "advance", u = "resolve", q = "kyuushu" }

function Protocol.encodeAction(action)
  if type(action) ~= "table" then return nil end
  local t = action.type
  if t == "discard" then return "d" .. tostring(action.tile)
  elseif t == "riichi" then return "r" .. tostring(action.tile)
  elseif t == "tsumo" then return "t"
  elseif t == "ankan" then return "a" .. tostring(action.tile)
  elseif t == "kakan" then return "k" .. tostring(action.tile)
  elseif t == "ron" then return "n"
  elseif t == "pon" then return "p"
  elseif t == "kan" then return "m"
  elseif t == "chi" then return "c" .. tostring(action.seq)
  elseif t == "pass" then return "x"
  elseif t == "advance" then return "v"
  elseif t == "resolve" then return "u"
  elseif t == "kyuushu" then return "q"
  end
  return nil
end

function Protocol.decodeAction(code)
  if type(code) ~= "string" or #code < 1 then return nil end
  local letter = code:sub(1, 1)
  local rest = code:sub(2)
  local single = SINGLE_ACTIONS[letter]
  if single then
    if rest ~= "" then return nil end
    return { type = single }
  end
  local spec = VALUE_ACTIONS[letter]
  if not spec then return nil end
  if not rest:match("^%d+$") then return nil end
  local n = tonumber(rest)
  if not n or n < spec[2] or n > spec[3] then return nil end
  if spec[1] == "chi" then return { type = "chi", seq = n } end
  return { type = spec[1], tile = n }
end

function Protocol.seatDigit(seat)
  if seat < 1 or seat > 4 then return nil end
  return tostring(seat - 1)
end

function Protocol.seatFromDigit(d)
  local n = tonumber(d)
  if not n or n < 0 or n > 3 or n ~= math.floor(n) then return nil end
  return n + 1
end

function Protocol.makeLogToken(seat, action)
  local sd = Protocol.seatDigit(seat)
  local ac = Protocol.encodeAction(action)
  if not sd or not ac then return nil end
  return sd .. ac
end

-- Append to an action log string and return the new string. Tokens are separated by ';'
-- so variable-length action numbers never collide with the following seat digit.
function Protocol.appendLog(log, seat, action)
  local token = Protocol.makeLogToken(seat, action)
  if not token then return log end
  return (log or "") .. token .. ";"
end

-- Decode a concatenated action log (e.g. "0d120;1x;2c3;") into a list of {seat, action}.
function Protocol.decodeLog(log)
  local out = {}
  log = log or ""
  local i = 1
  while i <= #log do
    local j = log:find(";", i, true)
    local token = j and log:sub(i, j - 1) or log:sub(i)
    if token ~= "" then
      local seat = Protocol.seatFromDigit(token:sub(1, 1))
      if not seat then return nil, "bad seat token" end
      local action = Protocol.decodeAction(token:sub(2))
      if not action then return nil, "bad action token" end
      out[#out + 1] = { seat = seat, action = action }
    end
    if not j then break end
    i = j + 1
  end
  return out
end

function Protocol.encodeRules(rules)
  local len = (rules and rules.length == "tonpuusen") and "t" or "h"
  local aka = (rules and rules.aka == false) and "0" or "1"
  local kuitan = (rules and rules.kuitan == false) and "0" or "1"
  local out = len .. ":" .. aka .. ":" .. kuitan
  -- Optional 4th field: online rooms that fill empty seats with computer players.
  -- Kept off the wire when disabled so existing 3-field rules strings are unchanged.
  if rules and rules.botFill then out = out .. ":1" end
  return out
end

function Protocol.decodeRules(str)
  local raw = tostring(str or "")
  local a, b, c, d = raw:match("^([ht]):([01]):([01]):([01])$")
  if not a then a, b, c = raw:match("^([ht]):([01]):([01])$") end
  if not a then return nil end
  return { length = a == "t" and "tonpuusen" or "hanchan", aka = b == "1", kuitan = c == "1", botFill = d == "1", startScore = 25000 }
end

function Protocol.encodeLobbySettings(settings)
  return Protocol.encodeRules(settings or NS.DEFAULT_RULES)
end

function Protocol.decodeLobbySettings(str)
  return Protocol.decodeRules(str)
end

function Protocol.encodeIds(ids, sep)
  sep = sep or ","
  local parts = {}
  for i = 1, #ids do parts[i] = Util.urlEncode(tostring(ids[i])) end
  return table.concat(parts, sep)
end

function Protocol.decodeIds(str)
  local out = {}
  if str == nil or str == "" then return out end
  local parts = Util.split(str, ",")
  for i = 1, #parts do out[i] = Util.urlDecode(parts[i]) end
  return out
end

function Protocol.encodeSync(gameId, seed, rules, seq, log)
  return tostring(gameId) .. "|" .. tostring(seed) .. "|" .. Protocol.encodeRules(rules) .. "|" .. tostring(seq) .. "|" .. tostring(log or "")
end

function Protocol.decodeSync(payload)
  local s = tostring(payload or "")
  local a, b, c, d, e = s:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|(.*)$")
  if not a then return nil end
  local rules = Protocol.decodeRules(c)
  if not rules then return nil end
  local seq = tonumber(d)
  local seed = tonumber(b)
  if not seq or not seed then return nil end
  return { gameId = a, seed = seed, rules = rules, rulesStr = c, seq = seq, log = e or "" }
end

-- Split any ASCII string into chunks of at most maxLen bytes.
function Protocol.chunks(text, maxLen)
  maxLen = maxLen or Protocol.MAX_PAYLOAD
  local out = {}
  local i, n = 1, #text
  while i <= n do
    out[#out + 1] = text:sub(i, i + maxLen - 1)
    i = i + maxLen
  end
  if #out == 0 then out[1] = "" end
  return out
end

-- Split a payload into wire frames. Messages that already fit are returned unchanged.
function Protocol.fragment(text, pktId)
  if #text <= Protocol.MAX_PAYLOAD then return { text }, false end
  local payload = Protocol.FRAG_DATA
  local total = math.ceil(#text / payload)
  local frames = {}
  for i = 1, total do
    frames[i] = "F|" .. pktId .. "|" .. tostring(i) .. "|" .. tostring(total) .. "|" .. text:sub((i - 1) * payload + 1, i * payload)
  end
  return frames, true
end

function Protocol.newReassembler(clock)
  local R = { parts = {}, clock = clock or os.clock }
  function R:cleanup(now)
    for key, entry in pairs(self.parts) do
      if now - entry.t > Protocol.FRAG_TTL then self.parts[key] = nil end
    end
  end
  function R:feed(text, channel, sender, now)
    if text:sub(1, 2) ~= "F|" then return text end
    local pktId, idx, total, data = text:match("^F|([%w]+)|(%d+)|(%d+)|(.*)$")
    if not pktId then return nil end
    idx, total = tonumber(idx), tonumber(total)
    if not idx or not total or total < 2 or total > 64 or idx < 1 or idx > total then return nil end
    now = now or self.clock()
    self:cleanup(now)
    local key = tostring(channel) .. "|" .. tostring(sender) .. "|" .. pktId
    local entry = self.parts[key]
    if not entry then entry = { total = total, got = 0, chunks = {}, t = now }; self.parts[key] = entry end
    if entry.total ~= total then self.parts[key] = nil; return nil end
    if entry.chunks[idx] == nil then entry.chunks[idx] = data; entry.got = entry.got + 1 end
    if entry.got < entry.total then return nil end
    local pieces = {}
    for i = 1, entry.total do
      if entry.chunks[i] == nil then return nil end
      pieces[i] = entry.chunks[i]
    end
    self.parts[key] = nil
    return table.concat(pieces)
  end
  return R
end

function Protocol.isValidLobbyMessage(text)
  return type(text) == "string" and #text > 0
end

return Protocol
