# BOSS-06 — BG1 Wilderness Side-Encounters (`#37–#42`) & Chriz BG Magic System Backlog

**Design notes finalized with Christopher, 2026-12-28.**

All encounter designs in this dossier target **BG2:EE / EET `2.7.3.0`** with **Chriz BG Magic** (`docs/components.md`) and **Chriz BG Kits**, calibrated for **Insane without Double Damage** (rolled/average HP above level 1, zero vanilla offensive wands on designed enemies, zero `MAGE06` unlootable permanent-*Haste* rings). All in-game text, dialogue additions, barks, and item/spell names are strictly in **English**.

See [ENCOUNTERS](../ENCOUNTERS.md), [FIGHTS-01](FIGHTS-01-bg1-fight-list.md), [DIFFICULTY-01](DIFFICULTY-01-difficulty-pacing-and-leaders.md), [REACTIVE-01](REACTIVE-01-reactive-ai-and-leader-calls.md), and [MIND-01](MIND-01-wit-and-difficulty.md).

---

## Cross-Cutting System & Sibling-Repo Backlog (Agreed 2026-12-28)

### A. *Dispelling Screen* (`SPWI510`) Integration (BGSE + Retroactive Level-9+ Mages)
- **Chriz BG Magic mechanics:** Wizard Level `5` Abjuration (`5 turns`, `15-ft.` party-only AoE, replaces *Spell Immunity* and redirects `SPWI590`..`SPWI597`). Absorbs and negates the next *Dispel Magic*, *Remove Magic*, *Lesser Breach*, *Breach*, or *Arrow of Dispelling*, lingering for **`3 seconds`** before dissipating (`CBHDSRM` / `CBM_DISPEL_SCREEN`). *Pierce Shield* (`SPWI805`) and *Spellstrike* (`SPWI903`) strip it immediately.
- **Engine wiring:** Teach BGSE's classifier, `prebuff.lua` (high-priority `short` group/ally protection), `defence.lua`, and `removal.lua` to value `SPWI510` on casters protecting melee allies and recognize `CBM_DISPEL_SCREEN` on player targets so removal logic spends a screen-breaker first and respects the `3s` dissipation linger.
- **Retroactive & forward encounter pass:** From *Hard* upward, stock `SPWI510` on major Level-9+ enemy mages (including `BOSS-03..05` casters *Kysus/Rezdan*, *Davaeorn*, *Naaman*, *Cythandria*, *Krystin*, *Shaldrissa*, *Angelo & Semaj*, `#41` *Kahrk*, and upcoming TotSC high mages) so allied frontliners (*Drasus/Genthore*, *Slythe*, *Rahvin/Haseo*, *Sarevok/Tazok*) share dispel screening.

### B. Systemic Per-Run Partial Spellbook Randomizer (Level 5+ Casters)
- Build as a **general BGSE system** rather than scattered one-off boss exceptions: eligible Level-5+ mages, priests, druids, and bards keep **fixed role-defining core slots** while filling **remaining slots per playthrough** (seeded per new game, never static install-time rolls) from curated school/deity-themed pools (covering *Mutamin*, *Bassilus*, *Red Wizards*, *Prat/Sakul*, *Cythandria*, *Kahrk*, etc.).

### C. Dungeon & Magic Trap Lethality Without Double Damage (`chriz-bg-rebalance` / BGSE Hazard Backlog)
- Vanilla trap payloads (`SPWI001 TRAP_FIREBALL` `10d6`, `SPWI002 TRAP_LIGHTNING_BOLT` `10d6`, `SPWI005 TRAP_ARROW` `2d6`) lose *No-Reload* respect once Double Damage is removed (`Ø 17.5` on save).
- Track a difficulty-scaled (*Hard/Insane*) trap pass increasing major dungeon magic traps (e.g. `14d6–16d6` + `-2..-4` save penalty) and upgrading late-dungeon arrow traps to special ammunition (*Biting / Dispelling / Detonation*) so *Find Traps* and elemental wards remain essential.

### D. *Arrow of Slaying* (`AROW03.ITM`) Economy Fix (`chriz-bg-magic` / `chriz-bg-rebalance` Backlog)
- Raise `AROW03.ITM` base price from `2,500 gp` to **`8,000 gp`** (effective shop price scales naturally with reputation/charisma).
- **Verified store audit:** `HIGHHED3.STO` (`qty=6`) is an unreferenced BIFF leftover never opened by `THALAN.DLG`; `STO0703` (*Sorcerous Sundries*, `qty=1`) is the sole purchasable copy in BG1.

---

## Finalized Wilderness Encounter Designs (`#37–#42`)

### #37 `BG3700` — Bassilus (`BASSIL`, Cleric `10`, `62 HP`) & His Undead "Family" (`11× SKELETB`, `4× ZOMBIEB`)
- **Lore & setup:** Mad Zhentarim cleric of Cyric (`5,000 gp` bounty, *Ashideena +2*, *Bassilus's Holy Symbol* `MISC04`) speaking peacefully to `15` murdered local villagers (`11` *Heavy-Crossbow* skeletons + `4` zombies) whom he believes are his family. Zero artificial *Skeleton Warriors*, zero short combat prebuffs during his peaceful delusion, and full preservation of the dialogue illusion-break (`Shout(2)`) with **no** extra scripted madness waves when the undead collapse.
- **100% Cleric-legal Level-10 Cyric spellbook (no Druid-only *Insect Plague*):** Replace harmless healing/filler slots (*Neutralize Poison*, *Mass Cure*, *Recitation*) with genuine Cleric threat spells so he has real teeth if woken early or left uninterrupted:
  - L1: *Command*, *Doom*, *Sanctuary*, *Armor of Faith*.
  - L2: *Silence, 15' Radius* (enemy-only in Chriz BG Magic), `3×` *Hold Person*, *Draw Upon Holy Might*.
  - L3: *Circle of Bones* (`SPPR323`, `Speed 3`), *Unholy Blight*, *Prayer*, *Animate Dead*.
  - L4: *Mental Domination* (`SPPR405`), *Free Action*, *Cloak of Fear*.
  - L5: *Greater Command* (`SPPR512`, `Speed 1`, fixed 2-round no-wake AoE in Chriz BG Magic) + *Flame Strike* / *Divine Protection* (`SPPR520`).
- **Randomizer:** Non-core slots eligible for the Per-Run Partial Spellbook Randomizer.

### #38 `BG3500` — Mutamin (`MUTAMI`, Gnome Mage `6`, `CON 16`) & His Basilisks (`BASILMUT`, `BASILL`, `BASILG`)
- **Stat & prebuff fix:** Correct Mutamin's overlooked vanilla/SCS `19 HP` (missing `CON 16` HP bonus) to rule-legal Level-6 **`~32 HP`**. From *Hard* upward, add ***Protection from Normal Missiles*** (`SPWI311`) alongside *Mirror Image* and *Ghost Armor* so archers cannot drop him in one opening volley before he acts. Retain full offensive Level-6 book (*Magic Missile*, *Melf's Acid Arrow*, *Power Word: Sleep*, *Slow*, *Chromatic Orb*, *Blindness*) plus Per-Run Randomizer slots.
- ***Remove Magic → Petrify* synergy & anti-*Korax* logic:** Keep ***Remove Magic*** (`SPWI302`) as a fixed core slot, targeting *Protection from Petrification* off the party's point tank in front of `BASILMUT` (`80 HP`). Hooked basilisks (`GBASILSK`/`LBASILSK`) target unprotected party members with gaze and switch cleanly to `3`-APR melee claws (`THAC0 10`) against petrification-immune undead such as *Korax the Ghoul* (`KORAX`, `36 HP`).

### #39 `BG3500` — Kirian's Adventuring Party (`KIRIAN` F/M `5/5`, `PETER` F/C `5/5`, `BAERIN` F `6`, `LINDIN` F `6`)
- **Lean repair (general engine carries tactics):**
  - Fix broken caster attributes: `KIRIAN` `INT 10 -> 16`, `PETER` `WIS 11 -> 15`.
  - Equip dead unslotted inventory items: Peter's *Plate Mail* (`PLAT01`) and *Potions of Heroism / Absorption* (retaining *Potion of Explosions* and *Oil of Fiery Burning*), Baerin's *Excellent Long Bow* (`BOW04`) + `30× Arrow +2` (`AROW11`, active from *Hard* upward), and Lindin's/Kirian's *Potions of Heroism* and helmets.

### #40 `BG3000` — The Four Red Wizards of Thay (`DENAK`, `DIANA`, `BRENDA`, `LASALA`)
- **Edwin dialogue fix (`DENAK.DLG` via `bgse_encounter_line`):** In `State 3` (when *Edwin* is in the party), instead of unconditionally calling `EscapeArea()` on all four wizards (permanently forfeiting `2,400 XP`, 4 resistance robes, *Ring of Energy*, and up to 3 Item Randomizer drops), give the player two choices:
  1. Let them depart peacefully (`EscapeArea()`).
  2. Provoke combat anyway (*"Edwin's ties to Thay won't save you today — defend yourselves!"*).
- **Undo SCS `#7130` `+3`-level inflation & split into four Thayan schools:** Lore confirms Denak's group are minor roaming Red Wizards (no deeper canon status). SCS inflated vanilla `Level 6/5/4/3` (`57` total HP) to `Level 9/8/7/6` (`186` total HP + *Stoneskin / Minor Globe / Level-5 spells*), which is disproportionate for early Chapter 3/4 without Fog-of-War bombing or vanilla wands. Restore fair levels **`7 / 6 / 5 / 5`** (proportionate HP, **no** *Stoneskin*, **no** *Minor Globe*, **no** Level-5 spells) and replace their four copy-pasted *Conjurer* kits with distinct schools matching their robes (+ Per-Run Randomizer slots):
  - **Denak (`Level 7`, *Robe of Electric Resistance* — *Conjurer* leader):** *Monster Summoning I/II*, *Web*, *Glitterdust*, *Remove Magic*.
  - **Diana (`Level 6`, *Robe of Fire Resistance* — *Invoker*):** *Fireball / Flame Arrow*, *Melf's Acid Arrow*, *Burning Hands*.
  - **Brendan (`Level 5`, *Robe of Cold Resistance* — *Necromancer*):** *Horror*, *Skull Trap*, *Blindness*, *Mirror Image*.
  - **Lasala (`Level 5`, *Robe of Cold Resistance* — *Transmuter / Enchanter*):** *Slow*, *Icelance / Snilloc's Snowball Swarm*, *Sleep / Hold Person*.

### #41 `BG4500` — Kahrk (`KAHRK`, Level `12` Kara-Tur Storm/War-Oni Invoker, `103 HP`, `STR 19`, `3` Base APR)
- **Archetype & clean gear:** Strip fake unlootable permanent-*Haste* ring `MAGE06`. Re-theme from generic SCS *Conjurer* to a **Level-12 Oni *Invoker*** (`4` pips Katana `Magi Katana +2`, `2` pips Single-Weapon Style) wielding ***Chain Lightning*** (`SPWI615`), ***Improved Haste*** (`SPWI613` — **`+2` APR → `5` APR and `+6` movement** in Chriz BG Magic), ***Protection from Magical Weapons*** (`SPWI611`), ***Dispelling Screen*** (`SPWI510`), ***Sunfire*** (`SPWI523`, Save vs. Breath), ***Cone of Cold*** (`SPWI503`, Save vs. Breath), *Stoneskin*, and Per-Run Randomizer slots.
- **Zero prebuffs inside the jar — live Plan A / Plan B script:** Matching his emergence dialogue (*"Your deaths shall feed my power, for now I am weak"*), Kahrk spawns **un-prebuffed** from Carsa's shattered jar:
  - **Tick 0 (`Enemy()`):** Legal Level-12 ***Contingency*** (*See Enemy*) fires one immediate baseline protection (*Stoneskin* on *Core*; *Stoneskin* or *Dispelling Screen* on *Hard/Insane*).
  - **Plan A (Disengage & Power Up):** Attempts escape via ***Shadow Door*** (`SPWI505`, `Speed 2`) or innate Oni *Invisibility* (`1 turn`) + `~12–15 m` retreat. If unrevealed for `1–2` rounds, casts live buffs (*Mirror Image*, *Dispelling Screen*, *Improved Haste* for `5` APR) and charges back into combat.
  - **Plan B (Immediate Counter-Assault if Pursued or Revealed):** If revealed (*True Sight / Detect Illusion / Glitterdust / Invisibility Purge*) or cornered in melee, aborts retreat immediately, casts **`Speed 1` *Protection from Magical Weapons* (`SPWI611`)**, unleashes his *Minor Sequencer* and Invoker artillery (*Chain Lightning*, *Cone of Cold*, *Sunfire*), and commits in melee with `Magi Katana +2`.
- ***Arrow of Slaying* (`AROW03`) window preserved (Option A):** Keep `AROW03` (`op55` `power=0` `RACE=OGRE`, bypassing *Mirror Image*, *Stoneskin*, *Minor Globe*, and *PfNM*; blocked only while *PfMW* is active because `AROW03` carries `0x40` Magical flag) lethal on all difficulties. Players spending the sole `8,000-gp` arrow from *Sorcerous Sundries* must catch a real window outside his Stealth / *PfMW* states.

### #42 `BG3600` — Sil (`SIL`, Level `6`, `49 HP`) & Her Two Sirines (`2× SIRINE`, Level `5`, `49 HP`)
- **Stat, weapon-slot & leader fix:** Fix `SIL.CRE`'s broken ranged stats (`THAC0 17 -> 11`, `DEX 12 -> 18`, `2` pips Shortbow so she leads rather than shooting 7 points worse than her Level-5 retainers). Place her Shortbow (`COMPB05` + `5× Arrow of Biting` `AROW05`) in Weapon Slot 1 ahead of her `25-round` *Confusion* melee touch (`SIRINE1`), drop the duplicate empty backpack `BOW05`, and give Sil `1×` ***Writhing Fog*** (`SPPR250`) as a coastal mist signature. *(Note: vanilla/Playground `SIL.DLG` has no Cordyr quest — that belonged to uninstalled BG1 Unfinished Business.)*
- **Tactical coordination:** Distribute `3× Dire Charm` (`SPWI316`) across distinct non-immune targets (deprioritizing `90%`-resistant Elves while unwarded non-Elves remain) and fire *Arrows of Biting* from *Improved Invisibility* to disrupt enemy casters.

---

## Minor Wilderness Quick-Audit Notes
- **`#36` (`BG5100` Gnoll Stronghold), `#43` (`BG3100` Shoal & Droth), `#44` (`BG3601` 3 Flesh Golems), `#45` (`BG1401` Ankhegs):** General engine carries them cleanly.
- **`BG4100` *The Doomsayer* (`DOOMSA`, `78 HP`, `3` APR, *Flame Blade*):** General engine sufficient.
- **`BG5000` *Narcillicus* (`NARCIL`, Invoker `7` + 2 *Mustard Jellies*):** Dangerous enough already; general engine + Per-Run Randomizer slots suffice.
- **`BG4500` *Meilum* & `BG5300` *Sendai / Vax & Zal*:** General fighter engine sufficient.
- **`BG2900` *Osmadi & Corsone* (`2×` Druid `9`):** General druid engine carries them, **plus one Chriz BG Magic legality fix** — replace SCS `#7090`'s Cleric-only *Defensive Harmony* (`SPPR406`, restricted to Clerics/Paladins in Chriz BG Magic) with Druid-legal slots (e.g. Chriz BG Magic's new Druid *Icelance* / *Call Woodland Beings*).

---

## Credits & Attribution
- Encounter baselines, placement, and historical comparisons inspect **Sword Coast Stratagems (SCS)** by **DavidW** and **Chriz BG Magic** rules; all runtime behavior and WeiDU overrides remain clean-room implementations.
