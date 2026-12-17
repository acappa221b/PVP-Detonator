-- PvP Detonator: the battleground window. Small and simple, in place of the game's score bar.
-- Arathi Basin shows its 5 bases; Warsong Gulch shows who carries each flag; Alterac Valley,
-- Darkspear Islands and the others show the two scores and who reaches the end first.
-- Three styles (the small style button, shown on hover, cycles them; config abStyle):
--
--   band   1240   ● ● ● ● ●   980        pill  ( 1240 (●●●●●) 980  4:32 )   clock  1240   4:32   980
--         [  Horde wins in 4:32  ]             the whole pill in the winner's         ST  LM  BS  GM  FA
--                                               color                                  the clock in the winner's color
--
-- Blue: the Alliance. Red: the Horde. A base under assault blinks. Hover for the details (bases, points
-- per second, final score, the bases the other team needs). Drag to move.
local _, ns = ...

local ABWindow = {}
ns.ABWindow = ABWindow

local L = ns.L
local W = ns.Widgets
local C = W.COLORS
local AB = ns.ArathiBasin
local BG = ns.Battlegrounds
local SHORT = { wsg = "WSG", av = "AV", dsi = "DSI" }
local FLAG = { Alliance = "Interface\\WorldStateFrame\\HordeFlag", Horde = "Interface\\WorldStateFrame\\AllianceFlag" }

local BLUE = { 0.22, 0.52, 1.0 }
local RED = { 0.92, 0.22, 0.2 }
local GREY = { 0.42, 0.45, 0.52 }
local WHITE = { 1, 1, 1 }
local DARK = { 0.05, 0.06, 0.09, 0.92 }
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

ABWindow.STYLES = { "band", "pill", "clock" }
local SIZES = { band = { 220, 60 }, pill = { 236, 30 }, clock = { 210, 56 } }

local frame

local function TeamColor(team)
  return team == "Alliance" and BLUE or (team == "Horde" and RED or GREY)
end

local function Clock(seconds)
  seconds = math.max(0, math.floor(seconds + 0.5))
  return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function TeamName(team)
  return team == "Horde" and L["FACTION_HORDE"] or L["FACTION_ALLIANCE"]
end

local function Style()
  local style = ns.DB.Config("abStyle")
  for _, s in ipairs(ABWindow.STYLES) do
    if s == style then
      return s
    end
  end
  return "band"
end

---------------------------------------------------------------- the game's own score bar
-- Made clear (not taken away) while our window shows; back when it hides.
local function HideGameBar(hide)
  for _, name in ipairs({ "UIWidgetTopCenterContainerFrame", "WorldStateAlwaysUpFrame" }) do
    local bar = rawget(_G, name)
    if bar and bar.SetAlpha then
      bar:SetAlpha(hide and 0 or 1)
    end
  end
end

---------------------------------------------------------------- parts
-- 5 round dots, centered on (x, y) from the parent's top.
local function Dots(parent, size, gap, y)
  local dots = {}
  local total = 5 * size + 4 * gap
  for i, key in ipairs(AB.BASES) do
    local dot = parent:CreateTexture(nil, "OVERLAY")
    dot:SetSize(size, size)
    dot:SetPoint("TOPLEFT", parent, "TOP", -total / 2 + (i - 1) * (size + gap), y)
    dot:SetTexture(CIRCLE)
    dot.key = key
    dots[i] = dot
  end
  return dots
end

-- 5 short base names (clock style).
local function Names(parent, y)
  local names = {}
  local width = 34
  local total = 5 * width
  for i, key in ipairs(AB.BASES) do
    local text = W.Text(parent, 11, true, GREY, "CENTER")
    text:SetWidth(width)
    text:SetPoint("TOPLEFT", parent, "TOP", -total / 2 + (i - 1) * width, y)
    text:SetText(L["AB_SHORT_" .. key:upper()])
    text.key = key
    names[i] = text
  end
  return names
end

local function Layer(parent)
  local layer = CreateFrame("Frame", nil, parent)
  layer:SetAllPoints()
  layer:Hide()
  return layer
end

---------------------------------------------------------------- the details tooltip
local function Speed(team)
  local v = BG.Speed(team)
  return v and string.format(L["BG_SPEED"], v * 60) or L["BG_SPEED_UNKNOWN"]
end

local function ShowOtherDetails(self)
  local s = BG.state
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
  GameTooltip:SetText(ns.Marks.BY_KEY[s.key] and ns.Marks.Name(s.key) or L["BG_TITLE"], 1, 1, 1)
  GameTooltip:AddDoubleLine(TeamName("Alliance"), ns.Util.Number(s.alliance) .. (s.key ~= "wsg" and "  ·  " .. Speed("Alliance") or ""),
    BLUE[1], BLUE[2], BLUE[3], 1, 1, 1)
  GameTooltip:AddDoubleLine(TeamName("Horde"), ns.Util.Number(s.horde) .. (s.key ~= "wsg" and "  ·  " .. Speed("Horde") or ""),
    RED[1], RED[2], RED[3], 1, 1, 1)
  if s.key == "wsg" then
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine(L["BG_CARRIER_A"], s.carrierA or "-", BLUE[1], BLUE[2], BLUE[3], 1, 1, 1)
    GameTooltip:AddDoubleLine(L["BG_CARRIER_H"], s.carrierH or "-", RED[1], RED[2], RED[3], 1, 1, 1)
  end
  local p = BG.Prediction()
  if p and p.mode == "drain" then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["BG_DRAIN_TIP"], 0.7, 0.7, 0.7, true)
  elseif p and p.mode == "race" then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["BG_RACE_TIP"], 0.7, 0.7, 0.7, true)
  end
  if not s.readScores then
    GameTooltip:AddLine(L["BG_NO_SCORE"], 0.6, 0.6, 0.6, true)
  end
  GameTooltip:AddLine(L["AB_MOVE_TIP"], 0.5, 0.5, 0.5, true)
  GameTooltip:Show()
end

local function ShowDetails(self)
  if not AB.state.active and BG.state.active then
    ShowOtherDetails(self)
    return
  end
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
  GameTooltip:SetText(L["AB_TITLE"], 1, 1, 1)
  local s = AB.state
  local p = AB.Predict(s)
  GameTooltip:AddDoubleLine(TeamName("Alliance"), string.format(L["AB_TEAM_LINE"], s.alliance, s.basesA, AB.Rate(s.basesA)),
    BLUE[1], BLUE[2], BLUE[3], 1, 1, 1)
  GameTooltip:AddDoubleLine(TeamName("Horde"), string.format(L["AB_TEAM_LINE"], s.horde, s.basesH, AB.Rate(s.basesH)),
    RED[1], RED[2], RED[3], 1, 1, 1)
  for _, key in ipairs(AB.BASES) do
    local b = s.bases[key] or {}
    local left = AB.AssaultLeft(key)
    local text
    if left then
      text = string.format(L["AB_ASSAULT"], TeamName(b.assault), Clock(left))
    elseif b.owner then
      text = TeamName(b.owner)
    else
      text = L["AB_NEUTRAL"]
    end
    local color = TeamColor(b.owner or b.assault)
    GameTooltip:AddDoubleLine(L["AB_BASE_" .. key:upper()], text, 0.8, 0.8, 0.8, color[1], color[2], color[3])
  end
  if p and p.winner ~= "tie" then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(string.format(L["AB_FINAL"], p.finalA, p.finalH), 1, 0.82, 0.35)
    local loser = p.winner == "Alliance" and "Horde" or "Alliance"
    local need = AB.BasesToWin(s, loser)
    if need then
      GameTooltip:AddLine(string.format(L["AB_NEED"], TeamName(loser), need), 1, 1, 1, true)
    else
      GameTooltip:AddLine(string.format(L["AB_NO_WAY"], TeamName(loser)), 0.7, 0.7, 0.7, true)
    end
  end
  if not s.readBases then
    GameTooltip:AddLine(L["AB_NO_MAP"], 0.6, 0.6, 0.6, true)
  end
  GameTooltip:AddLine(L["AB_MOVE_TIP"], 0.5, 0.5, 0.5, true)
  GameTooltip:Show()
end

---------------------------------------------------------------- build
local function Build()
  frame = CreateFrame("Frame", "PVPDetonatorABFrame", UIParent)
  frame:SetFrameStrata("MEDIUM")
  frame.Skin = W.Skin(frame, DARK, C.border, true)
  local pos = ns.DB.Config("abPos")
  if type(pos) == "table" and pos.x then
    frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos.x, pos.y)
  else
    frame:SetPoint("TOP", UIParent, "TOP", 0, -14)
  end
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetClampedToScreen(true)
  frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    if x and y then
      ns.DB.SetConfig("abPos", { x = x, y = y })
    end
  end)
  frame:SetScript("OnEnter", ShowDetails)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- A: points on top, a band in the winner's color below.
  local band = Layer(frame)
  band.A = W.Text(band, 18, true, BLUE, "LEFT")
  band.A:SetPoint("TOPLEFT", 12, -7)
  band.H = W.Text(band, 18, true, RED, "RIGHT")
  band.H:SetPoint("TOPRIGHT", -12, -7)
  band.dots = Dots(band, 10, 6, -12)
  band.Band = band:CreateTexture(nil, "ARTWORK")
  band.Band:SetPoint("BOTTOMLEFT", 5, 5)
  band.Band:SetPoint("BOTTOMRIGHT", -5, 5)
  band.Band:SetHeight(21)
  W.RoundOrFlat(band.Band)
  band.Result = W.Text(band, 12, true, WHITE, "CENTER")
  band.Result:SetPoint("CENTER", band.Band, "CENTER", 0, 0)
  band.Mid = W.Text(band, 12, true, GREY, "CENTER")
  band.Mid:SetPoint("TOP", 0, -12)
  band.CarA = W.Text(band, 11, true, BLUE, "LEFT")
  band.CarA:SetPoint("BOTTOMLEFT", band.Band, "TOPLEFT", 7, 5)
  band.CarA:SetWidth(100)
  band.CarH = W.Text(band, 11, true, RED, "RIGHT")
  band.CarH:SetPoint("BOTTOMRIGHT", band.Band, "TOPRIGHT", -7, 5)
  band.CarH:SetWidth(100)

  -- B: one line; the whole pill in the winner's color.
  local pill = Layer(frame)
  pill.A = W.Text(pill, 14, true, WHITE, "LEFT")
  pill.A:SetPoint("LEFT", 12, 0)
  pill.Time = W.Text(pill, 12, true, WHITE, "RIGHT")
  pill.Time:SetPoint("RIGHT", -12, 0)
  pill.H = W.Text(pill, 14, true, WHITE, "RIGHT")
  pill.H:SetPoint("RIGHT", pill.Time, "LEFT", -10, 0)
  pill.Well = pill:CreateTexture(nil, "ARTWORK")
  pill.Well:SetSize(5 * 9 + 4 * 4 + 12, 17)
  pill.Well:SetPoint("CENTER", pill, "CENTER", -14, 0)
  W.RoundOrFlat(pill.Well)
  pill.Well:SetVertexColor(0, 0, 0, 0.3)
  pill.dots = {}
  for i, key in ipairs(AB.BASES) do
    local dot = pill:CreateTexture(nil, "OVERLAY")
    dot:SetSize(9, 9)
    dot:SetPoint("LEFT", pill.Well, "LEFT", 6 + (i - 1) * 13, 0)
    dot:SetTexture(CIRCLE)
    dot.key = key
    pill.dots[i] = dot
  end

  pill.Mid = W.Text(pill, 11, true, WHITE, "CENTER")
  pill.Mid:SetPoint("CENTER", pill.Well, "CENTER", 0, 0)

  -- C: a big clock in the winner's color, the points beside it, short base names below.
  local clock = Layer(frame)
  clock.A = W.Text(clock, 16, true, BLUE, "LEFT")
  clock.A:SetPoint("TOPLEFT", 12, -10)
  clock.H = W.Text(clock, 16, true, RED, "RIGHT")
  clock.H:SetPoint("TOPRIGHT", -12, -10)
  clock.Time = W.Text(clock, 22, true, WHITE, "CENTER")
  clock.Time:SetPoint("TOP", 0, -6)
  clock.names = Names(clock, -36)
  clock.CarA = W.Text(clock, 11, true, BLUE, "LEFT")
  clock.CarA:SetPoint("TOPLEFT", 12, -36)
  clock.CarA:SetWidth(90)
  clock.CarH = W.Text(clock, 11, true, RED, "RIGHT")
  clock.CarH:SetPoint("TOPRIGHT", -12, -36)
  clock.CarH:SetWidth(90)

  frame.layers = { band = band, pill = pill, clock = clock }

  -- The style button: small, at the top right corner, only while the mouse is on the window.
  local style = CreateFrame("Button", nil, frame)
  style:SetSize(16, 16)
  style:SetPoint("CENTER", frame, "TOPRIGHT", -2, -2)
  style:SetFrameLevel((frame:GetFrameLevel() or 1) + 5)
  style.Skin = W.Skin(style, DARK, C.border, true)
  style.Icon = style:CreateTexture(nil, "OVERLAY")
  style.Icon:SetPoint("TOPLEFT", 3, -3)
  style.Icon:SetPoint("BOTTOMRIGHT", -3, 3)
  style.Icon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
  style:SetScript("OnClick", function(self)
    ABWindow.NextStyle()
    if self:IsMouseOver() then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(string.format(L["AB_STYLE_TIP"], L["AB_STYLE_" .. Style():upper()]), 1, 1, 1)
      GameTooltip:Show()
    end
  end)
  style:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(string.format(L["AB_STYLE_TIP"], L["AB_STYLE_" .. Style():upper()]), 1, 1, 1)
    GameTooltip:Show()
  end)
  style:SetScript("OnLeave", function() GameTooltip:Hide() end)
  style:Hide()
  frame.Style = style

  -- Blink assaulted bases; show the style button while the mouse is here.
  -- 20 times a second is enough for a soft blink (not every frame).
  local acc, wait = 0, 0
  frame:SetScript("OnUpdate", function(self, elapsed)
    acc = acc + (elapsed or 0)
    wait = wait + (elapsed or 0)
    if wait < 0.05 then
      return
    end
    wait = 0
    local alpha = 0.3 + 0.7 * math.abs(math.sin(acc * 3))
    for _, layer in pairs(self.layers) do
      for _, part in ipairs(layer.dots or layer.names or {}) do
        if part.blink then
          part:SetAlpha(alpha)
        end
      end
    end
    style:SetShown(self:IsMouseOver() or style:IsMouseOver())
  end)
  frame:SetScript("OnShow", function() HideGameBar(true) end)
  frame:SetScript("OnHide", function() HideGameBar(false) end)
  frame:Hide()
end

---------------------------------------------------------------- refresh
local function PaintBases(parts, s, ownColor)
  for _, part in ipairs(parts) do
    local b = s.bases[part.key] or {}
    local color = ownColor and ownColor(b) or TeamColor(b.owner or b.assault)
    if part.SetVertexColor then
      part:SetVertexColor(color[1], color[2], color[3], 1)
    end
    if part.SetTextColor and part.GetObjectType and part:GetObjectType() == "FontString" then
      part:SetTextColor(color[1], color[2], color[3])
    end
    part.blink = b.assault ~= nil
    if not part.blink then
      part:SetAlpha((b.owner or b.assault) and 1 or 0.5)
    end
  end
end

-- The parts only Arathi Basin uses (bases) and the parts only the others use (label, carriers).
local function ShowParts(isAB, isWSG)
  local band, pill, clock = frame.layers.band, frame.layers.pill, frame.layers.clock
  for _, part in ipairs(band.dots) do part:SetShown(isAB) end
  for _, part in ipairs(pill.dots) do part:SetShown(isAB) end
  for _, part in ipairs(clock.names) do part:SetShown(isAB) end
  band.Mid:SetShown(not isAB)
  pill.Mid:SetShown(not isAB)
  for _, part in ipairs({ band.CarA, band.CarH, clock.CarA, clock.CarH }) do
    part:SetShown(isWSG)
  end
end

local function Carrier(team, name)
  if not name then
    return ""
  end
  return "|T" .. FLAG[team] .. ":12:12|t " .. name
end

local function RefreshOther(style)
  local s = BG.state
  local isWSG = s.key == "wsg"
  ShowParts(false, isWSG)
  local size = SIZES[style]
  local tall = isWSG and style == "band" and 16 or 0
  frame:SetSize(size[1], size[2] + tall)
  local p = BG.Prediction()
  local winColor = p and p.winner ~= "tie" and TeamColor(p.winner) or GREY
  local timeText = (p and p.seconds) and Clock(p.seconds) or nil
  local a, h = ns.Util.Number(s.alliance), ns.Util.Number(s.horde)
  local label = SHORT[s.key] or "BG"
  local result
  if not p then
    result = L["BG_WAITING"]
  elseif p.mode == "caps" and not timeText then
    result = p.winner == "tie" and string.format(L["BG_TIED"], s.alliance, s.horde)
      or string.format(L["BG_LEADS"], TeamName(p.winner), math.max(s.alliance, s.horde), math.min(s.alliance, s.horde))
  elseif p.winner == "tie" then
    result = string.format(L["AB_TIE"], timeText or "--:--")
  else
    result = string.format(L["AB_WINS_IN"], TeamName(p.winner), timeText or "--:--")
  end
  if style == "band" then
    local band = frame.layers.band
    band.A:SetText(a)
    band.H:SetText(h)
    band.Mid:SetText(label)
    band.CarA:SetText(Carrier("Alliance", s.carrierA))
    band.CarH:SetText(Carrier("Horde", s.carrierH))
    band.Band:SetVertexColor(winColor[1], winColor[2], winColor[3], p and 0.9 or 0.5)
    band.Result:SetText(result)
    frame.Skin:SetColors(DARK, C.border)
  elseif style == "pill" then
    local pill = frame.layers.pill
    pill.A:SetText(a)
    pill.H:SetText(h)
    pill.Mid:SetText(label)
    pill.Time:SetText(timeText or "")
    frame.Skin:SetColors({ winColor[1], winColor[2], winColor[3], 0.95 }, { winColor[1], winColor[2], winColor[3], 1 })
  else
    local clock = frame.layers.clock
    clock.A:SetText(a)
    clock.H:SetText(h)
    clock.Time:SetText(timeText or label)
    clock.Time:SetTextColor(winColor[1], winColor[2], winColor[3])
    clock.CarA:SetText(Carrier("Alliance", s.carrierA))
    clock.CarH:SetText(Carrier("Horde", s.carrierH))
    frame.Skin:SetColors(DARK, C.border)
  end
  frame:Show()
end

function ABWindow.Refresh()
  local s = AB.state
  local other = not s.active and BG.state.active
  local wanted = (s.active or other) and ns.DB.Config("abWindow") ~= false
  if not wanted then
    if frame and frame:IsShown() then
      frame:Hide()
      HideGameBar(false)
    end
    return
  end
  if not frame then
    Build()
  end
  local style = Style()
  frame:SetSize(SIZES[style][1], SIZES[style][2])
  for name, layer in pairs(frame.layers) do
    layer:SetShown(name == style)
  end
  if other then
    RefreshOther(style)
    return
  end
  ShowParts(true, false)
  local p = AB.Predict(s)
  local winColor = p and p.winner ~= "tie" and TeamColor(p.winner) or GREY
  local timeText = p and Clock(p.seconds) or "--:--"
  local a, h = ns.Util.Number(s.alliance), ns.Util.Number(s.horde)

  if style == "band" then
    local band = frame.layers.band
    band.A:SetText(a)
    band.H:SetText(h)
    PaintBases(band.dots, s)
    band.Band:SetVertexColor(winColor[1], winColor[2], winColor[3], p and 0.9 or 0.5)
    if not p then
      band.Result:SetText(L["AB_WAITING"])
    elseif p.winner == "tie" then
      band.Result:SetText(string.format(L["AB_TIE"], timeText))
    else
      band.Result:SetText(string.format(L["AB_WINS_IN"], TeamName(p.winner), timeText))
    end
    frame.Skin:SetColors(DARK, C.border)
  elseif style == "pill" then
    local pill = frame.layers.pill
    pill.A:SetText(a)
    pill.H:SetText(h)
    pill.Time:SetText(timeText)
    -- On the colored pill, the winner's own bases show white; the other team's keep their color.
    PaintBases(pill.dots, s, function(b)
      local team = b.owner or b.assault
      if not team then
        return GREY
      end
      if p and team == p.winner then
        return WHITE
      end
      return TeamColor(team)
    end)
    frame.Skin:SetColors({ winColor[1], winColor[2], winColor[3], 0.95 }, { winColor[1], winColor[2], winColor[3], 1 })
  else
    local clock = frame.layers.clock
    clock.A:SetText(a)
    clock.H:SetText(h)
    clock.Time:SetText(timeText)
    clock.Time:SetTextColor(winColor[1], winColor[2], winColor[3])
    PaintBases(clock.names, s)
    frame.Skin:SetColors(DARK, C.border)
  end
  frame:Show()
end

function ABWindow.NextStyle()
  local current = Style()
  local nextStyle = ABWindow.STYLES[1]
  for i, s in ipairs(ABWindow.STYLES) do
    if s == current then
      nextStyle = ABWindow.STYLES[i % #ABWindow.STYLES + 1]
    end
  end
  ns.DB.SetConfig("abStyle", nextStyle)
  ABWindow.Refresh()
end

function ABWindow.Toggle()
  local on = ns.DB.Config("abWindow") == false
  ns.DB.SetConfig("abWindow", on)
  ns.Util.Print(on and L["AB_ON"] or L["AB_OFF"])
  ABWindow.Refresh()
end

ns.Events.On("ArathiBasinChanged", ABWindow.Refresh)
ns.Events.On("BattlegroundChanged", ABWindow.Refresh)
