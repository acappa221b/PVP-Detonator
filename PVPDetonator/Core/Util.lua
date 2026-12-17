-- PvP Detonator: small helpers (numbers, time, text).
local _, ns = ...

local Util = {}
ns.Util = Util

-- 12345 -> "12,345" (ptBR: "12.345").
function Util.Number(n)
  n = math.floor((tonumber(n) or 0) + 0.5)
  local sep = (GetLocale and GetLocale() == "ptBR") and "." or ","
  local s = tostring(math.abs(n))
  local out = s:reverse():gsub("(%d%d%d)", "%1" .. sep):reverse()
  if out:sub(1, 1) == sep then
    out = out:sub(2)
  end
  return (n < 0 and "-" or "") .. out
end

-- 2,5 -> "+2" / "-3" / "0".
function Util.Signed(n)
  n = tonumber(n) or 0
  if n > 0 then
    return "+" .. Util.Number(n)
  end
  return Util.Number(n)
end

-- Seconds -> "12:34" or "1:02:03".
function Util.Duration(seconds)
  seconds = math.max(0, math.floor(tonumber(seconds) or 0))
  local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
  if h > 0 then
    return string.format("%d:%02d:%02d", h, m, s)
  end
  return string.format("%d:%02d", m, s)
end

-- A time stamp -> "17/12 21:40".
function Util.When(at)
  if not at or not date then
    return "-"
  end
  return date("%d/%m %H:%M", at)
end

-- How long ago, short ("5 min", "3 h", "2 d").
function Util.Ago(at)
  if not at then
    return "-"
  end
  local age = math.max(0, time() - at)
  if age < 60 then
    return ns.L["AGO_NOW"]
  elseif age < 3600 then
    return string.format(ns.L["AGO_MIN"], math.floor(age / 60))
  elseif age < 86400 then
    return string.format(ns.L["AGO_HOURS"], math.floor(age / 3600))
  end
  return string.format(ns.L["AGO_DAYS"], math.floor(age / 86400))
end

function Util.Percent(part, whole)
  whole = tonumber(whole) or 0
  if whole <= 0 then
    return 0
  end
  return math.floor((tonumber(part) or 0) * 100 / whole + 0.5)
end

function Util.Clamp(v, low, high)
  return math.max(low, math.min(high, v))
end

-- "|cffRRGGBB" for a color table {r, g, b}.
function Util.Hex(color)
  return string.format("|cff%02x%02x%02x", math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5),
    math.floor(color[3] * 255 + 0.5))
end

-- An icon inside a text: |T...|t.
function Util.Icon(texture, size)
  size = size or 14
  return string.format("|T%s:%d:%d:0:0|t", tostring(texture), size, size)
end

function Util.Print(...)
  local text = table.concat({ ... }, " ")
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage("|cffe8443aPvP Detonator|r: " .. text)
  end
end

function Util.CopyTable(t)
  local out = {}
  for k, v in pairs(t) do
    out[k] = type(v) == "table" and Util.CopyTable(v) or v
  end
  return out
end
