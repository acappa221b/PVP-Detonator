-- PvP Detonator: your kills. The game counts your honorable kills for life (GetPVPLifetimeStats)
-- and for today (GetPVPSessionStats). We keep the highest numbers we saw, so the count stays even
-- when the game does not give it. Killing blows come from the scoreboards of your matches.
local _, ns = ...

local Kills = {}
ns.Kills = Kills

local function Store()
  local char = ns.DB.char
  if not char then
    return nil
  end
  char.kills = type(char.kills) == "table" and char.kills or {}
  local k = char.kills
  k.total = k.total or 0
  k.today = k.today or 0
  return k
end

-- Read the game's counters. Fires "KillsChanged" when a number moved.
function Kills.Read()
  local k = Store()
  if not k then
    return
  end
  local today, lifetime = ns.Compat.GetKills()
  local changed = false
  if lifetime and lifetime > k.total then
    k.total, changed = lifetime, true
  end
  local day = date("%Y-%m-%d")
  if k.day ~= day then
    k.day, k.today, changed = day, 0, true
  end
  if today and today ~= k.today then
    k.today, changed = today, true
  end
  if changed then
    ns.Events.Fire("KillsChanged")
  end
end

-- { total, today, kb }: honorable kills for life and today, killing blows in your saved matches.
function Kills.Summary()
  local k = Store() or { total = 0, today = 0 }
  local kb, hk = 0, 0
  for _, match in ipairs(ns.Matches.List()) do
    kb = kb + (tonumber(match.kb) or 0)
    hk = hk + (tonumber(match.hk) or 0)
  end
  return { total = math.max(k.total, hk), today = k.today, kb = kb }
end

local pending = false
local function ReadSoon()
  if pending then
    return
  end
  pending = true
  ns.Events.After(0.5, function()
    pending = false
    Kills.Read()
  end, "kills")
end

ns.Events.On("Ready", Kills.Read)
ns.Events.OnGame("PLAYER_PVP_KILLS_CHANGED", ReadSoon)
ns.Events.OnGame("PLAYER_ENTERING_WORLD", ReadSoon)
