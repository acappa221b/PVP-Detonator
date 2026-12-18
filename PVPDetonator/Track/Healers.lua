-- PvP Detonator: finds the enemy healers in a battleground and marks them on their name plates.
--
-- From the battleground scoreboard (GetBattlefieldScore): an enemy priest, paladin, druid or shaman
-- whose healing is high, and higher than their damage, is a healer. The scoreboard is asked for
-- every 15 seconds while you are in a battleground.
-- (Not from the combat log: in WoW Forever the game blocks addons that listen to the combat log.)
-- The mark: a small green cross above the name plate. On by default in battlegrounds only.
local _, ns = ...

local Healers = {}
ns.Healers = Healers

Healers.CLASSES = { PRIEST = true, PALADIN = true, DRUID = true, SHAMAN = true }
Healers.MIN_HEAL = 3000   -- healing done before we trust the numbers
Healers.ASK_EVERY = 15    -- seconds between scoreboard requests

Healers.list = {}   -- [name] = { at = time, heal = healing done }

local function Now()
  return (GetTime and GetTime()) or os.time()
end

local function Call(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local result = { pcall(fn, ...) }
  if not result[1] then
    return nil
  end
  return unpack(result, 2)
end

function Healers.Enabled()
  return ns.DB.Config("healerMarks") ~= false
end

-- On in battlegrounds; everywhere when the option "healerAnywhere" is on. Worked out when the zone
-- or the option changes (Healers.Refresh).
local active = false

local function WorkOutActive()
  if not Healers.Enabled() then
    return false
  end
  if ns.DB.Config("healerAnywhere") then
    return true
  end
  local _, instanceType = Call(rawget(_G, "GetInstanceInfo"))
  return instanceType == "pvp"
end

function Healers.Active()
  return active
end

local function Short(name)
  return type(name) == "string" and (name:match("^([^%-]+)") or name) or nil
end

-- One scoreboard row. Exposed for the tests. faction: 0 = Horde, 1 = Alliance (the scoreboard's).
function Healers.OnScoreRow(name, faction, classToken, damage, healing)
  name = Short(name)
  if not name or Healers.list[name] then
    return
  end
  local mine = ns.Compat.Faction() == "Horde" and 0 or 1
  if faction == mine or not Healers.CLASSES[classToken] then
    return
  end
  healing, damage = tonumber(healing) or 0, tonumber(damage) or 0
  if healing >= Healers.MIN_HEAL and healing > damage then
    Healers.list[name] = { at = Now(), heal = healing }
    ns.Events.Fire("HealersChanged", name)
  end
end

-- Read the whole scoreboard.
function Healers.ReadScore()
  if not active then
    return
  end
  local n = tonumber(Call(rawget(_G, "GetNumBattlefieldScores"))) or 0
  local get = rawget(_G, "GetBattlefieldScore")
  for i = 1, n do
    -- name, killingBlows, honorableKills, deaths, honorGained, faction, rank, race, class, classToken,
    -- damageDone, healingDone
    local name, _, _, _, _, faction, _, _, _, classToken, damage, healing = Call(get, i)
    if name then
      Healers.OnScoreRow(name, faction, classToken, damage, healing)
    end
  end
end

function Healers.Is(name)
  return Healers.list[Short(name)] ~= nil
end

function Healers.Clear()
  Healers.list = {}
  ns.Events.Fire("HealersChanged")
end

-- While active: ask the game for the scoreboard now and then (the answer is UPDATE_BATTLEFIELD_SCORE).
local asking = false
local function Ask()
  if not active then
    asking = false
    return
  end
  Call(rawget(_G, "RequestBattlefieldScoreData"))
  ns.Events.After(Healers.ASK_EVERY, Ask, "healers score")
end

function Healers.Refresh()
  active = WorkOutActive()
  if active and not asking then
    asking = true
    ns.Events.After(2, Ask, "healers score")
  end
end

-- A new zone: a new list, and on or off.
ns.Events.OnGame("PLAYER_ENTERING_WORLD", function()
  Healers.Clear()
  Healers.Refresh()
end)
ns.Events.OnGame("ZONE_CHANGED_NEW_AREA", Healers.Refresh)
ns.Events.OnGame("UPDATE_BATTLEFIELD_SCORE", Healers.ReadScore)
ns.Events.On("Ready", Healers.Refresh)
