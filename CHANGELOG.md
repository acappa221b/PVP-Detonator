# Changelog

## v0.7.1

- Fix: killing blows, honorable kills and deaths of each match were always empty. The game moved the
  scoreboard to a new API, and shows it to addons only when the match ends: we read it then.
- New: the Matches page shows the Rank Points you won in each match.
- Your rank and Rank Points now come straight from the game, always exact: no need to open the PvP
  window.
- Fix: many matches showed a time of 0:00.
- Known limit: WoW Forever hides healing done from addons during a match, so the healer marks cannot
  find enemy healers while you fight.

## v0.7.0

- New: timers for every battleground, in a small panel of their own.
  - Arathi Basin and Darkspear Islands: the time to the capture of each base (60 seconds).
  - Alterac Valley: the time to the capture of each tower, bunker and graveyard (5 minutes).
  - Warsong Gulch and Darkspear Islands: the time for the flag to come back (approximate).
  - Every battleground: the countdown before the match starts.
- The panel shows only in battlegrounds. Drag it to move it, drag its corner to resize it, right
  click for the menu (lock, reset, turn off). Each battleground keeps its own place and size.
- `/pvpd timers` (or the button on the Matches page) sets up the panel of each battleground.

## v0.6.3

- Darkspear Islands: its Mark of Honor (item 274895) is known now. The hub shows the mark's own icon,
  and counts these marks from the start.

## v0.6.2

- Fix: the real cause of "PVPDetonator has been blocked from an action only available to the
  Blizzard UI". WoW Forever blocks addons that listen to the combat log, and the healer marks did.
  Now they find enemy healers from the battleground scoreboard (healing done), with no combat log.
- `/pvpd blocked` now also shows which part of the addon was running when the game blocked it.

## v0.6.1

- Fix: "PVPDetonator has been blocked from an action only available to the Blizzard UI". The rank
  reader looked inside every window the game opened, and some of them are protected. Now it reads
  only the PvP windows, and never a protected frame.

## v0.6.0

- Removed: the score windows of Arathi Basin and the other battlegrounds. The game's own score bar
  is used again in every battleground.
- New: your honorable kills on the overview, in big numbers under a skull. It also shows today's
  kills and your killing blows in the saved matches.
- Gear: one list menu, with no menus inside menus. It has all gear, all PvP items, then the BiS list
  of every spec (your class first). A spec's list joins our data and the same list of your loot
  addons. The lists do not show which addon an item comes from.
- Gear: each item shows once. The same item in many copies (one per level, one per side) now shows
  as one row, the best copy you can use.

## v0.5.3

Fix: "PVPDetonator has been blocked from an action only available to the Blizzard UI" and the
"large number of Lua errors" warning.

- The healer marks read a field on every name plate, also outside battlegrounds. Friendly name
  plates are protected, and reading them made the game block the addon. Now the marks touch a name
  plate only in a battleground, only for an enemy healer, and never a protected plate. The marks are
  kept in the addon's own list, not on the plate.
- New: when the game blocks PvP Detonator, the chat shows the blocked function (`/pvpd blocked`
  lists the last 10), so any other cause can be found fast.

## v0.5.2

Fix: the game warned that PvP Detonator used too much CPU (at login and in battlegrounds).

- Login: the BiS data (9,000+ items) now loads in small pieces after login, one per frame, out of
  combat. Login work is about 10 times smaller.
- Battlegrounds: the healer marks listen to the combat log only inside battlegrounds, with the least
  work per line. Honor is read once per burst of kills, and the Honor search runs at most once a
  minute. Warsong Gulch asks for the scoreboard every 10 seconds, not every second.
- The rank watcher no longer looks at every window of the game. The battleground window animates
  20 times a second, not every frame.
- New: `/pvpd cpu` shows the time each part of the addon used (to find a slow part).

## v0.5.0

- **Healer marks**: enemy healers get a small green cross above their name plate in battlegrounds.
  The addon finds them from the combat log: a healer talent (Holy Shock, Swiftmend, Mana Tide Totem,
  Power Infusion...) or 4 heals in 60 seconds. `/pvpd healers` turns it on or off.
- **A window for every battleground**, in the place of the game's score bar, with the same 3 styles:
  - Warsong Gulch: the captures and who carries each flag.
  - Alterac Valley, Darkspear Islands and the others: the two scores, who will win and in how much
    time (from the speed of the last 3 minutes).
- `/pvpd bgdebug` shows what the game gives in a battleground (for bug reports).

## v0.4.0 (first public release)

- **Arathi Basin window**: who will win, the points of each team, the time left and the 5 bases
  (a base under assault blinks). It takes the place of the game's score bar. 3 styles: click the
  small gear on the window (or `/pvpd abstyle`). `/pvpd ab` turns it on or off.
- **Gear**: BiS lists for every class and spec, in 5 tiers (level 60 starter, PvP rank 0, rank 10,
  full PvP, raid). Raid gear can be hidden. A complete catalog of 9,000+ items with where and how to
  get each one (dungeon, quest, vendor, reputation, craft, PvP).
- **Matches**: wins, losses and leaves per battleground, Honor and marks per match.
- **Currency**: Honor (now, cap, earned, spent), the 4 marks and the mark turn-in quests.
- **Rank**: the 14 ranks on a road, your RP and what each rank unlocks.
- Reads AtlasLoot and SpecBisTooltip in the game when they are installed (not needed).
- English and Brazilian Portuguese.