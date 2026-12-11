# DIFFICULTY-01: 1–5 Difficulty Pacing, Archetype Ceilings & Living-Leader System

Design specification agreed with Christopher (2026-12-04 to 2026-12-12) for the five-tier difficulty system in **Chriz BG Script Engine (BGSE)** on BG2:EE / EET `2.7.3.0`. Synchronized with the 4-tier AD&D 2e Wit model ([MIND-01](MIND-01-wit-and-difficulty.md), `148d882`) and Phase 2 reactive combat rules ([REACTIVE-01](REACTIVE-01-reactive-ai-and-leader-calls.md)). Built on Sword Coast Stratagems (credit DavidW) and compatible with Spell Revisions (credit Demivrgvs & Gibberlings Three).

---

## 1. Core Philosophy: Systemic Feel Without Stat Inflation or Bot Perfection

1. **No Artificial Double Damage:** Intended play runs without the Infinity Engine's artificial damage multipliers (hit points rolled above level 1; average in automated labs). Because the bare engine changes almost nothing between Core (3), Hard (4), and Insane (5) once double damage is disabled, BGSE differentiates all five settings (**Easy 1, Normal 2, Core 3, Hard 4, Insane 5**) through systemic engine levers plus lightweight `combat-intent/orders.lua` hooks — never through five hand-written scripts per creature or blanket stat/immunity cheats.
2. **Immersion & Fun Over "Balls-Grinding" Difficulty:** Higher difficulties make *intelligent* opposition dangerous and coordinated, never gamey or frame-perfect. Even on Insane, fights must stay readable and enjoyable; boss tension (e.g., Sarevok, Ramazith, Irenicus) comes from encounter design paired with intelligent leadership, not from turning every creature on the map into an omniscient chess engine.
3. **Zero Priority Ping-Pong:** External or group directives never abort a creature's running round or queued action. Every actor commits to its chosen round; tactical signals shift weights only at the next regular decision or free casting-aura pause.

---

## 2. Archetype Ceilings & Downward Scaling ("Dumb Stays Dumb")

Difficulty shifts tactical sharpness strictly within a creature's biological and lore ceiling (`combat-intent/mind.lua`):

- **`mindless` (`painless = true`: slimes/oozes, golems, animated weapons, shriekers, basic skeletons and zombies):** **100% invariant across all five difficulty levels (1–5).** Zero tactics, zero pain-driven zone escape, and zero obedience to leader calls — they strike the nearest target unconditionally on Easy and Insane alike.
- **`feral` (wolves, worgs, bears, pack beasts) & `low` (ogres, trolls, ettins, giants, brutes):** **Hard-capped at Core (3).** They never become tactically smarter on Hard (4) or Insane (5), except where an explicit encounter override in `combat-intent/orders.lua` designates a unique creature (such as an ogre mage, shaman, or named pack alpha).
- **Downward Scaling on Easy (1) & Normal (2) — "Brain-Lag" & Tunnel Vision:** Lower difficulties never strip enemies of their signature spells/abilities or freeze them idle mid-swing. Instead, Easy and Normal introduce human/animal **perception & switch latency** plus **target commitment**:
  - *Perception & Retarget Latency:* Newly spotted threats, vanished targets, or started enemy casts are evaluated after a natural reaction pause (`~1.5–2.5s` on Easy, `~1.0s` on Normal) rather than tick 0.
  - *Tunnel Vision (Target Commitment):* Engaged fighters, archers, and brutes stay committed to their current frontline target for `1–2` rounds before reconsidering softer backline targets, letting party tanks genuinely hold aggro.
  - *Archetype Softening:* On Easy/Normal, `feral` beasts drop coordinated wounded-prey pack focus (`killBonus` boost suppressed so wolves bite the nearest defender individually), and `low` brutes linger longer in damaging clouds before pain drives them out.

---

## 3. Five-Tier Systemic Matrix (Easy 1 → Insane 5)

| Dimension | Easy (1) | Normal (2) | Core (3) | Hard (4) | Insane (5) |
| --- | --- | --- | --- | --- | --- |
| **Mindless (`mindless`)** | Unchanged | Unchanged | Unchanged | Unchanged | Unchanged |
| **Beasts & Brutes (`feral`, `low`)** | Strong tunnel vision, `~2s` switch lag, no pack wounded-focus | Mild tunnel vision, `~1s` switch lag, reduced pack focus | Natural ceiling (pack blood-scent for `feral`; pain-driven zone exit for `low`) | Capped at Core (unless boss override) | Capped at Core (unless boss override) |
| **Focus-Fire & Dogpile Cap** | Overload penalty past `1–2` attackers on one victim; no leader focus calls | Overload penalty past `2–3` attackers; damped group focus | Baseline group focus | Sharp living-leader focus calls + decoy-summon filtering | Peak living-leader focus calls + immediate focus on exposed/stripped casters |
| **Option Sharpness & Interrupts** | Wide near-best spread (`band`), `~1.5–2.5s` reaction lag, rare interrupts | Moderate spread, `~1.0s` reaction lag, occasional interrupts | Competent individuals with natural human straying | Sharp `best` selection & decisive `antiCast` interrupts (`clever`+) | Peak `best` (`< 1.0`, never robotic) & high-priority `antiCast` (`clever`+) |
| **Prebuffs & Contingencies** | Long `1` / Short `0`; no rest buffs or contingencies | Long `2` / Short `1`; rest buffs, Contingency & Minor Sequencer | Long `4` / Short `3`; Chain Contingency & Sequencer/Trigger | Long `6` / Short `5`; offensive Chain Contingencies + `From=4` encounter openers | Long `8` / Short `7`; **ward-broken Contingency trigger** + `From=5` boss hooks |
| **Situational Mage "Plan B"** | Off | Off | Off (standard `redefend` timer) | Active on ward break or cast interruption (`clever`+) | Active + paired with ward-broken Contingency refill (`clever`+) |
| **Consumable & Ammo Discipline** | Hesitant/late buff & heal potions; rare special ammo | Delayed offensive potions | Baseline potion & item pacing | Early buff/invisibility potions & special arrows | Early consumables + high-slot conservation vs. disposable summons |
| **Calls for Help (`calls.lua`)** | Smallest earshot, `0` hops | Reduced earshot, `0` hops | Baseline earshot, `0` hops | Extended earshot, `1` warband hop | Full earshot, `1` warband hop (never whole-map chain pulls) |

---

## 4. Living-Leader Contract & Deputy Chain of Command

Synchronized 1:1 with [REACTIVE-01](REACTIVE-01-reactive-ai-and-leader-calls.md) across `combat-intent/director.lua` and `combat-intent/calls.lua`:

1. **Living, Unsilenced Leader Gate:** Coordinated group directives (focus-target broadcasts, and in Phase 2 shared immunity memory and *"Spread out!"* spacing) operate **only** while an alive, capable (not disabled, charmed, panicked, or mazed), and **unsilenced** (`STATE_SILENCED` clear) `clever` or `mastermind` leader (or explicit `orders.leader = true`) stands within `calls.lua` earshot.
2. **Recipient Filter:** `mindless` and `feral` creatures ignore tactical leader orders even when an allied mage stands beside them. Only command-capable subordinates (`low`/`average` and above in the same `warband`/`map` group, such as bandits, guards, or hobgoblins) act on leader calls.
3. **Chain of Command (1-Round Confusion & Deputy Handoff):** Eliminating, disabling, or silencing the active leader immediately suspends group coordination for **1 full round (`6s` / `90 ticks` of confusion)**. Afterward, leadership resumes automatically **only** if another eligible `clever`/`mastermind` ally or an `orders`-designated deputy/sergeant is alive, capable, and unsilenced within earshot. Ordinary single-boss bandit packs collapse permanently into uncoordinated individuals when their leader falls; elite squads (e.g., Drasus with Kysus/Rezdan, Iron Throne, Sarevok's inner circle) recover under their surviving second-in-command.
4. **Visible Overhead Callouts & Shared Cooldown Budget:** Tactical leader orders appear overhead (`EEex_Sprite_DisplayTextRef` / `BGSE_CALL_STRREFS`) sharing `calls.lua`'s rate-limit budget (at most ~1 tactical callout every 2–3 rounds).
5. **Non-Disruptive Subordinate Execution:** Leader directives never cancel running `hold()` actions; they adjust target/option scores only on the subordinate's next regular round decision or free aura-pause positioning.

---

## 5. Situational Mage "Plan B" on Hard & Insane (No Blind Fleeing)

Active strictly from **Hard (4) and Insane (5)** upward for `clever` and `mastermind` casters (kept off on Core 3):

- **Step 1 — Ward-Broken Contingency Check (Insane):** When an intelligent wizard loses *Stoneskin* or weapon immunity while enemies threaten, any prepared ward-broken emergency Contingency (`combat-intent/contingency.lua`) evaluates first (`0.00s` while alive).
- **Step 2 — Geometry-Aware Crisis Choice (Hard & Insane):** When no contingency refills the ward — or right after the caster's spell is interrupted (`cut`) — BGSE opens a short crisis window (~1 round / `6s`) without issuing a rigid flee order (which gets cornered mages cut down by free melee attacks). Instead, emergency self-preservation bypasses the normal `redefend` pause and expected-value scoring picks what actually works in the caster's local situation:
  1. *Boxed in / melee attackers adjacent:* Walking away scores poorly against incoming melee swings → the caster stands firm and fires an immediate **in-place survival anchor** (invisibility or healing potion, *Mirror Image*, *Sanctuary*, *Protection from Magical Weapons*, or *Dimension Door*/teleport).
  2. *Open escape lane / distance buys a safe recast:* Kiting beats standing in reach → the caster takes a short disengage step out of melee threat before re-warding or resuming offense.
  3. *Neither anchor nor open lane available:* The caster commits to its fastest high-value disable or attack rather than pacing in circles.

---

## 6. Phase Cut (v1.0 vs. Phase 2), Single-Owner Rollout & Verification Mandate

### 6.1 Scope Split

- **Phase 1 (v1.0):**
  - 1–5 difficulty pacing curves and hard archetype caps (`mindless` invariant; `feral`/`low` capped at Core; Easy/Normal perception lag, tunnel-vision commitment, and dogpile overload penalties).
  - Difficulty-scaled consumable and special-ammo discipline (hesitant on Easy/Normal, proactive on Hard/Insane) plus `decoySense` summon-screen filtering for `clever`+ actors.
  - Living, unsilenced leader gate + 1-round (`90 ticks`) confusion + automatic deputy chain of command for visible focus-target calls.
  - Non-`dull` `antiCast` spell-interruption scaling and Hard/Insane situational Mage "Plan B" (including Insane ward-broken Contingencies).
- **Phase 2 (Post-v1.0, behind `[BGSE]` toggles, per [REACTIVE-01](REACTIVE-01-reactive-ai-and-leader-calls.md)):**
  - Leader-commanded *"Spread out!"* anti-AoE spacing, leader-shared immunity memory, coordinated setup→payoff spell combos (*Malison*/*Doom*/*Breach* follow-ups), active frontline bodyguard peeling, and consumable ally triage.
  - Live `actor.speed` & in-flight `CProjectileArea` sensing, decoupled `reflex` overrides, rim AoE dodges, live `.ITM`/`.SPL`-timed pre-impact shields, and *Whirlwind*/*Kai* burst counters.

### 6.2 Single-Owner Code Coordination

Because Difficulty Pacing (v1.0), Reactive AI (Phase 2), and parallel combat branches share core runtime files (`combat-intent/mind.lua`, `director.lua`, `calls.lua`, `choice.lua`, `defence.lua`, `contingency.lua`, `orders.lua`, `adapters/eeex/choice.lua`, and `bgse/lua/M_BGSE.lua`), code changes run strictly sequentially under one active owner after consolidating `claude/wizardly-proskuriakova-c85fd0` (`148d882`), `feat/progression-library-and-audit` (`45d10c2`), curated levers from `feat/creative-ai-pacing` (`b08991d`), and active first-contact/encounter work.

### 6.3 Multi-Stage Lab & Playtest Verification Mandate (Christopher, 2026-12-12)

Every piece of v1.0 and Phase 2 must clear three testing layers before tuning is considered final:

1. **Host Logic, Installer & Mutation Gates:** Full suite (`powershell -NoProfile -File scripts/test.ps1 -Suite all`) and `tools/mutation_check.py` (zero survivors) covering archetype ceilings across 1–5, Easy/Normal retarget commitment and focus caps, 90-tick leader-loss shock + deputy takeover, silence blocking leader calls, and crowded vs. open Mage Plan B selection.
2. **Diverse Multi-Scenario In-Game Quiet-Lab Matrix:** Batched live runs through `lab_quiet_run.py` and `bg_lab_slots.py` in disposable labs across all five difficulty settings and varied combat topologies — mindless oozes/golems/undead, wolf packs, ogre/troll brutes, single-boss bandit camps, multi-caster elite squads (Drasus gate, Iron Throne, Sarevok), cramped indoor chokepoints, and open wilderness maps — auditing decision logs for zero priority ping-pong, clean action commitment, and a distinct feel on each tier.
3. **Full Area/Encounter Coverage, Personal Playtesting & Community Playtesting:** Once BGSE's parallel area and encounter design pass covers all fights, validate pacing and fun first in Christopher's own playtests and then through community playtest feedback (using the optional playtest recorder `REC-01` where helpful), iterating tuning knobs from real player runs.
