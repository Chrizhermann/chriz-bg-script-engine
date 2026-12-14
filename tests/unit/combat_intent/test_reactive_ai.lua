-- Phase 2 Reactive AI tests (REACTIVE-01):
-- Incoming area projectiles, burst-buff counters, Enrage immunities, and leader anti-AoE spacing.
local mind=require('combat-intent.mind')
local targeting=require('combat-intent.targeting')
local reactive=require('combat-intent.reactive')
local choice=require('combat-intent.choice')
local spells=require('combat-intent.spells')
local groups=0

local function fx(op,fields)
    local e={opcode=op,target=2,power=0,p1=0,p2=0,timing=0,resist=1,duration=0,prob1=100,prob2=0,
        res='',dice=0,sides=0,save=0,saveBonus=0,special=0}
    for k,v in pairs(fields or {}) do e[k]=v end
    return e
end
local SINGLE={kind='PRO',resref='SINGLE',type=2,speed=20,flags=0,extFlags=0}
local function area(radius,flags)
    return {kind='PRO',resref='AREA',type=3,speed=20,flags=0,extFlags=0,areaFlags=flags or 0,trigger=30,
        radius=radius,coneWidth=0}
end
local function spell(resref,level,effects,ability,pro)
    local a={form=1,flags=0,location=2,target=1,targetCount=0,range=30,minLevel=1,speed=3,projectile=2,effects=effects}
    for k,v in pairs(ability or {}) do a[k]=v end
    local r={kind='SPL',resref=resref,name=0,flags=1024,spellType=1,exclusion=0,school=0,secondary=0,
        level=level,abilities={a},casting={}}
    return spells.classify(r,1,function(kind,key)
        if kind=='PRO' then return key==2 and (pro or SINGLE) or (pro or area(160)) end
    end,{level=10})
end

local FIRE=8*65536
local fireball=spell('SPWI304',3,{fx(12,{p2=FIRE,dice=10,sides=6,power=3,save=1,special=256})},{target=4,projectile=98},area(160))
local hold=spell('SPPR208',2,{fx(175,{p2=3,p1=1,duration=30,save=1})},{speed=2})
local slow=spell('SPWI312',3,{fx(40,{duration=60})},{speed=3})
local pfmw=spell('SPWI611',6,{fx(120,{p1=6,duration=24,target=1})},{target=5,speed=1})
local fastFireWard=spell('SPPR215',2,{fx(30,{p1=100,duration=60,target=1})},{target=5,speed=1})
local slowFireWard=spell('SPWI500',5,{fx(30,{p1=100,duration=60,target=1})},{target=5,speed=6})
local fireResPot=spells.classify({kind='ITM',resref='POTN02',flags=0,abilities={{form=3,flags=0,location=3,target=5,
    speed=0,projectile=1,effects={fx(30,{p1=100,duration=60,target=1})}}}},1,function() end,{level=1})
local slowItem=spells.classify({kind='ITM',resref='SLOWITM',flags=0,abilities={{form=3,flags=0,location=3,target=5,
    speed=5,projectile=1,effects={fx(30,{p1=100,duration=60,target=1})}}}},1,function() end,{level=1})
local dimDoor=spells.classify({kind='SPL',resref='SPWI402',name=0,flags=0,spellType=1,exclusion=0,school=0,secondary=0,
    level=4,abilities={{form=1,flags=0,location=2,target=4,range=40,speed=1,projectile=1,
    effects={fx(124,{target=1})}}},casting={}},1,function() end,{level=10})

local function row(resref,s,level)
    return {resref=resref,level=level,ready=1,memorized=1,usable=true,list='mage',spell=s}
end
local function enemy(id,fields)
    local e={id=id,x=200,y=100,hp=50,maxHp=50,ac=6,state=0,held=0,sanctuary=0,mr=0,action=0,actee=-1,
        ids={ea=2,general=1,race=1,class=2,specific=0,gender=1,alignment=0x11},protections={},
        saves={spell=20,breath=20,death=20,wand=20,poly=20},resist={},level=10,
        attack={apr=2,thac0=8,damage=10,ranged=false}}
    for k,v in pairs(fields or {}) do e[k]=v end
    return e
end

-- 1. Reflex tiers & human reaction latency (never tick-0).
do
    local mDull=mind.withWit(mind.new(),{step='dull',difficulty=5})
    local mNorm=mind.withWit(mind.new(),{step='normal',difficulty=3})
    local mClev=mind.withWit(mind.new(),{step='clever',difficulty=4})
    local mMast=mind.withWit(mind.new(),{step='mastermind',difficulty=5})

    local proj={dest={x=180,y=100},radius=160,pointTargeted=true,elapsedSeconds=0.6,timeToImpact=2.0,spell=fireball}
    local base={tick=100,mind=mDull,inFlight={proj},
        frame={self={id=1,x=100,y=100,hp=35,maxHp=35,ac=8,speed=120,state=0,saves={spell=20},resist={},protections={}},
            enemies={enemy(11,{x=400})},allies={}}}
    assert(reactive.evaluateProjectiles(base)==nil) -- dull never dodges
    base.mind=mNorm;assert(reactive.evaluateProjectiles(base)==nil) -- normal never dodges
    base.orders={reflex='mastermind'} -- orders.reflex override lets even normal/agile beast dodge!
    local d=reactive.evaluateProjectiles(base)
    assert(d and d.kind=='dodge' and d.reason=='rim-dodge')
    base.orders=nil

    -- Tick-0 / below reactionDelay -> nil!
    base.mind=mMast
    proj.elapsedSeconds=0.2
    assert(reactive.evaluateProjectiles(base)==nil)
    proj.elapsedSeconds=0.5
    assert(reactive.evaluateProjectiles(base).reason=='rim-dodge')

    -- Clever waits 0.85s, and dodges ONLY if hasted & near outer rim (>= 0.55 * radius).
    base.mind=mClev
    proj.elapsedSeconds=0.6;assert(reactive.evaluateProjectiles(base)==nil)
    proj.elapsedSeconds=0.9
    -- Dist is 80 = 0.50 * 160, and not hasted -> nil
    assert(reactive.evaluateProjectiles(base)==nil)
    base.frame.self.state=targeting.STATE.hasted
    assert(reactive.evaluateProjectiles(base)==nil) -- still center-ish (0.50 < 0.55)
    base.frame.self.x=80 -- dist = 100 = 0.625 * 160 >= 0.55 * 160, hasted -> dodges rim!
    assert(reactive.evaluateProjectiles(base).reason=='rim-dodge')
end
groups=groups+1

-- 2. Protection/immunity pre-filter & winning cast vs emergency-only own-cast abort.
do
    local mMast=mind.withWit(mind.new(),{step='mastermind',difficulty=5})
    local mClev=mind.withWit(mind.new(),{step='clever',difficulty=4})
    local proj={dest={x=140,y=100},radius=160,pointTargeted=true,elapsedSeconds=0.6,timeToImpact=1.5,spell=fireball}
    local inp={tick=100,mind=mMast,inFlight={proj},
        frame={self={id=1,x=100,y=100,hp=40,maxHp=40,ac=8,speed=160,state=0,saves={spell=20},
            resist={fire=100},protections={}},enemies={enemy(11,{x=400})},allies={}}}
    -- Fire-immune actor ignores fireball completely.
    assert(reactive.evaluateProjectiles(inp)==nil)
    inp.frame.self.resist={}
    inp.frame.self.protections={{opcode=102,p1=3}} -- Minor Globe blocks level 3 fireball
    assert(reactive.evaluateProjectiles(inp)==nil)
    inp.frame.self.protections={}

    -- Winning cast (castingRemaining < timeToImpact) always finishes!
    inp.frame.self.castingRemaining=0.9
    assert(reactive.evaluateProjectiles(inp)==nil)

    -- Slow cast that cannot finish before impact (2.5 >= 1.5):
    -- Near-lethal (10d6 avg 35 >= 0.65 * 40 = 26) + mastermind + pointTargeted + real speed clears radius -> abort & dodge!
    inp.frame.self.castingRemaining=2.5
    local ab=reactive.evaluateProjectiles(inp)
    assert(ab and ab.kind=='dodge' and ab.abortCast==true and ab.reason=='emergency-abort-dodge')

    -- If HP is high enough that net harm < 65% HP (35 < 0.65 * 80 = 52) -> NEVER aborts cast!
    inp.frame.self.hp,inp.frame.self.maxHp=80,80
    assert(reactive.evaluateProjectiles(inp)==nil)

    -- Clever never aborts own cast even when lethal!
    inp.frame.self.hp,inp.frame.self.maxHp=40,40
    inp.frame.self.state=targeting.STATE.hasted
    inp.mind=mClev;proj.elapsedSeconds=1.0
    assert(reactive.evaluateProjectiles(inp)==nil)

    -- Tracking projectile (pointTargeted=false) never aborts cast via walking!
    inp.mind=mMast;proj.pointTargeted=false;proj.targetId=1
    assert(reactive.evaluateProjectiles(inp)==nil)
end
groups=groups+1

-- 3. Dynamic pre-impact shield/potion (strict .ITM/.SPL speed check) & splash isolation.
do
    local mMast=mind.withWit(mind.new(),{step='mastermind',difficulty=5})
    -- Tracking fireball arriving in 1.2s (cannot walk out of tracking projectile).
    local tracking={dest={x=100,y=100},radius=160,pointTargeted=false,targetId=1,
        elapsedSeconds=0.6,timeToImpact=1.2,spell=fireball}
    local inp={tick=100,mind=mMast,inFlight={tracking},
        spells={row('SPWI500',slowFireWard,5)},
        items={{resref='SLOWITM',abilities={{effect=slowItem,speed=5,uses=1}}}},
        frame={self={id=1,x=100,y=100,hp=45,maxHp=45,ac=8,aura=0,speed=100,state=0,saves={spell=20},
            resist={},protections={}},enemies={enemy(11,{x=400})},allies={}}}
    -- Both slowFireWard (speed 6 = 4.0s) and slowItem (speed 5 = 3.33s) are too slow (< 1.2s fails)!
    assert(reactive.evaluateProjectiles(inp)==nil)

    -- Add fastFireWard (speed 1 = 0.67s < 1.2s) -> casts pre-impact counter!
    inp.spells[#inp.spells+1]=row('SPPR215',fastFireWard,2)
    local d=reactive.evaluateProjectiles(inp)
    assert(d and d.resref=='SPPR215' and d.preImpact==true and d.reason=='pre-impact-counter')

    -- Carried instant potion (speed 0) wins when no fast spell is ready; respects reactiveCooldownUntil.
    inp.spells={}
    inp.items={{resref='POTN02',abilities={{effect=fireResPot,speed=0,uses=1}}}}
    d=reactive.evaluateProjectiles(inp)
    assert(d and d.resref=='POTN02' and d.use==true and d.preImpact==true)
    inp.reactiveCooldownUntil=150
    assert(reactive.evaluateProjectiles(inp)==nil)
    inp.reactiveCooldownUntil=nil

    -- Splash isolation: frontliner carrying tracking AoE near allied mage steps away to isolate splash!
    inp.items={}
    inp.frame.self.x=300;tracking.dest={x=300,y=100}
    inp.frame.allies={{id=2,x=320,y=100,hp=30,maxHp=30,state=0,ids={class=1}}}
    local iso=reactive.evaluateProjectiles(inp)
    assert(iso and iso.kind=='dodge' and iso.isolate==true and iso.reason=='splash-isolation' and iso.point.x<300)
end
groups=groups+1

-- 4. Party burst-buff counters (Whirlwind/Kai/Enrage/Improved Haste) & Enrage disable immunity.
do
    local mFighter=mind.withWit(mind.forFamily(mind.new(),'fighter'),{step='mastermind',difficulty=5})
    local mMast=mind.withWit(mind.new(),{step='mastermind',difficulty=5})
    local wwFoe0=enemy(11,{x=450,y=100,burst={kind='whirlwind',elapsedSeconds=0.2}})
    local wwFoe=enemy(11,{x=450,y=100,burst={kind='whirlwind',elapsedSeconds=0.6}})
    -- Frontline fighter (alwaysAttack=true) NEVER kites/disengages HLAs!
    local fIn={tick=100,mind=mFighter,frame={self={id=1,x=400,y=100,hp=80,maxHp=80,skins=0,state=0},
        enemies={wwFoe},allies={}}}
    assert(reactive.evaluateBurst(fIn)==nil)

    -- Reaction latency: 0.2s < 0.5s -> nil.
    local cIn={tick=100,family='mage',mind=mMast,
        spells={row('SPWI611',pfmw,6),row('SPWI312',slow,3)},
        frame={self={id=1,x=400,y=100,hp=40,maxHp=40,ac=8,skins=0,state=0,protections={}},
            enemies={wwFoe0},allies={}}}
    assert(reactive.evaluateBurst(cIn)==nil)

    -- Unwarded mastermind mage with PfMW boosts counter-spell; if PfMW is absent, takes delayed disengage on 28s CD!
    cIn.frame.enemies={wwFoe}
    local d=choice.decide(cIn)
    assert(d and d.resref=='SPWI611' and d.burstCounter==true)
    cIn.spells={}
    cIn.teleports={{resref='SPWI402',level=4,speed=1,range=400,innate=false}}
    local dDis=choice.decide(cIn)
    assert(dDis and dDis.kind=='teleport' and dDis.reason=='burst-disengage' and dDis.reactiveCooldown==28)
    -- If warded (skins > 0), mage stands firm instead of disengaging!
    cIn.frame.self.skins=5
    assert(reactive.evaluateBurst(cIn)==nil)

    -- Enrage / Berserker Rage disable immunities read IMMEDIATELY (even at elapsedSeconds=0):
    -- Hold is NEVER wasted on an enraged foe, while Slow still works!
    local ragingFoe=enemy(12,{x=180,y=100,burst={kind='enrage',elapsedSeconds=0}})
    local calmFoe=enemy(13,{x=220,y=100})
    local enrIn={tick=100,family='mage',mind=mMast,
        spells={row('SPPR208',hold,2)},
        frame={self={id=1,x=100,y=100,hp=40,maxHp=40,state=0},enemies={ragingFoe,calmFoe},allies={}}}
    assert(choice.decide(enrIn).target==13)
    enrIn.frame.enemies={ragingFoe}
    assert(select(2,choice.decide(enrIn))=='no-option')
    enrIn.spells={row('SPWI312',slow,3)}
    assert(choice.decide(enrIn).target==12)
end
groups=groups+1

-- 5. Leader anti-AoE spacing (plan.spacingOrder) biases outward without interrupting running actions.
do
    local mClever=mind.withWit(mind.new(),{step='clever',difficulty=4})
    local spPlan={obeysLeader=true,leaderActive=true,spacingOrder={x=100,y=100,radius=200}}
    local spIn={tick=100,family='mage',mind=mClever,plan=spPlan,spells={},
        frame={self={id=1,x=140,y=100,hp=40,maxHp=40,ac=8,speed=100,state=0},
            enemies={enemy(11,{x=600,y=100})},allies={}}}
    local d,why=choice.decide(spIn)
    assert(d and d.kind=='position' and why=='position' and d.reason=='leader-spacing')
    assert(targeting.distance(spPlan.spacingOrder,d.point)>=200)

    -- Disabled when obeysLeader == false or leaderSpacing == false.
    spPlan.obeysLeader=false
    assert(choice.decide(spIn).kind=='wait')
    spPlan.obeysLeader=true;mClever.leaderSpacing=false
    assert(choice.decide(spIn).kind=='wait')

    -- M.position spacingBias favors spots moving outward from spacingOrder center.
    mClever.leaderSpacing=true
    local castOpt={resref='TEST',kind='damage',worth=0.5,walk=2.0,point={x=300,y=100}}
    local inBias=reactive.spacingBias(spIn,{x=120,y=100})
    local outBias=reactive.spacingBias(spIn,{x=220,y=100})
    assert(outBias>0 and inBias<0 and outBias>inBias)
end
groups=groups+1

return groups
