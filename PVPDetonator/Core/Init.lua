-- PvP Detonator: start. Loads the saved data when the addon loads, then fires "Ready" once the
-- character is in the world. Slash commands: /pvpd (or /pvpdetonator).
local addonName, ns = ...

local L = ns.L

ns.Events.OnGame("ADDON_LOADED", function(name)
  if name ~= addonName then
    return
  end
  ns.DB.Init()
end)

local ready = false
ns.Events.OnGame("PLAYER_LOGIN", function()
  if not ns.DB.char then
    ns.DB.Init()
  end
  if ready then
    return
  end
  ready = true
  ns.Events.Fire("Ready")
end)

-- The game blocked something in our name ("blocked from an action only available to the Blizzard
-- UI"). The game's window does not say what: we print the function's name and keep the last 10
-- (/pvpd blocked), so the cause can be found.
local function OnBlocked(event, who, what)
  if who ~= addonName then
    return
  end
  local entry = {
    event = event, fn = tostring(what), at = date("%d/%m %H:%M:%S"),
    zone = GetRealZoneText and GetRealZoneText() or "?",
    combat = InCombatLockdown and InCombatLockdown() or false,
    window = ns.Shell and ns.Shell.IsShown and ns.Shell.IsShown() or false,
    -- This handler runs inside the game's event: the part of ours that ran just before is the cause.
    during = ns.Events.outer or "-",
  }
  -- Where the game stopped us: the call stack, when the game tells it at once.
  local stack = rawget(_G, "debugstack")
  if type(stack) == "function" then
    local ok, text = pcall(stack, 2, 16, 0)
    if ok and type(text) == "string" then
      entry.stack = text:sub(1, 1500)
    end
  end
  if ns.DB.db then
    ns.DB.db.blocked = ns.DB.db.blocked or {}
    table.insert(ns.DB.db.blocked, 1, entry)
    while #ns.DB.db.blocked > 10 do
      table.remove(ns.DB.db.blocked)
    end
  end
  ns.Util.Print(string.format(L["BLOCKED_MSG"], entry.fn, entry.zone, entry.combat and L["YES"] or L["NO"]))
end
ns.Events.OnGame("ADDON_ACTION_FORBIDDEN", function(who, what) OnBlocked("forbidden", who, what) end)
ns.Events.OnGame("ADDON_ACTION_BLOCKED", function(who, what) OnBlocked("blocked", who, what) end)
-- Debug lines only when you ask for them (/pvpd debug).
function ns.Debug(text)
  if ns.DB.db and ns.DB.db.config.debug then
    ns.Util.Print("|cff888888" .. tostring(text) .. "|r")
  end
end

-- /pvpd quests -> the marks of each battleground: won, have, given; and the mark quests seen.
local function SlashQuests()
  for _, m in ipairs(ns.Marks.LIST) do
    local s = ns.Currency.MarkSummary(m.key)
    ns.Util.Print(string.format(L["QUESTS_LINE"], ns.Marks.Name(m.key), s.total, s.have, s.given, s.quests))
  end
  for _, q in ipairs(ns.Quests.List()) do
    ns.Util.Print("  " .. q.title .. ": " .. q.count .. "x")
  end
end

local function Slash(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local quests = msg:match("^quests%s*(.*)$") or msg:match("^quest%s*(.*)$")
  local record = msg:match("^record%s*(.*)$") or msg:match("^placar%s*(.*)$")
  if quests then
    SlashQuests(quests)
  elseif record then
    -- /pvpd record <bg> <wins> <losses> <left>: your real totals for one battleground.
    local key, w, l, left = record:match("^(%a+)%s+(%d+)%s+(%d+)%s*(%d*)$")
    if key and ns.Matches.SetTotals(key, w, l, left ~= "" and left or 0) then
      local s = ns.Matches.Summary(key)
      ns.Util.Print(ns.Marks.Name(key) .. ": " .. string.format(L["WLL_LINE"], s.wins, s.losses, s.left))
    else
      for _, m in ipairs(ns.Marks.LIST) do
        local s = ns.Matches.Summary(m.key)
        ns.Util.Print(ns.Marks.Name(m.key) .. ": " .. string.format(L["WLL_LINE"], s.wins, s.losses, s.left))
      end
      ns.Util.Print(L["RECORD_HELP"])
    end
  elseif msg == "" then
    ns.Shell.Toggle()
  elseif msg == "matches" or msg == "partidas" then
    ns.Shell.Show("matches")
  elseif msg == "currency" or msg == "moedas" then
    ns.Shell.Show("currency")
  elseif msg == "rank" then
    ns.Shell.Show("rank")
  elseif msg == "gear" then
    ns.Shell.Show("gear")
  elseif msg == "minimap" then
    ns.MinimapButton.SetShown(not ns.DB.Config("showMinimap"))
  elseif msg == "debug" then
    ns.DB.db.config.debug = not ns.DB.db.config.debug
    ns.Util.Print("debug " .. (ns.DB.db.config.debug and "on" or "off"))
  elseif msg == "cpu reset" then
    ns.Events.ResetCost()
    ns.Util.Print(L["CPU_RESET"])
  elseif msg == "cpu" then
    ns.Util.Print(L["CPU_TITLE"])
    for _, row in ipairs(ns.Events.Top(10)) do
      ns.Util.Print(string.format("  %s: %.0f ms, %d calls, max %.1f ms", row.name, row.ms, row.calls, row.max))
    end
  elseif msg == "blocked" then
    local list = ns.DB.db and ns.DB.db.blocked or {}
    if #list == 0 then
      ns.Util.Print(L["BLOCKED_NONE"])
    end
    for _, e in ipairs(list) do
      ns.Util.Print(string.format("  %s  %s: %s (%s%s%s) during: %s", e.at, e.event, e.fn, e.zone,
        e.combat and ", combat" or "", e.window and ", window open" or "", tostring(e.during)))
    end
  elseif msg == "healers" then
    ns.HealerMarks.Toggle()
  elseif msg == "timers" or msg == "timer" then
    ns.TimerPanel.ToggleSetup()
  elseif msg == "timers debug" then
    ns.BGTimers.Debug(ns.Util.Print)
  elseif msg == "scan" then
    if ns.Rank.ScanAll() then
      local info = ns.Rank.Info()
      ns.Util.Print(string.format(L["SCAN_OK"], info.rank, ns.Util.Number(info.rp)))
    else
      ns.Util.Print(L["SCAN_NONE"])
      -- Show what we saw, so the rank lines of this client can be added.
      for _, line in ipairs(ns.Rank.lastLines or {}) do
        ns.Util.Print("  " .. line)
      end
    end
  elseif msg == "api" then
    -- Lists the game's PvP functions, to find the new rank API of WoW: Forever.
    local words = { "rank", "pvp", "honor", "season", "battle", "statistic" }
    local function Wanted(name)
      local lower = name:lower()
      for _, w in ipairs(words) do
        if lower:find(w, 1, true) then
          return true
        end
      end
      return false
    end
    local found = {}
    for name, value in pairs(_G) do
      if type(name) == "string" then
        if type(value) == "function" and (name:find("Rank", 1, true) or name:find("Statistic", 1, true)
          or name:find("Battlefield", 1, true)) then
          found[#found + 1] = name
        elseif type(value) == "table" and name:match("^C_") then
          for fname, fn in pairs(value) do
            if type(fn) == "function" and type(fname) == "string" and (Wanted(name) or Wanted(fname)) then
              found[#found + 1] = name .. "." .. fname
            end
          end
        end
      end
    end
    table.sort(found)
    ns.Util.Print("api (" .. #found .. "):")
    for i = 1, #found, 6 do
      print(table.concat(found, ", ", i, math.min(i + 5, #found)))
    end
  elseif msg == "status" then
    local amount = ns.Compat.GetHonor()
    local rank, rankName, progress = ns.Compat.GetRank()
    ns.Util.Print(string.format("honor=%s (currency id %s) rank=%s %s progress=%s bg=%s",
      tostring(amount), tostring(ns.Compat.HonorCurrencyID()), tostring(rank), tostring(rankName),
      tostring(progress), tostring(ns.Compat.ActiveBattleground())))
  else
    ns.Util.Print(L["SLASH_HELP"])
  end
end

SLASH_PVPDETONATOR1 = "/pvpd"
SLASH_PVPDETONATOR2 = "/pvpdetonator"
SlashCmdList["PVPDETONATOR"] = Slash
