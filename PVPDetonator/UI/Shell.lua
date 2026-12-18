-- PvP Detonator: the main window. The Auction Detonator layout: a header (logo, name, your Honor,
-- your rank, close), the screens in a menu on the left, the open page's title, and the page.
-- Screens register themselves (Shell.Register) and are built the first time they are opened.
local _, ns = ...

local Shell = {}
ns.Shell = Shell

local L = ns.L
local W = ns.Widgets
local C = W.COLORS

local TITLE, SIDE, PAGE = 56, 176, 54
Shell.WIDTH, Shell.HEIGHT = 1010, 660
Shell.CONTENT_W = Shell.WIDTH - SIDE - 26
Shell.CONTENT_H = Shell.HEIGHT - TITLE - PAGE - 14

local frame
local screens = {}   -- in menu order: { id, label, sub, build, refresh, built, page }
local byID = {}

-- A screen: { id, label, sub, build = function(page) end, refresh = function(page) end }.
function Shell.Register(screen)
  screens[#screens + 1] = screen
  byID[screen.id] = screen
end

local function NavItem(parent, screen)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(SIDE - 20, 38)
  button.Skin = W.Skin(button, C.sidebar, C.sidebar, true)
  button.Icon = W.Icon(button, 20, screen.icon)
  button.Icon:SetPoint("LEFT", 10, 0)
  button.Label = W.Text(button, 13, true, C.muted)
  button.Label:SetPoint("LEFT", button.Icon, "RIGHT", 10, 0)
  button.Label:SetText(screen.label)
  function button:Paint()
    local fill, edge, ink
    if self.selected then
      fill, edge, ink = C.accentSoft, C.accent, C.accent
    elseif self.over then
      fill, edge, ink = C.raised, C.raised, C.text
    else
      fill, edge, ink = C.sidebar, C.sidebar, C.muted
    end
    self.Skin:SetColors(fill, edge)
    self.Label:SetTextColor(ink[1], ink[2], ink[3])
  end
  button:SetScript("OnEnter", function(self) self.over = true self:Paint() end)
  button:SetScript("OnLeave", function(self) self.over = false self:Paint() end)
  button:SetScript("OnClick", function() Shell.Show(screen.id) end)
  button:Paint()
  return button
end

local function UpdateHeader()
  if not (frame and frame:IsShown()) then
    return
  end
  local honor = ns.Currency.HonorSummary()
  frame.HonorIcon:SetIcon(ns.Currency.HonorIcon(), true)
  frame.HonorText:SetText(ns.Util.Number(honor.have) .. W.Hex(C.muted) .. " / " .. ns.Util.Number(honor.cap) .. "|r")
  frame.HonorBox:SetWidth(math.ceil(frame.HonorText:GetStringWidth() or 60) + 44)
  local info = ns.Rank.Info()
  frame.RankIcon:SetIcon(ns.Ranks.Icon(info.rank), true)
  frame.RankText:SetText(info.rank > 0 and string.format(L["RANK_N"], info.rank) or L["RANK_NONE"])
  frame.RankBox:SetWidth(math.ceil(frame.RankText:GetStringWidth() or 60) + 44)
  local match = ns.Matches.Current()
  if match then
    frame.Status:Set(string.format(L["STATUS_IN_BG"], ns.Marks.Name(match.bg)), C.win)
  else
    frame.Status:Set(L["STATUS_IDLE"], C.muted)
  end
end
Shell.UpdateHeader = UpdateHeader

local function Build()
  frame = CreateFrame("Frame", "PVPDetonatorWindow", UIParent)
  Shell.frame = frame
  frame:SetSize(Shell.WIDTH, Shell.HEIGHT)
  frame:SetFrameStrata("HIGH")
  frame:SetToplevel(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:Hide()
  W.Flat(frame, C.ground, C.border)
  table.insert(UISpecialFrames, "PVPDetonatorWindow") -- Esc closes it

  local pos = ns.DB.Config("pos")
  if type(pos) == "table" and pos.point then
    frame:SetPoint(pos.point, UIParent, pos.relativePoint or pos.point, pos.x or 0, pos.y or 0)
  else
    frame:SetPoint("CENTER")
  end

  -- Header (drag it to move the window).
  local title = CreateFrame("Frame", nil, frame)
  title:SetPoint("TOPLEFT", 1, -1)
  title:SetPoint("TOPRIGHT", -1, -1)
  title:SetHeight(TITLE)
  W.Flat(title, C.bar, C.border)
  title:EnableMouse(true)
  title:RegisterForDrag("LeftButton")
  title:SetScript("OnDragStart", function() frame:StartMoving() end)
  title:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    ns.DB.SetConfig("pos", { point = point, relativePoint = relativePoint, x = x, y = y })
  end)

  local logo = W.Icon(title, 34, ns.Compat.Faction() == "Horde" and "Interface\\Icons\\INV_BannerPVP_01" or "Interface\\Icons\\INV_BannerPVP_02")
  logo:SetPoint("LEFT", 14, 0)
  local name = W.Text(title, 20, true)
  name:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, 1)
  name:SetText("PvP " .. W.Hex(C.accent) .. "Detonator|r")
  local tagline = W.Caption(title, L["TAGLINE"])
  tagline:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 1, -3)

  frame.Close = W.Button(title, "x", 34, 30, function() frame:Hide() end)
  frame.Close:SetPoint("RIGHT", -12, 0)

  -- Rank box.
  local rankBox = W.Card(title, C.raised)
  rankBox:SetHeight(30)
  rankBox:SetPoint("RIGHT", frame.Close, "LEFT", -10, 0)
  frame.RankIcon = W.Icon(rankBox, 20)
  frame.RankIcon:SetPoint("LEFT", 8, 0)
  frame.RankText = W.Text(rankBox, 12, true)
  frame.RankText:SetPoint("LEFT", frame.RankIcon, "RIGHT", 8, 0)
  frame.RankBox = rankBox
  rankBox:EnableMouse(true)
  rankBox:SetScript("OnMouseUp", function() Shell.Show("rank") end)
  W.Tooltip(rankBox, L["NAV_RANK"], L["HEADER_RANK_TIP"])

  -- Honor box.
  local honorBox = W.Card(title, C.raised)
  honorBox:SetHeight(30)
  honorBox:SetPoint("RIGHT", rankBox, "LEFT", -10, 0)
  frame.HonorIcon = W.Icon(honorBox, 20)
  frame.HonorIcon:SetPoint("LEFT", 8, 0)
  frame.HonorText = W.Text(honorBox, 12, true, C.honor)
  frame.HonorText:SetPoint("LEFT", frame.HonorIcon, "RIGHT", 8, 0)
  frame.HonorBox = honorBox
  W.Tooltip(honorBox, L["HONOR"], L["HEADER_HONOR_TIP"])

  -- Battleground status.
  frame.Status = W.Chip(title, "", C.muted, 22)
  frame.Status:SetPoint("RIGHT", honorBox, "LEFT", -12, 0)

  -- Menu on the left.
  local nav = CreateFrame("Frame", nil, frame)
  nav:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, 0)
  nav:SetPoint("BOTTOMLEFT", 1, 1)
  nav:SetWidth(SIDE)
  W.Flat(nav, C.sidebar, C.border)
  frame.Nav = {}
  local previous
  for _, screen in ipairs(screens) do
    local b = NavItem(nav, screen)
    if previous then
      b:SetPoint("TOP", previous, "BOTTOM", 0, -6)
    else
      b:SetPoint("TOP", 0, -16)
    end
    frame.Nav[screen.id] = b
    previous = b
  end

  -- Character line at the bottom of the menu.
  local who = W.Card(nav, C.panel)
  who:SetPoint("BOTTOMLEFT", 10, 10)
  who:SetPoint("BOTTOMRIGHT", -10, 10)
  who:SetHeight(58)
  local whoCaption = W.Caption(who, L["CHARACTER"])
  whoCaption:SetPoint("TOPLEFT", 12, -10)
  frame.Who = W.Text(who, 12, true)
  frame.Who:SetPoint("TOPLEFT", whoCaption, "BOTTOMLEFT", 0, -5)
  frame.Who:SetPoint("RIGHT", -8, 0)
  frame.Who:SetWordWrap(false)
  local char = ns.DB.char
  local factionColor = char.faction == "Horde" and C.horde or C.alliance
  frame.Who:SetText(W.Hex(factionColor) .. char.name .. "|r  " .. W.Hex(C.muted) .. (char.level or "") .. "|r")

  -- Page title.
  local page = CreateFrame("Frame", nil, frame)
  page:SetPoint("TOPLEFT", nav, "TOPRIGHT", 12, 0)
  page:SetPoint("RIGHT", -12, 0)
  page:SetHeight(PAGE)
  frame.PageTitle = W.Text(page, 22, true)
  frame.PageTitle:SetPoint("TOPLEFT", 0, -10)
  frame.PageSub = W.Text(page, 11, false, C.muted)
  frame.PageSub:SetPoint("TOPLEFT", frame.PageTitle, "BOTTOMLEFT", 1, -4)
  frame.PageSub:SetPoint("RIGHT", 0, 0)
  frame.PageSub:SetWordWrap(false)

  frame.Content = CreateFrame("Frame", nil, frame)
  frame.Content:SetPoint("TOPLEFT", page, "BOTTOMLEFT", 0, 0)
  frame.Content:SetPoint("BOTTOMRIGHT", -12, 12)

  frame.Version = W.Text(frame, 9, false, C.muted, "RIGHT")
  frame.Version:SetPoint("BOTTOMRIGHT", -14, 2)
  frame.Version:SetText("v" .. ns.Compat.GetVersion())

  frame:SetScript("OnShow", function()
    UpdateHeader()
    Shell.RefreshCurrent()
  end)
end

function Shell.RefreshCurrent()
  local screen = Shell.selected and byID[Shell.selected]
  if screen and screen.built and screen.refresh and frame and frame:IsShown() then
    screen.refresh(screen.page)
  end
end

-- Shows the window on a screen (the last one, or the overview).
function Shell.Show(id)
  if not frame then
    Build()
  end
  id = id or Shell.selected or (screens[1] and screens[1].id)
  local screen = byID[id]
  if not screen then
    return
  end
  for _, s in ipairs(screens) do
    if s.page then
      s.page:SetShown(s.id == id)
    end
    local b = frame.Nav[s.id]
    if b then
      b.selected = s.id == id
      b:Paint()
    end
  end
  if not screen.built then
    screen.page = CreateFrame("Frame", nil, frame.Content)
    screen.page:SetAllPoints()
    screen.build(screen.page)
    screen.built = true
  end
  screen.page:Show()
  Shell.selected = id
  frame.PageTitle:SetText(screen.label)
  frame.PageSub:SetText(screen.sub or "")
  frame:Show()
  UpdateHeader()
  Shell.RefreshCurrent()
end

function Shell.Toggle(id)
  if frame and frame:IsShown() and (not id or id == Shell.selected) then
    frame:Hide()
  else
    Shell.Show(id)
  end
end

function Shell.IsShown()
  return frame and frame:IsShown()
end

-- Any change of the data: the header and the open screen again (once per frame at most).
local dirty = false
local function Dirty()
  if dirty or not Shell.IsShown() then
    return
  end
  dirty = true
  ns.Events.After(0.1, function()
    dirty = false
    UpdateHeader()
    Shell.RefreshCurrent()
  end)
end
for _, name in ipairs({ "CurrencyChanged", "RankChanged", "MatchStarted", "MatchEnded", "MatchSaved",
  "MatchUpdated", "KillsChanged", "PurchaseSaved", "GearListChanged", "ItemInfoReceived" }) do
  ns.Events.On(name, Dirty)
end
