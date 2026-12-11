# REACTIVE-01: Reactive AI, Human Pacing & Living-Leader Contract

Design specification agreed with Christopher (2026-12-04 to 2026-12-10) for Phase 2 reactive combat behavior in **Chriz BG Script Engine (BGSE)** on BG2:EE / EET `2.7.3.0`, synchronized with the 1–5 difficulty pacing and living-leader model (`DIFFICULTY-01`). Builds on the 4-tier 2e Wit model (`MIND-01`, `148d882`) and Sword Coast Stratagems (credit DavidW) / Spell Revisions (credit Demivrgvs & Gibberlings Three) compatibility rules.

---

## 1. Golden Design Rule: Fun & Tension > Bot Perfection

Frame-perfect AI breaks combat feedback in Infinity Engine games: if every pack scatters synchronously on tick 0 of a *Fireball* or sprints away the instant *Whirlwind Attack* is pressed, player spells and HLAs feel cheated rather than countered. All reactive mechanics therefore obey four hard guardrails:

1. **Human Reaction Latency (Never Tick-0):** When an incoming projectile or enemy burst buff becomes observable, the adapter records the first-seen tick and unlocks reactions only after `reactionDelay` (~`0.4–0.6s` for `mastermind`, ~`0.7–1.0s` for `clever`, never below). Short-range spells land cleanly before anyone twitches.
2. **Honest Battlefield Perception:** Creatures act only on observable cues (in-flight area trajectories, active enemy casts, visible buff states). Point-targeted area spells (*Fireball*) can be stepped out of; target-tracking projectiles cannot be outrun by walking (only shielded against or isolated away from allies).
3. **Hard Personal Cooldowns & No Swarm Synchronization:** High-impact counters (emergency disengages, teleports, reactive dodges) carry long per-creature cooldowns (`18–30s` or once per fight) so bosses feel sharp without turning battles into kiting chases.
4. **Zero Priority Ping-Pong:** External/group impulses never cancel a creature's running round or action. Only an actor's own acute survival crisis may interrupt a non-casting hold.

---

## 2. Archetype Ceilings & Decoupled Reflexes (`wit` vs. `reflex`)

Difficulty (1–5) sharpens intelligent opposition without turning mindless or animal encounters into chess bots:

- **`mindless` (`painless = true`: slimes, golems, basic skeletons/zombies):** 100% invariant across all five difficulty levels. Zero tactical awareness, never flees zones, and ignores all leader commands.
- **`feral` (wolves, bears, pack beasts) & `low` (ogres, trolls, giants):** Capped at **Core (3)** intelligence. They never gain tactical cleverness on Hard/Insane (unless given a hand-crafted boss override in `combat-intent/orders.lua`). On **Easy/Normal (1–2)** they scale *downward* via tunnel-vision commitment and `1.5–2.0s` target/position switch delays; `feral` packs also drop wounded-prey focus on Easy/Normal.
- **Decoupled `reflex` Override (`combat-intent/orders.lua`):** Reaction speed defaults from `wit` (`dull`/`normal` = no reactive projectile dodges, `clever` = limited edge reflexes, `mastermind` = sharpest human latency). An independent optional `reflex` override allows specific creature files or agile beast archetypes to react quickly to physical danger without gaining spellcasting or dispel tactics.

---

## 3. Shared Living-Leader & Chain-of-Command Contract

Group-level tactics live in `combat-intent/director.lua` and `combat-intent/calls.lua` and obey one shared gate across both Difficulty Pacing (v1.0) and Reactive AI (Phase 2):

1. **Living, Unsilenced Leader Gate:** Group directives (coordinated focus shifts, shared immunity memory, anti-AoE spacing *"Spread out!"*, and coordinated interrupt calls) operate **only** while an alive, capable (not disabled, charmed, panicked, or mazed), and **unsilenced** (`STATE_SILENCED` clear) `clever` or `mastermind` leader (or explicit `orders.leader = true`) stands within `calls.lua` earshot. *(Future optional refinement: telepathic `elder` leaders such as mind flayers may bypass `STATE_SILENCED`.)*
2. **Recipient Filter (Lore & Immersion):** `mindless` and `feral` creatures never obey tactical leader calls even when a mage stands beside them. Only command-capable subordinates (`low`/`average` and above in the same `warband`/`map` profile) act on leader calls.
3. **Chain of Command (Deputy Fallback):** When the active leader dies, is disabled, or is silenced, group coordination halts immediately for **1 round (`6s` / `90 ticks` of confusion)**. Afterward, leadership transfers automatically **only** if another eligible `clever`/`mastermind` ally or explicit `orders` deputy/sergeant is alive, capable, and unsilenced in earshot. Unled packs collapse permanently into uncoordinated individuals; elite squads recover after the 1-round shock.
4. **Visible Overhead Callouts & Shared Budget:** Leader directives display overhead via `EEex_Sprite_DisplayTextRef` / `BGSE_CALL_STRREFS` using `calls.lua`'s cooldown budget (at most ~1 tactical call every 2–3 rounds).
5. **Subordinate Action Commitment:** Leader commands (including anti-AoE spacing) **never** break a subordinate's ongoing `hold()` action. They adjust scoring and positioning only at the subordinate's next regular decision or free casting-aura pause (`M.position`).

---

## 4. Phase 2 Reactive Maneuvers & Engine Integration

### 4.1 Required Adapter Foundations (`adapters/eeex/sense.lua`, `adapters/eeex/choice.lua`)

- **Real Movement Speed (`actor.speed`):** Populate actual movement rate / haste modifiers on `frame.self` and enemies in `sense.lua` instead of falling back to the static `100` world-units/sec default in `combat-intent/zones.lua` and `combat-intent/weapons.lua`.
- **In-Flight Area Projectile Scan:** Currently `sense.zones` skips any `CProjectileArea` with `m_bReachedDestination == 0` or `m_nRepetitionCount <= 0`. Add a lightweight `areaRecall`-cached in-flight read (once per area per tick, using `.PRO` `speed` already parsed in `adapters/eeex/resources.lua`, current position, destination `m_posDest`, `m_explosionRange`, `m_sourceId`, and effect list) to compute `timeToImpact` and distinguish point-targeted vs. creature-tracking projectiles.
- **Selective Hold Wakeup:** Allow reactive-eligible actors (`mastermind`, `clever`, or explicit `reflex` overrides) to wake selectively from non-casting `hold()` states (`AttackOneRound`, `MoveToPoint`, idle `wait`) and re-queue cleanly via `adapters/eeex/hook.lua` (`release()`).

### 4.2 Maneuver Specifications

- **A. Incoming Area Projectiles (*Fireball*, *Skull Trap*, *Horrid Wilting*, In-Flight Clouds):**
  - **Protection & Immunity Pre-Filter:** Every incoming projectile first runs through `zones.hit` protection, magic-resistance, saving-throw, and elemental-resistance math (`combat-intent/zones.lua`). If blocked or harmless, the creature takes zero reactive action.
  - **Finish Winning Casts:** A caster whose current spell finishes before impact (`remainingCastTime < timeToImpact`) always finishes casting rather than dodging.
  - **Own-Cast Abort Strictly Emergency-Only:** Because started casts have already spent their memorized slot, aborting a running spell is restricted to `mastermind` (or explicit `reflex` override) when **all** of: (1) the cast cannot finish before impact, (2) expected post-ward net harm is near-lethal (e.g., `>= 65%` of current HP), (3) the projectile is point-targeted, and (4) real `speed` clears the blast radius after `reactionDelay`.
  - **Rim Dodge (Non-Casting):** `mastermind` (and `reflex` overrides) step out of point-targeted AoEs when `reactionDelay + walkOutTime < timeToImpact`; `clever` creatures only step out if actively *Hasted* and already near the outer rim.
  - **Dynamic Pre-Impact Counter & Splash Isolation:** When walking out is impossible (center-mass or target-tracking projectile), a `mastermind` or threatened `clever` actor with a free casting aura may drink an elemental/invisibility potion or cast a fast shield (*Mirror Image*, protection spell) **only if** `reactionDelay + actualActivationTime < timeToImpact` — always reading the live `.ITM`/`.SPL` speed from installed resources (never assuming `0s` potions) and passing a strict `worth - cost` threshold so scarce items/slots are never wasted on chip damage. Frontliners carrying a target-tracking AoE may step away from allied casters to avoid splashing their own backline.

- **B. Counters to Party Burst Buffs (*Whirlwind*, *Greater Whirlwind*, *Kai*, *Enrage*, *Improved Haste*):**
  - Frontline fighters and `clever` melee combatants stand and fight (never kiting away and invalidating player HLAs).
  - `clever`/`mastermind` casters prioritize counter-pressure on the buffed attacker: *Protection from Magical Weapons*, *Teleport Field*, *Slow*, *Breach*/*Dispel*, or *Maze*.
  - Only unwarded `mastermind` casters/archers may answer a fresh melee burst with a delayed disengage or *Dimension Door*/teleport (~`0.5–0.8s` reaction latency so initial swings can still connect, on a `25–30s` personal cooldown).
  - *Enrage* / *Berserker Rage* disable immunities are read immediately so casters stop wasting *Hold*/*Charm*/*Confusion* slots on raging targets.

- **C. High-Priority Cast-Interrupt Wakeup, Mage Plan B & Leader Anti-AoE Spacing:**
  - **Interrupt Wakeup:** When a party caster starts a high-impact spell (*Time Stop*, *Breach*, *Dispel/Remove Magic*, *Mass Cure*/*Raise*, or high-circle disables), free `clever`/`mastermind` archers and fast-cast mages within `M.castWindow` can wake from filler weapon/wait holds after `reactionDelay` to fire a fast interrupt if projectile travel arrives before cast completion.
  - **Hard/Insane Mage Plan B (v1.0):** On ward break (*Stoneskin* / weapon immunity stripped) or cast interruption on Hard/Insane (not Core), check ward-broken contingencies (`combat-intent/contingency.lua`) first on Insane, otherwise weigh in-place survival anchors (potion, *Mirror Image*, *Sanctuary*, teleport) when crowded vs. kiting when an exit path is open.
  - **Leader-Commanded Anti-AoE Spacing (Phase 2):** When a living, unsilenced `clever`/`mastermind` leader sees allied casters/VIPs clustered (`< ~200 px`) against an active enemy caster, the leader issues a rate-limited *„Fächert auf!“* callout via `calls.lua`, shifting subordinate `M.position` / post-round positioning weights smoothly outward without breaking running actions.

---

## 5. Single-Owner Sequential Rollout Plan

Because Difficulty Pacing (v1.0) and Reactive AI (Phase 2) modify the same core files (`combat-intent/mind.lua`, `director.lua`, `calls.lua`, `choice.lua`, `defence.lua`, `orders.lua`, `adapters/eeex/sense.lua`, `adapters/eeex/choice.lua`, and `bgse/lua/M_BGSE.lua`), implementation must remain **strictly sequential under one active code owner per phase**:

1. **Step 0 — Branch Consolidation:** Merge `claude/wizardly-proskuriakova-c85fd0` (`148d882`, 4-tier 2e Wit) with `feat/progression-library-and-audit` (`45d10c2`, silence/protection/hook fixes), then port curated levers from `feat/creative-ai-pacing` (`b08991d`) onto the 4-tier Wit base.
2. **Step 1 — Phase 1 (v1.0) under One Owner:** Implement 1–5 difficulty pacing, archetype caps (`mindless` invariant, `feral`/`low` capped at Core), consumable discipline, living-leader + deputy chain-of-command focus calls, `antiCast` interrupts, and Hard/Insane situational Mage Plan B. Verify with `scripts/test.ps1 -Suite all`, `tools/mutation_check.py`, and quiet-lab runs.
3. **Step 2 — Phase 2 (Reactive AI) on Clean v1.0 Base:** Layer real `actor.speed`, in-flight `CProjectileArea` sensing, decoupled `reflex` overrides, emergency-gated projectile counters/dodges, *Whirlwind*/*Kai* counters, and leader-commanded anti-AoE spacing behind `[BGSE]` toggles, then verify in unit, mutation, and quiet-lab suites.
