-- Riichi Table - per-hand consideration clock model (pure Lua, shared by host
-- timeouts and the table UI display).
--
-- Each human decision starts with a fresh 5 s short-consideration window. Only
-- time spent AFTER that short window is drawn from the seat's 20 s long-
-- consideration pool for the current hand. The remaining long pool carries
-- over between that seat's discard and claim decisions; once it reaches zero,
-- later decisions in the same hand have only the 5 s short window. A new hand
-- (handKey changes) restores every seat's long pool to 20 s.
local addonName, NS = ...
local ThinkClock = {}
ThinkClock.__index = ThinkClock
NS.ThinkClock = ThinkClock

function ThinkClock.new(shortTime, longTime)
  local short = tonumber(shortTime) or tonumber(NS.SHORT_THINK_TIME) or 5.0
  local long = tonumber(longTime) or tonumber(NS.LONG_THINK_TIME) or 20.0
  return setmetatable({ short = short, long = long, handKey = nil, pools = {}, seats = {} }, ThinkClock)
end

-- active: { [seat] = { key = decisionKey, kind = "discard"|"claim" } }
-- Returns pools (remaining long seconds per seat) and seats (active entries with
-- startedAt / longAtStart / deadline). Deadlines are startedAt + short + longAtStart.
function ThinkClock:Update(handKey, active, now)
  active = active or {}
  now = tonumber(now) or 0
  if self.handKey ~= handKey or self.pools[1] == nil then
    self.handKey = handKey
    for s = 1, 4 do self.pools[s] = self.long end
    self.seats = {}
  end
  -- End decisions that disappeared or changed key; charge only time past short.
  for s = 1, 4 do
    local old = self.seats[s]
    local a = active[s]
    if old and (not a or a.key ~= old.key) then
      local elapsed = now - old.startedAt
      if elapsed < 0 then elapsed = 0 end
      local used = elapsed - self.short
      if used > 0 then
        self.pools[s] = math.max(0, (self.pools[s] or 0) - used)
      end
      self.seats[s] = nil
    end
  end
  -- Start new decisions at the observed/revealed moment with the pool remaining.
  for s = 1, 4 do
    local a = active[s]
    if a and not self.seats[s] then
      local longAtStart = math.max(0, self.pools[s] or 0)
      self.seats[s] = {
        key = a.key, kind = a.kind, startedAt = now,
        longAtStart = longAtStart,
        deadline = now + self.short + longAtStart,
      }
    end
  end
  return self.pools, self.seats
end

function ThinkClock:Entry(seat) return self.seats[seat] end
function ThinkClock:Pool(seat) return self.pools[seat] or self.long end
function ThinkClock:ResetHand(handKey, now)
  self.handKey = nil
  return self:Update(handKey, {}, now)
end

-- Return display text and phase ("short" | "long" | "over") for one active entry.
-- A seat with no long pool left after short expires reports "短考 0.0s" / over.
function ThinkClock:Read(entry, now)
  if not entry then return nil end
  now = tonumber(now) or 0
  local elapsed = now - (entry.startedAt or now)
  if elapsed < 0 then elapsed = 0 end
  local short = self.short or 5.0
  if elapsed < short then
    return string.format("短考 %.1fs", math.max(0, short - elapsed)), "short"
  end
  local longAtStart = entry.longAtStart or 0
  if longAtStart <= 0 then return "短考 0.0s", "over" end
  local rem = short + longAtStart - elapsed
  if rem <= 0 then return "长考 0.0s", "over" end
  return string.format("长考 %.1fs", rem), "long"
end

-- Number of one-per-second warning ticks due (0..3) when a decision has
-- `remaining` seconds left before its actual deadline. The last three seconds
-- always produce exactly three stages; ticking is independent of the text phase
-- so a long-pool countdown beeps before its own deadline, not at 5s-short expiry.
function ThinkClock.TickStage(remaining, window)
  window = tonumber(window) or 3.0
  remaining = tonumber(remaining)
  if not remaining or remaining <= 0 or remaining > window or window <= 0 then return 0 end
  local count = math.max(1, math.floor(window + 1e-9))
  local stage = math.floor(window - remaining + 1e-9) + 1
  if stage < 1 then return 0 end
  if stage > count then return count end
  return stage
end

return ThinkClock
