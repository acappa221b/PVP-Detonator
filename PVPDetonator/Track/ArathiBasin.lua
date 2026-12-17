-- PvP Detonator: Arathi Basin live state and the end-of-match prediction.
--
-- What we read, every second while you are in Arathi Basin:
--   * the resources of each team: the game's top score bar (a double bar: Alliance left, Horde right)
--     or the old texts ("Bases: 3  Resources: 1200/2000");
--   * who holds each of the 5 bases: the map's points of interest (their icon tells the owner, and
--     whether a team is assaulting it).
-- What we work out:
--   * the points each team gets per second (from the bases it holds; learned from the real score too);
--   * who reaches 2000 first, when, and the final score;
--   * how many bases a team needs to win from now.
local _, ns = ...

local AB = {}
ns.ArathiBasin = AB

AB.MAX = 2000
AB.CAPTURE = 60       -- seconds from an assault to the capture
AB.INSTANCE = 529     -- the Arathi Basin instance ID

-- Points per second by bases held. WoW Classic: 10 points every 12, 9, 6 or 3 seconds with 1 to 4 bases,
-- 30 points every second with all 5. The real rates of this server replace these when we have seen them.
AB.RATE = { [0] = 0, 10 / 12, 10 / 9, 10 / 6, 10 / 3, 30 }

-- The 5 bases, in map order (west to east, north to south).
AB.BASES = { "stables", "mill", "blacksmith", "mine", "farm" }
local NAMES = {
  stables = { "stables", "estábulo", "estabulo" },
  mill = { "lumber mill", "mill", "serraria" },
  blacksmith = { "blacksmith", "ferraria", "ferreiro" },
  mine = { "gold mine", "mine", "mina" },
  farm = { "farm", "fazenda" },
}
-- The old map icons: 5 per base (neutral, Alliance assault, Alliance, Horde assault, Horde).
local TEXTURE_BASE = { mine = 16, mill = 21, blacksmith = 26, farm = 31, stables = 36 }

local state = {
  active = false,
  alliance = 0, horde = 0, max = AB.MAX,
  basesA = 0, basesH = 0,
  bases = {},          -- [key] = { owner = "Alliance"/"Horde"/nil, assault = team or nil, since = time }
  readBases = false,   -- true when the map gave us the bases
}
AB.state = state

local function Now()
  return (GetTime and GetTime()) or os.time()
end

local function Pack(ok, ...)
  if ok then
    return ...
  end
  return nil
end
local function Call(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  return Pack(pcall(fn, ...))
end

---------------------------------------------------------------- where we are
function AB.InArathi()
  local _, instanceType, _, _, _, _, _, instanceID = Call(rawget(_G, "GetInstanceInfo"))
  if instanceID == AB.INSTANCE then
    return true
  end
  if instanceType and instanceType ~= "pvp" then
    return false
  end
  local name = ns.Compat.ActiveBattleground()
  return name ~= nil and ns.Marks.KeyForName(name) == "ab"
end

---------------------------------------------------------------- bases
function AB.BaseKey(name)
  if type(name) ~= "string" then
    return nil
  end
  local lower = name:lower()
  for _, key in ipairs(AB.BASES) do
    for _, word in ipairs(NAMES[key]) do
      if lower:find(word, 1, true) then
        return key
      end
    end
  end
  return nil
end

-- owner, assault from a map icon: { textureIndex, atlasName, description }.
function AB.ReadIcon(key, textureIndex, atlas, description)
  local text = ((atlas or "") .. " " .. (description or "")):lower()
  local horde, alliance = text:find("horde", 1, true), text:find("alliance", 1, true)
  if horde or alliance then
    local team = horde and "Horde" or "Alliance"
    local contested = text:find("contest", 1, true) or text:find("conflict", 1, true) or text:find("assault", 1, true)
      or text:find("attack", 1, true)
    if contested then
      return nil, team
    end
    return team, nil
  end
  local first = TEXTURE_BASE[key]
  if first and type(textureIndex) == "number" and textureIndex >= first and textureIndex < first + 5 then
    local step = textureIndex - first
    if step == 1 then
      return nil, "Alliance"
    elseif step == 2 then
      return "Alliance", nil
    elseif step == 3 then
      return nil, "Horde"
    elseif step == 4 then
      return "Horde", nil
    end
  end
  return nil, nil
end

-- { [key] = { owner, assault } } from the map, or nil when the map says nothing.
local function ReadBases()
  local found = {}
  local any = false
  local mapID = C_Map and Call(C_Map.GetBestMapForUnit, "player")
  local poi = rawget(_G, "C_AreaPoiInfo")
  if poi and mapID then
    for _, id in ipairs(Call(poi.GetAreaPOIForMap, mapID) or {}) do
      local info = Call(poi.GetAreaPOIInfo, mapID, id)
      local key = info and AB.BaseKey(info.name)
      if key then
        local owner, assault = AB.ReadIcon(key, info.textureIndex, info.atlasName, info.description)
        found[key] = { owner = owner, assault = assault }
        any = true
      end
    end
  end
  if not any then
    local count = tonumber(Call(rawget(_G, "GetNumMapLandmarks"))) or 0
    for i = 1, count do
      local name, description, textureIndex = Call(rawget(_G, "GetMapLandmarkInfo"), i)
      local key = AB.BaseKey(name)
      if key then
        local owner, assault = AB.ReadIcon(key, textureIndex, nil, description)
        found[key] = { owner = owner, assault = assault }
        any = true
      end
    end
  end
  return any and found or nil
end

---------------------------------------------------------------- scores
-- "Bases: 3  Resources: 1200/2000" -> 1200, 2000, 3
function AB.ParseScoreText(text)
  if type(text) ~= "string" then
    return nil
  end
  local clean = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
  local value, max = clean:match("(%d+)%s*/%s*(%d+)")
  local bases = clean:match("[Bb]ases?:?%s*(%d+)") or clean:match("[Bb]ases?%D-(%d+)")
  if not value then
    return nil
  end
  return tonumber(value), tonumber(max), tonumber(bases)
end

-- { alliance, horde, max, basesA, basesH } or nil.
local function ReadScores()
  local W = rawget(_G, "C_UIWidgetManager")
  local texts = {}
  if W and W.GetTopCenterWidgetSetID and W.GetAllWidgetsBySetID then
    local setID = Call(W.GetTopCenterWidgetSetID)
    for _, widget in ipairs(setID and Call(W.GetAllWidgetsBySetID, setID) or {}) do
      local id = widget.widgetID
      local bar = Call(W.GetDoubleStatusBarWidgetVisualizationInfo, id)
      if type(bar) == "table" and bar.leftBarMax and bar.leftBarMax > 0 and bar.leftBarValue then
        return { alliance = bar.leftBarValue, horde = bar.rightBarValue or 0, max = bar.leftBarMax }
      end
      local info = Call(W.GetIconAndTextWidgetVisualizationInfo, id)
      if type(info) == "table" and info.text then
        texts[#texts + 1] = info.text
      end
    end
  end
  if #texts < 2 then
    texts = {}
    local count = tonumber(Call(rawget(_G, "GetNumWorldStateUI"))) or 0
    for i = 1, count do
      local _, _, hidden, text = Call(rawget(_G, "GetWorldStateUIInfo"), i)
      if text and not hidden then
        texts[#texts + 1] = text
      end
    end
  end
  -- The first score text is the Alliance, the second the Horde.
  local scores = {}
  for _, text in ipairs(texts) do
    local value, max, bases = AB.ParseScoreText(text)
    if value then
      scores[#scores + 1] = { value = value, max = max, bases = bases }
    end
  end
  if #scores >= 2 then
    return {
      alliance = scores[1].value, horde = scores[2].value, max = scores[1].max or AB.MAX,
      basesA = scores[1].bases, basesH = scores[2].bases,
    }
  end
  return nil
end

---------------------------------------------------------------- rates
-- Points per second for a number of bases: what we saw on this server, else the table above.
function AB.Rate(bases)
  bases = math.max(0, math.min(5, bases or 0))
  local learned = ns.DB.db and ns.DB.db.abRates and ns.DB.db.abRates[bases]
  if type(learned) == "number" and learned > 0 then
    return learned
  end
  return AB.RATE[bases] or 0
end

local last = {} -- [team] = { value, at, bases }: the last score change
local function Learn(team, value, bases)
  local t = Now()
  local prev = last[team]
  if prev and prev.value == value and prev.bases == bases then
    return -- no tick yet
  end
  last[team] = { value = value, at = t, bases = bases }
  if not prev or value <= prev.value or prev.bases ~= bases or bases == 0 then
    return
  end
  local dt = t - prev.at
  if dt < 0.5 or dt > 20 then
    return
  end
  local rate = (value - prev.value) / dt
  if not ns.DB.db then
    return
  end
  ns.DB.db.abRates = ns.DB.db.abRates or {}
  local old = ns.DB.db.abRates[bases]
  -- A soft average: one odd tick does not move it much.
  ns.DB.db.abRates[bases] = old and (old * 0.8 + rate * 0.2) or rate
end

---------------------------------------------------------------- prediction
-- s = { alliance, horde, max, basesA, basesH }. Returns nil when nobody scores, else
-- { winner = "Alliance"/"Horde"/"tie", seconds, finalA, finalH, rateA, rateH }.
function AB.Predict(s)
  local max = s.max or AB.MAX
  local rateA, rateH = AB.Rate(s.basesA), AB.Rate(s.basesH)
  local tA = (s.alliance >= max and 0) or (rateA > 0 and (max - s.alliance) / rateA) or math.huge
  local tH = (s.horde >= max and 0) or (rateH > 0 and (max - s.horde) / rateH) or math.huge
  if tA == math.huge and tH == math.huge then
    return nil
  end
  local seconds = math.min(tA, tH)
  local winner = (math.abs(tA - tH) < 0.5 and "tie") or (tA < tH and "Alliance") or "Horde"
  return {
    winner = winner,
    seconds = seconds,
    finalA = math.min(max, math.floor(s.alliance + rateA * seconds + 0.5)),
    finalH = math.min(max, math.floor(s.horde + rateH * seconds + 0.5)),
    rateA = rateA,
    rateH = rateH,
  }
end

-- The fewest bases a team must hold from now on (the other team holding the rest) to win; nil when
-- even 5 is not enough.
function AB.BasesToWin(s, team)
  for bases = 1, 5 do
    local test = { alliance = s.alliance, horde = s.horde, max = s.max }
    if team == "Alliance" then
      test.basesA, test.basesH = bases, 5 - bases
    else
      test.basesA, test.basesH = 5 - bases, bases
    end
    local p = AB.Predict(test)
    if p and p.winner == team then
      return bases
    end
  end
  return nil
end

---------------------------------------------------------------- the loop
function AB.Update()
  local inside = AB.InArathi()
  if not inside then
    if state.active then
      state.active = false
      state.bases = {}
      last = {}
      ns.Events.Fire("ArathiBasinChanged")
    end
    return
  end
  state.active = true
  local t = Now()
  local bases = ReadBases()
  state.readBases = bases ~= nil
  local countA, countH = 0, 0
  for _, key in ipairs(AB.BASES) do
    local new = bases and bases[key] or { owner = nil, assault = nil }
    local old = state.bases[key]
    if not old or old.owner ~= new.owner or old.assault ~= new.assault then
      new.since = t
    else
      new.since = old.since
    end
    state.bases[key] = new
    if new.owner == "Alliance" then
      countA = countA + 1
    elseif new.owner == "Horde" then
      countH = countH + 1
    end
  end
  local scores = ReadScores()
  if scores then
    state.alliance, state.horde, state.max = scores.alliance or 0, scores.horde or 0, scores.max or AB.MAX
    -- The bases: the map's count; the score texts' count when the map says nothing.
    if not state.readBases and scores.basesA then
      countA, countH = scores.basesA, scores.basesH or 0
    end
  end
  state.basesA, state.basesH = countA, countH
  if scores then
    Learn("Alliance", state.alliance, countA)
    Learn("Horde", state.horde, countH)
  end
  ns.Events.Fire("ArathiBasinChanged")
end

-- Seconds left on an assault (nil when the base is not under assault).
function AB.AssaultLeft(key)
  local b = state.bases[key]
  if not (b and b.assault and b.since) then
    return nil
  end
  return math.max(0, AB.CAPTURE - (Now() - b.since))
end

local looping = false
local function Loop()
  AB.Update()
  if state.active then
    ns.Events.After(1, Loop, "ab")
  else
    looping = false
  end
end

function AB.Start()
  if looping then
    return
  end
  if AB.InArathi() then
    looping = true
    Loop()
  end
end

for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "UPDATE_BATTLEFIELD_STATUS" }) do
  ns.Events.OnGame(event, function()
    ns.Events.After(1, AB.Start, "ab start")
  end)
end
ns.Events.On("Ready", AB.Start)

-- /pvpd ab debug: what the game gives us here, to fix the reading on this client.
function AB.Debug(print)
  print("in Arathi Basin: " .. tostring(AB.InArathi()))
  local W = rawget(_G, "C_UIWidgetManager")
  if W and W.GetTopCenterWidgetSetID then
    local setID = Call(W.GetTopCenterWidgetSetID)
    for _, widget in ipairs(setID and Call(W.GetAllWidgetsBySetID, setID) or {}) do
      local bar = Call(W.GetDoubleStatusBarWidgetVisualizationInfo, widget.widgetID)
      local info = Call(W.GetIconAndTextWidgetVisualizationInfo, widget.widgetID)
      print(string.format("widget %s type %s bar %s/%s-%s/%s text %s", tostring(widget.widgetID), tostring(widget.widgetType),
        tostring(bar and bar.leftBarValue), tostring(bar and bar.leftBarMax), tostring(bar and bar.rightBarValue),
        tostring(bar and bar.rightBarMax), tostring(info and info.text)))
    end
  end
  local mapID = C_Map and Call(C_Map.GetBestMapForUnit, "player")
  local poi = rawget(_G, "C_AreaPoiInfo")
  if poi and mapID then
    for _, id in ipairs(Call(poi.GetAreaPOIForMap, mapID) or {}) do
      local info = Call(poi.GetAreaPOIInfo, mapID, id)
      if info then
        print(string.format("poi %s: %s tex %s atlas %s desc %s", tostring(id), tostring(info.name),
          tostring(info.textureIndex), tostring(info.atlasName), tostring(info.description)))
      end
    end
  end
  print(string.format("now: A %d (%d bases) H %d (%d bases)", state.alliance, state.basesA, state.horde, state.basesH))
end
