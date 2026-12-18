-- PvP Detonator: events. Our own messages (On/Fire) and the game's events (OnGame).
--
-- Every handler is timed (debugprofilestop, a cheap clock in milliseconds): /pvpd cpu lists what
-- used the most time, to find what makes the game slow.
local _, ns = ...

local Events = {}
ns.Events = Events

local own = {}
local game = {}
local frame = CreateFrame("Frame")

local clock = rawget(_G, "debugprofilestop")
Events.cost = {} -- [name] = { ms = total, calls = n, max = longest }

local function Cost(name, ms)
  local c = Events.cost[name]
  if not c then
    c = { ms = 0, calls = 0, max = 0 }
    Events.cost[name] = c
  end
  c.ms = c.ms + ms
  c.calls = c.calls + 1
  if ms > c.max then
    c.max = ms
  end
end
Events.AddCost = Cost

-- Runs fn(...) and adds its time to `name`. Errors go to the debug log.
-- The part of the addon that runs now (for /pvpd blocked: what we were doing when the game blocked us).
Events.current = nil
local function Run(name, fn, ...)
  local start = clock and clock()
  local before = Events.current
  Events.outer = before -- the part that was running when this one started (nested call)
  Events.current = name
  local ok, err = pcall(fn, ...)
  Events.current = before
  if start then
    Cost(name, clock() - start)
  end
  if not ok and ns.Debug then
    ns.Debug(name .. ": " .. tostring(err))
  end
end
Events.Run = Run

-- Our own message: every listener runs; an error in one does not stop the others.
function Events.On(name, fn)
  own[name] = own[name] or {}
  table.insert(own[name], fn)
end

function Events.Fire(name, ...)
  local list = own[name]
  if not list then
    return
  end
  for i, fn in ipairs(list) do
    Run("msg " .. name .. " #" .. i, fn, ...)
  end
end

-- A game event. Registers it once; a client without the event is ignored (pcall).
function Events.OnGame(name, fn)
  if not game[name] then
    game[name] = {}
    pcall(frame.RegisterEvent, frame, name)
  end
  table.insert(game[name], fn)
end

frame:SetScript("OnEvent", function(_, name, ...)
  local list = game[name]
  if not list then
    return
  end
  for _, fn in ipairs(list) do
    Run(name, fn, ...)
  end
end)

-- Runs fn after `seconds` (C_Timer when the client has it, else a small frame timer).
-- `label` names it in /pvpd cpu.
function Events.After(seconds, fn, label)
  local name = "timer " .. (label or "?")
  local function Fire()
    Run(name, fn)
  end
  if C_Timer and C_Timer.After then
    C_Timer.After(seconds, Fire)
    return
  end
  local timer = CreateFrame("Frame")
  local left = seconds
  timer:SetScript("OnUpdate", function(self, delta)
    left = left - (delta or 0)
    if left <= 0 then
      self:SetScript("OnUpdate", nil)
      Fire()
    end
  end)
end

-- The handlers that used the most time since login (or the last reset): { { name, ms, calls, max } }.
function Events.Top(count)
  local list = {}
  for name, c in pairs(Events.cost) do
    list[#list + 1] = { name = name, ms = c.ms, calls = c.calls, max = c.max }
  end
  table.sort(list, function(a, b) return a.ms > b.ms end)
  local out = {}
  for i = 1, math.min(count or 10, #list) do
    out[i] = list[i]
  end
  return out
end

function Events.ResetCost()
  Events.cost = {}
end
