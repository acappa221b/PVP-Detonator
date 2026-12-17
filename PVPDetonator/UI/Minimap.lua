-- PvP Detonator: the minimap button and the game's addon menu (compartment).
local _, ns = ...

local Minimap_ = {}
ns.MinimapButton = Minimap_

local L = ns.L
local button

local function Tooltip(owner)
  GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
  GameTooltip:SetText("PvP |cfff7a52aDetonator|r", 1, 1, 1)
  local honor = ns.Currency.HonorSummary()
  GameTooltip:AddDoubleLine(L["HONOR"], ns.Util.Number(honor.have) .. " / " .. ns.Util.Number(honor.cap), 1, 1, 1, 1, 0.82, 0.35)
  local info = ns.Rank.Info()
  GameTooltip:AddDoubleLine(L["NAV_RANK"], info.rank > 0 and string.format(L["RANK_N"], info.rank) or L["RANK_NONE"], 1, 1, 1, 1, 1, 1)
  for _, m in ipairs(ns.Marks.LIST) do
    GameTooltip:AddDoubleLine(ns.Util.Icon(ns.Marks.Icon(m.key), 12) .. " " .. ns.Marks.Name(m.key),
      ns.Marks.Count(m.key) .. " / " .. ns.Marks.CAP, m.color[1], m.color[2], m.color[3], 1, 1, 1)
  end
  local s = ns.Matches.Summary()
  GameTooltip:AddDoubleLine(L["WIN_RATE"], s.winRate .. "% (" .. s.wins .. "-" .. s.losses .. ")", 1, 1, 1, 1, 1, 1)
  GameTooltip:AddLine(L["MINIMAP_TIP"], 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end

local function Place()
  local angle = math.rad(ns.DB.Config("minimapAngle") or 215)
  local radius = (Minimap:GetWidth() or 140) / 2 + 10
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function OnClick(_, mouse)
  if mouse == "RightButton" then
    ns.Shell.Toggle("gear")
  else
    ns.Shell.Toggle()
  end
end

function Minimap_.Create()
  if button or not Minimap then
    return
  end
  button = CreateFrame("Button", "PVPDetonatorMinimapButton", Minimap)
  button:SetSize(31, 31)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local icon = button:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20)
  icon:SetPoint("CENTER", 0, 1)
  icon:SetTexture(ns.Compat.Faction() == "Horde" and "Interface\\Icons\\INV_BannerPVP_01" or "Interface\\Icons\\INV_BannerPVP_02")
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(50, 50)
  border:SetPoint("TOPLEFT")
  button:SetScript("OnClick", OnClick)
  button:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      ns.DB.SetConfig("minimapAngle", math.deg(math.atan2(py / scale - my, px / scale - mx)))
      Place()
    end)
  end)
  button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  button:SetScript("OnEnter", Tooltip)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  Place()
  button:SetShown(ns.DB.Config("showMinimap") ~= false)
end

function Minimap_.SetShown(on)
  ns.DB.SetConfig("showMinimap", on)
  if button then
    button:SetShown(on)
  end
end

-- The TOC names these globals.
function PVPDetonator_OnCompartmentClick(_, mouse) -- luacheck: ignore 131
  OnClick(nil, mouse)
end

function PVPDetonator_OnCompartmentEnter(_, menuButton) -- luacheck: ignore 131
  if menuButton then
    Tooltip(menuButton)
  end
end

function PVPDetonator_OnCompartmentLeave() -- luacheck: ignore 131
  GameTooltip:Hide()
end

ns.Events.On("Ready", Minimap_.Create)
