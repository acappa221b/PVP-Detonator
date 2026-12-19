-- PvP Detonator: a fake game client for a smoke test (no game needed).
-- Run: luajit tools/smoke.lua PVPDetonator [enUS|ptBR]
-- Loads every file of the TOC like the game, logs in, opens every screen, plays a fake
-- battleground (win, honor, marks), buys an item, and gets a tracked item. Ends with "ALL OK".
local dir = arg[1] or "PVPDetonator"
local locale = arg[2] or "enUS"

---------------------------------------------------------------- fake world state
local world = {
  honor = 1000, items = {}, bgStatus = nil, winner = nil, rank = 7, progress = 0.4,
  merchant = { [1] = { link = "|cffa335ee|Hitem:275240::::::::60:::::|h[Premier Emboldened Wrist Seal]|h|r", honor = 1200 } },
}

---------------------------------------------------------------- fake frames
local frames = {}
local Object = {}
Object.__index = function(self, key)
  local v = rawget(Object, key)
  if v ~= nil then return v end
  return function() end -- any unknown method: does nothing
end

local function New(kind, parent)
  local o = setmetatable({ kind = kind, shown = true, scripts = {}, text = "", parent = parent, w = 100, h = 100 }, Object)
  frames[#frames + 1] = o
  return o
end

function Object:GetObjectType() return self.kind end
function Object:CreateTexture() return New("Texture", self) end
function Object:CreateFontString() return New("FontString", self) end
function Object:SetScript(name, fn) self.scripts[name] = fn end
function Object:GetScript(name) return self.scripts[name] end
function Object:HookScript(name, fn)
  local old = self.scripts[name]
  self.scripts[name] = function(...) if old then old(...) end fn(...) end
end
function Object:Show() self.shown = true if self.scripts.OnShow then self.scripts.OnShow(self) end end
function Object:Hide() self.shown = false end
function Object:SetShown(on) if on then self:Show() else self:Hide() end end
function Object:IsShown() return self.shown end
function Object:IsVisible() return self.shown end
function Object:SetText(t) self.text = t == nil and "" or tostring(t) end
function Object:GetText() return self.text end
function Object:Insert(t) self.text = self.text .. t end
function Object:SetFormattedText(f, ...) self.text = string.format(f, ...) end
function Object:GetStringWidth() return #tostring(self.text) * 6 end
function Object:SetWidth(w) self.w = w end
function Object:SetHeight(h) self.h = h end
function Object:SetSize(w, h) self.w, self.h = w, h end
function Object:GetWidth() return self.w end
function Object:GetHeight() return self.h end
function Object:GetFont() return "font", 12 end
function Object:GetFrameLevel() return 1 end
function Object:GetValue() return rawget(self, "value") or 0 end
function Object:SetValue(v) self.value = v if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end end
function Object:HasFocus() return false end
function Object:IsMouseOver() return false end
function Object:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function Object:GetCenter() return 100, 100 end
function Object:GetEffectiveScale() return 1 end
function Object:RegisterEvent(name) local e = rawget(self, "events") or {} rawset(self, "events", e) e[name] = true end

local eventFrames = {}
function CreateFrame(kind, name, parent)
  local f = New(kind, parent)
  eventFrames[#eventFrames + 1] = f
  if name then _G[name] = f end
  return f
end
function CreateFont(name) local f = New("Font") _G[name] = f return f end
UIParent = New("Frame")
Minimap = New("Frame")
GameTooltip = New("GameTooltip")
GameFontHighlight = New("Font")
UISpecialFrames = {}
SlashCmdList = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) print("[chat] " .. tostring(msg)) end }

local function Fire(event, ...)
  for _, f in ipairs(eventFrames) do
    local e = rawget(f, "events")
    if e and e[event] and f.scripts.OnEvent then
      f.scripts.OnEvent(f, event, ...)
    end
  end
end

-- Timers run when we say so.
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function RunTimers()
  for _ = 1, 10 do
    local list = timers
    timers = {}
    if #list == 0 then return end
    for _, fn in ipairs(list) do fn() end
  end
end

---------------------------------------------------------------- fake API
function debugprofilestop() return os.clock() * 1000 end
function GetLocale() return locale end
function GetBuildInfo() return "1.60.1", "99999", "Dec 2026", 16001 end
function GetRealmName() return "TestRealm" end
function UnitName() return "Tester" end
function UnitClass() return "Warrior", "WARRIOR" end
function UnitLevel() return 60 end
function UnitFactionGroup() return "Horde" end
function UnitPVPRank() return world.rank + 4 end
function GetPVPRankInfo(raw) return "Blood Guard", raw end
function GetPVPRankProgress() return world.progress end
function GetRealZoneText() return "Warsong Gulch" end
function GetCursorPosition() return 0, 0 end
function IsModifiedClick() return false end
function hooksecurefunc(name, fn)
  local old = _G[name]
  _G[name] = function(...) local a, b, c = old(...) fn(...) return a, b, c end
end
function date(f, t) return os.date(f, t) end
function time() return os.time() end
C_CurrencyInfo = {
  GetCurrencyInfo = function(id)
    if id == 1901 then return { name = "Honor", quantity = world.honor, maxQuantity = 25000, iconFileID = 1455894 } end
  end,
}
C_AddOns = {
  GetAddOnMetadata = function() return "0.1.0" end,
  IsAddOnLoaded = function(n) return n == "AtlasLootClassic" end,
  GetNumAddOns = function() return 2 end,
  GetAddOnInfo = function(i) if i == 1 then return "PVPDetonator", "PvP Detonator" end return "AtlasLootClassic", "|cff00ff00AtlasLoot|r" end,
}
AtlasLootClassicDB = { global = { Addons = { Favourites = { lists = { list1 = { [19364] = true, [12345] = "note" } } } } } }
local ITEMS = {
  [275240] = { "Premier Emboldened Wrist Seal", 4, "", 0, 0, "INVTYPE_NON_EQUIP_IGNORE", 15, 0 },
  [274444] = { "Greater Insignia of the Horde", 4, "INVTYPE_TRINKET", 4, 0 },
  [19364] = { "Ashkandi", 4, "INVTYPE_2HWEAPON", 2, 8 },
  [20558] = { "Warsong Gulch Mark of Honor", 1, "", 15, 0 },
}
function GetItemInfo(id)
  id = tonumber(id) or tonumber(tostring(id):match("item:(%d+)"))
  local d = ITEMS[id]
  if not d then return nil end
  return d[1], "|cffa335ee|Hitem:" .. id .. "|h[" .. d[1] .. "]|h|r", d[2], 60, 60, "Armor", "Misc", 1, d[3], 134400, 0, d[4], d[5]
end
function GetItemIcon() return 134400 end
function GetItemCount(id) return world.items[id] or 0 end
C_Container = {
  GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end,
  GetContainerItemLink = function() if (world.items[20558] or 0) > 0 then return "|cffffffff|Hitem:20558|h[Warsong Gulch Mark of Honor]|h|r" end end,
  GetContainerItemInfo = function() return { stackCount = world.items[20558] or 0 } end,
}
function GetInventoryItemLink() return nil end
function GetMaxBattlefieldID() return 1 end
function GetBattlefieldStatus() if world.bgStatus then return world.bgStatus, "Warsong Gulch" end return "none" end
function GetBattlefieldWinner() return world.winner end
function GetBattlefieldInstanceRunTime() return 754000 end
function GetNumBattlefieldScores() return 1 end
function GetBattlefieldScore() return "Tester", 5, 22, 3, 400 end
function GetMerchantItemLink(i) return world.merchant[i].link end
function GetMerchantItemInfo() return "x", 134400, 0, 1 end
function GetMerchantItemCostInfo() return 1 end
function GetMerchantItemCostItem(i) return 1455894, world.merchant[i].honor, "|Hcurrency:1901|h[Honor]|h", "Honor" end
world.quest = { title = "", items = {} }
function GetTitleText() return world.quest.title end
function GetNumQuestItems() return #world.quest.items end
function GetQuestItemInfo(_, i) local q = world.quest.items[i] return q[1], 134400, q[2] end
function GetQuestItemLink() return nil end
function GetQuestReward() end
function BuyMerchantItem() C_Timer.After(0.2, function() world.honor = world.honor - 1200 world.items[275240] = 1 end) end

---------------------------------------------------------------- load the TOC
local ns = {}
local toc = assert(io.open(dir .. "/PVPDetonator.toc", "r"))
for line in toc:lines() do
  line = line:gsub("\r", "")
  if line ~= "" and not line:match("^##") and not line:match("^#") then
    local path = dir .. "/" .. line:gsub("\\", "/")
    local chunk = assert(loadfile(path))
    chunk("PVPDetonator", ns)
    -- WoW Forever blocks addons that listen to the combat log ("blocked from an action").
    local f = assert(io.open(path, "r"))
    local src = f:read("*a")
    f:close()
    for codeLine in src:gmatch("[^\n]+") do
      local code = codeLine:gsub("%-%-.*$", "")
      assert(not code:find("COMBAT_LOG_EVENT", 1, true), "never listen to the combat log: " .. line)
    end
  end
end
toc:close()

local function Check(cond, msg)
  if not cond then error("FAILED: " .. msg, 2) end
  print("ok  " .. msg)
end

Fire("ADDON_LOADED", "PVPDetonator")
Fire("PLAYER_LOGIN")
RunTimers()
Check(PVPDETONATOR_DB and ns.DB.char, "saved data made")
-- Login stays light: the BiS data is still in pieces; one piece compiles at a time.
Check(type(ns.BiSChunks) == "table" and #ns.BiSChunks >= 30 and not ns.BiS.Loaded() and ns.BiSData == nil,
  "BiS: data still in pieces after login")
ns.BiS.LoadNext()
Check(ns.BiSData and ns.BiSData.specs and ns.BiSChunks and ns.BiSChunks[1] == false, "BiS: one piece compiled (the lists)")
Check(ns.BiS.HasData() and ns.BiSChunks ~= nil, "BiS: HasData does not compile the rest")
local cpuNames = {}
for _, row in ipairs(ns.Events.Top(50)) do cpuNames[row.name] = row end
Fire("ADDON_ACTION_FORBIDDEN", "OtherAddon", "CastSpellByName()")
Fire("ADDON_ACTION_FORBIDDEN", "PVPDetonator", "UNKNOWN()")
Check(ns.DB.db.blocked and #ns.DB.db.blocked == 1 and ns.DB.db.blocked[1].fn == "UNKNOWN()", "blocked: our blocked action is kept, others ignored")
ns.Events.Run("timer culprit", function() Fire("ADDON_ACTION_FORBIDDEN", "PVPDetonator", "UNKNOWN()") end)
Check(ns.DB.db.blocked[1].during == "timer culprit", "blocked: the part that ran is kept (" .. tostring(ns.DB.db.blocked[1].during) .. ")")
Check(cpuNames["PLAYER_LOGIN"] and cpuNames["PLAYER_LOGIN"].calls >= 1, "cpu: handlers are timed")
Check(ns.Currency.HonorSummary().have == 1000, "honor read (1000)")
Check(ns.Rank.Info().rank == 7, "rank read (7)")
Check(ns.Rank.Info().rp == 8400 + math.floor(0.4 * 1800 + 0.5), "RP estimate")

-- Every screen opens.
for _, id in ipairs({ "overview", "matches", "currency", "rank", "gear" }) do
  ns.Shell.Show(id)
  RunTimers()
  Check(ns.Shell.selected == id, "screen " .. id .. " opens")
end

-- A battleground: in, win, honor and marks, out.
world.bgStatus = "active"
Fire("UPDATE_BATTLEFIELD_STATUS")
RunTimers()
Check(ns.Matches.Current() ~= nil, "match started")
world.honor = world.honor + 400
Fire("CURRENCY_DISPLAY_UPDATE")
world.winner = 0 -- Horde
Fire("UPDATE_BATTLEFIELD_SCORE")
world.bgStatus = nil
Fire("UPDATE_BATTLEFIELD_STATUS")
RunTimers()
world.items[20558] = 3
Fire("BAG_UPDATE_DELAYED")
RunTimers()
local match = ns.Matches.List()[1]
Check(match and match.result == "win", "match saved as a win")
Check(match.honor == 400, "match honor 400")
Check(match.marks.wsg == 3, "match got 3 WSG marks")
Check(ns.Matches.Summary().wins == 1, "summary wins 1")
Check(ns.Currency.MarkSummary("wsg").have == 3, "WSG marks counted")

-- A purchase with Honor, then tracking it shows it as obtained.
ns.GearTracker.Toggle(274444)
BuyMerchantItem(1, 1)
RunTimers()
Check(#ns.Purchases.List() == 1 and ns.Purchases.List()[1].honor == 1200, "purchase saved with 1200 honor")
Check(ns.Purchases.Summary().honorOwned == 1200, "invested in owned gear 1200")
world.items[274444] = 1
Fire("BAG_UPDATE_DELAYED")
RunTimers()
Check(ns.GearTracker.State(274444) == "have", "tracked trinket is green (have)")
world.items[275240] = 0
Check(ns.Purchases.Summary().honorOwned == 0, "deleted item no longer counts as invested")

-- Loot addon lists and text import.
local n = 0 for _ in pairs(ns.LootAddons.ReadLists()) do n = n + 1 end
Check(n == 2 and ns.DB.char.imported[19364] ~= nil, "read 2 items from AtlasLoot favourites (at login)")
Check(ns.GearTracker.AddFromText("i:19364,i:20558", true) == 2, "import text adds 2")
Check(#ns.LootAddons.Detect() == 1, "AtlasLoot detected")

-- Mark quests: one seen by its required items, one by its title, old ones typed in.
world.quest = { title = "Conquering Arathi Basin", items = { { "Arathi Basin Mark of Honor", 3 } } }
Fire("QUEST_COMPLETE")
Fire("QUEST_TURNED_IN", 8392)
local ab = ns.Currency.MarkSummary("ab")
Check(ab.quests == 1 and ab.questMarks == 3, "AB quest turn-in counted (3 marks)")
world.quest = { title = "Invaders of Alterac Valley", items = {} }
Fire("QUEST_COMPLETE")
GetQuestReward(1)
RunTimers()
Check(ns.Currency.MarkSummary("av").quests == 1, "AV quest counted by title and Complete click")

SlashCmdList.PVPDETONATOR("quests")

-- Rank from the game's PvP window (the old API gives rank 0 on WoW: Forever).
world.rank, world.progress = 0, nil
local window = New("Frame")
local texts = { "Season 1", "Rank 2 - Grunt", "Rank Points: 225 / 1050", "Total Rank Progress: 1875 / 16600",
  "Cap increase this week: 4450", "Next Rewards at Rank 3" }
function window:GetRegions()
  local out = {}
  for _, t in ipairs(texts) do local fs = New("FontString") fs.text = t out[#out + 1] = fs end
  return unpack(out)
end
Check(ns.Rank.ParseTexts({ "Rank 3" }) == nil, "spell 'Rank 3' is not a PvP rank")
local colored = ns.Rank.ParseTexts({ "|cffffd100Rank Points:|r 225 / 1050",
  "Each week...\nTotal Rank Progress: |cffffffff1875|r / 16600\nCap increase this week: 4450" })
Check(colored and colored.rpIn == 225 and colored.rpTotal == 1875 and colored.capWeek == 4450, "rank text with colors and new lines")
Check(ns.Rank.ScanFrame(window), "PvP window read")
ns.Rank.Read()
local info = ns.Rank.Info()
Check(info.rank == 2 and info.rp == 1875 and info.exact, "rank 2 with 1875 RP from the window")
Check(info.rpLeft == 825 and info.nextRank == 3, "825 RP left to rank 3")
Check(info.rpCap == 16600 and info.capWeek == 4450, "weekly cap read")
SlashCmdList.PVPDETONATOR("scan")
SlashCmdList.PVPDETONATOR("api")

-- Your real totals (matches from before the addon). The addon saw 1 WSG win.
SlashCmdList.PVPDETONATOR("record wsg 1 4 1")
local w = ns.Matches.Summary("wsg")
Check(w.wins == 1 and w.losses == 4 and w.left == 1, "WSG totals 1 / 4 / 1")local wm = ns.Currency.MarkSummary("wsg")
Check(wm.total == 7 and wm.have == 3 and wm.given == 4, "WSG marks: 1 win x3 + 4 losses x1 = 7 won, 3 have, 4 given")
Check(ns.Currency.MarkSummary("ab").total == 0, "AB: no games yet = 0 marks won")
ns.Matches.SetTotals("ab", 1, 0, 0)
ns.Matches.SetTotals("av", 1, 2, 0)
local all = ns.Matches.Summary()
Check(all.wins == 3 and all.losses == 6 and all.left == 1 and all.matches == 10, "all totals 3 / 6 / 1 (10 games)")
SlashCmdList.PVPDETONATOR("record")
-- Mercenary mode: your team is the other faction; the winner is your team.
function GetBattlefieldArenaFaction() return 1 end -- you fight for the Alliance
world.winner = nil
world.bgStatus = "active"
Fire("UPDATE_BATTLEFIELD_STATUS")
RunTimers()
world.winner = 1
Fire("UPDATE_BATTLEFIELD_SCORE")
world.bgStatus = nil
Fire("UPDATE_BATTLEFIELD_STATUS")
RunTimers()
Check(ns.Matches.List()[1].result == "win", "mercenary win counted as a win")
Check(ns.Matches.Summary("wsg").wins == 2, "WSG wins 2 after one more win")
GetBattlefieldArenaFaction = nil
-- WoW: Forever's own API: the scoreboard is secret until the match ends; rank points are a faction.
do
  local SECRET = setmetatable({}, { __lt = function() error("secret") end, __le = function() error("secret") end,
    __concat = function() error("secret") end })
  issecretvalue = function(v) return v == SECRET end
  local oldScore, oldRun = GetBattlefieldScore, GetBattlefieldInstanceRunTime
  GetBattlefieldScore = nil
  GetBattlefieldInstanceRunTime = function() return 0 end
  UnitGUID = function() return "Player-1" end
  local open, points, requests = false, 600, 0
  RequestBattlefieldScoreData = function() requests = requests + 1 end
  C_PvP = { GetActiveMatchDuration = function() return 0 end,
    GetScoreInfoByPlayerGuid = function()
      local function V(n) return open and n or SECRET end
      return { name = "Tester", faction = 0, classToken = "WARRIOR", killingBlows = V(7), honorableKills = V(31),
        deaths = V(0), honorGained = V(400), damageDone = V(9), healingDone = V(0) }
    end }
  C_PvP.GetScoreInfo = C_PvP.GetScoreInfoByPlayerGuid
  local TOTAL = { [3] = 2700, [4] = 3900, [5] = 5250, [11] = 16600 }
  C_MajorFactions = {
    GetMajorFactionProgressionInfo = function(id)
      if id == 2800 then
        return { renownLevel = 4, renownReputationEarned = points, renownLevelThreshold = 1350, maxLevel = 14,
          currentWeekProgressiveMaxLevel = 11, previousWeekProgressiveMaxLevel = 5 }
      end
    end,
    GetTotalReputationForRenownLevel = function(_, level) return TOTAL[level] or 0 end,
  }
  ns.Rank.Read()
  local r = ns.Rank.Info()
  Check(r.rank == 4 and r.rp == 4500 and r.exact and r.rpLeft == 750, "Forever: exact rank points from the game")
  Check(r.rpCap == 16600 and r.capWeek == 11350, "Forever: weekly cap from the game")
  world.winner, world.bgStatus = nil, "active"
  Fire("UPDATE_BATTLEFIELD_STATUS")
  RunTimers()
  Check(ns.Compat.MyScore() == nil, "Forever: hidden score is not read")
  Check(ns.Compat.ScoreRow(1).healing == nil, "Forever: hidden healing is not read")
  ns.Healers.ReadScore()
  world.winner = 0
  Fire("UPDATE_BATTLEFIELD_SCORE")
  Check(ns.Matches.Current().result == "win" and ns.Matches.Current().kb == nil, "Forever: won, score still hidden")
  open = true
  Fire("PVP_MATCH_COMPLETE", 0, 886)
  RunTimers()
  Check(requests > 0, "Forever: asks for the final score")
  points = 700
  Fire("UPDATE_FACTION")
  RunTimers()
  world.bgStatus = nil
  Fire("UPDATE_BATTLEFIELD_STATUS")
  RunTimers()
  points = 725
  Fire("UPDATE_FACTION")
  RunTimers()
  local m = ns.Matches.List()[1]
  Check(m.kb == 7 and m.hk == 31 and m.deaths == 0, "Forever: kills and deaths saved when the match ends")
  Check(m.duration == 886, "Forever: match time from the game")
  Check(m.rp == 125, "Forever: rank points of the match, also just after it")
  Check(ns.Matches.Duration({ at = 100, closedAt = 700, duration = 0 }) == 600, "old matches with 0:00 get a time")
  ns.Shell.Show("matches")
  RunTimers()
  -- Put the old client back.
  table.remove(ns.Matches.List(), 1)
  C_PvP, C_MajorFactions, issecretvalue, UnitGUID = nil, nil, nil, nil
  GetBattlefieldScore, GetBattlefieldInstanceRunTime = oldScore, oldRun
  ns.Rank.Read()
  Check(ns.Rank.Info().rank == 4 and ns.Rank.Info().rp == 4625, "Forever: the last exact points stay when the game is not ready")
end
-- The cost of the list.
ns.GearTracker.Toggle(272699)
local cost = ns.GearTracker.CostLeft()
Check(cost.items >= 1 and cost.honor >= 4500 and cost.marks.ab == 10, "cost left of the list")

-- PvP sets: 8 blue pieces (59,200 Honor) and 8 epic pieces (seals: 16,650 Honor).
local blue, epic, honorBlue, honorEpic = ns.Gear.SetItems("WARRIORHordeblue"), ns.Gear.SetItems("WARRIORHordeepic"), 0, 0
for _, it in ipairs(blue) do honorBlue = honorBlue + it.honor end
for _, it in ipairs(epic) do honorEpic = honorEpic + it.honor end
Check(#blue == 8 and #epic == 8 and honorBlue == 59200 and honorEpic == 16650, "Warrior Horde set: 8 + 8 pieces, 59,200 + 16,650 Honor")
Check(ns.Gear.BY_ID[271903] == nil and ns.Gear.BY_ID[272061] == nil, "Darkspear mana trinkets are not PvP rewards")
Check(ns.Gear.CanUse(272480, "MAGE", "Horde") == false and ns.Gear.CanUse(272507, "WARRIOR", "Alliance") == false, "set pieces: class and faction")

-- PvP BiS data of our own (Data/BiS.lua): every class, lists, sources.
Check(ns.BiS.HasData(), "BiS data loaded")
local specCount = 0
for _, class in ipairs(ns.BiS.CLASS_ORDER) do
  local n = #ns.BiS.Specs(class)
  Check(n >= 3, "BiS specs for " .. class)
  specCount = specCount + n
end
Check(specCount >= 27, "BiS: every spec (" .. specCount .. ")")
local arms = ns.BiS.List("warrior-arms", "Horde", "pvp")
Check(#arms > 17 and arms[1].pick and arms[1].slot == "head", "Arms Warrior Horde PvP list starts with the best head")
Check(#ns.BiS.List("warrior-arms", "Horde", "pvp0") > 0, "the no-rank list is there too")
for _, tier in ipairs(ns.BiS.VARIANTS) do
  Check(#ns.BiS.List("warrior-arms", "Horde", tier) > 17, "Arms Warrior tier " .. tier)
end
local noRaid, raidLeft = ns.BiS.List("warrior-arms", "Horde", "pvp", true), 0
for _, r in ipairs(noRaid) do if ns.BiS.IsRaid(r.id) then raidLeft = raidLeft + 1 end end
Check(raidLeft == 0 and #noRaid > 0, "hide raid gear: no raid item left")
local pre = ns.BiS.List("warrior-arms", "Horde", "at60")
local preRaid = 0
for _, r in ipairs(pre) do if ns.BiS.IsRaid(r.id) then preRaid = preRaid + 1 end end
Check(preRaid == 0, "pre-raid tier has no raid gear")
Check(ns.BiS.Tier() == "pvp0" and ns.BiS.HideRaid(), "default tier: PvP with no rank, raid gear hidden")
-- Every PvP reward is in the catalog: The Unstoppable Force (Alterac Valley, Exalted).
Check(ns.GearTracker.Catalog()[19323] ~= nil, "Unstoppable Force is in the catalog")
Check(ns.BiS.CanUse(19323, "WARRIOR", "Horde") ~= false and ns.BiS.CanUse(19323, "MAGE", "Horde") == false, "two-hand mace: Warrior yes, Mage no")
Check(ns.BiS.CanUse(22672, "WARRIOR", "Horde") == false, "Alliance plate legs not for the Horde")
Check((ns.BiS.HowText(19323) or ""):find("Frostwolf Clan", 1, true) ~= nil, "Unstoppable Force: Frostwolf Clan reputation")
local found = false
for _, r in ipairs(ns.GearTracker.Filtered({ text = "unstoppable" })) do if r.id == 19323 then found = true end end
Check(found, "search finds The Unstoppable Force")
-- The complete gear catalog: thousands of items, every source.
Check(#ns.BiS.AllGear() > 9000, "complete gear catalog: " .. #ns.BiS.AllGear() .. " items")
local warriorGear = ns.GearTracker.Filtered({ list = { kind = "gear", cat = "all" }, usableOnly = true })
local dungeonGear = ns.GearTracker.Filtered({ list = { kind = "gear", cat = "dungeon" }, usableOnly = true })
local casterLeft = 0
for _, r in ipairs(warriorGear) do if ns.BiS.Item(r.id).cs then casterLeft = casterLeft + 1 end end
Check(#warriorGear > 1000 and #dungeonGear > 100 and casterLeft == 0, "Warrior gear: " .. #warriorGear .. " items, " .. #dungeonGear .. " from dungeons, no caster items")
Check(ns.BiS.Item(warriorGear[1].id).i >= ns.BiS.Item(warriorGear[#warriorGear].id).i, "best item level first")
local questGear = ns.GearTracker.Filtered({ list = { kind = "gear", cat = "quest" }, slot = "head" })
Check(#questGear > 10, "quest heads: " .. #questGear)
Check((ns.BiS.StatsText(19323) or ""):find("Str", 1, true) ~= nil or (ns.BiS.StatsText(19323) or ""):find("For", 1, true) ~= nil, "stats of The Unstoppable Force: " .. tostring(ns.BiS.StatsText(19323)))
ns.DB.SetConfig("gearList", "gear")
ns.DB.SetConfig("gearCat", "dungeon")
ns.Shell.Show("gear")
RunTimers()
ns.DB.SetConfig("gearList", nil)

-- Rank window with labels and numbers in separate texts, and "(Rank 2)".
local split = ns.Rank.ParseTexts({ "Grunt", "(Rank 2)", "Rank Points:", "225 / 1050", "Total Rank Progress:", "1,875 / 16,600", "Cap increase this week:", "4450" })
Check(split and split.rank == 2 and split.rpIn == 225 and split.rpTotal == 1875 and split.rpCap == 16600 and split.capWeek == 4450, "rank window in separate texts")
local where = ns.BiS.WhereText(19325, "Horde") or ""
Check(where:find("Grunnda Wolfheart", 1, true) ~= nil, "Horde vendor of Don Julio's Band: " .. where)
Check(ns.BiS.CanUse(272851, "WARRIOR", "Horde") == false, "Alliance R14 sword is not for the Horde")
Check(ns.GearTracker.NameOf(278475) == "Gorget of Remorse", "names from our data when the game has none")
local bisRows = ns.GearTracker.Filtered({ list = { kind = "bis", spec = "warrior-arms", variant = "pvp" } })
Check(#bisRows == #arms and bisRows[1].list.pick, "Gear list shows the BiS list")
ns.DB.SetConfig("gearList", "bis:mage-frost")
ns.DB.SetConfig("bisTier", "pvp10")
ns.Shell.Show("gear")
RunTimers()

-- AtlasLoot in the game: its BiS module is read from AtlasLoot.ItemDB.Storage.
AtlasLoot = { ItemDB = { Storage = { AtlasLootClassic_BiS = {
  __atlaslootdata = {},
  Rogue = { name = "Rogue Combat BiS", items = { { name = "Head", [1] = { { 1, 226829 }, { 2, "i13404" } } } } },
} } } }
C_AddOns.LoadAddOn = function() return true end
local ext = ns.LootAddons.ExternalLists(true)
Check(#ext == 1 and #ext[1].parts[1].ids == 2, "AtlasLoot BiS list read in the game")
local rogueRows = ns.GearTracker.Filtered({ list = { kind = "bis", spec = "rogue-combat", variant = "pvp0" } })
local rogueHas, rogueNames, rogueDup = {}, {}, 0
for _, r in ipairs(rogueRows) do
  rogueHas[r.id] = true
  local k = r.list.group .. "|" .. r.name
  if rogueNames[k] then rogueDup = rogueDup + 1 end
  rogueNames[k] = true
end
Check(rogueHas[226829] and rogueHas[13404], "AtlasLoot's Rogue list joins our Combat Rogue list (one list)")
Check(rogueDup == 0, "no name twice in a slot of the list")
Check(rogueRows[1].entry.from == "bis", "rows do not name the addon they come from")
ns.DB.SetConfig("gearList", "bis:rogue-combat")
ns.Shell.Show("gear")
RunTimers()
-- One row per item name: the same cape comes in 3 item levels.
local capes = 0
for _, r in ipairs(ns.GearTracker.Filtered({ list = { kind = "gear", cat = "all" }, text = "expeditionary's cape" })) do
  capes = capes + 1
  Check(ns.BiS.Item(r.id).i == 63, "the best copy of the cape is kept")
end
Check(capes == 1, "Expeditionary's Cape shows once (" .. capes .. ")")
local seenNames, pvpDup = {}, 0
for _, r in ipairs(ns.GearTracker.Filtered({})) do
  if seenNames[r.name:lower()] then pvpDup = pvpDup + 1 end
  seenNames[r.name:lower()] = true
end
Check(pvpDup == 0, "All PvP items: no name twice (" .. pvpDup .. ")")

-- The rank reader never reads a protected (forbidden) frame, and never a panel that is not a PvP window.
do
  local trapFrame = setmetatable({ IsForbidden = function() return true end }, { __index = function(_, k)
    error("read a forbidden frame: " .. tostring(k)) end })
  local okRead = pcall(ns.Rank.ScanFrame, trapFrame)
  Check(okRead, "rank reader: a forbidden frame is never read")
  local outer = New("Frame")
  local kids = { trapFrame }
  outer.GetChildren = function() return unpack(kids) end
  okRead = pcall(ns.Rank.ScanFrame, outer)
  Check(okRead, "rank reader: a forbidden child is skipped")
end

Check(ns.Marks.IDs("dsi")[274895], "Darkspear Islands Mark of Honor is known (its icon shows in the hub)")

-- Kills: the game's lifetime count, big on the overview.
GetPVPLifetimeStats = function() return 1234, 5, 0 end
GetPVPSessionStats = function() return 7, 0 end
ns.Kills.Read()
local kk = ns.Kills.Summary()
Check(kk.total == 1234 and kk.today == 7, "kills: 1234 for life, 7 today")
GetPVPLifetimeStats = function() return nil end
ns.Kills.Read()
Check(ns.Kills.Summary().total == 1234, "kills: the count stays when the game gives none")
ns.Shell.Show("overview")
RunTimers()


-- A BiS addon (SpecBisTooltip): its lines on the item tooltip are kept.
local oldNum, oldInfo, oldLoaded = C_AddOns.GetNumAddOns, C_AddOns.GetAddOnInfo, C_AddOns.IsAddOnLoaded
C_AddOns.GetNumAddOns = function() return 3 end
C_AddOns.GetAddOnInfo = function(i) if i == 3 then return "SpecBisTooltip", "SpecBisTooltip" end return oldInfo(i) end
C_AddOns.IsAddOnLoaded = function(n) return n == "SpecBisTooltip" or oldLoaded(n) end
GameTooltip.GetName = function() return "GameTooltip" end
GameTooltip.NumLines = function() return 3 end
GameTooltipTextLeft2 = New("FontString")
GameTooltipTextLeft2:SetText("|cff00ff00Arms|r BiS (Phase 1)")
GameTooltipTextLeft3 = New("FontString")
GameTooltipTextLeft3:SetText("Item Level 65")
ns.Widgets.ShowItemTooltip(GameTooltip, 19325)
local tip = ns.LootAddons.TooltipLines(19325)
Check(tip and #tip.lines == 1 and tip.lines[1] == "Arms BiS (Phase 1)", "BiS lines from SpecBisTooltip kept")
C_AddOns.GetNumAddOns, C_AddOns.GetAddOnInfo, C_AddOns.IsAddOnLoaded = oldNum, oldInfo, oldLoaded
ns.DB.SetConfig("gearList", nil)

-- In a battleground (for the healer marks).
GetInstanceInfo = function() return "Alterac Valley", "pvp", 0, "", 40, 0, false, 30 end
local abClock = 1000
GetTime = function() return abClock end

-- Enemy healers, from the scoreboard: an enemy healer class that heals a lot (more than it hits).
local HE = ns.Healers
HE.Clear()
ns.Healers.Refresh()
Check(ns.Healers.Active(), "Healers: on in a battleground")
local myFaction = ns.Compat.Faction() == "Horde" and 0 or 1
local SCORE = {
  { "Holyman-Realm", 1 - myFaction, "PALADIN", 2000, 25000 },
  { "Friend", myFaction, "PRIEST", 1000, 30000 },
  { "Smitey", 1 - myFaction, "PRIEST", 40000, 9000 },
  { "Fresh", 1 - myFaction, "DRUID", 100, 900 },
  { "Warry", 1 - myFaction, "WARRIOR", 1000, 8000 },
}
GetNumBattlefieldScores = function() return #SCORE end
GetBattlefieldScore = function(i)
  local r = SCORE[i]
  return r[1], 0, 0, 0, 0, r[2], 0, "Human", r[3], r[3], r[4], r[5]
end
HE.ReadScore()
Check(HE.Is("Holyman"), "Healers: an enemy paladin who heals a lot is marked")
Check(not HE.Is("Friend"), "Healers: friends are not marked")
Check(not HE.Is("Smitey"), "Healers: a priest who hits more than he heals is not marked")
Check(not HE.Is("Fresh"), "Healers: too little healing yet: not marked")
Check(not HE.Is("Warry"), "Healers: a warrior is never marked")
SCORE[4][5] = 12000
HE.ReadScore()
Check(HE.Is("Fresh"), "Healers: marked once the healing grows")
ns.Healers.Refresh()
Check(ns.Healers.Active(), "Healers: active in a battleground (worked out on zone change)")
local oldGII
local plate = New("Frame")
C_NamePlate = { GetNamePlateForUnit = function() return plate end, GetNamePlates = function() return { plate } end }
local oldUnitName = UnitName
UnitName = function() return "Fresh" end
UnitIsPlayer = function() return true end
UnitIsEnemy = function() return true end
UnitExists = function(unit) return unit == "nameplate1" end
ns.HealerMarks.UpdateUnit("nameplate1")
local healerMark = ns.HealerMarks.byUnit["nameplate1"]
Check(healerMark and healerMark:IsShown() and rawget(plate, "PVPDetonatorHealer") == nil,
  "Healers: the green cross shows on the name plate (kept in our own table)")
-- A friendly (protected) plate: touching it in any way is an error, like the game blocking the addon.
local trap = setmetatable({}, { __index = function() error("touched a protected plate") end })
C_NamePlate = { GetNamePlateForUnit = function() return trap end }
UnitIsEnemy = function() return false end
local okTrap = pcall(ns.HealerMarks.UpdateUnit, "nameplate2")
Check(okTrap and ns.HealerMarks.byUnit["nameplate2"] == nil, "Healers: a friendly plate is never touched")
ns.Healers.Refresh()
UnitIsEnemy = function() return true end
GetInstanceInfo, oldGII = function() return "Orgrimmar", "none", 0, "", 0, 0, false, 1 end, GetInstanceInfo
ns.Healers.Refresh()
okTrap = pcall(ns.HealerMarks.UpdateUnit, "nameplate2")
Check(okTrap, "Healers: outside battlegrounds no plate is touched at all")
GetInstanceInfo = oldGII
ns.Healers.Refresh()
C_NamePlate = { GetNamePlateForUnit = function() return plate end }
ns.DB.SetConfig("healerMarks", false)
ns.Healers.Refresh()
ns.HealerMarks.UpdateAll()
Check(not healerMark:IsShown(), "Healers: turned off, the cross hides")
ns.DB.SetConfig("healerMarks", nil)
UnitName = oldUnitName
GetInstanceInfo = function() return "Elwynn", "none", 0, "", 0, 0, false, 0 end
ns.Healers.Refresh()
Check(not ns.Healers.Active(), "Healers: off outside battlegrounds")

-- Battleground timers.
local BT, TP = ns.BGTimers, ns.TimerPanel
local function Zone(name, id)
  GetInstanceInfo = function() return name, id and "pvp" or "none", 0, "", 0, 0, false, id or 0 end
  Fire("PLAYER_ENTERING_WORLD")
end
local pois = {}
C_Map = { GetBestMapForUnit = function() return 1 end }
C_AreaPoiInfo = {
  GetAreaPOIForMap = function() local ids = {} for i in ipairs(pois) do ids[i] = i end return ids end,
  GetAreaPOIInfo = function(_, i) local p = pois[i] return { name = p[1], textureIndex = p[2], areaPoiID = p[3] } end,
}
local function ById(id) for _, t in ipairs(BT.List()) do if t.id == id then return t end end end
Check(not (TP.Frame() and TP.Frame():IsShown()), "Timers: no panel outside battlegrounds")

pois = { { "Farm", 33 }, { "Stables", 36 } }
Zone("Arathi Basin", 529)
Check(BT.Key() == "ab" and #BT.List() == 0 and TP.Frame():IsShown(), "Timers: AB, panel shown, no timer yet")
Fire("START_TIMER", 0, 60, 120)
Check(ById("start") and BT.Left(ById("start")) == 60, "Timers: the start countdown")
abClock = abClock + 61
Check(#BT.List() == 0, "Timers: a finished timer goes away")
pois[1][2] = 34 -- the Horde assaults the farm
Fire("AREA_POIS_UPDATED")
local farm = ById("base:Farm")
Check(farm and farm.team == "Horde" and BT.Left(farm) == 60, "Timers: AB base, 60 s, Horde")
abClock = abClock + 20
Fire("AREA_POIS_UPDATED")
Check(BT.Left(ById("base:Farm")) == 40, "Timers: the same assault does not start again")
TP.Update()
local panel, panelKey = TP.Frame()
Check(panelKey == "ab" and panel.bars[1].Time.text == "0:40" and panel.bars[1].Label.text == "Farm", "Timers: the bar shows Farm 0:40")
-- A /reload keeps the time; a base we know nothing about shows "?".
Fire("PLAYER_LOGOUT")
pois[2][2] = 37 -- the Alliance assaulted the stables while we were away
Zone("Arathi Basin", 529)
Check(ById("base:Farm") and BT.Left(ById("base:Farm")) > 37 and not ById("base:Farm").unknown, "Timers: kept over a reload")
Check(ById("base:Stables").unknown, "Timers: unknown time for an assault we did not see")
TP.Update()
Check(panel.bars[2].Time.text == "?", "Timers: unknown shows ?")
pois[1][2] = 33
Fire("AREA_POIS_UPDATED")
Check(not ById("base:Farm"), "Timers: defended, the timer stops")

pois = { { "Iceblood Tower", 10, 1400000 }, { "Snowfall Graveyard", 5, 1400001 } }
Zone("Alterac Valley", 30)
Check(#BT.List() == 0, "Timers: a new battleground starts clean")
pois[1][3] = 1379
Fire("AREA_POIS_UPDATED")
Check(ById("base:Iceblood Tower").team == "Alliance" and BT.Left(ById("base:Iceblood Tower")) == 301, "Timers: AV tower, 5 min")

local flags = { [1891] = "0/3", [1892] = "0/3" }
local dsi = { leftBarMax = 2000, leftBarValue = 100, rightBarValue = 100 }
local dsiBases = { leftIcons = {}, rightIcons = {} }
C_UIWidgetManager = {
  GetIconAndTextWidgetVisualizationInfo = function(id) return { text = flags[id] } end,
  GetDoubleStatusBarWidgetVisualizationInfo = function() return dsi end,
  GetDoubleStateIconRowVisualizationInfo = function() return dsiBases end,
}
pois = {}
Zone("Warsong Gulch", 489)
flags[1892] = "1/3"
Fire("UPDATE_UI_WIDGET", { widgetID = 1892 })
Check(ById("flag") and BT.Left(ById("flag")) == 11, "Timers: WSG flag after a capture")
abClock = abClock + 12
flags[1892] = "3/3"
Fire("UPDATE_UI_WIDGET", { widgetID = 1892 })
Check(not ById("flag"), "Timers: no flag after the last capture")

pois = { { "Camp", 31 } }
Zone("Darkspear Islands", 2997)
dsi.leftBarValue = 104
Fire("UPDATE_UI_WIDGET", { widgetID = 7467 })
Check(not ById("flag"), "Timers: DSI base points are not a flag")
dsi.leftBarValue = 189
Fire("UPDATE_UI_WIDGET", { widgetID = 7467 })
Check(ById("flag") and BT.Left(ById("flag")) == 23, "Timers: DSI flag (+85)")
abClock = abClock + 30
for i = 1, 4 do dsiBases.rightIcons[i] = { iconState = 2 } end
dsi.rightBarValue = 200
Fire("UPDATE_UI_WIDGET", { widgetID = 7467 })
Check(not ById("flag"), "Timers: two ticks with 4 bases (+100) are not a flag")
pois[1][2] = 32
Fire("AREA_POIS_UPDATED")
Check(ById("base:Camp").team == "Alliance", "Timers: DSI base")
ns.Events.Fire("MatchEnded")
Check(#BT.List() == 0, "Timers: cleared when the match ends")
SlashCmdList.PVPDETONATOR("timers debug")

-- The panel: one place and size per battleground, the lock, and off.
Zone("Orgrimmar")
Check(not panel:IsShown(), "Timers: the panel hides when you leave")
SlashCmdList.PVPDETONATOR("timers")
local _, _, setupKey = TP.Frame()
Check(setupKey == "wsg" and panel:IsShown(), "Timers: setup opens outside battlegrounds")
TP.SetSize("wsg", 250, 20)
TP.Step(1)
TP.SetSize("ab", 5000, 1)
local places = ns.DB.Config("timerPanels")
Check(places.wsg.width == 250 and places.wsg.row == 20 and places.ab.width == 420 and places.ab.row == 11,
  "Timers: each battleground has its own size, with limits")
panel.GetLeft, panel.GetTop = function() return 300 end, function() return 500 end
panel.scripts.OnDragStop(panel)
Check(places.ab.x == 300 and places.ab.y == 500 and places.wsg.x == nil, "Timers: each battleground has its own place")
panel.Grip.scripts.OnMouseDown(panel.Grip)
panel.Grip.scripts.OnUpdate(panel.Grip)
panel.Grip.scripts.OnMouseUp(panel.Grip)
TP.Step(-1) TP.Step(-1)
Check(select(3, TP.Frame()) == "av", "Timers: the arrows go around")
panel.scripts.OnMouseUp(panel, "RightButton")
local menuRows = PVPDetonatorMenu.rows
menuRows[2].scripts.OnClick()
menuRows[1].scripts.OnClick()
Check(ns.DB.Config("timersLocked") == true, "Timers: lock from the menu")
SlashCmdList.PVPDETONATOR("timers")
Check(not panel:IsShown(), "Timers: setup closes")
ns.DB.SetConfig("bgTimers", false)
Zone("Arathi Basin", 529)
Check(not panel:IsShown(), "Timers: turned off, no panel")
ns.DB.SetConfig("bgTimers", nil)
ns.DB.SetConfig("timersLocked", nil)
Zone("Elwynn")

-- Every screen again with data.
for _, id in ipairs({ "overview", "matches", "currency", "rank", "gear" }) do
  ns.Shell.Show(id)
  RunTimers()
end
SlashCmdList.PVPDETONATOR("status")
print("ALL OK (" .. locale .. ")")
