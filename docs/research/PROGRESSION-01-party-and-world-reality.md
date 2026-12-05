# PROGRESSION-01 — Party and world reality per chapter

What a party really has when a fight comes: its levels, armour class, to-hit, attacks, hit points, saving
throws and spell slots, and which scrolls, potions, wands and enchanted weapons the world has handed out by
then. Encounter design reads this page instead of guessing (ENCOUNTERS.md, "How strong the party may be").
Gameplay decisions stay Christopher's; this page gathers facts.

**Sources, read 2026-12-06:** every number comes from the game files of the no-SR lab `eet-nosr-2`
(`%USERPROFILE%\Games\BGSE-Lab\eet-nosr-2\game`, read-only) through `tools/progression_ledger.py`. The SR lab
`scs-reference` named in the task no longer exists on this machine, so only the no-SR lab was read. No game
was run. Its mod list is in the data file (`game.mods`); what matters here: SCS 35.21 with "fine" weapons
instead of many +1 weapons (#3021), fewer helpful items (#4215), no ammunition in random containers (#4218),
wider random scrolls (#3505) and potions for NPCs (#6100); Item Randomiser 8.1.1 Mode 1 (in-game scripts);
cdtweaks maximum HP at level 1 (#2999), true grandmastery (#2210) and the un-nerfed spell tables
(#2250-#2280); the XP cap removed (#2090). The chapter caps below are the modpack's component 652 caps
(ENCOUNTERS.md), not this lab's.

Data: [`docs/research/data/progression-ledger.json.gz`](data/progression-ledger.json.gz) (gzip JSON, schema
`bgse-progression-ledger-v1`: 49,861 item sources, 1,997 items, 976 areas with a stage, none without).
The tables on this page are printed by `python -I tools/progression_ledger.py tables`.

## Asking it

```
python -I tools/progression_ledger.py query --area BG3500        # the frame for an area, at the stage a party usually gets there
python -I tools/progression_ledger.py query --chapter 3          # a chapter: 1-7 BG1, 8-12 SoD, 13-19 SoA, 20-22 ToB, or BG1:3, SoD:9 ...
python -I tools/progression_ledger.py party --chapter SoD:9 --json
python -I tools/progression_ledger.py spell Breach "Spell Thrust"
python -I tools/progression_ledger.py build "%USERPROFILE%\Games\BGSE-Lab\eet-nosr-2\game" --label eet-nosr-2
```

`query` answers in well under a second from the data file: the stage, the reference party, the key scrolls
in reach, enchanted weapons by tier, potions and wands. `build` reads a whole game in about 80 seconds and is
read-only. Unit tests: `tests/unit/test_progression_ledger.py` (a synthetic game; no lab needed).

## How it reads the world

- **Stages.** EET's `CHAPTER` global: BG1 0-7, SoD 7-12, SoA 13-19, ToB 20-22, one stage each
  (`BG1:3`, `SoD:9`, `SoA:15` ...), each with the component 652 XP cap.
- **When an area opens.** Curated gates for the world-map areas (`tools/progression_regions.py`, `REGIONS`,
  each with its reason); from there travel regions (deactivated ones too), region scripts, area and creature
  scripts and dialogs that move the party (`LeaveAreaLUA`, `StartCutScene`, `ChangeAIScript` chains), with the
  chapter condition of the block that does it. Areas only a joinable NPC or a cutscene reaches have a curated
  prefix row (`PREFIX_REGIONS`); Black Pits II, the tutorial, dreams and cutscene stages are outside the
  campaign (`OUTSIDE_PREFIXES`).
- **First and usual.** Each area has its gate ("first": the earliest it can be entered) and the stage a party
  usually goes there (`TYPICAL`: Durlag's Tower, Ulgoth's Beard and the islands in chapter 6, Sharp Teeth and
  Spider Wood in chapter 3, Windspear Hills after chapter 2, Watcher's Keep from chapter 6 ...; each from the
  fight levels of FIGHTS-01 or the quest levels).
- **Item sources.** Containers, placed creatures and spawn points (their droppable items), stores (stock,
  unlimited where the store says so), `GiveItemCreate`/`CreateItem` in scripts and dialogs with their chapter
  conditions, creatures that scripts and dialogs create, the game's random-treasure rows (`RNDTRES.2DA`, each
  entry with its share) and Item Randomiser's pools.
- **What does not count as found.** Items of creatures that are not hostile when placed (EA below 200:
  merchants, Drizzt, joinable NPCs) need theft, murder or a turned quest; they are listed apart, never as
  found. Items whose ITM lacks the Droppable flag (0x4) stay on the corpse (monster rings such as `INVULNER`,
  AC -20; SCS's AI potions `DW#PTNxx`; the planetar's sword). Undroppable inventory slots likewise.
- **Item Randomiser (Mode 1).** At the start `FLTIER<tier>` rolls, for every pool item, one of the tier's
  locations (`RandomNum`); the location script `FL<tier>T<n>` creates it there. The ledger counts each pool
  item once per location with the chance 1/locations and leaves the location scripts out of the certain
  script gifts.
- **SoD to SoA.** EET takes everything the party carries into `K#ImportContainer` (AR0602) and never gives it
  back: SoA and ToB stages count only SoA and ToB sources.
- **Hidden rewards.** The Amkethran smith's joke weapons (`SECRET01`-`SECRET05`, behind
  `Global("PantArmorDone")`) are never typical gear (`HIDDEN_REWARDS`).

## The reference party

Eight single-class humans, each at the level the chapter's XP cap allows (the cap is the ceiling, so these
are the strongest a careful party is; a full party of six earns less and multiclasses split their XP):

| Role | Line | Scores (STR/DEX/CON, WIS) | Fights with |
| --- | --- | --- | --- |
| fighter | front | 18/75, 17, 17 | best one-handed weapon and shield, proficiency pips in it (2 at level 1, +1 at 3/6/9 up to the class limit) |
| paladin | front | 17, 14, 16, WIS 13 | as the fighter, 2 pips |
| cleric | front | 16, 14, 16, WIS 17 | best usable melee weapon and shield, 1 pip |
| druid | front | 13, 15, 15, WIS 17 | best usable melee weapon, 1 pip |
| thief | back | DEX 18, CON 15 | bow, sling or crossbow with its best ammunition |
| bard | back | DEX 17, CON 14 | as the thief |
| mage, sorcerer | back | DEX 16, CON 14 | sling or darts; robes only |

- **Hit points:** full at level 1 (cdtweaks #2999), then the class die's average per level (min-max shows the
  rolled range), with the CON bonus while dice are rolled. No double damage anywhere (ENCOUNTERS.md,
  Christopher 2026-11-12).
- **Gear, two columns.** *Typical*: everything a party finds for certain, or more likely than not, by the stage
  it usually reaches each area, shared out in role order (fighter, paladin, cleric, druid, thief, bard, mage,
  sorcerer: one copy, one wearer), nothing bought. *Best*: everything with any chance from the area's gate on,
  plus what stores sell (limited stock stays limited). Best is the ceiling, reached only by a party that
  plunders Durlag's Tower at level 5; design against typical and let best bound the surprises.
- **AC** = the armour's base (or 10) minus shield, ring, cloak, amulet, helmet, boots, belt, bracer bonuses
  and DEX. **THAC0** = the class table minus STR (with 18/xx), the weapon pips' bonus and the weapon's to-hit
  (DEX, launcher and ammunition for missiles). **APR** from `WSPATCK.2DA` with the pips (half attacks shown
  as .5), launchers by their rate. **Saves** from the class tables, paladins -2, plus items. **Slots** from the
  lab's spell tables; priests add the WIS bonus only to levels they already have.

### Levels and spell slots

| Stage | Levels F/P/C/D/T/B/M/S | Cleric slots | Druid slots | Mage slots | Sorcerer slots |
| --- | --- | --- | --- | --- | --- |
| BG1:0 | 5/4/5/5/5/5/4/4 | 5 5 2 | 5 5 2 | 3 2 | 6 3 |
| BG1:1 | 5/4/5/5/5/5/4/4 | 5 5 2 | 5 5 2 | 3 2 | 6 3 |
| BG1:2 | 5/4/5/5/5/5/4/4 | 5 5 2 | 5 5 2 | 3 2 | 6 3 |
| BG1:3 | 5/5/5/6/6/6/5/5 | 5 5 2 | 5 5 3 | 4 2 1 | 6 4 |
| BG1:4 | 6/5/6/6/6/6/5/5 | 5 5 3 | 5 5 3 | 4 2 1 | 6 4 |
| BG1:5 | 7/6/7/8/7/7/7/7 | 5 5 3 1 | 5 5 4 2 | 4 3 2 1 | 6 6 4 |
| BG1:6 | 7/7/7/8/8/8/7/7 | 5 5 3 1 | 5 5 4 2 | 4 3 2 1 | 6 6 4 |
| BG1:7 | 8/8/8/10/10/10/9/9 | 5 5 4 2 | 6 6 4 3 2 | 4 3 3 2 1 | 6 6 6 4 |
| SoD:7 | 8/8/8/10/10/10/9/9 | 5 5 4 2 | 6 6 4 3 2 | 4 3 3 2 1 | 6 6 6 4 |
| SoD:8 | 8/8/8/11/10/10/9/9 | 5 5 4 2 | 7 6 5 3 2 1 | 4 3 3 2 1 | 6 6 6 4 |
| SoD:9 | 9/8/9/11/11/11/10/10 | 6 6 4 2 1 | 7 6 5 3 2 1 | 4 4 3 2 2 | 6 6 6 5 3 |
| SoD:10 | 9/9/9/12/11/11/10/10 | 6 6 4 2 1 | 8 7 6 3 2 2 | 4 4 3 2 2 | 6 6 6 5 3 |
| SoD:11 | 9/9/9/12/11/11/11/11 | 6 6 4 2 1 | 8 7 6 3 2 2 | 4 4 4 3 3 | 6 6 6 6 4 |
| SoD:12 | 10/9/10/12/12/12/11/11 | 6 6 4 3 2 | 8 7 6 3 2 2 | 4 4 4 3 3 | 6 6 6 6 4 |
| SoA:13 | 10/9/10/12/12/12/11/11 | 6 6 4 3 2 | 8 7 6 3 2 2 | 4 4 4 3 3 | 6 6 6 6 4 |
| SoA:14 | 12/11/12/13/14/14/12/12 | 8 7 6 3 2 2 | 8 8 7 4 2 2 | 4 4 4 4 4 1 | 6 6 6 6 5 3 |
| SoA:15 | 18/16/19/14/21/21/16/16 | 11 11 9 8 6 4 2 | 8 8 7 5 3 2 1 | 5 5 5 5 5 3 2 1 | 6 6 6 6 6 6 5 3 |
| SoA:16 | 19/17/20/14/23/23/17/17 | 11 11 10 8 7 5 2 | 8 8 7 5 3 2 1 | 5 5 5 5 5 3 3 2 | 6 6 6 6 6 6 6 4 |
| SoA:17 | 21/18/22/16/24/24/18/18 | 11 11 10 9 9 6 3 | 9 9 8 6 6 6 6 | 5 5 5 5 5 3 3 2 1 | 6 6 6 6 6 6 6 5 3 |
| SoA:18 | 22/19/23/18/25/25/19/19 | 11 11 10 9 9 7 3 | 10 10 9 8 6 6 6 | 5 5 5 5 5 3 3 3 1 | 6 6 6 6 6 6 6 6 4 |
| SoA:19 | 22/19/23/18/25/25/19/19 | 11 11 10 9 9 7 3 | 10 10 9 8 6 6 6 | 5 5 5 5 5 3 3 3 1 | 6 6 6 6 6 6 6 6 4 |
| ToB:20 | 28/24/30/25/32/32/23/23 | 11 11 10 9 9 9 8 | 11 11 10 9 9 7 7 | 5 5 5 5 5 5 5 5 3 | 7 7 7 7 7 7 6 6 6 |
| ToB:21 | 40/34/43/31/46/46/31/31 | 13 13 12 11 11 11 11 | 11 11 10 9 9 7 7 | 8 8 8 8 8 8 8 7 7 | 8 8 8 8 8 8 8 8 8 |
| ToB:22 | 43/37/47/32/50/50/33/33 | 13 13 12 11 11 11 11 | 11 11 10 9 9 7 7 | 8 8 8 8 8 8 8 7 7 | 8 8 8 8 8 8 8 8 8 |

### Front line (typical/best where they differ)

| Stage | XP cap | Fighter AC | Paladin AC | Cleric AC | Druid AC | Fighter THAC0 | Fighter APR | Fighter HP avg (min-max) | Fighter saves D/W/P/B/S |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| BG1:0 | 16,000 | 4/0 | 10/4 | 10/4 | 9/5 | 11 | 1.5 | 47 (29-65) | 11/13/12/13/14 |
| BG1:1 | 16,000 | -3/-13 | 2/-8 | 2/-5 | 4/-2 | 10/8 | 1.5 | 47 (29-65) | 11/13/12/13/14 |
| BG1:2 | 16,000 | -3/-13 | 0/-8 | 2/-5 | 3/-2 | 8 | 1.5 | 47 (29-65) | 11/13/12/13/14 |
| BG1:3 | 20,000 | -7/-13 | 0/-8 | 2/-5 | 3/-2 | 8 | 1.5 | 47 (29-65) | 8/10/9/10/11 |
| BG1:4 | 32,000 | -7/-13 | -1/-8 | 2/-5 | 3/-2 | 7 | 1.5 | 56 (33-78) | 8/10/9/10/11 |
| BG1:5 | 64,000 | -10/-14 | -3/-8 | -2/-7 | -2/-5 | 6 | 2 | 64 (37-91) | 5/7/6/7/8 |
| BG1:6 | 85,000 | -14 | -7/-8 | -5/-7 | -4/-6 | 6 | 2 | 64 (37-91) | 2/4/3/4/5 |
| BG1:7 | 161,000 | -14 | -7/-8 | -5/-7 | -4/-7 | 5 | 2 | 72 (41-104) | 2/4/3/4/5 |
| SoD:7 | 161,000 | -14 | -10 | -8/-9 | -6/-7 | 5 | 2 | 72 (41-104) | 2/4/3/4/5 |
| SoD:8 | 200,000 | -14 | -10 | -8/-9 | -6/-7 | 5 | 2 | 72 (41-104) | 2/4/3/4/5 |
| SoD:9 | 250,000 | -15 | -10 | -8/-9 | -7 | 4 | 3 | 81 (45-117) | -3/2/1/1/3 |
| SoD:10 | 350,000 | -15/-16 | -11 | -8/-9 | -7/-8 | 4 | 3 | 81 (45-117) | -3/2/1/1/3 |
| SoD:11 | 420,000 | -15/-16 | -11 | -8/-9 | -7/-8 | 2 | 3 | 81 (45-117) | -3/2/1/-1/3 |
| SoD:12 | 500,000 | -15/-16 | -11 | -8/-9 | -7/-8 | 1 | 3 | 84 (48-120) | -3/2/1/-1/3 |
| SoA:13 | 500,000 | -2/-6 | 3/1 | 3/2 | 4/2 | 4 | 3 | 84 (48-120) | 7/9/8/8/5 |
| SoA:14 | 1,000,000 | -20/-21 | -14/-16 | -10/-12 | -5/-10 | -1 | 3 | 90 (54-126) | -2/0/-1/-6/1 |
| SoA:15 | 2,500,000 | -21 | -14/-16 | -10/-12 | -6/-10 | -7 | 3.5 | 108 (72-144) | -6/-4/-5/-10/-3 |
| SoA:16 | 2,900,000 | -21 | -14/-16 | -10/-12 | -6/-10 | -8 | 3.5 | 111 (75-147) | -6/-4/-5/-10/-3 |
| SoA:17 | 3,250,000 | -23 | -17/-18 | -13/-14 | -10/-11 | -10 | 3.5 | 117 (81-153) | -6/-4/-5/-10/-3 |
| SoA:18 | 3,500,000 | -23 | -17/-18 | -14/-15 | -10/-11 | -10 | 3.5 | 120 (84-156) | -6/-4/-5/-10/-3 |
| SoA:19 | 3,500,000 | -23 | -18/-19 | -14/-15 | -11 | -10 | 3.5 | 120 (84-156) | -6/-4/-5/-10/-3 |
| ToB:20 | 5,000,000 | -23 | -19 | -18 | -12 | -10 | 3.5 | 138 (102-174) | -6/-4/-5/-10/-3 |
| ToB:21 | 8,000,000 | -23/-29 | -19 | -18 | -12 | -10 | 3.5 | 174 (138-210) | -6/-4/-5/-10/-3 |
| ToB:22 | 8,900,000 | -23/-29 | -19 | -18 | -12 | -10 | 3.5 | 183 (147-219) | -6/-4/-5/-10/-3 |

### Back line

| Stage | Thief AC | Bard AC | Mage AC | Sorcerer AC | Thief THAC0 / APR | Mage HP avg (min-max) | Mage saves D/W/P/B/S |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| BG1:0 | 6/3 | 7/4 | 8 | 8 | 16 / 1 | 12 (7-16) | 14/11/13/15/12 |
| BG1:1 | 3/0 | 1 | 6/3 | 8/3 | 14/10 / 2 | 12 (7-16) | 14/11/13/15/12 |
| BG1:2 | 2/0 | 1 | 6/3 | 6/3 | 14/10 / 2 | 12 (7-16) | 14/11/13/15/12 |
| BG1:3 | 2/0 | 1 | 6/3 | 6/3 | 11/10 / 1 | 14 (8-20) | 14/11/13/15/12 |
| BG1:4 | 2/0 | 1 | 4/3 | 6/3 | 11/10 / 2 | 14 (8-20) | 14/11/13/14/12 |
| BG1:5 | 1/-1 | 1/0 | 3/2 | 3/2 | 10/9 / 2 | 19 (10-28) | 12/8/10/12/9 |
| BG1:6 | -1 | 0 | 2 | 3/2 | 10/9 / 2 | 19 (10-28) | 11/7/9/11/8 |
| BG1:7 | -1 | 0 | 2 | 2 | 9/8 / 2 | 24 (12-36) | 11/7/9/11/8 |
| SoD:7 | -3/-4 | -2/-5 | 2/1 | 2/1 | 8 / 2 | 24 (12-36) | 11/7/9/11/8 |
| SoD:8 | -3/-4 | -2/-5 | 2/0 | 2/1 | 8 / 2 | 24 (12-36) | 11/7/9/11/8 |
| SoD:9 | -3/-4 | -2/-5 | 2/-1 | 2/1 | 7 / 2 | 26 (13-40) | 11/7/9/11/8 |
| SoD:10 | -5 | -3/-5 | 0/-1 | 2/-1 | 5 / 1 | 26 (13-40) | 11/7/9/11/8 |
| SoD:11 | -5 | -3/-5 | 1/-1 | 0/-1 | 5 / 1 | 28 (14-41) | 8/4/6/8/5 |
| SoD:12 | -5 | -3/-5 | 1/-1 | 0/-1 | 5 / 1 | 28 (14-41) | 8/4/6/8/5 |
| SoA:13 | 3/0 | 2 | 5 | 6 | 12 / 2 | 28 (14-41) | 11/7/9/11/8 |
| SoA:14 | -7/-10 | -3/-6 | -2/-3 | 0/-2 | 6/4 / 2 | 28 (15-42) | 8/7/9/11/8 |
| SoA:15 | -6/-10 | -4/-6 | -2/-3 | 0/-2 | 2/0 / 2 | 32 (19-46) | 10/5/7/9/1 |
| SoA:16 | -8/-10 | -4/-6 | -2/-3 | -1/-2 | 0 / 2 | 34 (20-47) | 9/4/6/8/5 |
| SoA:17 | -8/-10 | -5/-7 | -2/-3 | 0/-2 | 0 / 2 | 34 (21-48) | 9/4/6/8/5 |
| SoA:18 | -7/-10 | -4/-7 | -2/-3 | -1/-2 | 0 / 2 | 36 (22-49) | 9/4/6/8/5 |
| SoA:19 | -7/-10 | -4/-7 | -2/-3 | -1/-3 | 0 / 2 | 36 (22-49) | 9/4/6/8/5 |
| ToB:20 | -11 | -7/-8 | 0/-3 | 0/-3 | -1 / 2 | 40 (26-53) | 6/1/-2/5/2 |
| ToB:21 | -11 | -7/-8 | 0/-3 | 0/-3 | -1/-9 / 2 | 48 (34-61) | 6/1/-2/5/2 |
| ToB:22 | -11 | -7/-8 | 0/-3 | 0/-3 | -1/-9 / 2 | 50 (36-63) | 6/1/-2/5/2 |

## What the world hands out

"First" is the earliest stage with any chance (the area's gate), "usual" the stage a party usually gets
there, "certain" the first stage with a certain source (found or bought), "first store" the first shop.
"Copies found for certain" counts sure finds (no stores) per campaign. Chances below 1 are Item Randomiser
locations and random-treasure rows.

### Key scrolls

| Spell | Scroll | Class, level | First | Usual | Certain | First store | Copies found for certain BG1 / SoD / SoA+ToB |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Breach | `SCRL6U` | wizard 5 | SoD:7 | SoD:7 | SoD:7 | SoD:7 | 0 / 1 / 3 |
| Secret Word | `SCRL6O` | wizard 4 | BG1:5 | BG1:5 | BG1:5 | BG1:5 | 0 / 1 / 0 |
| Spell Thrust | `SCRL6J` | wizard 3 | SoD:7 | SoD:7 | SoD:7 | SoD:7 | 0 / 0 / 2 |
| Ruby Ray of Reversal | `SCRL8G` | wizard 7 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 0 |
| Pierce Magic | `SCRL7L` | wizard 6 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 0 |
| Khelben's Warding Whip | `SCRL8H` | wizard 7 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 0 |
| Spellstrike | `SCRL9M` | wizard 9 | SoA:14 | SoA:15 | SoA:14 | SoA:14 | 0 / 0 / 0 |
| Lower Resistance | `SCRL6V` | wizard 5 | SoD:7 | SoD:7 | SoD:7 | SoA:14 | 0 / 2 / 0 |
| Dispel Magic | `SCRL1E` | wizard 3 | BG1:1 | BG1:1 | BG1:5 | BG1:5 | 1 / 0 / 4 |
| Remove Magic | `SCRLA7` | wizard 3 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 2 |
| True Sight | `SCRL7M` | wizard 6 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 6 |
| Detect Invisibility | `SCRL87` | wizard 2 | BG1:1 | BG1:1 | BG1:1 | BG1:1 | 0 / 0 / 1 |
| Oracle | `SCRL6W` | wizard 5 | SoD:7 | SoD:7 | SoD:7 | SoD:7 | 0 / 0 / 1 |
| Chaotic Commands | `SCRL5F` | priest 5 | BG1:1 | BG1:6 | BG1:1 | SoD:7 | 1 / 3 / 2 |
| Free Action | `SCRL58` | priest 4 | SoD:7 | SoD:7 | SoD:7 | SoD:7 | 0 / 3 / 1 |
| Stoneskin | `SCRL2B` | wizard 4 | SoD:7 | SoD:7 | SoD:7 | SoD:7 | 0 / 0 / 0 |
| Stoneskin | `SCRL1V` | wizard 4 | SoD:10 | SoD:10 | SoD:10 | SoA:17 | 0 / 1 / 0 |
| Protection From Normal Weapons | `SCRL6T` | wizard 5 | SoA:13 | SoA:13 | SoA:14 | SoA:14 | 0 / 0 / 0 |
| Protection From Magical Weapons | `SCRL7O` | wizard 6 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 2 |
| Minor Globe of Invulnerability | `SCRL1Z` | wizard 4 | BG1:1 | BG1:1 | BG1:5 | BG1:5 | 0 / 1 / 1 |
| Globe of Invulnerability | `SCRL7F` | wizard 6 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 0 |
| Spell Immunity | `SCRL6S` | wizard 5 | SoD:11 | SoD:11 | SoD:11 | SoA:14 | 0 / 1 / 0 |
| Spell Shield | `SCRL8X` | wizard 5 | SoD:11 | SoD:11 | SoD:11 | SoA:14 | 0 / 1 / 0 |
| Spell Deflection | `SCRL7V` | wizard 6 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 0 |
| Spell Turning | `SCRL8D` | wizard 7 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 0 |
| Mislead | `SCRL7K` | wizard 6 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 7 |
| Improved Invisibility | `SCRL1Y` | wizard 4 | BG1:1 | BG1:6 | BG1:1 | BG1:1 | 0 / 1 / 1 |
| Mirror Image | `SCRL96` | wizard 2 | BG1:1 | BG1:1 | BG1:1 | BG1:1 | 2 / 0 / 4 |
| Haste | `SCRL1H` | wizard 3 | BG1:1 | BG1:1 | BG1:1 | BG1:5 | 6 / 0 / 5 |
| Improved Haste | `SCRL7Q` | wizard 6 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 1 |
| Absolute Immunity | `SCRL9P` | wizard 9 | SoA:14 | SoA:14 | SoA:14 | SoA:14 | 0 / 0 / 0 |
| Spell Trap | `SCRL9L` | wizard 9 | SoA:14 | SoA:15 | SoA:14 | SoA:14 | 0 / 0 / 0 |

True Seeing and Death Ward are priest spells with no scroll in this game; Contingency, Chain Contingency and
the sequencers are not sold or found as scrolls under those names.

### Important potions

| Potion | Resref | First | Usual | Certain | First store | Copies found for certain BG1 / SoD / SoA+ToB |
| --- | --- | --- | --- | --- | --- | --- |
| Potion of Healing | `POTN08` | BG1:0 | BG1:0 | BG1:0 | BG1:0 | 134 / 96 / 83 |
| Potion of Healing | `POTN25` | BG1:1 | BG1:2 | BG1:1 | BG1:5 | 4 / 2 / 4 |
| Potion of Extra Healing | `POTN52` | BG1:1 | BG1:6 | BG1:7 | SoD:7 | 1 / 94 / 308 |
| Potion of Superior Healing | `POTN55` | SoD:7 | SoD:7 | SoD:7 | SoA:14 | 0 / 1 / 150 |
| Potion of Heroism | `POTN09` | BG1:1 | BG1:1 | BG1:1 | BG1:5 | 20 / 12 / 5 |
| Potion of Invisibility | `POTN10` | BG1:1 | BG1:1 | BG1:1 | BG1:5 | 11 / 19 / 142 |
| Potion of Invulnerability | `POTN11` | BG1:1 | BG1:2 | BG1:2 | BG1:5 | 7 / 6 / 27 |
| Potion of Invulnerability | `POTN40` | BG1:1 | BG1:5 | BG1:1 | SoA:14 | 2 / 0 / 3 |
| Oil of Speed | `POTN14` | BG1:1 | BG1:1 | BG1:1 | BG1:5 | 21 / 6 / 27 |
| Oil of Speed | `POTN23` | BG1:1 | BG1:1 | BG1:1 | BG1:5 | 6 / 1 / 1 |
| Potion of Magic Shielding | `POTN35` | BG1:4 | BG1:4 | BG1:4 | BG1:5 | 1 / 4 / 5 |
| Potion of Magic Protection | `POTN34` | BG1:1 | BG1:2 | BG1:1 | BG1:5 | 4 / 1 / 4 |
| Potion of Mind Focusing | `POTN37` | BG1:1 | BG1:1 | BG1:1 | BG1:1 | 1 / 5 / 6 |
| Potion of Clarity | `POTN21` | BG1:0 | BG1:0 | BG1:0 | BG1:5 | 2 / 19 / 6 |
| Potion of Freedom | `POTN45` | BG1:1 | BG1:1 | BG1:1 | BG1:1 | 9 / 4 / 3 |
| Potion of Fire Resistance | `POTN02` | BG1:1 | BG1:1 | BG1:1 | BG1:1 | 6 / 15 / 18 |
| Potion of Cold Resistance | `POTN22` | BG1:1 | BG1:1 | BG1:1 | BG1:1 | 2 / 0 / 1 |
| Antidote | `POTN20` | BG1:0 | BG1:0 | BG1:0 | BG1:0 | 26 / 6 / 61 |
| Antidote | `POTN32` | BG1:1 | BG1:2 | BG1:1 | BG1:5 | 4 / 2 / 5 |
| Potion of Mirrored Eyes | `POTN38` | BG1:1 | BG1:1 | BG1:1 | BG1:1 | 3 / 1 / 0 |
| Potion of Defense | `POTN24` | BG1:1 | BG1:1 | BG1:1 | BG1:5 | 7 / 8 / 9 |
| Potion of Regeneration | `POTN42` | BG1:1 | BG1:1 | BG1:1 | BG1:1 | 2 / 1 / 7 |
| Potion of Power | `POTN41` | BG1:1 | BG1:1 | BG1:1 | BG1:5 | 1 / 5 / 1 |
| Potion of Absorption | `POTN18` | BG1:1 | BG1:2 | BG1:1 | BG1:5 | 7 / 4 / 1 |
| Potion of Stone Giant Strength | `POTN12` | BG1:1 | BG1:1 | BG1:4 | BG1:5 | 1 / 2 / 1 |
| Potion of Fire Giant Strength | `POTN05` | BG1:1 | BG1:2 | BG1:1 | BG1:5 | 5 / 4 / 10 |
| Potion of Storm Giant Strength | `POTN07` | BG1:1 | BG1:5 | BG1:1 | BG1:5 | 3 / 3 / 3 |
| Potion of Fortitude | `POTN28` | BG1:3 | BG1:3 | BG1:3 | BG1:5 | 5 / 2 / 7 |
| Elixir of Health | `POTN17` | BG1:0 | BG1:0 | BG1:0 | BG1:0 | 10 / 17 / 22 |

### Enchanted weapons and ammunition by tier

Each cell: items certain by the usual stage / in reach by the usual stage / with any chance by the gate
(weapons, launchers and ammunition by the ITM's enchantment; SoA counts only SoA sources).

| Stage | +1 | +2 | +3 | +4 | +5 | +6 |
| --- | --- | --- | --- | --- | --- | --- |
| BG1:0 | - | - | - | - | - | - |
| BG1:1 | 18 / 19 / 25 | 2 / 2 / 11 | 0 / 1 / 6 | - | 0 / 1 / 1 | - |
| BG1:2 | 20 / 20 / 25 | 2 / 2 / 11 | 1 / 2 / 7 | - | 0 / 1 / 1 | - |
| BG1:3 | 20 / 21 / 25 | 2 / 5 / 11 | 1 / 2 / 7 | - | 0 / 1 / 1 | - |
| BG1:4 | 21 / 22 / 25 | 4 / 7 / 12 | 1 / 2 / 7 | - | 0 / 1 / 1 | - |
| BG1:5 | 25 / 26 / 29 | 10 / 13 / 16 | 1 / 2 / 7 | - | 0 / 1 / 1 | - |
| BG1:6 | 26 / 29 / 29 | 10 / 16 / 16 | 4 / 7 / 7 | - | 0 / 1 / 1 | - |
| BG1:7 | 26 / 29 / 29 | 10 / 16 / 16 | 4 / 7 / 7 | - | 0 / 1 / 1 | - |
| SoD:7 | 34 / 35 / 35 | 30 / 33 / 33 | 4 / 7 / 7 | - | 1 / 1 / 1 | - |
| SoD:8 | 39 / 40 / 40 | 35 / 38 / 38 | 5 / 8 / 8 | - | 1 / 1 / 1 | - |
| SoD:9 | 39 / 40 / 40 | 44 / 47 / 47 | 9 / 12 / 12 | - | 1 / 1 / 1 | - |
| SoD:10 | 42 / 43 / 43 | 64 / 66 / 66 | 14 / 17 / 17 | - | 1 / 1 / 1 | - |
| SoD:11 | 42 / 43 / 43 | 66 / 68 / 68 | 14 / 17 / 17 | - | 2 / 2 / 2 | - |
| SoD:12 | 42 / 43 / 43 | 66 / 68 / 68 | 14 / 17 / 17 | - | 2 / 2 / 2 | - |
| SoA:13 | 3 / 3 / 3 | 2 / 4 / 4 | 0 / 1 / 1 | - | - | - |
| SoA:14 | 32 / 35 / 40 | 59 / 71 / 81 | 36 / 49 / 80 | 7 / 15 / 30 | 5 / 8 / 10 | 1 / 1 / 1 |
| SoA:15 | 33 / 36 / 40 | 67 / 79 / 81 | 61 / 74 / 80 | 8 / 16 / 30 | 5 / 8 / 10 | 1 / 1 / 1 |
| SoA:16 | 34 / 36 / 40 | 71 / 80 / 82 | 62 / 74 / 80 | 12 / 16 / 30 | 6 / 8 / 10 | 1 / 1 / 1 |
| SoA:17 | 38 / 40 / 43 | 72 / 81 / 83 | 70 / 82 / 88 | 14 / 18 / 32 | 6 / 8 / 10 | 1 / 1 / 1 |
| SoA:18 | 38 / 43 / 43 | 72 / 83 / 83 | 71 / 88 / 88 | 17 / 32 / 32 | 7 / 10 / 10 | 1 / 1 / 1 |
| SoA:19 | 38 / 43 / 43 | 72 / 83 / 83 | 71 / 88 / 88 | 17 / 32 / 32 | 7 / 10 / 10 | 1 / 1 / 1 |
| ToB:20 | 38 / 43 / 43 | 73 / 84 / 84 | 72 / 89 / 89 | 21 / 36 / 36 | 25 / 28 / 28 | 4 / 4 / 4 |
| ToB:21 | 39 / 44 / 44 | 73 / 84 / 84 | 76 / 93 / 93 | 21 / 36 / 36 | 25 / 28 / 28 | 4 / 4 / 4 |
| ToB:22 | 39 / 44 / 44 | 73 / 84 / 84 | 76 / 93 / 93 | 21 / 36 / 36 | 25 / 28 / 28 | 4 / 4 / 4 |

### Wands and rods

Listed so designs know they exist, not to assume them (ENCOUNTERS.md: no vanilla wand spam).

| Wand or rod | Resref | First | Usual | Certain | First store |
| --- | --- | --- | --- | --- | --- |
| Wand of Fear | `WAND02` | BG1:1 | BG1:1 | BG1:1 | BG1:1 |
| Wand of Magic Missiles | `WAND03` | BG1:1 | BG1:1 | BG1:1 | BG1:5 |
| Wand of Paralyzation | `WAND04` | BG1:1 | BG1:3 | BG1:5 | BG1:5 |
| Wand of Fire | `WAND05` | BG1:1 | BG1:1 | BG1:1 | BG1:5 |
| Wand of Frost | `WAND06` | BG1:1 | BG1:3 | BG1:1 | BG1:5 |
| Wand of Lightning | `WAND07` | BG1:1 | BG1:1 | BG1:5 | BG1:5 |
| Wand of Sleep | `WAND08` | BG1:1 | BG1:1 | BG1:1 | BG1:1 |
| Wand of Monster Summoning | `WAND10` | BG1:1 | BG1:3 | SoD:7 | SoD:7 |
| Wand of the Heavens | `WAND11` | BG1:1 | BG1:3 | SoD:7 | SoD:7 |
| Wand of Magic Missiles | `WAND12_` | BG1:7 | BG1:7 | BG1:7 | - |
| The Secret Revealed | `BDMISC47` | SoD:8 | SoD:8 | SoD:8 | - |
| Wand of Water Elemental Summoning | `BDWAND01` | SoD:10 | SoD:10 | SoD:10 | - |
| Wand of Wonder | `WAND12` | SoA:13 | SoA:13 | SoA:14 | SoA:14 |
| Wand of Cloudkill | `WAND13` | SoA:13 | SoA:13 | SoA:13 | SoA:14 |
| Wand of Miasma | `C0SWAND` | SoA:14 | SoA:14 | SoA:14 | - |
| Rift Device | `MISC5C` | SoA:14 | SoA:14 | SoA:14 | - |
| Rune of Imprisonment | `MISC8G` | SoA:14 | SoA:14 | SoA:14 | - |
| Wand of Glitterdust | `OHDWAND1` | SoA:14 | SoA:14 | SoA:14 | - |
| Scepter of Radiance | `PLOT02A` | SoA:14 | SoA:18 | SoA:14 | - |
| Scepter of Radiance | `PLOT02B` | SoA:14 | SoA:18 | SoA:14 | - |
| Air Scepter | `PLOT03A` | SoA:14 | SoA:18 | SoA:14 | - |
| Fire Scepter | `PLOT03B` | SoA:14 | SoA:18 | SoA:14 | - |
| Slime Scepter | `PLOT03C` | SoA:14 | SoA:18 | SoA:14 | - |
| Ice Scepter | `PLOT03D` | SoA:14 | SoA:18 | SoA:14 | - |
| Illithid Rod | `PLOT04I` | SoA:14 | SoA:18 | SoA:14 | - |
| Rod of Resurrection | `RODS03` | SoA:14 | SoA:14 | SoA:14 | ToB:20 |
| Rod of Reversal | `RODS06` | SoA:14 | SoA:18 | never | - |
| Wand of Fear | `RR#WND01` | SoA:14 | SoA:14 | SoA:14 | - |
| Wand of Polymorphing | `WAND09` | SoA:14 | SoA:14 | SoA:14 | SoA:14 |
| Wand of Apprenti | `WAND15` | SoA:14 | SoA:14 | SoA:14 | - |
| Wand of Spell Striking | `WAND18` | SoA:14 | SoA:14 | SoA:14 | SoA:14 |
| Wand of Cursing | `WAND19` | SoA:14 | SoA:18 | never | - |
| Rod of Absorption | `RODS01` | SoA:17 | SoA:17 | SoA:17 | - |
| Rod of Lordly Might | `RODS02` | SoA:17 | SoA:17 | SoA:17 | - |

## What this means for encounters

- **BG1 chapters 1-2 (cap 16,000).** Fighter 5 and mage 4. Front line AC about -3 for a fighter who found the
  Ankheg Plate (Taerom's dialog), 0 to 4 for paladin, cleric and druid; back line 1 to 8. Fighter THAC0 10
  (1.5 attacks), thief 14 with two shots. A mage has three 1st and two 2nd level slots: no third-level spell
  yet. Dispel Magic, Haste and Minor Globe come only from Item Randomiser draws or Durlag's Tower; Detect
  Invisibility and Mirror Image are sold at the High Hedge. Two +2 and one +3 weapon are in reach at the usual
  stage: a creature that needs +2 to be hit is a wall for nearly every party member.
- **Chapters 3-4 (20,000-32,000).** Levels 5-6; the mage gets one third-level slot. Fighter AC about -7 with
  protection items. +2 weapons: 2-4 certain.
- **Chapters 5-7 (64,000-161,000).** Levels 7-10; Baldur's Gate's shops open: Secret Word (one copy), Dispel
  Magic and Minor Globe for certain from chapter 5. Fighter AC -10 to -14, THAC0 6-5, 2 attacks; mage AC 2-3
  and 19-24 hit points. Ten +2 weapons certain from chapter 5, four +3 from chapter 6. **No Breach, Spell Thrust,
  Remove Magic, Ruby Ray, Pierce Magic, True Sight or Protection from Magical Weapons scroll exists in BG1**:
  an enemy mage's Stoneskin, Protection from Normal Missiles or globes there can only be dispelled
  (Dispel Magic, a third-level slot), outlasted or beaten by damage.
- **Siege of Dragonspear (161,000-500,000).** The BG1 gear comes along. Belegarm's store (`BDBELEG3`) sells
  Breach, Spell Thrust, Secret Word, Oracle, Stoneskin, Free Action and Chaotic Commands from SoD:7, so from
  here a protected enemy mage meets breaches; Spell Immunity and Spell Shield appear in SoD:11. Fighter AC
  -14 to -15, THAC0 5 to 1, 2-3 attacks; cleric -8, mage 1 to 2.
- **SoA chapter 1 (Irenicus' dungeon).** Everything is gone: fighter AC -2, cleric 3, mage 5, a handful of
  +1/+2 weapons and one +3. Levels 10-12 with high slots and almost no gear.
- **SoA chapter 2 on.** From SoA:14 shops sell Breach (six of them), Spell Thrust, Pierce Magic, True Sight,
  Spell Deflection, Protection from Magical Weapons and Improved Haste. Ruby Ray, Globe of Invulnerability,
  Spell Turning and Absolute Immunity are sold only in the two shops of Neera's quest areas (`OH6300`, and
  `OH6460` usually from SoA:15); Spellstrike and Spell Trap there and in ToB. A thorough party's fighter
  reaches AC -20, mage -2; +3 weapons are common (36 certain at SoA:14), +4 and +5 a handful.
- **ToB (5,000,000-8,900,000).** Fighter AC about -23, THAC0 -10, 3.5 attacks, saves -6 to -3: it fails only
  on a natural 1. Mage AC 0, 40-50 hit points, a full ninth-level book.

## Limits

- Typical gear is a thorough party that takes every certain item by the usual stage; it does not budget gold
  (dialog rewards that cost gold, such as the Ankheg Plate, count) and does not pick between exclusive quest
  rewards (both count). Joinable NPCs' own equipment is not counted; kits, multiclasses and dual-classes are
  not modelled.
- Levels assume the chapter cap is reached. Spawn points count once; script and dialog gifts once per owner
  area.
- An area's stage is the earliest the ledger can prove; `TYPICAL` holds the usual stage only for the areas
  where it differs by a chapter or more.
- The data is this lab's installation. Another mod list (another Item Randomiser mode, no SCS) needs a new
  `build`.
