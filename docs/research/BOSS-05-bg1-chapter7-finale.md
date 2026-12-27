# BOSS-05 — Chapter 7 Finale: Ducal Palace, Undercity & Temple of Bhaal (`#32–#35`)

**Design notes, 2026-12-16; `#35` finalized 2026-12-28.** The roster lists preserve an earlier Spell Revisions / Artisan's Kitpack snapshot.
The earlier `Baldur's Gate II Enhanced Edition modded` reference folder holds a 2.6.6.0 executable. The new checks below use BG:EE and EET 2.7.3.0.
Generated SCS books, kits and script names can vary between installs.

Use [ENCOUNTERS](../ENCOUNTERS.md) for the party and arena rules, [HOSTILITY-01](https://github.com/Chrizhermann/chriz-bg-script-engine/blob/06e5518336b68f783553e347cbb6e76235eb09e7/docs/research/HOSTILITY-01-allied-confusion-and-ducal-palace.md) for the coronation, and
[DIFFICULTY-01](https://github.com/Chrizhermann/chriz-bg-script-engine/blob/f8e430a23e0adbcaa6511cb56791717e3d68f369/docs/research/DIFFICULTY-01-difficulty-pacing-and-leaders.md) and
[REACTIVE-01](https://github.com/Chrizhermann/chriz-bg-script-engine/blob/f8e430a23e0adbcaa6511cb56791717e3d68f369/docs/research/REACTIVE-01-reactive-ai-and-leader-calls.md) for leadership, reaction times and the single-owner rollout.
These are encounter plans. No runtime or installer changes are part of this pass.

---

## #32 `BG0108` — Ducal Palace Coronation

### Area, Travel Regions & Script Flow
- `BG0108.ARE` holds `BELT`, `LIIA`, `6× FLAM10`, and `6×` disguised nobles (`NOBLPA`..`NOBLPA5`).
- **`Party Required` (`0x4`) Audit:**
  - `BG0200 -> BG0108` (`Dor0108`): `flags = 0x805` (`party_required = True`).
  - `BG0108 -> BG0200` (`Door0200`): `flags = 0x204` (`party_required = True`).
  - **Gap found:** Internal stairs `BG0109 -> BG0108` (`Door0108a`, `Door0108b`, `flags = 0x0`) and exits `Door0109a`, `Door0109b`, `Door0111` (`flags = 0x200`) all have `party_required = False`. Any Arena Lock on `BG0108` must ensure `0x4` / split-party safety on upstairs/cellar doors too.
- **`HOSTILITY-01` Safeguard:** In vanilla + SCS, `BELT` / `LIIA` / `FLAM10` flip `EA = 29 (GOODBUTBLUE)` while `BELT.BCS`, `LIIA.BCS`, and `SAREVOK_.BCS` carry single-hit `AttackedBy([GOODCUTOFF],DEFAULT)` betrayal triggers, and SCS leaves `BELT`/`LIIA`/`FLAM10` vulnerable to *Confusion*/*Chaos* due to `op148` (instead of `op128`) and `RING05` (instead of `RING09`) typos. Our rewrite must enforce `HOSTILITY-01` rules: confused swings never trigger allied hostility or Game Over, and single stray friendly-fire hits are tolerated below a deliberate betrayal threshold.

### Creature Roster & Observed Data
- **`BELT`** (`190 HP`, `THAC0 2`): Fighter `19`, `GOODBUTBLUE`; `DW#URBHL` / `BELT` / `DW2MS2GE`; *Chain Mail +1*, *Bastard Sword +1* (`5` pips), *Medium Shield +1*, *Sandthief's Ring*, healing + buff potions.
- **`LIIA`** (`64 HP`): Conjurer `16`, `GOODBUTBLUE`; `DW#URBHL` / `LIIA` / `DW#MG237`; L1–L8 book incl. *True Seeing*, `2× PfMW`, *Ruby Ray*, *Incendiary Cloud*, *Telekinetic Storm*, `DW#SQ17` / `DW#TG32` / `DW#MS7`, *Potions of Invisibility*.
- **6× Fighting Doppelgangers** (`NOBLPA`..`NOBLPA5` difficulty templates):
  - `DW#HDP7`, `DW#HDP71`, `DW#HDP72`: Greater Doppelgangers, `65 HP`, `AC 0`, `THAC0 7`, `4` APR, saves `2/2/2/2/3`, `DOPSPELL` + `SARDOPP` + `DW2MS2GE`.
  - `DW#HDP73`: Doppelganger Assassin (Thief `8`, Assassin kit `0x400a`), `65 HP`, `4` APR, `DW1MELAS`, carries *Potion of Invisibility*.
  - `DW#HDP74`: Doppelganger Shaman (Cleric `9`), `65 HP`, `4` APR, `DOPSPELL` + `DW#PR296`; L1–L5 *Hold Person* ×3, *Circle of Bones*, *Free Action*, *Defensive Harmony*, *Mass Cure*.
  - `DW#HDP75`: Doppelganger Mage (Conjurer `9`), `65 HP`, `4` APR, `DOPSPELL` + `DW#MG549`; *Slow*, *Dispel Magic*, *Vitriolic Sphere*, `2× Minor Globe`, *Monster Summoning V*, *Chaos* (`SPWI711`), *Minor Sequencer* `DW#MS0`.

### Design direction discussed with Christopher (2026-12-15)

- The three melee Greater Doppelgangers slightly prefer Belt and Liia. A party member who steps in can draw them off. Saving either duke keeps the story moving.
- The Assassin, Shaman and Mage respond to the party and the room. Keep *Chaos* under the `HOSTILITY-01` rules above. Avoid a coordinated opening strike on Liia.
- The palace should leave room for the temple finale. A palace lock remains open for discussion because of the internal stairs.

---

## #33 `BG0123` — Undercity: Iron Throne Mercenary Party

### Creature Roster & Observed Data
- **`RAHVIN`** (`90 HP`): Fighter `11` archer, `5` pips Longbow; *Plate Mail*, *Composite Longbow*, `2× AROW06` (*Arrows of Detonation*), `10× AROW10` (*Piercing +1*), `20× AROW11` (*+2*), potions (`DW#RND30`), plus unslotted *Arrows +1* / *Acid Arrows +1*.
- **`SHALDR`** (Shaldrissa, `81 HP`): Necromancer `13`, `DW#MG566` + `DW#MS14`; `5× Horror`, *Skull Trap*, *Slow*, `2× Dispel Magic`, *Spirit Armor*, *Stoneskin*, `3× Summon Shadow`, *Domination*, *Breach*, `2× Flesh to Stone`, *PfMW* (`SPWI611`).
- **`WUDEI`** (`75 HP`): Cleric `12`, `WIS 17`, `DW#PR303`; `2× Silence`, *Hold Person*, *Unholy Blight*, *Cloak of Fear*, *Defensive Harmony*, *Mass Cure*, *Righteous Wrath of the Faithful*, *Aerial Servant*, *Entropy Shield*.
- **`HASEO`** (`90 HP`): Fighter `11` Kensai (`0x4003`), `4` pips Long Sword / `3` pips Two-Weapon, dual-wielding `SW1H05` + `SW1H04`; note missing `C0KN#S1`/`S2` innate refs and unslotted `HELM01` / `PLAT01` / `POTN09`.
- **`CARSTO`** (`90 HP`): Fighter `9` archer, `5` pips Longbow; *Arrows of Fire +2* (`10`), *Ice* (`10`), *Biting* (`10`), plus unslotted `2× AROW06` (*Detonation*), *+2* (`20`), *Acid +1* (`20`).
- **`GORF_`** (`108 HP`): Ogre `9`, `AC 3`, `THAC0 5`, `STR 19`, `3` APR, `DW2MC2GE`.

### Design direction discussed with Christopher (2026-12-15)

Keep this a tense six-on-six fight with enough resources left for the temple. **Shaldrissa's default opener is a live cast of *Haste* in round one, even on Insane.** The party can interrupt it after Rahvin's dialogue. Never precast it during the conversation.

| Actor | Preparation and first decisions |
|---|---|
| Rahvin | Leads, with Shaldrissa and Wudei as deputies. Give him one *Arrow of Dispelling* on Core and Hard, two on Insane. Save them for visible protections. Follow with his two *Arrows of Detonation* when allies are clear, then *Piercing* or *+2* arrows. |
| Carston | Use *Fire*, *Ice* and *Biting* arrows. Put his two *Arrows of Detonation* into the active quiver on Hard and Insane. |
| Shaldrissa | Keep *Stoneskin*, *Mirror Image*, *Shield*, *Protection From Normal Missiles* and *Minor Globe of Invulnerability* within the difficulty budget. Make room for *Haste* and *Slow*. On Hard and Insane, open with *True Sight* if she detects signs of invisible enemies, or *Remove Magic* against heavy visible protections. Otherwise lead with *Haste*. Follow up with *Glitterdust* + *Melf's Acid Arrow* in a *Minor Sequencer*. Retain *Breach* and *Otiluke's Freezing Sphere*. |
| Wudei | Prepare *Defensive Harmony* and *Remove Fear* from Hard. Only Insane starts with one *Aerial Servant*. Use *Silence, 15' Radius*, *Hold Person* or *Unholy Blight* as the fight develops. |
| Haseo and Gorf | Hold the front together. Restore Haseo's usable Kensai abilities, put *Potion of Heroism* in a quick slot and drink it on Hard and Insane. Use *Kai* once in melee. |

The arrow counts assume the Chriz BG Magic versions. The proposed emergency *Protection From Magical Weapons* in Shaldrissa's *Contingency* would require an explicit encounter exception. BGSE normally caps the stored spell at level 4 for a level 13 mage. The alternative is to store *Stoneskin* and cast *Protection From Magical Weapons* in combat.

---

## #34 `BG0123` — Outside Temple of Bhaal: Tamoko (Optional)

- **`TAMOKO`** (`87 HP`): Cleric `14`, `WIS 17`, `Full Plate` + `Large Shield +1` + `Flail +1`, `DW#TAMOK` / `INITDLG` / `DW#PR305`; *Doom*, `2× Silence`, `2× Hold Person`, *Prayer*, *Mental Domination*, *Recitation*, *Divine Protection*, *Magic Resistance*, *Chaotic Commands*, *Aerial Servant*, *Entropy Shield*, *Unholy Word*. Baseline `FIGHTS-01`: general priest engine.

### Backlog only (Christopher, 2026-12-15)

Preserve a peaceful outcome and the general priest behaviour if talks fail. Explore a Kara-Tur priestly tradition or a fire theme as a priestess of Kossuth. A later story pass could let her accompany the party temporarily if earlier dialogue earns her trust. Keep the temple balanced for parties arriving without her.

---

## #35 `BG0125` — Temple of Bhaal: Sarevok's Final Fight

### Finalized Design (Agreed with Christopher, 2026-12-28)

#### 1. Arena Lock, Floor Traps & No Corpse Skeletons
- **Arena lock:** Lock `Door0123` (`BG0125 -> BG0123`) when combat begins, after Sarevok speaks. Incoming `Door0125` already enforces `0x4` (*Party Required*).
- **Trap-free floor:** Keep the temple floor **free of the 19 active vanilla floor traps** (`SAREVSTI`, `SAREVWEB`, `BATTLEHO`, `GTST`, `GTAR`, `GTLB`) so the entire hall — including the central Bhaal skull — stays playable under the Arena Lock instead of forcing doorway-pulling.
- **No SCS corpse skeletons:** Remove all four SCS death-spawned *Skeleton Warriors* (`DW#ANGSK`, `DW#SEMSK`, `DW#TAZSK`, `DW#DIASK`) and their *Flame Strike* triggers so fallen champions directly feed Sarevok's live blood-sacrifice ascension rather than cluttering the room with undead trash. Keep **Diarmid** (`DW#DIARM`) arriving alongside **Angelo** (`GALDOR`) on the 3-second entrance timer so the five-man roster powers the four blood bonds.
- **Verified EET loot carryover:** `BDSODTRN.BCS` executes `CopyGroundPilesTo` (action `264`) before `MoveToCampaign("SOD")`, automatically carrying every unconsumed potion, scroll, and arrow left on the `BG0125` floor (including Sarevok's final drops) into Siege of Dragonspear.

#### 2. Zero Fake Items, Zero Vanilla Wands & Iron-Throne Strategist Loadouts
- **Remove fake gear & cheat ammo:** Strip `MAGE06` (unlootable permanent-*Haste* ring) from both **Sarevok** and **Angelo**. Strip `WAND07` (*Wand of Lightning*) and `40× DW#ANGAR` (broad 50%-dispel cheat arrows) from **Angelo**.
- **Fair dispelling ammunition:** Give **Angelo** and **Diarmid** `1` (*Core*) / `2` (*Hard*, *Insane*) real, droppable Chriz BG Magic ***Arrows of Dispelling*** (`AROW07`, 1-group outside-in dispel) plus real *Arrows of Biting*, *Acid Arrows +1*, and *Arrows of Ice*. Let **Diarmid** use his *Protection From Magic* scroll (`SCRL07`) cleanly after arrival.
- **Sarevok's sprite (`0x6404` `USAR`) & weapon:** Keep v1 strictly on Sarevok's existing Two-Handed Sword animation (`5` pips Two-Handed Sword, `2` pips Two-Handed Weapon Style). Reserve any Crossbow swap for the later Graphical Fidelity animation pass so zero missing-frame glitches occur.
- **Sarevok's Iron-Throne potion belt (100% player-legal, actively used & re-drunk after dispel, unused remainder lootable):**
  - ***Oils of Speed* (`POTN14`):** `0` below *Core*, `1–2` on *Core*, `3` on *Hard*, `5` on *Insane*. Because Angelo and Diarmid spawn near the stairs far from the altar, Sarevok and Tazok drink real *Oils of Speed* rather than relying on Angelo's *Haste* radius; landing *Dispel Magic* genuinely strips Sarevok's haste and forces him to spend a future potion action re-drinking.
  - **Elite utility & survival potions (difficulty-scaled):** ***Potion of Power*** (`POTN41`), ***Potion of Freedom*** (`POTN45`), ***Potion of Magic Shielding*** / ***Potion of Magic Protection*** (`POTN35` / `POTN34`, drunk reactively especially if his mages fall first), plus multiple ***Potions of Extra Healing*** (`POTN52`).
- **Companion loadouts:** Equip Tazok's `PLAT02` (*Fallorain's Plate +1*) and use his Berserker *Enrage*. Give **Tazok**, **Diarmid**, and **Angelo** real, droppable potion kits (`2× POTN14` *Oil of Speed* on *Hard/Insane* for Tazok and Diarmid, plus *Heroism* / *Absorption* / *Invulnerability* / *Extra Healing*).

#### 3. Rule-Legal XP & Level Hierarchy (`XPLEVEL.2DA`)
- **Sarevok (`SAREVO`, Fighter `15` — `1,750,000 XP`):** Undisputed apex leader (`clever` on *Core/Hard*, `mastermind` on *Insane*; if silenced or disabled, allow 1 full round of disorganization before deputies resume calls). `decoySense` pursues real threats past low-harm decoys while engaging high-threat or spellcasting summons at `1.0` full weight and cutting through physical path-blockers. Measure actual summon-attack rate and post-dispel chase pacing across `10+` quiet-lab runs.
- **Angelo (`GALDOR`, Multi-Class Fighter `10` / Mage `11` — `~1,150,000 XP`, down from vanilla `12/12` `1,750,000 XP`):** Clear #2 in total XP below Sarevok while legally capped at **5th-level wizard spells** (no Level 6 *Protection from Magical Weapons*, no *Contingency*). Casts *Haste* (covering himself and Diarmid), *Slow*, *Stoneskin*, *Remove Magic*, *Chaos*, and a *Minor Sequencer* (*Mirror Image* + *Blur* or *Melf's Acid Arrow* + *Chromatic Orb*).
- **Semaj (`SEMAJ`, Conjurer `12` — `750,000 XP`):** Sole archmage in the temple with **6th-level wizard spells** (`2` slots: ***Protection from Magical Weapons*** `SPWI611` + Conjuration summon ***Summon Nishruu*** `SPWI624`, with *Carrion Summons* `SPWI623` / *Wyvern Call* `SPWI619` noted for the future per-run spell randomizer pool; replace self-paralyzing `SPWI516` *Conjure Lesser Fire Elemental*). Legal Level-12 ***Contingency*** (*Stoneskin* on `ward-broken` on *Insane* / `50% HP` on *Hard*), post-teleport ***Minor Sequencer*** (***Web*** + ***Glitterdust*** onto an isolated flank away from allies), and `1–2` real, lootable high-level scrolls in quick slots on *Hard/Insane*.

#### 4. Three-Layered Fair Anti-Invisibility
- **Semaj (Conjurer — Divination forbidden):** Uses Conjuration's ***Glitterdust*** (`SPWI224`) rather than wasting a Level-6 slot or breaking school opposition with *True Sight*.
- **Angelo (Generalist Fighter/Mage):** Memorizes ***Detect Invisibility*** (`SPWI203`) / ***Detect Illusion*** (`SPWI322`) + *Glitterdust*.
- **Final-Phase Sarevok (*Scent of Murder*):** Once both mages are dead, Phase-4 Sarevok has **no** passive *True Seeing*, but on the Bhaal altar pulses a delayed (`1–2` rounds after vanish or backstab within close range, with cooldown) *Detect Invisibility* reveal + English bark (*"I smell your fear in my father's house!"*). Tactical backstabs and potion retreats still work; infinite 15-potion stealth-stalling fails.

#### 5. Top-Heavy Bhaal Blood-Bond Curve, Per-Sacrifice Aspects & Self-Execution
- **Top-heavy DR curve (`4 → 3 → 2 → 1 → 0` living champions):** **`95% → 90% → 80% → 55% → 0%`** physical and elemental damage reduction. Drop bond regeneration once the 1st bond breaks so intermediate wounds matter. Move Diarmid's bond off the freed ring slot cleanly while preserving its death link.
- **100% live in-game audio/visual ritual (zero cutscenes):** Each champion death plays a deep Bhaal temple resonance (`BHAAL07` / `BHAAL08.WAV` + dark soul-surge + blood-red pulse flowing into Sarevok).
- **Distinct per-sacrifice Bhaal aspects (difficulty-scaled):**
  - *Below Core:* Bonds reduce DR only (no extra sacrifice aspects, no self-execution).
  - *Core / Hard / Insane:*
    1. **1st Sacrifice (`95% → 90%` DR) — *Unstoppable Blood*:** Brief blood-mend heal + immunity to ground entanglements (*Web*, *Entangle*, *Grease*).
    2. **2nd Sacrifice (`90% → 80%` DR) — *Dread of Murder*:** Short-range fear pulse around Sarevok (*Save vs. Death/Spell* against brief panic / `-2` morale tremor unless warded by *Remove Fear*).
    3. **3rd Sacrifice (`80% → 55%` DR) — *Bloodlust*:** **`+0.5 APR` and `+2` melee damage** (no knockback).
    4. **4th Sacrifice (`55% → 0%` DR) — *Chosen of Bhaal*:** Heavier two-layered final ascension sound + dark shockwave, one-time purge of movement/control disables (*Slow*, *Hold*, *Web*, *Entangle*), English battlecry (*"All blood returns to Bhaal — now face His chosen!"*), and ***Deathbringer Assault*** active.
- **Calibrated BG1 *Deathbringer Assault* (replacing ToB `SAREVEFF.SPL`'s `4%` no-save `200`-damage lottery):** **`12–15%` chance on hit** in Phase 4 (with `SPBOLTGL` lightning flash, screen shake, and `SAREVO33` roar):
  - **Successful *Save vs. Death*:** **`10–12` bonus crushing damage** (no stun).
  - **Failed *Save vs. Death*:** **`25–30` bonus crushing damage + `1`-round (`6s`) Stun**.
- **Anti-cheese self-execution of last "spent" companion (100% live in-game, zero cutscene):**
  - Active proactively on *Hard/Insane* (and on *Core* if the party grinds Sarevok below `65% HP` while leaving one straggler alive at `55%` DR).
  - **Trigger:** Exactly **3 of 4** champions dead, last survivor within the same half of the hall (`~300 px`), **and** either the survivor is spent (`HP <= 50%` with no active *Stoneskin* / *Protection from Magical Weapons*) **or** Sarevok himself is below `65% HP`.
  - **Sequence:** Sarevok barks *"Your strength is spent — your blood completes the ritual!"*, the survivor ceases fleeing, turns and yields (*"For... Bhaal..."* / *"My lord— wait—!"*), and Sarevok executes them in **one lethal strike**, immediately breaking the final `55% → 0%` bond and igniting Phase-4 ascension.

### Area & Travel Region Check
- `BG0123 -> BG0125` (`Door0125`): `flags = 0x804` (`party_required = True`).
- `BG0125 -> BG0123` (`Door0123`): `flags = 0x200` (`party_required = False`).

### Creature Roster & Observed Data
- **`SAREVO`** (`250 HP`): `SAREVOK` level `15`, `AC -1`, `THAC0 2`, `STR 18/100`, `INT 14, WIS 12, DEX 18, CON 17`, saves `1/1/1/1/1`, `2` base APR, `4` pips Two-Handed Sword, `DW#SARR1..4`, potions (`POTN45`/`34`/`35` + `DW#RND30`).
- **`SEMAJ`** (`53 HP`): Conjurer `12`, `INT 18, WIS 9`, `DW#SEMAJ` / `DW#MG437` / `DW#MS3`; `3× Monster Summoning IV`, **`2× SPWI516` *Conjure Lesser Fire Elemental* (self-paralysis trap!)**, *Spell Deflection*, *Shadow Door*, *Breach*, *Summon Nishruu* (`SPWI624`), *PfMW*, *Sandthief's Ring*, `SCRL1G` / `SCRL1Q`.
- **`GALDOR`** (Angelo, `84 HP`): Fighter/Mage `12/12`, `INT 18, WIS 16`, `STR 18/90, DEX 19`, `DW#ANGEL` / `DW#MG158` / `DW#MS6`; *Longbow +1* + `60×` arrows labelled *Arrow of Ice* (see the quiver breakdown below), **carries vanilla `WAND07` (*Wand of Lightning*) in `QUICK1` plus unslotted `4× AROW07` (*Arrows of Dispelling*) and `40× AROW05` (*Arrows of Biting*)**, books *Haste*, *Slow*, *Stoneskin*, *Minor Globe*, *Domination*, *Cone of Cold*, *PfMW*, *Chaos* (`SPWI711`).
- **`TAZOK2`** (`110 HP`): Ogre Berserker `11`, `STR 19`, saves `1/1/1/1/1`, `3` base APR (`5` pips Bastard Sword), *Enrage* (`3× C0BER#00`), *Reckless Frenzy*, *Power Attack*, *Oil of Speed*, *Potion of Strength*, **carries unslotted `PLAT02` (*Fallorain's Plate +1*) while wearing plain `PLAT01`**.
- **`DW#DIARM`** (`96 HP`): Fighter `11` archer, `DEX 18, CON 18`, `5` pips Longbow, *Full Plate*, *Edventar's Gift* (*Free Action*), `DW#DIARM` ring, `20× Arrows of Biting`, `30× Acid Arrows +1`, `3× POTN52`, `POTN14`, `SCRL07` (*Protection From Magic*).

### What actually ends the ritual

The [classic BG1 / TotSC walkthrough](https://www.forgottenwars.com/bg1/ar0125.htm) describes Sarevok with Angelo, Semaj and Tazok. Killing Sarevok ends that fight. The BG:EE 2.7.3.0 data already gives Angelo Fighter/Mage `12/12` and places 20 trap regions in `AR0125`.

SCS 35.21 component 7250 removes the traps. Its script removes the initial Angelo and brings him back with Diarmid on a three-second reinforcement timer, with the two arrival positions exchanged at random. The acolytes' **deaths** each break one bond. Each death script separately calls *Flame Strike* and summons a *Skeleton Warrior* after a delay. A surviving skeleton never keeps a bond alive.

| Acolyte | Death variable | Sarevok's protection | Slot |
|---|---|---|---|
| Angelo | `GALDOR` | `DW#SARR1` | Right ring |
| Diarmid | `DIARMI` | `DW#SARR2` | Boots |
| Semaj | `SEMAJ` | `DW#SARR3` | Gloves |
| Tazok | `TAZOK` | `DW#SARR4` | Belt |

Each bond adds 25 percentage points of physical resistance and 15 each to fire, cold, electricity and acid. Starting from 0% physical and 40% elemental, that gives 100% of each with four bonds and 50% / 70% with two. Each also carries regeneration and minimum HP (`op208`, value 10). The separate 1 HP ending check requires all four acolytes dead. Keep dialogue, reinforcement, bond loss and the campaign ending independent of combat decisions.

**Script order.** On Playground, the BGSE combat hook in `DW#DIARM.BCS` precedes his death handler, the pre-fight wait and *Protection From Magic* scroll. `SAREVOK_.BCS` also has an early hook. Check that the story events and scroll use get their turns during rollout. Script order alone cannot establish that Diarmid fires early in play.

### Evidence for balancing

Read-only checks on 2026-12-16 used BG:EE 2.7.3.0 resources, `tools/scout.py` and `tools/ie_resources.py` on EET 2.7.3.0 (Playground and `eet-nosr-2`), SCS `sarevok/sarevok.tpa`, `ssl/*.ssl` and `resource/dw#end.baf`, plus [BGSE preparation rules](https://github.com/Chrizhermann/chriz-bg-script-engine/blob/f8e430a23e0adbcaa6511cb56791717e3d68f369/combat-intent/contingency.lua). These checks did not exercise a live fight.

- **Quivers.** In both labs Angelo has `40× DW#ANGAR` and `20× AROW16`. His skeleton (`DW#ANGSK`) carries another `20× DW#ANGAR`. The special arrows have a roughly even chance of a broad dispel on hit (`op58` with `p2=0`). Both actors would need ordinary ammunition for the proposed change. Diarmid's `DW#DIAAR` has no dispel.
- **Arrow versions.** Playground uses Chriz BG Magic `0.2.6` (`CBMAROW`, `M_CBMDIS.lua`). The same `AROW07` name in `eet-nosr-2` delivers a broad dispel. Target the one-group effect explicitly for both #33 and #35.
- **Caster differences.** On Playground both mages memorize *Protection From Magical Weapons*. Angelo has *Mirror Image* + *Blur* (`DW#MS10`), while Semaj has two *Melf's Acid Arrows* (`DW#MS0`). In the no-SR lab Angelo has `DW#MS0` and *Improved Haste*, while Semaj has `DW#MS11` and *Protection From Magical Weapons*. A memorized spell alone does not establish a prepared *Contingency*.

---

## Credits & Attribution
- Creatures, encounter scripts, and spellbooks inspect and build upon **Sword Coast Stratagems (SCS)** by **DavidW**, **Spell Revisions** by **Demivrgvs** and **Gibberlings Three**, **Artisan's Kitpack** (assassin/kensai kit abilities), and the **CEBG** collection.
