# ATLAS-01 — World-Spice & Encounter Director's Catalog (BG1, SoD, BG2/ToB)

A decision catalog for Christopher covering the campaign arc from early BG1 through Siege of Dragonspear and Shadows of Amn / Throne of Bhaal (targeting the mid-January encounter roadmap). Built against [the world-spice pacing plan](../plans/2026-11-19-world-spice-and-encounter-pacing.md), [ENCOUNTERS.md](../ENCOUNTERS.md), [FIGHTS-01](FIGHTS-01-bg1-fight-list.md), and [BOSS-01](BOSS-01-bg1-early-encounters.md)–[BOSS-04](BOSS-04-bg1-candlekeep-return-and-undercellar.md).

All numbers below come read-only from the `BGSE-Lab/eet-nosr-2` files (`tools/scout.py`) and the full EET area/creature census (`areas.csv`, `creatures.csv`, `FIGHTS-01`). **Credits:** SCS belongs to DavidW; our behavior scripts stay clean-room without reproducing SCS files or code.

---

## How to Use This Catalog (Director Checkboxes)

Nothing here locks any encounter permanently. Every entry is framed for rapid **Yes (Variant A) / Variant B / Keep Calm or General Engine** sign-off:

- **Intended Difficulty Baseline (Christopher, 2026-11-06 & 2026-11-12):** Insane without double damage, average/rolled HP (full only at level 1), zero vanilla attack/burn wands on designed enemies or assumed in the party budget, and zero Tactics Remix blanket caster/potion inflation.
- **Core vs. Hard/Insane:** Core Rules should feel fair and human via [`mind.withDifficulty`](../../combat-intent/mind.lua) (occasional misses, looser reactions, no hard ambush cheats); Hard/Insane bring sharpest wit, teamwork (`decoySense`, `allyPeel`, `woundedRally`, `antiCast`, `chokepoint`, `crisisPlanB`), and designed phase/opener beats.
- **Two Worlds of Work:**
  - *General Engine + Calls* already carry 80%+ of ordinary packs once hooked (`combat-intent/calls.lua` local earshot prevents whole-map dogpiles).
  - *Designed Spice* is reserved for named landmarks, quest climaxes, and encounters whose lore or terrain promises something memorable.

---

## Part A — Intentionally Calm, Atmospheric & Companion-Safe Areas

Pacing dies when every wilderness clearing turns into a five-caster assassination squad. These zones should **deliberately remain calm, readable, and fair** so exploration breathes and early companion pickups never turn into reload walls.

### A1. Early Companion Routes & Starter Roads (Keep Fair!)

| Area | Name / Role | Observed Census Reality (`eet-nosr-2`) | Recommendation & Director Check |
| --- | --- | --- | --- |
| `BG5100` | Gnoll Stronghold (Minsc & Dynaheir rescue) | **5 placed hostiles** (`GNOLL` ×3, `GNOLL_E` L2, `GNOLL_C` Chieftain L4) + **17 spawn points** (`XVART*`, `GNOLL*`). No casters. | **Keep Calm / General Pack Only.** 17 spawn points already create lively attrition. Adding shamans, holds, or timed ambushes here would punish low-level rescue parties.<br>`[ ] Yes (Keep Fair)` `[ ] Add 1 minor horn shout only` `[ ] Redesign` |
| `BG2700` | Lion's Way (first road after Candlekeep) | **0 placed hostiles**, **7 light spawn points** (gibberlings, wolves, black bear). | **Intentionally Quiet.** Pure mood, Imoen banter, first wilderness lessons.<br>`[ ] Yes (Untouched)` `[ ] Minor variation` |
| `BG2800` | Coast Way (belt ogre & road) | **1 placed hostile** (`OGREUNSH` Ogre L4) + **12 small spawn points**. | **Keep Single Landmark.** Let the lone Ogre be the memorable early "run away or kite" lesson without extra cronies.<br>`[ ] Yes (Untouched)` `[ ] Minor variation` |
| `BG3200` | High Hedge exterior | **3 placed gnolls** (`GNOLLPER`, `GNOLL_E`, `GNOLL_D` L2) + **11 spawn points** (skeletons, gnolls, bears). | **Keep Open & Sightline-Clear.** Thalantyr's tower is an early shopping hub; no gatekeeper casters.<br>`[ ] Yes (Untouched)` |
| `BG3400` | Beregost Temple woods | **7 placed wolves** (`WOLFVA` L8 ×2, `WORG` L3 ×3, `WOLFDR` L1 ×2) + **7 spawns**. | **Pack AI Showcase Only.** Good testbed for `pack` calls + `Vampiric Wolf` danger sense; zero human/caster ambush.<br>`[ ] Yes (Pack AI only)` |
| `BG4700` / `BG5101`–`5103` | Xvart Village & Gnoll caves | `BG4700`: **7 placed Xvarts** L1 + **8 spawns**; caves: 4–6 L1 xvarts (`CARRIO` in `BG5103`). | **Keep Slapstick Swarm.** Pack shouts and morale give plenty of flavor without buffing weak monsters.<br>`[ ] Yes (Keep Simple)` |

### A2. Breath-Out Hubs & Wilderness Transition Maps

| Area(s) | Role in Campaign | Recommended Rule |
| --- | --- | --- |
| `BG3300` / `BG4800` / `BG4900` / `BG2300` | Beregost, Nashkel, Carnival, FAI grounds (outside specific assassins Tarnesh, Silke, Karlat, Neira, Tranzig, Nimbul, Zordral) | Safe quest hubs (`0` placed ambient hostiles in `BG3300`/`BG4800`/`BG4900`). Keep tavern banter free of surprise street ganks. `[ ] Approved` |
| `BG2400` / `BG2000` / `BG1600` | Cloakwood 1, 3, 4 exteriors (`0` placed hostiles, only ambient/spider/bear spawns) | Treat `BG2400` (Spider Wood entry) as gradual dread escalation toward Centeol (`BG2101`); leave Cloakwood 3–4 traversal breezy between Seniyad/Shadow Druids/Mine Gate. `[ ] Approved` |
| `BD3000` / `BD0010` | SoD Coalition Camp & Baldur's Gate transition camp (`0` placed hostiles) | Strict non-combat breather between mega-maps. `[ ] Approved` |
| Athkatla Civic Interior Stretches | Promenade shops, Temple District, Government houses outside specific quests | Preserve exploration curiosity without turning every door into a lich trap. `[ ] Approved` |

---

## Part B — Complete BG1 & TotSC Encounter Catalog

### B1. Quick Closure Checklist for `BOSS-03` & `BOSS-04` (Already Fact-Dossiered, Open Decisions)

Detailed stats already live in [BOSS-03](BOSS-03-bg1-cloakwood-and-iron-throne.md) and [BOSS-04](BOSS-04-bg1-candlekeep-return-and-undercellar.md). Compact sign-off options below so nothing from those dossiers stalls:

| # | Area & Fight | Roster Core (Observed) | Option A (Targeted Spice) | Option B (Alternate Flavor) | Decision |
| ---: | --- | --- | --- | --- | --- |
| 17 | `BG2101` Centeol's Nest | `CENTEO` L11 + `SPIDGI` / `SPIDSW` + `ETTERC` | **Web-Corridor Ambush:** Giant spiders pre-spin slow/web around entry; Sword Spiders flank from side alcoves while Centeol fires slow spells from rear. | Pure general hook (hook `ETTERC`, fix cramped pathing only). | `[ ] A` `[ ] B` `[ ] Simple` |
| 20 | `BG1804` Hareishan (Mines L2) | `HAREIS` Mage L9 + 19 guards (`IRONGU`/`IRONELIT`) | **Staged Mine Watch:** Keep initial room guards + `warband` earshot hops so players aren't swarmed by all 20 mines guards at once; Hareishan opens behind shieldwall + uses `allyPeel`/`chokepoint`. | Single all-room alert at once (hard hold-the-door test). | `[ ] A` `[ ] B` `[ ] Simple` |
| 21 | `BG1802` Natasha (Mines L3) | `NATASH` Mage L9 + `IRONGU` L5 (8 total hostiles) | **Crisp Cold Caster:** General engine + `antiCast`/`woundedRally` — let guards hold doorway while she uses Ice Storm / Cone of Cold safely (`zones.lua`). | Add 1 silent ogre mage lookout near barracks. | `[ ] A` `[ ] B` `[ ] Simple` |
| 22 | `BG1803` Davaeorn (Mines L4) | `DAVAEO` Mage L11 + `DW#DAVHO` ×2 + `IRON5` | **Artificer Arena:** Davaeorn Dimension Doors across the flooded/trap corridor whenever cornered (`crisisPlanB`), Battle Horrors pin frontliners (`allyPeel`), reinforces via 1 timed mine alarm wave instead of endless trickle. | Static boss room fight without teleport repositioning. | `[ ] A` `[ ] B` |
| 24 | `BG0615` Iron Throne Ch.5 | `ZHALIM` L11, `GARDUS` L10, `ALAI` FM8, `AASIM` FC8, `DIYAB` CT9, `NAAMAN` M9, `EMITAR3` | **No-Chain-Spell Stairway:** Hook `EMITAR3`; prevent all 4 casters stacking 4× Chaos/Unholy Blight simultaneously (`antiCast` + coordination); Zhalimar/Gardush peel for Naaman/Alai on the narrow staircase. | Emissary Tar stalls 1 round in dialogue while thieves steal flank position. | `[ ] A` `[ ] B` `[ ] Simple` |
| 25 | `BG2626` Candlekeep Ogre Mages | 5× `OGREMA*` (Mage L5) | **Synchronized Mirror Ambush:** 2 close in melee/haste, 2 open with Glitterdust/Dire Charm, 1 holds Lance of Disruption for clustered party — staggered, not 5× instant AoE spam. | 1 leader (`OGREMA`) plays Illusionist decoy while 4 flank from gate pillars. | `[ ] A` `[ ] B` `[ ] Simple` |
| 27 | `BG2619` Catacombs Leaders | `GORION3`, `ELMINS4` (L30 byte), `TETHTO3` | **Uncanny Mimics:** Keep `ELMINS4` caster illusion threat readable (`decoySense` lesson reversed against party); staggered reveal rather than instant 3-way alpha strike. | Let Gorion's form taunt and draw melee first (`focus` quirk) while Tethtoril casts behind. | `[ ] A` `[ ] B` `[ ] Simple` |
| 28 | `BG5506` Escape Caves (Prat) | `PRAT` FM8/8 (74 HP, `AX1H05` + scrolls), `SAKUL` M7/8, `BOR` F7, `TAM` F8 | **Cave Choke Discipline:** Strip random junk potions from ruining pacing if needed; Prat uses Minor Sequencer + Stoneskin/Mirror Image + Throwing Axe skirmish behind `BOR`/`TAM` while `SAKUL` holds narrow bridge with Slow/Vitriolic Sphere. | Let `BASILG` corridor remain strictly separate (`0` cross-pull). | `[ ] A` `[ ] B` `[ ] Simple` |
| 30 | `BG0615` Cythandria (Ch.7) | `CYTHAN` Mage L11 + `ARGHH`/`UGHH` Stone Golems (L14, `other` hook) | **Golem Bastion:** Hook both Stone Golems (`ARGHH`, `UGHH`) with heavy `allyPeel` around Cythandria so players must breach/lure golems off her while her Sunfire doesn't fry her own golems (golem immunity synergy!). | Surrender trigger below 20% HP preserved cleanly via dialogue without breaking scripts. | `[ ] A` `[ ] B` |
| 31 | `BG0112` Slythe & Krystin | `SLYTHE` FT9 (71 HP), `KRYSTI` Mage L13 | **Husband-and-Wife Ambush:** Slythe opens from real Hide-in-Shadows (`Poison Weapon` backstab on isolated mage/priest) *while* Krystin triggers Breach/Elemental screen so neither dies alone in round 1. | Krystin teleports/retreats behind Slythe if interrupted (`crisisPlanB`). | `[ ] A` `[ ] B` |

---

### B2. Chapter 7 Climax & Endgame (`BOSS-05` Candidate Block — Currently Open)

#### #32 Ducal Palace Doppelgangers (`BG0108`)
- **Observed Data:** `DW#HDP7`, `DW#HDP71`, `DW#HDP72` (Greater Doppelgangers), `DW#HDP73` (Thief L8), `DW#HDP74` (Cleric L9: Greater Command, Mental Domination), `DW#HDP75` (Mage L9: Chaos, Sunfire).
- **Why Spice Helps:** Objective is *protect Belt & Liia Jannath*, not kill 6 generic mobs. Without objective focus, doppelgangers either suicide blindly into players or burst Liia in 1.5 seconds before a player can react.
- **Variant A (Tactical Assassin Split — Recommended):** Cleric/Mage lock onto disabling the Flaming Fist/Party rescue squad (`antiCast` + Chaos/Command) while 2–3 doppelgangers split pressure onto Belt/Liia *after* an audible telegraph (`calls` shout: *"Finish the Dukes!"*), giving players a 1-round peel window (`allyPeel` reverse!). `[ ] Yes (A)`
- **Variant B (Staggered Second Wave):** Halve initial transformation burst and spawn/reveal the Thief (`DW#HDP73`) sneaking behind Liia's dais on round 2. `[ ] Variant B` `[ ] General Engine`

#### #33 Undercity Mercenaries (`BG0123`) & #34 Tamoko (`BG0123`)
- **Observed Data:** `RAHVIN` (Archer L11, 76 HP — carries *Arrows of Detonation* in BG1), `HASEO` (F11), `CARSTO` (F9), `GORF_` (Ogre L9), `WUDEI` (Cleric L12: Blade Barrier, Greater Command), `SHALDR` (Mage L13: Chaos, Freezing Sphere); nearby `TAMOKO` (Cleric L14, 87 HP: Unholy Word, Blade Barrier, Sanctuary, Heal/Disables).
- **Variant A (Disciplined Ambush Line — Recommended):** Cap/limit `RAHVIN`'s AoE arrow spam on Core/Hard (at most 1–2 volley shots at clumps), pair `WUDEI` + `SHALDR` behind `GORF_`/`CARSTO` (`chokepoint` + `woundedRally` healing loop). Keep `TAMOKO` 100% separate with her dialogue + pure general Priest engine (`+ Sanctuary` recovery). `[ ] Yes (A)`
- **Variant B (Negotiable Standoff):** Rahvin focuses highest-AC/caster target via aimed volley only after `SHALDR` drops a zone (`zones.lua` synergy). `[ ] Variant B` `[ ] General Engine`

#### #35 Temple of Bhaal — Sarevok's Final Stand (`BG0125`)
- **Observed Data (`tools/scout.py` & `FIGHTS-01`):**
  - `SAREVO` (Sarevok L15, **250 HP**, THAC0 2, 2 APR, `SW2H05`, random healing potions; deathbringer lore presence)
  - `SEMAJ` (Mage L12, **53 HP** — Protection from Magical Weapons `SPWI611`, Stoneskin, Summons, Breach; very squishy once stripped!)
  - `GALDOR` / Angelo (Fighter/Mage L12 in census / F/M 7/7 83 HP scouted — Improved Haste, Cone of Cold)
  - `TAZOK2` / `TAZOK` (L11 census / Ogre Berserker L18 136 HP, Enrage) + `DW#DIARM` (Diarmid F11)
- **Why It Needs Real Design (No Invincibility Cheese, No Cheap Wipe):** In vanilla/SCS, players either trap-cheese the podium, drag Sarevok alone out of the hall, or eat a sudden Teleport+Detonation wipe. `SEMAJ` at 53 HP pops instantly unless protected; `SAREVO` at 250 HP should feel *inevitable*, not bloated.
- **Variant A (Two-Phase Lieutenants + Unstoppable Duelist — Recommended):**
  - *Phase 1 (Opening Screen):* `SEMAJ` (starts under `PMW` + `Stoneskin`, teleports to temple dais flank) and `GALDOR` project spell disruption (`antiCast`, Breach/Haste) while `TAZOK`/`DIARM` guard the pillars (`allyPeel` on `SEMAJ`). `SAREVO` stalks straight through the center (`decoySense` + ignores weak summons like skeletons — *"Do not waste my blade on bones!"*).
  - *Phase 2 (< 50% Sarevok HP OR Both Casters Down):* Sarevok enters a clean Bhaalspawn Surge (`Speed` + `woundedRally` resisted; commits aggressively to the protagonist/frontline with furious peel-resistance, while remaining fair—zero unfair `MINHP1` immortality or infinite healing). `[ ] Yes (A)`
- **Variant B (Altar-Bound Temple Duel):** Keep the trap perimeter hazards meaningful (no pulling Sarevok out to the entrance hallway; temple seal activates once combat begins so the fight plays on the Bhaal symbol floor). `[ ] Variant B`

---

### B3. BG1 Wilderness & Dungeons (`FIGHTS-01` Open Landmarks)

| # | Area & Fight | Observed Fact Sheet | Variant A (Lore-Faithful Spice) | Variant B / Keep Simple | Decision |
| ---: | --- | --- | --- | --- | --- |
| 37 | `BG3700` Bassilus | `BASSIL` Cleric L10 (Greater Command, Righteous Wrath, Hold Person) + `SKELETB` / `ZOMBIEB` | **"Protect My Family":** Zero added adds; Bassilus rallies (`woundedRally`) inside his undead circle and casts *Unholy Blight / Animate* around them; dialogue can still dismantle the undead first! | Pure general Priest engine (already sharp with `antiCast` + `decoySense`). | `[ ] A` `[ ] B (Simple)` |
| 38 | `BG3500` Mutamin | `MUTAMI` Mage L6 + `BASILL` L6 + `BASILG` L10 (`other` hook) | **Petrification Predator:** Hook all basilisks so they actively coordinate petrification gaze (`BASILG`) against characters unprotected from petrification, while Mutamin holds *Remove Magic / Horror* for shielded tanks. | Keep Mutamin as general caster; hook basilisks only (`other`). | `[ ] A` `[ ] B` |
| 39 | `BG3500` Kirian | `KIRIAN` FM5, `PETER` FC5, `BAERIN`/`LINDIN` F6 | **Mini-Adventuring Party Mirror:** Use `creative` profile (`allyPeel` + `woundedRally` + `antiCast`) so they fight like a rival 4-person player squad instead of scripted robots. | Keep general engine without custom openers. | `[ ] A` `[ ] B (Simple)` |
| 40 | `BG3000` Red Wizards | `DENAK` M9, `DIANA` M8, `BRENDA` M7, `LASALA` M6 (4 Red Wizards!) | **Thayvian Focus Discipline:** Explicitly stagger their openers (2 summon/buff + 2 cast) and apply `decoySense`/`antiCast` so the player isn't hit by 4 simultaneous Fireballs/Confusions on Core, while Insane punishes unshielded casters hard. | Keep separated around clearing until alerted (`calls` short radius). | `[ ] A` `[ ] B` |
| 41 | `BG4500` Kahrk | `KAHRK` Ogre Mage L12 (**103 HP**, Stoneskin, Improved Haste, Cone of Cold) | **True Optional Dread Boss:** Kahrk stays an honest "turn back unless prepared" skill check — fast Stoneskin/Improved Haste opener at Hard+, smart melee-caster weave + `crisisPlanB` misty retreat when breached. | Keep clean general high-level Ogre Mage engine. | `[ ] A` `[ ] B (Simple)` |
| 42 | `BG3600` Sil & Sirines | `SIL` Mage L6 + 2× `SIRINE` M5 | **Non-Overlapping Charm Choir:** Coordinate `Dire Charm` targets via `director` claims so 3 sirines don't waste all charms on one already-charmed tank; Improved Invisibility ambush behind coastal rocks. | General engine (already avoids duplicate disables!). | `[ ] A` `[ ] B (Simple)` |
| 43 | `BG3100` Shoal/Droth | `SHOAL` Nereid L4 + `DROTH` Ogre Mage L5 | **Keep Compact:** Let dialogue kill/spare twist play naturally; Droth gets 1 clean defensive Mirror/Icelance start. | Pure general engine. | `[ ] A` `[ ] B (Simple)` |
| 46 | `BG3900` Icharyd | `ICHARY` Skeleton Warrior L15 | **Relentless Fallen Knight:** Immune to cold/piercing/fear quirks honored; ignores decoys (`decoySense` off = dull? Actually an ancient champion knight with INT/tactics should cleave the strongest armored duelists!). | Pure general Skeleton Warrior engine. | `[ ] A` `[ ] B (Simple)` |
| 47 | `BG3901` Wolf of Ulcaster | `DW#ULCWO` Vampiric Wolf L8 + `DW#REWO` / `GHOUL` | **Tight Crypt Stalker:** Staggered undead pack ambush in fog; keep Ulcaster ruins calm outside the lower chamber. | General engine + `pack` wolf howling (`calls.lua`). | `[ ] A` `[ ] B (Simple)` |
| 48 | `BG5201` Lendarn | `LENDAR` Mage L7 (Fireball, Shout, Lance of Disruption) | **Tight Firewine Corridor:** Showcases `chokepoint` + `zones.lua` + `antiCast` naturally in the ruined junction; no extra kobold spam! | Pure general engine. | `[ ] A` `[ ] B (Simple)` |

---

### B4. Tales of the Sword Coast (`TotSC`) — Signature Mechanical Fights

| # | Area & Fight | Observed Fact Sheet | Variant A (Signature Mechanic) | Variant B (Alternate) | Decision |
| ---: | --- | --- | --- | --- | --- |
| 50 | `BG0511` Four Warders | `FEARM` (Revenant 15), `AVARICEM` (Thief 12), `PRIDEM` (FC 12), `LOVEM` (Iron Golem 12) | **Embodied Sins:** Give each warder one crisp personality weight: *Avarice* steals/backstabs squishies (`Stealth`/`allyPeel` skip), *Pride* locks onto highest-level hero, *Fear* disrupts healers, *Love* acts as bodyguard (`allyPeel = 0.8`) for the others. Verify `LOVE` transition first! | Keep puzzle dialogue + general engine once `LOVEM` transition is confirmed. | `[ ] A` `[ ] B` |
| 51 | `BG0513` Ashirukuru Pack | **32 hostiles** in `BG0513` incl. `ASHIRU` FT8 (unconfirmed spell slots) | **Hit-and-Fade Stalkers:** Fix/clarify `ASHIRU` invisibility/hold slots; stagger pack alert radius (`calls` cap) so they stalk 2–3 at a time instead of dogpiling all 32 floor monsters at the stairs. | Pure general stealth/fighter hook. | `[ ] A` `[ ] B` |
| 53 | `BG0506` Chessboard | `KING` FM9, `QUEEN` M8, 2× `BISHOP` C10, 2× `KNIGHT`, 2× `ROOK`, 8× `PAWN` (16 total) | **True Chess Identity:** Pawns screen the center row (`chokepoint` shieldwall); Bishops heal/dispel behind pawns (`woundedRally`); Knights leap/flank backline mages (`allyPeel` bypass); Queen hunts exposed casters while King defends back rank until engaged. | General engine with strict piece targeting weights only (zero trap rework). | `[ ] A` `[ ] B` |
| 54 | `BG0516` Demon Knight | `DEATHK` FM18 (**150 HP**, PW:Kill/Stun/Blind, Symbol Death, Fireball innates, Soultaker lore) | **Phase Transition at 50% HP:** Phase 1 tests buffs/positioning against PW:Stun & Fireball innates (respecting his zero-slot innate audit); Phase 2 drops Symbol of Death + Mirror shatter surge (`crisisPlanB` aggressive step), while mirror-image/shatter puzzle mechanics stay intact. | Fair general boss script (confirm usable innate slots cleanly). | `[ ] A` `[ ] B` |
| 55–56 | `BG1003` / `BG1002` Cult & Aec'Letec | `TANAR` L12 (**106 HP**, 4 APR, AC -5, Teleport, Silence, Paralyze, Vampiric Touch, `MINHP1` ritual link) + `TRACEA` M11 + 6 `CULTD*` L8 | **Ritual Vessel Pacing:** Hook `TANAR` (`other` script `TANARI_`); cultists actively attempt to stay spread/alive (`woundedRally` / `kite` cautious survival) rather than clumping for 1 Fireball, while Aec'Letec uses Teleport + Paralyze specifically to break Death Gaze saves on exposed party members! `TRACEA` opens only once vessel threat rises. | Keep Aec'Letec pure predatory teleport-bruiser (`antiCast` + anti-summon `decoySense`), cultists defensive. | `[ ] A` `[ ] B` |
| 57 | `BG1504` Karoug | `KAROUG` Wolfwere L11 (**600 HP**, AC -10, `IMMUNE1` silver/magical regen gimmick) + `DAESE` M8 + `WOLFWEGL` | **Clear Silver Puzzle + Anti-Stalemate:** Hook `KAROUG`; `DAESE` runs strong `antiCast`/`Confusion` behind Karoug so you can't leisurely whack Karoug with baldric/silver weapons for 10 rounds uncontested. *Optional QoL Variant:* slight cap on absurd passive regen if silver weapon is hitting continuously. | General monster hook + Daese `allyPeel` defense. | `[ ] A` `[ ] B` |
| 60 | `BG1009` Ice Island Mages | `ANDRIS` M11 (Sunfire, Malison, Polymorph Other), `BEYN` M8 (Ice Storm), `MARCEL` M6 (Slow) | **Frozen Maze Triad:** Because `MARCEL` leads with Slow and `BEYN` drops Ice Storm, `zones.lua` keeps all three out of their own Ice Storm while forcing the party through narrow icy passages (`chokepoint`). | Stagger Andris's entrance by 1–2 rounds so players survive the doorway spawn. | `[ ] A` `[ ] B` |

---

### B5. Baldur's Gate City Side Fights & No-Wand Cleanup Note

- **#63 Ramazith (`BG0200`/`BG0137`, `RAMAZI` L9):** Decide whether fighting happens on the top floor (tight stairwell ambush with summoned jellies/ghasts blocking stairs) or ground floor escape. `[ ] Top-Floor Duel` `[ ] Ground Floor Simple`
- **#66 Sunin (`BG1111`, `SUNIN` M11 + `JOULAR`/`MAKA`):** Ideal showcase for **Bodyguard + Mage** (`allyPeel` on Joular/Maka guarding Sunin's small room). `[ ] Yes (Creative Profile)` `[ ] Simple`
- **#67 Degrodel (`BG0161`, `DEGROD` M10 + Helmed Horrors/Doom Guards/Stalkers):** Guardians hold choke doorway (`chokepoint`) while Degrodel casts behind. `[ ] Yes` `[ ] Simple`
- **No-Wand Cleanup Note (Observed in `tools/scout.py`):** Three Baldur's Gate City NPCs currently still carry vanilla offensive/paralysis wands in this build: `NIEMAI` (Mage L9, `WAND05` 18 charges), `VAYYA` (Mage L5, `WAND05` 22 charges), and `RAGEFA` (Mage L7, `WAND04` 10 charges). Per Christopher's 2026-11-12 no-wand baseline, strip/replace these wands with real memorized slots or flavor potions when touching Chapter 5+! `[ ] Strip/Replace Wands on City Redesign` `[ ] Leave vanilla files`

---

## Part C — Siege of Dragonspear (`BD*`) Transition Blueprint

**Census Reality (`eet-nosr-2`, 36 hostile areas):** SoD has **far higher mob density** and almost zero SCS scripts (`oth` dominates):
- `BD7300` (Dragonspear Canyon / Crusaders): **139** hostiles (only 1 `scs`, **138 `oth`**)
- `BD1200` (Repository of Undeath): **118** hostiles (`0 scs`, **118 `oth`**)
- `BD7100` (Troll Claw Woods): **104** hostiles (`0 scs`, **104 `oth`**)
- `BD1100` (Coast Way Forest / Underground River): **85** hostiles (`3 scs`, **82 `oth`**)
- `BD0130` (Crypt / Korlasz Tomb lower): **81** hostiles (`0 scs`, **81 `oth`**)

**Core Design Strategy for SoD (Don't Drown the Player in 100-Mob Scripts):**
1. **Strict Earshot Call Restraint (`calls.lua`):** On 80–139 actor maps, `warband` relay hops must stay capped (`0` on Core, `1` on Hard/Insane) and `chokepoint` / `woundedRally` should shine inside bottlenecks (crypt doors, wooden bridges) so battles feel tactical *room by room*, never whole-map train pulls.
2. **Signature SoD Beats (3 Priority Designs, Rest General Hook):**

| Area & Encounter | Observed Facts | Variant A (Focused Spice) | Variant B (Simple) | Decision |
| --- | --- | --- | --- | --- |
| `BD0120` Korlasz Crypt Finale (`BDKORLAS`) | `BDKORLAS` Mage L8 (**32 HP**, Haste, Slow, Dire Charm, Stoneskin, invisibility potions) + 11 crypt guards | Keep her fragile 32 HP honest; give her **Cry-for-Guards + `crisisPlanB` Invisibility** retreat behind shieldbearers + preserve her canon surrender beat below threshold. | Pure general hook on crypt guards + standard Korlasz script. | `[ ] A` `[ ] B` |
| `BD7230` Cyric/Planar Crypt (`BDDARSKH` / `BDASHIRU` / `BDCULT42`) | `BDASHIRU` Shadow Aspect FT12 (60 HP, `IMMUNE1`), `BDDARSKH` Mind Flayer L8, `BDCULT42` M10 + cultists | Coordinate `BDASHIRU` Shadow flank (`decoySense` + backline threat) with `BDDARSKH` stun pressure instead of simultaneous chaotic aggro; clear counterplay for Shadow Aspect stealth. | General monster/caster hooks. | `[ ] A` `[ ] B` |
| `BD4400` / `BD4700` Avernus & Belhifet (`BDBELHIF`) | `BDBELHIF` L25 (**350 HP**, AC -12, THAC0 0, 3 APR, `RINGDEMN`) | **Multi-Stage Siege Climax:** Respect Caelar ally dynamics; Belhifet uses disciplined teleport-pressure onto casters/healers (`antiCast` + `decoySense`), summoning staggered Cornugon/Erinyes waves on HP gates instead of continuous endless trash spam. | Keep existing SoD siege flow, hook AI target choice only. | `[ ] A` `[ ] B` |

---

## Part D — BG2:SoA & ToB Strategic Outlook (`AR*`) & Mid-January Roadmap

With **131 hostile areas** in BG2/ToB (`areas.csv`), trying to hand-script every dungeon would take years and repeat Tactics Remix's error. Below is the curated **Top-12 High-Payoff Signature Roster** where BG2's terrain, lore, or mechanics reward custom spice, while the other 115+ areas thrive on the hooked general engine + creative difficulty levers.

### D1. Top-12 BG2:SoA & ToB Candidates

| Arc & Area | Boss / Roster (Verified Stats) | What Makes It Shine With Our Engine | Proposed Spice (Variant A) / Alternative (Variant B) | Decision |
| --- | --- | --- | --- | --- |
| **Ch.2 Stronghold:** `AR1303` De'Arnise Keep (`TORGAL`) | `TORGAL` L15 (140 HP, regen ring `DWTRRG4`, Rage) + Giant/Spectral Trolls (`AR1301`) | Trolls naturally swarm mindless; Torgal shouldn't! | **A:** Torgal rallies retreating wounded trolls (`woundedRally` pack master), enrages when below 60% HP, and breaks out of doorway clogs (`chokepoint`). **B:** General hook + focus targeting only. | `[ ] A` `[ ] B` |
| **Ch.2 Umar:** `AR1404` Shade Lord (`SHADEL`) | `SHADEL` L20 + Shadow Altar (`SHALT01` L9) + Shadow Patrick (`RNGSHA02` L12) | Puzzle + boss synergy (Sunstone destroys Altar!). | **A:** Shades screen the Altar (`allyPeel`) whenever a party member holds/approaches with light/Sunstone; Shade Lord focuses healers with negative/blindness. **B:** Preserve vanilla altar destruction timing + general AI. | `[ ] A` `[ ] B` |
| **Ch.2 Athkatla:** `AR0907` Guarded Compound | `HLKOSHI` F16 Katana Kensai (92 HP, Kai/Ki Strike), `HLSTAL` Cleric L24 (**150 HP**, Harm, Heal, Fallen Deva), `HLOLAF`, `HLMAFER`, `HLKETTA` | **Premier Tactical Testbed.** Narrow upstairs stairwell! | **A:** Pure showcase for `chokepoint` (Olaf/Mafer plug stairs while Ketta backstabs flanking mages), `woundedRally`, and `allyPeel` on Stalman (`Harm`/`Heal`). No pre-buff cheese! **B:** Split upstairs dialogue -> 1-round grace to enter room before Stalman's Harm drops. | `[ ] A` `[ ] B` |
| **Ch.2 Planar:** `AR0516` Warden (`PWARDEN`) | `PWARDEN` FM18 (70 HP! PW:Stun, ADHW, Black Blade, Summon Dark Planetar) + thralls | **Glass-Cannon Commander:** 70 HP vs level-18 high magic! | **A:** Thralls (`PTHRAL01`, `PMASTER`) aggressively `allyPeel` around the Warden while he opens with Black Blade + PW:Stun from behind stoneskins; `crisisPlanB` Dimension Door retreat if breached! **B:** Staggered thrall prison break waves. | `[ ] A` `[ ] B` |
| **Ch.2–3:** `AR1202` Windspear (`FIRKRA02`) | `FIRKRA02` Red Dragon L23 (**184 HP**, Improved Haste, Breach, Silence, Breath) + `TAZOK` / golems in keep | Iconic first Dragon fight. | **A:** Strict **anti-dogpile** vs dragons (`calls` isolation), dragon wing-buffet + Breach combo against frontliners stacked on fire immunity, Silence on enemy priests (`antiCast`). **B:** Classic proud duel (gives 2 rounds of dialogue/positioning unless provoked). | `[ ] A` `[ ] B` |
| **Ch.2–3 Cult:** `AR0205` Unseeing Eye (`BRAIWA*`) | `BRAIWA1..5` Blind Priests L10–12 + `CULTBH1..3` (Beholders/Gauths) | Eye tyrant + priest synergy. | **A:** Gauths/Beholders Anti-Magic Ray target *casters* first (`antiCast`) while Blind Priests hold/silence melee trying to rush the rift. **B:** Pure general engine (already lethal with `antiCast`!). | `[ ] A` `[ ] B` |
| **Ch.3–6:** `AR0808` Bodhi's Lair (`BODHI`, `C6TANOV`) | `C6TANOV` Vampire Mage L16 + `C6HAREI` + `BODHI2`/`VAMFL*` | Ambush vampires in cramped crypt alcoves. | **A:** Vampires exploit flanking darkness (`allyPeel` avoidance — dive rear squishies while `C6TANOV` locks tanks behind summons/PMW); no unfair level-drain on Core traps. **B:** Staggered crypt-coffin awakenings. | `[ ] A` `[ ] B` |
| **Ch.4:** `AR1512`–`1514` Spellhold (`PPIRENI2`) | `PPIRENI2` Jon Irenicus L30 (187 HP) | Narrative turning point with inmate allies! | **A:** Showcase **ally/inmate coordination** (`Wanev`/inmates distract while Jon uses Time Stop/Alacrity cleanly via `openers.lua`, hitting real targets via `decoySense`). **B:** Cinematic phase transition at 50% HP (`Cutscene`/ward retreat) cleanly wired. | `[ ] A` `[ ] B` |
| **Optional SoA Apex:** `AR1008` Twisted Rune & `HLDEMI` Kangaxx | `HLSHANG` Lich L29, `HLLAYEN` M25, `HLVAXAL` Beholder L20; `HLDEMI` Demilich L30 (Trap the Soul ×8, Howl) | Highest non-ToB tactical puzzles. | **A:** Let Twisted Rune showcase peak **Hard/Insane multi-caster coordination** (`decoySense` + `antiCast` + Beholder anti-magic on dispellers). On `HLDEMI`, keep Trap the Soul targeting intelligent (prefers non-protected real heroes over summons!). **B:** Keep pure SCS-equivalent rules, no extra traps. | `[ ] A` `[ ] B` |
| **Ch.7 Tree:** `AR2803` Suneer & `SUJON` Irenicus | `SUSUNEER` M20 + Iron Golem/Rakshasa; `SUJON` M30 (187 HP, Gate, Wish, Dark Planetar) + Hell `HELLJON` L30 (217 HP) | Climax of Shadows of Amn. | **A:** `SUJON` prioritizes Breach/Time Stop combo cleanly via `openers.lua` + `decoySense` (never wastes Time Stop on Planetars/Summons!); Hell Jon emphasizes elemental/symbol zoning (`zones.lua`). **B:** Add short vocal bark cadence on spell phases. | `[ ] A` `[ ] B` |
| **ToB Apex Dungeons:** Sendai (`AR6105`/`AR6110`) & Abazigal (`AR6005`) | `BEHHIV01` + `DEATHKNI` + `ELEMOGRE`; `SENLICH` (Odamaron L34, 212 HP); `ABAZIGAL` FM30 (290 HP) + Salamanders/Drakes | Late-game power spike test! | **A:** Keep `AR6105` 5-boss room fair by preventing all 5 bosses opening with instant HLAs in 0.5s; `SENLICH` uses `crisisPlanB`; Abazigal pairs frost breath with dragon transformation pacing (fair, zero double-damage surprise). **B:** Pure general engine + `withDifficulty(5)`. | `[ ] A` `[ ] B` |
| **ToB Throne:** `FINMEL01` Ascension Finale | `FINMEL01` CM30 (**500 HP**, 4 APR, AC -10, Spear/Bone Dagger) | Grand finale of the entire trilogy. | **A:** Multi-phase pool rhythm respecting `ASC-01` specials (support summoned allies/Five bosses stay coordinated with `director` focus + `antiCast` without endless trash reinforcements). **B:** Tune Core vs. Insane via tactical wits instead of HP/Immunity wall. | `[ ] A` `[ ] B` |

---

### D2. Recommended Mid-January Milestone Sequence

| Milestone Window | Scope | Concrete Goal |
| --- | --- | --- |
| **Week 1 (Immediate)** | Creative AI Tuning + `BOSS-03` & `BOSS-04` Sign-off | Lock Christopher's `Yes / No / Variant B` choices on #17, #20–#22, #24–#31 and decide default INI state for the 5 new AI levers (`decoySense`, `allyPeel`, `woundedRally`, `antiCast`, `chokepoint`, `crisisPlanB`). |
| **Week 2** | `BOSS-05`: BG1 Chapter 7 Climax (`#32`–`#35`) | Build & quiet-lab test Ducal Palace (`BG0108`), Undercity (`BG0123`), and Sarevok's Temple Finale (`BG0125`). |
| **Week 3** | BG1 Landmarks & TotSC Peaks | Build selected landmarks (Bassilus, Red Wizards, Kahrk, Sil) + Durlag (`BG0506`/`BG0516`), Aec'Letec (`BG1002`), Karoug (`BG1504`), plus City No-Wand cleanup (`NIEMAI`/`VAYYA`/`RAGEFA`). |
| **Week 4** | SoD Integration Pass | Hook `other`-dominated SoD creatures, validate `calls.lua` 1-hop limits on `BD7300`/`BD1200`/`BD7100`, polish Korlasz (`BD0120`) & Belhifet (`BDBELHIF`). |
| **Week 5–6 (to Mid-Jan)** | BG2 Signature Pack + ToB Finale | Build & lab-test Top-12 BG2/ToB highlights (`AR0907` Guarded Compound, `AR1303` Torgal, `AR0516` Warden, `AR1202` Firkraag, `AR1008` Twisted Rune, `SUJON`, `ABAZIGAL`, `FINMEL01`). |
