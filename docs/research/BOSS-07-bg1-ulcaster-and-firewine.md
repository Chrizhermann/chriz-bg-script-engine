# BOSS-07 — BG1 Ulcaster & Firewine Encounters (`#46–#49`)

**Design notes finalized with Christopher, 2026-12-28.**

All encounter designs in this dossier target **BG2:EE / EET `2.7.3.0`** with **Chriz BG Magic** (`docs/components.md`) and **Chriz BG Kits**, calibrated for **Insane without Double Damage** (rolled/average HP above level 1, zero vanilla offensive wands on designed enemies, zero `MAGE06` unlootable permanent-*Haste* rings). All in-game text, dialogue additions, barks, and item/spell names are strictly in **English**.

See [ENCOUNTERS](../ENCOUNTERS.md), [FIGHTS-01](FIGHTS-01-bg1-fight-list.md), [BOSS-06](BOSS-06-bg1-wilderness-encounters.md), [DIFFICULTY-01](DIFFICULTY-01-difficulty-pacing-and-leaders.md), and [MIND-01](MIND-01-wit-and-difficulty.md).

---

## Finalized Ulcaster & Firewine Encounter Designs (`#46–#49`)

### #46 `BG3900` — Icharyd (`ICHARY`, Myrkul Skeleton Warrior, `80 HP`, `90% MR`, `3` APR, *Flail +1*)
- **Strip artificial SCS cheats:** Remove SCS's immersion-breaking midnight weather flip (`Weather(STORM)`), free `RESTORE_FULL_HEALTH`, and infinite uninterruptible `6s` `ReallyForceSpellRes("dw#ichar")` *Call Lightning* loop.
- **Honest undead guardian:** Preserve his `80 HP`, `90% MR`, `3` APR, *Flail +1*, and standard Skeleton Warrior undead immunities. Grant **at most a single `50% HP` Myrkul surge** (*Draw Upon Holy Might* + *Cloak of Fear* or *Unholy Blight*) so he remains menacing without uninterruptible spam.
- **Phase-2 content backlog:** Currently grants XP only with zero loot — consider adding a small Myrkul-themed unique drop during the Phase-2 item/encounter pass.

### #47 `BG3901` — Ulcaster School Sealed Vault (`Ort A`: Central-South Corpse-Pile Chamber, `(1386, 1135)`)
- **Lore (*Volo's Guide to the Sword Coast*):** Ulcaster's conjurers recklessly opened planar gates in the lower vaults and imprisoned planar/monstrous specimens before Calishite mages destroyed the school. Surviving defenders sealed the breached summoning chamber behind **iron grates (`Gitter`)** — explaining why *Ulcaster's Dusty History Book* (`ulbook54`), the Item Randomizer drop, and both trapped entities remain untouched two centuries later.
- **Physical iron grates on both narrow archways (`West (1216, 1164)` & `South-East (1424, 1260)`):**
  - Place **two real locked iron grates** into `BG3901.ARE` / `BG3901.WED` (either matching iron-grate `.TIS`/PVRZ replacement tiles or `.ARE` doors paired with animated `.BAM` portcullis overlays).
  - **Lock difficulty `~35`**, pickable from either side; keep **bashable / *Knock*-able fallback** open so thief-less runs are never softlocked out of *Ulcaster's Dusty History Book* or Item Randomizer loot.
  - Set the engine-native **`See-through` (`Sight Not Impeded`, `BIT8`)** door flag so players can peer through the iron bars into the chamber.
  - **Anti-cheese gating:** Occupants remain dormant, inactive, and warded until **either** grate is opened — preventing both early enemy aggro and player AoE/spell cheese through the closed bars.
- **Atmospheric approach flavor:** Proximity trigger (`~450 px` radius around the chamber) plays a deep muffled growl and infernal rasp with a crisp log line:
  - *"From behind the rusted iron bars echoes a low, starving snarl — and a rasping infernal whisper..."*
- **Original clean-room boss duo (replaces SCS's `Wolf of Ulcaster` repeating fear/ghoul loop):**
  - ***Bound Lesser Fiend* (Homebrew Fighter/Mage Hybrid ~Level `6/6`, EET `0x7F58 ABISHAI_BLACK` or `0x7F5A ABISHAI_RED` sprite):** **Zero prebuffs**, compact fixed spellbook (`1× Remove Magic`, `1× Horror`, `1× Slow`, plus a **one-time** corpse-raising invocation waking `4` *Ghouls* from the `Pile of Bodies`), and moderate melee pressure — dangerous early-to-mid game without feeling unfair.
  - ***Starved Vampiric Wolf* (clean-room `CBULCWLF` replacing `dw#ulcwo`):** High-mobility `+1`-weapon harasser flanking around the corpse pile alongside the `4` raised *Ghouls* (no infinite fear-aura pulse or endless ghoul-respawn loop).

### #48 `BG5201` — Lendarn (`LENDAR`, Invoker `7`)
- **Corridor-line Invoker:** Build his offensive kit around Firewine's narrow stone hallways — *Lightning Bolt* (Save vs. Breath in Chriz BG Magic), *Agannazar's Scorcher*, and *Lance of Disruption* / *Melf's Acid Arrow* — plus Per-Run Partial Spellbook Randomizer slots for non-core picks.

### #49 `BG5201` — Firewine Ogre Mage (`OGREMA02`) & `3` Ogrillons (Gullykin Secret Tunnel)
- **Promotion & identity:** Upgrade from a mute Level-5 clone to a **Level `7–8` Oni invasion commander** positioned outside traitor Halfling Jenkal's secret passage into Gullykin, coordinating with his `3` Ogrillons and opening with an English battle bark:
  - *"Seal the tunnel to Gullykin — leave no witnesses!"*
- **Phase-2 Firewine Dungeon backlog (parked until after the full BG1/SoD/BG2/ToB playable pass):**
  - Full Firewine pacing pass: optional rear-kobold ambush trigger during the tunnel boss fight, *Volo's Guide* Wild-Magic elven cellar lore hooks, and balanced kobold-respawn pacing (challenging without tedious infinite Fog-of-War respawn spam).

---

## Credits & Attribution
- Encounter baselines, placement, and historical comparisons inspect **Sword Coast Stratagems (SCS)** by **DavidW** and **Chriz BG Magic** rules; all runtime behavior, custom grates, and WeiDU overrides remain clean-room implementations.
