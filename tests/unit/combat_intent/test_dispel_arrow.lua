-- Runs with the encounter suite under both Lua 5.1 and LuaJIT.
local arrow=require('adapters.eeex.dispel_arrow')
local choices=require('adapters.eeex.choice')
local mind=require('combat-intent.mind')
local runtime=require('adapters.eeex.runtime')

local function res(value) return {get=function() return value end} end
local function fx(op,source,flags,timing,p1,p2)
    return {m_effectId=op,m_sourceRes=res(source or ''),m_res=res(''),m_flags=flags or 1,
        m_durationType=timing or 4096,m_duration=900,m_effectAmount=p1 or 0,m_dWFlags=p2 or 0}
end

local applied,errors={},{}
local g={
    EngineGlobals={g_pBaldurChitin={m_pObjectGame={m_worldTime={m_gameTime=100}}}},
    EEex_Utility_IterateCPtrList=function(list,visit) for _,e in ipairs(list) do visit(e) end end,
    EEex_Resource_LoadIDS=function(file) return file end,
    EEex_Resource_IterateUnpackedIDSEntries=function(file,visit)
        if file=='SPLSTATE' then visit(722,'722 CBM_DISPEL_SCREEN','CBM_DISPEL_SCREEN') end
    end,
    EEex_Sprite_GetSpellState=function(sprite,id) return id==722 and sprite.screen end,
    EEex_GameObject_ApplyEffect=function(sprite,args)
        assert(sprite.m_id==21)
        applied[#applied+1]=args
    end,
    print=function(msg) errors[#errors+1]=msg end,
}
local function target(effects,equipped)
    return {m_id=21,m_timedEffectList=effects,m_equipedEffectList=equipped or {}}
end
local function hit(sprite,source)
    applied={}
    local count=#errors
    local effect={m_sourceId=7,m_done=0}
    g.BGSEARW(effect,sprite)
    g.BGSEARW(effect,sprite)
    assert(#errors==count,errors[#errors])
    assert(effect.m_done==1 and #applied==(source and 1 or 0),source or 'no removal')
    if source then
        local a=applied[1]
        assert(a.effectID==321 and a.res==source and a.durationType==1 and a.targetType==2 and
            a.sourceID==7 and a.sourceTarget==21 and a.m_flags==2,a.res)
    end
end

-- Install on the runtime's global table and never take over another handler.
pcall(runtime.install,g,{director=false})
assert(type(g.BGSEARW)=='function')
local custom={BGSEARW=function() return 17 end}
arrow.install(custom)
assert(custom.BGSEARW()==17)
local list={fx(98,'REGEN'),fx(44,'MIGHT',1,4096,2),fx(16,'SPEED',0),
    fx(20,'INVIS',0),fx(65,'BLUR',0),fx(159,'IMAGES',0),fx(30,'ELEMENT',1,4096,50),
    fx(142,'SPWI418'),fx(83,'MISSILE'),fx(0,'spwi414',1,4096,1),fx(218,'SKIN',0),fx(120,'PFMW',0)}
while #list>0 do
    hit(target(list),list[#list].m_sourceRes:get():upper())
    table.remove(list)
end
for _,op in ipairs({314,119,129,130,131,163}) do hit(target({fx(op,'BUFF')}),'BUFF') end
hit(target({fx(37,'SAVES',1,4096,3)}),'SAVES')
hit(target({fx(142,'SKIN'),fx(218,'SKIN'),fx(218,'SKIN'),fx(16,'SPEED')}),'SKIN')
-- Spell barriers, penalties, delayed, expired, equipped and permanent effects are not targets.
local expired,ended=fx(120,'EXPIRED'),fx(120,'DONE')
expired.m_duration=100
ended.m_done=1
local ignored={expired,ended,fx(16,'LATER',1,6),fx(218,'INNATE',1,9),fx(120,'ALWAYS',1,1),
    fx(16,'GEAR',1,2),fx(98,'FIXED',0),fx(40,'SLOW'),fx(44,'WEAK',1,4096,-5),
    fx(37,'MALISON',1,4096,-4),fx(74,'BLIND'),fx(102,'GLOBE'),fx(200,'TURN'),
    fx(201,'DEFLECT'),fx(259,'TRAP'),fx(101,'SPWI406',1,4096,0,12),fx(142,'ICON')}
hit(target(ignored,{fx(120,'EQUIPPED')}))
ignored[#ignored+1]=fx(16,'HASTE')
hit(target(ignored),'HASTE')
hit(target({fx(218,'MIXED'),fx(40,'MIXED'),fx(98,'GOOD')}),'GOOD')
for _,secondary in ipairs({1,10,11}) do
    local barrier=fx(101,'CUSTOM',1,4096,0,12)
    barrier.m_secondaryType=secondary
    hit(target({barrier,fx(16,'GOOD')}),'GOOD')
end
hit(target({fx(218,'MIXED'),fx(142,'MIXED',1,9)}))
hit(target({fx(218,'MIXED')},{fx(120,'MIXED')}))
hit(target({fx(218,'SKINS'),fx(101,'SCREEN',1,4096,0,58)}),'SCREEN')
hit(target({fx(218,'SKINS'),fx(328,'BARRIER',0,4096,1,722)}),'BARRIER')
hit(target({fx(218,'SKINS'),fx(101,'IMMUNE',1,9,0,58)}))
hit(target({fx(218,'SKINS')},{fx(101,'IMMUNE',1,2,0,58)}))
hit(target({fx(101,'SCREEN',1,4096,0,58),fx(218,'SKINS')},{fx(101,'IMMUNE',1,2,0,58)}))
do
    local chosen,prio,blocked=arrow.outermost({
        {opcode=218,source='SKINS',timed=true},
        {opcode=101,p2=58,source='IMMUNE',equipped=true},
    })
    assert(chosen==nil and prio==nil and blocked==true)
end
local screened=target({fx(218,'SKINS')})
screened.screen=true
hit(screened)
local first,second=fx(119),fx(16)
local anonymous=target({first,second})
hit(anonymous)
assert(first.m_duration==100 and second.m_duration==900 and anonymous.m_newEffect==1)

-- Repeated native visits within a tick count as one impact. The address may be reused later.
g.EEex_UDToPtr=function() return 42 end
local clock=g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime
local layered=target({fx(218,'SKIN'),fx(16,'HASTE')})
applied={}
g.BGSEARW({m_sourceId=7},layered)
table.remove(layered.m_timedEffectList,1)
g.BGSEARW({m_sourceId=7},layered)
assert(#applied==1 and applied[1].res=='SKIN')
clock.m_gameTime=101
g.BGSEARW({m_sourceId=7},layered)
assert(#applied==2 and applied[2].res=='HASTE')
clock.m_gameTime=100
g.EEex_UDToPtr=nil

-- A late-loading Magic gets the live effect, target and operations, once per impact.
local delegated=0
g.CBMDispel={runArrow=function(effect,sprite,ops)
    assert(effect.m_sourceId==7 and sprite==anonymous and ops.getWorldTime()==100)
    assert(#ops.getTimedEffects(sprite)==2 and type(ops.removeResource)=='function')
    delegated=delegated+1
    return 'magic'
end}
local trigger={m_sourceId=7}
assert(g.BGSEARW({},trigger,anonymous)=='magic')
g.BGSEARW({},trigger,anonymous)
hit(anonymous)
assert(delegated==2)
g.CBMDispel=nil

local function bow(ammo,slot,damage)
    return {item='BOW01',ammo=ammo,slot=slot,abilityNum=0,damage=damage or 4,damageType=4,apr=2,thac0=9,
        ranged=true,range=400,flags=ammo=='AROW07' and 0x6c or 0,enchantment=0,projectile=289}
end
local function enemy(id,extra)
    local e={id=id,x=220,y=100,hp=60,maxHp=60,state=0,ac=5,protections={},resist={},gender=1}
    for k,v in pairs(extra or {}) do e[k]=v end
    return e
end
local plain,dispelling=bow('AROW01',11),bow('AROW07',12)
local function input(hand,others,enemies)
    return {tick=100,family='fighter',frame={self={id=1,x=100,y=100,hp=60,maxHp=60,ac=4,state=0,
        weapon=hand,arsenal=others,guard={}},enemies=enemies,allies={}},
        mind=mind.forFamily(mind.new(),'fighter'),plan={},memory={},spells={},items={}}
end
local caster=input(plain,{},{}).frame.self
local function value(extra,arm) return choices.arrowValue(caster,enemy(2,extra),arm or dispelling) end
assert(value({})==0 and value({mirror=1},plain)==0)
for _,info in ipairs({{skins=1},{stoneskins=2},{mirror=1},{state=0x8000},{state=0x20000000},
    {state=0x40000000},{normalMissiles=true,skins=1},{wards={{dispellable=true,roles={buff={}}}}},
    {wards={{dispellable=true,roles={protection={}}}}}}) do assert(value(info)>0) end
for _,info in ipairs({{hp=0},{state=0x40},{state=0x10},{state=0x400000},{sanctuary=1},{x=700},
    {reflects=true},{protections={{opcode=120,p2=1}}},{protections={{opcode=83,p2=288}}},
    {protections={{opcode=197,p2=288}}},{protections={{opcode=101,p2=58}}},
    {wards={{opcode=101,p2=58}}},{dispelScreen=true},{arrowRank=false}}) do
    info.skins=2
    assert(value(info)==0)
end
assert(value({wards={{dispellable=true,roles={debuff={}}}}})==0)
assert(value({wards={{dispellable=true,equipped=true,roles={buff={}}}}})==0)
assert(value({wards={{dispellable=false,roles={protection={}}}}})==0)
caster.seeInvisible=true
assert(value({state=0x10})>0 and value({state=0x400000})>0)
local mundane=bow('AROW07',13)
mundane.flags=0
assert(value({normalMissiles=true,mirror=1},mundane)==0)

-- Real policy choices, including switching away from a selected dispelling stack.
local bare=enemy(2)
local protected=enemy(3,{skins=3})
local summoned=enemy(4,{gender=6,mirror=3})
local function decide(hand,others,enemies)
    local i=input(hand,others,enemies)
    local d=choices.quiverDecision(i)
    assert(i.frame.self.weapon==hand and i.frame.self.arsenal==others)
    return d
end
local d=decide(plain,{dispelling},{bare})
assert(d.kind=='weapon' and not d.slot and d.target==2)
d=decide(dispelling,{plain,bow('AROW08',14,8)},{bare})
assert(d.kind=='weapon' and d.slot==14 and d.abilityNum==0 and d.ammo=='AROW08')
assert(choices.response(d):find('SelectWeaponAbility(14,0)',1,true))
assert(decide(dispelling,{},{bare}).kind=='wait')
assert(decide(plain,{},{bare}).kind=='weapon')
d=decide(plain,{dispelling},{bare,summoned,protected})
assert(d.slot==12 and d.ammo=='AROW07' and d.target==3 and d.hits[1]==3 and d.expected[3]~=nil)
assert(choices.response(d):find('SelectWeaponAbility(12,0)',1,true))
d=decide(plain,{dispelling},{summoned,enemy(3,{state=0x8000})})
assert(d.target==3 and d.ammo=='AROW07')
assert(decide(plain,{dispelling},{summoned}).target==4)
assert(decide(dispelling,{},{protected}).ammo=='AROW07')
assert(decide(dispelling,{plain},{enemy(3,{skins=1,protections={{opcode=120,p2=1}}})}).slot==11)
assert(decide(bow('AROW01',11,35),{dispelling},{bare,protected}).ammo~='AROW07')
local launcher=bow('AROW07',35)
launcher.quiver=13
assert(decide(launcher,{plain},{protected}).slot==13)
local forced=input(plain,{dispelling},{bare,protected})
forced.ordered={always=true,ids={[2]=true},bonus=1}
assert(choices.quiverDecision(forced).target==2)
assert(decide(plain,{dispelling},{enemy(6,{state=0x8000}),protected}).target==3)
assert(decide(plain,{dispelling},{enemy(6,{arrowRank=false,skins=3})}).ammo~='AROW07')
assert(decide(plain,{dispelling},{enemy(6,{arrowRank=2})}).ammo=='AROW07')

-- Exercise the actual adapter re-check between the gate's claim and execution.
local foe=target({fx(218,'SKINS')})
foe.m_typeAI={m_EnemyAlly=2,m_Gender=1}
foe.m_curAction={m_actionID=0}
foe.m_pos={x=220,y=100}
foe.m_baseStats={m_hitPoints=60}
local pack={[13]={cResRef=res('AROW07')}}
local archer={m_id=1,m_pos={x=100,y=100},m_equipment={m_items={get=function(_,slot) return pack[slot] end}}}
local aux={}
g.EEex_GameObject_Get=function(id) if id==21 then return foe end end
g.EEex_GameObject_IsSprite=function(o) return o==foe end
g.EEex_Sprite_GetStat=function() return 0 end
g.EEex_Sprite_GetState=function() return 0 end
g.EEex_Sprite_GetCastTimer=function() return -1 end
g.EEex_Sprite_GetLocalInt=function() return 0 end
g.EEex_Sprite_SetLocalInt=function() end
g.EEex_GetUDAux=function() return aux end
local api=choices.new(g,{reader={get=function() end},seed=7})
api:attach({now=function() return 100 end})
local queued={own=true,kind='weapon',spell='BOW01',target=21,slot=13,abilityNum=0,ammo='AROW07',arrow=launcher}
assert(api:prepare(archer,queued)==true,api:inspect().lastError)
assert(aux.EEex_Target.BGSE==21)
foe.m_timedEffectList={}
assert(api:prepare(archer,queued)=='skipped')
foe.m_timedEffectList={fx(218,'SKINS'),fx(120,'PFMW',0,4096,0,1)}
assert(api:prepare(archer,queued)=='skipped')
foe.m_timedEffectList={fx(218,'SKINS')}
pack[13]=nil
assert(api:prepare(archer,queued)=='skipped')
assert(api:inspect().counts.errors==0)
return true
