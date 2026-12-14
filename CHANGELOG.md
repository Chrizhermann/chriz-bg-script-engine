# Changelog

All notable changes to **Chriz BG Script Engine (Combat Intent)** are documented in this file.

## [0.1.0] - 2026-12-15

Initial standalone experimental playtest release for **Baldur's Gate II: Enhanced Edition / EET (`2.7.3.0`)** + **EEex (`v1.3.1`)** on top of **Sword Coast Stratagems (SCS)**.

### Added
- **Combat Intent Core & BCS→Lua Bridge (`Component 0`, `bgse/lua/M_BGSE.lua`):**
  - Live group fight director (`director.lua`), shared perception and observer-bound beliefs, and target/disable reservation leases.
  - AoE ally-safety & projectile geometry checks, four wit/difficulty pacing tiers, fighter potion timing, archer weapon switching and kiting, caster step-away, thief *Hide in Shadows* flanking, clue-based searching, non-travel door handling (`OpenDoor`, `PickLock`, `BashDoor`), and awareness of **Chriz BG Magic** rules.
  - Preparation gating (`prep.lua`), talk-on-sight pacing (`talk.lua`), lower-script duty forwarding (`lower.lua`), boss arena exit locks (`arena.lua`), and initial BG1 boss/bounty encounters (`encounters.lua`: Tarnesh, Karlat, Neira, Silke, Greywolf & Kestrel).
- **Off-Screen Fog-of-War Pre-Casting Survival AI (`[BGSE] FirstContact=1`, Challenge Mode Rule #15):**
  - Wakes unengaged enemy squads immediately onto fast initial reaction timing when struck or grazed by incoming off-screen projectiles, area clouds, webs, or unseen damage.
  - Triggers emergency defensive wards/potions, moves creatures out of hazardous cloud/web zones onto safe walkable tiles, and advances or holds cohesive cover according to creature wit without artificial player cast-range blocks.
- **Sensible Ambushes, Fog-of-War Respawns & Anti-Farming Governance (`[BGSE] Ambushes=1`, `Respawns=1`, `AntiFarming=1`, Challenge Mode Rule #11):**
  - Relocates overland travel ambushes onto walkable Fog-of-War flanking perimeters (`bgse/lib/ambush.tpa`) and spaces melee rest-interruption spawns onto a fair camp perimeter (`REST_MIN_DIST = 280`..`420`).
  - Paces Fog-of-War respawn points by party distance and area tier (`M_BGSE` `respawn.lua`) without hard-capping natural waves.
  - Enforces once-only petrification XP (`STONE_XP_GRACE_TICKS = 36` so first-time petrification pays out cleanly, then permanently zeroes `m_xpValue` / `m_nXPValue` so *Stone to Flesh* + re-petrify/kill loops yield `+0 XP`, while pre-placed statues keep first-time rewards).
  - Applies per-area rest-ambush reward attrition starting on the 6th+ rest-interruption ambush (`BGSE_RA_CNT > 5`): peaceful rests, map clears, and waves `1..5` retain 100% XP, gold, and drops; wave `6+` keeps full combat strength while awarding `0` XP, `0` gold, and `0x0A` undroppable/unstealable carried items.
- **Playtest Recorder (`Component 10`, `bgse/lua/M_BGSERC.lua`):**
  - Independent playtest telemetry recorder installable alongside or without Component `0`.
