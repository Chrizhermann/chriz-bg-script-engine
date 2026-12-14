# AI-01 — Creative Enemy AI Audit, Behavioral Levers & Difficulty Pacing

An honest gameplay-fun audit of [`combat-intent/`](../../combat-intent/), paired with toggleable tactical levers, difficulty pacing (`Core` vs. `Hard/Insane` without HP/damage cheats), and live quiet-lab comparison results on `BGSE-Lab/eet-tour`.

---

## Decided Direction & Single-Owner Handover (Christopher, 2026-12-15)

> [!IMPORTANT]
> **Single-Owner Rollout Rule:** No further engine code changes are being made directly on `feat/creative-ai-pacing` to avoid conflicting with parallel Difficulty Pacing / Reactive AI work on `main`. The consolidated v1.0 code owner integrates the settled refinements below sequentially on `main` (`v0.1.0`) alongside `DIFFICULTY-01`, the 4-tier 2e Wit base (`MIND-01`), and `REACTIVE-01`.

### 1. Settled Adjustments for v1.0 Integration

1. **Decoy / Summon Filtering (`decoySense` — Keep & Refine):**
   - Replace the flat `level >= 10` / `maxHp >= 120` cutoff with **reachability, speed, and immediate round-harm threat**: slow or distant melee summons that cannot reach an ally this round are ignored by `clever`+ enemies, whereas dangerous or adjacent summons (Planetars, summoned demons, greater elementals, or fast strikers within reach) are respected. (High-MR summons such as skeleton warriors are already avoided naturally by target spell-MR math.)
   - Differentiate intelligence tiers: `normal` mercenaries can still be tied up by an intimidating summon standing directly in front of them, whereas `clever`/`mastermind` casters and bosses look past stall decoys or remove/Death-Spell them.
2. **Bodyguard Peel (`allyPeel`) & Wounded Retreat (`woundedRally`) — Defer from General AI:**
   - **Disable both** in the baseline general AI (`allyPeel = 0`, `woundedRally = false`).
   - Move both to the **Later / Phase-2+ Roadmap** strictly for hand-picked encounter/boss `orders.lua` exceptions so standard packs never turn into annoying whack-a-mole chases.
3. **Spell Interruption (`antiCast` — Remove Tick-0 Omniscience & Humanize):**
   - Strip 0-ms omniscient cast reading (including the base adapter's tick-0 peek at exact enemy spell `level` and `speed`), replacing it with:
     - **Genuine human reaction latency** (`~0.3–0.5s`, aligned with `REACTIVE-01`, without an artificial 1.2s wait floor);
     - **Three-tier spellcraft recognition:** `normal` actors perceive only *that* a foe is casting (and may waste an interrupt on minor spells), `clever` actors identify the **spell school** from incantation/visual aura, and only rare `mastermind` archmages (Davaeorn, Liches, Irenicus) recognize the specific spell;
     - **Opportunistic & rare triggers:** Only `clever`+ archers or mages who already have a free action/aura occasionally switch to fire a fast arrow or quick cast (e.g., *Magic Missile*); drop the aggressive multiplicative Hard/Insane sniper stacking (`1.8×` / `1.35×` / `2.0×`).
4. **Chokepoint Discipline (`chokepoint` — Keep with Brute Cap):**
   - Keep the weapon-swap / open-target pivot when `>= 2` melee allies already crowd a target (`0%` for `mindless`/`dull`), and **throttle `low` brutes (ogres, trolls, gnolls) to ~`15–20%`** so dumb brutes only occasionally notice the bottleneck and pick up a thrown/ranged weapon or switch targets.
5. **Crisis Plan B (`crisisPlanB` — Bounded `1×` Recovery):**
   - Keep bounded emergency recovery using real carried potions (invisibility, healing), *Sanctuary*, *Shadow Door*, quick *Mirror Image*, and a short `4s` disengage step (never cross-map fleeing).
   - Cap at **once (`1×`) per creature per fight** and trigger only occasionally (~`25–30%`) on ordinary `clever` casters; reserve reliable triggering for designated bosses/leaders via `orders.lua`.
6. **Difficulty Pacing (`tacticalPacing` — Aligned with `DIFFICULTY-01`):**
   - Core (`3`) stays human (`best` lower, looser focus); Hard (`4`) and Insane (`5`, zero HP/damage cheats) sharpen coordination and focus while keeping **`best` capped below `1.0` (~`0.85–0.92`)** so enemies retain organic variation even on Insane.

### 2. Explicitly Deferred / Phase-2+ Roadmap Notes

- **Purposeful Short Line-of-Sight Break (Doorway / Corner Geometry):** Deferred for dedicated lab pathing verification — strictly limited to **two clear motives**: (a) a `clever` thief breaking sight briefly behind a nearby corner/doorway to roll genuine *Hide in Shadows*, or (b) an interrupted caster stepping one doorway aside out of archer sightlines solely to finish one real self-buff/heal.
- **Stalling Temporary Player Buffs by Fleeing:** Explicitly **omitted** (waiting out buffs out of sight drags fights down; enemies already pivot onto unprotected party members when a tank pops short weapon immunity).
- **Selective Encounter-Only Retreat / Bodyguard Orders (`allyPeel`, `woundedRally`):** Revisit only per hand-crafted boss encounter in `orders.lua`.

---

## 1. Honest Gameplay-Fun Audit of `combat-intent/`

Reading all eight core modules in [`combat-intent/`](../../combat-intent/) reveals an unusually disciplined foundation—and five clear gaps between *mathematical correctness* and *tension at the table*.

| Module | What Already Works Well | Honest Fun / Gameplay Audit (Strengths & Blind Spots) |
| --- | --- | --- |
| [`mind.lua`](../../combat-intent/mind.lua) | Clean separation between species `wit` (`clever` / `normal` / `dull`), `danger` (WIS), `focusBonus`, `interrupt`, and `redefend`. | **Gap closed here:** Prior to this branch, `mind.new()` always used static species defaults—changing difficulty from Core to Hard/Insane did not make Core enemies noticeably more human (occasional tunnel vision, slower defense refresh) vs. Insane enemies noticeably sharper as a *team*, outside static SCS opener scripts. |
| [`director.lua`](../../combat-intent/director.lua) | Coordinates group `focus`, assigns disables (`Claimed`) so two clerics don't double-Hold the same fighter, tracks spell protections (`protected`) and caster status (`casting`). | **Blind spot:** `director` treated summoned skeletons/gnolls (`GENDER.IDS` 6/7/9) almost symmetrically when counting open targets and recommending focus—so one Animate Dead / Wand of Monster Summoning could still pull an entire enemy warband's focus if positioned up front. |
| [`calls.lua`](../../combat-intent/calls.lua) | Replaces area-wide telepathy with race-typed earshot (`silent`, `pack`, `warband`, `map`), hop caps (`0` on Core, `1` on Hard/Insane), and rate-limited overhead barks (`CALLS`). Massive improvement over chain-aggroing a whole map! | **Remaining note:** Very clean as-is. In dense SoD maps (80–139 creatures, see [ATLAS-01](ATLAS-01-world-spice-and-encounter-catalog.md)), preserving `maxHops = 0..1` is essential so battles don't degenerate into slide-show dogpiles. |
| [`choice.lua`](../../combat-intent/choice.lua) | Strong Expected-Value combat loop: mixes attack, spell, item, flank, and kiting into one comparable round-worth scale; checks hit/save/MR/resistance accurately. | **Blind spots fixed here:**<br>1. No **Frontline Peel**: fighters stood idly fighting a high-HP summon or tank while a rogue/fighter butchered their own Mage/Cleric 40 px away.<br>2. No **Wounded Rally**: hurt squire/rogue/cleric stayed isolated on the flank until killed instead of retreating toward their healer or bodyguard.<br>3. No **Chokepoint Pivot**: in tight rooms (Bandit Tent, Ulcaster, Guarded Compound stairs), 3+ melee fighters tried crowding onto one choked target instead of switching to bows/daggers or rotating targets. |
| [`targeting.lua`](../../combat-intent/targeting.lua) | Exact IE condition/immunity filtering, save math, `MINHP1` floor awareness, and protection breach tracking. | **Gap closed here:** Lacked helper `summoned(actor)` (`GENDER` 6 summon, 7 illusionary, 9 elemental/summoned-demon in IE/EEex snapshots) so decision code couldn't cheaply distinguish a summons screen from a real party hero. |
| [`defence.lua`](../../combat-intent/defence.lua) | Smart `M.defend()` sorting instant/self buffs, Stone Skin, Mirror Image, potions; respects `redefend` cooldowns cleanly. | **Blind spot fixed here:** Once a mage was *just interrupted* (`cut` / hit mid-cast), `redefend` paused re-buffing equally regardless of panic—so an interrupted caster either stubbornly tried slow casts again or died before popping an emergency potion / Sanctuary / Mirror Image. |
| [`openers.lua`](../../combat-intent/openers.lua) | Cleanly restricts Time Stop (`opener.worthy`) so high-level mages don't waste Time Stop when only summons/illusions are visible, plus Improved Alacrity sequencing. | **Solid:** Wait-for-Alacrity logic fits high-level BG2/ToB fights well. No bloat needed; only note that `worthy()` checks `M.RIFFRAFF` (`[6]=true, [7]=true`), matching `targeting.summoned`. |
| [`zones.lua`](../../combat-intent/zones.lua) | Ray-cast 16-direction hazard exits (`M.escape`), explosion-timing prediction (`M.through`) by `wit`, and berserk HP floor. One of the best modules in the repo. | **Solid:** Genuinely clever without cheating. Works best when paired with `chokepoint` / `crisisPlanB` so creatures leaving a cloud don't walk straight into a dead-end bottleneck without switching weapons. |

---

## 2. Five Toggleable Levers & Difficulty Pacing

All knobs live inside `mind.default` / `mind.CREATIVE` (`combat-intent/mind.lua`), are loaded cleanly by `adapters/eeex/runtime.lua`, and can be toggled globally or per-lever in `bgse.ini` (`[BGSE]`) or live in Lua **without locking any behavior**:

| Lever | INI Key (`[BGSE]`, default `1`) | Core (`diff=3`) vs. Hard/Insane (`4–5`) Behavior | Module(s) |
| --- | --- | --- | --- |
| **1. `decoySense`** *(See through weak summon/illusion screens)* | `DecoySense` | Scales down worth of summoned targets (`GENDER` 6/7/9) by `choice.decoyShare = 0.35` and lowers director focus priority when a real party member is visible—*except* genuinely lethal major summons (`level >= 10` or `maxHp >= 120`) and `dull` beasts/skeletons. | `targeting.lua`, `director.lua`, `choice.lua` |
| **2. `allyPeel` + `woundedRally`** *(Real teamwork)* | `AllyPeel`, `WoundedRally` | **Peel:** Frontliners earn a scaled target bonus against enemies menacing a fragile caster ally within `peelRange = reach * 1.4` (`1.3×` stronger when the foe is actively targeting that caster vs. `0.75×` merely adjacent, boosted `1.25×` when caster is wounded/casting). **Rally:** A hurt creature (`health <= 0.45`) with no nearby threat retreat-steps toward an intact guardian or healer (`100..480` units, healer `+0.35` bonus, 3.5s duration). | `choice.lua`, `adapters/eeex/choice.lua` |
| **3. `antiCast`** *(Interrupt enemy spells decisively)* | `AntiCast` | Evaluates fast delivery (`<= 1.5s` strike/arrow with `>= 0.5s` remaining cast margin: `1.35×`), sharp difficulty scaling (`mind.interrupt`: `0.6×` on Easy, `1.0×` Core, `1.5×` Hard, `2.0×` Insane), ranged priority (`1.25×`), and Silence/Hold/Disable spells (`INTERRUPT_DISABLES`) vs. active casters. | `choice.lua`, `mind.lua` |
| **4. `chokepoint`** *(Respect bottlenecks instead of doorway traffic jams)* | `Chokepoint` | When `>= 2` melee allies already crowd around a target (`crowdReach = reach + 16`) and the evaluator is not yet adjacent, melee options lose `crowdPenalty = 0.35`, motivating immediate ranged weapon swaps or flanking an alternate open enemy. | `choice.lua` |
| **5. `crisisPlanB`** *(Don't die repeating the same interrupted mistake)* | `CrisisPlanB` | Tracks `walker.interruptAt` when a creature's own spell is broken (`defence.crisisTicks = 90`, `6s`). During the crisis window, fast emergency protections (`speed <= 2` / potions) bypass the normal `redefend` cooldown (`+0.35` crisis boost), and `choice.kite()` adds `+0.25` escape drive at half kite cooldown—even for unbowed casters. | `defence.lua`, `choice.lua`, `adapters/eeex/choice.lua` |
| **Difficulty Pacing** (`tacticalPacing`) | `TacticalPacing` | Adjusts **intelligence and discipline**, never HP or damage cheats:<br>• **Story/Easy (`<= 2`):** `coordination ×0.45`, `tactics ×0.5`, `best -0.15` (`[0.25..1]`), `redefend +3s`, disables `decoySense`, `woundedRally`, `chokepoint`, `crisisPlanB`.<br>• **Core (`3`):** Humanizes enemies (`coordination ×0.72`, `tactics ×0.65`, `best -0.10` `[0.35..0.78]`, `band +0.06`, `redefend +1.5s`, `allyPeel ×0.65`) — mistakes happen!<br>• **Hard (`4`):** Full sharp profile (`interrupt ×1.5`).<br>• **Insane (`5`, no 2× damage):** Peak sharpness (`best +0.05` `[0..0.92]`, `focusBonus ×1.15`, `interrupt ×2.0`, `redefend = max(4, redefend - 1.5)`, `allyPeel ×1.2`). | `mind.lua`, `adapters/eeex/choice.lua` |

**Runtime & INI Toggles:**
- `bgse.ini`: `[BGSE]` supports master `CreativeTactics=1|0` plus individual `DecoySense`, `AllyPeel`, `WoundedRally`, `AntiCast`, `Chokepoint`, `TacticalPacing`, `CrisisPlanB`.
- Live Lua console / Encounter API:
  - `BGSE.setCreativeTactics(true|false, persist)`
  - `BGSE.setTactic(name, value, persist)` (e.g., `BGSE.setTactic("decoySense", false)`)
  - `BGSE.inspect().tactics`

---

## 3. Quiet-Lab Benchmark & Candid Gameplay Observations (`eet-tour`, 16 ABBA Phases)

Executed cleanly in isolated slot 1 (`BGSE-Lab/eet-tour`) on **16 alternating ABBA phases** comparing **Baseline (`base`)** vs. **Creative Tactics (`own`)** across **Core (`diff 3`)** and **Insane without 2× damage (`diff 5`)** using three distinct encounter topologies:
1. **`drasus`** (`tact` L1–6 party, Cloakwood Mine Gate: 2 fighters + 2 mages + guards)
2. **`lamalha`** (`mid` L1–3 party, Amazon ambushes: 2 clerics + 2 fighter/thieves)
3. **`tent`** (`tact` L1–6 party, Bandit Camp interior: dense ranged + melee + mage in cramped quarters)

All 16 phases ran with **`0` bot errors**, **`max_job_audio_peak = 0.0`**, and **`tripped = false`**.

### Observed Per-Phase Benchmark Table

| Encounter & Mode | Diff | Ticks (Sec) | Boss HP | Party Dead | Party HP% | `wit` (`best` prob) | Target Shifts | `arms` Switches | `cuts`/`replaces` | Notable Events |
| --- | --- | ---: | --- | ---: | ---: | --- | ---: | ---: | ---: | --- |
| `drasus` Base #1 | Core (3) | 160 (10.7s) | 90/90 | 2 | 55.0% | avg `0.80`, hi `0.80` | 4 | 0 | 0 | Instant lethal focus even on Core |
| `drasus` Base #2 | Core (3) | 119 (7.9s) | 85/90 | 0 | 72.3% | avg `0.80`, hi `0.80` | 2 | 0 | 2 | Fast single-target dogpile |
| `drasus` **Creative #1** | Core (3) | 137 (9.1s) | 77/90 | 1 | 68.3% | avg `0.70`, hi `0.70` | 3 | **4** | 4 | Guards switched weapons (`CDHQSW1S`/`AX1H01`) in choke |
| `drasus` **Creative #2** | Core (3) | 155 (10.3s) | 78/90 | 2 | 56.1% | avg `0.70`, hi `0.70` | **4** | 0 | 0 | `SPWI224` Glitterdust + `SPWI401` Confusion spread |
| `drasus` Base #1 | Insane (5) | 116 (7.7s) | 90/90 | 0 | 66.9% | avg `0.80`, hi `0.80` | 3 | 3 | 3 | `best` stuck flat at `0.80` vs Core |
| `drasus` Base #2 | Insane (5) | 116 (7.7s) | 80/90 | 0 | 72.7% | avg `0.80`, hi `0.80` | 3 | 3 | 5 | Identical `wit` sharpness as Core |
| `drasus` **Creative #1** | Insane (5) | 158 (10.5s) | 90/90 | 2 | 56.1% | avg **`0.85`**, hi **`0.85`** | **9** | **4** | 3 | **4 opener steps**, active target adaptation (9 shifts), 2 heroes killed |
| `drasus` **Creative #2** | Insane (5) | 113 (7.5s) | 90/90 | 0 | 80.4% | avg **`0.85`**, hi **`0.85`** | 1 | 3 | 2 | Tight opener discipline (`SPWI312` Slow + `SPWI508` Chaos) |
| `lamalha` Base | Core (3) | 115 (7.7s) | 38/38 | 2 | 22.7% | avg `0.60`, hi `0.80` | 7 | 3 | 4 | Quick 7.7s alpha kill on `*GFIGHT` |
| `lamalha` **Creative** | Core (3) | **527 (35.1s)** | 32/38 | **3** | **16.3%** | avg **`0.50`**, hi **`0.70`** | **8** | **6** | 2 | Rich multi-target Hold/Silence/Hammer brawl + potion heal (`DW#PTN08`) |
| `lamalha` Base | Insane (5) | 86 (5.7s) | 38/38 | 0 | 41.1% | avg `0.80`, hi `0.80` | 2 | 6 | 4 | Short tunnel focus |
| `lamalha` **Creative** | Insane (5) | 203 (13.5s) | 38/38 | 0 | 36.9% | avg **`0.85`**, hi **`0.85`** | **6** | 3 | 2 | Clean `Hold Person` + `Silence` + ranged focus |
| `tent` Base | Core (3) | 622 (41.5s) | 35/35 | 5 | 0.4% | avg `0.60`, hi `0.80` | 32 | 13 | 13 | Nearly full wipe (`5` dead), `0` kites after `cut` |
| `tent` **Creative** | Core (3) | 131 (8.7s) | 35/35 | 3 | 39.2% | avg **`0.50`**, hi **`0.70`** | 23 | **13** | 7 | Venkt (`146475194`) **kited immediately after spell `cut` (`t=44`)**, then returned (`t=124`) to land `Charm Person`! |
| `tent` Base | Insane (5) | 142 (9.5s) | 35/35 | 2 | 42.9% | lo `0.60`, hi `0.80` | 11 | 11 | 6 | Solid tent barrage |
| `tent` **Creative** | Insane (5) | **54 (3.6s)** | 35/35 | 0 | 65.6% | lo **`0.65`**, hi **`0.85`** | 2 | 5 | 5 | Instant surgical archer focus downed main PC in 3.6s |

### Candid Fun & Tension Assessment

1. **What Immediately Felt Better in Real Play:**
   - **Core vs. Insane finally *feels* distinct without touching stats:** On `base`, `average`/`high` creatures rolled the exact same `0.80` top-option sharpness on Core and Insane in `drasus`. With `tacticalPacing`, Core drops cleanly to `0.50 / 0.70` while Insane sharpens to `0.85`—producing a genuine *dramatic* difference: `tent` on Insane became a razor-sharp 3.6s crossfire execution on an exposed leader, whereas Core allowed real scrappy back-and-forth (`lamalha` Core expanded from a binary 7.7s tunnel-kill into a 35.1s back-and-forth fight with weapon swaps, potion drinking, and 3 casualties!).
   - **`crisisPlanB` escape actually works cleanly under pressure:** In `tent-tact-own-c-1`, mage Venkt was interrupted (`cut` at tick 44), immediately chose `KITE` (`worth = 0.11`), disengaged cleanly, and came back online at tick 124 to cast `Charm Person` (`SPWI104`) on `*GFIGHT` instead of dying mid-argument in melee.
   - **`chokepoint` weapon pivoting feels natural in cramped rooms & doorways:** Across `drasus` and `tent`, melee/mixed actors switched weapons frequently (`arms`: 4–13 times per fight) rather than idling in doorway traffic jams.

2. **Honest Limits & What This Lab Fixture Did NOT Stress Live:**
   - **`decoySense` (`GENDER == 6` / `7` / `9`) stayed `0` in live lab logs:** The automated `tact` party uses low-level `YESLIC` (level 2) without a player priest casting `Animate Dead` (`SPPR301`), so no summoned decoys spawned on the party side (`decoy_gender6 = 0` across all 16 phases). **Verification status:** `decoySense` is verified mathematically and mechanically by [`test_creative_tactics.lua`](../../tests/unit/combat_intent/test_creative_tactics.lua) and `tools/mutation_check.py` (mutations killed), *not* yet via a summon-heavy human player duel.
   - **`woundedRally` did not trigger in short burst phases:** All 16 simple-bot fights ended on `pc-down` within 3.6s–41.5s while boss/enemy HP stayed above the `45%` threshold (`BossHP` ended between `32/38` and `90/90`). Verified via unit & mutation suites; a dedicated wounded-retreat duel vs. a kiting/healing player party remains useful when testing `BOSS-03`/`BOSS-05`.
   - **Core `best` floor tuning note:** In `lamalha-mid-own-c-1`, lowering Core `best` to `0.50` / `0.70` caused more target distribution (`8` shifts across the whole party instead of tunneling `*GFIGHT`), which paradoxically made the fight *longer and nastier for companions* (3 deaths, party at 16.3% HP) than `base`! That is actually awesome for tension—Core feels organic rather than bot-cheesy—just worth remembering when tuning early companions.

### Verification Summary

- `python -I tools/build_runtime.py --check` — exited `0` (verified `M_BGSE.lua` clean).
- `scripts/test.ps1 -Suite all` (with `BGSE_WEIDU`) — **`532 passed, 0 failed, 0 skipped`** (`lua51`, `luajit21`, installer & round-trip suites).
- `tools/mutation_check.py` across 10 mutations in `mind.lua`, `director.lua`, `choice.lua`, `defence.lua` — **`10 killed, 0 survivors`**.
- `labrunEnc.py creative-ai` (16 ABBA phases on `BGSE-Lab/eet-tour`) — exited `0`, `0` Lua/bot errors, clean uninstall & restore verified.

---

## 4. Director Sign-Off Status (Christopher, Updated 2026-12-15)

Recorded decisions for the consolidated single-owner v1.0 merge (`DIFFICULTY-01` + `MIND-01` + `REACTIVE-01`):

- `[x]` **Master Switch `CreativeTactics`**: Enabled on `[BGSE]` with every lever individually toggleable in `bgse.ini`.
- `[x]` **`decoySense`**: Decided — refine from flat level cap to **reachability/speed + immediate round harm**; distinguish `normal` vs. `clever`/`mastermind`.
- `[x]` **`allyPeel` & `woundedRally`**: **Deferred out of general AI** (`allyPeel = 0`, `woundedRally = false`) -> Roadmap for rare boss/encounter `orders.lua` exceptions only.
- `[x]` **`antiCast`**: Decided — **remove tick-0 omniscience**; use human latency (`~0.3–0.5s`), 3-tier recognition (casting / school / mastermind exact spell), and rare opportunistic triggers on free archers/mages.
- `[x]` **`chokepoint`**: Decided — keep active with `0%` for `mindless`/`dull` and **~`15–20%` cap for `low` brutes**.
- `[x]` **`crisisPlanB`**: Decided — keep bounded short step + real potion/instant-shield recovery at **max `1×` per fight** (~`25–30%` on normal smart casters; reliable on named bosses); **short corner/door LoS breaks** parked on geometry-tested Phase-2+ roadmap.
- `[x]` **`tacticalPacing`**: Decided — keep Core humanization vs. Hard/Insane sharpness with `best < 1.0` (~`0.85–0.92`) variance preserved on Insane.
