-- PvP Detonator: what you buy with Honor and marks. When you buy at a merchant, we read the price
-- (Honor, marks, gold) and keep it once the item is really in your bags.
--
-- "Invested in the gear you have": the sum of the purchases whose item you still have (bags, bank or
-- worn). An item you sold or deleted no longer counts (the owner's rule).
local _, ns = ...

local Purchases = {}
ns.Purchases = Purchases

local Compat, Marks, DB = ns.Compat, ns.Marks, ns.DB

local function MarksOf(costItems)
  local out, any = {}, false
  for itemID, n in pairs(costItems) do
    local key = Marks.KeyForItem(itemID)
    if key then
      out[key] = (out[key] or 0) + n
      any = true
    end
  end
  return any and out or nil
end

-- Called after BuyMerchantItem(index, quantity): waits for the item, then saves the purchase.
local function OnBuy(index, quantity)
  if not DB.char then
    return
  end
  local link = Compat.Call(rawget(_G, "GetMerchantItemLink"), index)
  local itemID = Compat.ItemIDFromLink(link)
  if not itemID then
    return
  end
  local cost = Compat.MerchantCost(index)
  local marks = MarksOf(cost.items)
  if cost.honor <= 0 and not marks then
    return -- not a PvP purchase
  end
  local _, _, _, stack = Compat.Call(rawget(_G, "GetMerchantItemInfo"), index)
  quantity = tonumber(quantity) or 1
  local times = math.max(1, math.floor(quantity / math.max(1, tonumber(stack) or 1)))
  local before = Compat.GetItemCount(itemID, true)
  ns.Events.After(1.5, function()
    if Compat.GetItemCount(itemID, true) <= before then
      return -- the purchase did not happen (not enough Honor, bags full...)
    end
    local entry = { at = time(), itemID = itemID, count = quantity, honor = cost.honor * times, money = cost.money * times }
    if marks then
      entry.marks = {}
      for key, n in pairs(marks) do
        entry.marks[key] = n * times
      end
    end
    table.insert(DB.char.purchases, 1, entry)
    ns.Events.Fire("PurchaseSaved", entry)
  end)
end

-- Do you still have it? Bags, bank (once seen) and what you wear.
function Purchases.StillOwned(itemID)
  return Compat.GetItemCount(itemID, true) > 0
end

-- { honorAll, honorOwned, marksAll = {}, marksOwned = {}, items = n, owned = n }
function Purchases.Summary()
  local out = { honorAll = 0, honorOwned = 0, marksAll = {}, marksOwned = {}, items = 0, owned = 0, moneyAll = 0 }
  for _, p in ipairs(DB.char.purchases) do
    local owned = Purchases.StillOwned(p.itemID)
    out.items = out.items + 1
    out.honorAll = out.honorAll + (p.honor or 0)
    out.moneyAll = out.moneyAll + (p.money or 0)
    if owned then
      out.owned = out.owned + 1
      out.honorOwned = out.honorOwned + (p.honor or 0)
    end
    for key, n in pairs(p.marks or {}) do
      out.marksAll[key] = (out.marksAll[key] or 0) + n
      if owned then
        out.marksOwned[key] = (out.marksOwned[key] or 0) + n
      end
    end
  end
  return out
end

function Purchases.List()
  return DB.char and DB.char.purchases or {}
end

if hooksecurefunc and rawget(_G, "BuyMerchantItem") then
  hooksecurefunc("BuyMerchantItem", OnBuy)
end
