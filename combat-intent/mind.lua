-- How a creature thinks: the knobs that may differ between groups and single creatures
-- (Christopher, 2026-10-18: "Gruppen und einzelne Kreaturen müssen verschiedene Intelligenzen
-- haben"). The default profile, and each creature's wit around danger zones (M.wit); further
-- profiles for creatures or groups are designed with him fight by fight. Plain values; nothing
-- here touches the engine.
local M={}
M.default={
    -- 0 to 1: how much the group's plan counts (its focus target, one disabler per target).
    coordination=1,
    -- Chance to take the best option outright; otherwise a random near-best one. Its wit scales
    -- how often it strays (M.STRAY). A strategic mind such as Irenicus would sit close to 1, never
    -- at it.
    best=0.6,
    -- Near-best: within this share below the best score.
    band=0.2,
    -- Weight of a spell's level against what it does: small spells for small jobs, strong
    -- spells kept for strong enemies.
    economy=1,
    -- Leaves a target out for a spell that had no effect on it before.
    memory=true,
    -- What it knows about enemies. 'scs': what SCS's scripts read (magic resistance,
    -- resistances, saves, level, spell protections). Knowledge a creature could not have
    -- goes in a later step.
    knowledge='scs',
    -- A spell must be worth at least this much (about a share of one enemy taken out of the
    -- fight) to be taken over a weapon attack; below it, only when no attack is worth anything.
    minValue=0.2,
    -- Extra weight of damage on the group's focus, times coordination.
    focusBonus=0.5,
    -- Worth of killing an enemy beyond the hit points taken.
    killBonus=0.5,
    -- Worth of breaking an enemy's spell, for each of its spell levels, when an attack's damage lands
    -- while the enemy casts (combat-intent/choice.lua, interrupting).
    interrupt=0.1,
    -- How often the creature sees the chance a tactic needs some wit for (interrupting a cast, for
    -- now): 1 in every decision, 0 never. Its wit scales it (M.TACTICS).
    tactics=1,
    -- Defences (step 3, third slice; Christopher, 2026-10-19: weigh them against attacks every
    -- round). Weight of what protections and buffs save against what attacks take.
    caution=1,
    -- Seconds of a fight a protection or buff counts for at most.
    horizon=18,
    -- Seconds after a defence before the next one, like SCS's redefend timer (7 or 8), so the
    -- caster attacks in between, unless it is in acute danger: it would lose this share of its
    -- hit points left in a round, with what protects it now.
    redefend=7,
    acute=0.5,
    -- Cost of each second of casting time.
    castCost=0.02,
    -- Single-target defences cast on allies too, by resref (exceptions agreed with Christopher;
    -- none yet). Others are cast on the caster itself or as areas around it.
    allySpells={},
    -- Openers (D2a): Time Stop and Improved Alacrity when SCS would cast them, before the
    -- ranking. Under Improved Alacrity a spell of this casting time or more waits while a quicker
    -- one reaches minValue (SCS's slow spells).
    openers=true,
    slowSpeed=6,
    -- Touch charges (D2c): touch spells cast and struck by the engine, at enemies within
    -- touchReach range units (SCS: 10).
    touch=true,
    touchReach=10,
    -- Weapon attacks (D2c): the weapon in hand as an attack, and spells that conjure one.
    weapons=true,
    -- Its own weapon counts for its own buffs (Kai, Whirlwind Attack, rages, potions): fighters and
    -- monsters swing (M.FAMILIES), casters cast.
    ownWeapon=false,
    -- It goes for its enemies as SCS's fighters and monsters do (their MoveToObject blocks): a touch
    -- strike at any enemy it sees, and a teleport it has into melee (combat-intent/choice.lua):
    -- fighters and monsters (M.FAMILIES). A caster strikes no further than touchReach. Every
    -- creature that can walk goes to the enemy its weapon attacks, the walk lowering the worth
    -- (combat-intent/weapons.lua).
    chase=false,
    -- It attacks whenever nothing else is worth more, whatever standing next to the enemy costs;
    -- that cost only chooses between targets (Christopher, 2026-10-25): fighters and monsters
    -- (M.FAMILIES). Casters weigh it.
    alwaysAttack=false,
    -- Body weapons (a bite and a spit, a sting, a gaze: weapons the creature cannot lay down,
    -- combat-intent/arsenal.lua): how much of the times it does not take its best option it draws
    -- among all of them by their worth (combat-intent/choice.lua, M.varied), and whether it steps back
    -- from melee to use one that shoots, whatever its wit. 0 and false: always the best one, and a
    -- step back only as a tactic. Christopher, 2026-11-10: a creature the engine takes over keeps what
    -- it was known for.
    bodyMix=1,
    bodyRetreat=true,
    -- Summons (D3c): no more summoning once this many summoned allies are in view (the game's own
    -- limit for summoned creatures is five).
    summonCap=5,
    -- Seconds the rest of a fight counts for at most (combat-intent/threat.lua, M.rest): a summons
    -- fights over the rest of the fight, as both sides' strength makes it.
    fightCap=60,
    -- The caster's own clouds and storms (combat-intent/choice.lua): 'learned' counts the
    -- explosions each enemy is expected to sit through, by the cheaper of staying and walking out
    -- and by what the group has seen it do in clouds; 'best' only by the cheaper choice; 'once'
    -- counts one explosion.
    clouds='learned',
    -- How long the creature searches for enemies it cannot see, as a share of its wit's patience
    -- (combat-intent/search.lua): labs and fight designs can stretch or shorten it.
    searchPatience=1,
    -- Hiding (F2f, combat-intent/stealth.lua): a thief that sees no enemy hides in shadows with the
    -- game's own skill and roll, by its wit; labs can switch it off.
    hide=true,
    -- Wit around danger zones (M.wit): 'mastermind', 'clever', 'normal' or 'dull'; score 0..100,
    -- how seriously the creature takes harm from them (1 for a WIS of 10), and painless=true for
    -- mindless undead/constructs that never flee clouds from pain.
    wit='clever',
    witScore=68,
    danger=1,
    painless=false,
    -- Difficulty (1..5, Core=3) and creative/reactive tactical levers (DIFFICULTY-01, AI-01, REACTIVE-01).
    difficulty=3,
    creativeTactics=true,
    decoySense=true,
    allyPeel=0,
    woundedRally=false,
    antiCast=true,
    chokepoint=true,
    chokepointChance=1,
    crisisPlanB=true,
    crisisChance=0,
    tacticalPacing=true,
    leaderCalls=true,
    reactiveProjectiles=true,
    reactiveBurstCounters=true,
    leaderSpacing=true,
    consumableDrive=1.0,
    castReactionDelay=0.40,
    projectileReactionDelay=0.85,
    switchLag=0,
    commitRounds=0,
    focusOverloadCap=99,
    focusOverloadPenalty=0,
}

M.CREATIVE={creativeTactics=true,decoySense=true,allyPeel=0,woundedRally=false,antiCast=true,
    chokepoint=true,crisisPlanB=true,tacticalPacing=true,leaderCalls=true,
    reactiveProjectiles=true,reactiveBurstCounters=true,leaderSpacing=true}

local function share(v) return type(v)=='number' and v==v and v>=0 and v<=1 end
local function amount(v) return type(v)=='number' and v==v and v>=0 and v<=1000 end
local function positive(v) return amount(v) and v>0 end
local function bool(v) return type(v)=='boolean' end
local function diffLevel(v) return type(v)=='number' and v==v and v>=1 and v<=5 and v==math.floor(v) end
local function resrefs(v)
    if type(v)~='table' then return false end
    for k,x in pairs(v) do
        if type(k)~='string' or not k:match('^[%w#_%-]+$') or #k>8 or x~=true then return false end
    end
    return true
end
local CHECKS={coordination=share,best=share,band=share,economy=amount,minValue=amount,
    focusBonus=amount,killBonus=amount,interrupt=amount,tactics=share,caution=amount,horizon=amount,redefend=amount,acute=share,
    castCost=amount,allySpells=resrefs,slowSpeed=amount,touchReach=amount,summonCap=amount,fightCap=amount,
    searchPatience=amount,bodyMix=share,
    bodyRetreat=bool,openers=bool,touch=bool,weapons=bool,ownWeapon=bool,chase=bool,alwaysAttack=bool,
    hide=bool,memory=bool,painless=bool,
    knowledge=function(v) return v=='scs' end,
    clouds=function(v) return v=='learned' or v=='best' or v=='once' end,
    wit=function(v) return v=='mastermind' or v=='clever' or v=='normal' or v=='dull' end,
    witScore=function(v) return type(v)=='number' and v==v and v>=0 and v<=100 end,
    danger=positive,
    difficulty=diffLevel,
    creativeTactics=bool,decoySense=bool,allyPeel=amount,woundedRally=bool,
    antiCast=bool,chokepoint=bool,chokepointChance=share,crisisPlanB=bool,crisisChance=share,
    tacticalPacing=bool,leaderCalls=bool,reactiveProjectiles=bool,reactiveBurstCounters=bool,leaderSpacing=bool,
    consumableDrive=amount,castReactionDelay=amount,projectileReactionDelay=amount,
    switchLag=amount,commitRounds=amount,focusOverloadCap=amount,focusOverloadPenalty=share}

local function copy(t)
    local c={}
    for k,v in pairs(t) do c[k]=type(v)=='table' and copy(v) or v end
    return c
end

-- The default profile with the given changes, or nil and the first bad field.
function M.new(changes)
    local mind=copy(M.default)
    if changes==nil then return mind end
    if type(changes)~='table' then return nil,'changes' end
    for k,v in pairs(changes) do
        local check=CHECKS[k]
        if not check or not check(v) then return nil,tostring(k) end
        mind[k]=v
    end
    return mind
end

-- The default profile with creative tactical levers enabled and optional changes layered on top.
function M.creative(changes)
    if changes~=nil and type(changes)~='table' then return nil,'changes' end
    local merged={}
    for k,v in pairs(M.CREATIVE) do merged[k]=v end
    if changes then for k,v in pairs(changes) do merged[k]=v end end
    return M.new(merged)
end

-- What a family's script changes in the profile: fighters and monsters fight with their weapons,
-- walk to the enemies they attack and always attack when nothing else is worth more.
M.FAMILIES={fighter={ownWeapon=true,chase=true,alwaysAttack=true},
    monster={ownWeapon=true,chase=true,alwaysAttack=true}}
-- The profile base as a creature of the family ('mage', 'priest', 'fighter' or 'monster') thinks.
function M.forFamily(base,family)
    local changes=M.FAMILIES[family]
    if not changes then return base end
    local m=copy(base)
    for k,v in pairs(changes) do m[k]=v end
    return m
end

local function number(v) return type(v)=='number' and v==v and v>-math.huge and v<math.huge end
local function clamp(v,a,b) if v<a then return a elseif v>b then return b end return v end

-- Wit (docs/research/MIND-01-wit-and-difficulty.md; Christopher, 2026-10-23 to 2026-11-29):
-- 4 tiers ('dull', 'normal', 'clever', 'mastermind') and a 0..100 score from 5 factors:
-- archetype base, non-linear AD&D 2e INT/WIS curve (8..13 lazy-stat plateau), cautious level
-- nuance (-2..+6), proportional difficulty shift, and encounter/lab overrides. Mindless constructs
-- and undead ('mindless', painless=true) are kept apart from instinct-driven animals ('feral').
M.STEPS={dull=true,normal=true,clever=true,mastermind=true}
M.RANK={dull=1,normal=2,clever=3,mastermind=4}
-- Representative score and INT for step-only overrides.
M.STEP_SCORE={dull=12,normal=38,clever=62,mastermind=92}
M.STEP_INT={dull=1,normal=10,clever=15,mastermind=18}
M.BANDS={dull={0,24},normal={25,54},clever={55,84},mastermind={85,100}}
-- Non-linear AD&D 2e stat points: 8..13 is flat (0) so lazy 9/10/12 CRE fills don't skew Wit;
-- 15..18 rises clearly and 19+ jumps sharply.
M.STAT_CURVE={[14]=3,[15]=6,[16]=10,[17]=15,[18]=21,[19]=29,[20]=34,[21]=38}
function M.statPoints(v)
    if not number(v) then return 0 end
    if v<=3 then return -34 end
    if v==4 then return -28 end
    if v==5 then return -24 end
    if v<=7 then return -5 end
    if v<=13 then return 0 end
    return M.STAT_CURVE[v] or 40
end
-- Steps by 0..100 score: dull < 25, normal < 55, clever < 85, mastermind >= 85.
M.DULL_SCORE=25
M.CLEVER_SCORE=55
M.MASTERMIND_SCORE=85
-- Minimum unshifted raw score needed before difficulty can lift a creature into mastermind.
M.MASTERMIND_RAW_FLOOR=76
-- INT and WIS pairs creature files carry as templates (MIND-01's census): they say nothing.
M.TEMPLATES={[9]={[9]=true},[16]={[9]=true}}
-- Difficulty (1 to 5, Normal/Core 3): points added/subtracted on Easy..Insane.
M.NORMAL_DIFFICULTY=3
M.DIFFICULTY_STEP=2
-- Danger weight: 1 at a WIS of 10, this much more or less for each point, within its bounds.
M.DANGER_PER_WIS=0.05
M.DANGER_MIN=0.5
M.DANGER_MAX=1.5
M.GROUPS={
    -- Mindless undead, constructs and slimes: dull on every setting, feel no pain.
    mindless={base=8,int=1,top='dull',painless=true},
    -- Animals and beasts: dull by default unless meant INT says otherwise, strong pack/survival instinct.
    feral={base=16,int=3,top='dull',feral=true},
    -- Brutes: normal on Core+, dull below, never clever by difficulty alone.
    low={base=32,int=7,top='normal'},
    -- The peoples and everyone not listed.
    average={base=40,int=10},
    -- Regular casters (mage/priest scripts whose race/class is not high or elder).
    caster={base=46,int=15},
    -- High-tier outsiders, vampires, yuan-ti, githyanki, will-o'-wisps.
    high={base=60,int=15},
    -- Apex minds: beholders, mind flayers, dragons, liches, celestials, rakshasas.
    elder={base=78,int=17},
}
-- Casters (mage and priest scripts) start at least in the caster group, while high/elder races keep theirs.
M.CASTERS={mage=true,priest=true}
M.CASTER_GROUP='caster'
M.BY_CLASS={SKELETON='mindless',GOLEM_IRON='mindless',GOLEM_FLESH='mindless',GOLEM_STONE='mindless',
    GOLEM_CLAY='mindless',GOLEM_ICE='mindless',SKELETON_WARRIOR='average'}
M.BY_RACE={
    GOLEM='mindless',KEG='mindless',SHRIEKER='mindless',SKELETON='mindless',SLIME='mindless',ZOMBIE='mindless',
    ANKHEG='feral',BASILISK='feral',BEAR='feral',BEETLE='feral',BIRD='feral',CARRIONCRAWLER='feral',
    CAT='feral',CHIMERA='feral',DOG='feral',GIBBERLING='feral',MAMMAL='feral',MIMIC='feral',RABBIT='feral',
    REPTILE='feral',WOLF='feral',WORG='feral',
    BUGBEAR='low',ELEMENTAL='low',ETTERCAP='low',ETTIN='low',GHOUL='low',GIANT='low',GNOLL='low',HARPY='low',
    HOOK_HORROR='low',LIZARDMAN='low',MINOTAUR='low',OGRE='low',OTYUGH='low',SHAMBLING_MOUND='low',
    SPIDER='low',TROLL='low',UMBERHULK='low',WYVERN='low',YETI='low',
    DEMONIC='high',GENIE='high',GITHYANKI='high',HALF_DRAGON='high',SALAMANDER='high',SUCCUBUS='high',
    VAMPIRE='high',VAMPYRE='high',['WILL-O-WISP']='high',YUANTI='high',
    ANTISOLAR='elder',BEHOLDER='elder',DARKPLANATAR='elder',DEMILICH='elder',DRAGON='elder',LICH='elder',
    MIND_FLAYER='elder',PLANATAR='elder',RAKSHASA='elder',SOLAR='elder',
}
M.BY_GENERAL={WEAPON='mindless',ANIMAL='feral'}

-- The group of c's kind: c.family ('mage', 'priest', 'fighter' or 'monster') and the IDS names
-- c.class, c.race and c.general.
function M.group(c)
    c=type(c)=='table' and c or {}
    local raw=M.BY_CLASS[c.class] or M.BY_RACE[c.race] or M.BY_GENERAL[c.general]
    if M.CASTERS[c.family] then
        if raw=='high' or raw=='elder' then return raw end
        return M.CASTER_GROUP
    end
    return raw or 'average'
end
-- Whether a file's INT and WIS mean something: an INT above 0 that is not part of a template pair.
function M.meant(int,wis)
    if not number(int) or int<=0 then return false end
    return not (M.TEMPLATES[int] and M.TEMPLATES[int][wis])
end
-- Cautious level nuance (-2..+6) for intelligent groups; brutes, animals and mindless ignore level.
function M.levelPoints(lv,group)
    if group=='mindless' or group=='feral' or group=='low' then return 0 end
    if not number(lv) or lv<=0 then return 0 end
    if lv<=2 then return -2 end
    if lv<=4 then return 0 end
    if lv<=6 then return 1 end
    if lv<=8 then return 2 end
    if lv<=11 then return 3 end
    if lv<=15 then return 4 end
    if lv<=19 then return 5 end
    return 6
end
-- The step a 0..100 score makes.
function M.step(score)
    if score<M.DULL_SCORE then return 'dull' end
    if score<M.CLEVER_SCORE then return 'normal' end
    if score<M.MASTERMIND_SCORE then return 'clever' end
    return 'mastermind'
end
-- A creature's wit from plain values: c.int, c.wis, c.level, c.general, c.race, c.class, c.family,
-- c.difficulty (1 to 5), c.resref, and optional inline order fields (c.witOverride, c.witBonus, c.witFrom).
-- overrides (optional) holds lab/resref overrides ({step, wit, witBonus, witFrom, wis}).
function M.wit(c,overrides)
    c=type(c)=='table' and c or {}
    local o=type(overrides)=='table' and type(c.resref)=='string' and overrides[c.resref:upper()] or nil
    if type(o)~='table' then o=nil end
    local hasDiff=number(c.difficulty)
    local effDiff=hasDiff and clamp(math.floor(c.difficulty),1,5) or M.NORMAL_DIFFICULTY
    local meant=M.meant(c.int,c.wis)
    local group=M.group(c)
    local info=M.GROUPS[group]
    local top=info.top
    local witFrom=(o and number(o.witFrom) and o.witFrom) or (number(c.witFrom) and c.witFrom) or 1
    local ordActive=effDiff>=witFrom
    local hardStep=(o and M.STEPS[o.wit] and ordActive and o.wit) or (ordActive and M.STEPS[c.witOverride] and c.witOverride) or nil
    local softStep=o and M.STEPS[o.step] and o.step or nil
    local bonus=0
    if ordActive then
        local b=(o and number(o.witBonus) and o.witBonus) or (number(c.witBonus) and c.witBonus) or 0
        bonus=clamp(b,-50,50)
    end
    local hasOverride=(hardStep~=nil or softStep~=nil or bonus~=0)
    local painless=(group=='mindless') and not hardStep and not softStep
    local base=info.base
    if group=='feral' and meant and c.int>=8 then base=30
    elseif group=='low' and meant and c.int>=15 then base=42 end
    local statPts=0
    if meant and not softStep then
        if c.int<=5 and group~='high' and group~='elder' then
            statPts=M.statPoints(c.int)
        else
            local ci=M.statPoints(c.int)
            local cw=number(c.wis) and c.wis>0 and M.statPoints(c.wis) or 0
            if group=='high' or group=='elder' then ci,cw=math.max(0,ci),math.max(0,cw) end
            local hi,lo=math.max(ci,cw),math.min(ci,cw)
            statPts=math.floor(hi+0.35*lo+0.5)
        end
    end
    local xpPts=softStep and 0 or M.levelPoints(c.level,group)
    local from
    local raw
    if hardStep then
        raw=clamp(M.STEP_SCORE[hardStep]+bonus,0,100)
        from='override'
    elseif softStep then
        raw=clamp(M.STEP_SCORE[softStep]+bonus,0,100)
        from='override'
    else
        raw=clamp(base+statPts+xpPts+bonus,0,100)
        from=bonus~=0 and 'override' or (meant and 'stats' or 'kind')
    end
    -- Archetype ceilings (DIFFICULTY-01 §2): mindless is 100% invariant across difficulties 1..5;
    -- feral and low are hard-capped at Core (3) unless an explicit override is active.
    local paceDiff=effDiff
    if painless then paceDiff=M.NORMAL_DIFFICULTY
    elseif (group=='feral' or group=='low') and not hasOverride and paceDiff>M.NORMAL_DIFFICULTY then
        paceDiff=M.NORMAL_DIFFICULTY
    end
    local shift=0
    if hasDiff then
        local d=paceDiff-M.NORMAL_DIFFICULTY
        if d>0 then shift=math.floor(d*(4+0.08*math.max(0,raw-30))+0.5)
        elseif d<0 then shift=d*7 end
    end
    local score=clamp(raw+shift,0,100)
    local step
    if hardStep then
        step=hardStep
        local band=M.BANDS[hardStep]
        score=clamp(score,band[1],band[2])
    else
        local own=M.step(raw)
        step=M.step(score)
        if top and not softStep and M.RANK[step]>M.RANK[top] then
            step=M.RANK[own]>M.RANK[top] and own or top
        end
        if step=='mastermind' and not softStep and raw<M.MASTERMIND_RAW_FLOOR then
            step='clever'
        end
    end
    local intBase=softStep and M.STEP_INT[softStep] or (meant and c.int or info.int)
    local wisBase=(o and number(o.wis) and o.wis) or (meant and number(c.wis) and c.wis>0 and ((group=='high' or group=='elder') and math.max(10,c.wis) or c.wis)) or 10
    local statShift=hasDiff and M.DIFFICULTY_STEP*(paceDiff-M.NORMAL_DIFFICULTY) or 0
    local effInt,effWis=intBase+statShift,wisBase+statShift
    local feral=(group=='feral') and step=='dull' and not hardStep and not softStep
    local danger
    if painless then danger=0.5
    elseif feral then danger=clamp(1.35+(effWis-10)*M.DANGER_PER_WIS,1.1,1.5)
    else
        danger=clamp(1+(effWis-10)*M.DANGER_PER_WIS,M.DANGER_MIN,M.DANGER_MAX)
        if group=='low' and hasDiff and paceDiff<=2 then
            danger=danger*(paceDiff==1 and 0.75 or 0.88)
        end
    end
    return {step=step,score=score,raw=raw,danger=danger,painless=painless,feral=feral,
        int=effInt,wis=effWis,from=from,group=group,difficulty=hasDiff and effDiff or nil,
        hasOverride=hasOverride}
end
-- Fallbacks when M.withWit is called with a step-only synthetic table (no score field).
M.TACTICS={mastermind=0.95,clever=0.75,normal=0.45,dull=0}
M.STRAY={mastermind=0.2,clever=0.5,normal=1,dull=1.5}
M.COORDINATION={mastermind=1,clever=0.8,normal=0.5,dull=0.2}
local CONSUMABLE_DRIVE={0.55,0.75,1.0,1.25,1.35}
local CAST_DELAY={dull=0.45,normal=0.45,clever=0.40,mastermind=0.30}
local PROJ_DELAY={dull=99,normal=99,clever=0.85,mastermind=0.45}

local function applyStepLevers(m,step,group,painless,diff)
    if painless then
        m.wit='dull'
        m.coordination=0.10
        m.tactics=0
        m.switchLag=0
        m.commitRounds=0
        m.focusOverloadCap=99
        m.focusOverloadPenalty=0
        m.chokepointChance=0
        m.antiCast=false
        m.crisisChance=0
        m.castReactionDelay=0.45
        m.projectileReactionDelay=99
        m.consumableDrive=1.0
        m.clouds='once'
        return m
    end
    m.castReactionDelay=CAST_DELAY[step] or 0.45
    m.projectileReactionDelay=PROJ_DELAY[step] or 99
    if m.creativeTactics==false then
        m.decoySense=false
        m.antiCast=false
        m.chokepoint=false
        m.chokepointChance=0
        m.crisisPlanB=false
        m.crisisChance=0
        m.allyPeel=0
        m.woundedRally=false
    else
        m.antiCast=(m.antiCast~=false) and step~='dull'
        if m.chokepoint==false or step=='dull' then
            m.chokepointChance=0
        elseif group=='low' then
            m.chokepointChance=0.18
        else
            m.chokepointChance=1.0
        end
        local d=diff or m.difficulty or M.NORMAL_DIFFICULTY
        if m.crisisPlanB==false or d<=3 or step=='dull' or step=='normal' then
            m.crisisChance=0
        elseif step=='clever' then
            m.crisisChance=0.28
        else
            m.crisisChance=1.0
        end
    end
    return m
end

local function applyDifficulty(m,difficulty,meta,killBase)
    if m.painless==true then
        return applyStepLevers(m,'dull','mindless',true,difficulty)
    end
    local d=clamp(math.floor(difficulty),1,5)
    local group=(meta and meta.group) or m.group
    local hasOverride=(meta and meta.hasOverride) or m.hasOverride
    local effD=((group=='feral' or group=='low') and not hasOverride and d>3) and 3 or d
    m.difficulty=effD
    if effD==1 then
        m.switchLag=2.0
        m.commitRounds=2
        m.focusOverloadCap=1
        m.focusOverloadPenalty=0.45
    elseif effD==2 then
        m.switchLag=1.0
        m.commitRounds=1
        m.focusOverloadCap=2
        m.focusOverloadPenalty=0.25
    else
        m.switchLag=0
        m.commitRounds=0
        m.focusOverloadCap=99
        m.focusOverloadPenalty=0
    end
    m.consumableDrive=CONSUMABLE_DRIVE[effD] or 1.0
    if (meta and meta.feral) or m.feral then
        local kb=killBase or m.killBonus or M.default.killBonus
        if effD==1 then m.killBonus=kb*1.0
        elseif effD==2 then m.killBonus=kb*1.25
        else m.killBonus=kb*1.6 end
    end
    if m.tacticalPacing==true then
        local coord=number(m.coordination) and m.coordination or 1
        local tactics=number(m.tactics) and m.tactics or 1
        local best=number(m.best) and m.best or 0.6
        local band=number(m.band) and m.band or 0.2
        local redefend=number(m.redefend) and m.redefend or 7
        local interrupt=number(m.interrupt) and m.interrupt or 0.1
        local focusBonus=number(m.focusBonus) and m.focusBonus or 0.5
        if effD<=2 then
            m.coordination=clamp(coord*0.45,0,1)
            m.tactics=clamp(tactics*0.5,0,1)
            m.best=clamp(best-0.15,0.25,0.92)
            m.band=clamp(band+(effD==1 and 0.16 or 0.12),0,0.5)
            m.redefend=redefend+(effD==1 and 3.0 or 2.5)
            m.interrupt=interrupt*0.6
        elseif effD==3 then
            if not m.feral then m.coordination=clamp(coord*0.72,0,1) end
            m.tactics=clamp(tactics*0.65,0,1)
            m.best=clamp(best-0.10,0.35,0.78)
            m.band=clamp(band+0.06,0,0.4)
            m.redefend=redefend+1.5
        elseif effD==4 then
            m.best=clamp(best,0,0.92)
            m.interrupt=interrupt*1.15
        else
            m.best=clamp(best+0.05,0,0.92)
            m.focusBonus=focusBonus*1.15
            m.interrupt=interrupt*1.25
            m.redefend=math.max(4,redefend-1.5)
        end
    else
        m.best=clamp(number(m.best) and m.best or 0.6,0,0.92)
    end
    return applyStepLevers(m,m.wit,group,false,effD)
end

-- The profile base with wit w: continuous curves from w.score when present, else step fallbacks.
function M.withWit(base,w)
    local m=copy(base)
    local step=M.STEPS[w.step] and w.step or nil
    m.wit=step or w.step
    m.danger=w.danger
    m.painless=w.painless==true
    m.feral=w.feral==true
    if w.group then m.group=w.group end
    if w.hasOverride~=nil then m.hasOverride=w.hasOverride end
    local tacticsBase=type(base.tactics)=='number' and base.tactics or 1
    local bestBase=share(base.best) and base.best or M.default.best
    local coordBase=share(base.coordination) and base.coordination or 1
    local killBase=number(base.killBonus) and base.killBonus or M.default.killBonus
    if number(w.score) then
        local sc=clamp(w.score,0,100)
        m.witScore=sc
        local tact=step=='dull' and 0 or clamp(0.30+(sc-25)*(0.68/75),0.30,0.98)
        m.tactics=tacticsBase*tact
        local stray=step=='dull' and (w.feral and 1.35 or 1.5) or clamp(1.25-(sc-25)*(1.10/75),0.15,1.25)
        m.best=clamp(1-(1-bestBase)*stray,0,1)
        local coord=w.painless and 0.10 or (w.feral and 0.65) or (step=='dull' and 0.20) or clamp(0.35+(sc-25)*(0.65/75),0.35,1.0)
        m.coordination=clamp(coordBase*coord,0,1)
        if w.painless then m.killBonus=killBase*0.2
        elseif w.feral then m.killBonus=killBase*1.6 end
    else
        m.witScore=M.STEP_SCORE[step] or 68
        m.tactics=tacticsBase*(M.TACTICS[step] or 1)
        m.best=clamp(1-(1-bestBase)*(M.STRAY[step] or 1),0,1)
        m.coordination=clamp(coordBase*(M.COORDINATION[step] or 1),0,1)
    end
    if step=='dull' then m.clouds='once' elseif step=='normal' and m.clouds=='learned' then m.clouds='best' end
    if number(w.difficulty) then
        return applyDifficulty(m,w.difficulty,w,killBase)
    end
    return applyStepLevers(m,step,w.group,m.painless,m.difficulty)
end

-- Scale squad coordination, tactical discipline and human fallibility by difficulty (1..5) without
-- changing hit points or damage.
function M.withDifficulty(base,difficulty,meta)
    if type(base)~='table' or base.tacticalPacing~=true or not number(difficulty) then return base end
    local m=copy(base)
    return applyDifficulty(m,difficulty,meta)
end
return M
