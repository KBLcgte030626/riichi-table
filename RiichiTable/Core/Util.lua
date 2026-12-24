-- Riichi Table - shared small utilities (pure Lua, WoW Lua 5.1 compatible)
local addonName, NS = ...
local Util = {}
NS.Util = Util

function Util.copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, val in pairs(v) do out[k] = Util.copy(val) end
  return out
end

function Util.arrayCopy(t)
  local out = {}
  for i = 1, #t do out[i] = t[i] end
  return out
end

function Util.split(str, sep)
  local out = {}
  if str == nil then return out end
  str = tostring(str)
  if sep == nil or sep == "" then return { str } end
  local pattern = "([^" .. sep:gsub("(%W)", "%%%1") .. "]*)"
  local start = 1
  while true do
    local s, e = string.find(str, sep, start, true)
    if not s then
      out[#out + 1] = string.sub(str, start)
      break
    end
    out[#out + 1] = string.sub(str, start, s - 1)
    start = e + 1
  end
  return out
end

function Util.trim(s)
  if s == nil then return "" end
  return (tostring(s):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Util.startsWith(s, prefix)
  return string.sub(s, 1, #prefix) == prefix
end

function Util.urlEncode(s)
  s = tostring(s or "")
  return (s:gsub("([^%w%-%._~])", function(c)
    return string.format("%%%02X", string.byte(c))
  end))
end

function Util.urlDecode(s)
  s = tostring(s or "")
  return (s:gsub("%%(%x%x)", function(hex)
    return string.char(tonumber(hex, 16))
  end))
end

local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
function Util.base36(n)
  n = math.floor(tonumber(n) or 0)
  if n <= 0 then return "0" end
  local out = ""
  while n > 0 do
    local r = n % 36
    out = string.sub(B36, r + 1, r + 1) .. out
    n = math.floor(n / 36)
  end
  return out
end

function Util.comma(n)
  n = math.floor(tonumber(n) or 0)
  local sign = ""
  if n < 0 then sign = "-"; n = -n end
  local s = tostring(n)
  local out = s
  while true do
    local replaced
    out, replaced = out:gsub("^(%d+)(%d%d%d)", "%1,%2")
    if replaced == 0 then break end
  end
  return sign .. out
end

function Util.clamp(v, lo, hi)
  if v < lo then return lo elseif v > hi then return hi else return v end
end

function Util.contains(list, value)
  for i = 1, #list do if list[i] == value then return true end end
  return false
end

function Util.indexOf(list, value)
  for i = 1, #list do if list[i] == value then return i end end
  return nil
end

function Util.ceilTo100(x)
  return math.ceil(x / 100 - 1e-9) * 100
end

function Util.sortedKeys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    local ta, tb = type(a), type(b)
    if ta == tb and (ta == "number" or ta == "string") then return a < b end
    return ta < tb
  end)
  return keys
end

function Util.shallowEqual(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if b[k] ~= v then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

-- ---------------------------------------------------------------------------
-- Seeding helpers (pure Lua, no OS CSPRNG dependency). Used by App / Session
-- for each fresh hand and by tests. The goal is a fresh, well-mixed 31-bit
-- game seed from many independent client-side entropy sources, never a
-- predictable clock-only value. Game fairness still relies on trusting the
-- host's seed, exactly as any server-dealt online mahjong room does; all
-- clients can verify the resulting deal from the broadcast seed.
-- ---------------------------------------------------------------------------
local SEED_MOD = 2147483646 -- Park-Miller modulus 2147483647 minus one; output 1..SEED_MOD
local seedTurn = 0
local seedLast = 172839451

function Util.hashText(s, salt)
  local h = (5381 + (tonumber(salt) or 0) % 2147483647) % 2147483647
  s = tostring(s or "")
  for i = 1, #s do
    h = (h * 33 + s:byte(i) + i) % 2147483647
  end
  return h
end

-- Collect a text fingerprint of several public, client-side values. Every
-- WoW global is optional and pcall-guarded so this also runs in pure Lua tests.
function Util.entropyText()
  local parts = {}
  local function add(v) if v ~= nil then parts[#parts + 1] = tostring(v) end end
  local function call(name, ...)
    local f = rawget(_G, name)
    if type(f) == "function" then
      local ok, v = pcall(f, ...)
      if ok then return v end
    end
  end
  add(call("GetTime"))
  add(call("GetTimePreciseSec"))
  add(call("debugprofilestop"))
  add(call("time"))
  add(call("GetServerTime"))
  local st = call("GetSystemTime")
  if type(st) == "table" then
    for _, k in ipairs({ "year", "month", "day", "hour", "minute", "second", "weekday", "yearday" }) do add(st[k]) end
  end
  local lt = call("GetLocalTime")
  if type(lt) == "table" then
    for _, k in ipairs({ "year", "month", "day", "hour", "minute", "second", "weekday", "yearday" }) do add(lt[k]) end
  end
  add(call("UnitGUID", "player"))
  add(call("GetRealmName"))
  add(call("GetNormalizedRealmName"))
  add(call("UnitName", "player"))
  add(call("GetLocale"))
  add(call("GetCurrentRegion"))
  add(call("GetBuildInfo"))
  add(type(math) == "table" and type(math.random) == "function" and math.random(0, 2147483646) or nil)
  seedTurn = (seedTurn % 2147483647) + 1
  add(seedTurn)
  return table.concat(parts, "|")
end

-- Return a fresh game seed in 1..2147483646. Even identical entropy strings
-- produce different seeds on successive calls due to the rolling counter and
-- previous-seed chaining; explicit entropy is accepted for deterministic tests.
function Util.newSeed(entropy)
  local text = entropy
  if text == nil then text = Util.entropyText() end
  seedTurn = (seedTurn % 2147483647) + 1
  local h = Util.hashText(tostring(text), seedLast)
  h = (h + seedTurn * 104729) % 2147483647
  for i = 1, 4 do
    seedLast = (seedLast * 48271 + h + i * 69621) % 2147483647
    if seedLast == 0 then seedLast = 1 end
  end
  seedLast = seedLast % 2147483647
  if seedLast == 0 then seedLast = 1 end
  return ((seedLast - 1) % SEED_MOD) + 1
end

return Util
