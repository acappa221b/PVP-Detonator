-- PvP Detonator: events. Our own messages (On/Fire) and the game's events (OnGame).
local _, ns = ...

local Events = {}
ns.Events = Events

local own = {}
local game = {}
local frame = CreateFrame("Frame")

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
  for _, fn in ipairs(list) do
    local ok, err = pcall(fn, ...)
    if not ok and ns.Debug then
      ns.Debug("event " .. name .. ": " .. tostring(err))
    end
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
    local ok, err = pcall(fn, ...)
    if not ok and ns.Debug then
      ns.Debug(name .. ": " .. tostring(err))
    end
  end
end)

-- Runs fn after `seconds` (C_Timer when the client has it, else a small frame timer).
function Events.After(seconds, fn)
  if C_Timer and C_Timer.After then
    C_Timer.After(seconds, fn)
    return
  end
  local timer = CreateFrame("Frame")
  local left = seconds
  timer:SetScript("OnUpdate", function(self, delta)
    left = left - (delta or 0)
    if left <= 0 then
      self:SetScript("OnUpdate", nil)
      fn()
    end
  end)
end
