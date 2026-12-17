-- PvP Detonator: the healer mark on the name plates. A small dark tile with a green cross, above the
-- name plate of an enemy healer (Track/Healers.lua finds them).
--
-- Safe with protected name plates: some plates (friendly ones) are forbidden to addons, and even
-- reading a field of one makes the game block the addon. So we never touch a plate unless the marks
-- are active (a battleground), the unit is an enemy player and a known healer, and the plate says it
-- is not forbidden. Our marks are kept in our own tables (never as a field of the plate).
local _, ns = ...

local Marks = {}
ns.HealerMarks = Marks

local GREEN = { 0.25, 0.9, 0.4 }
local SIZE = 20
local MAX_PLATES = 40

local byUnit = {}                              -- unit token -> our mark shown for it
local byPlate = setmetatable({}, { __mode = "k" }) -- plate -> our mark (made once per plate)

local function MakeMark(plate)
  local mark = CreateFrame("Frame", nil, plate)
  mark:SetSize(SIZE, SIZE)
  mark:SetPoint("BOTTOM", plate, "TOP", 0, 6)
  mark.Skin = ns.Widgets.Skin(mark, { 0.04, 0.06, 0.05, 0.92 }, GREEN, true)
  local bar = mark:CreateTexture(nil, "OVERLAY")
  bar:SetColorTexture(GREEN[1], GREEN[2], GREEN[3], 1)
  bar:SetSize(SIZE - 8, 4)
  bar:SetPoint("CENTER")
  local post = mark:CreateTexture(nil, "OVERLAY")
  post:SetColorTexture(GREEN[1], GREEN[2], GREEN[3], 1)
  post:SetSize(4, SIZE - 8)
  post:SetPoint("CENTER")
  mark:Hide()
  return mark
end

local function Get(name)
  local fn = rawget(_G, name)
  return type(fn) == "function" and fn or nil
end

-- An enemy player we marked as a healer (no frame touched).
local function Wanted(unit)
  if not ns.Healers.Active() then
    return false
  end
  local isPlayer, isEnemy = Get("UnitIsPlayer"), Get("UnitIsEnemy")
  if not (isPlayer and isEnemy) then
    return false
  end
  local ok, wanted = pcall(function()
    return isPlayer(unit) and isEnemy("player", unit) and ns.Healers.Is(UnitName(unit))
  end)
  return ok and wanted or false
end

local function Plate(unit)
  local plates = rawget(_G, "C_NamePlate")
  if not (plates and plates.GetNamePlateForUnit) then
    return nil
  end
  local ok, plate = pcall(plates.GetNamePlateForUnit, unit)
  if not ok or not plate then
    return nil
  end
  -- A forbidden plate: hands off.
  local okF, forbidden = pcall(function() return plate.IsForbidden and plate:IsForbidden() end)
  if not okF or forbidden then
    return nil
  end
  return plate
end

local function HideUnit(unit)
  local mark = byUnit[unit]
  if mark then
    mark:Hide()
    byUnit[unit] = nil
  end
end

function Marks.UpdateUnit(unit)
  if type(unit) ~= "string" then
    return
  end
  if not Wanted(unit) then
    HideUnit(unit)
    return
  end
  local plate = Plate(unit)
  if not plate then
    HideUnit(unit)
    return
  end
  local mark = byPlate[plate]
  if not mark then
    mark = MakeMark(plate)
    byPlate[plate] = mark
  end
  byUnit[unit] = mark
  mark:Show()
end

-- Every name plate unit (nameplate1..40): only the ones that exist; the rest lose their mark.
function Marks.UpdateAll()
  local exists = Get("UnitExists")
  for i = 1, MAX_PLATES do
    local unit = "nameplate" .. i
    if exists and exists(unit) then
      Marks.UpdateUnit(unit)
    else
      HideUnit(unit)
    end
  end
end

ns.Events.OnGame("NAME_PLATE_UNIT_ADDED", Marks.UpdateUnit)
ns.Events.OnGame("NAME_PLATE_UNIT_REMOVED", HideUnit)
ns.Events.On("HealersChanged", Marks.UpdateAll)

function Marks.Toggle()
  local on = ns.DB.Config("healerMarks") == false
  ns.DB.SetConfig("healerMarks", on)
  ns.Healers.Refresh()
  ns.Util.Print(on and ns.L["HEALERS_ON"] or ns.L["HEALERS_OFF"])
  Marks.UpdateAll()
end

-- For the tests.
Marks.byUnit = byUnit
