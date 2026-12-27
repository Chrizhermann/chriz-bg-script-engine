-- BOSS-04 adapter boundaries. Use classified casts and ordinary decisions, including their
-- targeting, rather than substituting a decision for the item or the ally buff.
local orders=require('combat-intent.orders')
local encounters=require('combat-intent.encounters')
local adapter=require('adapters.eeex.choice')
local runtime=require('adapters.eeex.runtime')
local choice=require('combat-intent.choice')
local mind=require('combat-intent.mind')
local spells=require('combat-intent.spells')
local contingency=require('combat-intent.contingency')
local prebuff=require('combat-intent.prebuff')

for _,valid in ipairs({{caution=0.1,scrolls=false,scrollsFrom=1},{caution=5,scrollsFrom=5},
    {allySpells={'abc','C0AS#P1'},sequencerFrom=1},{stacks={AROW07={0,0,0,1,2},POTN08={1,1,1,2,3}}}}) do
    assert(orders.check(valid))
end
for field,bad in pairs({allySpells={false,{},'SPWI613',{'BAD NAME'},{'123456789'},{'A',[3]='B'},{'A',foo='X'}},
    caution={0.09,5.1,'1',0/0},scrolls={'true',1},scrollsFrom={0,6,3.5,'4'},sequencerFrom={0,6,3.5,'4'},
    stacks={true,{}, {A={1,2,3,4}},{A={1,2,3,4,5,6}},{A={1,2,3,4,-1}},{A={1,2,3,4,1.5}},
        {A={1,2,3,4,65536}},{['BAD ITEM']={1,2,3,4,5}}}}) do
    for _,value in ipairs(bad) do
        local ok,why=orders.check({[field]=value})
        assert(not ok and why==field,field)
    end
end

local o=encounters.orders()
local shared=mind.new({allySpells={OTHER=true},caution=0.5})
local function frame(own,level)
    local i={tick=100,family='mage',difficulty=level,orders=own,mind=shared,plan={},memory={},items={},spells={}}
    i.frame={self={id=1,x=100,y=100,hp=40,maxHp=40,state=0,ac=8,guard={}},allies={},
        enemies={{id=11,x=200,y=100,hp=30,maxHp=30,state=0,ac=5,mr=0,held=0,sanctuary=0,resist={},
            protections={},saves={spell=20,death=20,breath=20,poly=20,wand=20},level=8}}}
    return i
end
local i=frame({caution=1.8,allySpells={'spwi613','abc'}},4)
adapter.encounterInput(i)
assert(i.mind~=shared and i.mind.allySpells~=shared.allySpells and i.mind.caution==1.8)
assert(i.mind.allySpells.OTHER and i.mind.allySpells.SPWI613 and i.mind.allySpells.ABC)
assert(not shared.allySpells.SPWI613 and not shared.allySpells.ABC and shared.caution==0.5)
local cautious=frame(o.CYTHAN,4)
adapter.encounterInput(cautious)
assert(cautious.mind.caution==1.8 and cautious.mind.allySpells==shared.allySpells)

local function fx(op,fields)
    local e={opcode=op,target=2,power=0,p1=0,p2=0,timing=0,resist=1,duration=0,prob1=100,prob2=0,
        res='',dice=0,sides=0,save=0,saveBonus=0,special=0}
    for k,v in pairs(fields) do e[k]=v end
    return e
end
local records={}
local function spell(name,target,projectile,effect)
    local r={kind='SPL',resref=name,spellType=1,level=2,flags=0,school=0,secondary=0,casting={},
        abilities={{form=1,location=2,flags=0,minLevel=1,speed=1,range=30,target=target,
            projectile=projectile,effects={effect}}}}
    records[name]=r
    return r
end
local function lookup(kind,key)
    if kind=='SPL' then return records[key] end
    if kind=='PRO' and (key==98 or key==99) then
        return {kind='PRO',type=3,speed=20,flags=0,extFlags=0,areaFlags=key==98 and 192 or 64,
            trigger=30,radius=60,coneWidth=0}
    end
end
local haste=spell('SPWI613',1,1,fx(16,{p2=1,duration=90}))
local k=frame(o.KRYSTI,3)
k.frame.allies={{id=2,resref='SLYTHE',x=140,y=100,hp=71,maxHp=71,state=0,ac=2,
    attack={apr=2,thac0=8,damage=12},guard={},protections={}}}
k.frame.enemies[1].actee=2
k.spells={{resref='SPWI613',level=6,ready=1,memorized=1,usable=true,list='mage',
    spell=spells.classify(haste,1,lookup,{level=13})}}
k.opener={steps=k.orders.opener,next=1}
adapter.encounterInput(k)
local buff=choice.decide(k)
assert(buff and buff.target==2 and buff.resref=='SPWI613' and buff.openerStep==1)
assert(adapter.response(buff)=='SpellRES("SPWI613",EEex_Target("'..adapter.targetName..'"))')
assert(k.mind.caution==shared.caution and not shared.allySpells.SPWI613)

-- EET can deliver Haste at a point, clearing the existing speed effects in the same cast.
for res,own in pairs({SPWI305=o.PRAT,SPWI613=o.KRYSTI}) do
    local area=spell(res,4,98,fx(16,{duration=60}))
    area.abilities[1].effects[2]=fx(221,{p1=10,p2=32,timing=1})
    local cached=spells.classify(area,1,lookup,{level=13})
    local a=frame(own,4)
    a.frame.allies=k.frame.allies
    a.frame.enemies[1].actee=2
    a.spells={{resref=res,level=3,ready=1,memorized=1,usable=true,list='mage',spell=cached}}
    assert(#prebuff.select({spells=a.spells,orders=own,difficulty=4})==0)
    assert(#prebuff.select({spells=a.spells,difficulty=4})==1)
    a.opener={steps={{'OTHER'}},next=1}
    adapter.encounterInput(a)
    assert(a.spells[1].spell==cached)
    a.opener.steps=own.opener
    adapter.encounterInput(a)
    local cast=choice.decide(a)
    assert(cast and cast.resref==res and cast.point and cast.openerStep==1)
    assert(cached.roles.removal.secondaries[32]==10 and a.spells[1].spell.roles~=cached.roles)
end

-- The actual item ability casts a child spell via opcode 146 or 148. Scribing is never an attack.
local function scroll(target)
    local area=target~=1
    spell('TESTCAST',target,area and 99 or 1,fx(12,{dice=8,sides=6,p2=8*65536}))
    local rec={kind='ITM',resref='SCRLTEST',itemType=11,flags=0,abilities={{form=3,location=3,flags=0,
        target=target,speed=0,range=30,projectile=1,effects={fx(target==4 and 148 or 146,{res='TESTCAST',p1=8})}}}}
    return {resref='SCRLTEST',itemType=11,abilities={{uses=1,effect=spells.classify(rec,1,lookup,{level=1})}}}
end
local function evaluate(own,level,target,uses)
    local input=frame(own,level)
    local it=scroll(target)
    it.abilities[1].uses=uses or 1
    input.items={it,{resref='NOTE',itemType=11,abilities={{effect={roles={}},uses=1}}},
        {resref='WAND',itemType=35,abilities=it.abilities}}
    adapter.encounterInput(input)
    assert(input.items[2].itemType==11 and input.items[3].itemType==35)
    return choice.decide(input),it
end
for _,own in ipairs({{}, {scrolls=false,scrollsFrom=3}, {scrollsFrom=1}}) do
    local _,it=evaluate(own,5,1)
    assert(it.itemType==11)
end
for _,level in ipairs({1,2,3}) do
    local _,it=evaluate({scrolls=true},level,1)
    assert(it.itemType==11)
end
local _,late=evaluate({scrolls=true,scrollsFrom=5},4,1)
assert(late.itemType==11)
local targeted=evaluate({scrolls=true,scrollsFrom=3},3,1)
assert(targeted and targeted.use and targeted.target==11)
assert(adapter.response(targeted)=='UseItem("SCRLTEST",EEex_Target("'..adapter.targetName..'"))')
local ground=evaluate(o.SAKUL,4,4)
assert(ground and ground.use and ground.point and not ground.target)
assert(adapter.response(ground)==('UseItemPoint("SCRLTEST",[%d.%d],0)'):format(ground.point.x,ground.point.y))
local empty=evaluate(o.PRAT,5,1,0)
assert(not empty or not empty.use)
assert(adapter.response({resref='SCRLTEST',self=true,use=true})=='UseItem("SCRLTEST",Myself)')

-- A gated Spell Sequencer does not suppress the Minor Sequencer or emergency contingency.
for _,res in ipairs({'SPWI215','SPWI224','SPWI312','SPWI412'}) do spell(res,4,99,fx(175,{duration=30})) end
spell('SPWI611',5,1,fx(120,{target=1,p2=1,duration=24}))
for diff=1,5 do
    local out=contingency.build({orders=o.KRYSTI,level=13,difficulty=diff,lookup=lookup})
    assert(out.contingency.condition=='emergency' and out.contingency.spells[1].resref=='SPWI611')
    assert(#out.sequencers==(diff>=4 and 2 or 1) and out.sequencers[1].tier=='minor')
    if diff>=4 then
        assert(out.sequencers[2].tier=='sequencer')
        assert(table.concat(out.sequencers[2].subs,',')=='SPWI312,SPWI224,SPWI412')
    end
end

-- Saved locals belong to a particular sprite. A reload or a slider change cannot replenish it.
local settings={}
local function item(name,n)
    return {cResRef={get=function() return name end},m_useCount1=n,m_useCount2=7,m_flags=1}
end
local function owner(name)
    local slots={[11]=item('arow07',8),[12]=item('AROW04',20),[33]=item('POTN08',3)}
    slots.get=function(self,slot) return self[slot] end
    return {m_id=45,m_resref={get=function() return name end},m_equipment={m_items=slots},locals={}},slots
end
local g={BGSE_HOOKED={},EngineGlobals={g_pBaldurChitin={m_pObjectGame={m_options=settings}}},
    EEex_Sprite_GetLocalInt=function(s,key) return s.locals[key] or 0 end,
    EEex_Sprite_SetLocalInt=function(s,key,n) s.locals[key]=n end,
    EEex_GameObject_ApplyEffect=function(s,e)
        local pack=e.res=='POTN08'
        assert(e.durationType==1 and e.sourceID==s.m_id and e.effectID==(pack and 123 or 112))
        assert(pack or (e.res=='AROW07' and e.effectAmount==3))
        s.m_equipment.m_items[pack and 33 or 11]=nil
    end}
local function install() return runtime.install(g,{director=false,choice=false,ui=false,arena=false,respawn=false,firstContact=false}) end
local root=install()
local s,slots=owner('tam')
settings.m_nDifficultyLevel=4
root.setEnabled(false)
assert(not g.BGSE_ScaleItems(s) and slots[11].m_useCount1==8 and not next(s.locals))
root.setEnabled(true)
assert(not g.BGSE_ScaleItems(owner('BOR')))
assert(not g.BGSE_ScaleItems(owner('SAKUL')))
for _,invalid in ipairs({0,6}) do
    settings.m_nDifficultyLevel=invalid
    assert(not g.BGSE_ScaleItems(s) and slots[11].m_useCount1==8 and not next(s.locals))
end
for diff=1,5 do
    s,slots=owner('tam\0')
    settings.m_nDifficultyLevel=diff
    assert(g.BGSE_ScaleItems(s) and s.locals.BGSE_STACKS==1)
    assert(slots[12].m_useCount1==20 and slots[33].m_useCount1==3)
    if diff<=3 then assert(slots[11]==nil)
    else
        assert(slots[11].m_useCount1==diff-3 and slots[11].m_flags==1 and slots[11].m_useCount2==7)
        slots[11].m_useCount1=0
    end
    settings.m_nDifficultyLevel=5
    install()
    assert(not g.BGSE_ScaleItems(s) and (not slots[11] or slots[11].m_useCount1==0))
end
encounters.ORDERS.TESTPACK={stacks={POTN08={0,0,0,1,2},AROW07={1,1,2,3,4}}}
s,slots=owner('TESTPACK')
settings.m_nDifficultyLevel=3
assert(g.BGSE_ScaleItems(s) and not slots[33] and slots[11].m_useCount1==2)
encounters.ORDERS.TESTPACK=nil
return true
