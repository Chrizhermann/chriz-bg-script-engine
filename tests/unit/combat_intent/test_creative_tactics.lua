-- Consolidated Stufe 1 tests: DIFFICULTY-01 & AI-01 (8d9e996) policy levers in
-- targeting.lua, ids.lua, defence.lua, choice.lua (paired with 4-tier Wit mind.lua).
local mind=require('combat-intent.mind')
local targeting=require('combat-intent.targeting')
local ids=require('combat-intent.ids')
local defence=require('combat-intent.defence')
local choice=require('combat-intent.choice')
local spells=require('combat-intent.spells')
local groups=0

local function near(a,b) return math.abs(a-b)<1e-6 end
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
local function spell(resref,level,effects,ability,record)
    local a={form=1,flags=0,location=2,target=1,targetCount=0,range=30,minLevel=1,speed=3,projectile=2,effects=effects}
    for k,v in pairs(ability or {}) do a[k]=v end
    local r={kind='SPL',resref=resref,name=0,flags=1024,spellType=1,exclusion=0,school=0,secondary=0,
        level=level,abilities={a},casting={}}
    for k,v in pairs(record or {}) do r[k]=v end
    local pro=a.projectile==2 and SINGLE or area(120)
    return spells.classify(r,1,function(kind,key)
        if kind=='PRO' then return key==2 and SINGLE or pro end
    end,{level=10})
end

local FIRE=8*65536
local bolt=spell('TESTBOLT',3,{fx(12,{p2=FIRE,dice=6,sides=6})})
local missile=spell('TESTMM',1,{fx(12,{p1=2,p2=64*65536,dice=1,sides=4})},{speed=1,projectile=69})
local finger=spell('TESTFOD',7,{fx(13,{save=4})})
local silence=spell('TESTSIL',2,{fx(38,{duration=60})},{speed=1})
local mirror=spell('TESTMIRS',2,{fx(159,{p1=4,duration=180,target=1})},{target=5,speed=1})
local sanctuary=spell('TESTSAN',1,{fx(153,{duration=60,target=1})},{target=5,speed=1})
local pfmw=spell('TESTPFMW',6,{fx(120,{p1=6,duration=24,target=1})},{target=5,speed=1})
local potFire=spells.classify({kind='ITM',resref='POTFIRE',flags=0,itemType=9,abilities={{form=3,flags=0,location=3,
    target=1,range=25,speed=0,projectile=2,effects={fx(12,{p2=FIRE,dice=6,sides=6})}}}},
    1,function(kind,key) if kind=='PRO' and key==2 then return SINGLE end end,{level=1})
local potArm=spells.classify({kind='ITM',resref='POTARM',flags=0,abilities={{form=3,flags=0,location=3,target=5,
    speed=0,projectile=1,effects={fx(0,{p1=6,duration=60,target=1})}}}},1,function() end,{level=1})

local function row(resref,s,level)
    return {resref=resref,level=level,ready=1,memorized=1,usable=true,list='mage',spell=s}
end
local function enemy(id,fields)
    local e={id=id,x=200,y=100,hp=50,maxHp=50,ac=8,state=0,held=0,sanctuary=0,mr=0,action=0,actee=-1,
        ids={ea=2,general=1,race=1,class=2,specific=0,gender=1,alignment=0x11},protections={},
        saves={spell=20,breath=20,death=20,wand=20,poly=20},resist={},level=6}
    for k,v in pairs(fields or {}) do e[k]=v end
    return e
end
local function ally(id,fields)
    local a={id=id,x=120,y=100,hp=50,maxHp=50,ac=6,state=0,held=0,sanctuary=0,mr=0,action=0,actee=-1,
        ids={ea=255,general=1,race=1,class=2,specific=0,gender=1,alignment=0x11},
        attack={apr=1,thac0=14,damage=7,ranged=false},guard={roles={}}}
    for k,v in pairs(fields or {}) do a[k]=v end
    return a
end
local function meleeWeapon(item,dmg)
    return {item=item or 'SW1H01',damage=dmg or 8,damageType=3,apr=2,thac0=10,ranged=false,range=1,swing=1,
        flags=0,enchantment=0,slot=35,abilityNum=0}
end
local function bowWeapon(item,dmg,fields)
    local w={item=item or 'BOW05',damage=dmg or 8,damageType=4,apr=2,thac0=10,ranged=true,range=40,
        flags=0,enchantment=0,slot=36,abilityNum=0,ammo='AROW01'}
    for k,v in pairs(fields or {}) do w[k]=v end
    return w
end
local function rngStub(val)
    return {nextInt=function() return val end}
end

-- 1. Easy/Normal perception lag, tunnel-vision commitment, dogpile cap, and leader focus gate.
do
    local easyFighter=mind.withWit(mind.forFamily(mind.new(),'fighter'),{step='normal',difficulty=1})
    assert(easyFighter.switchLag==2.0 and easyFighter.commitRounds==2 and easyFighter.focusOverloadCap==1)
    local tank=enemy(11,{x=150,y=100,hp=60,maxHp=60,ac=6})
    local freshMage=enemy(12,{x=150,y=100,hp=25,maxHp=40,ac=8})
    local lagIn={tick=100,family='fighter',mind=easyFighter,
        enemySeenSeconds={[11]=5.0,[12]=0.4},
        frame={self={id=1,x=120,y=100,hp=80,maxHp=80,state=0,weapon=meleeWeapon()},
            enemies={tank,freshMage},allies={}}}
    -- Newly spotted squishy enemy (seen 0.4s < switchLag 2.0s) is held off while tank remains valid.
    assert(choice.decide(lagIn).target==11)
    lagIn.enemySeenSeconds[12]=2.2
    assert(choice.decide(lagIn).target==12)

    -- Tunnel-vision commitment: Easy fighter committed to tank (hp=60) sticks instead of pivoting to 42 HP foe.
    local softFoe=enemy(13,{x=150,y=100,hp=42,maxHp=50,ac=6})
    local commitIn={tick=100,family='fighter',mind=easyFighter,committedTarget=11,
        frame={self={id=1,x=120,y=100,hp=80,maxHp=80,state=0,weapon=meleeWeapon()},
            enemies={tank,softFoe},allies={}}}
    assert(choice.decide(commitIn).target==11)

    -- Dogpile cap: when >= focusOverloadCap other allies already attack tank, Easy spreads to foe 14.
    local openFoe=enemy(14,{x=160,y=100,hp=60,maxHp=60,ac=6})
    local dogpileIn={tick=100,family='fighter',mind=easyFighter,
        plan={attackers={[11]=1,[14]=0},obeysLeader=false,leaderActive=false},
        frame={self={id=1,x=120,y=100,hp=80,maxHp=80,state=0,weapon=meleeWeapon()},
            enemies={tank,openFoe},allies={}}}
    assert(choice.decide(dogpileIn).target==14)
    -- If self is already committed to 11, dogpile penalty does not push self off its committed target.
    dogpileIn.committedTarget=11
    assert(choice.decide(dogpileIn).target==11)

    -- Leader focus bonus gated on obeysLeader ~= false and leaderActive ~= false.
    local mageClever=mind.withWit(mind.new(),{step='clever',difficulty=4})
    local f1,f2=enemy(11,{x=180,hp=50,maxHp=50}),enemy(12,{x=180,hp=50,maxHp=50})
    local leadIn={tick=100,family='mage',spells={row('TESTBOLT',bolt,3)},mind=mageClever,
        plan={focus=12,leaderActive=true,obeysLeader=true},
        frame={self={id=1,x=100,y=100,hp=40,maxHp=40,state=0},enemies={f1,f2},allies={}}}
    assert(choice.decide(leadIn).target==12)
    leadIn.plan.leaderActive=false;leadIn.plan.obeysLeader=false
    -- Without leader focus, tie breaks to lower id (11).
    assert(choice.decide(leadIn).target==11)

    -- Insane (difficulty=5): exposed caster (wardStripped or caster with 0 skins & no weapon ward) gets focus boost.
    local mageInsane=mind.withWit(mind.new(),{step='clever',difficulty=5})
    local warFoe=enemy(11,{x=180,hp=50,maxHp=50,ids={ea=2,general=1,race=1,class=2}})
    local nakedMage=enemy(12,{x=180,hp=50,maxHp=50,caster=true,skins=0,wardStripped=true,
        ids={ea=2,general=1,race=1,class=1}})
    local expIn={tick=100,family='mage',spells={row('TESTBOLT',bolt,3)},mind=mageInsane,
        plan={leaderActive=true,obeysLeader=true},
        frame={self={id=1,x=100,y=100,hp=40,maxHp=40,state=0},enemies={warFoe,nakedMage},allies={}}}
    assert(choice.decide(expIn).target==12)
end
groups=groups+1

-- 2. Refined decoySense (reachability, speed, round-harm threat) & ids helper.
do
    assert(targeting.summoned({gender=6}) and targeting.summoned({ids={gender=7}}) and targeting.summoned({gender=9}))
    assert(not targeting.summoned({gender=1}) and not targeting.summoned(nil))
    assert(ids.caster({class=1}) and ids.arcane({class=19}) and ids.divine({class=3}))

    local realFoe=enemy(12,{x=240,y=100,hp=45,maxHp=45})
    local slowDecoy=enemy(11,{x=500,y=100,hp=30,maxHp=130,speed=30,ids={ea=2,general=1,race=1,class=2,gender=6},
        attack={apr=1,thac0=15,damage=4,ranged=false}})
    local closeWeakSummon=enemy(13,{x=140,y=100,hp=25,maxHp=30,speed=80,ids={ea=2,general=1,race=1,class=2,gender=6},
        attack={apr=1,thac0=14,damage=5,ranged=false}})

    -- Clever mage discounts slow/out-of-reach decoy (even with maxHp=130) to 0.30x and hits real hero 12.
    local mClever=mind.withWit(mind.new(),{step='clever',difficulty=4})
    local ci={tick=100,family='mage',spells={row('TESTBOLT',bolt,3)},mind=mClever,
        frame={self={id=1,x=100,y=100,hp=40,maxHp=40,state=0},enemies={slowDecoy,realFoe},allies={}}}
    assert(choice.decide(ci).target==12)

    -- Normal fighter still fights weak summon standing directly in melee reach (0.85x) vs distant hero,
    -- while discounting distant slow decoy (0.45x).
    local mNormal=mind.withWit(mind.forFamily(mind.new(),'fighter'),{step='normal',difficulty=3})
    local fi={tick=100,family='fighter',mind=mNormal,
        frame={self={id=1,x=100,y=100,hp=60,maxHp=60,state=0,weapon=meleeWeapon()},
            enemies={closeWeakSummon,enemy(14,{x=260,y=100,hp=45,maxHp=45})},allies={}}}
    assert(choice.decide(fi).target==13)

    -- Clever respects fast high-threat summoned demon/planetar dealing serious round harm.
    local planetar=enemy(15,{x=200,y=100,hp=40,maxHp=50,speed=140,level=14,ids={ea=2,general=1,race=1,class=2,gender=9},
        attack={apr=3,thac0=4,damage=15,ranged=false}})
    ci.frame.enemies={planetar,enemy(12,{x=260,y=100,hp=70,maxHp=70})}
    assert(choice.decide(ci).target==15)

    -- Dull/mindless creature bites on decoy unconditionally.
    ci.frame.enemies={closeWeakSummon,realFoe}
    ci.mind=mind.withWit(mind.new(),{step='dull',painless=true,difficulty=5})
    assert(choice.decide(ci).target==13)
end
groups=groups+1

-- 3. Humanized 3-tier antiCast (reaction latency, no sniper stacking, 3-tier spellcraft, fast disables).
do
    local cast0=enemy(41,{x=200,y=100,hp=45,maxHp=45,level=10,
        cast={resref='TESTFIRE',level=7,school=6,speed=6,timer=3,elapsedSeconds=0.1}})
    local castReady=enemy(41,{x=200,y=100,hp=45,maxHp=45,level=10,
        cast={resref='TESTFIRE',level=7,school=6,speed=6,timer=10,elapsedSeconds=0.6}})
    local mMaster=mind.withWit(mind.new(),{step='mastermind',difficulty=5})
    local mClever=mind.withWit(mind.new(),{step='clever',difficulty=4})
    local mNormal=mind.withWit(mind.new(),{step='normal',difficulty=3})
    local mDull=mind.withWit(mind.new(),{step='dull',difficulty=3})

    -- Tick-0 / below reactionDelay -> 0 interrupt bonus!
    assert(choice.interruption({mind=mMaster,tactical=true,frame={self={aura=0}}},cast0,{at=1,chance=1})==0)
    -- Active aura -> 0 interrupt bonus (opportunistic free action/aura only).
    assert(choice.interruption({mind=mMaster,tactical=true,frame={self={aura=1.5}}},castReady,{at=1,chance=1})==0)
    -- Dull -> 0.
    assert(choice.interruption({mind=mDull,tactical=true},castReady,{at=1,chance=1})==0)

    -- 3-tier spellcraft:
    -- normal: flat 2.0 estimate (does not read level 7);
    -- clever: reads school (Invocation=6 -> 5.0, Illusion=5 -> 2.0);
    -- mastermind: reads exact cast.level=7, no 1.8x/2.0x sniper multiplier.
    local iNorm=choice.interruption({mind=mNormal,tactical=true},castReady,{at=1,chance=1})
    local iClevInv=choice.interruption({mind=mClever,tactical=true},castReady,{at=1,chance=1})
    local castIll={resref='TESTILL',level=7,school=5,speed=6,timer=10,elapsedSeconds=0.6}
    local iClevIll=choice.interruption({mind=mClever,tactical=true},enemy(41,{cast=castIll}),{at=1,chance=1})
    local iMast=choice.interruption({mind=mMaster,tactical=true},castReady,{at=1,chance=1})
    assert(near(iNorm,mNormal.interrupt*2.0))
    assert(near(iClevInv,mClever.interrupt*5.0) and near(iClevIll,mClever.interrupt*2.0) and iClevInv>iClevIll)
    assert(near(iMast,mMaster.interrupt*7.0))

    -- Fast disabling interrupt (Silence) lands inside castWindow when antiCast=true, not when antiCast=false.
    local silOn={tick=100,family='priest',spells={row('TESTSIL',silence,2)},mind=mClever,
        frame={self={id=1,x=100,y=100,hp=40,maxHp=40,state=0},enemies={castReady},allies={}}}
    local silOff={tick=100,family='priest',spells={row('TESTSIL',silence,2)},
        mind=mind.withWit(mind.new({antiCast=false}),{step='clever',difficulty=4}),
        frame={self={id=1,x=100,y=100,hp=40,maxHp=40,state=0},enemies={castReady},allies={}}}
    local oOn=choice.options(silOn)[1]
    local oOff=choice.options(silOff)[1]
    assert(oOn and oOff and oOn.interrupt~=nil and oOff.interrupt==nil and oOn.score>oOff.score)
end
groups=groups+1

-- 4. Chokepoint with brute cap (0% mindless/dull, ~18% low brutes, 100% average+).
do
    local foeBot=enemy(51,{x=300,y=100,hp=60,maxHp=60,ac=6})
    local crowdAllies={
        ally(2,{x=270,y=100,attack={apr=1,thac0=12,damage=7,ranged=false}}),
        ally(3,{x=330,y=100,attack={apr=1,thac0=12,damage=7,ranged=false}}),
        ally(4,{x=300,y=130,attack={apr=1,thac0=12,damage=7,ranged=false}}),
    }
    local selfBack={id=1,x=100,y=100,hp=60,maxHp=60,state=0,weapon=meleeWeapon('SW1H01',14),
        arsenal={bowWeapon('BOW05',9)}}
    local mAvg=mind.withWit(mind.forFamily(mind.new(),'fighter'),{step='normal',group='average',difficulty=3})
    local wi={tick=100,family='fighter',spells={},mind=mAvg,rng=rngStub(100),
        frame={self=selfBack,enemies={foeBot},allies=crowdAllies}}
    assert(choice.decide(wi).resref=='BOW05')

    -- Brute (low) throttled to 0.18: roll 150 -> swaps to bow; roll 500 -> stays melee.
    local mBrute=mind.withWit(mind.forFamily(mind.new(),'fighter'),{step='normal',group='low',difficulty=3})
    assert(near(mBrute.chokepointChance,0.18))
    wi.mind=mBrute
    wi.rng=rngStub(150);assert(choice.decide(wi).resref=='BOW05')
    wi.rng=rngStub(500);assert(choice.decide(wi).resref=='SW1H01')

    -- Mindless/dull never checks chokepoint.
    wi.mind=mind.withWit(mind.forFamily(mind.new(),'monster'),{step='dull',painless=true,difficulty=5})
    wi.rng=rngStub(50);assert(choice.decide(wi).resref=='SW1H01')
end
groups=groups+1

-- 5. Situational Hard/Insane Mage Plan B (OFF on Core, 1x cap, geometry-aware anchor vs bounded kite).
do
    local adjFoe=enemy(61,{x=120,y=100,hp=60,maxHp=60,ac=6,attack={apr=1,thac0=10,damage=5,ranged=false}})
    local mCore=mind.withWit(mind.new(),{step='clever',difficulty=3})
    local mHard=mind.withWit(mind.new(),{step='clever',difficulty=4})
    local mMaster=mind.withWit(mind.new(),{step='mastermind',difficulty=5})
    local baseIn={tick=200,family='mage',lastDefence=190,interruptedAgo=2,
        spells={row('TESTMIRS',mirror,2),row('TESTSAN',sanctuary,1),row('TESTBOLT',bolt,3)},
        mind=mCore,rng=rngStub(200),
        frame={self={id=1,x=100,y=100,hp=30,maxHp=35,ac=8,state=0,skins=0,mirror=0},
            enemies={adjFoe},allies={}}}
    -- Core (3): strictly OFF (blocked by redefend pause), even if crisisChance=1 and tactics=1.
    assert(defence.crisisReady(baseIn)==false)
    assert(defence.crisis(baseIn)==false)
    assert(#defence.options(baseIn)==0)
    local mCoreFull=mind.withWit(mind.new(),{step='clever',difficulty=3})
    mCoreFull.crisisChance=1;mCoreFull.tactics=1
    local coreFullIn={tick=200,family='mage',lastDefence=190,interruptedAgo=2,
        spells={row('TESTMIRS',mirror,2)},mind=mCoreFull,frame=baseIn.frame}
    assert(defence.crisisReady(coreFullIn)==false and defence.crisis(coreFullIn)==false)

    -- Core (3) WITH orders.planB == true boss override: active!
    baseIn.orders={planB=true}
    assert(defence.crisis(baseIn)==true)
    baseIn.orders=nil

    -- Hard (4) with clever (0.28): triggers on roll=200, skips on roll=500; bypasses redefend with fast anchor!
    baseIn.mind=mHard
    baseIn.rng=rngStub(500);assert(defence.crisis(baseIn)==false)
    baseIn.rng=rngStub(200);assert(defence.crisis(baseIn)==true)
    -- Geometry-aware: adjacent melee attacker + fast in-place anchor (Mirror Image / Sanctuary) -> anchor wins!
    local pickAnchor=choice.decide(baseIn)
    assert(pickAnchor and pickAnchor.kind=='defence' and pickAnchor.crisisPlanB==true)

    -- Slow protection (speed > 2) does NOT bypass redefend during Crisis Plan B.
    local slowMirror=spell('TESTMIR4',2,{fx(159,{p1=4,duration=180,target=1})},{target=5,speed=4})
    local slowIn={tick=200,family='mage',lastDefence=190,interruptedAgo=2,
        spells={row('TESTMIR4',slowMirror,2)},mind=mMaster,frame=baseIn.frame}
    local slowRej={}
    assert(#defence.options(slowIn,slowRej)==0 and slowRej.redefend==1)

    -- 1x per fight cap: crisisUsed == true disables repeat Plan B.
    baseIn.crisisUsed=true
    assert(defence.crisis(baseIn)==false)
    baseIn.crisisUsed=nil

    -- Ward break triggers Plan B on Insane mastermind even without cast interruption.
    local wbIn={tick=200,family='mage',lastDefence=190,wardBroken=true,
        spells={},mind=mMaster,
        frame={self={id=1,x=100,y=100,hp=30,maxHp=35,ac=8,state=0,skins=0,mirror=0},
            enemies={adjFoe},allies={}}}
    -- Without any fast survival anchor and with open escape lane -> bounded 4s kite step marked crisisPlanB!
    local dKite,whyKite=choice.decide(wbIn)
    assert(dKite and dKite.kind=='kite' and whyKite=='kite' and dKite.crisisPlanB==true)
end
groups=groups+1

-- 6. Consumable/slot discipline & general-AI deferrals (allyPeel=0, woundedRally=false by default).
do
    -- Default profiles have allyPeel=0 and woundedRally=false.
    local mDef=mind.withWit(mind.forFamily(mind.new(),'fighter'),{step='clever',difficulty=4})
    assert(mDef.allyPeel==0 and mDef.woundedRally==false)

    local mageAlly=ally(2,{x=100,y=100,hp=35,maxHp=35,ids={class=1},action=31})
    local charger=enemy(21,{x=195,y=100,hp=60,maxHp=60,actee=2})
    local tankFoe=enemy(22,{x=175,y=100,hp=52,maxHp=60,actee=1})
    local peelIn={tick=100,family='fighter',mind=mDef,
        frame={self={id=1,x=120,y=100,hp=80,maxHp=80,state=0,weapon=meleeWeapon()},
            enemies={charger,tankFoe},allies={mageAlly}}}
    -- By default (allyPeel=0), attacks closer wounded foe 22, does NOT peel!
    assert(choice.decide(peelIn).target==22)
    -- With explicit orders.peel == true, peels charger 21 off allied mage; requires M.tactical!
    peelIn.orders={peel=true}
    peelIn.tactical=false
    assert(choice.decide(peelIn).target==22)
    peelIn.tactical=nil
    assert(choice.decide(peelIn).target==21)

    -- Wounded rally OFF by default even when tactical == true; runs when orders.rally == true.
    local clericAlly=ally(3,{x=400,y=100,hp=40,maxHp=40,ids={class=3}})
    local threatFoe=enemy(31,{x=130,y=100,hp=70,maxHp=70,ac=6,attack={apr=2,thac0=8,damage=12,ranged=false}})
    local rallyIn={tick=400,family='fighter',mind=mDef,tactical=true,
        frame={self={id=1,x=120,y=100,hp=18,maxHp=60,ac=6,state=0,weapon=meleeWeapon()},
            enemies={threatFoe},allies={clericAlly}}}
    assert(choice.rally(rallyIn)==nil)
    assert(choice.decide(rallyIn).kind=='weapon')
    rallyIn.tactical=nil
    rallyIn.orders={rally=true}
    assert(choice.decide(rallyIn).kind=='rally')

    -- Consumable drive: Hard/Insane higher than Easy/Normal for defensive/offensive potions.
    local mEasy=mind.withWit(mind.new(),{step='normal',difficulty=1})
    local mIns=mind.withWit(mind.new(),{step='clever',difficulty=5})
    local fAttacker={enemy(11,{x=130,y=100,hp=50,maxHp=50,ac=6,attack={apr=2,thac0=10,damage=10,magical=true}})}
    local potInEasy={tick=200,family='mage',mind=mEasy,items={{resref='POTARM',abilities={{effect=potArm,uses=1}}}},
        frame={self={id=1,x=100,y=100,hp=40,maxHp=40,ac=8,state=0},enemies=fAttacker,allies={}}}
    local potInIns={tick=200,family='mage',mind=mIns,items={{resref='POTARM',abilities={{effect=potArm,uses=1}}}},
        frame={self={id=1,x=100,y=100,hp=40,maxHp=40,ac=8,state=0},enemies=fAttacker,allies={}}}
    assert(defence.options(potInIns)[1].worth>defence.options(potInEasy)[1].worth)

    -- Insane (difficulty=5): high-circle (>= 6) slots penalized on summons-only hits while real heroes exist.
    local sumLow=enemy(71,{x=180,y=100,hp=40,maxHp=40,ids={ea=2,general=1,race=1,class=2,gender=6}})
    local realHero=enemy(72,{x=240,y=100,hp=50,maxHp=50})
    local slotIn={tick=100,family='mage',difficulty=5,mind=mIns,
        spells={row('TESTFOD',finger,7)},
        frame={self={id=1,x=100,y=100,hp=40,maxHp=40,state=0},enemies={sumLow,realHero},allies={}}}
    assert(choice.decide(slotIn).target==72)
    -- When only summons remain, high-circle slots can still be spent.
    slotIn.frame.enemies={sumLow}
    assert(choice.decide(slotIn).target==71)

    -- Special ammo willingness scales with consumableDrive (Easy hesitant vs Insane eager).
    local specBow=bowWeapon('BOW05',8,{ammo='AROW08',enchantment=2})
    local baseBow=bowWeapon('BOW05',8,{ammo='AROW01',enchantment=0})
    local ammoInEasy={tick=100,family='fighter',mind=mind.withWit(mind.forFamily(mind.new(),'fighter'),{step='normal',difficulty=1}),
        frame={self={id=1,x=100,y=100,hp=60,maxHp=60,state=0,weapon=baseBow,arsenal={specBow}},
            enemies={enemy(81,{x=250,y=100,hp=60,maxHp=60})},allies={}}}
    local ammoInIns={tick=100,family='fighter',mind=mind.withWit(mind.forFamily(mind.new(),'fighter'),{step='normal',difficulty=5}),
        frame={self={id=1,x=100,y=100,hp=60,maxHp=60,state=0,weapon=baseBow,arsenal={specBow}},
            enemies={enemy(81,{x=250,y=100,hp=60,maxHp=60})},allies={}}}
    local function findRes(opts,res) for _,o in ipairs(opts) do if o.resref==res then return o end end end
    assert(findRes(choice.weaponOptions(ammoInIns),'BOW05').worth>findRes(choice.weaponOptions(ammoInEasy),'BOW05').worth)
end
groups=groups+1

return groups
