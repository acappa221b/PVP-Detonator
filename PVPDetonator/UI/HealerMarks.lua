-- PvP Detonator: the healer mark on the name plates. A small dark tile with a green cross, above the
-- name plate of an enemy healer (Track/Healers.lua finds them).
local _, ns = ...

local Marks = {}
ns.HealerMarks = Marks

local GREEN = { 0.25, 0.9, 0.4 }
local SIZE = 20

local function MakeMark(plate)
  local mark = CreateFrame("Frame", nil, plate)
  mark:SetSize(SIZE, SIZE)
  mark:SetPoint("BOTTOM", plate, "TOP", 0, 6)
  mark:SetFrameStrata("HIGH")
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

-- Our mark on a plate (a plain field read: never a method of the plate).
local function MarkOf(plate)
  return type(plate) == "table" and rawget(plate, "PVPDetonatorHealer") or nil
end

local function PlateFor(unit)
  local plates = rawget(_G, "C_NamePlate")
  if not (plates and plates.GetNamePlateForUnit) then
    return nil
  end
  local ok, plate = pcall(plates.GetNamePlateForUnit, unit)
  return ok and plate or nil
end

local function IsEnemyPlayer(unit)
  local isPlayer = rawget(_G, "UnitIsPlayer")
  local isEnemy = rawget(_G, "UnitIsEnemy")
  return isPlayer and isEnemy and isPlayer(unit) and isEnemy("player", unit)
end

function Marks.UpdateUnit(unit)
  local plate = PlateFor(unit)
  if not plate then
    return
  end
  local name = UnitName(unit)
  local show = ns.Healers.Active() and IsEnemyPlayer(unit) and ns.Healers.Is(name)
  if show then
    local mark = MarkOf(plate) or MakeMark(plate)
    rawset(plate, "PVPDetonatorHealer", mark)
    mark:Show()
  elseif MarkOf(plate) then
    MarkOf(plate):Hide()
  end
end

function Marks.UpdateAll()
  local plates = rawget(_G, "C_NamePlate")
  if not (plates and plates.GetNamePlates) then
    return
  end
  local ok, list = pcall(plates.GetNamePlates)
  for _, plate in ipairs(ok and list or {}) do
    local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    if unit then
      Marks.UpdateUnit(unit)
    elseif MarkOf(plate) then
      MarkOf(plate):Hide()
    end
  end
end

ns.Events.OnGame("NAME_PLATE_UNIT_ADDED", Marks.UpdateUnit)
ns.Events.OnGame("NAME_PLATE_UNIT_REMOVED", function(unit)
  local plate = PlateFor(unit)
  if MarkOf(plate) then
    MarkOf(plate):Hide()
  end
end)
ns.Events.On("HealersChanged", Marks.UpdateAll)

function Marks.Toggle()
  local on = ns.DB.Config("healerMarks") == false
  ns.DB.SetConfig("healerMarks", on)
  ns.Healers.Refresh()
  ns.Util.Print(on and ns.L["HEALERS_ON"] or ns.L["HEALERS_OFF"])
  Marks.UpdateAll()
end
