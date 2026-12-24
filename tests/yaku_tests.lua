-- Riichi Table - yaku encyclopedia data tests (structure, names, complete tile patterns)
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local ns = {}
local function load(f) assert(loadfile(root .. "/RiichiTable/" .. f))("RiichiTable", ns) end
load("Core/Util.lua"); load("Core/Constants.lua"); load("Core/Hand.lua"); load("Core/Scoring.lua")
ns.Theme = ns.Theme or {}; ns.Widgets = ns.Widgets or {}
load("UI/Yaku.lua")
local Hand, Yaku = ns.Hand, ns.UI.Yaku

local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or "")) end
end

local expected = {
  "立直","平和","断幺九","一杯口","役牌","门前清自摸和","一发","岭上开花","抢杠","海底摸月","河底捞鱼",
  "两立直","三色同顺","一气通贯","混全带幺九","七对子","对对和","三暗刻","三杠子","小三元",
  "混老头","混一色","纯全带幺九","二杯口","清一色","天和","地和","国士无双","国士无双十三面",
  "九莲宝灯","纯正九莲宝灯","四暗刻","四暗刻单骑","四杠子","大三元","小四喜","大四喜","字一色","清老头","绿一色",
}
local want = {}
for i = 1, #expected do want[expected[i]] = true end

check(#Yaku.PAGES == 11, "yaku panel has 11 pages", #Yaku.PAGES)
local seen, total = {}, 0
for pi = 1, #Yaku.PAGES do
  local page = Yaku.PAGES[pi]
  check(type(page.title) == "string" and page.title ~= "", "page " .. pi .. " has a title")
  check(type(page.items) == "table" and #page.items >= 1 and #page.items <= 4, "page " .. pi .. " has 1-4 rows", page.items and #page.items)
  for ii = 1, #page.items do
    local it = page.items[ii]
    total = total + 1
    check(type(it.name) == "string" and it.name ~= "" and not seen[it.name], "unique named entry " .. tostring(it.name))
    seen[it.name] = true
    check(want[it.name] == true, "entry " .. tostring(it.name) .. " is a known implemented yaku")
    check(type(it.tag) == "string" and it.tag ~= "" and type(it.desc) == "string" and #it.desc >= 8, "entry " .. tostring(it.name) .. " has tag and description")
    local used, counts, quads, flatCount = {}, {}, 0, 0
    local groups = it.groups or {}
    local maxGroup = 0
    for gi = 1, #groups do
      local g = groups[gi]
      if #g > maxGroup then maxGroup = #g end
      if #g == 4 then quads = quads + 1 end
      for ti = 1, #g do
        local t = g[ti]
        check(math.floor(t) == t and t >= 1 and t <= 34, "entry " .. it.name .. " tile type in 1..34", t)
        used[t] = (used[t] or 0) + 1
        check(used[t] <= 4, "entry " .. it.name .. " uses at most four copies of type " .. tostring(t))
        counts[t] = (counts[t] or 0) + 1
        flatCount = flatCount + 1
      end
    end
    -- Normalize each four-tile kan group to a triplet for standard winning-shape checking.
    for gi = 1, #groups do
      local g = groups[gi]
      if #g == 4 then
        local t = g[1]
        counts[t] = counts[t] - 1
        for k = 2, 4 do check(g[k] == t, "entry " .. it.name .. " kan group has four identical tiles") end
      end
    end
    local normalized = flatCount - quads
    check(normalized == 14, "entry " .. it.name .. " normalizes to a 14-tile hand", normalized)
    local shape = Hand.isStandardWin(counts, 0) or Hand.isKokushi(counts) or Hand.isChiitoi(counts)
    check(shape == true, "entry " .. it.name .. " shows a complete winning shape", tostring(flatCount) .. " tiles")
    check(it.name ~= "四杠子" or flatCount == 18, "four kans example displays all 18 tiles")
  end
end
check(total == #expected, "all expected yaku entries are present", total .. " vs " .. #expected)
for name in pairs(want) do check(seen[name] == true, "expected yaku listed: " .. name) end

print(string.format("YAKU TESTS: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
