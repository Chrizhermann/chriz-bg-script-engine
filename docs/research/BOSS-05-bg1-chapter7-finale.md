# BOSS-05 — Chapter 7 Finale: Ducal Palace, Undercity & Temple of Bhaal (`#32–#35`)

Source-verified read-only scouting on `C:\Games\Baldur's Gate II Enhanced Edition modded\` (2.7.3.0 EET + SCS 35.21 + Spell Revisions + Artisan's Kitpack) via `tools/scout.py`, `.ARE` binary inspection, and [HOSTILITY-01](HOSTILITY-01-allied-confusion-and-ducal-palace.md).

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

### Open Design Questions
1. Beyond `HOSTILITY-01` (fixing Confusion/friendly-fire Game Overs) and gating upstairs/cellar doors if locked, how sharp should `DW#HDP73` (Assassin), `DW#HDP74` (Shaman), and `DW#HDP75` (Mage) coordinate — e.g., who focuses Belt/Liia vs. the party, and should *Chaos* stay off Belt/Liia or be answered cleanly by Liia's L6–L8 toolkit?

---

## #33 `BG0123` — Undercity: Iron Throne Mercenary Party

### Creature Roster & Observed Data
- **`RAHVIN`** (`90 HP`): Fighter `11` archer, `5` pips Longbow; *Plate Mail*, *Composite Longbow*, `2× AROW06` (*Arrows of Detonation*), `10× AROW10` (*Piercing +1*), `20× AROW11` (*+2*), potions (`DW#RND30`), plus unslotted *Arrows +1* / *Acid Arrows +1*.
- **`SHALDR`** (Shaldrissa, `81 HP`): Necromancer `13`, `DW#MG566` + `DW#MS14`; `5× Horror`, *Skull Trap*, *Slow*, `2× Dispel Magic`, *Spirit Armor*, *Stoneskin*, `3× Summon Shadow`, *Domination*, *Breach*, `2× Flesh to Stone`, *PfMW* (`SPWI611`).
- **`WUDEI`** (`75 HP`): Cleric `12`, `WIS 17`, `DW#PR303`; `2× Silence`, *Hold Person*, *Unholy Blight*, *Cloak of Fear*, *Defensive Harmony*, *Mass Cure*, *Righteous Wrath of the Faithful*, *Aerial Servant*, *Entropy Shield*.
- **`HASEO`** (`90 HP`): Fighter `11` Kensai (`0x4003`), `4` pips Long Sword / `3` pips Two-Weapon, dual-wielding `SW1H05` + `SW1H04`; note missing `C0KN#S1`/`S2` innate refs and unslotted `HELM01` / `PLAT01` / `POTN09`.
- **`CARSTO`** (`90 HP`): Fighter `9` archer, `5` pips Longbow; *Arrows of Fire +2* (`10`), *Ice* (`10`), *Biting* (`10`), plus unslotted `2× AROW06` (*Detonation*), *+2* (`20`), *Acid +1* (`20`).
- **`GORF_`** (`108 HP`): Ogre `9`, `AC 3`, `THAC0 5`, `STR 19`, `3` APR, `DW2MC2GE`.

---

## #34 `BG0123` — Outside Temple of Bhaal: Tamoko (Optional)

- **`TAMOKO`** (`87 HP`): Cleric `14`, `WIS 17`, `Full Plate` + `Large Shield +1` + `Flail +1`, `DW#TAMOK` / `INITDLG` / `DW#PR305`; *Doom*, `2× Silence`, `2× Hold Person`, *Prayer*, *Mental Domination*, *Recitation*, *Divine Protection*, *Magic Resistance*, *Chaotic Commands*, *Aerial Servant*, *Entropy Shield*, *Unholy Word*. Baseline `FIGHTS-01`: general priest engine.

---

## #35 `BG0125` — Temple of Bhaal: Sarevok's Final Fight

### Area & Travel Region Check
- `BG0123 -> BG0125` (`Door0125`): `flags = 0x804` (`party_required = True`).
- `BG0125 -> BG0123` (`Door0123`): `flags = 0x200` (`party_required = False`) -> safe to lock in `M.ARENA_LOCKS` once combat starts.

### Creature Roster & Observed Data
- **`SAREVO`** (`250 HP`): `SAREVOK` level `15`, `AC -1`, `THAC0 2`, `STR 18/100`, `INT 14, WIS 12, DEX 18, CON 17`, saves `1/1/1/1/1`, `2` base APR, `4` pips Two-Handed Sword, `DW#SARR1..4`, potions (`POTN45`/`34`/`35` + `DW#RND30`).
- **`SEMAJ`** (`53 HP`): Conjurer `12`, `INT 18, WIS 9`, `DW#SEMAJ` / `DW#MG437` / `DW#MS3`; `3× Monster Summoning IV`, **`2× SPWI516` *Conjure Lesser Fire Elemental* (self-paralysis trap!)**, *Spell Deflection*, *Shadow Door*, *Breach*, *Summon Nishruu* (`SPWI624`), *PfMW*, *Sandthief's Ring*, `SCRL1G` / `SCRL1Q`.
- **`GALDOR`** (Angelo, `84 HP`): Fighter/Mage `12/12`, `INT 18, WIS 16`, `STR 18/90, DEX 19`, `DW#ANGEL` / `DW#MG158` / `DW#MS6`; *Longbow +1* + `60× Arrows of Ice`, **carries vanilla `WAND07` (*Wand of Lightning*) in `QUICK1` plus unslotted `4× AROW07` (*Arrows of Dispelling*) and `40× AROW05` (*Arrows of Biting*)**, books *Haste*, *Slow*, *Stoneskin*, *Minor Globe*, *Domination*, *Cone of Cold*, *PfMW*, *Chaos* (`SPWI711`).
- **`TAZOK2`** (`110 HP`): Ogre Berserker `11`, `STR 19`, saves `1/1/1/1/1`, `3` base APR (`5` pips Bastard Sword), *Enrage* (`3× C0BER#00`), *Reckless Frenzy*, *Power Attack*, *Oil of Speed*, *Potion of Strength*, **carries unslotted `PLAT02` (*Fallorain's Plate +1*) while wearing plain `PLAT01`**.
- **`DW#DIARM`** (`96 HP`): Fighter `11` archer, `DEX 18, CON 18`, `5` pips Longbow, *Full Plate*, *Edventar's Gift* (*Free Action*), `DW#DIARM` ring, `20× Arrows of Biting`, `30× Acid Arrows +1`, `3× POTN52`, `POTN14`, `SCRL07` (*Protection From Magic*).

---

## Credits & Attribution
- Creatures, encounter scripts, and spellbooks inspect and build upon **Sword Coast Stratagems (SCS)** by **DavidW**, **Spell Revisions** by **Demivrgvs** and **Gibberlings Three**, **Artisan's Kitpack** (assassin/kensai kit abilities), and the **CEBG** collection.
