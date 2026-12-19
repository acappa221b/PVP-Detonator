-- PvP Detonator: the timers of every battleground (UI/TimerPanel.lua shows them).
--
--   All:                the countdown before the gates open (the game's START_TIMER).
--   Arathi Basin:       60 seconds from the assault of a base to its capture.
--   Darkspear Islands:  60 seconds per base; about 23 seconds for the middle flag to come back.
--   Alterac Valley:     5 minutes for each tower, bunker and graveyard.
--   Warsong Gulch:      about 11 seconds for the flags to come back after a capture.
--
-- A base under assault has its own icon (or its own ID in Alterac Valley) on the game's map. We see
-- it change, and count from that moment. A base that was already under assault when you came in has
-- no known time: it shows "?". No combat log and no protected frame is used.
local _, ns = ...

local T = {}
ns.BGTimers = T

T.INSTANCES = { [489] = "wsg", [529] = "ab", [30] = "av", [2997] = "dsi" }
T.CAPTURE = { ab = 60, dsi = 60, av = 301 }
T.FLAG = { wsg = 11, dsi = 23 } -- approximate: the game changes it by a few seconds
T.SCAN_EVERY = 5                -- a slow second look, when the game's event does not come

local A, H = "Alliance", "Horde"

-- Map icon (textureIndex) -> the team that assaults the base.
local ICONS = {
  ab = {
    [17] = A, [19] = H, -- gold mine
    [22] = A, [24] = H, -- lumber mill
    [27] = A, [29] = H, -- blacksmith
    [32] = A, [34] = H, -- farm
    [37] = A, [39] = H, -- stables
  },
  dsi = {
    [32] = A, [34] = H,   -- camp
    [147] = A, [149] = H, -- shipwreck cove
    [152] = A, [154] = H, -- abandoned tower
    [218] = A, [219] = H, -- ruins
  },
}
-- Alterac Valley: the map point's own ID -> the team that assaults it.
local POINTS = {
  av = {
    [1353] = A, [1354] = H, [1356] = A, [1357] = H, -- Dun Baldar bunkers (north, south)
    [1381] = A, [1382] = H, [1390] = A, [1391] = H, -- Icewing, Stonehearth bunkers
    [1379] = A, [1378] = H, [1407] = A, [1406] = H, -- Iceblood Tower, Tower Point
    [1530] = A, [1529] = H, [1363] = A, [1364] = H, -- Frostwolf towers (west, east)
    [1396] = A, [1397] = H, [1399] = A, [1400] = H, -- Stormpike Aid Station, Stormpike Graveyard
    [1393] = A, [1394] = H, [1388] = A, [1387] = H, -- Stonehearth, Snowfall graveyards
    [1375] = A, [1376] = H, [1369] = A, [1370] = H, -- Iceblood, Frostwolf graveyards
    [1373] = A, [1372] = H,                         -- Frostwolf Relief Hut
  },
}

-- The score of the game's top bar.
local WSG_SCORE = { [1891] = A, [1892] = H } -- "1/3"
local DSI_SCORE, DSI_BASES = 7467, 7860

local key            -- the battleground we are in, or nil
local over = false   -- the match has ended
local timers = {}    -- [id] = { id, label, team, ends, duration, unknown, kind }
local seen = {}      -- [base name] = "what the map showed last"
local firstLook = true
local saved = {}     -- timers from before a /reload, for the first look
local score = {}     -- [team] = the last score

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

local function Changed()
  ns.Events.Fire("BGTimersChanged")
end

---------------------------------------------------------------- the timers
local function Start(id, label, team, seconds, kind, duration)
  timers[id] = {
    id = id, label = label, team = team, kind = kind,
    ends = Now() + seconds, duration = duration or seconds,
  }
  Changed()
end

local function Stop(id)
  if timers[id] then
    timers[id] = nil
    Changed()
  end
end

function T.Left(timer)
  return math.max(0, timer.ends - Now())
end

-- The timers that still run, the next one to end first; the ones with no known time last.
function T.List()
  local now, out = Now(), {}
  for id, t in pairs(timers) do
    if t.ends <= now then
      timers[id] = nil
    else
      out[#out + 1] = t
    end
  end
  table.sort(out, function(a, b)
    if (a.unknown or false) ~= (b.unknown or false) then
      return not a.unknown
    end
    if a.ends ~= b.ends then
      return a.ends < b.ends
    end
    return a.id < b.id
  end)
  return out
end

function T.Key()
  return key
end

---------------------------------------------------------------- bases (the map)
local function Attacker(info)
  local points, icons = POINTS[key], ICONS[key]
  return points and points[info.areaPoiID] or icons and icons[info.textureIndex] or nil
end

function T.Scan()
  local capture = key and T.CAPTURE[key]
  local poi = rawget(_G, "C_AreaPoiInfo")
  if not capture or over or not poi then
    return
  end
  local mapID = C_Map and Call(C_Map.GetBestMapForUnit, "player")
  local ids = mapID and Call(poi.GetAreaPOIForMap, mapID)
  if type(ids) ~= "table" or #ids == 0 then
    return
  end
  for _, id in ipairs(ids) do
    local info = Call(poi.GetAreaPOIInfo, mapID, id)
    if type(info) == "table" and info.name then
      info.areaPoiID = info.areaPoiID or id
      local name, team = info.name, Attacker(info)
      local look = team or "held"
      if seen[name] ~= look then
        seen[name] = look
        local timerID = "base:" .. name
        if not team then
          Stop(timerID)
        elseif not firstLook then
          Start(timerID, name, team, capture, "base")
        else
          -- Already under assault: the time from before a /reload, else not known.
          local old = saved[timerID]
          if old and old.team == team and not old.unknown then
            Start(timerID, name, team, old.left, "base", capture)
          else
            Start(timerID, name, team, capture, "base")
            timers[timerID].unknown = true
          end
        end
      end
    end
  end
  firstLook = false
end

---------------------------------------------------------------- flags (the score)
local function Widgets(name, id)
  local W = rawget(_G, "C_UIWidgetManager")
  local info = W and Call(W[name], id)
  return type(info) == "table" and info or nil
end

local function FlagTaken()
  Start("flag", ns.L["TIMER_FLAG"], nil, T.FLAG[key], "flag")
end

local function ReadWarsong()
  for id, team in pairs(WSG_SCORE) do
    local info = Widgets("GetIconAndTextWidgetVisualizationInfo", id)
    local value, max = tostring(info and info.text or ""):match("(%d+)%D+(%d+)")
    value, max = tonumber(value), tonumber(max)
    if value then
      -- The last capture ends the match: no flag comes back.
      if score[team] and value > score[team] and value < max then
        FlagTaken()
      end
      score[team] = value
    end
  end
end

-- How many bases a side holds (the icons next to the score).
local function Held(icons)
  local count = 0
  for _, icon in ipairs(type(icons) == "table" and icons or {}) do
    if icon.iconState == 2 then
      count = count + 1
    end
  end
  return count
end

-- A flag gives 75 to 200 points at once. The bases give 2 to 4 points at a time, or 50 with all 4.
local function ReadDarkspear()
  local bar = Widgets("GetDoubleStatusBarWidgetVisualizationInfo", DSI_SCORE)
  if not bar or (tonumber(bar.leftBarMax) or 0) <= 0 then
    return
  end
  local bases = Widgets("GetDoubleStateIconRowVisualizationInfo", DSI_BASES) or {}
  local sides = {
    { team = A, value = tonumber(bar.leftBarValue), held = Held(bases.leftIcons) },
    { team = H, value = tonumber(bar.rightBarValue), held = Held(bases.rightIcons) },
  }
  for _, side in ipairs(sides) do
    local before = score[side.team]
    if before and side.value and side.value - before >= (side.held >= 4 and 190 or 70)
      and side.value < bar.leftBarMax then
      FlagTaken()
    end
    score[side.team] = side.value or before
  end
end

local function ReadScore()
  if over then
    return
  end
  if key == "wsg" then
    ReadWarsong()
  elseif key == "dsi" then
    ReadDarkspear()
  end
end

---------------------------------------------------------------- in and out
local function Where()
  local name, instanceType, _, _, _, _, _, instanceID = Call(rawget(_G, "GetInstanceInfo"))
  if T.INSTANCES[instanceID] then
    return T.INSTANCES[instanceID]
  end
  if instanceType ~= "pvp" then
    return nil
  end
  return ns.Marks.KeyForName(name) or "other"
end

local looping = false
local function Loop()
  if not key then
    looping = false
    return
  end
  T.Scan()
  ReadScore()
  ns.Events.After(T.SCAN_EVERY, Loop, "bg timers")
end

-- `fresh`: a loading screen, so always a new start.
function T.Refresh(fresh)
  local where = Where()
  if where == key and not fresh then
    return
  end
  key, over, firstLook = where, false, true
  timers, seen, score, saved = {}, {}, {}, {}
  local db = ns.DB.db
  local old = db and db.bgTimers
  if old then
    db.bgTimers = nil
    local away = time() - (old.at or 0)
    if key and old.key == key and away >= 0 and away < 120 then
      for id, t in pairs(old.list) do
        t.left = (t.left or 0) - away
        if t.left > 0 then
          saved[id] = t
          if t.kind ~= "base" then -- the bases wait for the map to say the same
            Start(id, t.label, t.team, t.left, t.kind, t.duration)
          end
        end
      end
    end
  end
  if key and not looping then
    looping = true
    Loop()
  elseif key then
    T.Scan()
    ReadScore()
  end
  Changed()
end

-- A /reload keeps the timers.
local function Save()
  local db = ns.DB.db
  if not db then
    return
  end
  db.bgTimers = nil
  if not key then
    return
  end
  local list = {}
  for _, t in ipairs(T.List()) do
    list[t.id] = {
      label = t.label, team = t.team, kind = t.kind, unknown = t.unknown,
      left = T.Left(t), duration = t.duration,
    }
  end
  if next(list) then
    db.bgTimers = { key = key, at = time(), list = list }
  end
end

ns.Events.OnGame("PLAYER_ENTERING_WORLD", function() T.Refresh(true) end)
ns.Events.OnGame("ZONE_CHANGED_NEW_AREA", function() T.Refresh() end)
ns.Events.OnGame("PLAYER_LOGOUT", Save)
ns.Events.OnGame("AREA_POIS_UPDATED", T.Scan)
ns.Events.OnGame("UPDATE_UI_WIDGET", function(widget)
  if not key or type(widget) ~= "table" then
    return
  end
  local id = widget.widgetID
  if (key == "wsg" and WSG_SCORE[id]) or (key == "dsi" and id == DSI_SCORE) then
    ReadScore()
  end
end)
-- The countdown before the gates open (kind 0 = a PvP match begins).
ns.Events.OnGame("START_TIMER", function(kind, seconds)
  seconds = tonumber(seconds)
  if key and kind == 0 and seconds then
    if seconds > 0 then
      Start("start", ns.L["TIMER_START"], nil, seconds, "start",
        math.max(seconds, timers.start and timers.start.duration or 0))
    else
      Stop("start")
    end
  end
end)
ns.Events.On("MatchEnded", function()
  over = true
  timers = {}
  Changed()
end)

-- /pvpd timers debug: what the map and the score say here, to fix the reading on this client.
function T.Debug(print)
  print("timers: " .. tostring(key))
  local poi = rawget(_G, "C_AreaPoiInfo")
  local mapID = C_Map and Call(C_Map.GetBestMapForUnit, "player")
  for _, id in ipairs(poi and mapID and Call(poi.GetAreaPOIForMap, mapID) or {}) do
    local info = Call(poi.GetAreaPOIInfo, mapID, id)
    if type(info) == "table" then
      print(string.format("  %s: %s icon %s atlas %s -> %s", tostring(id), tostring(info.name),
        tostring(info.textureIndex), tostring(info.atlasName), tostring(seen[info.name])))
    end
  end
  print("  score " .. tostring(score[A]) .. " / " .. tostring(score[H]))
end
