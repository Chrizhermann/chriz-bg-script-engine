-- The engine's own attack choice (combat-intent/choice.lua), creature filters (ids.lua) and
-- profiles (mind.lua), on synthetic spells classified by combat-intent/spells.lua. No game data.
local choice=require('combat-intent.choice')
local ids=require('combat-intent.ids')
local mind=require('combat-intent.mind')
local spells=require('combat-intent.spells')
local rng=require('kernel.rng')
local groups=0

local function fx(op,fields)
    local e={opcode=op,target=2,power=0,p1=0,p2=0,timing=0,resist=1,duration=0,prob1=100,prob2=0,
        res='',dice=0,sides=0,save=0,saveBonus=0,special=0}
    for k,v in pairs(fields or {}) do e[k]=v end
    return e
end
local SINGLE={kind='PRO',resref='SINGLE',type=2,speed=20,flags=0,extFlags=0}
local function area(radius,flags,cone)
    return {kind='PRO',resref='AREA',type=3,speed=20,flags=0,extFlags=0,areaFlags=flags or 0,trigger=30,
        radius=radius,coneWidth=cone or 0}
end
local function spell(resref,level,effects,ability,pro)
    local a={form=1,flags=0,location=2,target=1,targetCount=0,range=30,minLevel=1,speed=3,projectile=2,effects=effects}
    for k,v in pairs(ability or {}) do a[k]=v end
    local r={kind='SPL',resref=resref,name=0,flags=1024,spellType=1,exclusion=0,school=0,secondary=0,
        level=level,abilities={a},casting={}}
    return spells.classify(r,1,function(kind,key) if kind=='PRO' and key==2 then return pro or SINGLE end end,{level=10})
end
local FIRE=8*65536
local bolt=spell('TESTBOLT',3,{fx(12,{p2=FIRE,dice=6,sides=6})})
local missile=spell('TESTMM',1,{fx(12,{p1=1,p2=64*65536,dice=1,sides=4})},{projectile=69})
local finger=spell('TESTFOD',7,{fx(13,{save=4})})
local hold=spell('TESTHOLD',2,{fx(175,{p2=3,p1=1,duration=30,save=1})})
local silence=spell('TESTSIL',2,{fx(38,{duration=60})})
local ball=spell('TESTBALL',3,{fx(12,{p2=FIRE,dice=6,sides=6,save=1,special=256})},{target=4},area(64))
local screen=spell('TESTSCRN',3,{fx(12,{p2=FIRE,dice=6,sides=6})},nil,area(64,64))
local cone=spell('TESTCONE',5,{fx(12,{p2=2*65536,dice=6,sides=6})},nil,area(200,2048,90))
local heal=spell('TESTHEAL',4,{fx(17,{p1=20})})
local breach=spell('TESTBRCH',5,{fx(221,{p2=1,p1=9})})
local odd=spell('TESTODD',3,{fx(12,{p1=5})},{projectile=66})
local storm=spell('TESTGLOB',5,{fx(12,{p1=10,target=4})})
local potion=spells.classify({kind='ITM',resref='TESTPOTN',flags=0,abilities={{form=3,flags=0,location=3,target=5,
    range=1,speed=0,projectile=1,effects={fx(17,{p1=20,target=1})}}}},1,function() end,{level=1})

local function enemy(id,fields)
    local e={id=id,x=100+id*10,y=100,hp=50,maxHp=50,state=0,held=0,sanctuary=0,mr=0,action=0,
        ids={ea=2,general=1,race=1,class=2,specific=0,gender=1,alignment=0x11},protections={},
        saves={spell=20,breath=20,death=20,wand=20,poly=20},resist={},level=10}
    for k,v in pairs(fields or {}) do e[k]=v end
    return e
end
local function row(resref,s,level,fields)
    local r={resref=resref,level=level,ready=1,memorized=1,usable=true,list='mage',spell=s}
    for k,v in pairs(fields or {}) do r[k]=v end
    return r
end
local function input(fields)
    local i={tick=100,family='mage',frame={self={id=1,x=100,y=100,hp=40,maxHp=40,state=0},enemies={},allies={}},
        spells={},plan={},memory={},mind=mind.new()}
    for k,v in pairs(fields or {}) do i[k]=v end
    return i
end
local function enemies(i,list) i.frame.enemies=list;return i end

-- 1. Creature filters: EA cutoffs, the *_ALL classes, alignment masks, plain entries; what
-- cannot be judged answers nil.
local pc={ids={ea=2,general=1,race=1,class=13,specific=0,gender=1,alignment=0x13}}
assert(ids.matches({ids=2,entry=30},pc)==true and ids.matches({ids=2,entry=200},pc)==false)
assert(ids.matches({ids=2,entry=31},{ids={ea=255}})==true and ids.matches({ids=2,entry=199},pc)==true)
assert(ids.matches({ids=5,entry=202},pc)==true and ids.matches({ids=5,entry=203},pc)==false)
assert(ids.matches({ids=5,entry=205},pc)==true and ids.matches({ids=5,entry=13},pc)==true)
assert(ids.matches({ids=8,entry=0x03},pc)==true and ids.matches({ids=8,entry=0x10},pc)==true)
assert(ids.matches({ids=8,entry=0x01},pc)==false and ids.matches({ids=8,entry=0x30},pc)==false)
assert(ids.matches({ids=3,entry=1},pc)==true and ids.matches({ids=3,entry=4},pc)==false)
assert(ids.matches({ids=2,entry=28},pc)==nil and ids.matches({ids=9,entry=1},pc)==nil)
assert(ids.matches({ids=4,entry=1},{ids={}})==nil and ids.matches({ids=4,entry=0},{ids={}})==true)
assert(ids.caster(pc) and not ids.caster({ids={class=2}}) and not ids.caster({}))
groups=groups+1

-- 2. Profiles: a fresh copy of the default each time; changes are checked field by field.
local m1,m2=mind.new(),mind.new()
m1.allySpells.TESTX=true
assert(m2.allySpells.TESTX==nil and mind.default.allySpells.TESTX==nil)
local sharp=assert(mind.new({best=0.95,band=0.05,coordination=0}))
assert(sharp.best==0.95 and sharp.coordination==0 and sharp.band==0.05)
local bad,why=mind.new({best=2});assert(bad==nil and why=='best')
bad,why=mind.new({knowledge='all'});assert(bad==nil and why=='knowledge')
bad,why=mind.new({defer={allyHealth=0.5}});assert(bad==nil and why=='defer')
bad,why=mind.new({clever=1});assert(bad==nil and why=='clever')
groups=groups+1

-- 3. What counts as an attack and how it is aimed.
local k,mode=choice.attack(bolt);assert(k=='damage' and mode=='creature')
k,mode=choice.attack(hold);assert(k=='disable' and mode=='creature')
k,mode=choice.attack(ball);assert(k=='damage' and mode=='point-area')
k,mode=choice.attack(screen);assert(k=='damage' and mode=='creature-area')
k,mode=choice.attack(missile);assert(k=='damage' and mode=='creature')
assert(select(2,choice.attack(heal))=='role-heal' and select(2,choice.attack(breach))=='role-removal')
assert(select(2,choice.attack(odd))=='unknown-projectile' and select(2,choice.attack(storm))=='global')
assert(select(2,choice.attack(nil))=='unclassified')
-- A cone that pauses its caster for two seconds is still an attack; a long self-pause is not.
local paused=spell('TESTSHOU',4,{fx(165,{target=1,duration=2}),fx(12,{p2=FIRE,dice=4,sides=6})},{target=4},area(200,2048,30))
k,mode=choice.attack(paused);assert(k=='damage' and mode=='point-area' and paused.pause==2)
local frozen=spell('TESTFRZ',4,{fx(165,{target=1,duration=60}),fx(12,{p2=FIRE,dice=4,sides=6})})
assert(select(2,choice.attack(frozen))=='self-harm')
groups=groups+1

-- 4. Damage goes to the group's focus, unless another target is clearly better: a kill.
local i=enemies(input({spells={row('TESTBOLT',bolt,3)},plan={focus=12}}),{enemy(11,{x=150}),enemy(12,{x=300})})
local d,reason,options=choice.decide(i)
assert(d.target==12 and reason=='best' and #options==2 and options[2].target==11)
assert(math.abs(d.worth-0.63)<1e-9 and math.abs(d.cost-0.09)<1e-9)
i=enemies(input({spells={row('TESTBOLT',bolt,3)},plan={focus=12}}),{enemy(11,{x=150,hp=15}),enemy(12,{x=300})})
d=choice.decide(i);assert(d.target==11)
-- Without coordination the focus counts for nothing: the nearer of two equal enemies is no
-- better, so the lower id wins the tie.
i=enemies(input({spells={row('TESTBOLT',bolt,3)},plan={focus=12},mind=mind.new({coordination=0})}),
    {enemy(11,{x=150}),enemy(12,{x=300})})
assert(choice.decide(i).target==11)
groups=groups+1

-- 5. Economical casting: a small spell finishes a nearly dead enemy; a strong one is kept for
-- a strong enemy.
i=enemies(input({spells={row('TESTMM',missile,1),row('TESTFOD',finger,7)}}),{enemy(11,{hp=3})})
d=choice.decide(i);assert(d.resref=='TESTMM' and d.target==11)
i=enemies(input({spells={row('TESTMM',missile,1),row('TESTFOD',finger,7)}}),{enemy(11)})
d=choice.decide(i);assert(d.resref=='TESTFOD')
assert(math.abs(d.worth-1.5*0.95)<1e-9)
-- A spell not ready or not usable is no option.
i=enemies(input({spells={row('TESTFOD',finger,7,{ready=0}),row('TESTBOLT',bolt,3,{usable=false})}}),{enemy(11)})
local _,why,_,rejected=choice.decide(i)
assert(why=='no-option' and next(rejected)==nil)
groups=groups+1

-- 6. Disables: never at an enemy already disabled, nor at one another member reserved
-- (unless the profile ignores the plan); the spell's creature filter decides who can be held;
-- silence is worth most against casters.
i=enemies(input({spells={row('TESTHOLD',hold,2)}}),{enemy(11,{x=150,state=0x80000000}),enemy(12,{x=300})})
d=choice.decide(i);assert(d.target==12 and d.kind=='disable' and #d.hits==1)
assert(math.abs(d.worth-0.95)<1e-9)
i=enemies(input({spells={row('TESTHOLD',hold,2)},plan={reserved={[12]=5}}}),{enemy(11,{state=0x80000000}),enemy(12)})
_,why,_,rejected=choice.decide(i)
-- The reasons come along: 11 is held already, 12 reserved by member 5 (worth nothing).
assert(why=='no-option' and rejected.disabled==1 and rejected['no-worth']==1)
i.plan.reserved[12]=1;assert(choice.decide(i).target==12)
i.plan.reserved[12]=5;i.mind=mind.new({coordination=0});assert(choice.decide(i).target==12)
i=enemies(input({spells={row('TESTHOLD',hold,2)}}),{enemy(11,{ids={ea=2,general=2,class=2}})})
assert(select(2,choice.decide(i))=='no-option')
i=enemies(input({spells={row('TESTSIL',silence,2)}}),{enemy(11,{x=120}),enemy(12,{x=300,ids={ea=2,general=1,class=1}})})
assert(choice.decide(i).target==12)
-- A level limit on the disable: an enemy above it is no target.
local snooze=spell('TESTSLP',1,{fx(39,{dice=4,duration=30})})
i=enemies(input({spells={row('TESTSLP',snooze,1)}}),{enemy(11,{x=120,level=9}),enemy(12,{x=300,level=3})})
d=choice.decide(i);assert(d.target==12 and math.abs(d.worth-0.8*0.6)<1e-9)
groups=groups+1

-- 7. What the enemy resists: resistances, magic resistance, saves.
i=enemies(input({spells={row('TESTBOLT',bolt,3)},plan={focus=11}}),{enemy(11,{x=150,resist={fire=100}}),enemy(12,{x=300})})
assert(choice.decide(i).target==12)
i=enemies(input({spells={row('TESTBOLT',bolt,3)}}),{enemy(11,{mr=100}),enemy(12,{mr=100})})
assert(select(2,choice.decide(i))=='no-option')
local role={save={spell=true},saveBonus=-2}
assert(math.abs(choice.saveChance(role,{saves={spell=12}})-0.35)<1e-9)
assert(choice.saveChance(role,{})==0.5 and choice.saveChance({},{saves={spell=1}})==0)
assert(choice.saveChance({save={spell=true,death=true}},{saves={spell=18,death=1}})==0.95)
-- A sleep the enemy may break with a save every round (Spell Revisions' Greater Command): the
-- first round for sure, each later one while every save so far failed.
local free={every=6,save={spell=true},saveBonus=-4}
assert(math.abs(choice.brokenFree(60,free,{saves={spell=10}})-6*(1-0.65^10)/0.35)<1e-9)
assert(math.abs(choice.brokenFree(60,free,{})-6*(1-0.5^10)/0.5)<1e-9)
assert(choice.brokenFree(60,{every=6},{})==60 and choice.brokenFree(nil,free,{})==0)
groups=groups+1

-- 8. Area spells: the aim that catches most of a cluster beats one enemy alone; never with an ally
-- or the caster inside; an enemies-only area ignores allies. An area aimed at an enemy's spot is
-- cast at that enemy (lab batch E8 v3: a point stays where the enemy stood when the cast was
-- chosen), the middle of a cluster at its point; of aims that catch the same enemies the one at an
-- enemy goes first. One at an enemy the caster cannot aim at stays on its spot.
local cluster={enemy(11,{x=400,y=100}),enemy(12,{x=430,y=100}),enemy(13,{x=460,y=120}),enemy(14,{x=250,y=400})}
i=enemies(input({spells={row('TESTBALL',ball,3)}}),cluster)
d=choice.decide(i)
assert(d.mode=='creature-area' and #d.hits==3 and d.target==12 and d.point==nil)
i.frame.allies={{id=2,x=440,y=100,hp=10,maxHp=10,state=0}}
d=choice.decide(i);assert(d.target==14 and d.mode=='creature-area' and d.point==nil and #d.hits==1)
cluster[4].sanctuary=1
d=choice.decide(i);assert(d.mode=='point-area' and d.target==nil and d.point.x==250 and d.point.y==400 and #d.hits==1)
cluster[4].sanctuary,cluster[4].state=0,0x10
d=choice.decide(i);assert(d.mode=='point-area' and d.point.x==250 and #d.hits==1)
-- Three in a row: the middle one's spot catches all three, and the ball goes at it.
local spread={enemy(11,{x=400,y=100}),enemy(12,{x=440,y=100}),enemy(13,{x=480,y=100})}
i=enemies(input({spells={row('TESTBALL',ball,3)}}),spread)
d=choice.decide(i);assert(d.target==12 and #d.hits==3)
i=enemies(input({spells={row('TESTBALL',ball,3)}}),{enemy(11,{x=120,y=100})})
assert(select(2,choice.decide(i))=='no-option')
i=enemies(input({spells={row('TESTSCRN',screen,3)}}),{enemy(11,{x=400}),enemy(12,{x=430})})
i.frame.allies={{id=2,x=415,y=100,hp=10,maxHp=10,state=0}}
d=choice.decide(i);assert(d.mode=='creature-area' and #d.hits==2 and (d.target==11 or d.target==12))
groups=groups+1

-- 9. Cones start at the caster: they hit the enemies in the direction aimed, not with an ally
-- in the way.
i=enemies(input({spells={row('TESTCONE',cone,5)}}),{enemy(11,{x=250,y=100}),enemy(12,{x=260,y=140}),enemy(13,{x=100,y=240})})
d=choice.decide(i);assert(#d.hits==2 and (d.target==11 or d.target==12))
i.frame.allies={{id=2,x=200,y=100,hp=10,maxHp=10,state=0}}
d=choice.decide(i);assert(d.target==13 and #d.hits==1)
groups=groups+1

-- 10. Memory: a spell that missed without a save or magic resistance to blame met an
-- immunity; with a save, an earlier miss halves the worth.
i=enemies(input({spells={row('TESTBOLT',bolt,3)},memory={['TESTBOLT:11']=1}}),{enemy(11,{x=150}),enemy(12,{x=300})})
d,reason,options=choice.decide(i);assert(d.target==12 and #options==1)
i.frame.enemies[1].mr=20
d,reason,options=choice.decide(i)
assert(d.target==12 and #options==2 and options[2].target==11 and math.abs(options[2].worth-0.42*0.8*0.5)<1e-9)
i.mind=mind.new({memory=false});i.frame.enemies[1].mr=0
assert(choice.decide(i).target==11)
-- A miss is forgotten choice.missTicks after the last one: a Shield or a potion runs out, and a
-- miss may be a heal in the same moment.
i.mind=mind.new();i.tick=1000;i.missedAt={['TESTBOLT:11']=1000-choice.missTicks}
assert(choice.decide(i).target==12)
i.missedAt['TESTBOLT:11']=1000-choice.missTicks-1
assert(choice.decide(i).target==11)
groups=groups+1

-- 11. The engine heals itself (D3a): no round goes to SCS for wounds or silence. A badly hurt
-- ally of its level gets the heal over a bolt; a nearly whole one does not; a drink for the
-- caster when hurt, while the potion lasts. A silenced caster's spells are not usable, so it has
-- no option.
i=enemies(input({spells={row('TESTBOLT',bolt,3)}}),{enemy(11)})
i.frame.self.level=10
i.frame.allies={{id=2,x=150,y=150,hp=10,maxHp=100,state=0,level=10}}
i.spells[2]=row('TESTHEAL',heal,4,{list='priest'})
i.family='priest'
d,reason=choice.decide(i)
assert(d.kind=='heal' and d.resref=='TESTHEAL' and d.target==2 and d.mode=='ally' and reason=='best')
i.frame.allies[1].hp=90;assert(choice.decide(i).resref=='TESTBOLT')
i.spells[2]=nil;i.frame.self.hp=10
i.items={{resref='TESTPOTN',abilities={{effect=potion,uses=2}}}}
d=choice.decide(i);assert(d.kind=='heal' and d.use==true and d.self==true and d.resref=='TESTPOTN')
i.items[1].abilities[1].uses=0;assert(choice.decide(i).resref=='TESTBOLT')
i.spells[1].usable=false;i.frame.self.state=0x1000
assert(select(2,choice.decide(i))=='no-option')
assert(select(2,choice.decide({}))=='bad-input')
groups=groups+1

-- 12. Worth below the profile's minimum: with no attack worth anything, the best spell that is
-- worth something, else a wait of a moment (no round goes to SCS); otherwise the best option, or
-- with the profile's odds a random near-best one.
i=enemies(input({spells={row('TESTMM',missile,1)}}),{enemy(11,{hp=20,maxHp=20})})
d,reason=choice.decide(i);assert(d.resref=='TESTMM' and reason=='weak' and math.abs(d.score-(3.5/20-0.03))<1e-9)
i.mind=mind.new({economy=10})
d,reason=choice.decide(i);assert(d.kind=='wait' and reason=='nothing-good' and d.seconds==choice.idle and d.score==0)
i=enemies(input({spells={row('TESTMM',missile,1)}}),{enemy(11,{hp=200,maxHp=200})})
assert(choice.decide(i).kind=='wait')
-- Waiting with nothing to do at all.
i=enemies(input({spells={}}),{enemy(11)})
d,reason=choice.decide(i);assert(d.kind=='wait' and reason=='no-option' and d.seconds==choice.idle)
local four={enemy(11,{x=200}),enemy(12,{x=220}),enemy(13,{x=240}),enemy(14,{x=260})}
local seen={}
for seed=1,40 do
    local r=enemies(input({spells={row('TESTBOLT',bolt,3)},mind=mind.new({best=0,band=1}),rng=rng.new(seed)}),four)
    local pick,how=choice.decide(r)
    assert(how=='near-best');seen[pick.target]=true
end
local kinds=0;for _ in pairs(seen) do kinds=kinds+1 end
assert(kinds>=3)
for seed=1,10 do
    local r=enemies(input({spells={row('TESTBOLT',bolt,3)},plan={focus=13},mind=mind.new({best=1}),rng=rng.new(seed)}),four)
    assert(choice.decide(r).target==13)
end
groups=groups+1

-- 15. Creature conditions belong to what they deliver: a fire bolt with a troll extra is a
-- damage option against anyone; a charm elves resist nine times in ten is worth a tenth as
-- much on an elf; a hold of humanoids is no option against an animal.
local function classified(resref,level,effects,files)
    local r={kind='SPL',resref=resref,name=0,flags=1024,spellType=1,exclusion=0,school=0,secondary=0,level=level,
        abilities={{form=1,flags=0,location=2,target=1,targetCount=0,range=30,minLevel=1,speed=3,projectile=2,
        effects=effects}},casting={}}
    return spells.classify(r,1,function(kind,key)
        if kind=='PRO' and key==2 then return SINGLE end
        return files[kind..':'..tostring(key)]
    end,{level=10})
end
local trollBolt=classified('TESTTRBL',3,{fx(12,{p2=FIRE,dice=6,sides=6}),fx(177,{p1=129,p2=4,res='TESTTRX'})},
    {['EFF:TESTTRX']={kind='EFF',resref='TESTTRX',effect=fx(13,{})}})
assert(choice.attack(trollBolt)=='damage')
i=enemies(input({spells={row('TESTTRBL',trollBolt,3)}}),{enemy(11)})
opts=choice.options(i)
assert(#opts==1 and opts[1].kind=='damage' and opts[1].target==11)
local dire=classified('TESTDIRE',3,{fx(177,{p1=2,p2=4,prob1=89,res='TESTELFI'}),fx(5,{duration=60})},
    {['EFF:TESTELFI']={kind='EFF',resref='TESTELFI',effect=fx(101,{p2=5,duration=1})}})
i=enemies(input({spells={row('TESTDIRE',dire,3)}}),
    {enemy(11),enemy(12,{ids={ea=2,general=1,race=2,class=2,specific=0,gender=1,alignment=0x11}})})
opts=choice.options(i)
assert(#opts==2 and opts[1].target==11 and opts[2].target==12)
assert(math.abs(opts[2].worth/opts[1].worth-(1-90/101))<1e-9)
-- No charm on the last foe in play (harm.UNTOUCHED; lab batch J run 3): our side never harms a foe
-- it charmed, so a charm there only puts the fight off. Another foe in the group's picture, though
-- out of sight (plan.inPlay), keeps its worth; one out of play is not in the picture.
local full=opts[1].worth
i=enemies(input({spells={row('TESTDIRE',dire,3)}}),{enemy(11)})
assert(#choice.options(i)==0)
i.plan={inPlay={[11]=true,[12]=true}}
opts=choice.options(i)
assert(#opts==1 and opts[1].target==11 and math.abs(opts[1].worth-full)<1e-9)
i.plan={inPlay={[11]=true}}
assert(#choice.options(i)==0)
-- A dead foe beside it does not count.
i=enemies(input({spells={row('TESTDIRE',dire,3)}}),{enemy(11),enemy(13,{hp=0,state=0x800})})
assert(#choice.options(i)==0)
local rejected={}
i=enemies(input({spells={row('TESTHOLD',hold,2)}}),{enemy(11,{ids={ea=2,general=2,class=2}})})
assert(#choice.options(i,rejected)==0 and rejected.filter==1)
groups=groups+1

-- 16. A spell's own immunity check, read through the engine for each enemy (e.splprot): an
-- enemy in the spell state it checks is no target; one whose mark is unknown still is.
local srCharm=classified('TESTSRCH',3,{fx(324,{res='TESTSRCH',p2=110,p1=41,duration=1}),fx(5,{duration=60})},{})
local state41=spells.conditionKey({row=110,value=41})
i=enemies(input({spells={row('TESTSRCH',srCharm,3)}}),
    {enemy(11,{splprot={[state41]=true}}),enemy(12,{splprot={[state41]=false}}),enemy(13)})
rejected={}
opts=choice.options(i,rejected)
assert(#opts==2 and opts[1].target==12 and opts[2].target==13 and rejected.filter==1)
groups=groups+1

-- 13. Who can be aimed at: no sanctuary, seen, alive; in range, or beyond it after a walk into
-- range (R3), which comes first and lowers the worth (weapons.paced). 11 stands 120 beyond the
-- bolt's range: 1.2 seconds at a fighter's pace. A caster that cannot walk casts only in range.
i=enemies(input({spells={row('TESTBOLT',bolt,3)}}),{enemy(11,{x=700}),enemy(12,{x=300})})
d=choice.decide(i)
assert(d.target==12 and d.walk==nil)
local inRange=d.worth
i.frame.enemies[2].sanctuary=1
d=choice.decide(i)
assert(d.target==11 and math.abs(d.walk-1.2)<1e-9 and math.abs(d.worth-inRange*6/7.2)<1e-9)
i.frame.self.rooted=true
assert(select(2,choice.decide(i))=='no-option')
i.frame.enemies[2].sanctuary=0;i.frame.enemies[2].state=0x10;assert(select(2,choice.decide(i))=='no-option')
i.frame.self.seeInvisible=true;assert(choice.decide(i).target==12)
i.frame.enemies[2].state=0x800;assert(select(2,choice.decide(i))=='no-option')
groups=groups+1

-- 14. Aims of one spell that hit the same enemies are one option: the one centred on a
-- creature the spell counts, then the one holding its enemies furthest inside. An area hold
-- at a held enemy beside a free one goes to the free one.
local holdArea=spell('TESTHLDA',2,{fx(175,{p2=3,p1=1,duration=30,save=1})},nil,area(64))
i=enemies(input({spells={row('TESTHLDA',holdArea,2)}}),{enemy(11,{x=400,state=0x20,held=1}),enemy(12,{x=430})})
local opts=choice.options(i)
assert(#opts==1 and opts[1].mode=='creature-area' and opts[1].target==12 and #opts[1].hits==1 and opts[1].hits[1]==12)
-- Two enemies close together: every aim that catches both is the same option, the one cast at
-- the first of them.
i=enemies(input({spells={row('TESTBALL',ball,3)}}),{enemy(11,{x=400,y=100}),enemy(12,{x=410,y=100})})
opts=choice.options(i)
assert(#opts==1 and #opts[1].hits==2 and opts[1].target==11 and opts[1].point==nil)
-- Different enemies hit stay different options.
i=enemies(input({spells={row('TESTBALL',ball,3)}}),{enemy(11,{x=400,y=100}),enemy(12,{x=530,y=100})})
assert(#choice.options(i)==2)
groups=groups+1

-- 17. Spell slots (Christopher, 2026-10-21): a slot costs less when the caster has more spells
-- ready than rounds it can expect to live. Two fighters deal the caster 38 hit points a round
-- (40 left): with eight bolts ready a slot costs the rounds it lives over eight. The round it is
-- in always counts; without threat, or with no more spells than rounds, a slot costs in full.
-- Copies count; spells it cannot cast now or that do nothing in a fight do not. Skins keep it
-- standing longer. A drink costs in full.
local threat=require('combat-intent.threat')
local function near(a,b) return math.abs(a-b)<1e-9 end
local function brute(id,fields)
    local e=enemy(id,{x=130,ac=4,action=3,actee=1,attack={apr=2,thac0=5,damage=10,magical=true}})
    for k,v in pairs(fields or {}) do e[k]=v end
    return e
end
local function bolts(n)
    local list={}
    for k=1,n do list[k]=row('TESTBOLT',bolt,3) end
    return list
end
i=enemies(input({spells=bolts(8)}),{brute(11),brute(12)})
local t=threat.picture(i.frame)[1]
assert(near(t.weapon.hp,38) and t.spell.hp==0)
assert(near(choice.slotShare(i),(40/38)/8))
i=enemies(input({spells=bolts(2)}),{brute(11)})
assert(choice.slotShare(i)==1)
i.spells=bolts(4);assert(near(choice.slotShare(i),(40/19)/4))
i=enemies(input({spells=bolts(4)}),{brute(11),brute(12),brute(13),brute(14)})
assert(near(choice.slotShare(i),1/4))
i.spells=bolts(1);assert(choice.slotShare(i)==1)
i=enemies(input({spells=bolts(8)}),{enemy(11,{x=1000}),enemy(12,{x=1020})})
assert(choice.slotShare(i)==1)
i=enemies(input({spells=bolts(4)}),{brute(11),brute(12)})
i.spells[1].ready=3
i.spells[5]=row('TESTBOLT',bolt,3,{usable=false})
i.spells[6]=row('TESTBOLT',bolt,3,{ready=0})
i.spells[7]=row('TESTODD',nil,3)
i.spells[8]=row('TESTNONE',{roles={}},3)
assert(near(choice.slotShare(i),(40/38)/6))
i=enemies(input({spells=bolts(8)}),{brute(11),brute(12)})
i.frame.self.guard={stoneskins=8}
assert(near(choice.slotShare(i),(8/3.8+40/38)/8))
-- In decide the share comes along unless given (input.slots). A bolt worth 0.26 against fighters
-- of 80 hit points stays below the minimum worth at full price (cast only as the best of nothing
-- else); with about a round to live and eight bolts ready the caster casts it as its best. (The
-- caster stepped away from the two a moment ago, E7, so it casts now.)
local function brutes(hp) return {brute(11,{hp=hp,maxHp=hp}),brute(12,{hp=hp,maxHp=hp})} end
i=enemies(input({spells=bolts(1)}),brutes(80))
i.kited=i.tick
d,reason=choice.decide(i);assert(d.resref=='TESTBOLT' and reason=='weak')
i.spells=bolts(8)
d,reason=choice.decide(i)
assert(d.resref=='TESTBOLT' and reason=='best' and near(d.cost,0.09*(40/38)/8) and i.slots==nil)
i.slots=1;assert(select(2,choice.decide(i))=='weak')
i.slots=0.5;assert(near(choice.decide(i).cost,0.045))
i=enemies(input({spells=bolts(8),items={{resref='TESTPOTN',abilities={{effect=potion,uses=1}}}}}),brutes(80))
i.frame.self.hp=10
local _,_,listed=choice.decide(i)
local drink,cast
for _,o in ipairs(listed) do
    if o.resref=='TESTPOTN' then drink=o elseif o.resref=='TESTBOLT' then cast=cast or o end
end
assert(near(drink.cost,0.03) and near(cast.cost,0.09/8))
groups=groups+1

-- 18. Lasting areas (D3e; Christopher, 2026-10-23: "Ich würde eine Mischung aus A und C machen"):
-- a storm of four explosions 101 ticks apart, each casting a sub-spell of power 4 that deals 10
-- cold damage, lands on an enemy of 50 hit points (one explosion: 0.2). Staying, it sits through
-- all four in the rest of the fight (36 seconds): 0.8. Walking out, it takes the first only and
-- loses 2.8 seconds, as a hold that long. A, the cheaper of the two: 0.356; C, staying anyway as
-- often as the group has seen it stay (a quarter before any sighting): 0.467. One that cannot walk
-- sits through all; one asleep wakes at the first hit. The rest of the fight caps the explosions;
-- a first explosion that reaches no one is walked away from; a deflection stops the first three;
-- a globe keeps the storm out. An ally or the caster may stand in it when it does nothing to them.
-- The storm: an Ice Storm whose explosions each cast a sub-spell (subEffects, 10 cold damage).
local function storm(proFields,subEffects,abilityFields)
    local sub={kind='SPL',resref='TESTSTMD',name=0,flags=1024,spellType=1,exclusion=0,school=0,secondary=0,level=4,
        casting={},abilities={{form=1,flags=0,location=2,target=1,targetCount=0,range=30,minLevel=1,speed=4,projectile=1,
        effects=subEffects or {fx(12,{p1=10,p2=2*65536,power=4})}}}}
    local pro=area(256)
    pro.repeats,pro.delay=4,100
    for k,v in pairs(proFields or {}) do pro[k]=v end
    local record={kind='SPL',resref='TESTSTRM',name=0,flags=1024,spellType=1,exclusion=0,school=0,secondary=0,level=4,
        casting={},abilities={{form=1,flags=0,location=2,target=4,targetCount=0,range=30,minLevel=1,speed=3,projectile=98,
        effects={fx(146,{p2=1,res='TESTSTMD',power=4})}}}}
    for k,v in pairs(abilityFields or {}) do record.abilities[1][k]=v end
    return spells.classify(record,1,function(kind,key)
        if kind=='PRO' and key==98 then return pro end
        if kind=='SPL' and key=='TESTSTMD' then return sub end
    end,{level=12})
end
do
    local ice=storm()
    assert(ice.area.explosions==4 and near(ice.area.every,101/15) and not ice.area.skipFirst)
    local function cast(s,clouds,e,fields)
        local at=enemies(input({spells={row('TESTSTRM',s,4)},mind=mind.new({clouds=clouds})}),{e or enemy(11,{x=400,y=100})})
        for k,v in pairs(fields or {}) do at[k]=v end
        for _,o in ipairs(choice.options(at)) do if o.resref=='TESTSTRM' then return o end end
    end
    local walk=2.8/18
    local o=cast(ice,'once')
    assert(near(o.worth,0.2) and o.lasting==nil and near(o.expected[11],10))
    o=cast(ice,'best')
    assert(near(o.worth,0.2+walk) and #o.lasting==1 and near(o.expected[11],10))
    local l=o.lasting[1]
    assert(l.id==11 and l.stay==4 and l.leave==1 and l.q==0 and l.stopped==nil)
    o=cast(ice,'learned')
    assert(near(o.worth,0.25*0.8+0.75*(0.2+walk)) and near(o.lasting[1].q,0.25) and near(o.expected[11],0.25*40+0.75*10))
    -- What the group has seen the enemy do: four explosions it stayed for, or four zones it left.
    o=cast(ice,'learned',nil,{stays={[11]={stay=4,left=0}}})
    assert(near(o.lasting[1].q,5/8) and near(o.worth,5/8*0.8+3/8*(0.2+walk)))
    o=cast(ice,'learned',nil,{stays={[11]={stay=0,left=4}}})
    assert(near(o.lasting[1].q,1/8) and near(o.worth,1/8*0.8+7/8*(0.2+walk)))
    -- Webbed or held: all four. Asleep: the first hit wakes it.
    for _,fields in ipairs({{rooted=true},{held=1}}) do
        fields.x,fields.y=400,100
        for _,mode in ipairs({'best','learned'}) do
            o=cast(ice,mode,enemy(11,fields))
            assert(near(o.worth,0.8) and o.lasting[1].stay==4 and o.lasting[1].leave==4)
        end
    end
    o=cast(ice,'learned',enemy(11,{x=400,y=100,state=1}))
    assert(near(o.worth,0.25*0.8+0.75*(0.2+walk)) and o.lasting[1].leave==1)
    -- A short rest of the fight: the first explosion only.
    o=cast(ice,'learned',nil,{mind=mind.new({fightCap=5})})
    assert(near(o.worth,0.2) and o.lasting[1].stay==1 and o.lasting[1].leave==1)
    -- A first explosion that reaches no one: walking out costs only the walk.
    local late=storm({areaFlags=16384})
    assert(late.area.skipFirst)
    o=cast(late,'best')
    assert(near(o.worth,walk) and o.lasting[1].stay==4 and o.lasting[1].leave==0)
    -- Explosions 3.4 seconds apart: the second comes before the enemy, starting a second late, is out.
    o=cast(storm({delay=50}),'best')
    assert(near(o.worth,0.4+walk) and o.lasting[1].stay==4 and o.lasting[1].leave==2)
    -- A deflection of 9 levels stops three explosions of power 4; one explosion finds it protected.
    local deflected=enemy(11,{x=400,y=100,protections={{opcode=201,p1=9,p2=4}}})
    assert(cast(ice,'once',deflected)==nil)
    o=cast(ice,'best',deflected)
    assert(near(o.worth,walk) and o.lasting[1].stopped==3)
    o=cast(ice,'learned',deflected)
    assert(near(o.worth,0.25*0.2+0.75*walk))
    assert(cast(ice,'learned',enemy(11,{x=400,y=100,protections={{opcode=102,p1=4}}}))==nil)
    -- A hold that sticks 19 times in 20 is worth more over four explosions than the walk out.
    local stuck=storm(nil,{fx(175,{p2=3,p1=1,duration=30,save=1,power=4})})
    o=cast(stuck,'best')
    assert(o.kind=='disable' and near(o.worth,1-0.05^4))
    -- An ally or the caster in the storm: only when it does nothing to them (a globe).
    local at=enemies(input({spells={row('TESTSTRM',ice,4)}}),{enemy(11,{x=400,y=100})})
    at.frame.allies={{id=2,x=400,y=110,hp=10,maxHp=10,state=0}}
    local _,_,_,why=choice.decide(at)
    assert(why['ally-in-area']==1)
    at.frame.allies[1].protections={{opcode=102,p1=4}}
    assert(choice.decide(at).resref=='TESTSTRM')
    at.frame.allies={}
    at.frame.self.x=300
    _,_,_,why=choice.decide(at)
    assert(why['caster-in-area']==1)
    at.frame.self.protections={{opcode=102,p1=4}}
    assert(choice.decide(at).resref=='TESTSTRM')
end
groups=groups+1

-- 19. Minimum hit points (opcode 208; lab batch H9: a priest stayed 39 seconds in a cloud to
-- finish a mage its minimum kept at one hit point): a bolt takes only what an enemy has above
-- its minimum and kills no one while it holds, so an enemy at its minimum is no target; Finger
-- of Death (opcode 13) does not kill it either, a slaying does. SCS's fire takes troll
-- regeneration away, and the minimum with it.
i=enemies(input({spells={row('TESTBOLT',bolt,3)}}),{enemy(11,{x=150,hp=1,minHp=1}),enemy(12,{x=300})})
d,reason,options=choice.decide(i)
assert(d.target==12 and #options==1)
i=enemies(input({spells={row('TESTBOLT',bolt,3)}}),{enemy(11,{x=150,hp=10,minHp=1}),enemy(12,{x=300,hp=10})})
d,reason,options=choice.decide(i)
-- By the dice: of 6d6's 46656 rolls, 1, 6, 21 and 56 come to 6, 7, 8 and 9, short of 10.
assert(d.target==12 and near(d.worth,(10-(4+3*6+2*21+56)/46656)/50+0.5*(1-84/46656)) and options[2].target==11)
assert(near(options[2].worth,(9-(3+2*6+21)/46656)/50) and near(options[2].expected[11],9-(3+2*6+21)/46656))
i=enemies(input({spells={row('TESTFOD',finger,7)}}),{enemy(11,{minHp=1})})
assert(select(2,choice.decide(i))=='no-option')
local slay=spell('TESTSLAY',7,{fx(55,{save=4})})
i=enemies(input({spells={row('TESTSLAY',slay,7)}}),{enemy(11,{minHp=1})})
assert(near(choice.decide(i).worth,1.5*0.95))
local fireBolt=classified('TESTFIBL',3,{fx(177,{p1=129,p2=4,res='TESTTFI'}),fx(12,{p2=FIRE,dice=6,sides=6})},
    {['EFF:TESTTFI']={kind='EFF',resref='TESTTFI',effect=fx(146,{res='TESTTROL',p2=1})},
    ['SPL:TESTTROL']={kind='SPL',resref='TESTTROL',name=0,flags=0,spellType=1,exclusion=0,school=0,secondary=0,level=1,
        casting={},abilities={{form=1,flags=0,location=2,target=1,targetCount=0,range=30,minLevel=1,speed=0,
        projectile=1,effects={fx(321,{res='TESTRG2'})}}}}})
local function troll(id,fields)
    local e=enemy(id,{hp=1,minHp=1,minHpFrom={TESTRG2=true},ids={ea=2,general=1,race=129,class=2,specific=0,gender=1,alignment=0}})
    for k,v in pairs(fields or {}) do e[k]=v end
    return e
end
i=enemies(input({spells={row('TESTFIBL',fireBolt,3),row('TESTBOLT',bolt,3)}}),{troll(11)})
d=choice.decide(i)
assert(d.resref=='TESTFIBL' and d.target==11 and near(d.worth,1/50+0.5))
i=enemies(input({spells={row('TESTBOLT',bolt,3)}}),{troll(11)})
assert(select(2,choice.decide(i))=='no-option')
groups=groups+1

-- 20. Areas beyond their range (R3): a ball aimed at a spot 120 beyond its range is cast after
-- the walk there, which lowers the worth as for a bolt. The caster must stay out of the area
-- where the walk ends: a ball of range 2 at an enemy 200 away would burn it there, one of range 8
-- would not. A cone starts where the caster stands and walks nowhere: an enemy beyond its range
-- is out of reach.
i=enemies(input({spells={row('TESTBALL',ball,3)}}),{enemy(11,{x=500})})
d=choice.decide(i)
assert(d.mode=='creature-area' and d.target==11 and d.walk==nil)
local inReach=d.worth
i.frame.enemies[1].x=700
d=choice.decide(i)
assert(d.target==11 and d.point==nil and near(d.walk,1.2) and near(d.worth,inReach*6/7.2))
local function ballOf(resref,range)
    return spell(resref,3,{fx(12,{p2=FIRE,dice=6,sides=6,save=1,special=256})},{target=4,range=range},area(64))
end
i=enemies(input({spells={row('TESTBAL2',ballOf('TESTBAL2',2),3)}}),{enemy(11,{x=300})})
rejected={}
assert(#choice.options(i,rejected)==0 and rejected['caster-in-area']==1)
i=enemies(input({spells={row('TESTBAL8',ballOf('TESTBAL8',8),3)}}),{enemy(11,{x=300})})
d=choice.decide(i)
assert(d.target==11 and near(d.walk,0.72))
i=enemies(input({spells={row('TESTSHOU',paused,4)}}),{enemy(11,{x=700})})
rejected={}
assert(#choice.options(i,rejected)==0 and rejected['out-of-reach']==1)
groups=groups+1

-- 21. Orders (Christopher, 2026-10-25: "wenn ein bestimmter Gegner immer auf den Main-Charakter
-- gehen soll"): a target order names the protagonist, a party place or a creature file. Preferred,
-- what an attack does to that enemy counts its bonus more (1 by default); always, the attacks stay
-- on it while one reaches it, and everything is open again when none does. A list takes the first
-- selector that names an enemy in sight.
local orders=require('combat-intent.orders')
local function party(wounded)
    return {enemy(11,{x=150,player=2,resref='IMOEN',hp=wounded==11 and 15 or 50}),
        enemy(12,{x=300,player=1,resref='CHARNAME',hp=wounded==12 and 15 or 50})}
end
i=enemies(input({spells={row('TESTBOLT',bolt,3)}}),party())
d=choice.decide(i)
assert(d.target==11 and not d.ordered)
i.orders={target='protagonist'}
d=choice.decide(i)
assert(d.target==12 and d.ordered and near(d.worth,0.84))
-- A wounded enemy beside it: half again is not enough; the order to always attack it is, and it
-- leaves only the attacks on the protagonist, at their own worth.
i=enemies(input({spells={row('TESTBOLT',bolt,3)},orders={target='protagonist',bonus=0.5}}),party(11))
assert(choice.decide(i).target==11)
i.orders={target='protagonist',always=true}
d,reason,options=choice.decide(i)
assert(d.target==12 and d.ordered and #options==1 and near(d.worth,0.42))
-- The protagonist out of the caster's sight (invisible): everything is open again.
i.frame.enemies[2].state=0x10
d=choice.decide(i)
assert(d.target==11 and not d.ordered)
-- The first selector of a list that names someone; a creature file in any case.
i=enemies(input({spells={row('TESTBOLT',bolt,3)},orders={target={'player3','protagonist'},always=true}}),party(11))
assert(choice.decide(i).target==12)
i=enemies(input({spells={row('TESTBOLT',bolt,3)},orders={target='imoen',always=true}}),party(12))
assert(choice.decide(i).target==11)
-- A fighter's weapon attacks keep to it as well.
i=enemies(input({mind=mind.forFamily(mind.new(),'fighter')}),{enemy(11,{x=150,ac=5,hp=4,player=2}),enemy(12,{x=140,ac=5,player=1})})
i.frame.self.weapon={item='TESTMACE',damage=4.5,damageType=2,apr=1,thac0=10,ranged=false,flags=0,enchantment=0}
assert(choice.decide(i).target==11)
i.orders={target='protagonist',always=true}
d=choice.decide(i)
assert(d.kind=='weapon' and d.target==12 and d.ordered)
-- The bonus: given, or 1 for a preference and none for an order to always attack; and the checks.
local view={orders={target='protagonist',always=true,bonus=0.5},frame={enemies=party()}}
assert(near(orders.favour(view,view.frame.enemies[2]),1.5) and orders.favour(view,view.frame.enemies[1])==1)
view.orders={target='protagonist',always=true}
assert(orders.favour(view,view.frame.enemies[2])==1)
view.orders={target='player2'}
assert(orders.favour(view,view.frame.enemies[1])==2)
assert(orders.check({target='Player2',always=true,bonus=2}))
assert(select(2,orders.check({target='protagonist',always='yes'}))=='always')
assert(select(2,orders.check({target={}}))=='target' and select(2,orders.check({target='TOOLONGNAME'}))=='target')
assert(select(2,orders.check({target='protagonist',stay=true}))=='stay' and select(2,orders.check('x'))=='orders')
assert(select(2,orders.check({target='protagonist',bonus=-1}))=='bonus')
assert(orders.check({guard=true}) and orders.check({guard=false,target='player1'}) and
    select(2,orders.check({guard='yes'}))=='guard')
assert(orders.check({hide=true}) and orders.check({hide=false,guard=true}) and select(2,orders.check({hide=1}))=='hide')
assert(orders.check({await='guard'}) and orders.check({await='post'}) and orders.check({await='stand',guard=true}))
assert(select(2,orders.check({await='wait'}))=='await' and select(2,orders.check({await=true}))=='await')
assert(orders.check({leave=true}) and orders.check({leave=false,guard=true}) and select(2,orders.check({leave=1}))=='leave')
assert(orders.check({ruthless=true}) and orders.check({ruthless=false}) and select(2,orders.check({ruthless='yes'}))=='ruthless')
groups=groups+1

-- 22. Interrupting (Christopher, 2026-10-25: worth decides, "with a bonus for interrupting an
-- enemy that is casting"): damage that lands while an enemy casts breaks its spell, worth a tenth
-- of an enemy for each spell level, times the chance it lands in time.
-- When a cast can be broken: a speed-5 cast (50 ticks, 3 1/3 seconds) one second into its casting
-- has 2 1/3 left; with its aura free it has not begun; an aura count well past the casting time is
-- the last cast's, which it waits for; within the slack after the casting time it is over.
local zones=require('combat-intent.zones')
local five=5*zones.speedSeconds
local function window(c) return {choice.castWindow(c)} end
local w1=window({speed=5,timer=15});assert(w1[1]==0 and near(w1[2],five-1))
w1=window({speed=5,timer=-1});assert(w1[1]==0 and near(w1[2],five))
w1=window({speed=5,timer=60});assert(near(w1[1],40/15) and near(w1[2],40/15+five))
assert(choice.castWindow({speed=5,timer=52})==nil and choice.castWindow({speed=0,timer=5})==nil)
assert(choice.castWindow({timer=5})==nil and choice.castWindow(nil)==nil)
-- A fighter beside a casting mage: two swings a round hitting 0.8 each come 0.622 times in the
-- 2 1/3 seconds left, at least once in 46 %; the level-6 spell makes the attack 0.278 more worth,
-- more than the hurt fighter beside it.
local fighter=mind.forFamily(mind.new(),'fighter')
local function duel(cast,fields)
    local mage=enemy(11,{x=150,ac=5,cast=cast})
    for k,v in pairs(fields or {}) do mage[k]=v end
    local t=enemies(input({mind=fighter}),{mage,enemy(12,{x=140,ac=5,hp=30,maxHp=30})})
    t.frame.self.weapon={item='TESTMACE',damage=4.5,damageType=2,apr=2,thac0=10,ranged=false,flags=0,enchantment=0}
    return t
end
assert(choice.decide(duel(nil)).target==12)
local casting={level=6,speed=5,timer=15}
d=choice.decide(duel(casting))
local p=1-math.exp(-1.6*(five-1)/6)
assert(d.target==11 and near(d.interrupt,0.6*p) and near(d.worth,7.2/50+0.6*p))
-- Too far to arrive in time (a walk of 3.36 seconds), behind a Stoneskin skin, or for a dull
-- fighter: no bonus.
d,reason,options=choice.decide(duel(casting,{x=500}))
assert(d.target==12 and options[2].target==11 and options[2].interrupt==nil)
d,reason,options=choice.decide(duel(casting,{skins=1}))
assert(d.target==12 and options[2].target==11 and options[2].interrupt==nil)
i=duel(casting);i.mind=mind.withWit(fighter,{step='dull',danger=1})
assert(choice.decide(i).target==12)
-- A normal fighter sees it in half its decisions: one draw a decision, and none without a cast.
local draws=0
local function stub(v) return {nextInt=function() draws=draws+1;return v end} end
local normal=mind.withWit(fighter,{step='normal',danger=1})
i=duel(casting);i.mind=normal;i.rng=stub(400)
assert(choice.decide(i).target==11 and draws==1)
i.rng=stub(600)
assert(choice.decide(i).target==12 and draws==2)
i=duel(nil);i.mind=normal;i.rng=stub(400)
assert(choice.decide(i).target==12 and draws==2)
-- Spells: a quick one lands in time, a slow one too late; a save that keeps all the damage off
-- lowers the chance. After the caster's own casting aura even the quick one is too late.
local quick=spell('TESTQUIK',1,{fx(12,{p1=1,p2=64*65536,dice=1,sides=4})},{projectile=69,speed=1})
local zap=spell('TESTZAP',2,{fx(12,{p2=FIRE,dice=2,sides=6,save=1})},{speed=1})
i=enemies(input({spells={row('TESTQUIK',quick,1),row('TESTBOLT',bolt,3),row('TESTZAP',zap,2)}}),
    {enemy(11,{x=150,cast={level=4,speed=3,timer=9}})})
local by={}
for _,o in ipairs(choice.options(i)) do by[o.resref]=o end
assert(near(by.TESTQUIK.interrupt,0.4) and by.TESTBOLT.interrupt==nil)
local saved=choice.saveChance(zap.roles.damage,i.frame.enemies[1])
assert(saved>0 and near(by.TESTZAP.interrupt,0.4*(1-saved)))
i.frame.self.aura=1
for _,o in ipairs(choice.options(i)) do assert(o.interrupt==nil) end
groups=groups+1

-- 23. Debuffs (F2b): a spell that weakens enemies is an attack worth the share of each enemy's
-- fight it takes (combat-intent/harm.lua). The enemy here fights as an unknown fighter does (one
-- attack at THAC0 12 for 7 against armour class 10: 6.65 a round): Slow halves that for the full
-- time; nothing on one slowed already or carrying the spell. Removal with a debuff (Spell
-- Revisions' Slow takes haste) is an attack.
do
    local slow=spell('TESTSLOW',3,{fx(40,{duration=60})})
    local kind,how=choice.attack(slow);assert(kind=='debuff' and how=='creature')
    local unhaste=spell('TESTSLW2',3,{fx(221,{p2=12,p1=3}),fx(40,{duration=60})},{target=4},area(64))
    kind,how=choice.attack(unhaste);assert(kind=='debuff' and how=='point-area')
    local t=enemies(input({spells={row('TESTSLOW',slow,3)}}),{enemy(11,{x=150})})
    local o=choice.decide(t)
    assert(o.kind=='debuff' and o.target==11 and near(o.worth,0.5))
    t.frame.enemies[1].state=0x10000
    assert(choice.decide(t).kind=='wait')
    t.frame.enemies[1].state=0
    t.frame.enemies[1].wards={{source='TESTSLOW',opcode=40}}
    assert(choice.decide(t).kind=='wait')
    -- Holy Smite's blindness beside its damage counts in full (four to hit: the fighter hits 0.75
    -- instead of 0.95); beside a hold only as likely as the hold fails (one in twenty at save 20).
    local blind=1-0.75/0.95
    local smite=spell('TESTSMIT',3,{fx(12,{p2=FIRE,dice=6,sides=6}),fx(74,{duration=60})})
    assert(choice.attack(smite)=='damage')
    o=choice.decide(enemies(input({spells={row('TESTSMIT',smite,3)}}),{enemy(11,{x=150})}))
    assert(o.kind=='damage' and near(o.worth,21/50+blind))
    local blinding=spell('TESTHBLD',3,{fx(175,{p2=3,p1=1,duration=30,save=1}),fx(74,{duration=60,save=1})})
    assert(choice.attack(blinding)=='disable')
    o=choice.decide(enemies(input({spells={row('TESTHBLD',blinding,3)}}),{enemy(11,{x=150})}))
    assert(o.kind=='disable' and near(o.worth,0.95+0.05*0.95*blind))
    -- Holy Word's tiers: the hold up to level 5, blindness for all; a level-10 enemy counts for the
    -- blindness alone.
    local word=spell('TESTWORD',7,{fx(175,{p2=3,p1=1,duration=30,dice=5}),fx(74,{duration=60})})
    local by={}
    t=enemies(input({spells={row('TESTWORD',word,7)}}),{enemy(11,{x=150,level=3}),enemy(12,{x=300})})
    for _,x in ipairs(choice.options(t)) do by[x.target]=x end
    assert(near(by[11].worth,1) and near(by[12].worth,blind))
    -- Openings: Malison's two on every save weakens no fight of its own, but the caster's hold lands
    -- more often (at save 10 from 45 % to 55 %); a clever creature counts that, a dull one does not.
    local malison=spell('TESTMALI',2,{fx(325,{p1=-2,duration=60})})
    local tens={spell=10,breath=10,death=10,wand=10,poly=10}
    local function worths(x)
        local out={}
        for _,y in ipairs(choice.options(x)) do out[y.resref]=y end
        return out
    end
    t=enemies(input({spells={row('TESTMALI',malison,2),row('TESTHOLD',hold,2)}}),{enemy(11,{x=150,saves=tens})})
    by=worths(t)
    assert(near(by.TESTMALI.worth,0.1) and near(by.TESTHOLD.worth,0.45))
    t.mind=mind.withWit(mind.new(),{step='dull',danger=1})
    by=worths(t)
    assert(by.TESTMALI==nil and near(by.TESTHOLD.worth,0.45))
    -- On the last foe in play a charm counts for nothing, so Malison opens nothing for it there:
    -- weakened or not, the foe is the same creature (lab batch J run 3). With another foe in play
    -- both count.
    local charm=spell('TESTCHRM',2,{fx(5,{duration=60,save=1})})
    t=enemies(input({spells={row('TESTMALI',malison,2),row('TESTCHRM',charm,2)}}),{enemy(11,{x=150,saves=tens})})
    by=worths(t)
    assert(by.TESTMALI==nil and by.TESTCHRM==nil)
    t.plan={inPlay={[11]=true,[12]=true}}
    by=worths(t)
    assert(by.TESTMALI and by.TESTMALI.worth>0 and by.TESTCHRM and by.TESTCHRM.worth>0)
    -- Faerie Fire's two worse armour class: the ally next to the enemy hits 0.9 instead of 0.8 with
    -- each of two swings for 8, over the three rounds within the horizon. One far away gains
    -- nothing; one with a bow only when the enemy is the group's focus.
    local faerie=spell('TESTFAER',1,{fx(0,{p1=-2,duration=60})})
    local mate={id=2,x=160,y=100,hp=60,maxHp=60,state=0,ac=5,attack={apr=2,thac0=10,damage=8,damageType=3}}
    t=enemies(input({spells={row('TESTFAER',faerie,1)}}),{enemy(11,{x=150,ac=5})})
    t.frame.allies={mate}
    -- (The caster stepped away from the enemy a moment ago, E7, so it casts now.)
    t.kited=t.tick
    o=choice.decide(t)
    assert(o.resref=='TESTFAER' and near(o.worth,2*8*0.1*3/50))
    mate.x=2000
    assert(choice.decide(t).kind=='wait')
    mate.attack.ranged=true
    assert(choice.decide(t).kind=='wait')
    t.plan={focus=11}
    assert(near(choice.decide(t).worth,2*8*0.1*3/50))
    -- A normal creature draws once a decision whether it sees an opening, and only when a ready
    -- debuff makes one.
    -- (The enemy stands beyond the step-away range, so that stepping away is nothing to notice.)
    t=enemies(input({spells={row('TESTMALI',malison,2),row('TESTHOLD',hold,2)},
        mind=mind.withWit(mind.new(),{step='normal',danger=1})}),{enemy(11,{x=250,saves=tens})})
    draws=0;t.rng=stub(400)
    assert(choice.notices(t)==true and draws==1)
    t.spells={row('TESTHOLD',hold,2)}
    assert(choice.notices(t)==false and draws==1)
end
groups=groups+1

-- 24. Positioning in the casting pause (Christopher, 2026-10-25: walking into position during the
-- casting cooldown, by wit). The bolt reaches 480; enemy 11 stands 600 away, a walk of 1.2 seconds.
-- With 4 seconds of aura left the caster walks the whole way meanwhile (to x 220, 480 short of the
-- enemy), worth the sixth of the bolt the walk took from it (6/7.2); with 1 second left only half a
-- second of it (to x 150); half a second before the aura frees the bolt is cast with its walk.
do
    local p=enemies(input({spells={row('TESTBOLT',bolt,3)}}),{enemy(11,{x=500})})
    local inRange=choice.decide(p).worth
    p.frame.enemies[1].x=700
    p.frame.self.aura=4
    local d,why=choice.decide(p)
    assert(why=='position' and d.kind=='position' and d.mode=='point' and d.point.x==220 and d.point.y==100)
    assert(near(d.walk,1.2) and near(d.worth,inRange*(1-6/7.2)) and d.score==d.worth and d.cast=='TESTBOLT' and d.toward==11)
    p.frame.self.aura=1
    d=choice.decide(p)
    assert(d.kind=='position' and d.point.x==150 and near(d.walk,0.5) and near(d.worth,inRange*(6/6.7-6/7.2)))
    p.frame.self.aura=0.5
    d=choice.decide(p)
    assert(d.resref=='TESTBOLT' and near(d.walk,1.2))
    -- The walk stops short of where an enemy's melee weapon reaches (64): with a fighter at x 240 the
    -- longest step out of its reach is half the way (to x 160); with one at x 175 every step is in its
    -- reach, and the caster waits. (The fighter has sanctuary, so the bolt is not cast at it.)
    p.frame.self.aura=4
    p.frame.enemies[2]=enemy(12,{x=240,sanctuary=1,attack={apr=2,thac0=10,damage=8}})
    d=choice.decide(p)
    assert(d.kind=='position' and d.point.x==160 and near(d.walk,0.6))
    p.frame.enemies[2].x=175
    local rej
    d,why,_,rej=choice.decide(p)
    assert(why=='aura' and d.kind=='wait' and rej['position-melee']==1)
    p.frame.enemies[2]=nil
    -- A tactic: a dull creature never walks into position, a normal one when it notices (one draw
    -- a decision), a clever one always.
    p.mind=mind.withWit(mind.new(),{step='dull',danger=1})
    d,why,_,rej=choice.decide(p)
    assert(why=='aura' and rej['position-unnoticed']==1)
    p.mind=mind.withWit(mind.new(),{step='normal',danger=1})
    draws=0;p.rng=stub(400)
    assert(choice.decide(p).kind=='position' and draws==1)
    draws=0;p.rng=stub(600)
    assert(choice.decide(p).kind=='wait' and draws==1)
    -- Nothing to see: the enemy in range, the aura free, or a caster that cannot walk; no draw then
    -- (the rooted one waits for the aura).
    draws=0;p.frame.enemies[1].x=500
    assert(choice.notices(p)==false and draws==0)
    p.frame.enemies[1].x=700;p.frame.self.aura=0
    assert(choice.notices(p)==false and draws==0)
    p.frame.self.aura=4;p.frame.self.rooted=true
    assert(choice.notices(p)==false and select(2,choice.decide(p))=='aura' and draws==0)
    p.frame.self.rooted=nil;p.rng=nil;p.mind=mind.new()
    -- Only for the cast the creature makes once the aura frees: a mace worth more than the bolt
    -- (an enemy at 4 hit points next to the caster, which fire does not hurt) is swung then, so the
    -- caster swings now and does not walk for the bolt; an attack worth more than the walk is made
    -- meanwhile, a walk worth more than the attack instead of it.
    p.frame.self.weapon={item='TESTMACE',damage=4.5,damageType=2,apr=1,thac0=10,ranged=false,flags=0,enchantment=0}
    p.frame.enemies[2]=enemy(12,{x=150,hp=4,resist={fire=100}})
    -- (The caster stepped away from enemy 12 a moment ago, E7, so it stays.)
    p.kited=p.tick
    d,why=choice.decide(p)
    assert(why=='weapon' and d.target==12)
    p.frame.enemies[2].hp=50
    p.frame.self.aura=6
    local swing=choice.weaponOptions(p)[1]
    local step=choice.position(p,choice.options(p)[1],6)
    assert(swing and step and swing.target==12 and step.toward==11)
    d,why=choice.decide(p)
    assert(why==(swing.score>step.score and 'weapon' or 'position'))
    p.frame.enemies[2].hp=500;p.frame.enemies[2].maxHp=500
    swing=choice.weaponOptions(p)[1]
    d,why=choice.decide(p)
    assert(swing.score<step.score and why=='position')
    p.frame.enemies[2].hp=4;p.frame.enemies[2].maxHp=50
    swing=choice.weaponOptions(p)[1]
    assert(swing.score>step.score and select(2,choice.decide(p))=='weapon')
    -- A mace worth more than a bolt that needs a long walk (to enemy 11, 1000 away): no walk for the
    -- bolt, though it is worth more than the swing; the caster swings, whether the bolt falls short
    -- of the minimum worth (0.2) or not (0.1).
    p.frame.enemies[1].x=1100;p.frame.enemies[2].hp=30;p.frame.enemies[2].maxHp=30
    local far=choice.options(p)[1]
    swing=choice.weaponOptions(p)[1]
    step=choice.position(p,far,6)
    assert(far.target==11 and far.score<p.mind.minValue and swing.score>far.score and step.score>swing.score)
    assert(select(2,choice.decide(p))=='weapon')
    p.mind.minValue=0.1
    assert(far.score>=p.mind.minValue and select(2,choice.decide(p))=='weapon')
    p.mind=mind.new();p.frame.enemies[1].x=700;p.kited=nil
    p.frame.self.weapon=nil;p.frame.enemies[2]=nil;p.frame.self.aura=4
    -- No walk worth making: one shorter than a cell of the search map (a tenth of a second of
    -- aura), and none toward an aim it cannot find.
    rej={}
    assert(choice.position(p,choice.options(p)[1],0.6,rej)==nil and rej['position-short']==1)
    local lost={}
    for k,v in pairs(choice.options(p)[1]) do lost[k]=v end
    lost.target=99;rej={}
    assert(choice.position(p,lost,4,rej)==nil and rej['position-no-aim']==1)
    lost.walk=nil
    assert(choice.position(p,lost,4)==nil)
    -- Nor for a caster held fast where it stands.
    lost.walk=1.2;lost.target=11
    p.frame.self.rooted=true
    assert(choice.position(p,lost,4)==nil)
    p.frame.self.rooted=nil
    assert(choice.position(p,lost,4).point.x==220)
    -- Nor for one the adapter found no open way into position for lately (input.blocked); a blocked
    -- step away leaves it as it is.
    p.blocked={position=true};rej={}
    assert(choice.position(p,lost,4,rej)==nil and rej['position-blocked']==1)
    p.blocked={kite=true}
    assert(choice.position(p,lost,4).point.x==220)
    p.blocked=nil
    -- One walk rule for heals (combat-intent/care.lua): a heal for an ally 700 away walks 2.2 seconds
    -- into its range, and the caster walks toward the ally in the casting pause.
    local h=input({spells={row('TESTHEAL',heal,4,{list='priest'})},family='priest'})
    h.frame.self.level=10
    h.frame.allies={{id=2,x=800,y=100,hp=10,maxHp=40,state=0,level=10}}
    d=choice.decide(h)
    assert(d.kind=='heal' and d.target==2 and near(d.walk,2.2))
    h.frame.self.aura=4
    d=choice.decide(h)
    assert(d.kind=='position' and d.toward==2 and d.cast=='TESTHEAL' and d.point.x==320 and near(d.walk,2.2))
end
groups=groups+1

-- 25. Readiness (Christopher, 2026-10-29: a clever creature guards the spot of a foe its side
-- mazed; laying a cloud there: "Was für eine geile Idee"). The storm of group 18, laid where the foe
-- will be back in 10 seconds, lands 2 seconds after the cast: staying, the foe sits through the last
-- two explosions (the third comes 15.5 seconds from now); walking out, it is gone before the third
-- and only loses the walk. As the group has learned it (a quarter stay): 0.4 a quarter of the time,
-- the walk otherwise. Back in 3 seconds: three explosions staying. Back once the storm is over:
-- nothing. A foe whose return cannot be told, or a charmed one, is in no storm, and a charmed one in
-- the area forbids it unless the storm does nothing to it. A bolt, a ball (one explosion), the storm
-- for a profile that counts one explosion, or one cast at a creature give nothing yet. In the choice
-- the storm is cast ready, with the calm, when it reaches the minimum worth; below it the creature
-- guards rather than lay it.
do
    local ice=storm()
    local walk=2.8/18
    local function readied(list,rows,fields)
        local at=input({spells=rows or {row('TESTSTRM',ice,4)},returning=list})
        for k,v in pairs(fields or {}) do at[k]=v end
        return choice.readied(at)
    end
    local function mazed(back,fields)
        local e=enemy(11,{x=400,y=100,away='maze',back=back})
        for k,v in pairs(fields or {}) do e[k]=v end
        return e
    end
    local function find(view,resref,rejected)
        for _,o in ipairs(choice.options(view,rejected)) do if o.resref==resref then return o end end
    end
    local view=readied({mazed(10)})
    assert(view.calm==10 and #view.frame.enemies==1)
    local o=find(view,'TESTSTRM')
    local l=o.lasting[1]
    assert(l.id==11 and l.stay==2 and l.leave==0 and near(l.q,0.25))
    assert(near(o.worth,0.25*0.4+0.75*walk) and o.point.x==400 and o.point.y==100 and #o.hits==1 and o.hits[1]==11)
    -- The fight as the group knows it now (input.fight) has these foes away: the view reckons from
    -- their return with its own frame, as without it.
    local known=readied({mazed(10)},nil,{fight={self=view.frame.self,allies={},enemies={}}})
    assert(known.fight==nil and near(find(known,'TESTSTRM').worth,o.worth))
    o=find(readied({mazed(3)}),'TESTSTRM')
    assert(o.lasting[1].stay==3 and o.lasting[1].leave==0 and near(o.worth,0.25*0.6+0.75*walk))
    -- Back in 7 seconds: the second explosion, 8.7 seconds from now, finds it back, and walking out
    -- it takes that one.
    o=find(readied({mazed(7)}),'TESTSTRM')
    assert(o.lasting[1].stay==3 and o.lasting[1].leave==1 and near(o.worth,0.25*0.6+0.75*(0.2+walk)))
    -- Ten seconds of the fight once it is back: the third explosion only.
    o=find(readied({mazed(10)},nil,{mind=mind.new({fightCap=10})}),'TESTSTRM')
    assert(o.lasting[1].stay==1 and o.lasting[1].leave==0 and near(o.worth,0.25*0.2+0.75*walk))
    local rejected={}
    assert(find(readied({mazed(30)}),'TESTSTRM',rejected)==nil and rejected['no-worth']==1)
    rejected={}
    assert(find(readied({mazed(nil)}),'TESTSTRM',rejected)==nil and rejected['no-worth']==1)
    -- Charmed: in no storm, and none where it would be hit.
    rejected={}
    assert(find(readied({mazed(10,{away='charm'})}),'TESTSTRM',rejected)==nil and rejected['charmed-in-area']==1)
    local beside=enemy(12,{x=420,y=100,away='charm',back=10})
    rejected={}
    assert(find(readied({mazed(10),beside}),'TESTSTRM',rejected)==nil and rejected['charmed-in-area']==4)
    rejected={}
    assert(find(readied({mazed(10),beside},nil,{orders={ruthless=true}}),'TESTSTRM',rejected)==nil and rejected['charmed-in-area']==4)
    beside.protections={{opcode=102,p1=4}}
    o=find(readied({mazed(10),beside}),'TESTSTRM')
    assert(o and #o.hits==1 and o.hits[1]==11 and o.lasting[1].stay==2)
    beside.protections,beside.x={},1000
    o=find(readied({mazed(10),beside}),'TESTSTRM')
    assert(o and o.point.x==400 and #o.hits==1)
    -- A storm on enemies only passes the caster's side, the charmed foe with it, and counts the
    -- mazed one alone.
    beside.x=420
    local own=storm({areaFlags=64})
    assert(own.area.filter=='enemies')
    o=find(readied({mazed(10),beside},{row('TESTSTRM',own,4)}),'TESTSTRM')
    assert(o and #o.hits==1 and o.hits[1]==11)
    -- Nothing that does not last until the foe is back, nor at a creature out of play.
    rejected={}
    assert(#choice.options(readied({mazed(10)},{row('TESTBOLT',bolt,3),row('TESTBALL',ball,3)}),rejected)==0 and rejected.away==2)
    rejected={}
    assert(find(readied({mazed(10)},nil,{mind=mind.new({clouds='once'})}),'TESTSTRM',rejected)==nil and rejected.away==1)
    rejected={}
    local aimed=storm(nil,nil,{target=1})
    assert(select(2,choice.attack(aimed))=='creature-area')
    assert(find(readied({mazed(10)},{row('TESTSTRM',aimed,4)}),'TESTSTRM',rejected)==nil and rejected.away==1)
    -- An enemies-only line counts only the creature it is aimed at, as it is now.
    rejected={}
    local line=storm({extFlags=16384,areaFlags=64})
    assert(line.area.line and select(2,choice.attack(line))=='point-area')
    assert(find(readied({mazed(10)},{row('TESTSTRM',line,4)}),'TESTSTRM',rejected)==nil and rejected.away==1)
    -- In the choice.
    local at=input({spells={row('TESTSTRM',ice,4)},returning={mazed(3)},mind=mind.new({minValue=0.1})})
    local d,how=choice.decide(at)
    assert(how=='best' and d.resref=='TESTSTRM' and d.ready==true and d.calm==3 and d.point.x==400)
    at.mind=mind.new()
    d,how=choice.decide(at)
    assert(d.kind=='wait' and how=='nothing-good')
end
groups=groups+1

-- 26. Teleport Field (Christopher, 2026-11-03: a tactical spell, "auch AI muss sich positionieren,
-- genau wie Spieler"): ten explosions a round apart on the caster's enemies only, each sending an enemy
-- off up to 256 away (opcode 222). One that fights a friend in melee walks back what takes it beyond its
-- reach (64): 192^2/512 = 72 world units, 0.72 seconds at a fighter's walk, worth that long a hold. It
-- comes back for each explosion while the friend it fights stands in the field, gets one otherwise; one
-- that shoots or fights nobody loses nothing. The caster and its allies may stand in the field.
do
    local harm=require('combat-intent.harm')
    local pro=area(256,64)
    pro.repeats,pro.delay=10,100
    local field=spell('TESTFLD',4,{fx(222,{p1=256})},{target=4,speed=4},pro)
    local role=field.roles.debuff
    assert(field.area.explosions==10 and field.area.filter=='enemies' and role.kinds.teleportField and
        role.amounts.teleportRange==256)
    local fighter=enemy(11,{x=420,y=100,actee=2})
    assert(near(harm.displaced(role,fighter),0.72) and near(harm.teleport(role,fighter,10),7.2/18))
    assert(near(harm.teleport(role,fighter,30),1) and harm.teleport(role,fighter,0)==0)
    assert(harm.displaced({kinds={teleportField=true},amounts={teleportRange=60}},fighter)==0)
    local function cast(e,friendX)
        local at=enemies(input({spells={row('TESTFLD',field,4)}}),{e})
        at.frame.allies={{id=2,x=friendX or 400,y=100,hp=30,maxHp=30,state=0}}
        local rejected={}
        for _,o in ipairs(choice.options(at,rejected)) do if o.resref=='TESTFLD' then return o end end
        return nil,rejected
    end
    local o=cast(fighter)
    local n=o.lasting[1].stay
    assert(n>1 and o.lasting[1].leave==n and o.lasting[1].q==1 and #o.hits==1 and o.hits[1]==11)
    assert(near(o.worth,harm.teleport(role,fighter,n)) and o.target==11 and o.point==nil)
    -- The friend it fights stands outside the field: one explosion.
    o=cast(enemy(11,{x=420,y=100,actee=2}),800)
    assert(o and o.lasting[1].stay==1 and near(o.worth,harm.teleport(role,fighter,1)))
    -- It fights the caster, who stands in the field.
    o=cast(enemy(11,{x=130,y=100,actee=1}))
    assert(o and o.lasting[1].stay>1)
    -- An archer, or one that fights nobody: no worth.
    local none,why=cast(enemy(11,{x=420,y=100,actee=2,attack={apr=1,thac0=10,damage=5,ranged=true}}))
    assert(none==nil and why['no-worth']==1)
    none,why=cast(enemy(11,{x=420,y=100,actee=-1}))
    assert(none==nil and why['no-worth']==1)
end
groups=groups+1

-- 27. The designer's opener (orders.opener; Christopher, 2026-11-04, for Neira: "das muss alles nicht
-- komplett starr sein"): the first step left with a choice worth making comes before the ranking,
-- marked with its number, the steps before it passed over; of a list the best counts; a watch only
-- while the caster is invisible; after the last step, or while the casting aura runs, the ranking as
-- before. The checks.
do
    local function opened(opener,next,fields)
        local i=enemies(input({spells={row('TESTBOLT',bolt,3),row('TESTHOLD',hold,2)}}),{enemy(11),enemy(12,{x=140})})
        i.opener={steps=opener,next=next or 1}
        for k,v in pairs(fields or {}) do i.frame.self[k]=v end
        return choice.decide(i)
    end
    local plain=choice.decide(enemies(input({spells={row('TESTBOLT',bolt,3),row('TESTHOLD',hold,2)}}),
        {enemy(11),enemy(12,{x=140})}))
    local d,why=opened({'TESTHOLD'})
    assert(d.resref=='TESTHOLD' and why=='opener-step' and d.openerStep==1)
    -- A step it cannot take (nothing of it in its book) is passed over for the next.
    d,why=opened({'TESTGONE','TESTBOLT'})
    assert(d.resref=='TESTBOLT' and why=='opener-step' and d.openerStep==2)
    -- Of a list, the best by worth; from the step it takes next on.
    local options
    d,why,options=opened({{'TESTHOLD','TESTBOLT'}})
    local top
    for _,o in ipairs(options) do if o.score>0 and (not top or o.score>top.score) then top=o end end
    assert(d.openerStep==1 and d==top)
    d=opened({'TESTHOLD','TESTBOLT'},2)
    assert(d.resref=='TESTBOLT' and d.openerStep==2)
    -- A watch while the caster is invisible: a wait of its seconds; seen, it is passed over.
    d,why=opened({{watch=4},'TESTBOLT'},1,{state=0x10})
    assert(d.kind=='wait' and why=='opener-watch' and d.seconds==4 and d.openerStep==1)
    d,why=opened({{watch=4},'TESTBOLT'})
    assert(d.resref=='TESTBOLT' and d.openerStep==2)
    -- After the last step, or with nothing worth it, the ranking as before; the aura still waits.
    d,why=opened({'TESTHOLD'},2)
    assert(why~='opener-step' and d.openerStep==nil and d.resref==plain.resref and d.target==plain.target)
    d,why=opened({'TESTGONE'})
    assert(why~='opener-step' and d.resref==plain.resref)
    -- A step whose choices are worth less than they cost (spell slots priced a hundredfold) is no step
    -- to take either.
    local dear=enemies(input({spells={row('TESTHOLD',hold,2)},slots=100}),{enemy(11),enemy(12,{x=140})})
    dear.opener={steps={'TESTHOLD'},next=1}
    d,why=choice.decide(dear)
    assert(why~='opener-step' and (d==nil or d.openerStep==nil))
    -- (With an enemy close, the caster steps away while the aura runs, E7; no opener step either.)
    d,why=opened({'TESTHOLD'},1,{aura=60})
    assert(why=='kite' and d.openerStep==nil)
    -- The checks.
    assert(orders.check({opener={'POTN10',{watch=4},{'SPPR113','SPPR208'},'SPPR208'},openerFrom=4}))
    assert(select(2,orders.check({opener={}}))=='opener' and select(2,orders.check({opener='SPPR113'}))=='opener')
    assert(select(2,orders.check({opener={{watch=0}}}))=='opener' and select(2,orders.check({opener={{watch=13}}}))=='opener')
    assert(select(2,orders.check({opener={{watch=4,cast='X'}}}))=='opener' and select(2,orders.check({opener={'TOOLONGNAME'}}))=='opener')
    assert(select(2,orders.check({opener={{}}}))=='opener' and select(2,orders.check({opener={'SPPR113'},openerFrom=6}))=='openerFrom')
    -- A companion (Greywolf's archer): a weak and a strong creature file, and the difficulty the strong one
    -- comes from.
    assert(orders.check({companion={weak='BGSEKES1',strong='BGSEKES2',strongFrom=4}}))
    assert(select(2,orders.check({companion={weak='BGSEKES1',strongFrom=4}}))=='companion')
    assert(select(2,orders.check({companion={weak='BGSEKES1',strong='BGSEKES2',strongFrom=0}}))=='companion')
    assert(select(2,orders.check({companion={weak='BGSEKES1',strong='BGSEKES2',strongFrom=4,from='X'}}))=='companion')
end
groups=groups+1

-- 28. Petrified protagonist statue (CBMP1ST: statue=true, held=1): attacks weigh a fifth
-- (choice.statueShare) on a statue so enemies fight active companions first, yet still smash a
-- lone statue or obey explicit orders.
do
    local function near(a,b) return math.abs(a-b)<1e-9 end
    local function byTarget(list,id)
        for _,o in ipairs(list) do if o.target==id then return o end end
    end
    local active=enemy(11,{x=150,hp=50,maxHp=50})
    local plain12=enemy(12,{x=150,hp=50,maxHp=50,held=1})
    local statue12=enemy(12,{x=150,hp=50,maxHp=50,held=1,statue=true})
    local base=choice.options(enemies(input({spells={row('TESTBOLT',bolt,3)}}),{active,plain12}))
    local withStatue=choice.options(enemies(input({spells={row('TESTBOLT',bolt,3)}}),{active,statue12}))
    local oPlain,oStatue=byTarget(base,12),byTarget(withStatue,12)
    assert(near(oStatue.worth,oPlain.worth*choice.statueShare) and near(oStatue.expected[12],oPlain.expected[12]))
    -- Even a wounded statue yields to a healthy active companion, until only the statue remains.
    local woundedStatue=enemy(12,{x=150,hp=22,maxHp=50,held=1,statue=true})
    local pick=choice.decide(enemies(input({spells={row('TESTBOLT',bolt,3)}}),{active,woundedStatue}))
    assert(pick.resref=='TESTBOLT' and pick.target==11)
    -- Weapon attacks scale the same way: fighter swings at active 11 over wounded statue 12, then
    -- finishes the lone statue when 11 falls, and obeys an explicit order on 12.
    local sword={item='TESTSWRD',damage=8,damageType=3,apr=2,thac0=8,ranged=false,flags=0,enchantment=1}
    local f=enemies(input({family='fighter'}),{active,woundedStatue})
    f.frame.self.weapon=sword
    f.frame.self.hp,f.frame.self.maxHp=60,60
    local fPlain=enemies(input({family='fighter'}),{active,enemy(12,{x=150,hp=22,maxHp=50,held=1})})
    fPlain.frame.self.weapon=sword;fPlain.frame.self.hp,fPlain.frame.self.maxHp=60,60
    local wPlain=byTarget(choice.weaponOptions(fPlain),12)
    local wStatue=byTarget(choice.weaponOptions(f),12)
    assert(near(wStatue.worth,wPlain.worth*choice.statueShare) and near(wStatue.expected[12],wPlain.expected[12]))
    assert(choice.decide(f).target==11)
    local ordered=enemies(input({family='fighter',orders={target='protagonist',always=true}}),
        {active,enemy(12,{x=150,hp=22,maxHp=50,held=1,statue=true,player=1})})
    ordered.frame.self.weapon=sword;ordered.frame.self.hp,ordered.frame.self.maxHp=60,60
    assert(choice.decide(ordered).target==12)
    local lone=enemies(input({family='fighter'}),{enemy(11,{x=150,hp=0,maxHp=50,state=0x800}),woundedStatue})
    lone.frame.self.weapon=sword;lone.frame.self.hp,lone.frame.self.maxHp=60,60
    local finish,why=choice.decide(lone)
    assert(why=='weapon' and finish.target==12 and finish.worth>0)
    -- statue=false is not a statue.
    local notStatue=byTarget(choice.options(enemies(input({spells={row('TESTBOLT',bolt,3)}}),
        {active,enemy(12,{x=150,hp=50,maxHp=50,held=1,statue=false})})),12)
    assert(near(notStatue.worth,oPlain.worth))
end
groups=groups+1

-- 29. Offensive potions and oils (itemType==9: POTN13 Oil of Fiery Burning point-area, POTN27 Potion
-- of Fire Breath targeted, plus modded custom offensive potions under We Overwrite): clever fighters and
-- casters evaluate carried attack potions against enemy clusters, reject friendly fire, skip dull minds
-- and Story difficulty, and retain point coordinates on UseItemPoint decisions.
do
    local oilEffect=spells.classify({kind='ITM',resref='POTN13',flags=0,itemType=9,abilities={{form=3,flags=0,location=3,
        target=4,range=30,speed=0,projectile=2,effects={fx(12,{p2=FIRE,dice=5,sides=6,save=4,special=256})}}}},
        1,function(kind,key) if kind=='PRO' and key==2 then return area(80) end end,{level=1})
    local breathEffect=spells.classify({kind='ITM',resref='POTN27',flags=0,itemType=9,abilities={{form=3,flags=0,location=3,
        target=1,range=20,speed=0,projectile=2,effects={fx(12,{p2=FIRE,dice=6,sides=10,save=4,special=256})}}}},
        1,function(kind,key) if kind=='PRO' and key==2 then return SINGLE end end,{level=1})

    local cluster={enemy(11,{x=200,y=100,hp=25,maxHp=25}),enemy(12,{x=230,y=100,hp=25,maxHp=25}),enemy(13,{x=215,y=120,hp=25,maxHp=25})}
    local f=enemies(input({family='fighter',difficulty=4,items={{resref='POTN13',itemType=9,abilities={{effect=oilEffect,uses=1}}}}}),cluster)
    f.frame.self.weapon={item='TESTSWRD',damage=5,damageType=3,apr=1,thac0=14,ranged=false,flags=0,enchantment=0}
    local d,why=choice.decide(f)
    assert(d and d.resref=='POTN13' and d.use==true and d.kind=='damage' and d.mode=='point-area' and type(d.point)=='table',why)

    -- Friendly fire inside the blast rejects the oil.
    local ff=enemies(input({family='fighter',difficulty=4,items={{resref='POTN13',itemType=9,abilities={{effect=oilEffect,uses=1}}}}}),cluster)
    ff.frame.allies={{id=2,x=210,y=100,hp=20,maxHp=20,state=0,resist={}}}
    local ffOpts=choice.options(ff)
    assert(#ffOpts==0)

    -- Single-target Potion of Fire Breath (POTN27) and a custom modded acid flask (MODFLASK, We Overwrite).
    local customFlask=spells.classify({kind='ITM',resref='MODFLASK',flags=0,itemType=9,abilities={{form=3,flags=0,location=3,
        target=1,range=25,speed=0,projectile=2,effects={fx(12,{p2=1*65536,dice=8,sides=6})}}}},
        1,function(kind,key) if kind=='PRO' and key==2 then return SINGLE end end,{level=1})
    local singleFoe={enemy(11,{x=180,y=100,hp=30,maxHp=30})}
    local fb=enemies(input({family='fighter',difficulty=3,items={{resref='POTN27',itemType=9,abilities={{effect=breathEffect,uses=1}}}}}),singleFoe)
    local dBreath=choice.decide(fb)
    assert(dBreath and dBreath.resref=='POTN27' and dBreath.use==true and dBreath.target==11 and dBreath.point==nil)
    local mf=enemies(input({family='fighter',difficulty=3,items={{resref='MODFLASK',itemType=9,abilities={{effect=customFlask,uses=2}}}}}),singleFoe)
    assert(choice.decide(mf).resref=='MODFLASK')

    -- Excluded on dull creatures, Story difficulty (1), non-potion itemType (wands=35), or 0 uses left.
    local dull=enemies(input({family='monster',difficulty=4,mind=mind.new({wit='dull',tactics=0}),
        items={{resref='POTN27',itemType=9,abilities={{effect=breathEffect,uses=1}}}}}),singleFoe)
    assert(#choice.options(dull)==0)
    local story=enemies(input({family='fighter',difficulty=1,
        items={{resref='POTN27',itemType=9,abilities={{effect=breathEffect,uses=1}}}}}),singleFoe)
    assert(#choice.options(story)==0)
    local wand=enemies(input({family='fighter',difficulty=4,
        items={{resref='WAND05',itemType=35,abilities={{effect=breathEffect,uses=5}}}}}),singleFoe)
    assert(#choice.options(wand)==0)
    local empty=enemies(input({family='fighter',difficulty=4,
        items={{resref='POTN27',itemType=9,abilities={{effect=breathEffect,uses=0}}}}}),singleFoe)
    assert(#choice.options(empty)==0)
end
groups=groups+1

-- Ruthless AoE orders: allow friendly-fire blasts past ordinary allies, but never over a charmed
-- companion (state 0x2000 in frame.allies; calm away=='charm' tested above) or the caster.
do
    local blast=spell('TESTRUTH',3,{fx(12,{p2=FIRE,dice=6,sides=6,save=4})},{target=4},area(190))
    local twoFoes={enemy(11,{x=400,y=100}),enemy(12,{x=430,y=100})}
    local i=enemies(input({spells={row('TESTRUTH',blast,3)}}),twoFoes)
    i.frame.allies={{id=2,x=415,y=100,hp=80,maxHp=80,state=0}}
    local rej={}
    assert(#choice.options(i,rej)==0 and rej['ally-in-area']>0)
    i.orders={ruthless=true}
    local d=choice.decide(i)
    assert(d.resref=='TESTRUTH' and #d.hits==2)
    i.frame.allies={{id=2,x=415,y=100,hp=80,maxHp=80,state=0x2000}}
    rej={}
    assert(#choice.options(i,rej)==0 and rej['charmed-in-area']>0 and select(2,choice.decide(i))=='no-option')
    i=enemies(input({orders={ruthless=true},spells={row('TESTRUTH',blast,3)}}),{enemy(11,{x=120,y=100})})
    rej={}
    assert(#choice.options(i,rej)==0 and rej['caster-in-area']>0 and select(2,choice.decide(i))=='no-option')
end
groups=groups+1

return groups
