-- EEex side of the engine's own choice (step 3, second and third slices). When a hooked mage's or
-- priest's script asks the gate, this reads what the creature perceives (sense.lua, with the
-- details SCS's scripts read), what it has ready (creature.lua, classified by
-- combat-intent/spells.lua), the engine's answers to those spells' own SPLPROT checks for each
-- enemy (sense.splprot) and the director's plan, and asks combat-intent/choice.lua what to do. A
-- chosen attack becomes the gate's decision: a normal SpellRES or SpellPointRES, which walks into
-- range first when it is aimed beyond it (R3) and is held that much longer. Right before the
-- response is queued the target is checked again and named through EEex's EEex_Target object,
-- which reads the caster's own table, so no other creature's choice can change it. A cast that
-- never starts is given up; one that ends with no effect on its target is remembered as a miss,
-- judged only once the target could react (not while another creature's Time Stop freezes it).
-- One whose casting broke off before its casting time, counted from when the casting began after
-- any walk (the casting aura starting again), says nothing.
-- An error or a switch leaves the round to the creature's script. Session-local; a load forgets
-- it all.
--
-- The round (Christopher, 2026-10-25: "wir müssen SCS nichts überlassen"; what is quick does not
-- take the round): the engine takes every round of a creature it drives, also between two of its
-- own actions, and decides again as soon as one is over. While the casting aura runs it attacks
-- with its weapon or waits (combat-intent/choice.lua); a wait is held and decided again when it
-- is over, or waitTicks after it began. Its holds of a swing count the engine's own round
-- (roundTicks). SCS's round timer stays the round's marker for SCS's own blocks above the hook
-- (its specials and other copies wait for it): when the hook's response runs, a decision's or a
-- hold's, and the timer has run out, the engine sets it for a round, so those blocks get one pass
-- a round as in SCS's own order; a cast or drink of the engine's stretches it to cover its casting.
-- It declines while the creature casts what the engine did not queue (a copy's special), which only
-- that cast's own block may keep going, and when it sees no enemy.
-- A hold's response runs only once the action it held is gone (kernel/hook.lua): a block of SCS's
-- above the hook fired (a call for help, a timer, each with Continue()), the game counted the hook
-- as another block, or the action ended early. The engine then ends its record of that action (a
-- 'cut' row) and decides again at once (lab batch J: such holds left its fighters standing for the
-- rest of the round, a median 32 ticks each time). A wait, a look around and a thief's stealth mode
-- are idle holds: there the creature stands still on purpose.
--
-- Since the third slice the choice weighs the caster's protections and buffs against its attacks
-- (combat-intent/defence.lua): the frame then also carries what protects each friend now and the
-- weapons around (sense.defend). A defence is cast on the caster (SpellRES at Myself), at a point
-- or at an ally the profile names. A defence the creature starts, the engine's or its script's,
-- starts the pause before the next one, as SCS's redefend timer does; a finished one is judged
-- by whether its friends carry its effects.
--
-- Openers (D2a): the choice also learns who holds a running Time Stop and the seconds left, and
-- whether the caster's Improved Alacrity runs. In the caster's own stop it learns what the
-- casts it started in the stop will do when time resumes (their kind, targets and expected
-- damage); the list is dropped when the stop ends.
--
-- Releases (D2b): a sequencer or trigger goes off with ForceSpellRES (at a point
-- ForceSpellPointRES), as SCS's own releases do: SpellRES would walk to the wrong range SCS
-- writes into it (batch G3).
--
-- Touch charges (D2c): a touch spell is cast like a defence, on the caster. The charge it puts in
-- the magic weapon slot is found by the item there, read as the touch weapon of a spell the
-- caster has memorized (at its level) or else as the item itself, and goes to the choice with
-- the caster's THAC0. A strike is AttackOneRound at EEex_Target; the creature is held while it
-- swings, or for a round from the strike, so SCS's own touch block does not take the charge
-- elsewhere. Once the charge is gone the strike is judged: did its target lose hit points,
-- become disabled or carry an effect of the strike. A charge spent without effect is a miss of its
-- touch spell on that enemy, as a cast that left its target untouched is.
--
-- Weapon attacks (D2c): the choice also gets the weapon in the caster's hand (sense.attack, with
-- what its hit casts or applies, classified), its attacks a round and whether the magic weapon
-- slot is taken. A weapon attack is AttackOneRound at EEex_Target, like a strike; the creature is
-- held while its target lives and it attacks, or for a round from the attack, and then whether
-- its target lost hit points is recorded. AttackOneRound walks to a target out of reach first, as
-- the game's attack actions do, and the walk counts toward its round (lab step W), so a creature
-- that chases (F1d) needs no move of its own; the choice row logs the seconds of the walk. A melee
-- target that runs off, further than when the attack began and than a weapon's reach once that walk
-- is over (M.outrun), ends the attack, and the engine decides again: the game's attack would follow
-- it for the rest of its two rounds (lab batch E8 v1, a mage after a panicking hero). So does one
-- that stands still beyond reach of its target (M.stuck: others block every way), and the creature
-- leaves that target out of its melee choices for a while (lab batch E8 v3, Karlat boxed in). Once its
-- target died the engine decides again at once, and its new decision, or a wait, replaces the
-- attack still running (adapters/eeex/hook.lua): the game's attack can go on at a dead target, once
-- in lab batch I for a minute. A spell that conjures a weapon is cast on the caster.
--
-- Healing and curing (D3a, D3b): a heal or cure is cast on the caster, at an ally (sanctuary does
-- not keep it out) or at a point; a potion is drunk with UseItem. Like a disable, it claims the
-- allies it helps in the group as soon as it is chosen, so that another member leaves them to it.
-- Once it ends it is judged by whether a friend it was for gained hit points or lost a disabling
-- condition.
--
-- Summons (D3c): the choice also gets each creature the caster's ready summoning spells name, as
-- combat-intent/summons.lua profiles it from its CRE file, the weapon in its first weapon slot and
-- the ammunition in its first filled quiver slot (read once per creature). A summons is cast at a
-- point, on the caster or at an enemy; once it ends it is judged by whether allies the caster did
-- not see before now stand in its view: creatures of the files the spell names, or, for a spell that
-- also brings creatures from monster tables, summoned creatures (GENDER.IDS).
--
-- Protection removal (D3d): when a ready spell removes something from enemies, the choice also gets
-- each enemy's active effects (sense.wards), each classified on its own and cached by its fields. A
-- removal is cast at an enemy, a point or on the caster; once it ends it is judged by whether an
-- enemy it was for lost effects, skins, images or its invisibility, or is gone. A dispel that rolls
-- teaches the group (combat-intent/removal.lua, M.learn): for each enemy it was for, how many of each
-- spell's effects a dispel can take stayed and went, kept by object id for this session only
-- (dispels; a load forgets them), and the choice weighs later dispels at that enemy with it.
--
-- Danger zones (D3e): the choice also gets the zones in the caster's area (sense.zones, read once a
-- tick for each area), each classified once by what one explosion delivers, with who cast it and
-- its own saves, resistances, protections and SPLPROT marks for those spells, and whether it is
-- webbed or entangled. A way out is MoveToPoint to the nearest open spot (EEex's search map) that
-- still lies outside the zones it leaves; the engine decides again once the creature is out; it is
-- held while it walks, and judged by whether it got out. While it waits, and when the creature sees
-- no enemy, the engine still leads it out of a zone that hurts it, unless it is casting. BGSE_Zones
-- (api:zones) tells SCS's own cloud blocks above
-- the hook (escapes, runs from a marker and stand-still; bgse/lib/hook.tpa) to stand aside while
-- the engine weighs zones for the creature.
--
-- Wit (combat-intent/mind.lua, MIND-01): each creature's profile is the default one with its wit,
-- from its INT and WIS, its IDS values (by the names the game's IDS files give them, for the race
-- groups), its family, its creature file (overrides) and the game's difficulty, worked out again
-- only when one of them changes; a 'wit' row logs it, with the chance it takes the best option
-- (best). A dull creature sees no zone until it hurts: each time its hit points have dropped since it was last looked at
-- while a zone hurts it where it stands, it draws once whether the pain drives it out
-- (zones.painChance); then it leaves until it is out. SCS's cloud blocks stand aside for a dull
-- creature meanwhile, so it stays and fights. A creature in one of the game's rage states counts
-- as raging.
--
-- Orders (combat-intent/orders.lua): a designer's orders for a creature, by its creature file
-- (options.orders, api:setOrders), go to the choice; the enemies carry their creature file and
-- place in the party (sense.details). Interrupting (combat-intent/choice.lua): each enemy in a cast
-- damage can break carries it, its spell read at its caster's level and the count of its casting
-- aura (sense.casting). The choice row logs what breaking a spell added (interrupt) and an attack
-- on an enemy the orders name (ordered).
--
-- Searching (combat-intent/search.lua, adapters/eeex/search.lua): with no enemy in sight, once no
-- zone hurts the creature and no friend in sight needs a heal or cure worth casting, the engine
-- searches: it walks to where the group last saw an enemy or was hit from (MoveToPoint to the
-- nearest open spot, held while it walks), looks around, detects with what the creature has (a cast
-- or item on itself or at a point, or a rogue's Find Traps mode for its Detect Illusion), and gives
-- up after its patience, walking back to where its fight began; there the creature's own life goes
-- on. A detection is judged by whether the creature sees an enemy afterwards. BGSE_Search
-- (api:searches) tells SCS's own hunting blocks to stand aside for every creature the engine drives.
-- A door the search opens (combat-intent/doors.lua) is MoveToPoint to the open spot nearest where it
-- is opened, OpenDoor at EEex_Target (the caster's own table names the door) and, to look behind it,
-- MoveToPoint on there; a door that stands open by then, or is gone, is skipped.
-- Readiness (combat-intent/choice.lua): a creature that guards a foe out of play also weighs its
-- protections, buffs, summons and lasting clouds against the foes out of play as the search reads
-- them (adapters/eeex/search.lua's returning: where each went, with the seconds until it is likely
-- back, and the SPLPROT marks of its ready spells). Such a defence, a summons where they went or a
-- cloud where a mazed foe will be back is cast like any other ('choice' row with ready and calm); a
-- cloud cast at a point is judged by no target. Anything else goes to the search's guard.
--
-- Debuffs (F2b, combat-intent/choice.lua): when a ready spell weakens enemies, the choice also
-- gets each enemy's active effects (sense.wards, as for removal), so that an enemy that carries a
-- spell's effects gets it no second time. A debuff is cast like an attack and claims the enemies
-- it weakens in the group for its spell (the director's curses); one at a creature is judged as an
-- attack is, by whether its target carries an effect of the spell afterwards. In the caster's own
-- Time Stop its casts are kept with their spell, so that the enemies they reach count as carrying
-- it until time resumes.
--
-- Jumps into the fight (combat-intent/choice.lua): the choice also gets the teleports among the
-- creature's ready spells and innate abilities (combat-intent/search.lua) and when it last
-- teleported, for a search or into the fight (adapters/eeex/search.lua), so one gap counts for
-- both. A jump is SpellPointRES at the nearest open spot where the creature fits, next to its
-- enemy, cast and held like the engine's other casts, with a 'leap' row; once it ends it is judged
-- like a search teleport, by how far from its spot the creature stands.
--
-- Weapon choice and kiting (F2c, combat-intent/choice.lua): the choice also gets the other weapons
-- in the creature's weapon slots as they would strike (sense.arsenal), and when it last stepped
-- away from melee enemies (kited). An attack with a weapon not in hand is SelectWeaponAbility at its
-- slot and ability, then AttackOneRound, held like any weapon attack; a 'swing' row names the slot.
-- An 'arms' row logs the weapon in hand whenever it changes, with what the game's tables give for
-- its bonuses to hit and damage beside what the game reports (THAC0BONUSRIGHT, DAMAGEBONUSRIGHT),
-- so that a lab can hold the two against each other. A step away is MoveToPoint to the first open
-- spot of its step and exits, held like a way out of a zone, with a 'kite' row (for a caster also the
-- cast it keeps safer and the chances a melee hit breaks it here and after the step); a 'kited' row
-- logs where it ended and how close the nearest enemy stands then.
--
-- Positioning in the casting pause (combat-intent/choice.lua, M.position): a walk toward where the
-- next cast goes off is MoveToPoint to the nearest open spot by its point, held while the creature
-- walks it until the casting aura is about to free (auraLead), with a 'position' row; a 'positioned'
-- row logs where it ended and how close the nearest enemy stands then. Then the engine decides
-- again, mostly the cast. A wait in the casting pause logs why no walk into position came of it.
--
-- Backstabs (F2d, combat-intent/backstab.lua): each weapon comes with whether it can backstab
-- (combat-intent/arsenal.lua), and every creature in the frame with its backstab multiplier, its
-- immunity and the way it faces (sense.actor). A walk behind an enemy (a flank) is MoveToPoint to
-- the nearest open spot by the spot behind it, the weapon taken up first when the choice switches
-- (SelectWeaponAbility), held while the creature walks, with a 'flank' row; a 'flanked' row logs
-- where it ended, whether it stands behind its enemy and is still hidden, and how far from it. Then
-- the engine decides again, mostly the swing. Choice, 'swing' and 'attack' rows carry the chance
-- that the first hit is a backstab, and a choice row for a hide (a potion or spell of invisibility)
-- what the backstab after it adds (opening).
--
-- Blocked moves (lab batch E8 v4): a step away, a walk behind an enemy and a walk into position were
-- weighed for their own spot, so each takes an open spot of the search map only near that spot
-- (snapSlack); with none near it or its exits the move is blocked for the creature (a 'blocked' row
-- with why 'snap') and the engine decides again at once without it. Such a walk that goes around
-- something (M.detour) ends early, and one that ends by itself well short of its spot (M.short) is
-- over; each is blocked the same way (why 'detour' or 'short', which its 'kited', 'positioned' or
-- 'flanked' row names as blocked). The choice leaves a blocked move out for blockedTicks
-- (input.blocked).
--
-- Hiding (F2f, combat-intent/stealth.lua, adapters/eeex/stealth.lua): with no enemy in sight, once
-- no zone hurts it and no friend in sight needs a heal or cure worth casting, a thief hides in
-- shadows before it searches: the game's own Hide(), whose roll the game makes against its skill,
-- held while it tries and judged by whether it came out invisible (a 'hide' and a 'hidden' row).
-- A hiding rogue keeps its hide rather than switch to the Find Traps mode for its Detect Illusion
-- (the game has one mode at a time). A creature that cannot hide by its skill veils itself instead
-- with an innate invisibility it has ready (F2f-5: the installer's gifts for SCS's free ones, a mind
-- flayer's own), cast at itself like the engine's other casts and judged by whether it is invisible
-- after it (a 'veil' and a 'veiled' row). BGSE_Hide (api:hides) tells SCS's own free invisibility of
-- that kind (a thief or a fiend that sees no enemy turns invisible for nothing, bgse/lib/hook.tpa) to
-- stand aside for every creature the engine hides its own way.
--
-- Staying (Christopher, 2026-10-28: nobody leaves for good): BGSE_Stay (api:stays) tells SCS's
-- vanishing exits (a badly hurt Erinyes or one of Melissan's allies that leaves the game for good, a
-- mind flayer's escape; bgse/lib/hook.tpa) to stand aside for every creature the engine drives, unless
-- its orders let it leave (combat-intent/orders.lua, leave=true). A 'stay' row says so once a creature.
local sense=require('adapters.eeex.sense')
local creature=require('adapters.eeex.creature')
local resources=require('adapters.eeex.resources')
local directors=require('adapters.eeex.director')
local searches=require('adapters.eeex.search')
local doorReader=require('adapters.eeex.doors')
local stealths=require('adapters.eeex.stealth')
local spells=require('combat-intent.spells')
local targeting=require('combat-intent.targeting')
local defence=require('combat-intent.defence')
local weapons=require('combat-intent.weapons')
local harm=require('combat-intent.harm')
local dispelArrow=require('adapters.eeex.dispel_arrow')
local threat=require('combat-intent.threat')
local choice=require('combat-intent.choice')
local summons=require('combat-intent.summons')
local zones=require('combat-intent.zones')
local mind=require('combat-intent.mind')
local orders=require('combat-intent.orders')
local talk=require('combat-intent.talk')
local removal=require('combat-intent.removal')
local search=require('combat-intent.search')
local backstab=require('combat-intent.backstab')
local prep=require('combat-intent.prep')
local prebuff=require('combat-intent.prebuff')
local contingency=require('combat-intent.contingency')
local reactive=require('combat-intent.reactive')
local rngs=require('kernel.rng')
local M={}
M.firstcontact=require('combat-intent.firstcontact')
-- Every family a hook asks for (kernel/hook.lua): the ones api:setFamilies takes. The engine takes
-- the rounds of all of them (F1e, 2026-10-26: fighters and monsters as well as mages and priests).
local FAMILIES={}
for _,family in ipairs(require('kernel.hook').families) do FAMILIES[family]=true end
M.families={}
for family in pairs(FAMILIES) do M.families[family]=true end
-- Game ticks (15 a second). A queued cast that has not started pendingTicks after it was
-- queued, or after the creature's casting aura was last seen busy, is given up; a started one is
-- held as long beyond its casting time (decide). outcomeTicks after a cast ends, or after time
-- resumes if a Time Stop froze the target, its effect on the target is judged.
M.pendingTicks=45
M.outcomeTicks=30
-- A search teleport landed when its caster stands within landSlack of its spot (combat-intent/
-- search.lua's arrive).
M.landSlack=48
-- A started cast that ends this much before its casting time, counted from when its casting began
-- (M.castBegan), was interrupted. A speed point of casting time is speedTicks (ACT-05: the casting
-- action ended 10, 40 and 60 ticks after it began at speeds 1, 4 and 6).
M.interruptSlack=3
M.speedTicks=10
-- The name under which the caster's EEex_Target table holds the engine's target.
M.targetName='BGSE'
-- SCS's round timer, the round's marker for SCS's own blocks (see the top), and a round in ticks
-- (ONE_ROUND as SetGlobalTimer sets it: 90 ticks in lab batch E). A wait is decided again this many
-- ticks after it began at most. A cast or drink of the engine's is covered by the marker for its
-- casting time and this many ticks more (the last of the aura and the start).
M.timer='castspell'
-- SCS's switch for preparing out of sight (its prebuffs run without a visible enemy while it is 1),
-- which the engine turns on when a talk-on-sight creature sees the party (combat-intent/talk.lua).
-- In capitals, as the game stores new local names.
M.offscreen='OFFSCREENPREP'
M.roundTicks=90
M.waitTicks=15
M.coverSlack=15
M.cacheLimit=1024
-- A member of the group or an enemy of its picture outside the creature's frame is read for the
-- fight's length (fightFor) at most once in this many ticks.
M.knownTicks=15
M.logCapacity=128
M.judgeLimit=64
-- Item slots a creature drinks from: the quick items and the backpack (SLOTS.IDS).
M.itemFirst,M.itemLast=15,33
-- Casts of the engine's own: Spell (SpellRES) and SpellPoint (SpellPointRES); ForceSpell and
-- ForceSpellPoint (ForceSpellRES, ForceSpellPointRES) for releases; UseItem and UseItemPoint for a
-- potion or thrown oil. Each holds the spell's or item's resref as its first string.
M.CASTS={[31]=true,[95]=true,[113]=true,[114]=true,[34]=true,[97]=true}
M.USE=34
M.USE_POINT=97
-- Decisions for friends: sanctuary keeps out enemies' casts, not these; heals and cures claim the
-- allies they help.
M.FRIENDLY={defence=true,heal=true,cure=true}
M.CARE={heal=true,cure=true}
-- STATE.IDS bits of the conditions a cure takes away (combat-intent/care.lua): sleeping,
-- berserk, panic, stunned, silenced, poisoned, blind, diseased, feebleminded, confused.
M.CONDITION_BITS={0x1,0x2,0x4,0x8,0x1000,0x4000,0x40000,0x80000,0x100000,0x80000000}
-- Attack actions (ACTION.IDS): Attack, AttackNoSound, AttackOneRound, AttackReevaluate.
M.ATTACKS={[3]=true,[98]=true,[105]=true,[134]=true}
-- The magic weapon slot (SLOTS.IDS), where a spell's weapon goes, and how long the engine holds a
-- creature for one strike at most (two rounds). The weapon slots SelectWeaponAbility takes up
-- (SLOT_WEAPON0 to 3).
M.magicSlot=34
M.strikeTicks=180
M.HAND_SLOTS={[35]=true,[36]=true,[37]=true,[38]=true}
M.WEAPON_SLOTS={[11]=true,[12]=true,[13]=true,[14]=true,[35]=true,[36]=true,[37]=true,[38]=true}
-- A melee attack that cannot get to its target (M.stuck): the attacker has stood still for
-- stuckTicks (no step of stillSlack or more) with its target beyond a swing's reach for the two of
-- them (M.swingReach); the engine then leaves that target to its other choices for
-- unreachableTicks, or until it stands within that reach. The reach between two creatures grows by
-- spaceReach for each cell of personal space (search-map cells) either has beyond a human's
-- (humanSpace), and by a range unit for each point of the weapon's own range from swordRange. A
-- swing reaches reachSlack beyond a weapon's reach (threat.reach): in the encounter lab's batches
-- E8 v3 to v9, between two creatures of a human's size, weapons of range 1 (Club, Long Sword, Battle
-- Axe) dealt damage up to 75 apart and none from 76 to 99 (one more hit at 85 came from an archer),
-- Quarterstaves and Halberds (range 2) up to 89, Alora's Dagger (range 0) stopped to swing no further
-- than 39, and Neira, boxed in by Khalid and Jaheira, aimed her Club at the hero 79 away for seventy
-- seconds without a swing (v6). Tarnesh's staff at 80 and Silke's at 82 landed and were taken for
-- stuck while one reach held for all weapons (v8).
M.stillSlack=8
M.stuckTicks=45
M.unreachableTicks=180
M.spaceReach=16
M.humanSpace=3
M.swordRange=1
M.reachSlack=12
-- A CRE file's item slots (its own order, from 0): the first weapon slot and the quiver slots.
M.creWeapon=9
M.creQuiver={13,14,15}
M.required={'EEex_GameObject_Get','EEex_GameObject_IsSprite','EEex_Sprite_GetCastTimer',
    'EEex_Sprite_GetLocalInt','EEex_Sprite_SetLocalInt','EEex_GetUDAux','EEex_Sprite_GetState','EEex_Sprite_GetStat'}
-- STATS.IDS: WIZARD_IMPROVED_ALACRITY, what SCS tests. Improved Alacrity (SPWI921, with and
-- without Spell Revisions, and SCS's DW#QALAC) sets it with opcode 282 p2=9. AURACLEANSING is
-- not used: an item could hold it for good.
M.alacrityStat=165
-- The game's Time Stop count falls by two a tick (learned.md, section 1): seconds = count/30.
M.stopCount=30
-- Wit: STATS.IDS INT and WIS; the game's own rage states in SPLSTATE.IDS, the same in every
-- install read: BLOOD_RAGE, ANIMAL_RAGE, BARBARIAN_RAGE, BERSERKER_RAGE, MINSC_BERSERK and
-- STATE_ENRAGED, which Barbarian Rage, the Berserker's Enrage and Minsc's Berserk all set as
-- well (SPCL152, SPCL321, SPIN117: opcode 328).
M.intStat=38
M.wisStat=39
M.levelStat=34
M.level2Stat=68
M.level3Stat=69
M.MULTICLASS={[7]=true,[8]=true,[9]=true,[10]=true,[13]=true,[14]=true,[15]=true,[16]=true,[17]=true,[18]=true}
M.rageStates={34,39,76,77,78,104}
-- Casts remembered per caster in its own Time Stop.
M.stopCastLimit=32
-- MoveToPoint (ACTION.IDS); a way out is held while the creature walks it, or for moveGrace ticks
-- until the walk starts, and for twice its seconds and a margin at most. A flank is held as well
-- while the creature takes up its weapon (SelectWeaponAbility).
M.MOVE=23
M.SELECT=92
M.moveGrace=8
M.moveMargin=30
-- The decisions that walk to a point: a way out of a zone, a step away from melee enemies, a walk
-- behind an enemy and a walk into position for the next cast.
M.MOVES={escape=true,kite=true,flank=true,position=true,dodge=true}
-- Of those, the ones whose worth the choice weighed for their own spot (see the top: blocked moves).
-- Such a spot the search map moves further than snapSlack (a weapon's reach) lies in or beyond an
-- obstacle, as the nearest open spot can lie anywhere around one (lab batch E8 v4: a step north
-- into the Friendly Arm Inn's walls came out 419 units east, in a dead-end corridor). Such a walk
-- that after detourTicks of walking has come nearer its spot by less than detourShare of a straight
-- walk at its pace goes around something (M.detour), and one that ends by itself more than
-- snapSlack from its spot, less than detourShare of the way nearer, falls short (M.short). Each
-- blocks that move for blockedTicks (a round).
M.SPOTS={kite=true,flank=true,position=true}
M.snapSlack=64
M.detourTicks=15
M.detourShare=0.5
M.blockedTicks=90
-- Game ticks a second, for the projectile's counters (lab batch H measured 15.00).
M.ticksPerSecond=15
-- Ticks between two looks at what enemies do in the zones of an area (a third of a second; zones
-- explode a second or more apart).
M.lookTicks=5
-- The casting aura of a creature's last cast counts from 0 at the cast's start to about 99, then
-- reads -1 (docs/learned.md, section 2); a cast queued meanwhile starts casting when it frees.
M.auraTicks=choice.auraTicks
-- What EEex must offer for zones to be read.
M.zoneRequired={'EEex_Projectile_GetType','EEex_CastUD'}
local UNSEEN=targeting.STATE.invisible+targeting.STATE.improvedInvisible

local function text(value) return (value:match('^[^%z]*'):upper()) end
local function valid(resref) return type(resref)=='string' and #resref>0 and #resref<=8 and not resref:find('[^A-Z0-9_#%-]') end
local function whole(v) return type(v)=='number' and v>=0 and v<65536 and v%1==0 end
-- A list of object ids as a set.
local function idSet(list)
    local out={}
    for _,id in ipairs(type(list)=='table' and list or {}) do out[id]=true end
    return out
end

-- Ticks a walk of the given seconds may take: twice the straight walk, as paths bend.
function M.walkTicks(seconds)
    return type(seconds)=='number' and seconds>0 and math.ceil(seconds*M.ticksPerSecond*2) or 0
end
-- Whether the target of a melee attack has run off (s: the attack's record; at: the attacker's
-- spot; seen: its target, at tick): the walk the choice expected to it is over (twice the straight
-- walk, as paths bend, and moveMargin), and the target stands further off than when the attack
-- began and than a weapon's reach (threat.reach), by half that reach. The game's attack follows such
-- a target for the rest of its two rounds (lab batch E8 v1: Tarnesh chased the panicking hero with
-- his staff while his Magic Missile was ready); the engine decides again.
function M.outrun(s,at,seen,tick)
    if not s.melee or type(s.apart)~='number' or type(seen)~='table' or type(tick)~='number' then return false end
    if tick-s.tick<=M.walkTicks(s.walk)+M.moveMargin then return false end
    return targeting.distance(at,seen)>math.max(s.apart,threat.reach)+threat.reach/2
end
-- A weapon's reach between two creatures of personal spaces a and b (search-map cells): a weapon's
-- reach (threat.reach) for two of a human's size, spaceReach more for each cell either is larger,
-- so a big monster's swing from its own edge still counts, and a range unit for each point of swing,
-- the weapon's own range (arsenal), from swordRange: a Halberd's more, a Dagger's less. nil when a
-- space is unknown.
function M.pairReach(a,b,swing)
    if type(a)~='number' or type(b)~='number' then return nil end
    local long=type(swing)=='number' and swing-M.swordRange or 0
    return threat.reach+targeting.rangeUnit*long+M.spaceReach*(math.max(0,a-M.humanSpace)+math.max(0,b-M.humanSpace))
end
-- How far a swing goes between two creatures whose pair reach is r (M.pairReach): reachSlack more.
function M.swingReach(r) return r+M.reachSlack end
-- Whether a melee attack cannot get to its target (s: the attack's record, with s.reach from
-- M.pairReach; at: the attacker's spot; seen: its target, at tick): the attacker has stood still for
-- stuckTicks, no step of stillSlack or more, with its target beyond a swing's reach
-- (M.swingReach). Notes in s where and since when it stands. The game's attack stands so for the
-- rest of its rounds when others block every way (lab batch E8 v3: Karlat, boxed in by four of the
-- party, swung at Imoen behind them for a hundred seconds; v6: Neira, at the hero 79 away); the
-- engine decides again. Without the creatures' sizes it cannot tell a big monster's swing from afar,
-- and never finds one stuck.
function M.stuck(s,at,seen,tick)
    if not s.melee or type(s.reach)~='number' or type(at)~='table' or type(seen)~='table' or type(tick)~='number' then
        return false
    end
    if type(s.spot)~='table' or targeting.distance(at,s.spot)>=M.stillSlack then
        s.spot,s.still={x=at.x,y=at.y},tick
        return false
    end
    if tick-(type(s.still)=='number' and s.still or tick)<M.stuckTicks then return false end
    return targeting.distance(at,seen)>M.swingReach(s.reach)
end
-- Whether a walk to a spot goes around something (m: the walk's record: from, where it began; point;
-- pace, world units a tick; walking, the tick the creature was first seen walking it; at: the
-- creature's spot at tick): detourTicks after the walking began, it has come nearer its spot by less
-- than detourShare of what a straight walk at its pace covers meanwhile (all of the way at most). A
-- walk without a pace, or not walked yet (a flank's weapon is taken up first), is never one.
function M.detour(m,at,tick)
    if type(m)~='table' or type(m.pace)~='number' or m.pace<=0 or type(m.walking)~='number' or type(m.from)~='table' or
        type(m.point)~='table' or type(at)~='table' or type(tick)~='number' or tick-m.walking<M.detourTicks then
        return false
    end
    local way=targeting.distance(m.from,m.point)
    local gained=way-targeting.distance(at,m.point)
    return gained<M.detourShare*math.min(way,m.pace*(tick-m.walking))
end
-- Whether a walk to a spot that ended fell short of it (m as for M.detour; at: where it ended): more
-- than snapSlack from its spot, nearer it by less than detourShare of the way.
function M.short(m,at)
    if type(m)~='table' or type(m.from)~='table' or type(m.point)~='table' or type(at)~='table' then return false end
    local way,left=targeting.distance(m.from,m.point),targeting.distance(at,m.point)
    return left>M.snapSlack and way-left<M.detourShare*way
end
-- Seconds until the casting aura frees, from its count (EEex_Sprite_GetCastTimer: -1 while free).
function M.auraLeft(timer)
    if type(timer)~='number' or timer<0 then return 0 end
    return math.max(0,M.auraTicks-timer)/M.ticksPerSecond
end
-- Notes in a (a started cast of the engine's) the tick its casting began, once the creature's
-- casting aura reads timer at tick: the aura counts from 0 at a cast's start, about one a tick
-- (docs/learned.md, section 2), so only one that began after the action started is the cast's
-- own; the one before is the last cast's. A cast walks into range before it begins (R3).
function M.castBegan(a,timer,tick)
    if a.cast==nil and type(timer)=='number' and timer>=0 and type(tick)=='number' and type(a.started)=='number' and
        tick-timer>=a.started then a.cast=tick-timer end
end

-- A response of several actions, one a line: the game reads one action from each line of a queued
-- response (CAIScriptFile::ParseResponseString splits on line feeds, ParseOneLine adds one action),
-- so an action after another on the same line never runs (the door probe, 2026-11-02; lab batch J's
-- weapon switches). Empty parts are left out.
local function chain(...)
    local lines={}
    for _,action in ipairs({...}) do if action~='' then lines[#lines+1]=action end end
    return table.concat(lines,'\n')
end
M.chain=chain
-- The weapon a decision takes up first (decision.slot, abilityNum), the first line of its response:
-- '' for none, nil for a bad one.
local function takeUp(decision,allowQuiver)
    if decision.slot==nil then return '' end
    local slots=allowQuiver and M.WEAPON_SLOTS or M.HAND_SLOTS
    if not slots[decision.slot] or not whole(decision.abilityNum) then return nil end
    return 'SelectWeaponAbility('..decision.slot..','..decision.abilityNum..')'
end
-- The response that casts decision's spell (a release with ForceSpellRES), or strikes with the
-- charge or attacks with a weapon (one not in hand taken up first: decision.slot, abilityNum), or
-- drinks the item, or walks out of a zone, away from melee enemies, behind an enemy (a flank, its
-- weapon taken up first as for an attack) or into position for the next cast, or nil. SCS's round
-- timer is no part of it (see the top).
function M.response(decision)
    if type(decision)~='table' or not valid(decision.resref) then return nil end
    if decision.use then
        if decision.self then return 'UseItem("'..decision.resref..'",Myself)' end
        if decision.point then
            local p=decision.point
            if type(p)~='table' or not whole(p.x) or not whole(p.y) then return nil end
            return 'UseItemPoint("'..decision.resref..'",['..p.x..'.'..p.y..'],0)'
        end
        local t=decision.target
        if type(t)=='number' and t>=0 and t%1==0 then
            return 'UseItem("'..decision.resref..'",EEex_Target("'..M.targetName..'"))'
        end
        return nil
    end
    if decision.kind=='strike' or decision.kind=='weapon' then
        local t=decision.target
        if type(t)~='number' or t<0 or t%1~=0 then return nil end
        local first=''
        if decision.kind=='weapon' then first=takeUp(decision,true) end
        if not first then return nil end
        return chain(first,'AttackOneRound(EEex_Target("'..M.targetName..'"))')
    end
    if M.MOVES[decision.kind] then
        local p=decision.point
        if type(p)~='table' or not whole(p.x) or not whole(p.y) then return nil end
        local first=''
        if decision.kind=='flank' then first=takeUp(decision,false) end
        if not first then return nil end
        return chain(first,'MoveToPoint(['..p.x..'.'..p.y..'])')
    end
    if decision.resref:sub(1,5)=='BGSE#' then
        if decision.point then
            local p=decision.point
            if not whole(p.x) or not whole(p.y) then return nil end
            return 'NoAction()'
        end
        if decision.self then return 'NoAction()' end
        local t=decision.target
        if type(t)=='number' and t>=0 and t%1==0 then return 'NoAction()' end
        return nil
    end
    local cast=decision.release and 'ForceSpell' or 'Spell'
    if decision.point then
        local p=decision.point
        if not whole(p.x) or not whole(p.y) then return nil end
        return cast..'PointRES("'..decision.resref..'",['..p.x..'.'..p.y..'])'
    end
    if decision.self then return cast..'RES("'..decision.resref..'",Myself)' end
    local t=decision.target
    if type(t)=='number' and t>=0 and t%1==0 then
        return cast..'RES("'..decision.resref..'",EEex_Target("'..M.targetName..'"))'
    end
end
-- The response that opens a door (adapters/eeex/search.lua): the walk to point, where it is opened,
-- the way through a locked door's lock (way: 'pick' PickLock, 'knock' the unlocking spell cast at the
-- door, 'bash' BashDoor; a key needs nothing, OpenDoor uses it), OpenDoor at EEex_Target (the caster's
-- table names the door), and the walk on to behind when given, one action a line.
function M.doorResponse(point,behind,way,spell)
    local walk='MoveToPoint(['..math.floor(point.x)..'.'..math.floor(point.y)..'])'
    local door='EEex_Target("'..M.targetName..'")'
    local unlock=''
    if way=='pick' then unlock='PickLock('..door..')'
    elseif way=='bash' then unlock='BashDoor('..door..')'
    elseif way=='knock' and type(spell)=='string' and spell:match('^[%w_#%-]+$') then
        unlock='SpellRES("'..spell..'",'..door..')'
    end
    local on=''
    if type(behind)=='table' and whole(behind.x) and whole(behind.y) then
        on='MoveToPoint(['..behind.x..'.'..behind.y..'])'
    end
    return chain(walk,unlock,'OpenDoor('..door..')',on)
end

-- Whether a friend in frame (the creature itself or an ally it sees) has lost hit points, is held,
-- has drained levels, or has a condition a cure takes away: then heals and cures are weighed with no
-- enemy in sight. A charmed ally is a foe the creature's side charmed, no friend
-- (combat-intent/threat.lua).
function M.ailing(frame)
    local friends={frame.self}
    for _,a in ipairs(frame.allies) do
        if not targeting.charmed(a) then friends[#friends+1]=a end
    end
    for _,f in ipairs(friends) do
        if type(f.hp)=='number' and type(f.maxHp)=='number' and f.hp<f.maxHp then return true end
        if (f.held or 0)>0 or (f.drained or 0)>0 then return true end
        for _,bit in ipairs(M.CONDITION_BITS) do
            if targeting.has(f.state,bit) then return true end
        end
    end
    return false
end

function M.careSnapshot(f)
    local cond=type(f.guard)=='table' and f.guard.conditions
    return {hp=f.hp,state=f.state,held=f.held,drained=f.drained,
        abilityDrain=type(cond)=='table' and (cond.abilityDrain or 0)>0 or nil}
end

function M.careHelped(g,friend,before,now,tick)
    if type(now.hp)=='number' and type(before.hp)=='number' and now.hp>before.hp then return true end
    if (before.held or 0)>0 and (now.held or 0)==0 then return true end
    if (before.drained or 0)>(now.drained or 0) then return true end
    if before.abilityDrain and not sense.abilityDrained(g,friend,tick) then return true end
    for _,bit in ipairs(M.CONDITION_BITS) do
        if targeting.has(before.state,bit) and not targeting.has(now.state,bit) then return true end
    end
    return false
end

-- Orders by creature file (combat-intent/orders.lua): t's entries under their resref in capitals,
-- or nil and the first bad entry.
function M.orderBook(t)
    if t==nil then return {} end
    if type(t)~='table' then return nil,'orders' end
    local book={}
    for k,o in pairs(t) do
        if type(k)~='string' or #k==0 or #k>8 then return nil,tostring(k) end
        local ok,bad=orders.check(o)
        if not ok then return nil,k..': '..tostring(bad) end
        book[k:upper()]=o
    end
    -- An area saved before the party reaches the encounter has * in
    -- place of the first letter. Keep the same orders after loading it.
    for _,name in ipairs({'BASSIL','MUTAMI','BAERIN','DENAK','KAHRK','SIL','SIRINE'}) do
        book['*'..name:sub(2)]=book[name]
    end
    return book
end

local function specialArrow(arm)
    return arm and (arm.ammo=='AROW07' or arm.ammo=='AROW06')
end

local function carriesAmmo(caster,ammo)
    if caster.weapon and caster.weapon.ammo==ammo then return true end
    for _,arm in ipairs(caster.arsenal or {}) do if arm.ammo==ammo then return true end end
    return false
end

function M.hasDispelArrow(caster) return carriesAmmo(caster,'AROW07') end

-- Active effects are authoritative when available. A plain snapshot can also describe
-- the visible protection directly (STATE.IDS: blur 0x20000000, images 0x40000000).
function M.arrowValue(caster,e,arm,profile)
    if not arm or arm.ammo~='AROW07' or not arm.ranged or not weapons.reachable(caster,e,profile,arm)
        or weapons.immuneTo(e,arm) or weapons.missileBlocked(e,arm) or e.dispelScreen then return 0 end
    for _,p in ipairs(e.protections) do if dispelArrow.screen(p) then return 0 end end
    local rank=e.arrowRank
    if rank==nil then
        local _,priority,blocked=dispelArrow.outermost(e.wards or {})
        if blocked then return 0 end
        rank=priority
        if (e.skins or 0)>0 or (e.stoneskins or 0)>0 then rank=math.min(rank or 2,2)
        elseif (e.mirror or 0)>0 or targeting.has(e.state,0x40000000) then rank=math.min(rank or 7,7)
        elseif targeting.has(e.state,0x20000000) then rank=math.min(rank or 8,8)
        elseif targeting.has(e.state,UNSEEN) then rank=math.min(rank or 9,9)
        elseif targeting.has(e.state,targeting.STATE.hasted) then rank=math.min(rank or 10,10) end
    end
    if not rank then return 0 end
    -- One layer per hit, priced as a share of the target, like weaponOptions.
    local value=rank<=4 and 0.45 or rank<=9 and 0.32 or rank<=11 and 0.22 or 0.12
    return value*threat.hitChance(arm.thac0,e.ac)
end

-- Keep the shooter clear even if protected. The radius includes a small margin
-- around a Fireball and uses the same world distances as spell targeting.
local blastRadius=260
function M.detonationSafe(frame,center,order)
    if order and order.ruthless==true then return true end
    if targeting.distance(frame.self,center)<=blastRadius then return false end
    for _,ally in ipairs(frame.blastAllies or frame.allies) do
        if targeting.alive(ally) and targeting.distance(ally,center)<=blastRadius
            and harm.resisted(ally,'fire')>0 then return false end
    end
    return true
end

-- weaponOptions already priced the direct hit. Count the same explosion on
-- bystanders, never the bow's physical damage or the shooter's attack riders.
-- A snapshot without an item classification uses the base arrow's 6d6 fire.
local baseFire={types={fire=21},save={spell=true},saveForHalf=true}
local function blastValue(input,shot,arm,center)
    local frame=input.frame
    if not weapons.reachable(frame.self,center,input.mind,arm)
        or not M.detonationSafe(frame,center,input.orders) then return nil end
    local chance=threat.hitChance(arm.thac0,center.ac)
    local extra=0
    for _,e in ipairs(frame.enemies) do
        if e.id~=center.id and targeting.alive(e) and targeting.seen(frame.self,e)
            and targeting.distance(e,center)<=blastRadius and not targeting.protected(e,arm.strike or {}) then
            local roles=spells.view(arm.strike,targeting.holds(e))
            local damage=not arm.strike and baseFire or roles and roles.damage
            local fire=damage and damage.types and damage.types.fire
            if fire and fire>0 then
                local part={types={fire=fire},save=damage.save,saveForHalf=damage.saveForHalf,
                    saveBonus=damage.saveBonus,resisted=damage.resisted}
                local worth,hp=harm.damage(part,e,input.mind.killBonus,targeting.floor(e,roles))
                if hp>0 then
                    shot.hits[#shot.hits+1]=e.id
                    shot.expected[e.id]=hp*chance
                    extra=extra+worth*chance
                end
            end
        end
    end
    return extra*weapons.paced(shot.slot and weapons.switchSeconds or 0)
end

local function shallow(t)
    local copy={}
    for k,v in pairs(t) do copy[k]=v end
    return copy
end

-- A decision owns its item rows (book builds them afresh), but minds, their ally sets and
-- classified abilities are cached. Only expose a scroll's casting ability to the scorers.
function M.encounterInput(input)
    local own=input.orders
    if not own then return end
    if own.allySpells or own.caution then
        local m=shallow(input.mind)
        if own.allySpells then
            m.allySpells=shallow(m.allySpells or {})
            for _,res in ipairs(own.allySpells) do m.allySpells[res:upper()]=true end
        end
        m.caution=own.caution or m.caution
        input.mind=m
    end
    -- Some Haste variants clear conflicting effects on allies. Score the ordered ally-area
    -- buff as a defence, without changing the cached spell or how the engine delivers it.
    if input.opener then
        local step=input.opener.steps[input.opener.next]
        -- A situational counter may be passed over immediately for the following Haste.
        if type(step)=='table' and step.reveal then step=input.opener.steps[input.opener.next+1] end
        for _,res in ipairs(type(step)=='table' and step or {step}) do
            for _,row in ipairs(input.spells) do
                local s=row.spell
                local r=s and s.roles
                if row.resref==res and r and s.area and s.area.filter=='allies' and r.buff and
                    r.removal and r.removal.secondaries then
                    row.spell=shallow(s)
                    row.spell.roles=shallow(r)
                    row.spell.roles.removal=nil
                end
            end
        end
    end
    if own.stacks and own.stacks.POTN14 then input.items=orders.beltItems(input) end
    if own.meleeAbility and (not input.opener or not orders.inMelee(input.frame)) then
        for _,row in ipairs(input.spells) do
            if orders.meleeAbility(own,row.resref) then row.usable=false end
        end
    end
    if own.scrolls and (input.difficulty or 0)>=(own.scrollsFrom or 4) then
        for _,it in ipairs(input.items) do
            local cast=it.abilities[1]
            if it.itemType==11 and cast and (cast.uses==nil or cast.uses>0) then
                if choice.attack(cast.effect) then
                    it.itemType=choice.potionItemType
                elseif summons.summon(cast.effect) then
                    -- Summoning scrolls use the same aiming, cap and valuation as a spell.
                    -- Keep the item identity for UseItemPoint when the action is emitted.
                    input.spells[#input.spells+1]={list='item',resref=it.resref,level=choice.attackItemLevel,
                        ready=1,usable=true,spell=cast.effect}
                end
            end
        end
    end
end

-- Score normal weapons first. Removing the selected arrow from the hand makes every
-- alternative a real switch, including the best remaining stack on the very same bow.
function M.quiverDecision(input)
    local caster=input.frame.self
    local detonation=carriesAmmo(caster,'AROW06')
    if not detonation and not M.hasDispelArrow(caster) then return choice.decide(input) end
    local plain=shallow(input)
    plain.frame=shallow(input.frame)
    local hand=shallow(caster)
    plain.frame.self=hand
    if specialArrow(hand.weapon) then hand.weapon=nil end
    hand.arsenal={}
    for _,arm in ipairs(caster.arsenal or {}) do
        if not specialArrow(arm) then hand.arsenal[#hand.arsenal+1]=arm end
    end
    local d,why,options,rejected=choice.decide(plain)
    if not input.mind.weapons or not d or (d.melee and not d.walk) or
        (d.kind~='weapon' and not (d.kind=='wait' and why=='no-option')) then
        return d,why,options,rejected
    end
    -- A depleted ordinary stack can leave the game selecting a special arrow
    -- automatically. Check that stack on holds too, and select by quiver slot.
    local ordinary=choice.arsenal(hand)[d.arm]
    if ordinary and ordinary.ammo and ordinary.quiver then
        d.arrow=ordinary
        if d.slot then d.slot,d.abilityNum=ordinary.quiver,0 end
    end

    -- Reuse the real damage, hit, switch, focus and interruption scores. Keep each
    -- option's hits and expected damage attached to the enemy it was computed for.
    local arms=choice.arsenal(caster)
    local enemies,possible={},detonation
    for _,e in ipairs(input.frame.enemies) do
        enemies[e.id]=e
        if e.arrowRank~=false then possible=true end
    end
    if not possible then return d,why,options,rejected end
    local best,summon,blast
    local ordered=input.ordered or orders.of(input)
    for _,shot in ipairs(choice.weaponOptions(input)) do
        local arm,e=arms[shot.arm],enemies[shot.target]
        if specialArrow(arm) and (not ordered or not ordered.always or ordered.ids[e.id]) then
            local extra
            if arm.ammo=='AROW06' then extra=blastValue(input,shot,arm,e)
            else extra=M.arrowValue(caster,e,arm,input.mind) end
            if extra and (extra>0 or arm.ammo=='AROW06') then
                shot.score,shot.worth=shot.score+extra,shot.worth+extra
                shot.ammo,shot.slot,shot.abilityNum=arm.ammo,arm.quiver or arm.slot,0
                shot.arrow=arm
                if arm.ammo=='AROW06' then
                    if not blast or shot.score>blast.score then blast=shot end
                elseif targeting.summoned(e) or e.summoned or e.summon then
                    if not summon or shot.score>summon.score then summon=shot end
                elseif not best or shot.score>best.score then best=shot end
            end
        end
    end
    -- Rahvin opens a visible ward first. Once no such shot beats the
    -- ordinary arrows, weigh the best ally-safe explosion against them.
    if not best or best.score<=(d.score or 0) then
        best=summon
        if blast and (not best or blast.score>best.score) then best=blast end
    end
    if best and best.score>(d.score or 0) then
        best.ordered=orders.on(input,best) or nil
        table.insert(options,1,best)
        return best,'weapon',options,rejected
    end
    return d,why,options,rejected
end

-- arsenal.hand and the first compatible stack on a stowed bow report the launcher
-- slot. Resolve the actual stack so a previous selection cannot change the shot.
local function arrowSlot(sprite,arm)
    local equipment=sprite.m_equipment
    local function matches(slot)
        local it=equipment.m_items:get(slot)
        return it and text(it.cResRef:get())==arm.ammo
    end
    if arm.slot and arm.slot>=11 and arm.slot<=14 then
        if matches(arm.slot) then return arm.slot end
        return nil
    end
    for _,slot in ipairs(sense.quiver) do if matches(slot) then return slot end end
end

-- Only the fields the gate needs to check again. In particular, never copy
-- a cached classification and all of its linked spell records into a claim.
local function arrowCheck(arm)
    if not arm then return nil end
    return {ammo=arm.ammo,slot=arm.slot,quiver=arm.quiver,thac0=arm.thac0,
        ranged=arm.ranged,range=arm.range,flags=arm.flags,enchantment=arm.enchantment,projectile=arm.projectile}
end

function M.new(g,options)
    options=options or {}
    local reader=options.reader or resources.new(g)
    local director=options.director
    local defaultMind=mind.new()
    if type(options.tactics)=='table' then
        local applied=mind.new(options.tactics)
        if applied then defaultMind=applied end
    end
    -- mindFor(sprite, family): the creature's profile (wit, below), or options.mindFor's.
    local mindFor
    -- Wit: on unless options.wit is false; overrides by creature file (mind.wit); each creature's
    -- profile with the values it was made from (minds), rebuilt when the default changes (version).
    local witOn,witOverrides=options.wit~=false,options.witOverrides
    local minds,mindCount,mindVersion={},0,0
    -- Orders by creature file (M.orderBook); bad ones at the start leave none, and say why (inspect).
    local orderBook,orderError=M.orderBook(options.orders)
    if not orderBook then orderBook={} end
    -- hurts: each creature's hit points when last looked at for pain; pained: the tick the pain
    -- drove a dull creature out, until it is out.
    local hurts,hurtCount,pained={},0,{}
    -- The families whose rounds the choice takes (api:setFamilies).
    local families=M.families
    -- The decisions' draws: options.rng (a source with nextInt, for tests), else one from options.seed
    -- or the clock.
    local seed=options.seed
    if type(seed)~='number' then
        local clock=rawget(g,'os') and g.os.time or (os and os.time)
        seed=(clock and clock() or 1)%2147483645+1
    end
    local rng=type(options.rng)=='table' and options.rng or rngs.new(seed)
    local enabled=options.enabled~=false
    local prebuffsOn=options.prebuffs==true
    local prebuffConfig=options.prebuffConfig
    local contingenciesOn=options.contingencies==true
    local defensiveContingencies=options.defensiveContingencies==true
    local shoutsOn=options.shouts~=false
    local contingencyConfig=options.contingencyConfig
    local missing
    for _,name in ipairs(M.required) do
        if type(rawget(g,name))~='function' then missing=missing or name end
    end
    local cache,cached,items,itemCount={},0,{},0
    -- singles: single effects classified on their own (sense.wards), by their fields.
    local singles,singleCount={},0
    -- profiles: each summoned creature as a fighter, by resref (false when it cannot be read).
    local profiles,profileCount={},0
    local pending,running,judging,memory,missedAt={},{},{},{},{}
    -- lastDefence: the tick each creature last started a defence; known: the creatures that
    -- asked the engine (hooked mages and priests); stopCasts: what the holder of the running
    -- Time Stop started in it.
    -- strikes: each creature's strike with a touch charge, until the charge is gone, or its
    -- weapon attack (weapon=true), until it is over.
    local lastDefence,known,stopCasts,strikes={},{},{},{}
    -- moves: each creature's way out of a zone while it walks it. zoneRead: the zones of an area
    -- read at a tick; zoneSpells: each zone's classification by object id (false when it cannot be
    -- classified); zoneBroken: zones could not be read at all this session.
    local moves,zoneRead,zoneSpells,zoneSpellCount,zoneBroken={},nil,{},0,false
    -- What creatures' effects and weapons say and what lies in an area's lists, read once for all who
    -- look (sense.memory).
    local readings=sense.memory(g)
    -- waits: each creature's wait while it is held, and its last one until the creature's next
    -- decision, so that a wait renewed for the same reason logs no new row.
    local waits={}
    -- kited: the tick each creature last stepped away from melee enemies (F2c); inHand: the weapon
    -- in each creature's hand when last read, for the 'arms' row.
    local kited,kitedCount,inHand,inHandCount={},0,{},0
    -- blockedAt: by creature, the moves it found no open way for (M.SPOTS): the tick for a step away
    -- and a walk into position, by enemy for a walk behind one.
    local blockedAt,blockedCount={},0
    -- unreached: by creature, the enemies its melee attack could not get to (M.stuck), each with the
    -- tick that mark ends and the reach between the two.
    local unreached,unreachedCount={},0
    -- stays and insideOf: what the group has seen its enemies do in zones (look); lookedAt: the
    -- tick each area was last looked at.
    local stays,stayCount,insideOf,insideCount,lookedAt={},0,{},0,{}
    -- dispels: what the group has seen dispels do at each enemy, by object id (removal.learn).
    local dispels,dispelCount={},0
    -- SCS's preparation blocks the engine held back, by creature, kind and spell, for one 'prep' row each.
    local prepHeld,prepHeldCount={},0
    -- The creatures SCS's vanishing exits asked to leave and the engine kept, for one 'stay' row each.
    local kept,keptCount={},0
    -- Each talk-on-sight creature's preparation before its talk (combat-intent/talk.lua), by object id.
    local talks,talkCount={},0
    -- Each creature's opener in its fight (orders.opener): the step it takes next and the tick it began.
    local openings,openingCount={},0
    -- The creatures whose companion (orders.companion) came, by object id.
    local companions,companionCount={},0
    -- Shared opener / native preparation state table (kept in one table so decide stays within Lua 5.1's 60-upvalue limit).
    local opener={done={},doneCount=0,longDone={},longCount=0,shortDone={},shortCount=0,
        loadouts={},loadoutCount=0,ctgFired={},chainFired={},seqSpent={},nativeAura={},
        firstContactSealed={}}
    local w2={committed={},enemySeen={},crisisUsed={},interruptAt={},prevWards={},
        wardBrokenAt={},reactiveCd={},lastCombat={},lastLeader={},lastFocus={}}
    function opener.sealFirstContact(sprite,id)
        opener.firstContactSealed[id]=true
        local setInt=rawget(g,'EEex_Sprite_SetLocalInt')
        if sprite and type(setInt)=='function' then pcall(setInt,sprite,'BGSE_FC',1) end
    end
    local counts={companions=0,fightPrebuffs=0,longPrebuffs=0,nativePrebuffs=0,contingencies=0,chains=0,nativeSequencers=0,openerSteps=0,talkHolds=0,talkExtras=0,preps=0,prepHolds=0,kept=0,cut=0,waits=0,marked=0,escapes=0,escaped=0,unescaped=0,zoneFailures=0,stayed=0,left=0,pains=0,witFailures=0,decisions=0,claims=0,declines=0,performed=0,skipped=0,started=0,lost=0,interrupted=0,
        hits=0,misses=0,errors=0,holds=0,frozen=0,marks=0,markFailures=0,defences=0,guarded=0,unguarded=0,
        guardFailures=0,openers=0,touches=0,strikes=0,strikeHits=0,strikeMisses=0,arms=0,attacks=0,attackHits=0,stuck=0,
        weaponFailures=0,releases=0,heals=0,cures=0,potions=0,cared=0,uncared=0,summons=0,conjured=0,
        unconjured=0,removals=0,stripped=0,unstripped=0,wardFailures=0,revealed=0,unrevealed=0,landed=0,unlanded=0,
        jumps=0,debuffs=0,switches=0,kites=0,kited=0,flanks=0,flanked=0,replaced=0,positions=0,positioned=0,readies=0,
        firstContacts=0,fightFailures=0,blocked=0,detours=0,dodges=0,reactiveWakeups=0}
    local reasons={}
    local log,nextRow,size={},1,0
    local root,sink,lastError,markError,guardError,weaponError,wardError,zoneError,witError,tableError,fightError
    -- trace: labs see every decline as a 'declined' row in the sink (never in the log).
    local trace,lastReason,lastDetail,lastCharge=false,nil,nil,nil
    local api={}

    local function now() return root and root.now and root.now() end
    local function record(row)
        log[nextRow]=row;nextRow=nextRow%M.logCapacity+1;size=math.min(size+1,M.logCapacity)
        if sink then pcall(sink,row) end
    end
    local function failed(where,err)
        counts.errors=counts.errors+1
        lastError=where..': '..tostring(err):sub(1,200)
        record({kind='error',where=where,error=tostring(err):sub(1,200)})
    end
    -- The engine's own search for enemies a creature cannot see (adapters/eeex/search.lua).
    local seeker=searches.new(g,{director=director,record=record,rng=rng,reader=reader,ambushes=options.ambushes})
    -- Wit (combat-intent/mind.lua): the game's difficulty (1 to 5), nil when it cannot be read.
    local function difficulty()
        local ok,value=pcall(function() return g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_options.m_nDifficultyLevel end)
        return ok and type(value)=='number' and value or nil
    end
    -- The creature's profile: the default as its family thinks, with its wit, made again when what it
    -- comes from changes.
    local function witted(sprite,family)
        if not witOn then return mind.forFamily(defaultMind,family) end
        local t=sprite.m_typeAI
        local res=text(sprite.m_resref:get())
        local ord=orderBook[res:upper()]
        local lv=g.EEex_Sprite_GetStat(sprite,M.levelStat) or 0
        if M.MULTICLASS[t.m_Class] then
            lv=math.max(lv,g.EEex_Sprite_GetStat(sprite,M.level2Stat) or 0,g.EEex_Sprite_GetStat(sprite,M.level3Stat) or 0)
        end
        local c={int=g.EEex_Sprite_GetStat(sprite,M.intStat),wis=g.EEex_Sprite_GetStat(sprite,M.wisStat),
            level=lv,general=reader.idsName('GENERAL',t.m_General),race=reader.idsName('RACE',t.m_Race),
            class=reader.idsName('CLASS',t.m_Class),family=family,resref=res,difficulty=difficulty(),
            witBonus=ord and ord.witBonus or nil}
        c.witOverride,c.witFrom=orders.witAt(ord,c.difficulty)
        local key=table.concat({tostring(c.int),tostring(c.wis),tostring(lv),tostring(t.m_General),tostring(t.m_Race),
            tostring(t.m_Class),tostring(family),c.resref,tostring(c.difficulty),
            tostring(c.witOverride),tostring(c.witBonus),tostring(c.witFrom),mindVersion},':')
        local had=minds[sprite.m_id]
        if had and had.key==key then return had.mind end
        local w=mind.wit(c,witOverrides)
        local made=mind.withWit(mind.forFamily(defaultMind,family),w)
        if not had then
            if mindCount>=M.cacheLimit then minds,mindCount={},0 end
            mindCount=mindCount+1
        end
        minds[sprite.m_id]={key=key,mind=made,group=w.group}
        record({kind='wit',tick=now(),member=sprite.m_id,resref=c.resref,family=family,step=w.step,score=w.score,
            danger=w.danger,painless=w.painless or nil,feral=w.feral or nil,int=w.int,wis=w.wis,from=w.from,
            group=w.group,race=c.race,difficulty=c.difficulty,best=made.best,tactics=made.tactics})
        return made
    end
    mindFor=options.mindFor or function(sprite,family)
        local ok,m=pcall(witted,sprite,family)
        if ok and type(m)=='table' then return m end
        counts.witFailures=counts.witFailures+1
        if not ok and not witError then
            witError=tostring(m):sub(1,200)
            record({kind='error',where='wit',error=witError})
        end
        return mind.forFamily(defaultMind,family)
    end
    local function decline(why)
        counts.declines=counts.declines+1
        reasons[why]=(reasons[why] or 0)+1
        lastReason=why
        return nil
    end
    -- The engine keeps the round without queueing anything.
    local function hold()
        counts.holds=counts.holds+1
        return {hold=true,own=true}
    end
    -- The same with the creature standing still (a wait, a look): an action of the engine's own that
    -- still runs gives way (adapters/eeex/hook.lua).
    local function still()
        local h=hold();h.idle=true
        return h
    end
    -- SCS's round timer as the round's marker (see the top), when the hook's response runs at tick:
    -- set for a round once it has run out, and to cover ticks from now at least for a cast or drink
    -- of the engine's; never shortened.
    local function round(object,tick,cover)
        local ends=g.EEex_Sprite_GetLocalInt(object,M.timer)
        if type(ends)~='number' then return end
        local want
        if ends<=tick then want=tick+M.roundTicks end
        if type(cover)=='number' and (want or ends)<tick+cover then want=tick+cover end
        if want then
            g.EEex_Sprite_SetLocalInt(object,M.timer,want)
            counts.marked=counts.marked+1
        end
    end
    local function get(id)
        local object=g.EEex_GameObject_Get(id)
        if object and g.EEex_GameObject_IsSprite(object,false) then return object end
    end
    -- sense.frame reads resistance details only for enemies. Detonation
    -- archers also need their allies' current fire resistance.
    local function blastGuards(sprite,frame)
        local guards,seen={},{}
        frame.blastAllies=guards
        for _,ally in ipairs(frame.allies) do
            local a=get(ally.id)
            seen[ally.id]=true
            local guard=shallow(ally)
            if a then guard.resist={fire=g.EEex_Sprite_GetStat(a,sense.resists.fire)} end
            guards[#guards+1]=guard
        end
        -- An ally beyond the shooter's sight can still be inside the far edge of
        -- a blast. Use these positions only to rule out dangerous shots.
        local area=sprite.m_pArea
        if not area then return end
        local side=sense.side(frame.self.ea)
        for _,key in ipairs(sense.areaLists) do
            if area[key] then
                g.EEex_Utility_IterateCPtrList(area[key],function(id)
                    if id==sprite.m_id or seen[id] then return end
                    seen[id]=true
                    local a=get(id)
                    if not a or a.m_active==0 or sense.side(a.m_typeAI.m_EnemyAlly)~=side then return end
                    local guard={x=a.m_pos.x,y=a.m_pos.y,hp=a.m_baseStats.m_hitPoints}
                    if targeting.distance(frame.self,guard)<=sense.sightRange+blastRadius then
                        guard.resist={fire=g.EEex_Sprite_GetStat(a,sense.resists.fire)}
                        guards[#guards+1]=guard
                    end
                end)
            end
        end
    end
    -- The creature with id, dead or alive: a target that died still shows the hit points it lost.
    local function any(id)
        local object=g.EEex_GameObject_Get(id)
        if object and g.EEex_GameObject_IsSprite(object,true) then return object end
    end

    -- A spell at a caster level, classified once.
    local function classify(resref,level)
        local key=resref..':'..level
        if cache[key]==nil then
            if cached>=M.cacheLimit then cache,cached={},0 end
            local record=reader.get('SPL',resref)
            local index=record and spells.abilityForLevel(record,level)
            cache[key]=index and spells.classify(record,index,reader.lookup,{level=level}) or false
            cached=cached+1
        end
        return cache[key] or nil
    end
    -- A thief's own hide and a monster's veil with no enemy in sight (adapters/eeex/stealth.lua); the
    -- kinds of innate invisibility a creature has count by their first ability.
    local hider=stealths.new(g,{record=record,rng=rng,classify=function(resref) return classify(resref,1) end})
    -- A creature's active effects, classified as one record for what protects it (sense.guard), at
    -- its level: what its hits cast (on-hit and critical hit effects) counts at the holder's.
    local function effectsOf(record,level)
        return spells.classify(record,1,reader.lookup,{level=type(level)=='number' and level>0 and level or 1})
    end
    -- One active effect on its own (sense.wards), classified once by its fields: its roles. A pause
    -- of six seconds or less on a creature itself is no role, so the key tells short from long.
    local function single(effect)
        local key=table.concat({effect.opcode,tostring(effect.p1),tostring(effect.p2),tostring(effect.timing),
            tostring(effect.res),tostring(effect.dice),tostring(effect.sides),tostring(effect.special),
            (type(effect.duration)=='number' and effect.duration>6) and 'L' or 'S'},':')
        local roles=singles[key]
        if roles==nil then
            if singleCount>=M.cacheLimit then singles,singleCount={},0 end
            local record={kind='SPL',resref='',name=0,flags=0,spellType=0,exclusion=0,school=0,secondary=0,level=1,
                casting={},abilities={{form=1,flags=0,location=2,target=5,targetCount=0,range=0,minLevel=1,speed=0,
                projectile=1,effects={effect}}}}
            local c=spells.classify(record,1,reader.lookup,{level=1})
            roles=type(c)=='table' and type(c.roles)=='table' and c.roles or {}
            singles[key]=roles;singleCount=singleCount+1
        end
        return roles
    end
    local function none() return {} end
    -- Interrupting (combat-intent/choice.lua): each enemy in a cast damage can break carries it as
    -- cast: its spell, that spell's level and casting speed at the enemy's caster level, and the
    -- count of its casting aura (sense.casting). An enemy whose cast cannot be read carries none.
    local function casts(frame,tick)
        local at=tick or now()
        for _,e in ipairs(frame.enemies) do
            local object=get(e.id)
            local ok,c
            if object then ok,c=pcall(sense.casting,g,object,at,readings,reader) end
            if ok and c then
                local read,level=pcall(g.EEex_Sprite_GetCasterLevelForSpell,object,c.resref,false)
                if not read or type(level)~='number' or level<1 then level=1 end
                local spell=classify(c.resref,level)
                local lvl=(spell and type(spell.level)=='number' and spell.level) or c.level
                if type(lvl)=='number' then
                    e.cast={resref=c.resref,level=lvl,school=c.school or (spell and spell.school),
                        speed=(spell and type(spell.speed)=='number' and spell.speed) or c.speed or 0,
                        timer=c.timer,startedAt=c.startedAt,elapsedSeconds=c.elapsedSeconds}
                end
            end
        end
    end
    -- Whether a ready spell removes something from enemies or weakens them (F2b: what an enemy
    -- carries already it gets no second time).
    local function strips(rows)
        for _,row in ipairs(rows) do
            local roles=type(row.spell)=='table' and type(row.spell.roles)=='table' and row.spell.roles or {}
            for _,name in ipairs({'removal','debuff'}) do
                local r=roles[name]
                if type(r)=='table' and type(r.who)=='table' and (r.who.target or r.who.area) and
                    type(row.ready)=='number' and row.ready>0 and row.usable then return true end
            end
        end
        return false
    end
    -- What shows of a creature's protections: the count of its active effects, its skins, images
    -- and state, and the effects a dispel can take, counted by the spell or item they come from
    -- (sources).
    local function shown(object,tick)
        local ok,list=pcall(sense.wards,g,object,tick,none)
        local actor=sense.actor(g,object)
        local sources
        if ok then
            sources={}
            for _,w in ipairs(list) do
                if w.dispellable and type(w.source)=='string' and w.source~='' then sources[w.source]=(sources[w.source] or 0)+1 end
            end
        end
        return {effects=ok and #list or nil,skins=actor.skins,mirror=actor.mirror,state=actor.state,sources=sources}
    end
    -- An item's first three abilities, classified once.
    local function item(resref)
        if items[resref]==nil then
            if itemCount>=M.cacheLimit then items,itemCount={},0 end
            local record=reader.get('ITM',resref)
            local list={}
            if record and type(record.abilities)=='table' then
                for i=1,math.min(3,#record.abilities) do list[i]=spells.classify(record,i,reader.lookup,{level=1}) end
            end
            items[resref]=list;itemCount=itemCount+1
        end
        return items[resref]
    end
    -- The item in the creature's magic weapon slot, or nil.
    local function held(sprite)
        local ok,resref=pcall(function()
            local item=sprite.m_equipment.m_items:get(M.magicSlot)
            return item and text(item.cResRef:get()) or nil
        end)
        if ok and valid(resref) then return resref end
    end
    -- The touch charge the creature holds, or nil: the touch weapon of a spell it has memorized
    -- whose item is in its magic weapon slot (read at the caster's level), else that item read on
    -- its own when its first ability is a melee hit that takes the item away (opcode 112).
    local function chargeIn(sprite,rows)
        local resref=held(sprite)
        if not resref then return nil end
        for _,row in ipairs(rows) do
            for _,w in ipairs(row.spell and type(row.spell.weapons)=='table' and row.spell.weapons or {}) do
                if w.touch and w.item==resref then
                    local c={}
                    for k,v in pairs(w) do c[k]=v end
                    c.spell=row.resref
                    return c
                end
            end
        end
        local record=reader.get('ITM',resref)
        local ability=record and type(record.abilities)=='table' and record.abilities[1]
        if type(ability)~='table' or ability.attackType~=1 then return nil end
        for _,e in ipairs(type(ability.effects)=='table' and ability.effects or {}) do
            if type(e)=='table' and e.opcode==112 then
                local strike=item(resref)[1]
                if strike then
                    return {item=resref,touch=true,uses=1,attack='melee',toHit=ability.thac0,strike=strike,
                        flags=record.flags,enchantment=record.enchantment}
                end
            end
        end
    end
    -- A weapon as an attack (combat-intent/weapons.lua's arms), or nil: what sense.arsenal reads for
    -- the one in hand or another, and what a hit casts or applies (the weapon's ability, or the
    -- ammunition a launcher shoots, classified), with the slot, ability number and ammunition
    -- SelectWeaponAbility takes it up by, the projectile a missile flies as, whether it can backstab
    -- and the item's category; the wielder's strength and which of its bonuses the weapon takes (for
    -- strength buffs). A launcher without ammunition is none.
    local function arms(a)
        if type(a)~='table' or type(a.item)~='string' or type(a.damage)~='number' or (a.launcher and not a.ammo) then return nil end
        local strike
        if a.ammo then strike=item(a.ammo)[1] else strike=item(a.item)[a.ability] end
        return {item=a.item,damage=a.damage,damageType=a.damageType,apr=a.apr or weapons.baseApr,thac0=a.thac0,
            ranged=a.ranged==true,range=a.range,swing=a.swing,flags=a.flags,enchantment=a.enchantment,strike=strike,fist=a.fist,
            slot=a.slot,abilityNum=a.abilityNum,ammo=a.ammo,quiver=a.quiver,projectile=a.projectile,backstab=a.backstab,itemType=a.itemType,
            body=a.body,
            str=a.str,strExtra=a.strExtra,strengthHit=a.strengthHit,strengthDamage=a.strengthDamage}
    end
    -- The 'arms' row (see the top) when the weapon in the creature's hand (a, sense.arsenal's) is
    -- another than when last read.
    local function armsRow(sprite,a,others,tick)
        local key=table.concat({tostring(a.item),tostring(a.ability),tostring(a.ammo)},':')
        local id=sprite.m_id
        if inHand[id]==key then return end
        if inHand[id]==nil then
            if inHandCount>=M.cacheLimit then inHand,inHandCount={},0 end
            inHandCount=inHandCount+1
        end
        inHand[id]=key
        record({kind='arms',tick=tick,member=id,item=a.item,ability=a.ability,ammo=a.ammo,slot=a.slot,
            thac0=a.thac0,damage=a.damage,apr=a.apr,ranged=a.ranged,model=a.model,
            game={hit=g.EEex_Sprite_GetStat(sprite,sense.combat.thac0Right),damage=g.EEex_Sprite_GetStat(sprite,sense.combat.damageRight)},
            others=#others})
    end
    -- A summoned creature as a fighter (combat-intent/summons.lua), read once: its CRE file, the
    -- weapon in its first weapon slot and, for a launcher, the ammunition in its first filled
    -- quiver slot. nil when it cannot be read.
    local function profile(resref)
        local known=profiles[resref]
        if known==nil then
            local ok,value=pcall(function()
                local cre=reader.get('CRE',resref)
                if not cre then return nil end
                local function at(slot)
                    local index=type(cre.slots)=='table' and cre.slots[slot+1]
                    local name=type(index)=='number' and index~=65535 and type(cre.items)=='table' and cre.items[index+1]
                    return type(name)=='string' and name~='' and reader.get('ITM',name) or nil
                end
                local ammo
                for _,slot in ipairs(M.creQuiver) do
                    ammo=at(slot)
                    if ammo then break end
                end
                return summons.profile(cre,at(M.creWeapon),ammo)
            end)
            known=ok and value or false
            if profileCount<M.cacheLimit then profiles[resref]=known;profileCount=profileCount+1 end
        end
        return known or nil
    end
    -- The creatures the caster's ready summoning spells name, by resref.
    local function summoned(rows)
        local out={}
        for _,row in ipairs(rows) do
            local role=type(row.spell)=='table' and type(row.spell.roles)=='table' and row.spell.roles.summon
            if type(role)=='table' and type(role.creatures)=='table' and type(row.ready)=='number' and row.ready>0 then
                for resref in pairs(role.creatures) do
                    if valid(resref) and out[resref]==nil then out[resref]=profile(resref) or false end
                end
            end
        end
        for resref,c in pairs(out) do if c==false then out[resref]=nil end end
        return out
    end
    -- The allies a creature sees now, by id, with the creature file and gender of each.
    local function alliesInView(sprite,tick)
        local out={}
        local frame=sense.frame(g,sprite,tick,false)
        for _,a in ipairs(frame and frame.allies or {}) do
            local object=get(a.id)
            if object then out[a.id]={resref=text(object.m_resref:get()),gender=object.m_typeAI.m_Gender} end
        end
        return out
    end
    -- What the creature has ready: its spells with their classification, and the items it can
    -- drink or use from its quick slots and backpack.
    local function book(sprite)
        if g.BGSE_RollSpellbook then g.BGSE_RollSpellbook(sprite) end
        local snapshot,err=creature.read(g,sprite,reader)
        if not snapshot then return nil,err end
        local rows={}
        for _,s in ipairs(snapshot.spells) do
            local level=s.casterLevel or snapshot.level or 1
            if level<1 then level=1 end
            rows[#rows+1]={resref=s.resref,list=s.list,level=s.level,ready=s.ready,memorized=s.memorized,
                usable=s.usable,spell=classify(s.resref,level)}
        end
        if opener.appendSequencers then opener.appendSequencers(sprite,snapshot,rows) end
        local carried={}
        for _,it in ipairs(snapshot.items) do
            if it.slot>=M.itemFirst and it.slot<=M.itemLast then
                local abilities={}
                for i,effect in ipairs(item(it.resref)) do
                    abilities[i]={effect=effect,uses=type(it.uses)=='table' and it.uses[i] or nil}
                end
                local rec=reader.get('ITM',it.resref)
                carried[#carried+1]={resref=it.resref,itemType=rec and rec.itemType or nil,abilities=abilities}
            end
        end
        return rows,carried
    end

    -- The engine's answers to the SPLPROT checks of the spells the creature has ready, and of what
    -- its own hits bring (its weapon's strike and the on-hit effects it carries, F2a), for each
    -- enemy it sees. A check the engine does not answer stays unknown; the first such failure is
    -- recorded, the rest counted.
    local function ask(sprite,frame,wanted)
        local read,bad,last=sense.splprot(g,sprite,frame,wanted)
        counts.marks=counts.marks+read
        if bad>0 then
            counts.markFailures=counts.markFailures+bad
            if not markError then
                markError=tostring(last):sub(1,200)
                record({kind='error',where='splprot',error=markError})
            end
        end
    end
    local function mark(sprite,frame,rows)
        local wanted={}
        for _,row in ipairs(rows) do
            if row.spell and type(row.ready)=='number' and row.ready>0 and row.usable then spells.rows(row.spell,wanted) end
        end
        ask(sprite,frame,wanted)
    end
    local function markHits(sprite,frame)
        local wanted={}
        local w=frame.self.weapon
        if type(w)=='table' then spells.rows(w.strike,wanted) end
        for _,o in ipairs(type(frame.self.arsenal)=='table' and frame.self.arsenal or {}) do spells.rows(o.strike,wanted) end
        local guard=frame.self.guard
        for _,h in ipairs(type(guard)=='table' and type(guard.hits)=='table' and guard.hits or {}) do
            if type(h)=='table' then spells.rows(h.strike,wanted) end
        end
        ask(sprite,frame,wanted)
    end

    -- Time Stop: while one runs, every creature but its caster is frozen, and what reaches a
    -- frozen creature takes effect only when time resumes (lab, CHOICE-01). stop is the running
    -- one's caster (true if unknown); resumed the tick time was last seen running again or
    -- changing hands. Every judgement and every start of a casting member looks.
    local stop,resumed
    -- The running Time Stop's caster (true if unknown) and its seconds left, or nil.
    local function timeStop()
        local ok,n,c=pcall(function()
            local chitin=rawget(g,'EEex_EngineGlobal_CBaldurChitin')
            local engine=rawget(g,'EngineGlobals')
            if not chitin and engine then chitin=engine.g_pBaldurChitin end
            local game=chitin.m_pObjectGame
            return game.m_nTimeStop,game.m_nTimeStopCaster
        end)
        if ok and type(n)=='number' and n>0 then return type(c)=='number' and c or true,n/M.stopCount end
    end
    local function watch(tick)
        local caster=timeStop()
        if stop~=nil and caster~=stop then resumed=tick end
        if caster~=stop then stopCasts={} end
        stop=caster
    end
    -- The running Time Stop in the input of creature id's decision: who holds it and its seconds left
    -- (input.timeStop), and what the creature started in its own (input.stopCasts).
    local function stopView(input,id)
        local holder,left=timeStop()
        if holder==nil then return end
        input.timeStop={caster=holder,left=left}
        if holder==id then input.stopCasts=stopCasts[id] or {} end
    end
    local function frozen(id)
        if stop==nil or id==stop then return false end
        local target=get(id)
        if not target then return false end
        local ok,immune=pcall(function() return target.m_derivedStats.m_bImmuneToTimeStop end)
        return not (ok and type(immune)=='number' and immune~=0)
    end
    -- A finished cast whose target is frozen now waits for time to resume.
    local function wait(a,tick)
        if a.target and frozen(a.target) then
            if not a.frozen then counts.frozen=counts.frozen+1 end
            a.frozen=tick
        end
    end

    -- Whether a creature carries an effect of cast a's spell. An effect a spell lands through a
    -- sub-spell or an EFF file names that as its source (the classifier's sources).
    -- What a caster remembers of its casts on a target (key: resref:target): a hit forgets the
    -- misses, a miss counts one more and when it came (missedAt). Returns the misses.
    local function note(caster,key,hit,tick)
        local mine=memory[caster] or {}
        memory[caster]=mine
        local at=missedAt[caster] or {}
        missedAt[caster]=at
        if hit then mine[key]=nil;at[key]=nil
        else mine[key]=(mine[key] or 0)+1;at[key]=tick end
        return mine[key]
    end
    -- What id still remembers at tick: misses older than choice.missTicks are forgotten.
    local function recall(id,tick)
        local mine,at=memory[id],missedAt[id]
        if not mine then return {},{} end
        at=at or {}
        for key in pairs(mine) do
            if type(at[key])=='number' and tick-at[key]>choice.missTicks then mine[key]=nil;at[key]=nil end
        end
        return mine,at
    end
    local function carries(target,a)
        local names=type(a.sources)=='table' and a.sources or {[a.resref]=true}
        local hit=false
        for _,list in ipairs({target.m_timedEffectList,target.m_equipedEffectList}) do
            local n=0
            g.EEex_Utility_IterateCPtrList(list,function(effect)
                n=n+1
                if n>sense.maxEffects then return true end
                if names[text(effect.m_sourceRes:get())] then hit=true;return true end
            end)
            if hit then break end
        end
        return hit
    end
    -- The effect of finished casts on their targets: a target that lost hit points, became
    -- disabled by a disable, or carries an effect of the spell was hit. A defence took when a
    -- friend it was for carries its effects.
    function w2.noteInterrupt(a)
        if not a.abortedBySelf and a.castTicks and
            ((a.walk and not a.cast) or a.ended-(a.cast or a.started)<a.castTicks-M.interruptSlack) then
            if a.caster~=nil then w2.interruptAt[a.caster]=a.ended end
            return true
        end
        return false
    end
    local function outcome(a)
        local defending=a.kind=='defence'
        -- Interrupted: its casting ended before its casting time, counted from when it began. One
        -- that had to walk into range and was never seen to begin casting ended on the way.
        if w2.noteInterrupt(a) then
            counts.interrupted=counts.interrupted+1;return
        end
        if a.kind=='removal' then
            -- An enemy it was for that lost effects, skins, images or its invisibility, or is gone.
            -- A dispel that rolls teaches the group what stayed of each enemy's spells (learned:
            -- the enemies it was judged on).
            local took,learned=0,0
            local enemies=type(a.hits)=='table' and a.hits or {}
            for _,id in ipairs(enemies) do
                local before=type(a.before)=='table' and a.before[id]
                if before then
                    local object=get(id)
                    if not object then took=took+1
                    else
                        local now=shown(object,a.ended)
                        if (now.effects and before.effects and now.effects<before.effects) or (now.skins or 0)<(before.skins or 0)
                            or (now.mirror or 0)<(before.mirror or 0) or (targeting.has(before.state,UNSEEN) and
                            not targeting.has(now.state,UNSEEN)) then took=took+1 end
                        if a.at and before.sources and now.sources then
                            if not dispels[id] then
                                if dispelCount>=M.cacheLimit then dispels,dispelCount={},0 end
                                dispelCount=dispelCount+1
                            end
                            dispels[id]=removal.learn(dispels[id],before.sources,now.sources,a.at,
                                type(a.lands)=='table' and a.lands[id] or nil)
                            learned=learned+1
                        end
                    end
                end
            end
            if took>0 then counts.stripped=counts.stripped+1 else counts.unstripped=counts.unstripped+1 end
            record({kind='strip',tick=a.ended,member=a.caster,spell=a.resref,mode=a.mode,enemies=#enemies,took=took,
                at=a.at,learned=a.at and learned or nil})
            return
        end
        if M.CARE[a.kind] then
            local helped=0
            local friends=type(a.hits)=='table' and a.hits or {}
            for _,id in ipairs(friends) do
                local friend=get(id)
                local before=type(a.before)=='table' and a.before[id]
                if friend and before then
                    local now=sense.actor(g,friend)
                    if M.careHelped(g,friend,before,now,a.ended) then helped=helped+1 end
                end
            end
            if helped>0 then counts.cared=counts.cared+1 else counts.uncared=counts.uncared+1 end
            record({kind='care',tick=a.ended,member=a.caster,spell=a.resref,castKind=a.kind,mode=a.mode,
                friends=#friends,helped=helped})
            return
        end
        if a.kind=='summon' then
            -- A caster that fell since sees nothing to judge by. An ally it did not see before
            -- came from the summons when its creature file is one the spell names, or when the
            -- spell brings creatures from monster tables and it is a summoned creature. The gender
            -- alone does not tell: lab batch H's Dark Planetar is female and Animate Dead's
            -- skeletons are neither, though both came.
            local caster=get(a.caster)
            if not caster then return end
            local joined=0
            local named=idSet(a.creatures)
            local ok,now=pcall(alliesInView,caster,a.ended)
            for id,c in pairs(ok and now or {}) do
                if not (type(a.before)=='table' and a.before[id]) and
                    (named[c.resref] or (a.monsters and choice.SUMMONED[c.gender])) then joined=joined+1 end
            end
            if joined>0 then counts.conjured=counts.conjured+1 else counts.unconjured=counts.unconjured+1 end
            record({kind='conjure',tick=a.ended,member=a.caster,spell=a.resref,mode=a.mode,expected=a.count,
                joined=joined,read=ok or nil})
            return
        end
        if a.kind=='detect' then
            -- A detection (the engine's search): whether the caster sees an enemy now.
            local caster=get(a.caster)
            if not caster then return end
            local frame=sense.frame(g,caster,a.ended,false)
            local seen=frame and #frame.enemies or 0
            if seen>0 then counts.revealed=counts.revealed+1 else counts.unrevealed=counts.unrevealed+1 end
            record({kind='reveal',tick=a.ended,member=a.caster,spell=a.resref,mode=a.mode,seen=seen})
            return
        end
        if a.kind=='veil' then
            -- A veil (adapters/eeex/stealth.lua): whether the caster is invisible now.
            local caster=get(a.caster)
            if caster then hider:judge(caster,a) end
            return
        end
        if a.kind=='teleport' then
            -- A teleport (the engine's search): how far from its spot the caster stands now.
            local caster=get(a.caster)
            if not caster or type(a.point)~='table' then return end
            local off=math.floor(targeting.distance({x=caster.m_pos.x,y=caster.m_pos.y},a.point)+0.5)
            if off<=M.landSlack then counts.landed=counts.landed+1 else counts.unlanded=counts.unlanded+1 end
            record({kind='landed',tick=a.ended,member=a.caster,spell=a.resref,point=a.point,off=off})
            return
        end
        if not defending and (not a.target or a.mode~='creature') then return end
        if defending then
            local landed=0
            local friends=type(a.hits)=='table' and a.hits or {}
            for _,id in ipairs(friends) do
                local friend=get(id)
                if friend and carries(friend,a) then landed=landed+1 end
            end
            if landed>0 then counts.guarded=counts.guarded+1 else counts.unguarded=counts.unguarded+1 end
            record({kind='guard',tick=a.ended,member=a.caster,spell=a.resref,mode=a.mode,friends=#friends,landed=landed})
            return
        end
        local target=get(a.target)
        if not target then return end
        local hit=a.hp~=nil and target.m_baseStats.m_hitPoints<a.hp
        if not hit and a.kind=='disable' then
            local t=sense.actor(g,target)
            hit=targeting.disabled(t) or targeting.charmed(t)
        end
        if not hit then hit=carries(target,a) end
        local key=a.resref..':'..a.target
        if hit then counts.hits=counts.hits+1 else counts.misses=counts.misses+1 end
        local misses=note(a.caster,key,hit,a.ended)
        record({kind='outcome',tick=a.ended,member=a.caster,spell=a.resref,target=a.target,hit=hit,misses=misses})
    end
    -- A strike whose charge is gone: whether its target lost hit points, became disabled or
    -- carries an effect of the strike. The touch spell it came from (when known) remembers it.
    local function struck(s,tick)
        strikes[s.caster]=nil
        local target=any(s.target)
        local hit=false
        if target then
            hit=s.hp~=nil and target.m_baseStats.m_hitPoints<s.hp
            if not hit and s.disable then
                local t=sense.actor(g,target)
                hit=targeting.disabled(t) or targeting.charmed(t)
            end
            if not hit then hit=carries(target,{resref=s.item,sources=s.sources}) end
        end
        if hit then counts.strikeHits=counts.strikeHits+1 else counts.strikeMisses=counts.strikeMisses+1 end
        if s.spell then note(s.caster,s.spell..':'..s.target,hit,tick) end
        record({kind='strike',tick=tick,member=s.caster,item=s.item,spell=s.spell,target=s.target,hit=hit,started=s.tick})
    end
    -- A weapon attack that is over: whether its target lost hit points meanwhile (from any hand), and
    -- the chance its first hit was a backstab when it was chosen. One that could not get to its
    -- target (stuck, M.stuck) leaves that target out of the attacker's melee choices for
    -- unreachableTicks, or until it stands within reach (situate).
    local function attacked(s,tick,stuck)
        strikes[s.caster]=nil
        local target=any(s.target)
        local hp=target and target.m_baseStats.m_hitPoints
        local hit=s.hp~=nil and type(hp)=='number' and hp<s.hp
        if hit then counts.attackHits=counts.attackHits+1 end
        if stuck then
            local marks=unreached[s.caster]
            if not marks then
                if unreachedCount>=M.cacheLimit then unreached,unreachedCount={},0 end
                marks={};unreached[s.caster]=marks;unreachedCount=unreachedCount+1
            end
            marks[s.target]={ends=tick+M.unreachableTicks,reach=s.reach}
            counts.stuck=counts.stuck+1
        end
        record({kind='attack',tick=tick,member=s.caster,item=s.item,target=s.target,hit=hit,
            lost=hit and s.hp-hp or 0,started=s.tick,backstab=s.backstab,stuck=stuck or nil,reach=s.reach})
    end

    -- Danger zones. Whether they can be read: EEex offers what M.zoneRequired names and no read
    -- has failed as a whole this session.
    local function zonesReady()
        if zoneBroken then return false end
        for _,name in ipairs(M.zoneRequired) do
            if type(rawget(g,name))~='function' then return false end
        end
        return type(rawget(g,'EEex_Projectile_Type'))=='table'
    end
    local function zoneFailed(where,err)
        counts.zoneFailures=counts.zoneFailures+1
        if not zoneError then
            zoneError=where..': '..tostring(err):sub(1,200)
            record({kind='error',where=where,error=zoneError})
        end
    end
    -- The zones of the creature's area at tick, read once a tick for each area (sense.zones), and
    -- the area's resref.
    local function zoneList(sprite,tick)
        if not zonesReady() then return {} end
        local area=sprite.m_pArea
        if area==nil then return {} end
        local key=text(area.m_resref:get())
        if zoneRead and zoneRead.tick==tick and zoneRead.area==key then return zoneRead.list,key end
        local ok,list,bad,last=pcall(sense.zones,g,area,tick,readings)
        if not ok then
            zoneBroken=true;zoneFailed('zones',list)
            return {}
        end
        if bad>0 then zoneFailed('zone',last) end
        zoneRead={tick=tick,area=key,list=list}
        return list,key
    end
    -- What one explosion of a zone delivers, classified once by its object id. The first time, a
    -- 'zone' row keeps what was read of it and whether it could be classified.
    local function zoneSpell(z)
        local c=zoneSpells[z.id]
        if c==nil then
            if zoneSpellCount>=M.cacheLimit then zoneSpells,zoneSpellCount={},0 end
            local ok,value=pcall(function()
                local record={kind='SPL',resref=valid(z.resref) and z.resref or '',name=0,flags=0,spellType=1,exclusion=0,
                    school=0,secondary=0,level=1,casting={},abilities={{form=1,flags=0,location=2,target=4,targetCount=0,
                    range=0,minLevel=1,speed=0,projectile=z.projectile,effects=z.effects}}}
                return spells.classify(record,1,reader.lookup,{level=math.max(1,z.level or 1)})
            end)
            c=ok and type(value)=='table' and value or false
            if not ok then zoneFailed('zone-spell',value) end
            zoneSpells[z.id]=c;zoneSpellCount=zoneSpellCount+1
            record({kind='zone',tick=now(),id=z.id,resref=z.resref,x=z.x,y=z.y,radius=z.radius,repeats=z.repeats,
                delay=z.delay,counter=z.counter,source=z.source,projectile=z.projectile,pro=z.pro,list=z.list,level=z.level,
                effects=#z.effects,classified=c~=false,filter=c and type(c.area)=='table' and c.area.filter or nil})
        end
        return c or nil
    end
    -- Who cast a zone, from the caster's side: 'friend', 'enemy' or 'unknown'.
    local function zoneSide(z,frame)
        if z.source==frame.self.id then return 'friend' end
        for _,a in ipairs(frame.allies) do if a.id==z.source then return 'friend' end end
        for _,e in ipairs(frame.enemies) do if e.id==z.source then return 'enemy' end end
        local object=z.source and z.source>0 and g.EEex_GameObject_Get(z.source)
        if object and g.EEex_GameObject_IsSprite(object,true) then
            local own,their=sense.side(frame.self.ea),sense.side(object.m_typeAI.m_EnemyAlly)
            if own and their then return own==their and 'friend' or 'enemy' end
        end
        return 'unknown'
    end
    -- The zones as combat-intent/zones.lua weighs them: centre, radius, the seconds between
    -- explosions, to the next one and until it is gone, who cast it, whom it spares and what one
    -- explosion does. A zone explodes every delay+1 ticks, the next time in counter+1 ticks while its
    -- explosions left (repeats) count the next one, and it is gone the tick after its last (lab
    -- batch H).
    local function zonesFor(frame,raw)
        local out={}
        local tick=1/M.ticksPerSecond
        for _,z in ipairs(raw) do
            local c=z.radius>0 and z.delay>0 and zoneSpell(z)
            if c then
                local every=(z.delay+1)*tick
                local soon=z.counter>=0 and z.counter<=z.delay and (z.counter+1)*tick or nil
                out[#out+1]={id=z.id,x=z.x,y=z.y,radius=z.radius,every=every,next=soon,
                    left=(soon or every)+(z.repeats-1)*every+tick,repeats=z.repeats,
                    side=zoneSide(z,frame),filter=type(c.area)=='table' and c.area.filter or 'all',spell=c,resref=z.resref,
                    source=z.source}
            end
        end
        return out
    end
    -- Lasting areas (combat-intent/choice.lua): what the group has seen each enemy do in zones that
    -- hurt it, by object id: the explosions it stayed for and the zones it left. insideOf, by zone
    -- object id: the area it lies in and each enemy last seen inside it while it hurt the enemy and
    -- the enemy could walk, with the zone's explosions left then. Both live only in this session:
    -- object ids are the session's own, so a load forgets them (invalidate).
    local function tally(id,what,n)
        local s=stays[id]
        if not s then
            if stayCount>=M.cacheLimit then stays,stayCount={},0 end
            s={stay=0,left=0};stays[id]=s;stayCount=stayCount+1
        end
        s[what]=s[what]+n
        if what=='stay' then counts.stayed=counts.stayed+n else counts.left=counts.left+n end
    end
    -- What the group has seen, for a decision's input: its enemies in zones (stays), dispels at
    -- them (dispels), and the game's difficulty (1 to 5).
    local function lore(input)
        input.stays,input.dispels,input.difficulty=stays,dispels,difficulty()
        M.encounterInput(input)
        return input
    end
    -- Forgets the zones of area that are gone (not in present).
    local function forget(area,present)
        for id,v in pairs(insideOf) do
            if v.area==area and not present[id] then insideOf[id]=nil;insideCount=insideCount-1 end
        end
    end
    -- What the creature sees its enemies do in the zones of its area, at most once every lookTicks
    -- for each area: an enemy inside a zone that hurts it (zones.hit, with its marks for the zones'
    -- SPLPROT conditions, the creature as the other creature) and able to walk stayed for each
    -- explosion since it was last seen inside, and left the zone when next seen outside while the
    -- zone is still there. Fair play: only enemies the creature perceives count.
    local function look(sprite,tick,family)
        local raw,area=zoneList(sprite,tick)
        if not area or (lookedAt[area] and tick>=lookedAt[area] and tick-lookedAt[area]<M.lookTicks) then return end
        lookedAt[area]=tick
        if #raw==0 then forget(area,{});return end
        local frame=sense.frame(g,sprite,tick,true,readings)
        if not frame or sense.side(frame.self.ea)~='evil' or #frame.enemies==0 then return end
        local list=zonesFor(frame,raw)
        local wanted={}
        for _,z in ipairs(list) do spells.rows(z.spell,wanted) end
        if next(wanted)~=nil then
            local _,bad,last=sense.splprot(g,sprite,frame,wanted)
            if bad>0 then zoneFailed('zone-splprot',last) end
        end
        local input={tick=tick,family=family,frame=frame,zones=list,mind=mindFor(sprite,family)}
        local present={}
        for _,z in ipairs(list) do
            present[z.id]=true
            local inside=insideOf[z.id]
            for _,e in ipairs(frame.enemies) do
                if type(e)=='table' and e.id~=nil and targeting.alive(e) then
                    local was=inside and inside.who[e.id]
                    if zones.rooted(e) then
                        if was then inside.who[e.id]=nil end
                    elseif zones.inside(z,e) then
                        if zones.hit(input,z,e,true)>0 then
                            if was and z.repeats<was then tally(e.id,'stay',was-z.repeats) end
                            if not inside then
                                if insideCount>=M.cacheLimit then insideOf,insideCount={},0 end
                                inside={area=area,who={}};insideOf[z.id]=inside;insideCount=insideCount+1
                            end
                            inside.who[e.id]=z.repeats
                        end
                    elseif was then
                        tally(e.id,'left',1);inside.who[e.id]=nil
                    end
                end
            end
        end
        forget(area,present)
    end
    -- For the choice record: the zones around the caster as the choice weighed them for its cast
    -- (zones.explain), nil without any.
    local function zoneView(input,d)
        local cast=(type(d.speed)=='number' and d.speed or 0)*zones.speedSeconds
        if cast<=0 or d.use or not zones.active(input) then return nil end
        local rows=zones.explain(input,cast)
        return #rows>0 and rows or nil
    end
    -- Whether a point lies in one of the zones read, or at their edge.
    local function inZone(raw,x,y)
        for _,z in ipairs(raw) do
            if targeting.distance(z,{x=x,y=y})<=z.radius+zones.margin then return true end
        end
        return false
    end
    -- What zones weigh about the caster itself: its saves, resistances, protections and IDS values
    -- (whether it is webbed or entangled comes with every frame), and its marks for the SPLPROT
    -- conditions of the zones' spells (as their receiver, with the zone's caster as the other
    -- creature).
    local function ready(sprite,frame,list,projectiles)
        local self=frame.self
        local ok,err=pcall(sense.details,g,sprite,self)
        if not ok then zoneFailed('zone-self',err) end
        for _,src in ipairs({list,projectiles}) do
            for _,z in ipairs(type(src)=='table' and src or {}) do
                local wanted={}
                spells.rows(z.spell,wanted)
                if next(wanted)~=nil then
                    local source=z.source and get(z.source) or sprite
                    local _,bad,last=sense.mark(g,self,sprite,source or sprite,wanted)
                    if bad>0 then zoneFailed('zone-splprot',last) end
                end
            end
        end
    end
    -- Where a way out ends: its point, else the next of its exits, moved to the nearest open spot
    -- of the area's search map where the creature fits (its personal space), as long as that still
    -- lies outside every zone it leaves. A move whose worth was weighed for its own spot (M.SPOTS)
    -- takes such a spot only within snapSlack of the one asked for. Without the search map the point
    -- itself is walked to.
    local function walkable(object,decision)
        local nearest=rawget(g,'EEex_Area_GetNearestOpenPosition')
        local spaceOf=rawget(g,'EEex_Sprite_GetPersonalSpace')
        local space
        if type(nearest)=='function' and type(spaceOf)=='function' then
            local ok,value=pcall(spaceOf,object)
            if ok and type(value)=='number' then space=value
            else zoneFailed('zone-space',ok and 'personal space '..tostring(value) or value) end
        end
        local points={decision.point}
        for _,p in ipairs(type(decision.exits)=='table' and decision.exits or {}) do points[#points+1]=p end
        for _,p in ipairs(points) do
            if type(p)=='table' and whole(p.x) and whole(p.y) then
                local x,y=p.x,p.y
                if space then
                    local ok,a,b=pcall(nearest,object.m_pArea,x,y,space)
                    if ok and type(a)=='number' and type(b)=='number' then x,y=math.floor(a),math.floor(b)
                    elseif not ok then zoneFailed('zone-nearest',a) end
                end
                local clear=whole(x) and whole(y)
                for _,z in ipairs(type(decision.zones)=='table' and decision.zones or {}) do
                    if targeting.distance(z,{x=x,y=y})<=z.radius then clear=false end
                end
                if clear and M.SPOTS[decision.kind] and targeting.distance(p,{x=x,y=y})>M.snapSlack then clear=false end
                if clear then return {x=x,y=y} end
            end
        end
    end
    -- A way out that is over: whether the creature stands outside every zone it left. A step away
    -- from melee enemies that is over: where it ended and how close the nearest enemy it sees
    -- stands then. A walk behind an enemy that is over: whether the creature stands behind it now
    -- (nil while the enemy's facing is unknown or it is gone), is still hidden, and how far from it.
    -- Each row says why a walk that went around something or fell short of its spot was blocked
    -- (blocked: 'detour' or 'short', walker:holding).
    local function moved(m,sprite,tick,why)
        moves[sprite.m_id]=nil
        local at={x=sprite.m_pos.x,y=sprite.m_pos.y}
        if m.flank then
            local self=sense.actor(g,sprite)
            local target=get(m.flank)
            local enemy=target and sense.actor(g,target)
            counts.flanked=counts.flanked+1
            record({kind='flanked',tick=tick,member=sprite.m_id,target=m.flank,to=m.point,at=at,took=tick-m.tick,
                behind=enemy and backstab.behind(self,enemy) or nil,hidden=backstab.hidden(self),
                near=enemy and math.floor(targeting.distance(enemy,at)+0.5) or nil,blocked=why})
            return
        end
        if m.kite or m.position then
            local frame=sense.frame(g,sprite,tick,false)
            local near=math.huge
            for _,e in ipairs(frame and frame.enemies or {}) do near=math.min(near,targeting.distance(e,at)) end
            near=near<math.huge and math.floor(near+0.5) or nil
            if m.kite then
                counts.kited=counts.kited+1
                record({kind='kited',tick=tick,member=sprite.m_id,to=m.point,at=at,took=tick-m.tick,near=near,
                    blocked=why})
            else
                counts.positioned=counts.positioned+1
                record({kind='positioned',tick=tick,member=sprite.m_id,to=m.point,at=at,took=tick-m.tick,near=near,
                    cast=m.position~=true and m.position or nil,blocked=why})
            end
            return
        end
        if m.kind=='dodge' then
            record({kind='dodged',tick=tick,member=sprite.m_id,to=m.point,at=at,took=tick-m.tick})
            return
        end
        local out=true
        for _,z in ipairs(m.zones) do if targeting.distance(z,at)<=z.radius then out=false end end
        if out then counts.escaped=counts.escaped+1 else counts.unescaped=counts.unescaped+1 end
        record({kind='escaped',tick=tick,member=sprite.m_id,to=m.point,at=at,out=out,took=tick-m.tick})
    end
    -- Walks to a point while they last, when each creature last stepped away, and the moves it found
    -- no open way for (see the top: blocked moves). decide reaches them through this one table: Lua
    -- 5.1 gives a function 60 upvalues at most, and decide has that many.
    local walker={}
    -- Blocks a move of M.SPOTS for creature id at tick (kind; target, the enemy of a walk behind one;
    -- why: 'snap' when no open spot lies near its own, 'detour' when its walk went around something),
    -- with a 'blocked' row.
    local function block(id,kind,target,tick,why)
        local b=blockedAt[id]
        if not b then
            if blockedCount>=M.cacheLimit then blockedAt,blockedCount={},0 end
            blockedCount=blockedCount+1
            b={flank={}}
            blockedAt[id]=b
        end
        if kind=='flank' then
            if target==nil then return end
            b.flank[target]=tick
        else b[kind]=tick end
        counts.blocked=counts.blocked+1
        record({kind='blocked',tick=tick,member=id,move=kind,target=target,why=why})
    end
    -- The moves creature id found no open way for within blockedTicks of tick, as the choice reads
    -- them (input.blocked), or nil.
    function walker:blocked(id,tick)
        local b=blockedAt[id]
        if not b then return nil end
        local function fresh(t) return type(t)=='number' and tick>=t and tick-t<M.blockedTicks end
        local out
        if fresh(b.kite) then out=out or {};out.kite=true end
        if fresh(b.position) then out=out or {};out.position=true end
        for target,t in pairs(b.flank) do
            if fresh(t) then out=out or {};out.flank=out.flank or {};out.flank[target]=true end
        end
        return out
    end
    -- When creature id last stepped away from melee enemies (input.kited).
    function walker:kited(id) return kited[id] end
    -- Whether decision is a move of M.SPOTS with no open spot near its own or its exits' (walkable):
    -- then that move is blocked for the creature.
    function walker:blocks(sprite,decision,tick)
        if type(decision)~='table' or not M.SPOTS[decision.kind] or walkable(sprite,decision) then return false end
        block(sprite.m_id,decision.kind,decision.target,tick,'snap')
        return true
    end
    -- Whether the creature's walk to a point goes on: while it walks it (a flank also while it takes
    -- up its weapon), or moveGrace ticks until it starts, within its limit, a walk into position only
    -- until the casting aura is about to free, and a move of M.SPOTS only while it does not go around
    -- something (M.detour). Once over it is judged (moved); a move of M.SPOTS that went around
    -- something or, over otherwise than by the aura, fell short of its spot (M.short) is blocked.
    function walker:holding(sprite,id,tick)
        local m=moves[id]
        if not m then return false end
        local doing=sprite.m_curAction.m_actionID
        if doing==M.MOVE and not m.walking then m.walking=tick end
        local at={x=sprite.m_pos.x,y=sprite.m_pos.y}
        local spots=M.SPOTS[m.kind]
        local detour=spots and M.detour(m,at,tick)
        local aura=m.position and M.auraLeft(g.EEex_Sprite_GetCastTimer(sprite))<=choice.auraLead
        if not detour and not aura and tick-m.tick<m.limit and
            (doing==M.MOVE or (m.flank and doing==M.SELECT) or tick-m.tick<M.moveGrace) then
            return true
        end
        local why=detour and 'detour' or (spots and not aura and M.short(m,at) and 'short') or nil
        if why then
            counts.detours=counts.detours+1
            block(id,m.kind,m.flank,tick,why)
        end
        moved(m,sprite,tick,why)
        return false
    end
    -- Wit: whether a rage runs on the creature (frame entry self: raging).
    local function rage(sprite,self)
        local state=rawget(g,'EEex_Sprite_GetSpellState')
        if type(state)~='function' then return end
        for _,n in ipairs(M.rageStates) do
            local ok,on=pcall(state,sprite,n)
            if ok and on then self.raging=true;return end
        end
    end
    -- Whether the pain drives a dull creature out of the zones (list) that hurt it where it stands
    -- (see the top): one draw each time its hit points have dropped since it was last looked at
    -- while a zone hurts it; once driven out it leaves until no zone hurts it there. A 'pain' row
    -- logs each draw.
    local function pain(sprite,frame,list,m,tick)
        if type(m)~='table' or m.wit~='dull' then return false end
        local id=sprite.m_id
        if m.painless then pained[id]=nil;return false end
        local hp=frame.self.hp
        local last=hurts[id]
        if last==nil then
            if hurtCount>=M.cacheLimit then hurts,hurtCount={},0 end
            hurtCount=hurtCount+1
        end
        hurts[id]=hp
        if not zones.harmed({tick=tick,frame=frame,zones=list,mind=m}) then pained[id]=nil;return false end
        if pained[id] then return true end
        if type(last)=='number' and type(hp)=='number' and hp<last then
            local chance=zones.painChance(frame.self,m.danger)
            local leaves=rng:nextInt(1,1000)<=math.floor(chance*1000+0.5)
            counts.pains=counts.pains+1
            record({kind='pain',tick=tick,member=id,hp=hp,lost=last-hp,chance=chance,leaves=leaves})
            if leaves then pained[id]=tick;return true end
        end
        return false
    end
    -- The decision for a way out (combat-intent/zones.lua's option).
    local function escaping(d,frame,id,tick,family,how,m)
        local response=M.response(d)
        if not response then return decline('bad-response') end
        counts.claims=counts.claims+1;counts.escapes=counts.escapes+1
        record({kind='choice',tick=tick,member=id,family=family,spell=d.resref,castKind=d.kind,mode=d.mode,point=d.point,
            score=d.score,worth=d.worth,walk=d.walk,how=how,zones=#d.zones,forced=d.forced,
            wit=type(m)=='table' and m.wit or nil})
        if director then director:release(id,tick) end
        return {own=true,response=response,spell=d.resref,kind='escape',mode=d.mode,point=d.point,exits=d.exits,
            zones=d.zones,walk=d.walk,hits={}}
    end
    -- A way out of a zone that hurts the creature where it stands (combat-intent/zones.lua's
    -- option), the frame it was found on and the creature's profile, or nil.
    local function exit(sprite,tick,family)
        local raw=zoneList(sprite,tick)
        if #raw==0 or not inZone(raw,sprite.m_pos.x,sprite.m_pos.y) then return nil end
        local frame=sense.frame(g,sprite,tick,false)
        if not frame or sense.side(frame.self.ea)~='evil' then return nil end
        local list=zonesFor(frame,raw)
        if #list==0 then return nil end
        ready(sprite,frame,list)
        rage(sprite,frame.self)
        local m=mindFor(sprite,family)
        local input={tick=tick,family=family,frame=frame,zones=list,mind=m}
        input.pained=pain(sprite,frame,list,m,tick)
        return zones.escape(input),frame,m
    end
    -- While the creature waits, or with no enemy in sight: that way out as the decision.
    local function flee(sprite,id,tick,family)
        local d,frame,m=exit(sprite,tick,family)
        if not d then return nil end
        return escaping(d,frame,id,tick,family,'flee',m)
    end
    -- For api:zones: whether the engine weighs zones for creature id now (see there).
    local function weighs(id,family)
        local sprite=get(id)
        if not sprite or sense.side(sprite.m_typeAI.m_EnemyAlly)~='evil' then return false end
        local action=sprite.m_curAction.m_actionID
        local s=strikes[id]
        local held=pending[id] or (s and M.ATTACKS[action] and s)
        local cast=running[id]
        local tick=now()
        -- A dull creature sees no zone: SCS's cloud blocks stand aside, and it stays until the pain
        -- drives it out (flee, or SCS's escape breaking its own action).
        local dull=mindFor(sprite,family).wit=='dull'
        if not held and not targeting.CASTS[action] then
            -- With no enemy in sight the engine takes the round only to lead the creature out of
            -- a zone that hurts it (its claim then does, through flee); else SCS's own escapes,
            -- runs from a marker and stand-still run (lab batches H7 and H8: SCS's run from a
            -- Cloudkill's marker left mages that saw no enemy standing in an Incendiary Cloud for
            -- 34 to 38 seconds).
            if dull then return true end
            local frame=sense.frame(g,sprite,tick,false)
            if frame and #frame.enemies>0 then return true end
            return exit(sprite,tick,family)~=nil
        end
        if dull then return not pained[id] end
        local known=(held and held.known) or (cast and targeting.CASTS[action] and cast.known) or {}
        local fresh={}
        for _,z in ipairs(zoneList(sprite,tick)) do
            if not known[z.id] and inZone({z},sprite.m_pos.x,sprite.m_pos.y) then fresh[#fresh+1]=z end
        end
        if #fresh==0 then return true end
        local frame=sense.frame(g,sprite,tick,false)
        if not frame then return false end
        local list=zonesFor(frame,fresh)
        if #list==0 then return true end
        ready(sprite,frame,list)
        return not zones.harmed({tick=tick,family=family,frame=frame,zones=list,mind=mindFor(sprite,family)})
    end

    local function judge(tick)
        watch(tick)
        for id,a in pairs(running) do
            local sprite=get(id)
            local action=sprite and sprite.m_curAction
            local ours=action and M.CASTS[action.m_actionID] and text(action.m_string1.m_pchData:get())==a.resref
            if not ours then
                if sprite then M.castBegan(a,g.EEex_Sprite_GetCastTimer(sprite),tick) end
                a.ended=tick;running[id]=nil;w2.noteInterrupt(a);wait(a,tick)
                if #judging<M.judgeLimit then judging[#judging+1]=a end
            end
        end
        local keep={}
        for _,a in ipairs(judging) do
            wait(a,tick)
            -- outcomeTicks count from the cast's end, or from when time resumed for a target a
            -- Time Stop froze.
            local from=a.ended
            if a.frozen then
                from=math.max(from,a.frozen)
                if resumed and resumed>=a.frozen then from=math.max(from,resumed) end
            end
            if tick<a.ended then
            elseif tick-from>=M.outcomeTicks then outcome(a)
            else keep[#keep+1]=a end
        end
        judging=keep
    end

    -- The fight as the group knows it, for how long it will likely last (combat-intent/threat.lua's
    -- rest; choice input.fight): the creature's frame with the members of its group and the living
    -- enemies of the group's picture (plan.inPlay) that the frame lacks. Lab batch J, run 4: at the
    -- start the group's fighter saw 2 of the party's 7 (the rest stood farther off or invisible) and
    -- counted the fight at 13 seconds; it lasted 120. Each such creature is read as an enemy in sight
    -- is (sense.actor, its IDS values and level, its weapon), at most once in knownTicks, and counts on
    -- the side it stands on now; one that cannot be read counts not at all. Nil outside a group or
    -- with nothing to add.
    local outside,outsideCount={},0
    local function fightFor(sprite,frame,plan,tick)
        if not director or type(plan)~='table' then return nil end
        local present={[frame.self.id]=true}
        for _,a in ipairs(frame.allies) do present[a.id]=true end
        for _,e in ipairs(frame.enemies) do present[e.id]=true end
        local ids={}
        for _,m in ipairs(director:group(frame.self.id,tick)) do
            if not present[m.id] then present[m.id]=true;ids[#ids+1]=m.id end
        end
        for key in pairs(type(plan.inPlay)=='table' and plan.inPlay or {}) do
            if not present[key] then present[key]=true;ids[#ids+1]=key end
        end
        if #ids==0 then return nil end
        table.sort(ids)
        local fight={self=frame.self,allies={},enemies={}}
        for _,a in ipairs(frame.allies) do fight.allies[#fight.allies+1]=a end
        for _,e in ipairs(frame.enemies) do fight.enemies[#fight.enemies+1]=e end
        local side=sense.side(frame.self.ea)
        for _,key in ipairs(ids) do
            local k=outside[key]
            if not k or tick<k.tick or tick-k.tick>=M.knownTicks then
                local object=get(key)
                local entry=false
                if object then
                    local ok,value=pcall(function()
                        local e=sense.actor(g,object)
                        sense.identity(g,object,e)
                        e.attack=sense.attack(g,object,reader)
                        return e
                    end)
                    if ok then entry=value
                    else
                        counts.fightFailures=counts.fightFailures+1
                        if not fightError then
                            fightError=tostring(value):sub(1,200)
                            record({kind='error',where='fight',error=fightError})
                        end
                    end
                end
                if not k then
                    if outsideCount>=M.cacheLimit then outside,outsideCount={},0 end
                    outsideCount=outsideCount+1
                end
                k={tick=tick,entry=entry}
                outside[key]=k
            end
            local e=k.entry
            if e then
                local other=sense.side(e.ea)
                if other==side then fight.allies[#fight.allies+1]=e
                elseif other~=nil then fight.enemies[#fight.enemies+1]=e end
            end
        end
        return fight
    end

    -- What the creature knows of the fight beyond its frame, added to it: its ready spells' SPLPROT
    -- marks, what protects each friend and the weapons around (sense.defend), what a removal could
    -- take from each enemy, the enemies' casts that damage can break (casts), its own Improved
    -- Alacrity, THAC0, touch charge, magic weapon slot, casting aura and weapon, the enemies its
    -- melee attack could not get to (unreachable), and the marks of what its hits bring (markHits). The foes out of play it readies itself for (returning) get
    -- the SPLPROT marks as the enemies in sight do: a cloud laid where a mazed foe will be back is
    -- weighed on it. Returns the fight as the group knows it (fightFor, with the group's plan).
    local justPrebuffed={}
    local function mergeSpan(cur,span)
        local s=type(span)=='number' and span or 60
        return type(cur)=='number' and math.max(cur,s) or (cur or s)
    end
    local function mergeJustPrebuffed(id,tick,selfView,grd)
        local jp=justPrebuffed[id]
        if not jp then return end
        if tick<jp.tick or tick-jp.tick>2 then justPrebuffed[id]=nil;return end
        if type(grd)~='table' then return end
        grd.recast=grd.recast or {}
        grd.sources=grd.sources or {}
        grd.kinds=grd.kinds or {}
        local copiedRoles=false
        for _,entry in ipairs(jp.entries) do
            grd.recast[entry.resref]=mergeSpan(grd.recast[entry.resref],entry.span)
            grd.sources[entry.resref]=true
            local pk=entry.protection and entry.protection.kinds or {}
            local bk=entry.buff and entry.buff.kinds or {}
            for k in pairs(pk) do grd.kinds[k]=mergeSpan(grd.kinds[k],entry.span) end
            for k in pairs(bk) do grd.kinds[k]=mergeSpan(grd.kinds[k],entry.span) end
            if entry.protection then
                if not copiedRoles then
                    local oldRoles=type(grd.roles)=='table' and grd.roles or {}
                    local newRoles={}
                    for k,v in pairs(oldRoles) do newRoles[k]=v end
                    local oldProt=type(newRoles.protection)=='table' and newRoles.protection or {}
                    local newProt={kinds={},weapons={}}
                    for k,v in pairs(oldProt) do
                        if k~='kinds' and k~='weapons' then newProt[k]=v end
                    end
                    for k,v in pairs(type(oldProt.kinds)=='table' and oldProt.kinds or {}) do newProt.kinds[k]=v end
                    for k,v in pairs(type(oldProt.weapons)=='table' and oldProt.weapons or {}) do newProt.weapons[k]=v end
                    newRoles.protection=newProt
                    grd.roles=newRoles
                    copiedRoles=true
                end
                local np=grd.roles.protection
                for k in pairs(pk) do np.kinds[k]=true end
                for k,v in pairs(type(entry.protection.weapons)=='table' and entry.protection.weapons or {}) do
                    if type(v)=='number' and type(np.weapons[k])=='number' then
                        np.weapons[k]=math.max(np.weapons[k],v)
                    else
                        np.weapons[k]=v
                    end
                end
            end
            if pk.stoneskin then
                if type(selfView)=='table' then selfView.skins=math.max(selfView.skins or 0,4) end
                grd.stoneskins=math.max(grd.stoneskins or 0,4)
            end
            if pk.mirror then
                if type(selfView)=='table' then selfView.mirror=math.max(selfView.mirror or 0,4) end
                grd.mirror=math.max(grd.mirror or 0,4)
            end
        end
    end

    local function situate(sprite,frame,rows,tick,returning,plan)
        mark(sprite,frame,rows)
        if returning then mark(sprite,{enemies=returning},rows) end
        local bad,last=sense.defend(g,frame,tick,reader,effectsOf,readings)
        if bad>0 then
            counts.guardFailures=counts.guardFailures+bad
            if not guardError then
                guardError=tostring(last):sub(1,200)
                record({kind='error',where='guard',error=guardError})
            end
        end
        mergeJustPrebuffed(sprite.m_id,tick,frame.self,frame.self.guard)
        -- What a removal could take from each enemy and what it carries, read only when a ready
        -- spell removes or weakens; an enemy whose effects cannot be read keeps none (its removal
        -- is worth nothing, a debuff counts on it in full).
        if strips(rows) then
            for _,e in ipairs(frame.enemies) do
                local object=get(e.id)
                if object then
                    local ok,value=pcall(sense.wards,g,object,tick,single)
                    if ok then e.wards=value
                    else
                        counts.wardFailures=counts.wardFailures+1
                        if not wardError then
                            wardError=tostring(value):sub(1,200)
                            record({kind='error',where='wards',error=wardError})
                        end
                    end
                end
            end
        end
        casts(frame,tick)
        if g.EEex_Sprite_GetStat(sprite,M.alacrityStat)>0 then frame.self.alacrity=true end
        frame.self.thac0=sense.thac0(g,sprite)
        frame.self.charge=chargeIn(sprite,rows)
        lastCharge=frame.self.charge and frame.self.charge.item or nil
        frame.self.magicItem=held(sprite)~=nil
        -- Seconds until the casting aura frees: casts wait for it (combat-intent/choice.lua). Under
        -- Improved Alacrity (aura cleansing) it holds no cast back.
        frame.self.aura=not frame.self.alacrity and math.max(M.auraLeft(g.EEex_Sprite_GetCastTimer(sprite)),
            opener.auraLeft and opener.auraLeft(sprite.m_id,tick) or 0) or 0
        -- The enemies its melee attack could not get to (attacked): out of its melee choices until
        -- that mark ends, while they stand beyond a swing's reach of it (combat-intent/weapons.lua).
        local marks=unreached[sprite.m_id]
        if marks then
            local set
            for _,e in ipairs(frame.enemies) do
                local m=marks[e.id]
                if m and tick<m.ends and targeting.distance(frame.self,e)>M.swingReach(m.reach) then
                    set=set or {};set[e.id]=true
                end
            end
            for target,m in pairs(marks) do if tick>=m.ends then marks[target]=nil end end
            if next(marks)==nil then unreached[sprite.m_id]=nil;unreachedCount=unreachedCount-1 end
            frame.self.unreachable=set
        end
        -- A weapon that cannot be read leaves the caster without a weapon attack, nothing more; the
        -- game's tables that cannot be read leave it with the one in hand.
        local read,err=pcall(function()
            local own,others,missing=sense.arsenal(g,sprite,reader)
            frame.self.apr=own.apr
            frame.self.weapon=arms(own)
            local list={}
            for _,a in ipairs(others) do list[#list+1]=arms(a) end
            frame.self.arsenal=list
            local dispel=M.hasDispelArrow(frame.self)
            local blast=carriesAmmo(frame.self,'AROW06')
            if dispel or blast then
                for _,arm in ipairs(choice.arsenal(frame.self)) do
                    if arm.ammo then arm.quiver=arrowSlot(sprite,arm) end
                end
                if blast then blastGuards(sprite,frame) end
            end
            if dispel then
                for _,e in ipairs(frame.enemies) do
                    local target=get(e.id)
                    local ok,reason,rank=pcall(dispelArrow.inspect,g,target,tick,single)
                    e.arrowRank=ok and rank or false
                    if not ok then
                        counts.wardFailures=counts.wardFailures+1
                        if not wardError then
                            wardError=tostring(reason):sub(1,200)
                            record({kind='error',where='arrow',error=wardError})
                        end
                    end
                end
            end
            if missing and not tableError then
                tableError=tostring(missing):sub(1,200)
                record({kind='error',where='tables',error=tableError})
            end
            if own.item then armsRow(sprite,own,list,tick) end
        end)
        if not read then
            counts.weaponFailures=counts.weaponFailures+1
            if not weaponError then
                weaponError=tostring(err):sub(1,200)
                record({kind='error',where='weapon',error=weaponError})
            end
        end
        markHits(sprite,frame)
        return fightFor(sprite,frame,plan,tick)
    end

    -- With no enemy in sight: a thief's hide or a monster's veil (adapters/eeex/stealth.lua), else the
    -- engine's search (adapters/eeex/search.lua) as the gate's decision, or nil, and the creature's own
    -- life goes on ('no-enemy' without a clue, 'given-up'). A hide is the game's Hide(), held while the
    -- creature tries (prepare). A veil, its innate invisibility cast at itself, is cast like the
    -- engine's other casts and so is a detection, and a teleport to the nearest open spot (prepare);
    -- a walk goes to the nearest open spot (prepare); a look holds.
    local function seek(sprite,frame,id,tick,family,rows,carried,m)
        local own=orderBook[text(sprite.m_resref:get())]
        local h=hider:decide(sprite,frame,tick,m,own,rows)
        if h then
            if director then director:release(id,tick) end
            if h.kind=='veil' then
                local response=M.response({resref=h.resref,self=true})
                if not response then return decline('bad-response') end
                counts.claims=counts.claims+1
                local speed=type(h.speed)=='number' and h.speed>0 and h.speed or 0
                return {own=true,response=response,spell=h.resref,kind='veil',mode='self',self=true,hits={},
                    castTicks=speed*M.speedTicks,cover=speed*M.speedTicks+M.coverSlack,improved=h.improved,
                    recharge=h.recharge,wit=h.wit,tactical=h.tactical,ordered=h.ordered}
            end
            return {own=true,response='Hide()',kind='hide',skill=h.skill,wit=h.wit,tactical=h.tactical,ordered=h.ordered}
        end
        local raw=zoneList(sprite,tick)
        local zList=#raw>0 and zonesFor(frame,raw) or {}
        if #zList>0 then ready(sprite,frame,zList);rage(sprite,frame.self) end
        local zInput=#zList>0 and {tick=tick,family=family,frame=frame,zones=zList,mind=m} or nil
        local function pointBlocked(p) return zInput~=nil and zones.blocksPoint(zInput,p) end
        local function walkBlocked(p) return zInput~=nil and zones.blocksWalk(zInput,p) end
        local d,why=seeker:decide(sprite,frame,tick,family,m,rows,carried,pointBlocked,own,walkBlocked)
        if not d then return decline(why=='given-up' and 'given-up' or 'no-enemy') end
        if director then director:release(id,tick) end
        if d.kind=='look' then return still() end
        -- The rogue's detection mode works on itself: the enemy it is for (aim) is no target, which
        -- prepare would find invisible and skip.
        if d.kind=='modal' then return {own=true,response='FindTraps()',kind='modal',clue=d.clue,aim=d.target} end
        if d.kind=='detect' then
            local response=M.response({resref=d.resref,self=d.self,point=d.point,use=d.item})
            if not response then return decline('bad-response') end
            counts.claims=counts.claims+1
            local spell
            for _,row in ipairs(rows) do if row.resref==d.resref then spell=row.spell end end
            return {own=true,response=response,spell=d.resref,kind='detect',mode=d.self and 'self' or 'point',point=d.point,
                self=d.self,hits={},castTicks=spell and type(spell.speed)=='number' and spell.speed*M.speedTicks or nil,
                use=d.item,cover=(type(d.speed)=='number' and d.speed>0 and d.speed or 0)*M.speedTicks+M.coverSlack}
        end
        if d.kind=='teleport' then
            local response=M.response({resref=d.resref,point=d.point})
            if not response then return decline('bad-response') end
            counts.claims=counts.claims+1
            return {own=true,response=response,spell=d.resref,kind='teleport',mode='point',point=d.point,hits={},
                castTicks=type(d.speed)=='number' and d.speed*M.speedTicks or nil,
                cover=(type(d.speed)=='number' and d.speed>0 and d.speed or 0)*M.speedTicks+M.coverSlack,
                clue=d.clue,aim=d.target,innate=d.innate}
        end
        if d.kind=='door' then
            return {own=true,response=M.doorResponse(d.point,d.behind,d.way,d.spell),kind='door',door=d.door,point=d.point,
                behind=d.behind,toward=d.toward,clue=d.clue,target=d.target,way=d.way,spell=d.spell}
        end
        return {own=true,response='MoveToPoint(['..d.point.x..'.'..d.point.y..'])',kind=d.kind,point=d.point,
            clue=d.clue,target=d.target,gaveUp=d.gaveUp,guard=d.guard,key=d.key}
    end

    -- The designer's openers (orders.opener), in one table so that decide stays within Lua's limit of
    -- upvalues. opener.of: the opener of creature id with orders own at tick, for the choice: its steps
    -- and the one it takes next, from orders.openerFrom's difficulty up, for orders.openerSeconds from
    -- its first ask here; nil once that is over, all its steps are taken, or without one.
    local function spendSlot(sprite,spendResref)
        if type(spendResref)~='string' or spendResref=='' then return true end
        local target=spendResref:upper()
        for _,list in ipairs(creature.lists) do
            local field,levels=list[2],list[3]
            local refList=sprite[field]
            if refList and refList.getReference then
                for level=0,levels-1 do
                    local spent=false
                    g.EEex_Utility_IterateCPtrList(refList:getReference(level),function(spell)
                        if text(spell.m_spellId:get())==target and type(spell.m_flags)=='number' and spell.m_flags%2==1 then
                            spell.m_flags=spell.m_flags-1
                            spent=true
                            return true
                        end
                    end)
                    if spent then return true end
                end
            end
        end
        return false
    end
    -- Casts castResref at once through opcode 146/148 and spends one memorized spendResref first.
    -- Returns whether it cast and whether the slot was spent (a cast that failed after the spend
    -- must not be paid for twice).
    local function instantCast(sprite,castResref,spendResref,point)
        local apply=rawget(g,'EEex_GameObject_ApplyEffect')
        if type(apply)~='function' then return false,false end
        local castUpper=castResref:upper()
        local splRec=reader.get('SPL',castUpper)
        if not splRec then return false,false end
        local spent=false
        if spendResref and spendResref~='' then
            if not spendSlot(sprite,spendResref) then return false,false end
            spent=true
        end
        local firstAb=type(splRec.abilities)=='table' and splRec.abilities[1]
        local usePoint=point~=nil or (type(firstAb)=='table' and firstAb.target==4)
        local px=point and point.x or sprite.m_pos.x
        local py=point and point.y or sprite.m_pos.y
        local ok=pcall(apply,sprite,{
            effectID=usePoint and 148 or 146,
            targetType=1,
            effectAmount=0,
            dwFlags=1,
            durationType=1,
            res=castUpper,
            sourceID=sprite.m_id,
            sourceTarget=usePoint and -1 or sprite.m_id,
            sourceX=sprite.m_pos.x,
            sourceY=sprite.m_pos.y,
            targetX=px,
            targetY=py,
            noSave=1,
            immediateResolve=1,
        })
        return ok,spent
    end
    local function nativePrebuffs()
        return prebuffsOn and type(rawget(g,'EEex_GameObject_ApplyEffect'))=='function'
    end
    local function nativeContingencies()
        return contingenciesOn and type(rawget(g,'EEex_GameObject_ApplyEffect'))=='function'
    end
    local function displayCallout(sprite,key)
        local apply=rawget(g,'EEex_GameObject_ApplyEffect')
        if type(apply)=='function' then
            pcall(apply,sprite,{
                effectID=215,
                targetType=1,
                effectAmount=0,
                dwFlags=1,
                durationType=0,
                duration=4,
                res='SPCONTIN',
                sourceID=sprite.m_id,
                sourceTarget=sprite.m_id,
                sourceX=sprite.m_pos.x,
                sourceY=sprite.m_pos.y,
                targetX=sprite.m_pos.x,
                targetY=sprite.m_pos.y,
                noSave=1,
                immediateResolve=1,
            })
        end
        if shoutsOn and type(key)=='string' and type(rawget(g,'EEex_Sprite_DisplayTextRef'))=='function' then
            local refs=rawget(g,'BGSE_CALL_STRREFS')
            local strref=type(refs)=='table' and refs[key] or nil
            if type(strref)=='number' then
                pcall(g.EEex_Sprite_DisplayTextRef,sprite,strref,{overHead=true})
            end
        end
    end
    local function instantCastAt(caster,castResref,delivery,enemySprite,point,subSpell)
        local apply=rawget(g,'EEex_GameObject_ApplyEffect')
        if type(apply)~='function' then return false end
        local castUpper=castResref:upper()
        local rec=reader.get('SPL',castUpper)
        if not rec then return false end
        if delivery=='enemy' then
            if not enemySprite then return false end
            local isPoint=type(subSpell)=='table' and subSpell.target=='point'
            if not isPoint and type(rec.abilities)=='table' and type(rec.abilities[1])=='table' and rec.abilities[1].target==4 then
                isPoint=true
            end
            if isPoint then
                local ok=pcall(apply,caster,{
                    effectID=148,
                    targetType=1,
                    effectAmount=0,
                    dwFlags=1,
                    durationType=1,
                    res=castUpper,
                    sourceID=caster.m_id,
                    sourceTarget=-1,
                    sourceX=caster.m_pos.x,
                    sourceY=caster.m_pos.y,
                    targetX=enemySprite.m_pos.x,
                    targetY=enemySprite.m_pos.y,
                    noSave=1,
                    immediateResolve=1,
                })
                return ok
            end
            local ok=pcall(apply,enemySprite,{
                effectID=146,
                targetType=2,
                effectAmount=0,
                dwFlags=1,
                durationType=1,
                res=castUpper,
                sourceID=caster.m_id,
                sourceTarget=enemySprite.m_id,
                sourceX=caster.m_pos.x,
                sourceY=caster.m_pos.y,
                targetX=enemySprite.m_pos.x,
                targetY=enemySprite.m_pos.y,
                noSave=1,
                immediateResolve=1,
            })
            return ok
        end
        if delivery=='feet' or point~=nil then
            local px=point and point.x or caster.m_pos.x
            local py=point and point.y or caster.m_pos.y
            local ok=pcall(apply,caster,{
                effectID=148,
                targetType=1,
                effectAmount=0,
                dwFlags=1,
                durationType=1,
                res=castUpper,
                sourceID=caster.m_id,
                sourceTarget=-1,
                sourceX=caster.m_pos.x,
                sourceY=caster.m_pos.y,
                targetX=px,
                targetY=py,
                noSave=1,
                immediateResolve=1,
            })
            return ok
        end
        return instantCast(caster,castUpper,nil,nil)
    end
    local function recordJustPrebuffed(id,tick,entries)
        if #entries==0 then return end
        local cur=justPrebuffed[id]
        if cur and cur.tick==tick then
            for _,e in ipairs(entries) do cur.entries[#cur.entries+1]=e end
        else
            local copy={}
            for _,e in ipairs(entries) do copy[#copy+1]=e end
            justPrebuffed[id]={tick=tick,entries=copy}
        end
    end
    local function casterState(sprite,tick)
        local level=0
        for _,st in ipairs(creature.levelStats) do
            local v=g.EEex_Sprite_GetStat(sprite,st)
            if type(v)=='number' and v>level then level=v end
        end
        local ok,grd=pcall(sense.guard,g,sprite,tick,effectsOf,math.max(1,level),nil)
        local guard=ok and grd or nil
        mergeJustPrebuffed(sprite.m_id,tick,nil,guard)
        return {level=level,state=g.EEex_Sprite_GetState(sprite),guard=guard}
    end
    -- The actions that carry out a designer's preparation list (orders.talkPrep before speaking, or
    -- orders.prebuff when a fight starts in sight), one a line, once the game's difficulty is from or
    -- more. A cast: the spell cast (the spell itself, or a copy of it) of a spell it has ready (spend),
    -- and the spell spent, while the spell cast is in this game; 'buff-potion': the first potion it
    -- carries that strengthens or protects itself. When runInstant is true and EEex_GameObject_ApplyEffect
    -- is present, spell casts execute synchronously in 0.00s and only potions stay in queued lines.
    local function extrasList(sprite,list,from,runInstant)
        if type(list)~='table' then return {},{} end
        local level=difficulty()
        if type(from)=='number' and (level or 0)<from then return {},{} end
        local rows,carried=book(sprite)
        local out,fired,used={},{},{}
        for _,e in ipairs(list) do
            if e=='buff-potion' then
                local found
                for _,c in ipairs(type(carried)=='table' and carried or {}) do
                    for _,a in ipairs(c.abilities) do
                        local r=type(a.effect)=='table' and type(a.effect.roles)=='table' and a.effect.roles or {}
                        for _,role in ipairs({r.buff or false,r.protection or false}) do
                            if type(role)=='table' and type(role.who)=='table' and role.who.self then found=found or c.resref end
                        end
                    end
                    if found then break end
                end
                if found then out[#out+1]=('UseItem("%s",Myself)'):format(found) end
            elseif type(e)=='table' and talk.available(e,level) and reader.get('SPL',e.cast:upper()) then
                local sp=e.spend:upper()
                local cu=e.cast:upper()
                for _,row in ipairs(type(rows)=='table' and rows or {}) do
                    -- A spell the creature cannot cast now (silenced) is not cast for it either.
                    if row.resref==sp and row.usable~=false and type(row.ready)=='number' and row.ready>(used[sp] or 0) then
                        used[sp]=(used[sp] or 0)+1
                        local cast,spent=false,false
                        if runInstant then cast,spent=instantCast(sprite,cu,sp,nil) end
                        if cast then
                            fired[#fired+1]=cu
                            recordJustPrebuffed(sprite.m_id,now() or 0,{{resref=cu,span=120,
                                protection=row.spell and row.spell.roles and row.spell.roles.protection or nil,
                                buff=row.spell and row.spell.roles and row.spell.roles.buff or nil}})
                        elseif not runInstant or spent or spendSlot(sprite,sp) then
                            -- The slot is spent here, not by a queued RemoveSpellRES, which is not
                            -- reliable (bg-modding eeex-actions.md): the cast would come for free.
                            -- A preview (runInstant false) only says what would be cast.
                            out[#out+1]=('ReallyForceSpellRES("%s",Myself)'):format(cu)
                        end
                        break
                    end
                end
            end
        end
        return out,fired
    end
    local function runNativePrebuffs(sprite,own,area,phase,tick)
        local rows=book(sprite)
        if not rows then return {} end
        local cs=casterState(sprite,tick)
        local lvl=cs.level>0 and cs.level or 1
        local restSpells={}
        local function hasBit(v,flag) return type(v)=='number' and math.floor(v/flag)%2==1 end
        local CLERIC_EXCL={[3]=true,[6]=true,[8]=true,[14]=true,[15]=true,[17]=true,[18]=true}
        local DRUID_EXCL={[11]=true,[12]=true,[16]=true,[21]=true}
        local function restAllowed(splRec)
            local excl=splRec and splRec.exclusion or 0
            if excl==0 then return true end
            local okK,kv=pcall(function() return sprite.m_baseStats and sprite.m_baseStats.m_mageSpecialization end)
            local kit=okK and type(kv)=='number' and kv or nil
            local okC,cv=pcall(function() return sprite.m_typeAI and sprite.m_typeAI.m_Class end)
            local cls=okC and type(cv)=='number' and cv or nil
            if kit==nil or cls==nil then
                local cre=reader.get('CRE',text(sprite.m_resref:get()))
                if cre then kit=kit or cre.kit; cls=cls or cre.class end
            end
            kit=kit or 0; cls=cls or 0
            if kit>0 and kit~=0x4000 then
                local bit=0x0040
                while bit<=0x2000 do
                    if hasBit(kit,bit) and hasBit(excl,bit) then return false end
                    bit=bit*2
                end
            end
            if hasBit(excl,0x40000000) and CLERIC_EXCL[cls] then return false end
            if hasBit(excl,0x80000000) and DRUID_EXCL[cls] then return false end
            -- Alignment exclusions, bits 0-5: chaotic, evil, good, neutral (good-evil), lawful, neutral
            -- (law-chaos), as Holy Smite (evil), Unholy Blight (good) and Fiendish Warding (good, neutral)
            -- carry them. ALIGNMEN.IDS: law-chaos in the high digit, good-evil in the low one (1, 2, 3).
            local okA,av=pcall(function() return sprite.m_typeAI and sprite.m_typeAI.m_Alignment end)
            local align=okA and type(av)=='number' and av or 0
            if align>0 then
                local ethics,morals=math.floor(align/16),align%16
                for flag,bad in pairs({[0x1]=ethics==3,[0x2]=morals==3,[0x4]=morals==1,[0x8]=morals==2,
                        [0x10]=ethics==1,[0x20]=ethics==2}) do
                    if bad and hasBit(excl,flag) then return false end
                end
            end
            return true
        end
        local maxByList={}
        for _,row in ipairs(rows) do
            if type(row.list)=='string' and type(row.level)=='number' then
                local prev=maxByList[row.list] or 0
                if row.level>prev then maxByList[row.list]=row.level end
            end
        end
        local specs=(type(prebuffConfig)=='table' and prebuffConfig.restBuffs) or prebuff.CONFIG.restBuffs
        for _,spec in ipairs(type(specs)=='table' and specs or {}) do
            if (maxByList[spec.list] or 0)>=spec.minSlotLevel then
                local splRec=reader.get('SPL',spec.resref)
                if splRec and restAllowed(splRec) then
                    local c=classify(spec.resref,lvl)
                    if c then
                        restSpells[#restSpells+1]={resref=spec.resref:upper(),list=spec.list,
                            level=spec.minSlotLevel,ready=1,usable=true,free=true,spell=c}
                    end
                end
            end
        end
        local selected=prebuff.select({
            caster=cs,
            level=cs.level>0 and cs.level or nil,
            spells=rows,
            restSpells=restSpells,
            difficulty=difficulty() or 3,
            phase=phase,
            orders=own,
            area=area,
            config=prebuffConfig,
        })
        local fired,applied={},{}
        for _,entry in ipairs(selected) do
            local pt=entry.point and {x=sprite.m_pos.x,y=sprite.m_pos.y} or nil
            local spend
            if not entry.free then spend=entry.resref end
            if instantCast(sprite,entry.resref,spend,pt) then
                fired[#fired+1]=entry.resref
                applied[#applied+1]=entry
            end
        end
        if #applied>0 then recordJustPrebuffed(sprite.m_id,tick,applied) end
        return fired
    end
    function opener.holding(sprite,id,tick)
        local since=opener.done[id]
        if type(since)~='number' then return false end
        local queued=sprite.m_queuedActions
        local busy=sprite.m_curAction.m_actionID~=0 or (queued~=nil and queued.m_nCount>0)
        if busy and tick>=since and tick-since<=M.pendingTicks then return true end
        opener.done[id]=true
        return false
    end
    function opener.longPrebuff(sprite,frame,id,family,own,tick)
        if not nativePrebuffs() or opener.longDone[id] then return nil end
        if opener.longCount>=M.cacheLimit then opener.longDone,opener.longCount={},0 end
        opener.longDone[id]=true;opener.longCount=opener.longCount+1
        local fired=runNativePrebuffs(sprite,own,frame.area,'long',tick)
        if #fired==0 then return nil end
        readings=sense.memory(g)
        counts.longPrebuffs=counts.longPrebuffs+1
        counts.nativePrebuffs=counts.nativePrebuffs+1
        record({kind='prebuff',tick=tick,member=id,resref=text(sprite.m_resref:get()),family=family,phase='long',
            spells=fired,instant=true})
        return {instant=true}
    end
    function opener.fightPrebuff(sprite,frame,id,family,own,tick)
        local queued,fired={},{}
        local hadDesigner=false
        if not opener.done[id] and type(own)=='table' and type(own.prebuff)=='table' then
            local q,f=extrasList(sprite,own.prebuff,own.prebuffFrom,true)
            if opener.doneCount>=M.cacheLimit then opener.done,opener.doneCount={},0 end
            opener.doneCount=opener.doneCount+1
            opener.done[id]=#q>0 and tick or true
            for _,line in ipairs(q) do queued[#queued+1]=line end
            for _,sp in ipairs(f) do fired[#fired+1]=sp end
            if #q>0 or #f>0 then hadDesigner=true end
        end
        local hadNative=false
        if nativePrebuffs() and not opener.shortDone[id] then
            if opener.shortCount>=M.cacheLimit then opener.shortDone,opener.shortCount={},0 end
            opener.shortDone[id]=true;opener.shortCount=opener.shortCount+1
            opener.longDone[id]=true
            local f=runNativePrebuffs(sprite,own,frame.area,'both',tick)
            for _,sp in ipairs(f) do fired[#fired+1]=sp end
            if #f>0 then hadNative=true end
        end
        if not hadDesigner and not hadNative then return nil end
        readings=sense.memory(g)
        if hadNative then counts.nativePrebuffs=counts.nativePrebuffs+1 end
        local resref=text(sprite.m_resref:get())
        if #queued>0 then
            opener.done[id]=tick
            counts.claims=counts.claims+1
            record({kind='prebuff',tick=tick,member=id,resref=resref,family=family,
                phase=hadNative and 'short' or nil,spells=#fired>0 and fired or nil,
                actions=table.concat(queued,' ')})
            return {queued=queued}
        end
        if hadDesigner then counts.fightPrebuffs=counts.fightPrebuffs+1 end
        record({kind='prebuff',tick=tick,member=id,resref=resref,family=family,phase='short',
            spells=fired,instant=true})
        return {instant=true}
    end
    function opener.talkPrebuff(sprite,id,own,tick)
        if not nativePrebuffs() or opener.shortDone[id] then return nil end
        if opener.shortCount>=M.cacheLimit then opener.shortDone,opener.shortCount={},0 end
        opener.shortDone[id]=true;opener.shortCount=opener.shortCount+1
        opener.longDone[id]=true
        local area=sprite.m_pArea and text(sprite.m_pArea.m_resref:get()) or nil
        local fired=runNativePrebuffs(sprite,own,area,'both',tick)
        if #fired==0 then return nil end
        readings=sense.memory(g)
        counts.nativePrebuffs=counts.nativePrebuffs+1
        record({kind='prebuff',tick=tick,member=id,resref=text(sprite.m_resref:get()),phase='talk',
            spells=fired,instant=true})
        return fired
    end
    function opener.of(id,own,tick)
        if type(own)~='table' or type(own.opener)~='table' then return nil end
        local steps=own.opener
        if type(own.openerFrom)=='number' and (difficulty() or 0)<own.openerFrom then
            if not own.meleeAbility or difficulty()~=3 then return nil end
            steps={own.meleeAbility}
        end
        local st=openings[id]
        if not st then
            if openingCount>=M.cacheLimit then openings,openingCount={},0 end
            st={next=1,since=tick};openings[id]=st;openingCount=openingCount+1
        end
        if tick-st.since>orders.openerSeconds*M.ticksPerSecond or st.next>#steps then return nil end
        return {steps=steps,next=st.next}
    end
    -- A recent sighting that vanished on visible ground is a clue. Never read an unseen
    -- enemy's current position or target it with the caster's self-centred detection.
    function opener.vanished(sprite,frame,tick,step)
        if type(step)~='table' or not step.reveal or (difficulty() or 3)<step.from or
            not director or not director.clues then return end
        local seen={}
        for _,e in ipairs(frame.enemies) do seen[e.id]=true end
        for _,c in ipairs(director:clues(sprite.m_id,tick)) do
            if not seen[c.id] and tick-c.tick<=search.vanishTicks and sense.sees(g,sprite,c.x,c.y) then return true end
        end
    end
    -- Creature id took step k of its opener at tick (its cast or drink started, or its watch began): an
    -- 'opener' row, and the steps up to k are behind it.
    function opener.took(id,k,tick,spell)
        local st=openings[id]
        if not st or type(k)~='number' or k<st.next then return end
        st.next=k+1
        counts.openerSteps=counts.openerSteps+1
        record({kind='opener',tick=tick,member=id,step=k,spell=spell})
    end
    function opener.resetLoadouts()
        opener.loadouts,opener.loadoutCount={},0
    end
    function opener.shortReady(id)
        return opener.shortDone[id] or not nativePrebuffs()
    end
    function opener.auraLeft(id,tick)
        local ends=opener.nativeAura[id]
        if type(ends)~='number' or type(tick)~='number' or ends<=tick then return 0 end
        return (ends-tick)/M.ticksPerSecond
    end
    function opener.ensureLoadout(sprite,id,own,area,snapshot,baseRows)
        if not nativeContingencies() then return nil end
        local cachedLoadout=opener.loadouts[id]
        if cachedLoadout~=nil then return cachedLoadout or nil end
        if not snapshot then
            if g.BGSE_RollSpellbook then g.BGSE_RollSpellbook(sprite) end
            snapshot=creature.read(g,sprite,reader)
            if not snapshot then return nil end
        end
        local mageRows,innates,wizardLevel={},{},0
        if baseRows then
            for _,r in ipairs(baseRows) do
                if r.list=='mage' and (r.memorized or 0)>0 and r.spell then
                    mageRows[#mageRows+1]=r
                elseif r.list=='innate' and (r.ready or 0)>0 then
                    innates[r.resref]=true
                end
            end
            for _,s in ipairs(snapshot.spells) do
                if s.list=='mage' and (s.casterLevel or 0)>wizardLevel then wizardLevel=s.casterLevel end
            end
        else
            for _,s in ipairs(snapshot.spells) do
                if s.list=='mage' and (s.memorized or 0)>0 then
                    local lvl=s.casterLevel or snapshot.level or 1
                    if lvl<1 then lvl=1 end
                    if lvl>wizardLevel then wizardLevel=lvl end
                    local c=classify(s.resref,lvl)
                    if c then mageRows[#mageRows+1]={resref=s.resref,list='mage',level=s.level,spell=c} end
                elseif s.list=='innate' and (s.ready or 0)>0 then
                    innates[s.resref]=true
                end
            end
        end
        local hasExplicit=type(own)=='table' and (own.contingency~=nil or own.chain~=nil or own.sequencers~=nil)
        if #mageRows==0 and not hasExplicit then
            if opener.loadoutCount>=M.cacheLimit then opener.loadouts,opener.loadoutCount={},0 end
            opener.loadouts[id]=false;opener.loadoutCount=opener.loadoutCount+1
            return nil
        end
        if wizardLevel<=0 then wizardLevel=snapshot.level or 1 end
        local cfg={}
        if type(contingencyConfig)=='table' then
            for k,v in pairs(contingencyConfig) do cfg[k]=v end
        end
        if defensiveContingencies then cfg.defensiveContingenciesOnly=true end
        local built=contingency.build({
            level=wizardLevel,
            difficulty=difficulty() or 3,
            spells=mageRows,
            innates=innates,
            orders=own,
            area=area,
            lookup=reader.lookup,
            config=cfg,
        })
        local anyBuilt=built and (built.contingency~=nil or built.chain~=nil or (built.sequencers and #built.sequencers>0))
        if opener.loadoutCount>=M.cacheLimit then opener.loadouts,opener.loadoutCount={},0 end
        opener.loadouts[id]=anyBuilt and built or false
        opener.loadoutCount=opener.loadoutCount+1
        return anyBuilt and built or nil
    end
    local function replacedScsSequencer(resref,tiers)
        local up=type(resref)=='string' and resref:upper() or ''
        if tiers.minor and (up:sub(1,5)=='DW#MS' or up=='DW#DT11') then return true end
        if tiers.sequencer and up:sub(1,5)=='DW#SQ' then return true end
        if tiers.trigger and (up:sub(1,5)=='DW#TG' or up=='DW#DT0') then return true end
        return false
    end
    function opener.appendSequencers(sprite,snapshot,rows)
        if not nativeContingencies() then return end
        local id=sprite.m_id
        local resref=text(sprite.m_resref:get())
        local area=sprite.m_pArea and text(sprite.m_pArea.m_resref:get()) or nil
        local loadout=opener.ensureLoadout(sprite,id,orderBook[resref],area,snapshot,rows)
        if not loadout or not loadout.sequencers or #loadout.sequencers==0 then return end
        local tiers={}
        for _,seq in ipairs(loadout.sequencers) do
            if seq.tier then tiers[seq.tier]=true end
        end
        local write=0
        for i=1,#rows do
            local r=rows[i]
            if not (r.list=='innate' and replacedScsSequencer(r.resref,tiers)) then
                write=write+1
                rows[write]=r
            end
        end
        for i=write+1,#rows do rows[i]=nil end
        local spent=opener.seqSpent[id]
        local canUse=not targeting.disabled({state=g.EEex_Sprite_GetState(sprite)})
        for _,seq in ipairs(loadout.sequencers) do
            if not (spent and spent[seq.resref]) then
                rows[#rows+1]={resref=seq.resref,list='innate',level=1,ready=1,memorized=1,usable=canUse,spell=seq.spell}
            end
        end
    end
    local function pickContingencyEnemy(frame,id,tick)
        local focusId=director and director:plan(id,tick) and director:plan(id,tick).focus or nil
        local best,bestDist=nil,math.huge
        for _,e in ipairs(frame.enemies) do
            if targeting.alive(e) and (e.sanctuary or 0)<=0 then
                if focusId and e.id==focusId then
                    local sp=get(e.id)
                    if sp then return sp end
                end
                local d=targeting.distance(frame.self,e)
                if d<bestDist then
                    local sp=get(e.id)
                    if sp then best,bestDist=sp,d end
                end
            end
        end
        return best
    end
    local function fireContingencyEntry(sprite,id,family,resref,entry,enemySprite,tick)
        local fired,applied={},{}
        for _,sub in ipairs(entry.spells) do
            if instantCastAt(sprite,sub.resref,sub.delivery,enemySprite,nil,sub.spell) then
                fired[#fired+1]=sub.resref
                local roles=type(sub.spell)=='table' and sub.spell.roles or nil
                if sub.delivery=='self' and roles and (roles.protection or roles.buff) then
                    applied[#applied+1]={resref=sub.resref,span=60,protection=roles.protection,buff=roles.buff}
                end
            end
        end
        if #fired==0 then return false end
        if #applied>0 then recordJustPrebuffed(id,tick,applied) end
        displayCallout(sprite,entry.callout)
        readings=sense.memory(g)
        if entry.kind=='chain' then
            counts.chains=counts.chains+1
        else
            counts.contingencies=counts.contingencies+1
        end
        record({kind=entry.kind,tick=tick,member=id,resref=resref,family=family,condition=entry.condition,
            spells=fired,target=enemySprite and enemySprite.m_id or nil,instant=true})
        return true
    end
    function w2.reset()
        w2.committed,w2.enemySeen,w2.crisisUsed,w2.interruptAt={},{},{},{}
        w2.prevWards,w2.wardBrokenAt,w2.reactiveCd,w2.lastCombat={},{},{},{}
        w2.lastLeader,w2.lastFocus={},{}
    end
    function w2.inFlight(sprite,tick)
        local area=sprite and sprite.m_pArea
        if not area or not zonesReady() then return {} end
        local ok,list=pcall(sense.projectiles,g,area,tick,reader,readings)
        return (ok and type(list)=='table') and list or {}
    end
    function w2.wardStats(sprite,frame,tick,guard)
        local grd=guard
        if grd==nil then
            local cs=casterState(sprite,tick)
            grd=cs and cs.guard or nil
        end
        local shield=defence.shield(type(grd)=='table' and grd.roles or nil)
        local skins=math.max(frame.self.skins or 0,(type(grd)=='table' and grd.stoneskins) or 0)
        local weaponWard=shield.nonmagical or (shield.magicalUpTo or 0)>0 or
            ((type(grd)=='table' and grd.kinds and grd.kinds.weapons or 0)>0)
        return skins,weaponWard
    end
    function w2.updateWards(id,skins,weaponWard,enemiesSeen,tick)
        local hasWard=(tonumber(skins) or 0)>0 or (weaponWard==true)
        local prev=w2.prevWards[id]
        if (enemiesSeen or 0)>0 then
            if prev==true and not hasWard and w2.wardBrokenAt[id]==nil then
                w2.wardBrokenAt[id]=tick
            elseif hasWard then
                w2.wardBrokenAt[id]=nil
            end
        elseif hasWard then
            w2.wardBrokenAt[id]=nil
        end
        w2.prevWards[id]=hasWard
        local wbAt=w2.wardBrokenAt[id]
        local broken=wbAt~=nil and tick>=wbAt and (tick-wbAt)<=M.roundTicks and not hasWard
        return broken,prev==true
    end
    function w2.populateInput(input,sprite,frame,tick)
        local id=sprite.m_id
        local enemies=type(frame.enemies)=='table' and frame.enemies or {}
        if #enemies>0 then
            w2.lastCombat[id]=tick
        elseif w2.lastCombat[id] and (tick<w2.lastCombat[id] or tick-w2.lastCombat[id]>=300) then
            w2.committed[id],w2.enemySeen[id],w2.crisisUsed[id]=nil,nil,nil
            w2.interruptAt[id],w2.prevWards[id],w2.wardBrokenAt[id],w2.lastCombat[id]=nil,nil,nil,nil
        end
        local seenMap=w2.enemySeen[id] or {}
        local present,seenSeconds={},{}
        for _,e in ipairs(enemies) do
            if type(e)=='table' and e.id~=nil then
                present[e.id]=true
                local first=seenMap[e.id]
                if type(first)~='number' or tick<first then first=tick;seenMap[e.id]=first end
                seenSeconds[e.id]=math.max(0,(tick-first)/M.ticksPerSecond)
            end
        end
        for eid in pairs(seenMap) do if not present[eid] then seenMap[eid]=nil end end
        w2.enemySeen[id]=next(seenMap)~=nil and seenMap or nil
        input.enemySeenSeconds=seenSeconds
        local com=w2.committed[id]
        if com and tick<com.untilTick and tick>=com.untilTick-10*M.roundTicks and present[com.target] then
            for _,e in ipairs(enemies) do
                if e.id==com.target and targeting.alive(e) then input.committedTarget=com.target;break end
            end
        end
        if input.committedTarget==nil then w2.committed[id]=nil end
        local skins,weaponWard=w2.wardStats(sprite,frame,tick,frame.self.guard)
        local broken=w2.updateWards(id,skins,weaponWard,#enemies,tick)
        input.wardBroken=broken or nil
        input.crisisUsed=w2.crisisUsed[id]==true or nil
        local iTick=w2.interruptAt[id]
        if type(iTick)=='number' and tick>=iTick then
            local ago=(tick-iTick)/M.ticksPerSecond
            if ago<=6 then input.interruptedAgo=ago else w2.interruptAt[id]=nil end
        elseif iTick~=nil then
            w2.interruptAt[id]=nil
        end
        input.reactiveCooldownUntil=w2.reactiveCd[id]
        input.inFlight=w2.inFlight(sprite,tick)
    end
    function w2.noteDecision(id,d,m,tick)
        if d.crisisPlanB==true then w2.crisisUsed[id]=true end
        if type(d.reactiveCooldown)=='number' and d.reactiveCooldown>0 then
            w2.reactiveCd[id]=tick+math.floor(d.reactiveCooldown*M.ticksPerSecond+0.5)
        end
        if d.target~=nil and not M.FRIENDLY[d.kind] and not d.self and d.kind~='wait' and
            type(m)=='table' and type(m.commitRounds)=='number' and m.commitRounds>0 then
            local cur=w2.committed[id]
            if not cur or cur.target~=d.target or tick>=cur.untilTick then
                w2.committed[id]={target=d.target,
                    untilTick=tick+math.max(1,math.floor(m.commitRounds*M.roundTicks+0.5))}
            end
        end
    end
    function w2.notifyLeader(frame,plan,m,d,tick)
        if not director or type(director.leaderCall)~='function' or type(plan)~='table' or
            type(m)~='table' or m.leaderCalls==false or #frame.enemies==0 then return end
        local area=frame.area or ''
        if plan.leaderActive and plan.leaderId~=nil then
            local kind
            if w2.lastLeader[area]~=nil and w2.lastLeader[area]~=plan.leaderId then
                kind='deputy'
            elseif plan.spacingOrder~=nil and m.leaderSpacing~=false then
                kind='spacing'
            else
                local casting=d and type(d.interrupt)=='number' and d.interrupt>0
                if not casting then
                    for _,e in ipairs(frame.enemies) do if type(e.cast)=='table' then casting=true;break end end
                end
                if casting then kind='interrupt'
                elseif plan.focus~=nil and w2.lastFocus[area]~=plan.focus then kind='focus' end
            end
            local spoke=true
            if kind then
                local ok,res=pcall(director.leaderCall,director,{id=plan.leaderId,area=area},kind,nil,tick,api:rng())
                if ok and type(res)=='table' and #(res.recipients or {})>0 and #(res.shouts or {})==0 then
                    spoke=false
                end
            end
            if spoke then
                w2.lastLeader[area]=plan.leaderId
                w2.lastFocus[area]=plan.focus
            end
        elseif not plan.confusedUntil then
            w2.lastLeader[area]=nil
            w2.lastFocus[area]=nil
        end
    end
    -- A different archer can remove the last layer, or an ally can move into
    -- the blast. Check before queueing and before holding a multi-attack round.
    function w2.arrowReady(sprite,target,seen,arm,tick)
        if not arm.quiver or arrowSlot(sprite,arm)~=arm.quiver then return false end
        if arm.ammo=='AROW06' then
            local frame=sense.frame(g,sprite,tick,false)
            if not frame then return false end
            for _,e in ipairs(frame.enemies) do
                if e.id==seen.id then
                    sense.details(g,target,seen)
                    blastGuards(sprite,frame)
                    local order=orderBook[text(sprite.m_resref:get())]
                    return weapons.reachable(frame.self,seen,nil,arm) and not weapons.immuneTo(seen,arm)
                        and not weapons.missileBlocked(seen,arm) and M.detonationSafe(frame,seen,order)
                end
            end
            return false
        end
        if arm.ammo~='AROW07' then return true end
        local ok,_,rank=pcall(dispelArrow.inspect,g,target,tick,single)
        if not ok or not rank then return false end
        seen.arrowRank=rank
        sense.details(g,target,seen)
        local caster={x=sprite.m_pos.x,y=sprite.m_pos.y,
            seeInvisible=g.EEex_Sprite_GetStat(sprite,sense.stats.seeInvisible)>0 or
                g.EEex_Sprite_GetStat(sprite,sense.stats.trueSight)>0}
        return M.arrowValue(caster,seen,arm)>0
    end
    function w2.emit(sprite,id,family,tick,d,why,options,rejected,input,seen,rows)
        local frame,fight=input.frame,input.fight
        if d.kind=='summon' then
            for _,row in ipairs(rows) do
                if row.list=='item' and row.resref==d.resref then d.use=true;break end
            end
        end
        local top={}
        for i=1,math.min(3,#(options or {})) do
            local o=options[i]
            top[i]={spell=o.resref,kind=o.kind,target=o.target,point=o.point,score=o.score,hits=#o.hits,finish=o.finish}
        end
        if d.kind=='kite' or d.kind=='flank' or d.kind=='position' or d.kind=='dodge' then
            local response=M.response(d)
            if not response then return decline('bad-response') end
            counts.claims=counts.claims+1
            w2.noteDecision(id,d,input.mind,tick)
            w2.notifyLeader(frame,input.plan,input.mind,d,tick)
            record({kind='choice',tick=tick,member=id,family=family,spell=d.resref,castKind=d.kind,mode=d.mode,point=d.point,
                score=d.score,worth=d.worth,walk=d.walk,how=why,top=top,wit=input.mind.wit,target=d.target,
                backstab=d.backstab,slot=d.slot,cast=d.cast,toward=d.toward,breaks=d.breaks,
                crisisPlanB=d.crisisPlanB,abortCast=d.abortCast,isolate=d.isolate,
                aura=frame.self.aura~=0 and frame.self.aura or nil})
            if director then director:release(id,tick) end
            return {own=true,response=response,spell=d.resref,kind=d.kind,mode=d.mode,point=d.point,exits=d.exits,
                walk=d.walk,hits={},target=d.target,backstab=d.backstab,slot=d.slot,abilityNum=d.abilityNum,
                cast=d.cast,toward=d.toward,breaks=d.breaks,reason=d.reason,abortCast=d.abortCast,isolate=d.isolate}
        end
        local response=M.response(d)
        if not response then return decline('bad-response') end
        counts.claims=counts.claims+1
        if d.kind=='defence' then counts.defences=counts.defences+1 end
        if d.ready then counts.readies=counts.readies+1 end
        if d.kind=='opener' then counts.openers=counts.openers+1 end
        if d.kind=='touch' then counts.touches=counts.touches+1 end
        if d.kind=='arm' then counts.arms=counts.arms+1 end
        if d.kind=='heal' then counts.heals=counts.heals+1 end
        if d.kind=='cure' then counts.cures=counts.cures+1 end
        if d.use then counts.potions=counts.potions+1 end
        if d.kind=='summon' then counts.summons=counts.summons+1 end
        if d.kind=='removal' then counts.removals=counts.removals+1 end
        if d.kind=='teleport' then counts.jumps=counts.jumps+1 end
        if d.kind=='debuff' then counts.debuffs=counts.debuffs+1 end
        if d.release then counts.releases=counts.releases+1 end
        w2.noteDecision(id,d,input.mind,tick)
        w2.notifyLeader(frame,input.plan,input.mind,d,tick)
        record({kind='choice',tick=tick,member=id,family=family,spell=d.resref,castKind=d.kind,mode=d.mode,
            target=d.target,point=d.point,score=d.score,worth=d.worth,hits=d.hits,how=why,top=top,
            focus=input.plan.focus,rule=d.rule,stop=input.timeStop and input.timeStop.left or nil,
            alacrity=frame.self.alacrity or nil,release=d.release,use=d.use,creatures=d.creatures,count=d.count,
            rest=d.rest,slots=input.slots,finish=d.finish,aura=frame.self.aura~=0 and frame.self.aura or nil,
            inZones=zoneView(input,d),lasting=d.lasting,wit=input.mind.wit,walk=d.walk,interrupt=d.interrupt,
            ordered=d.ordered,slot=d.slot,ammo=d.ammo,backstab=d.backstab,opening=d.opening,ready=d.ready,
            calm=d.ready and d.calm or nil,fight=fight and {#fight.allies+1,#fight.enemies} or nil,
            insight=d.insight,at=d.at,openerStep=d.openerStep,crisisPlanB=d.crisisPlanB})
        if director then
            if d.kind=='disable' or M.CARE[d.kind] then director:reserve(id,d.hits,tick)
            elseif d.kind=='debuff' then director:curse(id,d.hits,d.resref,tick)
            else director:release(id,tick) end
        end
        local spell
        for _,row in ipairs(rows or {}) do if row.resref==d.resref then spell=row.spell end end
        local sources=spell and spell.sources or nil
        local before
        if d.kind=='summon' then
            before={}
            for _,a in ipairs(frame.allies) do before[a.id]=true end
        end
        if d.kind=='removal' then
            before={}
            for _,h in ipairs(d.hits or {}) do
                local object=get(h)
                if object then before[h]=shown(object,tick) end
            end
        end
        if M.CARE[d.kind] then
            before={}
            local friends={[frame.self.id]=frame.self}
            for _,a in ipairs(frame.allies) do friends[a.id]=a end
            for _,h in ipairs(d.hits or {}) do
                local f=friends[h]
                if f then before[h]=M.careSnapshot(f) end
            end
        end
        local disable
        if d.kind=='strike' then
            local strike=frame.self.charge.strike
            sources=strike.sources
            disable=type(strike.roles)=='table' and type(strike.roles.disable)=='table' or nil
        end
        local cover
        if d.kind~='strike' and d.kind~='weapon' then
            cover=(type(d.speed)=='number' and d.speed>0 and d.speed or 0)*M.speedTicks+M.walkTicks(d.walk)+M.coverSlack
        end
        return {own=true,response=response,spell=d.resref,kind=d.kind,mode=d.mode,target=d.target,point=d.point,
            self=d.self,hits=d.hits,castTicks=spell and type(spell.speed)=='number' and spell.speed*M.speedTicks or nil,
            sources=sources,expected=d.expected,disable=disable,charge=d.kind=='strike' and d.spell or nil,
            use=d.use,before=before,count=d.count,creatures=d.creatures,monsters=d.monsters,known=seen,cover=cover,
            walk=d.walk,melee=(d.kind=='teleport' or d.kind=='weapon') and d.melee or nil,
            swing=d.kind=='weapon' and d.swing or nil,
            innate=d.kind=='teleport' and d.innate or nil,
            slot=d.kind=='weapon' and d.slot or nil,abilityNum=d.kind=='weapon' and d.abilityNum or nil,
            ammo=d.ammo,arrow=arrowCheck(d.arrow),
            backstab=d.kind=='weapon' and d.backstab or nil,at=d.kind=='removal' and d.at or nil,
            lands=d.kind=='removal' and d.lands or nil,openerStep=d.openerStep}
    end
    function w2.abortCastCheck(sprite,id,family,tick,r)
        if r.use or frozen(id) then return nil end
        local m=mindFor(sprite,family)
        local ord=orderBook[text(sprite.m_resref:get())]
        if reactive.reflex({mind=m,orders=ord})~='mastermind' or m.reactiveProjectiles==false then return nil end
        if w2.reactiveCd[id] and tick<w2.reactiveCd[id] then return nil end
        local rawProj=w2.inFlight(sprite,tick)
        if #rawProj==0 then return nil end
        local frame=sense.frame(g,sprite,tick,true,readings)
        if not frame or sense.side(frame.self.ea)~='evil' then return nil end
        local castStart=r.cast or r.started or tick
        local remTicks=math.max(0,(castStart+(r.castTicks or 0))-tick)
        if remTicks<=0 then return nil end
        frame.self.castingRemaining=remTicks/M.ticksPerSecond
        local rawZones=zoneList(sprite,tick)
        local zList=#rawZones>0 and zonesFor(frame,rawZones) or {}
        ready(sprite,frame,zList,rawProj)
        local input={tick=tick,family=family,frame=frame,mind=m,orders=ord,plan={},zones=zList,
            inFlight=rawProj,reactiveCooldownUntil=w2.reactiveCd[id]}
        local proj=reactive.evaluateProjectiles(input)
        if not proj or proj.abortCast~=true then return nil end
        r.abortedBySelf=true
        r.ended=tick;running[id]=nil;watch(tick);wait(r,tick)
        if #judging<M.judgeLimit then judging[#judging+1]=r end
        if director then director:release(id,tick) end
        counts.reactiveWakeups=counts.reactiveWakeups+1
        return w2.emit(sprite,id,family,tick,proj,proj.reason,{proj},nil,input,{},nil)
    end
    local function highImpactCast(e)
        local c=type(e)=='table' and e.cast or nil
        if type(c)~='table' then return false end
        if (c.level or 0)>=5 then return true end
        local sp=classify(c.resref,c.level or 1)
        if type(sp)~='table' or type(sp.roles)~='table' then return false end
        if sp.roles.removal or sp.roles.timeStop or sp.roles.raise then return true end
        if sp.roles.disable and (c.level or 0)>=3 then return true end
        if sp.roles.heal and sp.area~=nil then return true end
        return false
    end
    function w2.wakeup(sprite,id,family,tick,holdKind,activeTargetId)
        if frozen(id) then return nil end
        local m=mindFor(sprite,family)
        local ord=orderBook[text(sprite.m_resref:get())]
        local tier=reactive.reflex({mind=m,orders=ord})
        if tier~='clever' and tier~='mastermind' then return nil end
        local cdActive=w2.reactiveCd[id] and tick<w2.reactiveCd[id]
        local rawProj=(m.reactiveProjectiles~=false and not cdActive) and w2.inFlight(sprite,tick) or {}
        local frame
        if #rawProj>0 then
            frame=sense.frame(g,sprite,tick,true,readings)
            if frame and sense.side(frame.self.ea)=='evil' then
                local rows,carried=book(sprite)
                if rows then
                    local rawZones=zoneList(sprite,tick)
                    local zList=#rawZones>0 and zonesFor(frame,rawZones) or {}
                    sense.defend(g,frame,tick,reader,effectsOf,readings)
                    ready(sprite,frame,zList,rawProj)
                    frame.self.aura=not frame.self.alacrity and math.max(M.auraLeft(g.EEex_Sprite_GetCastTimer(sprite)),
                        opener.auraLeft and opener.auraLeft(id,tick) or 0) or 0
                    local input={tick=tick,family=family,frame=frame,spells=rows,items=carried,mind=m,orders=ord,
                        plan={},zones=zList,inFlight=rawProj,reactiveCooldownUntil=w2.reactiveCd[id],
                        tables=(sense.tables(g))}
                    local proj=reactive.evaluateProjectiles(input)
                    if proj then
                        strikes[id]=nil;moves[id]=nil;waits[id]=nil
                        counts.reactiveWakeups=counts.reactiveWakeups+1
                        return w2.emit(sprite,id,family,tick,proj,proj.reason,{proj},nil,input,{},rows)
                    end
                end
            end
        end
        if holdKind~='dodge' and holdKind~='escape' and m.antiCast~=false then
            frame=frame or sense.frame(g,sprite,tick,true,readings)
            if frame and sense.side(frame.self.ea)=='evil' and #frame.enemies>0 then
                casts(frame,tick)
                local delay=m.castReactionDelay or 0.4
                local urgent=false
                for _,e in ipairs(frame.enemies) do
                    if type(e.cast)=='table' and (e.cast.elapsedSeconds==nil or e.cast.elapsedSeconds>=delay) and
                        highImpactCast(e) and (holdKind~='strike' or activeTargetId~=e.id) then
                        urgent=true;break
                    end
                end
                if urgent then
                    local rows,carried=book(sprite)
                    if rows then
                        local plan=director and director:plan(id,tick) or {}
                        local fight=situate(sprite,frame,rows,tick,nil,plan)
                        local mine,missed=recall(id,tick)
                        local input={tick=tick,family=family,frame=frame,spells=rows,items=carried,
                            lastDefence=lastDefence[id],plan=plan,memory=mine,missedAt=missed,mind=m,rng=rng,
                            creatures=summoned(rows),orders=ord,teleports=search.teleports(rows),
                            jumped=seeker:jumped(id),kited=walker:kited(id),tables=(sense.tables(g)),
                            fight=fight,blocked=walker:blocked(id,tick)}
                        lore(input)
                        w2.populateInput(input,sprite,frame,tick)
                        local raw=zoneList(sprite,tick)
                        local seen={}
                        for _,z in ipairs(raw) do seen[#seen+1]=z.id end
                        if #raw>0 then input.zones=zonesFor(frame,raw) end
                        ready(sprite,frame,input.zones or {},input.inFlight)
                        rage(sprite,frame.self)
                        input.pained=pain(sprite,frame,input.zones or {},input.mind,tick)
                        stopView(input,id)
                        input.slots=choice.slotShare(input)
                        local d,why,options,rejected=M.quiverDecision(input)
                        if d and type(d.interrupt)=='number' and d.interrupt>0 and
                            d.kind~='wait' and d.kind~='position' and d.kind~='kite' and
                            (d.kind~='weapon' or d.target~=activeTargetId) then
                            strikes[id]=nil;moves[id]=nil;waits[id]=nil
                            counts.reactiveWakeups=counts.reactiveWakeups+1
                            return w2.emit(sprite,id,family,tick,d,why,options,rejected,input,seen,rows)
                        end
                    end
                end
            end
        end
        return nil
    end

    function opener.checkContingencies(sprite,id,family,tick,threatened)
        if not nativeContingencies() then return false end
        if opener.ctgFired[id] and opener.chainFired[id] then return false end
        local resref=text(sprite.m_resref:get())
        local area=sprite.m_pArea and text(sprite.m_pArea.m_resref:get()) or nil
        local loadout=opener.ensureLoadout(sprite,id,orderBook[resref],area)
        if not loadout or (not loadout.contingency and not loadout.chain) then return false end
        local frame=sense.frame(g,sprite,tick,false,readings)
        -- Guardrail #1: strictly require alive (HP > 0) and evil side with perceived enemies (or
        -- off-screen first-contact threat for self-only contingencies); a one-shot blow to 0 HP
        -- never triggers a threshold contingency!
        if not frame or sense.side(frame.self.ea)~='evil' or not targeting.alive(frame.self) or
            (#frame.enemies==0 and threatened~=true) then
            return false
        end
        local skins,weaponWard=w2.wardStats(sprite,frame,tick)
        local isBroken,hadWard=w2.updateWards(id,skins,weaponWard,#frame.enemies,tick)
        local maxHp=math.max(1,tonumber(frame.self.maxHp) or 1)
        local hpPct=((tonumber(frame.self.hp) or maxHp)*100)/maxHp
        local nearDist=math.huge
        for _,e in ipairs(frame.enemies) do
            local d=targeting.distance(frame.self,e)
            if d<nearDist then nearDist=d end
        end
        local state={alive=true,enemiesSeen=#frame.enemies>0 and #frame.enemies or 1,hpPct=hpPct,
            nearestEnemyDist=nearDist,skins=skins,weaponWard=weaponWard,wardBroken=isBroken,hadWard=hadWard}
        local anyFired=false
        if loadout.chain and not opener.chainFired[id] and g.EEex_Sprite_GetLocalInt(sprite,'chaincontingencyfired')==0 then
            if contingency.shouldTrigger(loadout.chain,state,contingencyConfig) then
                local needsEnemy=false
                for _,sub in ipairs(loadout.chain.spells) do
                    if sub.delivery=='enemy' then needsEnemy=true;break end
                end
                local enemySprite=needsEnemy and pickContingencyEnemy(frame,id,tick) or nil
                if (#frame.enemies>0 and not needsEnemy) or (not needsEnemy and threatened==true) or (#frame.enemies>0 and enemySprite) then
                    opener.chainFired[id]=true
                    g.EEex_Sprite_SetLocalInt(sprite,'chaincontingencyfired',1)
                    if fireContingencyEntry(sprite,id,family,resref,loadout.chain,enemySprite,tick) then
                        anyFired=true
                        -- Re-evaluate state if chain applied a self-ward!
                        state.skins,state.weaponWard=w2.wardStats(sprite,frame,tick)
                        state.wardBroken,state.hadWard=w2.updateWards(id,state.skins,state.weaponWard,#frame.enemies,tick)
                    end
                end
            end
        end
        if loadout.contingency and not opener.ctgFired[id] and g.EEex_Sprite_GetLocalInt(sprite,'ContingencyFired')==0 then
            if contingency.shouldTrigger(loadout.contingency,state,contingencyConfig) then
                local needsEnemy=loadout.contingency.spells[1] and loadout.contingency.spells[1].delivery=='enemy'
                local enemySprite=needsEnemy and pickContingencyEnemy(frame,id,tick) or nil
                if (#frame.enemies>0 and not needsEnemy) or (not needsEnemy and threatened==true) or (#frame.enemies>0 and enemySprite) then
                    opener.ctgFired[id]=true
                    g.EEex_Sprite_SetLocalInt(sprite,'ContingencyFired',1)
                    if fireContingencyEntry(sprite,id,family,resref,loadout.contingency,enemySprite,tick) then
                        anyFired=true
                    end
                end
            end
        end
        return anyFired
    end
    function opener.fireNativeRelease(object,decision,tick)
        local id=object.m_id
        local loadout=opener.loadouts[id]
        if type(loadout)~='table' or type(loadout.sequencers)~='table' then return 'skipped' end
        local seq
        for _,s in ipairs(loadout.sequencers) do
            if s.resref==decision.spell then seq=s;break end
        end
        if not seq then return 'skipped' end
        local spent=opener.seqSpent[id]
        if spent and spent[seq.resref] then return 'skipped' end
        local targetSprite=decision.target and not decision.self and not decision.point and get(decision.target) or nil
        if decision.target and not decision.self and not decision.point and not targetSprite then return 'skipped' end
        local fired,applied={},{}
        for _,subRes in ipairs(seq.subs) do
            local lvl=1
            local ok,cl=pcall(g.EEex_Sprite_GetCasterLevelForSpell,object,subRes,false)
            if ok and type(cl)=='number' and cl>0 then lvl=cl end
            local subSpell=classify(subRes,lvl)
            local delivery=(seq.selfOnly or decision.self) and 'self' or (decision.point and 'feet' or 'enemy')
            if instantCastAt(object,subRes,delivery,targetSprite,decision.point,subSpell) then
                fired[#fired+1]=subRes
                local roles=type(subSpell)=='table' and subSpell.roles or nil
                if delivery=='self' and roles and (roles.protection or roles.buff) then
                    applied[#applied+1]={resref=subRes,span=60,protection=roles.protection,buff=roles.buff}
                end
            end
        end
        if #fired==0 then return 'skipped' end
        if not spent then spent={};opener.seqSpent[id]=spent end
        spent[seq.resref]=true
        if #applied>0 then recordJustPrebuffed(id,tick,applied) end
        g.EEex_Sprite_SetLocalInt(object,'firedsequencer',1)
        opener.nativeAura[id]=tick+M.auraTicks
        displayCallout(object,seq.callout)
        readings=sense.memory(g)
        counts.nativeSequencers=counts.nativeSequencers+1
        counts.performed=counts.performed+1
        if decision.openerStep then opener.took(id,decision.openerStep,tick,decision.spell) end
        round(object,tick,M.roundTicks)
        record({kind='sequencer',tick=tick,member=id,resref=text(object.m_resref:get()),tier=seq.tier,
            spell=seq.resref,spells=fired,target=decision.target,point=decision.point,instant=true})
        return true
    end

    local function decide(view,family)
        if not enabled or missing then return decline(missing and 'missing' or 'off') end
        if not families[family] then return decline('family') end
        local tick=now()
        if type(tick)~='number' then return decline('no-clock') end
        local id=view.id
        known[id]=true
        local sprite=get(id)
        if not sprite then return decline('no-sprite') end
        if g.BGSE_RollSpellbook then g.BGSE_RollSpellbook(sprite) end
        judge(tick)
        if not frozen(id) and opener.shortReady(id) then
            opener.checkContingencies(sprite,id,family,tick)
        end
        local looked,lookError=pcall(look,sprite,tick,family)
        if not looked then zoneFailed('zone-look',lookError) end
        -- A creature in panic is not the engine's (Christopher, 2026-11-10: what a creature did before
        -- stays): it runs as the game and its script have it (the game's own scripts open with a
        -- block for it), and the engine decides again once the panic is over.
        if targeting.has(g.EEex_Sprite_GetState(sprite),targeting.STATE.panic) then return decline('panic') end
        local p=pending[id]
        if p then
            -- A cast queued while the casting aura (the round of the creature's last cast) runs
            -- waits for it, as SCS's casts do; one aimed beyond its range walks into range first.
            if g.EEex_Sprite_GetCastTimer(sprite)~=-1 then p.waiting=tick end
            if tick>=p.tick and tick-(p.waiting or p.tick)<=M.pendingTicks+M.walkTicks(p.walk) then return hold() end
            pending[id]=nil;counts.lost=counts.lost+1
            record({kind='lost',tick=tick,member=id,spell=p.resref,target=p.target,queued=p.tick})
            if director then director:release(id,tick) end
        end
        -- The engine's own cast or drink is held while it is the creature's action (judge has
        -- ended it otherwise). One that became the action while the casting aura of the creature's
        -- last cast ran waits for the aura, and SCS's blocks below the hook would replace it
        -- meanwhile (lab batch H: SCS's attack block took the place of the engine's potions). It is
        -- held while the aura runs or a Time Stop freezes the creature, and for its casting time, a
        -- walk into range and pendingTicks from the latest of its start, the aura last seen busy and
        -- time resuming; then the engine decides again.
        local r=running[id]
        if r then
            local timer=g.EEex_Sprite_GetCastTimer(sprite)
            if timer~=-1 then r.waiting=tick end
            M.castBegan(r,timer,tick)
            local from=math.max(r.started or tick,r.waiting or 0,resumed or 0)
            if frozen(id) or tick-from<=(r.castTicks or 0)+M.walkTicks(r.walk)+M.pendingTicks then
                local abort=w2.abortCastCheck(sprite,id,family,tick,r)
                if abort then return abort end
                return hold()
            end
        end
        -- A strike runs while its target lives and the creature swings, or for a round from it (two
        -- rounds at most); once its charge is gone it is judged, and a charge still in hand when its
        -- target died goes to the next choice. A weapon attack runs while its target lives and the
        -- creature attacks, or for a round from it (two rounds at most). The game's attack can go on
        -- at a dead target for the rest of its round, once in lab batch I for a minute: the engine
        -- decides again as soon as the target died.
        local s=strikes[id]
        if s then
            local target=get(s.target)
            local seen=target and sense.actor(g,target)
            local alive=seen~=nil and targeting.alive(seen)
            local going=alive and tick-s.tick<M.strikeTicks and
                (M.ATTACKS[sprite.m_curAction.m_actionID] or tick-s.tick<M.roundTicks)
            if s.weapon then
                if going and s.arrow and not w2.arrowReady(sprite,target,seen,s.arrow,tick) then going=false end
                -- A melee target that ran off, or that the creature cannot get to, ends the attack as
                -- well (M.outrun, M.stuck); one it cannot get to it leaves alone for a while.
                local at={x=sprite.m_pos.x,y=sprite.m_pos.y}
                local stuck=going and M.stuck(s,at,seen,tick)
                if going and not stuck and not M.outrun(s,at,seen,tick) then
                    local wake=w2.wakeup(sprite,id,family,tick,'strike',s.target)
                    if wake then return wake end
                    return hold()
                end
                attacked(s,tick,stuck)
            elseif held(sprite)~=s.item then struck(s,tick)
            elseif going then
                local wake=w2.wakeup(sprite,id,family,tick,'strike',s.target)
                if wake then return wake end
                return hold()
            else strikes[id]=nil end
        end
        -- A way out of a zone, a step away, a walk behind an enemy or a walk into position runs while
        -- the creature walks it (walker:holding); then it is judged.
        local activeMove=moves[id]
        if walker:holding(sprite,id,tick) then
            if activeMove and activeMove.kind~='escape' and activeMove.kind~='dodge' then
                local wake=w2.wakeup(sprite,id,family,tick,'move',activeMove.flank)
                if wake then return wake end
            end
            return hold()
        end
        if opener.holding(sprite,id,tick) then return hold() end
        -- A wait runs while the creature does nothing, until it is over or waitTicks after the
        -- decision that made it; meanwhile the creature may still walk out of a zone that hurts it.
        -- An action it took up meanwhile (a block of SCS's above the hook) ends the wait.
        local w=waits[id]
        if w and not w.over then
            if sprite.m_curAction.m_actionID==0 and tick>=w.tick and tick<w.ends and tick-w.tick<M.waitTicks then
                local d=flee(sprite,id,tick,family)
                if d then waits[id]=nil;return d end
                local wake=w2.wakeup(sprite,id,family,tick,'wait',nil)
                if wake then return wake end
                return still()
            end
            w.over=true
        end
        -- What follows decides anew: the last wait only tells whether a new one goes on with it.
        waits[id]=nil
        -- A search walk, look or detection mode runs while it lasts (adapters/eeex/search.lua);
        -- meanwhile the creature may still walk out of a zone that hurts it. A look is an idle hold:
        -- the creature stands still.
        local act=seeker:holding(sprite,id,tick)
        if act then
            local d=flee(sprite,id,tick,family)
            if d then seeker:stop(id,tick,'zone');return d end
            return act=='look' and still() or hold()
        end
        -- A thief's try to hide runs while it lasts (adapters/eeex/stealth.lua), the same way; once
        -- only the game's stealth mode runs, the thief stands still in it (an idle hold).
        act=hider:holding(sprite,id,tick)
        if act then
            local d=flee(sprite,id,tick,family)
            if d then hider:stop(id);return d end
            return act=='mode' and still() or hold()
        end
        if targeting.CASTS[sprite.m_curAction.m_actionID] then return decline('casting') end
        local frame=sense.frame(g,sprite,tick,true,readings)
        if not frame then return decline('no-frame') end
        if sense.side(frame.self.ea)~='evil' then return decline('side') end
        -- With no enemy in sight: out of a zone that hurts, a heal or cure for a friend in need, a
        -- protection or buff for when the foes out of play it guards are back (the search's
        -- returning), else a thief's hide or the search.
        local unseen=#frame.enemies==0
        local ownOrder=orderBook[text(sprite.m_resref:get())]
        local first=ownOrder and ownOrder.opener and ownOrder.opener[1]
        local fresh=not openings[id] or openings[id].next==1
        local vanished=fresh and opener.vanished(sprite,frame,tick,first)
        local returning
        if unseen then
            local d=flee(sprite,id,tick,family)
            if d then return d end
            local lp=opener.longPrebuff(sprite,frame,id,family,orderBook[text(sprite.m_resref:get())],tick)
            if lp and lp.instant then
                frame=sense.frame(g,sprite,tick,true,readings)
                if not frame then return decline('no-frame') end
            end
            returning=seeker:returning(frame,tick,mindFor(sprite,family),orderBook[text(sprite.m_resref:get())])
            if not vanished and not returning and not M.ailing(frame) then
                local rows,carried=book(sprite)
                if not rows then failed('book',carried);return nil end
                return seek(sprite,frame,id,tick,family,rows,carried,mindFor(sprite,family))
            end
        else
            opener.sealFirstContact(sprite,id)
            seeker:fight(sprite,frame,tick,orderBook[text(sprite.m_resref:get())])
            hider:fight(id)
            local pb=opener.fightPrebuff(sprite,frame,id,family,orderBook[text(sprite.m_resref:get())],tick)
            if pb and pb.queued then
                if not frozen(id) then opener.checkContingencies(sprite,id,family,tick) end
                return {own=true,response=table.concat(pb.queued,'\n'),kind='prebuff'}
            end
            local ctgFired=not frozen(id) and opener.checkContingencies(sprite,id,family,tick)
            if (pb and pb.instant) or ctgFired then
                frame=sense.frame(g,sprite,tick,true,readings)
                if not frame then return decline('no-frame') end
            end
        end
        local rows,carried=book(sprite)
        if not rows then failed('book',carried);return nil end
        local plan=director and director:plan(id,tick) or {}
        local fight=situate(sprite,frame,rows,tick,returning,plan)
        counts.decisions=counts.decisions+1
        local mine,missed=recall(id,tick)
        local input={tick=tick,family=family,frame=frame,spells=rows,items=carried,lastDefence=lastDefence[id],
            plan=plan,memory=mine,missedAt=missed,mind=mindFor(sprite,family),rng=rng,
            creatures=summoned(rows),orders=ownOrder,
            teleports=search.teleports(rows),jumped=seeker:jumped(id),kited=walker:kited(id),tables=(sense.tables(g)),
            returning=returning,fight=fight,blocked=walker:blocked(id,tick)}
        if not unseen or vanished then
            input.opener=opener.of(id,input.orders,tick)
            input.vanished=vanished
        end
        lore(input)
        w2.populateInput(input,sprite,frame,tick)
        -- The zones in the area, with what they weigh about the caster itself.
        local raw=zoneList(sprite,tick)
        local seen={}
        for _,z in ipairs(raw) do seen[#seen+1]=z.id end
        if #raw>0 then input.zones=zonesFor(frame,raw) end
        if #(input.zones or {})>0 or #(input.inFlight or {})>0 then
            ready(sprite,frame,input.zones or {},input.inFlight)
        end
        rage(sprite,frame.self)
        input.pained=pain(sprite,frame,input.zones or {},input.mind,tick)
        stopView(input,id)
        -- The share of a spell slot's cost that counts now, kept for the log.
        input.slots=choice.slotShare(input)
        local d,why,options,rejected=M.quiverDecision(input)
        -- A step away, a walk behind an enemy or a walk into position with no open spot near its own
        -- is blocked (walker:blocks), and the engine decides again without it. Each such move was a
        -- tactic, so the creature saw tactics in this decision (input.tactical).
        for _=1,3 do
            if not walker:blocks(sprite,d,tick) then break end
            input.blocked,input.tactical=walker:blocked(id,tick),true
            d,why,options,rejected=M.quiverDecision(input)
        end
        if unseen and not (d and (M.CARE[d.kind] or d.ready or (vanished and d.resref==first.reveal))) then
            return seek(sprite,frame,id,tick,family,rows,carried,input.mind)
        end
        lastDetail=rejected
        if not d then
            local top={}
            for i=1,math.min(3,#options) do
                local o=options[i]
                top[i]={spell=o.resref,kind=o.kind,target=o.target,point=o.point,score=o.score,hits=#o.hits,finish=o.finish}
            end
            record({kind='decline',tick=tick,member=id,family=family,reason=why,top=top,charge=lastCharge,
                rejected=lastCharge and rejected or nil,slots=input.slots})
            return decline(why)
        end
        -- A wait is held until it is over (above). A 'wait' row logs a new one: why, its seconds and
        -- the best of what it waits for; one that goes on with the last for the same reason logs none.
        if d.kind=='wait' then
            local top={}
            for i=1,math.min(3,#options) do
                local o=options[i]
                top[i]={spell=o.resref,kind=o.kind,target=o.target,point=o.point,score=o.score,hits=#o.hits,finish=o.finish}
            end
            if d.openerStep then opener.took(id,d.openerStep,tick,d.resref) end
            local again=w~=nil and w.why==why
            waits[id]={tick=tick,ends=tick+math.max(1,math.ceil(d.seconds*M.ticksPerSecond)),why=why}
            if not again then
                counts.waits=counts.waits+1
                -- A wait in the casting pause names why no walk into position came of it.
                local positioning
                if why=='aura' and type(rejected)=='table' then
                    for k,n in pairs(rejected) do
                        if type(k)=='string' and k:sub(1,9)=='position-' then positioning=positioning or {};positioning[k:sub(10)]=n end
                    end
                end
                record({kind='wait',tick=tick,member=id,family=family,reason=why,seconds=d.seconds,top=top,
                    aura=frame.self.aura~=0 and frame.self.aura or nil,slots=input.slots,wit=input.mind.wit,
                    charge=lastCharge,rejected=why=='no-option' and rejected or nil,positioning=positioning})
            end
            w2.notifyLeader(frame,input.plan,input.mind,d,tick)
            if director then director:release(id,tick) end
            return still()
        end
        if d.kind=='escape' then return escaping(d,frame,id,tick,family,why,input.mind) end
        return w2.emit(sprite,id,family,tick,d,why,options,rejected,input,seen,rows)
    end
    -- From the gate, each time a hooked script asks: nil (the creature's script has the round),
    -- {hold=true,own=true} while the engine's queued cast has not started or its own action runs,
    -- {hold=true,own=true,idle=true} while it waits or looks around, or the decision.
    local function ask(view,family)
        lastReason,lastDetail,lastCharge=nil,nil,nil
        local ok,result=pcall(decide,view,family)
        if trace and sink and lastReason then
            pcall(sink,{kind='declined',tick=now(),member=type(view)=='table' and view.id or nil,family=family,
                reason=lastReason,rejected=(lastReason=='no-option' or lastCharge) and lastDetail or nil,charge=lastCharge})
        end
        if ok then return result end
        failed('decide',result)
    end
    function api:decide(view,family) return ask(view,family) end

    -- The caster's EEex_Target table names id, the object its response acts on.
    local function name(object,id)
        local aux=g.EEex_GetUDAux(object)
        local make=rawget(g,'EEex_Utility_GetOrCreateTable')
        local names
        if type(make)=='function' then names=make(aux,'EEex_Target')
        else
            names=aux.EEex_Target
            if type(names)~='table' then names={};aux.EEex_Target=names end
        end
        names[M.targetName]=id
    end
    -- Right before the gate queues the response: the target is still a living, visible creature
    -- without sanctuary; then the caster's EEex_Target table names it, and SCS's round timer marks
    -- the round (round). Decisions of other deciders (lab experiments) pass unchanged.
    local function prepare(object,decision)
        if not decision.own then return true end
        if not enabled or missing then return 'skipped' end
        local tick=now()
        if type(tick)~='number' then return 'skipped' end
        local hp,apart,reach
        if decision.target and not decision.point and not decision.self then
            local target=get(decision.target)
            if not target then return 'skipped' end
            local seen=sense.actor(g,target)
            -- Sanctuary keeps out enemies' casts, not an ally's protection, heal or cure.
            if not targeting.alive(seen) or ((seen.sanctuary or 0)>0 and not M.FRIENDLY[decision.kind]) then return 'skipped' end
            if targeting.has(seen.state,UNSEEN) and not (g.EEex_Sprite_GetStat(object,sense.stats.seeInvisible)>0 or
                g.EEex_Sprite_GetStat(object,sense.stats.trueSight)>0) then return 'skipped' end
            if decision.arrow and not w2.arrowReady(object,target,seen,decision.arrow,tick) then return 'skipped' end
            name(object,decision.target)
            hp=seen.hp
            apart=targeting.distance({x=object.m_pos.x,y=object.m_pos.y},seen)
            -- A melee attack's reach between the two, from their personal spaces and the weapon (M.stuck).
            local spaceOf=decision.melee and rawget(g,'EEex_Sprite_GetPersonalSpace')
            if type(spaceOf)=='function' then
                local ok,a=pcall(spaceOf,object)
                local fine,b=pcall(spaceOf,target)
                reach=ok and fine and M.pairReach(a,b,decision.swing) or nil
            end
        end
        local known=idSet(decision.known)
        if decision.kind=='strike' then
            strikes[object.m_id]={caster=object.m_id,item=decision.spell,spell=decision.charge,target=decision.target,
                hp=hp,tick=tick,sources=decision.sources,disable=decision.disable,known=known}
            counts.strikes=counts.strikes+1
            record({kind='swing',tick=tick,member=object.m_id,item=decision.spell,target=decision.target})
        elseif decision.kind=='weapon' then
            strikes[object.m_id]={caster=object.m_id,item=decision.spell,weapon=true,target=decision.target,hp=hp,tick=tick,
                known=known,backstab=decision.backstab,melee=decision.melee,walk=decision.walk,apart=apart,reach=reach,arrow=decision.arrow,
                spot={x=object.m_pos.x,y=object.m_pos.y},still=tick}
            counts.attacks=counts.attacks+1
            if decision.slot then counts.switches=counts.switches+1 end
            record({kind='swing',tick=tick,member=object.m_id,item=decision.spell,target=decision.target,weapon=true,
                slot=decision.slot,backstab=decision.backstab})
        elseif M.MOVES[decision.kind] then
            -- A way out: to the nearest open spot that still lies outside the zones it leaves. A step
            -- away from melee enemies: to the first open spot of its step and exits near its own. A
            -- walk behind an enemy: to the open spot nearest the spot behind it, its weapon taken up
            -- first. A walk into position: to the open spot nearest its point (walkable).
            local point=walkable(object,decision)
            if not point then return 'skipped' end
            local kite,flank,position,dodge=decision.kind=='kite',decision.kind=='flank',decision.kind=='position',decision.kind=='dodge'
            local first=''
            if flank then first=takeUp(decision,false) end
            if not first then return 'skipped' end
            decision.response=chain(first,'MoveToPoint(['..point.x..'.'..point.y..'])')
            -- Its pace: the way to the spot the choice asked for over the seconds it gave the walk.
            local from={x=object.m_pos.x,y=object.m_pos.y}
            local pace
            if M.SPOTS[decision.kind] and type(decision.walk)=='number' and decision.walk>0 and type(decision.point)=='table' then
                pace=targeting.distance(from,decision.point)/(decision.walk*M.ticksPerSecond)
            end
            moves[object.m_id]={tick=tick,point=point,zones=type(decision.zones)=='table' and decision.zones or {},
                limit=M.walkTicks(decision.walk)+M.moveMargin,kite=kite or nil,flank=flank and decision.target or nil,
                position=position and (decision.cast or true) or nil,kind=decision.kind,from=from,pace=pace}
            if kite then
                if kited[object.m_id]==nil then
                    if kitedCount>=M.cacheLimit then kited,kitedCount={},0 end
                    kitedCount=kitedCount+1
                end
                kited[object.m_id]=tick
                counts.kites=counts.kites+1
            end
            if flank then
                counts.flanks=counts.flanks+1
                if decision.slot then counts.switches=counts.switches+1 end
            end
            if position then counts.positions=counts.positions+1 end
            if dodge then counts.dodges=counts.dodges+1 end
            record({kind=kite and 'kite' or flank and 'flank' or position and 'position' or dodge and 'dodge' or 'move',tick=tick,
                member=object.m_id,from={x=object.m_pos.x,y=object.m_pos.y},to=point,
                target=flank and decision.target or nil,backstab=flank and decision.backstab or nil,
                slot=flank and decision.slot or nil,cast=(position or kite) and decision.cast or nil,
                toward=position and decision.toward or nil,breaks=kite and decision.breaks or nil,
                reason=dodge and decision.reason or nil,abortCast=dodge and decision.abortCast or nil,
                isolate=dodge and decision.isolate or nil})
        elseif decision.kind=='search' or decision.kind=='return' or decision.kind=='guard' then
            -- A search walk, a guard's walk to its place by a foe out of play or the way back: to the
            -- nearest open spot (no zones to keep out of).
            local point=walkable(object,{point=decision.point})
            if not point then return 'skipped' end
            decision.response='MoveToPoint(['..point.x..'.'..point.y..'])'
            seeker:walk(object,decision,point,tick)
        elseif decision.kind=='door' then
            -- A door: to the open spot nearest where it is opened, the door named for OpenDoor, and
            -- to look behind it on to the open spot nearest there. One that stands open by now, or
            -- is gone, needs nothing.
            if doorReader.open(g,decision.door)~=false then return 'skipped' end
            local point=walkable(object,{point=decision.point})
            if not point then return 'skipped' end
            local behind=decision.behind and walkable(object,{point=decision.behind}) or nil
            name(object,decision.door)
            decision.response=M.doorResponse(point,behind,decision.way,decision.spell)
            seeker:door(object,decision,point,behind,tick)
        elseif decision.kind=='modal' then
            seeker:mode(object,tick)
        elseif decision.kind=='hide' then
            hider:start(object,decision,tick)
        elseif decision.kind=='prebuff' then
            counts.fightPrebuffs=counts.fightPrebuffs+1
        elseif type(decision.spell)=='string' and decision.spell:sub(1,5)=='BGSE#' then
            return opener.fireNativeRelease(object,decision,tick)
        else
            if decision.kind=='veil' then
                -- A creature that turned invisible meanwhile needs no veil.
                if targeting.has(g.EEex_Sprite_GetState(object),UNSEEN) then return 'skipped' end
                hider:veil(object,decision,tick)
            end
            if decision.kind=='teleport' then
                -- A teleport toward a clue, or into the fight next to an enemy: to the nearest open
                -- spot where the creature fits. Either counts for the gap before the next.
                local point=walkable(object,{point=decision.point})
                local response=point and M.response({resref=decision.spell,point=point})
                if not response then return 'skipped' end
                decision.point,decision.response=point,response
                if decision.melee then
                    seeker:leapt(object.m_id,tick)
                    record({kind='leap',tick=tick,member=object.m_id,from={x=object.m_pos.x,y=object.m_pos.y},to=point,
                        spell=decision.spell,target=decision.target,innate=decision.innate})
                else seeker:jump(object,decision,point,tick) end
            end
            pending[object.m_id]={caster=object.m_id,resref=decision.spell,kind=decision.kind,mode=decision.mode,
                target=decision.target,point=decision.point,hits=decision.hits,tick=tick,hp=hp,
                castTicks=decision.castTicks,sources=decision.sources,expected=decision.expected,before=decision.before,
                count=decision.count,creatures=decision.creatures,monsters=decision.monsters,known=known,walk=decision.walk,
                at=decision.at,lands=decision.lands,openerStep=decision.openerStep}
        end
        counts.performed=counts.performed+1
        if decision.kind~='prebuff' then round(object,tick,decision.cover) end
        return true
    end
    -- A decision that is not queued gives its claims in the group back.
    function api:prepare(object,decision)
        local ok,result=pcall(prepare,object,decision)
        if ok and result~='skipped' then return result end
        if ok then counts.skipped=counts.skipped+1 else failed('prepare',result) end
        if director and type(decision)=='table' and decision.own then
            pcall(function() director:release(object.m_id,now()) end)
        end
        return ok and result or false
    end

    -- A defence a creature that asks the engine starts, the engine's or its script's, starts
    -- its pause before the next one (mind.redefend), as SCS's redefend timer does: a cast, or a
    -- drink of an item one of whose abilities defends.
    local function defended(sprite,action,tick)
        local id=sprite.m_id
        if not known[id] then return end
        if action.m_actionID==M.USE then
            local resref=text(action.m_string1.m_pchData:get())
            if not valid(resref) then return end
            for _,effect in ipairs(item(resref)) do
                if defence.defence(effect) then lastDefence[id]=tick;return end
            end
            return
        end
        if not targeting.CASTS[action.m_actionID] then return end
        local resref=directors.resref(action)
        if not resref then return end
        local ok,level=pcall(g.EEex_Sprite_GetCasterLevelForSpell,sprite,resref,false)
        if not ok or type(level)~='number' or level<1 then level=1 end
        local spell=classify(resref,level)
        if spell and defence.defence(spell) then lastDefence[id]=tick end
    end
    -- The engine's running cast or drink r is over at tick: judged once its target could react.
    local function over(r,sprite,tick)
        M.castBegan(r,g.EEex_Sprite_GetCastTimer(sprite),tick)
        r.ended=tick;running[sprite.m_id]=nil
        w2.noteInterrupt(r)
        watch(tick);wait(r,tick)
        if #judging<M.judgeLimit then judging[#judging+1]=r end
    end
    -- From the director's started-action listener, for every sprite's every action: the
    -- engine's queued cast starting (returned for the director's picture), or another action
    -- ending a running one.
    local function started(sprite,action,tick)
        local id=sprite.m_id
        defended(sprite,action,tick)
        local p,r=pending[id],running[id]
        if not p and not r then return nil end
        if r then over(r,sprite,tick) end
        if p and M.CASTS[action.m_actionID] and text(action.m_string1.m_pchData:get())==p.resref then
            pending[id]=nil;p.started=tick;running[id]=p
            counts.started=counts.started+1
            -- A cast started in the caster's own Time Stop lands when time resumes.
            watch(tick)
            if stop==id and (p.kind=='damage' or p.kind=='disable' or p.kind=='debuff') then
                local mine=stopCasts[id] or {}
                stopCasts[id]=mine
                if #mine<M.stopCastLimit then mine[#mine+1]={kind=p.kind,hits=p.hits,expected=p.expected,spell=p.resref} end
            end
            record({kind='start',tick=tick,member=id,spell=p.resref,target=p.target,point=p.point,
                waited=tick-p.tick})
            if p.openerStep then opener.took(id,p.openerStep,tick,p.resref) end
            return {spell=p.resref,role=p.kind,target=p.target,hits=p.hits}
        end
    end
    function api:started(sprite,action,tick)
        local ok,result=pcall(started,sprite,action,tick)
        if ok then return result end
        failed('started',result)
    end
    -- A plain hold's response ran (api:held): what of the engine's own it held is no longer the
    -- creature's action. Each record ends as the end of its kind is judged (a queued cast that never
    -- started is lost), with a 'cut' row naming what ended.
    local function cut(sprite,tick)
        local id=sprite.m_id
        local ended={}
        local p=pending[id]
        if p then
            pending[id]=nil;counts.lost=counts.lost+1
            record({kind='lost',tick=tick,member=id,spell=p.resref,target=p.target,queued=p.tick,cut=true})
            if director then director:release(id,tick) end
            ended[#ended+1]='queued'
        end
        local r=running[id]
        if r then over(r,sprite,tick);ended[#ended+1]='cast' end
        local s=strikes[id]
        if s then
            if s.weapon then attacked(s,tick)
            elseif held(sprite)~=s.item then struck(s,tick)
            else strikes[id]=nil end
            ended[#ended+1]=s.weapon and 'attack' or 'strike'
        end
        local m=moves[id]
        if m then moved(m,sprite,tick);ended[#ended+1]='move' end
        if seeker:holding(sprite,id,tick) then seeker:stop(id,tick,'cut');ended[#ended+1]='search' end
        if hider:holding(sprite,id,tick) then hider:stop(id);ended[#ended+1]='hide' end
        counts.cut=counts.cut+1
        record({kind='cut',tick=tick,member=id,ended=ended})
    end
    -- From the gate when the hook's response holds one of the engine's holds: SCS's round timer marks
    -- the round (round). The response of a plain hold runs only once the action it held is gone (a
    -- block of SCS's above the hook cut it short, or it ended early: kernel/hook.lua), so its record
    -- ends (cut) and the engine decides again at once; that decision, if any, is the answer, which
    -- the gate queues. An idle hold's response runs while the creature stands still, as it should.
    function api:held(object,decision,family)
        if not enabled or missing or type(decision)~='table' or not decision.own then return end
        local ok,result=pcall(function()
            local tick=now()
            if type(tick)~='number' then return nil end
            if type(opener.done[object.m_id])=='number' then
                opener.done[object.m_id]=true
                return ask({id=object.m_id},family)
            end
            round(object,tick)
            if decision.idle then return nil end
            cut(object,tick)
            return ask({id=object.m_id},family)
        end)
        if ok then return result end
        failed('held',result)
    end
    -- From the gate when a claim lets the engine's own running action give way (adapters/eeex/hook.lua):
    -- a 'replace' row with the action that gave way, the actions left of it and the claim's kind.
    function api:replaced(object,info)
        if type(info)~='table' then return end
        local ok,err=pcall(function()
            counts.replaced=counts.replaced+1
            record({kind='replace',tick=now(),member=object.m_id,action=info.action,left=info.left,claim=info.kind})
        end)
        if not ok then failed('replaced',err) end
    end

    function api:setEnabled(value)
        assert(type(value)=='boolean');enabled=value
        if not value then pending,moves,waits={},{},{};seeker:invalidate();hider:invalidate() end
    end
    -- Whether the engine searches for creature id of family (BGSE_Search: SCS's own hunting blocks
    -- stand aside for it): its choice is on for the family and the creature is on the engine's side,
    -- as for every round the engine takes. Then the engine alone searches, detects and gives up, also
    -- when it has no clue to go on; a creature off its side (neutral, charmed) keeps SCS's own.
    function api:searches(family,id)
        if not (enabled and not missing and families[family]==true) then return false end
        local sprite=get(id)
        return sprite~=nil and sense.side(sprite.m_typeAI.m_EnemyAlly)=='evil'
    end
    -- Whether the engine goes for the party member a creature's script would walk it to (BGSE_Hunt: a
    -- walk at a party member the creature does not perceive, in a script that is not SCS's combat
    -- script, stands aside for it; Christopher, 2026-11-10: SCS's ambushes are taken over as they are
    -- for now, the groups come straight at the party): for every creature the engine searches for
    -- (api:searches). target is that member as the script names it; when it is there, its place
    -- becomes a clue of the creature's search (seeker:call). Any other creature (neutral before its
    -- talk, charmed) keeps the script's walk.
    function api:hunts(family,id,target)
        if type(target)~='string' or not api:searches(family,id) then return false end
        local ok,err=pcall(function() seeker:call(get(id),target,now()) end)
        if not ok then failed('hunts',err) end
        return true
    end
    -- Whether the engine hides creature id of family its own way (BGSE_Hide: SCS's free invisibility
    -- of that kind stands aside for it), for a creature the engine drives, as for its search, whatever
    -- its wit (a dull one does not think of it): plain invisibility (kind 'plain') when it can hide by
    -- its skill or has an innate invisibility it may veil itself with, improved invisibility (kind
    -- 'improved') when it has an improved one (combat-intent/stealth.lua). One it used counts while
    -- it comes back (hider:owns), so SCS's block does not fire meanwhile. Any other creature keeps
    -- SCS's own.
    function api:hides(family,id,kind)
        if (kind~='plain' and kind~='improved') or not api:searches(family,id) then return false end
        local ok,result=pcall(function()
            local sprite=get(id)
            if kind=='plain' and hider:able(sprite) then return true end
            local owns=hider:owns(sprite,now())
            if kind=='plain' then return owns.plain==true or owns.veil==true end
            return owns.improved==true
        end)
        if ok then return result==true end
        failed('hides',result)
        return false
    end
    -- Whether the engine holds back one of SCS's preparation blocks (BGSE_Prep) of kind, casting cast
    -- and spending spent ('' for none), for creature id of family: only for a creature the engine
    -- drives, as for its search; then its openers, as the engine chooses that round itself, and what
    -- its orders hold back (combat-intent/prep.lua). Any other creature keeps SCS's own. A 'prep' row
    -- with held=true says so once a creature, kind and spell.
    function api:holdsPrep(family,id,kind,cast,spent)
        local inTalk=(nativePrebuffs() or nativeContingencies()) and talks[id]~=nil and enabled and not missing and families[family]==true
        if not api:searches(family,id) and not inTalk then return false end
        local ok,result=pcall(function()
            local sprite=get(id)
            local resref=text(sprite.m_resref:get())
            local area=sprite.m_pArea and text(sprite.m_pArea.m_resref:get()) or nil
            if not prep.holds(kind,cast,spent,orderBook[resref],area,nativePrebuffs(),nativeContingencies()) then return false end
            local key=tostring(id)..'|'..tostring(kind)..'|'..tostring(cast)
            if not prepHeld[key] then
                if prepHeldCount>=M.cacheLimit then prepHeld,prepHeldCount={},0 end
                prepHeld[key]=true;prepHeldCount=prepHeldCount+1
                counts.prepHolds=counts.prepHolds+1
                record({kind='prep',tick=now(),member=id,resref=resref,family=family,prep=kind,cast=cast,spent=spent,
                    held=true})
            end
            return true
        end)
        if ok then return result==true end
        failed('prep',result)
        return false
    end
    -- One of SCS's preparation blocks ran for creature id of family (BGSE_Prepped): a 'prep' row, for
    -- a creature the engine drives.
    function api:prepped(family,id,kind,cast,spent)
        if not api:searches(family,id) then return end
        local ok,err=pcall(function()
            counts.preps=counts.preps+1
            record({kind='prep',tick=now(),member=id,resref=text(get(id).m_resref:get()),family=family,prep=kind,
                cast=cast,spent=spent,held=false})
        end)
        if not ok then failed('prepped',err) end
    end
    -- Whether the engine keeps creature id of family in the fight (BGSE_Stay: SCS's vanishing exits stand
    -- aside for it): a creature the engine drives, as for its search, unless its orders let it leave
    -- (leave=true). SCS asks only when its exit would fire, so a 'stay' row says once a creature that the
    -- engine kept it. Any other creature keeps SCS's own.
    function api:stays(family,id)
        if not api:searches(family,id) then return false end
        local ok,result=pcall(function()
            local resref=text(get(id).m_resref:get())
            local own=orderBook[resref]
            if type(own)=='table' and own.leave==true then return false end
            if not kept[id] then
                if keptCount>=M.cacheLimit then kept,keptCount={},0 end
                kept[id]=true;keptCount=keptCount+1
                counts.kept=counts.kept+1
                record({kind='stay',tick=now(),member=id,resref=resref,family=family})
            end
            return true
        end)
        if ok then return result==true end
        failed('stay',result)
        return false
    end
    -- Talk on sight (BGSE_TalkHold, combat-intent/talk.lua): whether creature id's talk waits now while
    -- it prepares. On the first ask SCS's switch for preparing out of sight goes on (M.offscreen), so
    -- its prebuffs run in its scripts below the talk with SCS's difficulty rules; on the next ask it goes
    -- back to what it was. When the designer adds something for the creature, the talk keeps waiting
    -- until the engine's block queued it (api:talkExtras, api:talkAct) and it ran; at most talk.TIMEOUT
    -- ticks. A 'talk' row when it starts and when it ends. With the choice off, or on any error, the
    -- talk goes on as before.
    function api:talkHold(id)
        if not (enabled and not missing) then return false end
        local ok,result=pcall(function()
            local sprite=get(id)
            if not sprite then return false end
            local tick=now() or 0
            local queued=sprite.m_queuedActions
            local busy=sprite.m_curAction.m_actionID~=0 or (queued~=nil and queued.m_nCount>0)
            local had=talks[id]
            local wait,state,event,restore=talk.step(had,{tick=tick,on=true,busy=busy,
                extras=type(had)=='table' and had.extras==true})
            if not had then
                if talkCount>=M.cacheLimit then talks,talkCount={},0 end
                talkCount=talkCount+1
            end
            local resref=text(sprite.m_resref:get())
            if event=='start' then
                opener.sealFirstContact(sprite,id)
                local own=orderBook[resref]
                state.prior=g.EEex_Sprite_GetLocalInt(sprite,M.offscreen)
                local preview=type(own)=='table' and extrasList(sprite,own.talkPrep,own.talkFrom,false) or {}
                state.extras=#preview>0
                g.EEex_Sprite_SetLocalInt(sprite,M.offscreen,1)
                counts.talkHolds=counts.talkHolds+1
                record({kind='talk',tick=tick,member=id,resref=resref,phase='start',extras=state.extras})
                opener.talkPrebuff(sprite,id,own,tick)
            end
            if restore then g.EEex_Sprite_SetLocalInt(sprite,M.offscreen,type(state.prior)=='number' and state.prior or 0) end
            if event=='done' or event=='timeout' then
                record({kind='talk',tick=tick,member=id,resref=resref,phase=event,passes=state.passes,
                    ticks=tick-state.since})
            end
            talks[id]=state
            return wait
        end)
        if ok then return result==true end
        failed('talk',result)
        return false
    end
    -- Whether the engine's block before the talk fires now for creature id (BGSE_TalkExtras): once, when
    -- the designer adds something and SCS's preparation had its pass.
    function api:talkExtras(id)
        if not (enabled and not missing) then return false end
        local ok,result=pcall(function()
            local fire,state=talk.extras(talks[id],{on=true})
            if fire then talks[id]=state end
            return fire
        end)
        if ok then return result==true end
        failed('talk-extras',result)
        return false
    end
    -- The engine's block before the talk runs (BGSE_TalkAct): queue what the designer adds for creature
    -- id, after this action, so that no later block replaces it. An 'extras' row says what.
    function api:talkAct(id)
        local ok,err=pcall(function()
            local sprite=get(id)
            if not sprite then return end
            local resref=text(sprite.m_resref:get())
            local own=orderBook[resref]
            local list,fired={},{}
            if type(own)=='table' then list,fired=extrasList(sprite,own.talkPrep,own.talkFrom,true) end
            for _,line in ipairs(list) do g.EEex_Action_QueueResponseStringOnAIBase(line,sprite) end
            if #fired>0 then readings=sense.memory(g) end
            counts.talkExtras=counts.talkExtras+#list+#fired
            record({kind='talk',tick=now(),member=id,resref=resref,phase='extras',
                spells=#fired>0 and fired or nil,actions=table.concat(list,' ')})
        end)
        if not ok then failed('talk-act',err) end
    end
    -- A designed creature's companion (orders.companion, combat-intent/encounters.lua; Christopher, 2026-11-04:
    -- Greywolf's archer, very weak on Core and below, clearly stronger above): its cutscene asks (BGSE_Companion),
    -- and the companion is created at the creature's place, the strong one from orders.companion.strongFrom's
    -- difficulty up, else the weak one; once a creature, and only one this game has. A 'companion' row says
    -- which.
    function api:companion(id)
        if not (enabled and not missing) then return end
        local ok,err=pcall(function()
            local sprite=get(id)
            if not sprite or companions[id] then return end
            local resref=text(sprite.m_resref:get())
            local own=orderBook[resref]
            local c=type(own)=='table' and own.companion or nil
            if type(c)~='table' then return end
            local level=difficulty()
            local pick=(type(c.strongFrom)=='number' and (level or 0)>=c.strongFrom) and c.strong or c.weak
            local run=rawget(g,'EEex_Action_ExecuteResponseStringOnAIBaseInstantly')
            if type(pick)~='string' or type(run)~='function' or not reader.get('CRE',pick:upper()) then return end
            if companionCount>=M.cacheLimit then companions,companionCount={},0 end
            companions[id]=true;companionCount=companionCount+1
            run(('CreateCreatureObject("%s",Myself,0,0,0)'):format(pick:upper()),sprite)
            counts.companions=counts.companions+1
            record({kind='companion',tick=now(),member=id,resref=resref,companion=pick:upper(),difficulty=level})
        end)
        if not ok then failed('companion',err) end
    end
    -- Whether the engine weighs danger zones for creature id of family now (BGSE_Zones: SCS's own
    -- cloud blocks stand aside meanwhile): not for a creature off the engine's
    -- side, and with no enemy in sight only when the engine has a way out of a zone that hurts it.
    -- While it casts, or swings in a strike or weapon round of the engine's, the hook cannot break
    -- that action (its own block runs it), so a zone that hurts the creature where it stands and
    -- that the engine did not know when it chose the action lets SCS's escape break it off, as
    -- SCS's creatures always do.
    function api:zones(family,id)
        if not (enabled and not missing and families[family]==true and zonesReady()) then return false end
        local ok,result=pcall(weighs,id,family)
        if ok then return result==true end
        zoneFailed('zone-guard',result)
        return false
    end
    function api:hasFirstContactSeal(sprite,id)
        if opener.firstContactSealed[id]==true or seeker:hasFought(id) then return true end
        local getInt=sprite and rawget(g,'EEex_Sprite_GetLocalInt')
        if type(getInt)=='function' then
            local ok,val=pcall(getInt,sprite,'BGSE_FC')
            if ok and type(val)=='number' and val>=1 then
                opener.firstContactSealed[id]=true
                return true
            end
        end
        return false
    end
    function api:cancelTalkWait(id,tick)
        local had=talks[id]
        if type(had)~='table' then
            if talkCount>=M.cacheLimit then talks,talkCount={},0 end
            talkCount=talkCount+1
        end
        talks[id]={phase='done',since=type(tick)=='number' and tick or 0,passes=1}
    end
    function api:firstContactWake(sprite,family,wake,tick)
        if not sprite or type(wake)~='table' then return false end
        local id=sprite.m_id
        if type(id)~='number' then return false end
        opener.sealFirstContact(sprite,id)
        if wake.turnHostile then api:cancelTalkWait(id,tick) end
        if wake.clue then seeker:alertClue(id,wake.clue,tick) end
        waits[id]=nil
        seeker:stop(id,tick,'ambush')
        hider:stop(id)
        local resref=text(sprite.m_resref:get())
        local area=sprite.m_pArea and text(sprite.m_pArea.m_resref:get()) or nil
        local okFrame,frame=pcall(sense.frame,g,sprite,tick,false,readings)
        if not okFrame or type(frame)~='table' then
            frame={area=area,self={id=id,x=sprite.m_pos.x,y=sprite.m_pos.y},enemies={},allies={}}
        end
        local m=mindFor(sprite,family)
        local witGroup=minds[id] and minds[id].group or nil
        local casting=sprite.m_curAction and targeting.CASTS[sprite.m_curAction.m_actionID]==true or false
        local innates,carried={},{}
        local okBook,rows,itemsList=pcall(book,sprite)
        if okBook and type(rows)=='table' then
            for _,r in ipairs(rows) do
                if type(r)=='table' and r.list=='innate' and (r.ready or 0)>0 then
                    innates[#innates+1]=r
                end
            end
            for _,it in ipairs(type(itemsList)=='table' and itemsList or {}) do
                local uses=type(it.abilities)=='table' and it.abilities[1] and it.abilities[1].uses
                carried[#carried+1]={resref=it.resref,uses=uses}
            end
        end
        local reflex=M.firstcontact.defensiveReflex({x=sprite.m_pos.x,y=sprite.m_pos.y,wit=m.wit,group=witGroup,family=family,
            casting=casting},carried,innates,wake.blast)
        local prebuffed,queuedAction,queuedStep=false,nil,nil
        if reflex.prebuff then
            local pb=opener.fightPrebuff(sprite,frame,id,family,orderBook[resref],tick)
            if pb and pb.queued then
                for _,line in ipairs(pb.queued) do
                    if type(g.EEex_Action_QueueResponseStringOnAIBase)=='function' then
                        pcall(g.EEex_Action_QueueResponseStringOnAIBase,line,sprite)
                    end
                end
                prebuffed=true
            elseif pb and pb.instant then
                prebuffed=true
            end
            if not frozen(id) and opener.checkContingencies(sprite,id,family,tick,true) then
                prebuffed=true
            end
        end
        local actionId=sprite.m_curAction and sprite.m_curAction.m_actionID or 0
        if actionId==0 and type(g.EEex_Action_QueueResponseStringOnAIBase)=='function' then
            if reflex.action then
                local line
                if reflex.action.kind=='innate' then
                    line=('SpellRES("%s",Myself)'):format(reflex.action.resref)
                elseif reflex.action.kind=='potion' then
                    line=('UseItem("%s",Myself)'):format(reflex.action.resref)
                end
                if line then
                    pcall(g.EEex_Action_QueueResponseStringOnAIBase,line,sprite)
                    queuedAction=reflex.action.resref
                end
            elseif reflex.step then
                local pt=walkable(sprite,{kind='escape',point=reflex.step,zones=wake.blast and {wake.blast} or {}})
                    or reflex.step
                if pt and whole(pt.x) and whole(pt.y) then
                    local line=('MoveToPoint([%d.%d])'):format(pt.x,pt.y)
                    pcall(g.EEex_Action_QueueResponseStringOnAIBase,line,sprite)
                    queuedStep=pt
                end
            end
        end
        counts.firstContacts=counts.firstContacts+1
        record({kind='first-contact',tick=tick,member=id,resref=resref,family=family,reason=wake.reason,
            hostile=wake.turnHostile or nil,wit=m.wit,prebuff=prebuffed or nil,action=queuedAction,step=queuedStep})
        return true
    end
    function api:attach(r) root=r end
    function api:setSink(fn) assert(fn==nil or type(fn)=='function');sink=fn end
    function api:setTrace(value) assert(type(value)=='boolean');trace=value end
    -- Labs: the default profile with these changes (combat-intent/mind.lua), e.g. {caution=0}
    -- to weigh no defences; nil restores the default. Returns false and the bad field.
    function api:setMind(changes)
        local m,bad=mind.new(changes)
        if not m then return false,bad end
        defaultMind=m;mindVersion=mindVersion+1
        return true
    end
    -- Labs: wit on or off (off: every creature thinks with the default profile, clever), and wit
    -- overrides by creature file (combat-intent/mind.lua, M.wit). Returns false and why for a bad
    -- table.
    function api:setWit(value)
        assert(type(value)=='boolean');witOn=value;minds,mindCount={},0
    end
    -- Labs: the families whose rounds the choice takes (M.families by default: all four), e.g.
    -- {mage=true,priest=true} to leave fighters and monsters to their scripts; nil restores the
    -- default. A bad table changes nothing: false and the first bad entry.
    function api:setFamilies(t)
        if t==nil then families=M.families;return true end
        if type(t)~='table' then return false,'families' end
        local copy={}
        for family,on in pairs(t) do
            if not FAMILIES[family] or type(on)~='boolean' then return false,tostring(family) end
            copy[family]=on
        end
        families=copy
        return true
    end
    function api:setWitOverrides(t)
        if t~=nil and type(t)~='table' then return false,'overrides' end
        witOverrides=t;minds,mindCount={},0
        return true
    end
    -- A designer's orders by creature file (combat-intent/orders.lua), e.g.
    -- {MYBOSS={target='protagonist',always=true}}; nil clears them. A bad table changes nothing:
    -- false and the first bad entry.
    function api:setOrders(t)
        local book,bad=M.orderBook(t)
        if not book then return false,bad end
        orderBook,orderError=book,nil
        minds,mindCount={},0
        opener.resetLoadouts()
        return true
    end
    function api:setPrebuffs(v)
        assert(type(v)=='boolean')
        prebuffsOn=v
    end
    function api:setContingencies(v)
        assert(type(v)=='boolean')
        contingenciesOn=v
        opener.resetLoadouts()
    end
    function api:setDefensiveContingencies(v)
        assert(type(v)=='boolean')
        defensiveContingencies=v
        opener.resetLoadouts()
    end
    function api:setShouts(v)
        assert(type(v)=='boolean')
        shoutsOn=v
    end
    function api:setAmbushes(v)
        assert(type(v)=='boolean')
        seeker:setAmbushes(v)
    end
    function api:orderFor(resref)
        return type(resref)=='string' and orderBook[resref:upper()] or nil
    end
    function api:witFor(sprite,family)
        local m=mindFor(sprite,family)
        return {step=m and m.wit or defaultMind.wit,score=m and m.witScore or defaultMind.witScore}
    end
    function api:setTactics(patch)
        if type(patch)~='table' then return false,'tactics' end
        local merged={}
        for k,v in pairs(defaultMind) do merged[k]=v end
        for k,v in pairs(patch) do merged[k]=v end
        local m,bad=mind.new(merged)
        if not m then return false,bad end
        defaultMind=m;mindVersion=mindVersion+1;minds,mindCount={},0
        return true
    end
    function api:tactics()
        return {
            decoySense=defaultMind.decoySense,
            allyPeel=defaultMind.allyPeel,
            woundedRally=defaultMind.woundedRally,
            antiCast=defaultMind.antiCast,
            chokepoint=defaultMind.chokepoint,
            tacticalPacing=defaultMind.tacticalPacing,
            crisisPlanB=defaultMind.crisisPlanB,
            leaderCalls=defaultMind.leaderCalls,
            reactiveProjectiles=defaultMind.reactiveProjectiles,
            reactiveBurstCounters=defaultMind.reactiveBurstCounters,
            leaderSpacing=defaultMind.leaderSpacing,
        }
    end
    function api:rng()
        return function() return rng:nextInt(0,999999)/1000000 end
    end
    function api:invalidate()
        pending,running,judging,memory,missedAt,stop,resumed={},{},{},{},{},nil,nil
        lastDefence,known,stopCasts,strikes={},{},{},{}
        moves,zoneRead,zoneSpells,zoneSpellCount,zoneBroken={},nil,{},0,false
        blockedAt,blockedCount={},0
        stays,stayCount,insideOf,insideCount,lookedAt={},0,{},0,{}
        dispels,dispelCount={},0
        minds,mindCount,hurts,hurtCount,pained={},0,{},0,{}
        waits={}
        prepHeld,prepHeldCount={},0
        kept,keptCount={},0
        talks,talkCount={},0
        openings,openingCount={},0
        opener.done,opener.doneCount={},0
        opener.longDone,opener.longCount={},0
        opener.shortDone,opener.shortCount={},0
        opener.loadouts,opener.loadoutCount={},0
        opener.ctgFired,opener.chainFired,opener.seqSpent,opener.nativeAura={},{},{},{}
        opener.firstContactSealed={}
        justPrebuffed={}
        companions,companionCount={},0
        outside,outsideCount={},0
        w2.reset()
        readings=sense.memory(g)
        seeker:invalidate()
        hider:invalidate()
    end
    -- The memory of what creatures' effects and weapons say (sense.memory), for the fight director's
    -- frames: a member's check-in and its decision read the same creatures.
    function api:readings() return readings end
    function api:inspect()
        local copy=function(t) local c={};for k,v in pairs(t) do c[k]=v end;return c end
        local rows,first={},(nextRow-size-1)%M.logCapacity+1
        for i=0,size-1 do rows[#rows+1]=log[(first+i-1)%M.logCapacity+1] end
        local open,busy,remembered=0,0,0
        for _ in pairs(pending) do open=open+1 end
        for _ in pairs(running) do busy=busy+1 end
        for _,mine in pairs(memory) do for _ in pairs(mine) do remembered=remembered+1 end end
        return {enabled=enabled,missing=missing or false,trace=trace,counts=copy(counts),reasons=copy(reasons),
            defensiveContingencies=defensiveContingencies,
            pending=open,running=busy,judging=#judging,remembered=remembered,log=rows,lastError=lastError or false,
            markError=markError or false,guardError=guardError or false,weaponError=weaponError or false,
            wardError=wardError or false,zoneError=zoneError or false,witError=witError or false,
            orderError=orderError or false,tableError=tableError or false,wit=witOn,tactics=api:tactics(),search=seeker:inspect(),
            readings={hits=readings.hits,reads=readings.reads,unsigned=readings.unsigned,kept=readings.count,
                areaHits=readings.areaHits,areaReads=readings.areaReads,areaUnsigned=readings.areaUnsigned,
                actorHits=readings.actorHits},
            stealth=hider:inspect(),moving=(function()
                local n=0;for _ in pairs(moves) do n=n+1 end;return n end)(),waiting=(function()
                local n=0;for _,w in pairs(waits) do if not w.over then n=n+1 end end;return n end)(),stays=(function()
                local c={};for id,s in pairs(stays) do c[id]={stay=s.stay,left=s.left} end;return c end)(),dispels=(function()
                local c={};for id,b in pairs(dispels) do c[id]={tried=b.tried,sources=b.sources} end;return c end)()}
    end
    return api
end
return M
