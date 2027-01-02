-- Riichi Table - tile and rule constants
local addonName, NS = ...

NS.VERSION = "1.1.15"
NS.ADDON_NAME = "RiichiTable"
NS.PROTOCOL_PREFIX = "RCTMJ"
NS.PROTOCOL_VERSION = 1

NS.TILE_TYPES = 34
NS.TILE_COUNT = 136
NS.HONOR_START = 28

NS.WINDS = { "东", "南", "西", "北" }
NS.ROUND_NAMES = { [0] = "东场", [1] = "南场" }
NS.SEAT_WINDS_SHORT = { "东", "南", "西", "北" }

-- 1..9 man, 10..18 pin, 19..27 sou, 28..31 winds, 32..34 dragons
NS.TILES = {}
local manNums = { "一", "二", "三", "四", "五", "六", "七", "八", "九" }
local rankNames = { "一", "二", "三", "四", "五", "六", "七", "八", "九" }
for t = 1, 9 do
  NS.TILES[t] = { name = manNums[t] .. "万", short = tostring(t) .. "m", suit = 1, num = t, kind = "man" }
  NS.TILES[t + 9] = { name = manNums[t] .. "筒", short = tostring(t) .. "p", suit = 2, num = t, kind = "pin" }
  NS.TILES[t + 18] = { name = manNums[t] .. "索", short = tostring(t) .. "s", suit = 3, num = t, kind = "sou" }
end
local honorNames = { "东", "南", "西", "北", "白", "发", "中" }
local honorShorts = { "1z", "2z", "3z", "4z", "5z", "6z", "7z" }
for i = 1, 7 do
  NS.TILES[27 + i] = { name = honorNames[i], short = honorShorts[i], suit = 4, num = 0, kind = "honor" }
end

NS.GREEN_TYPES = { [20] = true, [21] = true, [22] = true, [24] = true, [26] = true, [33] = true } -- 2s 3s 4s 6s 8s 发
NS.TERMINAL_OR_HONOR = {
  [1] = true, [9] = true, [10] = true, [18] = true, [19] = true, [27] = true,
  [28] = true, [29] = true, [30] = true, [31] = true, [32] = true, [33] = true, [34] = true,
}
NS.TERMINALS = { [1] = true, [9] = true, [10] = true, [18] = true, [19] = true, [27] = true }
NS.HONORS = { [28] = true, [29] = true, [30] = true, [31] = true, [32] = true, [33] = true, [34] = true }
NS.DRAGONS = { [32] = true, [33] = true, [34] = true }

-- Dora indicator -> dora tile type
NS.DORA_NEXT = {}
for t = 1, 27 do
  local n = (t - 1) % 9 + 1
  if n == 9 then NS.DORA_NEXT[t] = t - 8 else NS.DORA_NEXT[t] = t + 1 end
end
NS.DORA_NEXT[28] = 29; NS.DORA_NEXT[29] = 30; NS.DORA_NEXT[30] = 31; NS.DORA_NEXT[31] = 28
NS.DORA_NEXT[32] = 33; NS.DORA_NEXT[33] = 34; NS.DORA_NEXT[34] = 32

-- Physical tile ids are 0..135: id = (type-1)*4 + copy(0..3). Red fives use copy 0.
NS.AKA_IDS = { [16] = 5, [52] = 14, [88] = 23 }

NS.DEFAULT_RULES = {
  length = "hanchan", -- "hanchan" (East+South) or "tonpuusen" (East only)
  aka = true,         -- red fives (3)
  kuitan = true,      -- open tanyao allowed
  startScore = 25000,
}

-- Human decision clock for BOTH discard turns and call (chi/pon/kan/ron) windows.
-- Every decision first has a fresh 5 s short consideration window. The 20 s long
-- consideration allowance is a PER-HAND pool shared by all of that seat's
-- decisions in the hand: only time used beyond the fresh short window is charged
-- to it, unused time carries to later turns/calls, and once exhausted later
-- decisions have only the 5 s short window. A new deal restores the 20 s pool.
-- Bots and disconnected auto seats keep their quick AI timers instead.
NS.SHORT_THINK_TIME = 5.0
NS.LONG_THINK_TIME = 20.0
NS.THINK_TOTAL_TIME = NS.SHORT_THINK_TIME + NS.LONG_THINK_TIME -- full-pool single-decision budget
NS.CLAIM_TIMEOUT = NS.THINK_TOTAL_TIME -- legacy name / full-pool claim budget
NS.COUNTDOWN_TICK_WINDOW = 3.0 -- audible one-per-second warning before a decision deadline
NS.AUTO_ADVANCE_DELAY = 9.0
NS.PRACTICE_AUTO_ADVANCE_DELAY = 6.0
NS.HEARTBEAT_INTERVAL = 2.5
NS.HOST_TIMEOUT = 12.0

return NS
