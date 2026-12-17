# CurseForge: what to fill in

Copy each part into the CurseForge "Create project" form.

## Project data

| Field | Value |
|---|---|
| Game | World of Warcraft |
| Project name | PvP Detonator |
| Summary (max 120 characters) | Your PvP hub for WoW: Forever: matches, Honor, marks, rank, BiS gear and an Arathi Basin win prediction. |
| Main category | PvP |
| Other categories | Battleground (under PvP), Bags & Inventory (for the gear list) |
| License | GNU General Public License version 3 (GPLv3) |
| Source / Issues | https://github.com/acappa221b/PVP-Detonator (Issues: https://github.com/acappa221b/PVP-Detonator/issues) |
| Game version | WoW: Forever 1.60.x (interface 16001) |
| Avatar | `assets/brand/store/curseforge-avatar-400.png` |
| Banner | `assets/brand/store/curseforge-banner-1600x400.png` |
| First file | the `PVPDetonator` folder in a zip (`PVPDetonator-0.4.0.zip`), release type "Release" |
| Changelog | the 0.4.0 part of `CHANGELOG.md` |

CurseForge project ID: **1882459** (already in `PVPDetonator/PVPDetonator.toc`).

New versions: push a tag like `v0.4.1`. `.github/workflows/release.yml` packages the addon and sends it
to CurseForge (repository secret `CF_API_KEY`).

## Description (English, paste as Markdown)

```markdown
![PvP Detonator](https://raw.githubusercontent.com/acappa221b/PVP-Detonator/main/assets/brand/store/curseforge-banner-1600x400.png)

**Your PvP hub for WoW: Forever.** Matches, Honor, marks, rank and PvP gear in one clean window.
From the maker of **Auction Detonator**, with the same look. It does not need Auction Detonator.

## Arathi Basin: who wins, and when
A small window takes the place of the game's score bar:
- The points of each team.
- The 5 bases, in the color of their owner. A base under assault blinks.
- **Who will win and in how much time**, from the bases each team holds now.
- The color shows it: **blue** when the Alliance will win, **red** when the Horde will win.
- Hover it: the final score, points per second, and how many bases the other team needs to turn it.
- 3 styles (band, pill, center clock): click the small gear on the window.

## Gear: what to get, and where
- **BiS lists for every class and spec**, in 5 tiers: level 60 starter, PvP rank 0, rank 10,
  full PvP and raid. **Hide raid gear** with one click if you do not raid.
- **A complete catalog of 9,000+ items**: dungeons, quests, vendors, reputation, crafting, PvP.
- For each item: **where** (zone, NPC, boss) and **how** (cost in Honor and marks, rank, reputation).
- Make your own list. Items turn green when they are in your bags.

## Matches, currency and rank
- Wins, losses and leaves for each battleground, with your win rate.
- Honor (now, cap, earned, spent) and the 4 battleground marks, with the mark turn-in quests.
- The 14 ranks on a road: your rank points and what each rank unlocks.

## Commands
- `/pvpd` opens the window. `/pvpd gear` opens the gear tracker.
- `/pvpd ab` turns the Arathi Basin window on or off. `/pvpd abstyle` changes its style.
- `/pvpd status` shows what the game gives the addon (for bug reports).

## Works with (not needed)
AtlasLoot Classic and SpecBisTooltip: when installed, their lists and tooltip lines show in PvP Detonator.

## Languages
English and Português (Brasil).

## Credits
BiS data built from **ForeverMyBis** (MIT; item sources CC BY-SA 4.0). Thank you!
Bugs and ideas: [GitHub Issues](https://github.com/acappa221b/PVP-Detonator/issues).
```

## Descrição (português, se quiser uma segunda parte na página)

```markdown
**Seu hub de PvP no WoW: Forever.** Partidas, honra, marcas, rank e gear PvP em uma janela limpa.
Do mesmo criador do **Auction Detonator**, com o mesmo visual. Não precisa do Auction Detonator.

- **Bacia Arathi:** quem vai ganhar e em quanto tempo, os pontos de cada time e as 5 bases.
  Azul = a Aliança vai ganhar. Vermelho = a Horda vai ganhar. 3 estilos de janela.
- **Gear:** listas de BiS de todas as classes e specs em 5 níveis, com opção de esconder gear de raide.
  Catálogo com mais de 9.000 itens, com onde e como pegar cada um.
- **Partidas, moedas e rank:** vitórias, derrotas, honra, marcas e o caminho dos 14 ranks.
```

## Tags (if the form asks)
pvp, battleground, arathi basin, honor, rank, bis, gear, wow forever
