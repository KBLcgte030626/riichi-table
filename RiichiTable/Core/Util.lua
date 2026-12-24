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

return Util
