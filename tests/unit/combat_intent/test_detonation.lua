-- The Undercity archers choose the stack and the aim together.
local choices=require('adapters.eeex.choice')
local mind=require('combat-intent.mind')
local function bow(ammo,slot,damage,fire)
    local strike=fire and {roles={damage={types={fire=fire},who={target=true}}}} or nil
    return {item='BOW01',ammo=ammo,slot=slot,quiver=slot,abilityNum=0,damage=damage,damageType=4,
        apr=2,thac0=10,ranged=true,range=500,flags=4,enchantment=0,projectile=3,strike=strike}
end
local function actor(id,x)
    return {id=id,x=x,y=100,hp=60,maxHp=60,ac=5,state=0,protections={},resist={},guard={},arrowRank=false}
end
local function input(hand,rest,enemies,allies)
    local me=actor(1,100)
    me.weapon,me.arsenal=hand,rest
    return {tick=100,family='fighter',frame={self=me,allies=allies or {},enemies=enemies},
        mind=mind.forFamily(mind.new(),'fighter'),plan={},memory={},spells={},items={}}
end
local dispel,blast,plain=bow('AROW07',11,4),bow('AROW06',12,4,21),bow('AROW10',13,6)
local a,b,ally=actor(2,400),actor(3,450),actor(4,140)
local i=input(blast,{plain,dispel},{a},{ally})
local function decide()
    local d=choices.quiverDecision(i)
    assert(d and i.frame.self.weapon==blast and i.frame.self.arsenal[1]==plain)
    return d
end
-- One ally touching the blast stops the shot. A dead or fire-immune ally is safe.
local d=decide()
assert(d.ammo=='AROW10' and d.slot==13 and d.abilityNum==0 and d.arrow==plain)
assert(choices.response(d)=='SelectWeaponAbility(13,0)\nAttackOneRound(EEex_Target("BGSE"))')
ally.resist.fire=99
assert(decide().ammo=='AROW10')
ally.resist.fire=100
assert(decide().ammo=='AROW06')
ally.resist.fire,ally.hp=0,0
assert(decide().ammo=='AROW06')
ally.hp,ally.state=60,0x40
assert(decide().ammo=='AROW06')
ally.state,ally.x=0,139
assert(decide().ammo=='AROW06')
-- Even a fire-immune shooter keeps clear. Only explicit ruthless orders override safety.
i.frame.self.resist.fire=100
a.x,ally.x=360,99
assert(decide().ammo=='AROW10')
i.orders={ruthless=true}
assert(decide().ammo=='AROW06')
a.x=400
ally.x=399
assert(decide().ammo=='AROW06')
i.orders=nil
assert(choices.quiverDecision(input(blast,{dispel},{a},{ally})).kind=='wait')
assert(choices.quiverDecision(input(plain,{blast},{a},{ally})).slot==nil)
for _,name in ipairs({'AROW11','AROW08','AROW09','AROW05'}) do
    local fallback=bow(name,14,5)
    d=choices.quiverDecision(input(blast,{fallback},{a},{ally}))
    assert(d.ammo==name and d.slot==14)
end

-- A modest fire rider loses to ordinary arrows on one target. Given a cluster,
-- count its actual damage only, scaled by the hit chance and fire resistance.
local small=bow('AROW06',14,4,3)
local modest=bow('AROW08',11,6.5)
local j=input(modest,{small},{a})
assert(choices.quiverDecision(j).slot==nil)
j.frame.enemies={a,b}
d=choices.quiverDecision(j)
assert(d.ammo=='AROW06' and d.slot==14 and #d.hits==2 and d.hits[1]==d.target)
assert(math.abs(d.expected[d.hits[2]]-3*0.8)<1e-8)
local full=d.score
b.resist.fire=50
j.ordered={ids={[2]=true},always=true,bonus=0}
d=choices.quiverDecision(j)
assert(d.target==2 and d.score<full and math.abs(d.expected[3]-1.5*0.8)<1e-8)
b.resist.fire=100
assert(choices.quiverDecision(j).slot==nil)
b.resist.fire,b.x=0,661
assert(choices.quiverDecision(j).slot==nil)
b.x,b.state=660,0x10
assert(choices.quiverDecision(j).slot==nil)
b.state=0
assert(choices.quiverDecision(j).ammo=='AROW06')
-- A fallback sword is for close combat. An archer with only Detonation
-- left can still shoot a clear cluster instead of running across the hall.
local sword={item='SW1H01',slot=36,abilityNum=0,damage=5,damageType=3,thac0=10,apr=2}
assert(choices.quiverDecision(input(blast,{sword},{a,b})).ammo=='AROW06')
-- A snapshot with an unclassified item can use the base fire payload,
-- but a classified non-fire effect must never be copied to bystanders.
local bare=bow('AROW06',14,4)
assert(choices.quiverDecision(input(modest,{bare},{a,b})).ammo=='AROW06')
bare.strike={roles={}}
assert(choices.quiverDecision(input(modest,{bare},{a,b})).slot==nil)
-- With two possible aims, shoot away from the ally. A fixed unsafe aim
-- requires a different stack. Once clear, a visible ward comes first.
j.frame.allies={ally}
ally.x,b.x=300,590
j.ordered=nil
d=choices.quiverDecision(j)
assert(d.target==3 and d.ammo=='AROW06')
j.ordered={ids={[2]=true},always=true,bonus=0}
assert(choices.quiverDecision(j).slot==nil)
b.x=450
a.arrowRank=2
local k=input(plain,{dispel,blast},{a,b})
assert(choices.quiverDecision(k).ammo=='AROW07')
a.arrowRank=false
assert(choices.quiverDecision(k).ammo=='AROW06')

-- Exercise the full adapter with a launcher in hand, including the second
-- look between choosing the shot and queueing it, and the multi-attack hold.
local function ref(s) return {get=function() return s end} end
local empty={getReference=function() return {} end}
local function sprite(id,x,ea)
    return {m_id=id,m_pos={x=x,y=100},m_typeAI={m_EnemyAlly=ea,m_Class=2},m_curAction={m_actionID=0},
        m_timedEffectList={},m_equipedEffectList={},m_resref=ref('CARSTO'),m_scriptName=ref('carsto'),
        m_baseStats={m_hitPoints=60},m_memorizedSpellsMage=empty,m_memorizedSpellsPriest=empty,
        m_memorizedSpellsInnate=empty,GetQuickButtons=function() end,stats={[1]=60,[7]=10,[8]=2}}
end
local actors={sprite(1,100,255),sprite(2,400,2),sprite(3,410,2),sprite(4,370,255)}
local shooter,friend=actors[1],actors[4]
local items={[35]={cResRef=ref('BOW01')},[11]={cResRef=ref('AROW08')},[14]={cResRef=ref('AROW06')}}
shooter.m_equipment={m_selectedWeapon=14,m_selectedWeaponAbility=0,m_items={get=function(_,n) return items[n] end}}
local function weapon(name,bowItem,bonus,effects)
    return {kind='ITM',resref=name,itemType=bowItem and 15 or 5,flags=4,enchantment=0,
        abilities={{location=1,attackType=bowItem and 4 or 2,launcher=bowItem and 0 or 1,range=40,thac0=0,
            dice=bowItem and 0 or 1,sides=6,damageBonus=bonus,damageType=4,projectile=3,target=1,effects=effects or {}}}}
end
local records={BOW01=weapon('BOW01',true,0),AROW08=weapon('AROW08',false,2),
    AROW06=weapon('AROW06',false,0,{{opcode=12,target=2,power=0,p1=0,p2=524288,timing=1,resist=1,
        duration=0,prob1=100,prob2=0,res='',dice=6,sides=6,save=16777217,saveBonus=0,special=256}})}
local tick,aux=100,{}
local g={
    EEex_GameObject_Get=function(id) return actors[id] end,
    EEex_GameObject_IsSprite=function(o) return o~=nil end,
    EEex_Sprite_GetStat=function(s,n) return s.stats[n] or 0 end,
    EEex_Sprite_GetState=function() return 0 end,
    EEex_Sprite_GetCastTimer=function() return -1 end,
    EEex_Sprite_GetLocalInt=function() return 0 end,
    EEex_Sprite_SetLocalInt=function() end,
    EEex_GetUDAux=function() return aux end,
    EEex_Utility_IterateCPtrList=function(list,visit) for _,v in ipairs(list) do visit(v) end end,
    EEex_Sprite_ForAllOfTypeStringInRange=function(_,_,_,visit) for _,s in ipairs(actors) do visit(s) end end,
    EEex_Resource_Load2DA=function(name) return name end,
    EEex_Resource_Get2DADimensions=function() return 1,0 end,
    EEex_Resource_GetAt2DALabels=function() return 0 end,
    EEex_Resource_Find2DARowLabel=function() return -1 end,
}
local reader={get=function(kind,name) if kind=='ITM' then return records[name] end end}
local api=choices.new(g,{reader=reader,seed=7,wit=false})
api:attach({now=function() return tick end})
local function current()
    local shot=api:decide({id=1},'fighter')
    assert(shot,api:inspect().lastError)
    assert(api:inspect().counts.errors==0 and api:inspect().counts.weaponFailures==0,api:inspect().lastError)
    return shot
end
assert(current().ammo=='AROW08')
friend.stats[14]=100
-- A second ally stands outside the shooter's line of sight, beyond the target.
local distant=sprite(7,610,255)
actors[7]=distant
shooter.m_pArea={m_resref=ref('BG0123'),m_lVertSort={7}}
assert(current().ammo=='AROW08')
distant.m_pos.x=700
d=current()
assert(d.ammo=='AROW06' and d.slot==14 and d.arrow.quiver==14 and not d.arrow.strike and #d.hits==2)
assert(d.response=='SelectWeaponAbility(14,0)\nAttackOneRound(EEex_Target("BGSE"))')
distant.m_pos.x=610
assert(api:prepare(shooter,d)=='skipped')
distant.stats[14]=100
friend.stats[14]=99
assert(api:prepare(shooter,d)=='skipped')
friend.m_pos.x=130
assert(api:prepare(shooter,d)==true and aux.EEex_Target.BGSE==d.target)
tick=tick+1
assert(current().hold)
friend.m_pos.x=370
tick=tick+1
d=current()
assert(d.ammo=='AROW08' and d.slot==11 and api:prepare(shooter,d)==true)
items[11]=nil
tick=tick+1
assert(current().idle)
assert(api:inspect().counts.errors==0)
return true
