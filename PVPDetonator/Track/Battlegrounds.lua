-- PvP Detonator: live state of the other battlegrounds (Arathi Basin has its own file).
--
--   Warsong Gulch: the captures of each team (0 to 3), who carries each flag (from the battleground
--     messages: the name is found in the scoreboard, so it works in every language), and the clock
--     when the game shows one.
--   Alterac Valley, Darkspear Islands and any other: the two scores of the top bar (reinforcements or
--     resources). We watch how fast each one moves. A score that goes down (reinforcements) loses at
--     0; a score that goes up (resources) wins at its maximum. Who gets there first, and when.
local _, ns = ...

local BG = {}
ns.Battlegrounds = BG

BG.INSTANCES = { [489] = "wsg", [30] = "av", [529] = "ab" }
BG.WSG_CAPS = 3
BG.WINDOW = 180 -- seconds of score history for the speed

local state = {
  key = nil,           -- "wsg", "av", "dsi", "other"
  active = false,
  alliance = 0, horde = 0, max = nil,
  timer = nil,         -- seconds left on the game's clock, when it shows one
  timerAt = nil,
  carrierA = nil,      -- the Alliance player who holds the Horde flag
  carrierH = nil,      -- the Horde player who holds the Alliance flag
  readScores = false,
}
BG.state = state

local history = { Alliance = {}, Horde = {} }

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

local function Clean(text)
  return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""))
end

---------------------------------------------------------------- where we are
-- The key of the battleground we are in ("wsg", "av", "dsi", "other"), or nil. Arathi Basin
-- returns "ab" (its own window code reads it).
function BG.Current()
  local name, instanceType, _, _, _, _, _, instanceID = Call(rawget(_G, "GetInstanceInfo"))
  if BG.INSTANCES[instanceID] then
    return BG.INSTANCES[instanceID]
  end
  if instanceType ~= "pvp" then
    return nil
  end
  local key = ns.Marks.KeyForName(ns.Compat.ActiveBattleground() or name)
  return key or "other"
end

---------------------------------------------------------------- reading texts
-- "1:05" or "5 min" or "Time remaining: 12 minutes" -> seconds, or nil.
function BG.ParseTimer(text)
  local clean = Clean(text)
  local m, s = clean:match("(%d+):(%d%d)")
  if m then
    return tonumber(m) * 60 + tonumber(s)
  end
  local mins = clean:match("(%d+)%s*[Mm][Ii][Nn]")
  if mins then
    return tonumber(mins) * 60
  end
  return nil
end

-- "2/3" -> 2, 3. "Reinforcements: 450" -> 450, nil. nil when there is no number.
function BG.ParseScore(text)
  local clean = Clean(text)
  local value, max = clean:match("(%d+)%s*/%s*(%d+)")
  if value then
    return tonumber(value), tonumber(max)
  end
  value = clean:match("(%d+)")
  return value and tonumber(value) or nil, nil
end

local function WidgetTexts()
  local texts = {}
  local W = rawget(_G, "C_UIWidgetManager")
  if not (W and W.GetTopCenterWidgetSetID and W.GetAllWidgetsBySetID) then
    return texts, nil
  end
  local setID = Call(W.GetTopCenterWidgetSetID)
  for _, widget in ipairs(setID and Call(W.GetAllWidgetsBySetID, setID) or {}) do
    local id = widget.widgetID
    local bar = Call(W.GetDoubleStatusBarWidgetVisualizationInfo, id)
    if type(bar) == "table" and bar.leftBarMax and bar.leftBarMax > 0 and bar.leftBarValue then
      return texts, { alliance = bar.leftBarValue, horde = bar.rightBarValue or 0, max = bar.leftBarMax }
    end
    for _, getter in ipairs({ "GetIconAndTextWidgetVisualizationInfo", "GetTextWithStateWidgetVisualizationInfo" }) do
      local info = Call(W[getter], id)
      if type(info) == "table" and info.text and info.text ~= "" then
        texts[#texts + 1] = info.text
        break
      end
    end
  end
  return texts, nil
end

-- { alliance, horde, max, timer } or nil.
function BG.ReadScores()
  local texts, bar = WidgetTexts()
  if bar then
    return bar
  end
  if #texts < 2 then
    texts = {}
    local count = tonumber(Call(rawget(_G, "GetNumWorldStateUI"))) or 0
    for i = 1, count do
      local _, _, hidden, text = Call(rawget(_G, "GetWorldStateUIInfo"), i)
      if text and not hidden and text ~= "" then
        texts[#texts + 1] = text
      end
    end
  end
  local scores, timer = {}, nil
  for _, text in ipairs(texts) do
    local t = BG.ParseTimer(text)
    if t and not Clean(text):find("/", 1, true) then
      timer = timer or t
    else
      local value, max = BG.ParseScore(text)
      if value then
        scores[#scores + 1] = { value = value, max = max }
      end
    end
  end
  if #scores >= 2 then
    -- The first score text is the Alliance, the second the Horde.
    return { alliance = scores[1].value, horde = scores[2].value, max = scores[1].max, timer = timer }
  end
  return timer and { timer = timer } or nil
end

---------------------------------------------------------------- Warsong Gulch flags
-- The scoreboard: name -> "Alliance"/"Horde".
local roster = {}
local function ReadRoster()
  local count = tonumber(Call(rawget(_G, "GetNumBattlefieldScores"))) or 0
  for i = 1, count do
    local name, _, _, _, _, faction = Call(rawget(_G, "GetBattlefieldScore"), i)
    if type(name) == "string" then
      local short = name:match("^([^%-]+)") or name
      roster[short] = faction == 1 and "Alliance" or (faction == 0 and "Horde" or roster[short])
    end
  end
end
BG.roster = roster

local function FindName(message)
  local best
  for name in pairs(roster) do
    if message:find(name, 1, true) and (not best or #name > #best) then
      best = name
    end
  end
  if best then
    return best
  end
  -- Not in the scoreboard yet: the last word before "!" or "." (the messages end with the name).
  return message:match("([^%s%p][^%s!%.]*)%s*[!%.]%s*$")
end

local function Has(text, words)
  for _, w in ipairs(words) do
    if text:find(w, 1, true) then
      return true
    end
  end
  return false
end
local PICK = { "picked", "pega", "pegou", "apanh" }
local DROP = { "dropped", "derrub", "largad", "largou", "caiu" }
local CAPTURE = { "captur" }
local RETURN = { "returned", "devolv", "retorn" }
local RESET = { "placed", "colocad", "reposicionad" }

local function Other(team)
  return team == "Alliance" and "Horde" or "Alliance"
end
local function SetCarrier(team, name)
  if team == "Alliance" then
    state.carrierA = name
  else
    state.carrierH = name
  end
end

-- A battleground message. `side` is the team of the event's color ("Alliance", "Horde" or nil).
function BG.OnFlagMessage(message, side)
  if state.key ~= "wsg" or type(message) ~= "string" then
    return
  end
  local lower = message:lower()
  if Has(lower, RESET) then
    state.carrierA, state.carrierH = nil, nil
    ns.Events.Fire("BattlegroundChanged")
    return
  end
  local name = FindName(message)
  local team = (name and roster[name]) or side
  if Has(lower, CAPTURE) then
    -- The team that scored had the carrier: both flags go back home.
    state.carrierA, state.carrierH = nil, nil
  elseif Has(lower, RETURN) then
    -- A player returned their own flag: the other team no longer carries it.
    if team then
      SetCarrier(Other(team), nil)
    end
  elseif Has(lower, DROP) then
    if name and state.carrierA == name then
      state.carrierA = nil
    elseif name and state.carrierH == name then
      state.carrierH = nil
    elseif team then
      SetCarrier(team, nil)
    end
  elseif team and name and (Has(lower, PICK) or roster[name]) then
    SetCarrier(team, name)
  else
    return
  end
  ns.Events.Fire("BattlegroundChanged")
end

---------------------------------------------------------------- speed and prediction
local function Remember(team, value, t)
  local list = history[team]
  local lastOne = list[#list]
  if lastOne and lastOne.value == value then
    return
  end
  list[#list + 1] = { value = value, at = t }
  while #list > 2 and t - list[2].at > BG.WINDOW do
    table.remove(list, 1)
  end
end

-- Points per second of a team over the last minutes (negative when it goes down); nil when we do
-- not know yet (less than 30 seconds seen).
function BG.Speed(team)
  local list = history[team]
  local first, lastOne = list[1], list[#list]
  if not first or not lastOne then
    return nil
  end
  local t = Now()
  local span = t - first.at
  if span < 30 then
    return nil
  end
  return (lastOne.value - first.value) / span
end

-- s = { alliance, horde, max, key, timer }; speeds = { Alliance = n, Horde = n } (per second).
-- Returns { winner, seconds, mode } or nil:
--   mode "caps"  Warsong Gulch: the leader (seconds = the clock, or nil)
--   mode "race"  the first team to reach the maximum wins
--   mode "drain" the first team to reach 0 loses
function BG.Predict(s, speeds)
  if s.key == "wsg" then
    local caps = s.max or BG.WSG_CAPS
    if s.alliance >= caps or s.horde >= caps then
      return { winner = s.alliance >= caps and "Alliance" or "Horde", seconds = 0, mode = "caps" }
    end
    local winner = (s.alliance > s.horde and "Alliance") or (s.horde > s.alliance and "Horde") or "tie"
    return { winner = winner, seconds = s.timer, mode = "caps" }
  end
  local rA, rH = speeds.Alliance, speeds.Horde
  if not rA and not rH then
    return nil
  end
  rA, rH = rA or 0, rH or 0
  if rA < 0 or rH < 0 then
    -- Reinforcements: the one that reaches 0 first loses.
    local tA = rA < 0 and s.alliance / -rA or math.huge
    local tH = rH < 0 and s.horde / -rH or math.huge
    if tA == math.huge and tH == math.huge then
      return nil
    end
    local seconds = math.min(tA, tH)
    local winner = (math.abs(tA - tH) < 1 and "tie") or (tA < tH and "Horde") or "Alliance"
    return { winner = winner, seconds = seconds, mode = "drain" }
  end
  local max = s.max
  if not max or max <= 0 then
    return nil
  end
  local tA = (s.alliance >= max and 0) or (rA > 0 and (max - s.alliance) / rA) or math.huge
  local tH = (s.horde >= max and 0) or (rH > 0 and (max - s.horde) / rH) or math.huge
  if tA == math.huge and tH == math.huge then
    return nil
  end
  local seconds = math.min(tA, tH)
  local winner = (math.abs(tA - tH) < 1 and "tie") or (tA < tH and "Alliance") or "Horde"
  return { winner = winner, seconds = seconds, mode = "race" }
end

function BG.Prediction()
  local timer = state.timer and state.timerAt and math.max(0, state.timer - (Now() - state.timerAt)) or nil
  return BG.Predict({
    key = state.key, alliance = state.alliance, horde = state.horde, max = state.max, timer = timer,
  }, { Alliance = BG.Speed("Alliance"), Horde = BG.Speed("Horde") })
end

---------------------------------------------------------------- the loop
local function Reset()
  state.alliance, state.horde, state.max = 0, 0, nil
  state.timer, state.timerAt = nil, nil
  state.carrierA, state.carrierH = nil, nil
  state.readScores = false
  state.askedAt = nil
  history.Alliance, history.Horde = {}, {}
  for k in pairs(roster) do
    roster[k] = nil
  end
end

function BG.Update()
  local key = BG.Current()
  if key == "ab" then
    key = nil -- Arathi Basin: Track/ArathiBasin.lua
  end
  if not key then
    if state.active then
      state.active = false
      state.key = nil
      Reset()
      ns.Events.Fire("BattlegroundChanged")
    end
    return
  end
  if state.key ~= key then
    Reset()
  end
  state.active, state.key = true, key
  local t = Now()
  local scores = BG.ReadScores()
  state.readScores = scores ~= nil and scores.alliance ~= nil
  if scores and scores.alliance then
    state.alliance, state.horde = scores.alliance, scores.horde or 0
    state.max = scores.max or (key == "wsg" and BG.WSG_CAPS) or state.max
    Remember("Alliance", state.alliance, t)
    Remember("Horde", state.horde, t)
  end
  if scores and scores.timer then
    state.timer, state.timerAt = scores.timer, t
  end
  -- The scoreboard (the names of the flag carriers): asked for every 10 seconds; it comes back with
  -- UPDATE_BATTLEFIELD_SCORE. Asking every second makes the whole UI work for nothing.
  if key == "wsg" and (not state.askedAt or t - state.askedAt >= 10) then
    state.askedAt = t
    if not next(roster) then
      ReadRoster()
    end
    Call(rawget(_G, "RequestBattlefieldScoreData"))
  end
  ns.Events.Fire("BattlegroundChanged")
end

local looping = false
local function Loop()
  BG.Update()
  if state.active then
    ns.Events.After(1, Loop, "bg")
  else
    looping = false
  end
end

function BG.Start()
  if looping then
    return
  end
  local key = BG.Current()
  if key and key ~= "ab" then
    looping = true
    Loop()
  end
end

for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "UPDATE_BATTLEFIELD_STATUS" }) do
  ns.Events.OnGame(event, function()
    ns.Events.After(1, BG.Start, "bg start")
  end)
end
ns.Events.On("Ready", BG.Start)

ns.Events.OnGame("CHAT_MSG_BG_SYSTEM_ALLIANCE", function(message) BG.OnFlagMessage(message, "Alliance") end)
ns.Events.OnGame("CHAT_MSG_BG_SYSTEM_HORDE", function(message) BG.OnFlagMessage(message, "Horde") end)
ns.Events.OnGame("CHAT_MSG_BG_SYSTEM_NEUTRAL", function(message) BG.OnFlagMessage(message, nil) end)
ns.Events.OnGame("UPDATE_BATTLEFIELD_SCORE", function()
  if state.key == "wsg" then
    ReadRoster()
  end
end)

-- /pvpd bgdebug: what the game gives us in this battleground.
function BG.Debug(print)
  print("battleground: " .. tostring(BG.Current()))
  local texts, bar = WidgetTexts()
  if bar then
    print(string.format("bar: A %s H %s max %s", tostring(bar.alliance), tostring(bar.horde), tostring(bar.max)))
  end
  for i, text in ipairs(texts) do
    print("widget text " .. i .. ": " .. Clean(text))
  end
  local count = tonumber(Call(rawget(_G, "GetNumWorldStateUI"))) or 0
  for i = 1, count do
    local _, _, hidden, text = Call(rawget(_G, "GetWorldStateUIInfo"), i)
    print("world state " .. i .. ": " .. Clean(text) .. (hidden and " (hidden)" or ""))
  end
  print(string.format("now: A %d H %d max %s timer %s carriers %s / %s", state.alliance, state.horde,
    tostring(state.max), tostring(state.timer), tostring(state.carrierA), tostring(state.carrierH)))
end
