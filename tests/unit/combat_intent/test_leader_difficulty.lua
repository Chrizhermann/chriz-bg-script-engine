-- Comprehensive tests for DIFFICULTY-01 + REACTIVE-01 + AI-01 across:
-- mind.lua, orders.lua, director.lua, calls.lua, contingency.lua.
local mind=require('combat-intent.mind')
local orders=require('combat-intent.orders')
local director=require('combat-intent.director')
local calls=require('combat-intent.calls')
local spells=require('combat-intent.spells')
local contingency=require('combat-intent.contingency')
local groups=0

local function near(a,b,eps) return math.abs(a-b)<(eps or 1e-9) end

-- 1. mind.lua defaults, CHECKS, archetype ceilings, Easy/Normal downward scaling, and creative/reactive levers.
do
    local d=mind.new()
    assert(d.difficulty==3 and d.creativeTactics==true and d.decoySense==true and d.allyPeel==0 and d.woundedRally==false)
    assert(d.antiCast==true and d.chokepoint==true and d.crisisPlanB==true and d.tacticalPacing==true)
    assert(d.leaderCalls==true and d.reactiveProjectiles==true and d.reactiveBurstCounters==true and d.leaderSpacing==true)
    assert(near(d.consumableDrive,1.0) and near(d.castReactionDelay,0.40) and near(d.projectileReactionDelay,0.85))
    assert(select(2,mind.new({difficulty=0}))=='difficulty' and select(2,mind.new({difficulty=3.5}))=='difficulty')
    assert(select(2,mind.new({leaderCalls=1}))=='leaderCalls' and select(2,mind.new({chokepointChance=2}))=='chokepointChance')

    -- Mindless (painless=true): 100% invariant across difficulties 1..5.
    local m1=mind.withWit(d,mind.wit({family='monster',general='UNDEAD',class='GOLEM_STONE',level=14,int=9,wis=9,difficulty=1}))
    for diff=2,5 do
        local md=mind.withWit(d,mind.wit({family='monster',general='UNDEAD',class='GOLEM_STONE',level=14,int=9,wis=9,difficulty=diff}))
        assert(md.wit=='dull' and md.painless==true and md.witScore==m1.witScore and near(md.best,m1.best))
        assert(near(md.coordination,0.10) and md.switchLag==0 and md.commitRounds==0 and md.chokepointChance==0)
        assert(md.antiCast==false and near(md.band,m1.band) and near(md.redefend,m1.redefend) and near(md.consumableDrive,m1.consumableDrive))
    end

    -- Feral (wolf): hard-capped at Core (3), downward scaled on Easy/Normal (suppressed killBonus, switchLag/commitRounds/overload).
    local w1=mind.withWit(d,mind.wit({family='monster',general='ANIMAL',race='WOLF',level=3,int=16,wis=9,difficulty=1}))
    local w2=mind.withWit(d,mind.wit({family='monster',general='ANIMAL',race='WOLF',level=3,int=16,wis=9,difficulty=2}))
    local w3=mind.withWit(d,mind.wit({family='monster',general='ANIMAL',race='WOLF',level=3,int=16,wis=9,difficulty=3}))
    local w4=mind.withWit(d,mind.wit({family='monster',general='ANIMAL',race='WOLF',level=3,int=16,wis=9,difficulty=4}))
    local w5=mind.withWit(d,mind.wit({family='monster',general='ANIMAL',race='WOLF',level=3,int=16,wis=9,difficulty=5}))
    assert(near(w1.killBonus,d.killBonus*1.0) and near(w2.killBonus,d.killBonus*1.25) and near(w3.killBonus,d.killBonus*1.6))
    assert(w1.switchLag==2.0 and w1.commitRounds==2 and w1.focusOverloadCap==1 and near(w1.focusOverloadPenalty,0.45))
    assert(w2.switchLag==1.0 and w2.commitRounds==1 and w2.focusOverloadCap==2 and near(w2.focusOverloadPenalty,0.25))
    assert(w3.switchLag==0 and w3.commitRounds==0 and w3.focusOverloadCap==99 and w3.focusOverloadPenalty==0)
    assert(w4.witScore==w3.witScore and near(w4.best,w3.best) and near(w4.danger,w3.danger) and near(w4.consumableDrive,w3.consumableDrive))
    assert(w5.witScore==w3.witScore and near(w5.best,w3.best) and near(w5.danger,w3.danger) and near(w5.consumableDrive,w3.consumableDrive))

    -- Low brute (ogre): hard-capped at Core (3) unless override, damped zone danger on Easy/Normal (*0.75 / *0.88), chokepointChance=0.18.
    local o1=mind.wit({family='fighter',race='OGRE',int=16,wis=9,difficulty=1})
    local o2=mind.wit({family='fighter',race='OGRE',int=16,wis=9,difficulty=2})
    local o3=mind.wit({family='fighter',race='OGRE',int=16,wis=9,difficulty=3})
    local o5=mind.wit({family='fighter',race='OGRE',int=16,wis=9,difficulty=5})
    assert(near(o1.danger,0.8*0.75) and near(o2.danger,0.9*0.88) and near(o3.danger,1.0) and near(o5.danger,1.0))
    assert(o5.score==o3.score and o5.int==o3.int and o5.wis==o3.wis)
    local po3=mind.withWit(d,o3)
    local po5=mind.withWit(d,o5)
    assert(near(po3.chokepointChance,0.18) and near(po5.chokepointChance,0.18) and near(po5.best,po3.best))
    -- Explicit override lifts low brute above Core cap cleanly.
    local oBoss=mind.withWit(d,mind.wit({family='fighter',race='OGRE',int=16,wis=9,difficulty=5,witOverride='clever',witBonus=10}))
    assert(oBoss.wit=='clever' and oBoss.difficulty==5 and near(oBoss.chokepointChance,0.18))

    -- Average/caster/mastermind pacing across 1..5: best <= 0.92, crisisChance, consumableDrive, reaction delays.
    local cEasy=mind.withWit(d,mind.wit({family='mage',race='HUMAN',level=12,int=18,wis=14,difficulty=1}))
    local cNorm=mind.withWit(d,mind.wit({family='mage',race='HUMAN',level=12,int=18,wis=14,difficulty=2}))
    local cCore=mind.withWit(d,mind.wit({family='mage',race='HUMAN',level=12,int=18,wis=14,difficulty=3}))
    local cHard=mind.withWit(d,mind.wit({family='mage',race='HUMAN',level=12,int=18,wis=14,difficulty=4}))
    local cIns=mind.withWit(d,mind.wit({family='mage',race='ELF',level=30,int=18,wis=18,difficulty=5}))
    assert(near(cEasy.consumableDrive,0.55) and near(cNorm.consumableDrive,0.75) and near(cCore.consumableDrive,1.0))
    assert(near(cHard.consumableDrive,1.25) and near(cIns.consumableDrive,1.35))
    assert(cEasy.crisisChance==0 and cNorm.crisisChance==0 and cCore.crisisChance==0)
    assert(cHard.wit=='clever' and near(cHard.crisisChance,0.28) and near(cHard.castReactionDelay,0.40) and near(cHard.projectileReactionDelay,0.85))
    assert(cIns.wit=='mastermind' and near(cIns.crisisChance,1.0) and near(cIns.castReactionDelay,0.30) and near(cIns.projectileReactionDelay,0.45))
    assert(cIns.best<=0.92 and cCore.best<cHard.best and cCore.redefend>d.redefend and cEasy.redefend>cCore.redefend)
    assert(cHard.chokepointChance==1.0 and cHard.antiCast==true)
    local bandit=mind.withWit(d,mind.wit({family='fighter',race='HUMAN',level=2,int=12,wis=12,difficulty=5}))
    assert(bandit.wit=='normal' and near(bandit.castReactionDelay,0.45) and bandit.projectileReactionDelay==99 and bandit.crisisChance==0)
end
groups=groups+1

-- 2. orders.lua validation for leader, deputy, reflex, peel, rally, planB, and 'ward-broken'.
do
    assert(orders.check({leader=true,deputy=false,reflex='mastermind',peel=true,rally=true,planB=true}))
    assert(orders.check({reflex='none'}) and orders.check({reflex='normal'}) and orders.check({reflex='clever'}))
    assert(select(2,orders.check({leader='yes'}))=='leader')
    assert(select(2,orders.check({deputy=1}))=='deputy')
    assert(select(2,orders.check({reflex='godlike'}))=='reflex')
    assert(select(2,orders.check({peel=1}))=='peel')
    assert(select(2,orders.check({rally='true'}))=='rally')
    assert(select(2,orders.check({planB=0}))=='planB')
    assert(orders.check({contingency={spell='SPWI611',condition='ward-broken'}}))
    assert(orders.check({chain={spells={'SPWI408','SPWI611'},condition='ward-broken'}}))
    assert(not orders.check({contingency={spell='SPWI611',condition='bogus'}}))
end
groups=groups+1

-- 3. director.lua: Living unsilenced leader gate, 90-tick confusion, deputy chain of command,
-- recipient filter, attackers, sharedImmunities (Hard/Insane), and Phase 2 spacingOrder.
do
    local function foe(id,fields)
        local e={id=id,x=500,y=0,hp=40,maxHp=40,state=0,held=0,action=0,ids={general=1}}
        for k,v in pairs(fields or {}) do e[k]=v end
        return e
    end
    local function mkFrame(tick,selfFields,enemies)
        local s={x=0,y=0,hp=40,maxHp=40,state=0,action=0}
        for k,v in pairs(selfFields or {}) do s[k]=v end
        return {tick=tick,area='AR1000',self=s,enemies=enemies or {foe(101,{caster=true})},allies={}}
    end

    local d=director.new({difficulty=4})
    local boss={id=1,family='mage',wit='clever',witScore=72,race='HUMAN',general='HUMANOID',target=101}
    local deputy={id=2,family='fighter',wit='normal',witScore=40,race='HUMAN',general='HUMANOID',orders={deputy=true},target=101}
    local guard={id=3,family='fighter',wit='normal',witScore=38,race='HUMAN',general='HUMANOID',target=102}
    local wolf={id=4,family='monster',wit='dull',witScore=16,race='WOLF',general='ANIMAL',target=101}
    local golem={id=5,family='monster',wit='dull',witScore=8,class='GOLEM_IRON',race='GOLEM',general='MONSTER',target=101}
    local distant={id=6,family='fighter',wit='normal',witScore=38,race='HUMAN',general='HUMANOID'}

    d:checkIn(boss,mkFrame(10,{x=0,y=0},{foe(101,{caster=true}),foe(102)}))
    d:checkIn(deputy,mkFrame(10,{x=120,y=0},{foe(101,{caster=true}),foe(102)}))
    d:checkIn(guard,mkFrame(10,{x=150,y=0},{foe(101,{caster=true}),foe(102)}))
    d:checkIn(wolf,mkFrame(10,{x=100,y=20},{foe(101,{caster=true})}))
    d:checkIn(golem,mkFrame(10,{x=110,y=20},{foe(101,{caster=true})}))
    d:checkIn(distant,mkFrame(10,{x=2500,y=0},{foe(101,{caster=true})}))

    d:recordImmunity(boss,101,'SPWI304',10)

    -- Active leader = boss (1); guard obeys, wolf/golem ignore; distant squad is unled; attackers counts linked members.
    local pGuard=d:plan(10,guard.id)
    assert(pGuard.leaderId==1 and pGuard.leaderActive==true and pGuard.confusedUntil==nil and pGuard.obeysLeader==true)
    assert(pGuard.attackers[101]==4 and pGuard.attackers[102]==1)
    assert(pGuard.sharedImmunities[101] and pGuard.sharedImmunities[101].SPWI304==true)
    assert(d:plan(10,wolf.id).obeysLeader==false and d:plan(10,golem.id).obeysLeader==false)
    assert(d:plan(10,distant.id).leaderActive==false and d:plan(10,distant.id).obeysLeader==false)

    -- Spacing order active when leaderActive and >= 2 VIPs within 200px while enemy caster active!
    -- boss (0,0) and deputy (120,0) are 120px apart (<= 200); let's check with a second mage at (100,0) too.
    assert(pGuard.spacingOrder~=nil and pGuard.spacingOrder.radius==200)

    -- Silence boss at tick 20 -> immediate 90-tick confusion (until tick 110); sharedImmunities & spacingOrder gated off!
    d:checkIn({id=1,family='mage',wit='clever',witScore=72,race='HUMAN',general='HUMANOID',silenced=true},
        mkFrame(20,{x=0,y=0,state=0x1000},{foe(101,{caster=true}),foe(102)}))
    local pConf=d:plan(20,guard.id)
    assert(pConf.leaderActive==false and pConf.leaderId==nil and pConf.confusedUntil==110 and pConf.obeysLeader==false)
    assert(next(pConf.sharedImmunities)==nil and pConf.spacingOrder==nil)

    -- Still silenced at tick 50 -> confusion does NOT reset to 50+90; stays 110!
    d:checkIn({id=1,family='mage',wit='clever',witScore=72,race='HUMAN',general='HUMANOID',silenced=true},
        mkFrame(50,{x=0,y=0,state=0x1000}))
    assert(d:plan(109,guard.id).leaderActive==false and d:plan(109,guard.id).confusedUntil==110)

    -- At tick 110 (>= confusedUntil), command transfers automatically to deputy (id=2)!
    d:checkIn(deputy,mkFrame(110,{x=120,y=0},{foe(101,{caster=true}),foe(102)}))
    d:checkIn(guard,mkFrame(110,{x=150,y=0},{foe(101,{caster=true}),foe(102)}))
    local pDep=d:plan(110,guard.id)
    assert(pDep.leaderId==2 and pDep.leaderActive==true and pDep.confusedUntil==nil and pDep.obeysLeader==true)

    -- On Core (difficulty=3), sharedImmunities stay empty even while leaderActive.
    assert(next(d:plan(110,guard.id,3).sharedImmunities)==nil)

    -- Without a deputy, losing the leader leaves the group unled after the 90-tick confusion!
    local soloPack=director.new({difficulty=4})
    soloPack:checkIn({id=10,family='mage',wit='clever',witScore=70,race='HUMAN'},mkFrame(10,{x=0,y=0}))
    soloPack:checkIn({id=11,family='fighter',wit='normal',witScore=38,race='HUMAN'},mkFrame(10,{x=100,y=0}))
    assert(soloPack:plan(10,11).leaderId==10 and soloPack:plan(10,11).leaderActive==true)
    soloPack:removed(10,nil,nil,20)
    assert(soloPack:plan(20,11).leaderActive==false and soloPack:plan(20,11).confusedUntil==110)
    soloPack:checkIn({id=11,family='fighter',wit='normal',witScore=38,race='HUMAN'},mkFrame(120,{x=100,y=0}))
    assert(soloPack:plan(120,11).leaderActive==false and soloPack:plan(120,11).leaderId==nil)
end
groups=groups+1

-- 4. calls.lua: leaderCall overhead barks, silenced/silent/pack filtering, shared cooldown budget.
do
    local cm=calls.new()
    local leader={id=1,x=0,y=0,race='HUMAN',general='HUMANOID'}
    local follower={id=2,x=150,y=0,race='HUMAN',general='HUMANOID'}
    local wolf={id=3,x=100,y=0,race='WOLF',general='ANIMAL'}

    -- Silenced leader never barks; leader with only silent/pack allies never barks; lone leader never barks.
    assert(#cm:leaderCall({id=1,x=0,y=0,race='HUMAN',silenced=true},'focus',{follower},4,100).shouts==0)
    assert(#cm:leaderCall(leader,'focus',{wolf},4,100).shouts==0)
    assert(#cm:leaderCall(leader,'focus',{leader},4,100).shouts==0)

    -- Valid focus callout emits ldr_foc_1 or ldr_foc_2 and shares cooldown budget with api:call!
    local res1=cm:leaderCall(leader,'focus',{leader,follower},4,100,function() return 0.0 end)
    assert(#res1.shouts==1 and res1.shouts[1].id==1 and res1.shouts[1].key=='ldr_foc_1')
    -- Immediate second call within 8s global gap / 45s root cooldown is suppressed!
    assert(#cm:leaderCall(leader,'spread',{leader,follower},4,120,function() return 0.0 end).shouts==0)
    assert(#cm:call(leader,{leader,follower},4,200,function() return 0.0 end).shouts==0)
    -- After 45s (675 ticks), next focus call rotates to ldr_foc_2!
    local res2=cm:leaderCall(leader,'focus',{leader,follower},4,800,function() return 0.0 end)
    assert(#res2.shouts==1 and res2.shouts[1].key=='ldr_foc_2')
    assert(cm:inspect().counts.leaderCalls==2)
end
groups=groups+1

-- 5. contingency.lua: Insane auto-build uses 'ward-broken' when Stoneskin or weapon ward is prepared,
-- falling back to 'emergency' otherwise and on Core/Hard.
do
    local function fx(op,fields)
        local e={opcode=op,target=1,power=0,p1=0,p2=0,timing=0,resist=0,duration=0,prob1=100,prob2=0,res='',
            dice=0,sides=0,save=0,saveBonus=0,special=0}
        for k,v in pairs(fields or {}) do e[k]=v end
        return e
    end
    local SINGLE={kind='PRO',resref='SINGLE',type=2,speed=20,flags=0,extFlags=0}
    local RECORDS={}
    local function spl(resref,level,effects)
        local rec={kind='SPL',resref=resref,name=0,flags=0,spellType=1,exclusion=0,school=0,secondary=0,
            level=level,casting={},abilities={{form=1,flags=0,location=2,target=5,targetCount=0,range=0,
                minLevel=1,speed=1,projectile=1,effects=effects}}}
        RECORDS[resref]=rec
        return rec
    end
    local function lookup(kind,key)
        if kind=='PRO' then return SINGLE end
        if kind=='SPL' and type(key)=='string' then return RECORDS[key:upper()] end
    end
    local function row(resref,rec)
        local c=spells.classify(rec,1,lookup,{level=18})
        return {resref=resref,list='mage',level=rec.level,ready=1,memorized=1,spell=c}
    end
    local rMirror=spl('SPWI212',2,{fx(119,{p1=5,duration=180})})
    local rSkin=spl('SPWI408',4,{fx(218,{p1=8,duration=43200})})
    local rPfmw=spl('SPWI611',6,{fx(120,{p2=1,duration=24})})

    local hardWithWard=contingency.build({level=18,difficulty=4,spells={row('SPWI212',rMirror),row('SPWI408',rSkin),row('SPWI611',rPfmw)},lookup=lookup})
    assert(hardWithWard.contingency and hardWithWard.contingency.condition=='emergency')
    local insaneNoWard=contingency.build({level=18,difficulty=5,spells={row('SPWI212',rMirror)},lookup=lookup})
    assert(insaneNoWard.contingency and insaneNoWard.contingency.condition=='emergency')
    local insaneWithSkin=contingency.build({level=18,difficulty=5,spells={row('SPWI212',rMirror),row('SPWI408',rSkin)},lookup=lookup})
    assert(insaneWithSkin.contingency and insaneWithSkin.contingency.condition=='ward-broken')
    assert(contingency.shouldTrigger(insaneWithSkin.contingency,{alive=true,enemiesSeen=1,hadWard=true,skins=0,weaponWard=false})==true)
    assert(contingency.shouldTrigger(insaneWithSkin.contingency,{alive=true,enemiesSeen=1,hadWard=true,skins=4,weaponWard=false})==false)
end
groups=groups+1

return groups
