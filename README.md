# PvP Detonator

A PvP hub addon for **World of Warcraft: Forever** (interface 16001). Same look as Auction Detonator,
but it does not need it.

## Screens

| Screen | What it shows |
|---|---|
| Overview | Rank and its bar, Honor, win rate, Honor in your gear, the 4 marks, last matches |
| Matches | A card per battleground (win/loss, Honor, marks) and every match |
| Currency | Honor (now, cap, earned, spent, invested), the 4 marks, what you bought |
| Rank | The 14 ranks on a road: RP per rank, what each rank unlocks, how much RP you still need |
| Gear | Catalog + your list as a bag. Items turn green when you get them |

## Battleground timers

A small panel shows how long each capture takes, in every battleground. `/pvpd timers` places and
sizes the panel of each one. The capture times and map IDs of WoW: Forever were checked against the
Capping addon (BigWigsMods); the code is our own. `/pvpd timers debug` prints what the map says.

## Install

Copy the `PVPDetonator/` folder to
`C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`.

In the game: `/pvpd`. `/pvpd status` prints what the client gives us (Honor ID, rank, battleground).

## Test without the game

```
luacheck PVPDetonator
luajit tools/smoke.lua PVPDetonator enUS
luajit tools/smoke.lua PVPDetonator ptBR
```

## What is not sure yet

- The rank, RP and price numbers come from fan guides of December 2026 (`Data/Ranks.lua`, `Data/Gear.lua`).
- The Honor currency ID: we try 1901, then look for "Honor" in the currency list (`Core/Compat.lua`).
- The Darkspear Islands mark has no known item ID: the addon learns it from your bags.
- RP comes from the game's rank bar (`GetPVPRankProgress`), so it is an estimate.
- Loot addons (AtlasLoot Classic Forever, Forever Atlas, NeedRoll): we read their favourites/wish
  lists with a guarded search, and their tooltip lines show on hover. Their BiS tables are not
  documented, so they are not read directly yet.

Fonts: Inter (SIL Open Font License 1.1, `Media/Fonts/Inter-LICENSE.txt`).

## PvP BiS data and credits

`PVPDetonator/Data/BiS.lua` holds the best-in-slot lists of every class and spec in 5 gear tiers
(pre-raid, PvP with no rank, PvP up to rank 10, PvP with every rank, raid), every PvP reward (honor,
marks, battleground reputation), and where and how to get each item. Raid gear is marked, and the
Gear screen hides it by default. It is our own copy: no other addon is needed to see it.

- Source: [ForeverMyBIS](https://forevermybis.com) 0.2.102 (MIT). Its item sources are shared under
  CC BY-SA 4.0 (AllTheThings, Efficient Games, Drop Tables, Warcraft Wiki, wowsims). The full notice
  is in `PVPDetonator/Data/BiS-LICENSE.txt`.
- Made again with: `luajit tools/extract_bis.lua <ForeverMyBis/Data folder> PVPDetonator/Data/BiS.lua`.

Optional, read in the game only when installed:

- AtlasLoot Classic (Forever): its BiS and PvP lists show in the Gear screen's list menu.
- SpecBisTooltip and other BiS addons: their data stays inside them (SpecBisTooltip does not allow
  copies), so we only keep the BiS lines they write on an item's tooltip when you hover the item.