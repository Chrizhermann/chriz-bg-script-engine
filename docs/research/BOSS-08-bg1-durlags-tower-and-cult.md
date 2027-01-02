# BOSS-08 — BG1 Durlag's Tower & Ulgoth's Beard Cult (`#50–#55B` Finalized; `#55C–#56` Pending)

**Design notes logged with Christopher, 2027-01-02.**

All encounter designs in this dossier target **BG2:EE / EET `2.7.3.0`** with **Chriz BG Magic** (`docs/components.md`) and **Chriz BG Kits**, calibrated for **Insane without Double Damage** (rolled/average HP above level 1, zero vanilla offensive wands on designed enemies, zero `MAGE06` unlootable permanent-*Haste* rings). All in-game text, dialogue additions, barks, and item/spell names are strictly in **English**.

See [ENCOUNTERS](../ENCOUNTERS.md), [FIGHTS-01](FIGHTS-01-bg1-fight-list.md), [BOSS-07](BOSS-07-bg1-ulcaster-and-firewine.md), [DIFFICULTY-01](DIFFICULTY-01-difficulty-pacing-and-leaders.md), and [MIND-01](MIND-01-wit-and-difficulty.md).

---

## Finalized Durlag's Tower & Cult Ambush Designs (`#50–#55B`)

### #50 `BG0511` — The Four Warders (`LOVEM`, `PRIDEM`, `AVARICEM`, `FEARM`)
- **Mandatory 4-Warder simultaneous fight:** Fix SCS's `IgnoreBlock(EnhancedEdition)` convergence gap so all four Warders share pack awareness across the entire Winepress Rotunda from second 1 (`LoveFight = 1`) and never idle out of LOS behind the central pillar. Add spectral *Web / Entangle / Grease* immunity alongside their existing *Cloudkill* and *Hold/Stun* immunities so half the pack cannot be parked off-screen.
- **Clean, finite 4-Sins roles (replacing infinite `12s`/`18s` free `ApplySpell`/`ReallyForceSpell` loops):**
  - ***Pride* (`PRIDEM`, Fighter/Cleric `12/12`, `100 HP`, `STR 19`, `DEX 19`, equipped `PLAT01 + SHLD15A` = effective `AC -3`):** Under **Chriz BG Magic** transformation exclusivity (*Champion's Strength*, *Divine Power*, and *Righteous Magic* overwrite one another, and *Champion's Strength* would drop `STR` down to `18/00` and strip *DUHM*), cast ***Righteous Magic* + *Draw Upon Divine Might* (`DUHM`)** (`1–2` dispellable cycles rather than infinite `18s` loops) to preserve his iconic `STR-25` maxed-axe punch legally.
  - ***Avarice* (`AVARICEM`, Thief `12`, `90 HP`):** `1–2×` *Cloudkill* into the brawl (all four Warders immune) + `2–3` finite *Improved Invisibility* charges to backstab casters forced out of the cloud.
  - ***Love* (`LOVEM`, `120 HP`):** Opening *Globe of Invulnerability* + *Physical Mirror* (finite recast budget) + cooldown-gated *Dire Charm* and *Slow* against strong frontliners.
  - ***Fear* (`FEARM`, Revenant `15`, `59 HP`, `THAC0 4`, `3 HP/s` regen):** Chases weakened or fleeing backline targets on the cloud perimeter.
- ***"Sin Echo"* on Warder death:** Whenever a Warder falls, an echoing toll sounds and surviving Warders gain a brief vengeance surge (`+2` hit/damage) and re-converge.

### #51 `BG0513` — The Three Ashirukuru (`ASHIRU`, Fighter/Thief `8/8` Spectres, Durlag L3 Hedge Maze)
- **Clean-up & HP calibration:** Strip the `12` dead uncastable Priest/Wizard spells left over in `ASHIRU.CRE` and raise HP from `30` to **`45–50 HP`** (calibrated for `3×` backstabs without Double Damage).
- **AI:** Run clean BGSE *Re-Stealth / Backstab* stalker AI (`MAGE01` *Invisibility* `1 turn` in Chriz BG Magic).

### #52 `BG0509 / BG0512` — Elemental Trial Chambers & Upper-Tower Ghosts
- General BGSE engine carries the four Elemental chambers (*Air Aspect, Phoenix Guards, Fission Slime, Kaldran*) and upper-tower ghosts (*Kirinhale, Kiel/Islanne Doppelgangers*).
- Preserve the `BG0512` *Islanne/Fuernebol* opening *Cloudkill / Stinking Cloud* cutscene hang fix.

### #53 `BG0506` — The Chessboard (*King, Queen, 2 Bishops, 2 Knights, 2 Rooks, 8 Pawns*) — Phase-1 De-Gimmick Pass
- **Disable the `40` unexplained `TRPBLACK` / `TRPWHITE` wrong-step *Lightning Bolt* floor triggers** (zero in-game rule hints in `DURLAGT.DLG`, broken in real-time pathfinding). **Keep** the readable back-rank *Pawn Promotion* line (`TRPPAWN` -> *Queen*).
- **Real `~15s` preparation warning:** Wire an actual `~15s` delay/warning after clearing the 4th Elemental Trial (replacing SCS's uncalled orphan `chessdelay.baf`) so the party is never cold-teleported with zero notice.
- **Clean tactical army AI:** Strip fake `MAGE06` Cheat-Haste rings from *Knights* and *Rooks* (*Queen* Mage `8` / *King* Fighter/Mage `9/9` cast real dispellable *Haste* + *Hard/Insane* *Dispelling Screen*). Remove `DW#MOVE0` root from *King* so he repositions on his back half and casts actively. Coordinate *Rooks/Knights/Bishops* against vulnerable targets instead of blind `MoveToObject(Player1)`.
- *(Full custom Chessboard redesign parked for Phase 2.)*

### #54 `BG0516` — The Demon Knight (`DEATHK`, Level `18`, `85% MR`, `10%` Phys Res, `SW2H05` `+5` at `4.5` APR, effective `THAC0 -5`)
- **Name & calibration strictly below Sarevok:** Keep canonical TotSC display name **`Demon Knight`** in Phase 1 (matching Hurgan, Ike, Dalton, and journal entries; custom title optional in Phase 2). Raise effective AC modestly from **`AC -2` to `AC -4`** (`SHLD06A` remains inactive loot only) and HP from **`150` to `180 HP`**. Leave APR, weapon, and THAC0 untouched — strictly below Sarevok (`250 HP` + Blood-Bond DR).
- **Pulsed *Unholy Stride* + `16s` *Teleport Without Error*:** Instead of passive permanent speed or an immersion-breaking mortal potion, he pulses an active dread-stride surge (**`2` rounds at `+5/+6` movement speed followed by a `1`-round cooldown window** so skilled players can read and kite the off-beat), paired with *Web / Grease / Entangle* immunity and his existing **`16s`** *Teleport Without Error* (`SPIN159`) gap-closer.
- **Replace `3×` back-to-back `20d6` Fireball roulette with `1×` *Hellfire Blast* + active *Power Words*:** Replace `3× SPIN701` (`20d6` pure fire) sitting above his other spells with **`1×` *Hellfire Blast*** (`8d6` Fire + `6d6` unholy Magic damage, Save vs. Breath for half) so he actively weaves ***Remove Magic***, ***Symbol: Fear***, ***Power Word: Blind***, and ***Power Word: Stun*** between greatsword swings.
- **Phase-1 *Mirror of Opposition* & anti-cheese locks:** Keep the intended two-way choice (straight duel vs. shattering `Mirror` to spawn `GOODDEAT` + **un-prebuffed** party mirror-clones running smart class-appropriate BGSE AI without transition hangs). **Arena-lock `Door0514`** (stairs to `BG0514`) during combat and switch to active pursuit on any Fog-of-War damage/summon.

### #55A `BG1000` — Ulgoth's Beard Return Ambush (*Soultaker* Theft at Village Edge `[2800.925]`)
- **Preserve two-Enforcer setup:** `CULT3` (*Cult Enforcer* #1) confronts the unbuffed arriving party, steals `DAGG10` (*Soultaker Dagger*), spawns the `7`-member ambush squad, and teleports away (`DRYAD_TELEPORT`).
- **Calibrated, aggressive `7`-member ambush squad:**
  - **Dedicated Ambush Enforcer (`CBCULTA1`, Fighter/Mage `8/8` — separate from `BG1003` upstairs `CULTT1`):** Arrives visibly with no fake `MAGE06` Cheat-Haste ring and no `WAND06` Frost wand (uses real castable *Haste* / droppable potion).
  - **`2×` *Cult Assassins* (`CULTT3`, Fighter/Thief `8/8`):** Both assassins and their full kit remain intact (without Double Damage backstabs are dangerous without guaranteed chunking), **except only `1` starts hidden in stealth** while the second arrives visibly.
  - **`2×` *Cult Archers* (`CULTT4`, Fighter `8`, `BOW03` + `5× AROW05` *Arrows of Biting*) & `2×` *Cult Guards* (`CULTT2`, Fighter `8`):** Kept intact as-is.
- **Aggressive anti-invisibility & escape lock:** Bar all `BG1000` village building doors and block world-map edge travel until the ambush squad falls. Give the `8/8` Fighter/Mage **top-priority reactive anti-invisibility** (`2× Detect Invisibility` + `1× Glitterdust`) plus active squad pursuit so drinking *Invisibility* buys at most one beat of repositioning, never a free skip.

### #55B `BG1000` — Cult Guards Outside the Cult Building (`CULT1` + `5× CULTT2` + `2× CULTT4`)
- Kept **as-is** as a fair street-level breather fight driven by BGSE's general fighter/archer AI.

---

## Pending Final Discussion (`#55C–#56`)
- **`#55C BG1003`** — Cult House Upper Floor (`CULT2`, `CULTT1`, `2× CULTT3`, `2× CULTT2`, `1× CULTT4`) — *under discussion next*.
- **`#56 BG1002`** — Ritual Basement: *Aec'Letec* (`TANAR`) & *Tracea Carol* (`TRACEA`) + `6×` Ritual Cultists (`CULTD1..6`) — *under discussion after `#55C`*.

---

## Credits & Attribution
- Encounter baselines, placement, and historical comparisons inspect **Sword Coast Stratagems (SCS)** by **DavidW** and **Chriz BG Magic** rules; all runtime behavior and WeiDU overrides remain clean-room implementations.
