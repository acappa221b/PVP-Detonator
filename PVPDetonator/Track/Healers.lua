-- PvP Detonator: finds the enemy healers in a battleground and marks them on their name plates.
--
-- From the combat log: an enemy player who casts a healer talent (Holy Shock, Swiftmend, Mana Tide
-- Totem, Power Infusion, Lightwell, Divine Favor) is a healer at once. One who casts 4 healing spells
-- in 60 seconds is a healer too (a damage paladin or druid heals now and then; a healer heals all the
-- time). Spell names come from the spell IDs (GetSpellInfo), so it works in every language.
-- The mark: a small green cross above the name plate. On by default in battlegrounds only.
local _, ns = ...

local Healers = {}
ns.Healers = Healers

Healers.TALENTS = { 20473, 18562, 16190, 10060, 724, 20216 }
Healers.HEALS = {
  2060, 596, 2054, 2061, 139,       -- Priest: Greater Heal, Prayer of Healing, Heal, Flash Heal, Renew
  635, 19750,                       -- Paladin: Holy Light, Flash of Light
  5185, 8936, 774, 740,             -- Druid: Healing Touch, Regrowth, Rejuvenation, Tranquility
  331, 8004, 1064,                  -- Shaman: Healing Wave, Lesser Healing Wave, Chain Heal
}
-- English names, for a client that gives no spell names from IDs.
local FALLBACK = {
  [20473] = "Holy Shock", [18562] = "Swiftmend", [16190] = "Mana Tide Totem", [10060] = "Power Infusion",
  [724] = "Lightwell", [20216] = "Divine Favor", [2060] = "Greater Heal", [596] = "Prayer of Healing",
  [2054] = "Heal", [2061] = "Flash Heal", [139] = "Renew", [635] = "Holy Light", [19750] = "Flash of Light",
  [5185] = "Healing Touch", [8936] = "Regrowth", [774] = "Rejuvenation", [740] = "Tranquility",
  [331] = "Healing Wave", [8004] = "Lesser Healing Wave", [1064] = "Chain Heal",
}
Healers.COUNT = 4
Healers.SPAN = 60

local HOSTILE = 0x00000040
local PLAYER = 0x00000400

Healers.list = {}   -- [name] = { at = time, why = spell name }
local casts = {}    -- [name] = { times }
local talentNames, healNames, idKind = {}, {}, {}

local function Now()
  return (GetTime and GetTime()) or os.time()
end

local function SpellName(id)
  local getter = rawget(_G, "GetSpellInfo")
  local ok, name = false, nil
  if type(getter) == "function" then
    ok, name = pcall(getter, id)
  end
  return (ok and type(name) == "string" and name ~= "") and name or FALLBACK[id]
end

function Healers.LoadNames()
  for _, id in ipairs(Healers.TALENTS) do
    idKind[id] = "talent"
    local name = SpellName(id)
    if name then
      talentNames[name] = true
    end
  end
  for _, id in ipairs(Healers.HEALS) do
    idKind[id] = "heal"
    local name = SpellName(id)
    if name then
      healNames[name] = true
    end
  end
end
Healers.LoadNames()

local function Kind(spellID, spellName)
  if spellID and idKind[spellID] then
    return idKind[spellID]
  end
  if spellName and talentNames[spellName] then
    return "talent"
  end
  if spellName and healNames[spellName] then
    return "heal"
  end
  return nil
end

function Healers.Enabled()
  return ns.DB.Config("healerMarks") ~= false
end

-- On in battlegrounds; everywhere when the option "healerAnywhere" is on. Worked out when the zone
-- or the option changes (Healers.Refresh), never per combat log line.
local active = false

local function WorkOutActive()
  if not Healers.Enabled() then
    return false
  end
  if ns.DB.Config("healerAnywhere") then
    return true
  end
  local getter = rawget(_G, "GetInstanceInfo")
  local ok, _, instanceType = false, nil, nil
  if type(getter) == "function" then
    ok, _, instanceType = pcall(getter)
  end
  return ok and instanceType == "pvp"
end

function Healers.Active()
  return active
end

local function Short(name)
  return type(name) == "string" and (name:match("^([^%-]+)") or name) or nil
end

local function Mark(name, why)
  if Healers.list[name] then
    return
  end
  Healers.list[name] = { at = Now(), why = why }
  ns.Events.Fire("HealersChanged", name)
end

-- One combat log line. Exposed for the tests.
function Healers.OnCombatEvent(subevent, sourceName, sourceFlags, spellID, spellName)
  if subevent ~= "SPELL_CAST_SUCCESS" and subevent ~= "SPELL_HEAL" and subevent ~= "SPELL_AURA_APPLIED" then
    return
  end
  if type(sourceFlags) ~= "number" or not sourceName then
    return
  end
  if bit.band(sourceFlags, HOSTILE) == 0 or bit.band(sourceFlags, PLAYER) == 0 then
    return
  end
  local kind = Kind(spellID, spellName)
  if not kind then
    return
  end
  local name = Short(sourceName)
  if Healers.list[name] then
    return
  end
  if kind == "talent" then
    Mark(name, spellName)
    return
  end
  if subevent == "SPELL_AURA_APPLIED" then
    return -- a heal over time: its cast was counted already
  end
  local t = Now()
  local list = casts[name] or {}
  casts[name] = list
  -- One heal gives a cast line and a heal line: count it once.
  if list[#list] and t - list[#list] < 1 then
    return
  end
  list[#list + 1] = t
  while list[1] and t - list[1] > Healers.SPAN do
    table.remove(list, 1)
  end
  if #list >= Healers.COUNT then
    Mark(name, spellName)
  end
end

function Healers.Is(name)
  return Healers.list[Short(name)] ~= nil
end

function Healers.Clear()
  Healers.list = {}
  casts = {}
  ns.Events.Fire("HealersChanged")
end

-- The combat log: its own frame, listening only while the marks are active (a battleground has
-- thousands of lines a minute). The line is dropped at once unless it is a cast or a heal.
local logFrame = CreateFrame("Frame")
local getInfo = rawget(_G, "CombatLogGetCurrentEventInfo")
local WANTED = { SPELL_CAST_SUCCESS = true, SPELL_HEAL = true, SPELL_AURA_APPLIED = true }
local clock = rawget(_G, "debugprofilestop")
logFrame:SetScript("OnEvent", function()
  local start = clock and clock()
  local _, subevent, _, _, sourceName, sourceFlags, _, _, _, _, _, spellID, spellName = getInfo()
  if WANTED[subevent] then
    Healers.OnCombatEvent(subevent, sourceName, sourceFlags, spellID, spellName)
  end
  if start then
    ns.Events.AddCost("COMBAT_LOG (healers)", clock() - start)
  end
end)

function Healers.Refresh()
  local now = WorkOutActive()
  if now and type(getInfo) == "function" then
    pcall(logFrame.RegisterEvent, logFrame, "COMBAT_LOG_EVENT_UNFILTERED")
  else
    pcall(logFrame.UnregisterEvent, logFrame, "COMBAT_LOG_EVENT_UNFILTERED")
  end
  active = now
end
Healers.logFrame = logFrame

-- A new zone: a new list, and on or off.
ns.Events.OnGame("PLAYER_ENTERING_WORLD", function()
  Healers.Clear()
  Healers.Refresh()
end)
ns.Events.OnGame("ZONE_CHANGED_NEW_AREA", Healers.Refresh)
ns.Events.On("Ready", Healers.Refresh)
