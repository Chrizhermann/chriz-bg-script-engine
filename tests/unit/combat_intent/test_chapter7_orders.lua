-- Chapter 7. Exercise the actual perception, prebuff and decision paths on plain fixtures.
local adapter=require('adapters.eeex.choice')
local sense=require('adapters.eeex.sense')
local choice=require('combat-intent.choice')
local contingency=require('combat-intent.contingency')
local mind=require('combat-intent.mind')
local orders=require('combat-intent.orders')
local prebuff=require('combat-intent.prebuff')
local spells=require('combat-intent.spells')
local talk=require('combat-intent.talk')
local targeting=require('combat-intent.targeting')
local o=require('combat-intent.encounters').orders()

local function str(value) return {get=function() return value end} end
local function sprite(id,ea,res)
    return {m_id=id,m_pos={x=id*30,y=100},m_resref=str(res),m_typeAI={m_EnemyAlly=ea},
        m_baseStats={m_hitPoints=42},m_curAction={m_actionID=0},m_timedEffectList={},m_equipedEffectList={}}
end
local belt,liia=sprite(2,29,'belt'),sprite(3,29,'Liia')
local g={EEex_Sprite_GetStat=function() return 0 end,EEex_Sprite_GetState=function() return 0 end,
    EEex_GameObject_IsSprite=function() return true end,EEex_Utility_IterateCPtrList=function() end,
    EEex_Sprite_ForAllOfTypeStringInRange=function(_,_,_,visit)
        visit(belt);visit(liia);visit(sprite(4,2,'HERO'));visit(sprite(5,128,'NOBLE'))
    end}
local palace=sense.frame(g,sprite(1,255,'DW#HDP7'),0,true,sense.memory(g))
assert(#palace.enemies==3 and palace.enemies[1].resref=='BELT' and palace.enemies[2].resref=='LIIA')
for _,base in ipairs({'DW#HDP7','GDOPP7'}) do
    for _,suffix in ipairs({'','1','2'}) do
        local i={frame=palace,orders=o[base..suffix]}
        assert(not i.orders.always and table.concat(i.orders.target,',')=='BELT,LIIA')
        assert(orders.favour(i,palace.enemies[1])==1.25 and orders.favour(i,palace.enemies[3])==1)
        i.frame={enemies={palace.enemies[2],palace.enemies[3]}}
        assert(orders.favour(i,palace.enemies[2])==1.25)
    end
    for n=3,5 do assert(not o[base..n] or not o[base..n].target) end
end

local function fx(op,fields)
    local e={opcode=op,target=2,power=0,p1=0,p2=0,timing=0,resist=1,duration=60,prob1=100,prob2=0,
        res='',dice=0,sides=0,save=0,saveBonus=0,special=0}
    for k,v in pairs(fields or {}) do e[k]=v end
    return e
end
local records={}
local function lookup(kind,key)
    if kind=='SPL' then return records[key] end
    if kind=='ITM' and key=='SCRL2G' then return records[key] end
    if kind=='PRO' then
        return {kind='PRO',type=key==1 and 2 or 3,speed=20,flags=0,extFlags=0,
            areaFlags=key==2 and 192 or key==3 and 64 or 0,trigger=30,radius=100,coneWidth=0}
    end
end
local function define(res,level,target,proj,...)
    records[res]={kind='SPL',resref=res,spellType=1,level=level,flags=0,school=0,secondary=0,casting={},
        abilities={{form=1,location=2,flags=0,minLevel=1,speed=3,range=30,target=target,
            projectile=proj,effects={...}}}}
end
local function row(res)
    local rec=records[res]
    return {resref=res,list='mage',level=rec.level,ready=1,memorized=1,usable=true,
        spell=spells.classify(rec,1,lookup,{level=13})}
end
define('SPWI305',3,4,2,fx(16),fx(221,{p1=10,p2=32,timing=1}))
define('SPWI609',6,5,1,fx(193,{target=1}))
define('SPWI302',3,4,3,fx(58,{p2=1}))
define('SPWI408',4,5,1,fx(218,{target=1,p1=6,duration=43200}))
define('SPWI611',6,5,1,fx(120,{target=1,p2=1,duration=24}))
define('SPWI224',2,4,3,fx(74))
define('SPWI215',2,4,4,fx(157))
define('SPWI211',2,1,1,fx(12,{dice=2,sides=4,p2=65536}))
define('SPWI212',2,5,1,fx(119,{target=1,p1=5}))
define('SPWI201',2,5,1,fx(65,{target=1}))
define('SPCL144',1,5,1,fx(362,{target=1}))
define('C0BER#00',1,5,1,fx(106,{target=1,p2=1}),fx(101,{target=1,p2=45}))
define('SPCL321',1,5,1,fx(101,{target=1,p2=45}))
define('SPPR406',4,5,1,fx(0,{target=1,p1=-2}))
define('SPPR108',1,4,2,fx(101,{p2=24}))
define('SPPR601',6,4,1,fx(67,{res='SERVANT'}))
define('SPWI504',5,4,1,fx(127,{target=1,p1=2,p2=1,duration=180}))
records.SCRL2G={kind='ITM',resref='SCRL2G',itemType=11,flags=0,abilities={{form=3,location=3,
    flags=0,target=4,speed=0,range=20,projectile=1,effects={fx(148,{res='SPWI504'})}}}}
local function frame(own,diff)
    return {orders=own,difficulty=diff,tick=100,family='mage',plan={},memory={},mind=mind.new(),spells={},items={},
        frame={self={id=1,ea=255,x=100,y=100,hp=50,maxHp=50,ac=4,level=13,state=0,guard={}},
            allies={{id=2,x=150,y=100,hp=90,maxHp=90,state=0,ac=2,attack={apr=3,thac0=8,damage=12,magical=true},guard={}}},
            enemies={{id=11,x=300,y=100,hp=45,maxHp=45,state=0,ac=5,mr=0,level=8,actee=2,wards={},
                protections={},saves={spell=20,death=20,breath=20,poly=20,wand=20},resist={}}}}}
end
local function ward(res)
    return {source=res,dispellable=true,level=8,timed=true,left=60,roles=row(res).spell.roles}
end
local function shaldr(diff,wardCount,state,vanished)
    local i=frame(o.SHALDR,diff)
    i.opener={steps=i.orders.opener,next=1}
    i.spells={row('SPWI305'),row('SPWI609'),row('SPWI302'),row('SPWI611')}
    i.vanished=vanished
    local e=i.frame.enemies[1]
    e.state=state or 0
    if wardCount>0 then e.wards={ward('SPWI408'),ward('SPWI408')};e.skins=5 end
    if wardCount>1 then e.wards[3]=ward('SPWI611') end
    if state then i.frame.self.seeInvisible=true end
    adapter.encounterInput(i)
    return i
end
assert(o.RAHVIN.leader and o.SHALDR.deputy and o.WUDEI.deputy)
assert(o.SHALDR.prepSkip[1]=='SPWI305' and not o.SHALDR.talkPrep)
for diff=1,5 do
    for _,wards in ipairs({0,1,2}) do
        local input=shaldr(diff,wards)
        local pre=prebuff.select({orders=o.SHALDR,spells=input.spells,difficulty=diff})
        for _,b in ipairs(pre) do assert(b.resref~='SPWI305' and b.resref~='SPWI611') end
        local d=choice.decide(input)
        local counter=diff>=4 and wards==2
        assert(d.resref==(counter and 'SPWI302' or 'SPWI305'),diff..'/'..wards..' '..d.resref)
        assert(d.openerStep==(counter and 1 or 2) and adapter.response(d):match('^SpellPointRES'))
        if counter then
            input.opener.next=2
            assert(choice.decide(input).resref=='SPWI305')
        end
    end
    for _,state in ipairs({targeting.STATE.invisible,targeting.STATE.improvedInvisible}) do
        local i=shaldr(diff,2,state)
        local d=choice.decide(i)
        if diff>=4 then
            assert(adapter.response(d)=='SpellRES("SPWI609",Myself)' and d.openerStep==1)
            i.opener.next=2
            assert(choice.decide(i).resref=='SPWI305')
        else assert(d.resref=='SPWI305') end
    end
    assert(choice.decide(shaldr(diff,0,nil,true)).resref==(diff>=4 and 'SPWI609' or 'SPWI305'))
    for _,case in ipairs({{'SHALDR',13,'SPWI224,SPWI211'},{'SEMAJ',12,'SPWI215,SPWI224'},{'GALDOR',11,'SPWI212,SPWI201'}}) do
        local name,lv,subs=unpack(case)
        local built=contingency.build({level=lv,orders=o[name],difficulty=diff,lookup=lookup,
            spells={row('SPWI408'),row('SPWI611')}})
        assert(#built.sequencers==1 and built.sequencers[1].resref=='BGSE#MS')
        assert(table.concat(built.sequencers[1].subs,',')==subs)
        local c=built.contingency
        if name=='GALDOR' or diff<4 then assert(not c)
        else
            assert(c.spells[1].resref=='SPWI408' and c.condition==(name=='SEMAJ' and diff==4 and 'hp50' or 'ward-broken'))
            assert(contingency.shouldTrigger(c,{alive=true,enemiesSeen=1,hpPct=50})==(c.condition=='hp50'))
            assert(contingency.shouldTrigger(c,{alive=true,enemiesSeen=1,wardBroken=true})==(c.condition=='ward-broken'))
        end
    end
end
local interrupted=shaldr(5,0)
interrupted.frame.self.aura=3
assert(choice.decide(interrupted).kind=='wait')
interrupted.frame.self.aura=0
interrupted.spells[1].usable=false
assert(choice.decide(interrupted).resref~='SPWI305')

local function counts(name,res,expected)
    assert(table.concat(o[name].stacks[res])==expected,name..' '..res)
end
counts('RAHVIN','AROW07','00112')
counts('CARSTO','AROW06','00022')
for res,expected in pairs({POTN14='00235',POTN41='00112',POTN45='00111',POTN34='00111',POTN35='00011',POTN52='22345'}) do
    counts('SAREVO',res,expected)
end
for _,name in ipairs({'GALDOR','DW#DIARM'}) do counts(name,'AROW07','00122') end
for _,name in ipairs({'GALDOR','SEMAJ','DW#DIARM'}) do counts(name,'POTN11','00011') end
for _,name in ipairs({'TAZOK2','DW#DIARM'}) do counts(name,'POTN14','00122') end
counts('GALDOR','POTN34','00011')
counts('SEMAJ','SCRL2G','00011')
counts('SEMAJ','SCRL5I','00001')
assert(o.SAREVO.leader and o.SAREVO.wit=='mastermind' and o.SAREVO.witFrom==5)
for diff=1,2 do
    local wit,from=orders.witAt(o.SAREVO,diff)
    assert(wit=='mastermind' and from==5)
end
for diff=3,5 do
    local wit,from=orders.witAt(o.SAREVO,diff)
    assert(mind.wit({level=15,int=14,wis=12,witOverride=wit,witFrom=from,difficulty=diff}).step==
        (diff==5 and 'mastermind' or 'clever'))
end
assert(o.SAREVO.opener[1]=='POTN14' and o.SAREVO.openerFrom==3)
assert(o.GALDOR.deputy and o.GALDOR.contingency==false and o.GALDOR.openerFrom==3)
assert(table.concat(o.GALDOR.opener[1],',')=='SPWI305,SPWI302,SPWI508')
assert(o.SEMAJ.deputy and o.SEMAJ.scrolls and o.SEMAJ.scrollsFrom==4 and o.SEMAJ.openerFrom==4)
assert(o.SEMAJ.opener[1]=='BGSE#MS' and table.concat(o.SEMAJ.opener[2],',')=='SPWI624,SPWI504,SPWI423')
assert(o.TAZOK2.openerFrom==4 and o.TAZOK2.opener[1]=='POTN14' and table.concat(o.TAZOK2.opener[2],',')=='C0BER#00,SPCL321')

local function item(res)
    return {resref=res,itemType=9,abilities={{uses=1,effect={target='self',roles={}}}}}
end
local boss=frame(o.SAREVO,5)
boss.items={item('POTN14'),item('POTN35'),item('POTN34')}
boss.opener={steps=o.SAREVO.opener,next=1}
assert(adapter.response(choice.decide(boss))=='UseItem("POTN14",Myself)')
boss.opener=nil
boss.frame.self.state=targeting.STATE.hasted
assert(choice.decide(boss).kind=='wait')
boss.frame.enemies[1].action=31
assert(choice.decide(boss).resref=='POTN35')
boss.frame.self.guard.sources={POTN35=true}
assert(choice.decide(boss).kind=='wait')
boss.frame.self.guard.sources={}
boss.items[2].abilities[1].uses=0
assert(choice.decide(boss).resref=='POTN34')
boss.frame.self.state=0
assert(choice.decide(boss).resref=='POTN14')
boss.items[1].abilities[1].uses=0
assert(choice.decide(boss).resref=='POTN34')
local blocked=frame(o.SAREVO,5)
blocked.items={item('POTN14'),item('POTN45')}
blocked.frame.self.guard.roles={protection={immuneBy={opcodes={[16]=true}}}}
assert(#orders.beltItems(blocked)==0 and choice.decide(blocked).kind=='wait')
blocked.frame.self.guard={sources={POTN45=true}}
assert(#orders.beltItems(blocked)==0 and choice.decide(blocked).kind=='wait')
blocked.frame.self.guard={}
blocked.frame.self.rooted=true
assert(#orders.beltItems(blocked)==2)

assert(o.HASEO.openerFrom==4 and table.concat(o.HASEO.opener,',')=='POTN09,SPCL144')
for diff=3,5 do
    local i=frame(o.HASEO,diff)
    i.spells={row('SPCL144')}
    i.items={item('POTN09')}
    i.opener={steps=o.HASEO.opener,next=diff>=4 and 1 or 2}
    adapter.encounterInput(i)
    if diff>=4 then assert(choice.decide(i).resref=='POTN09');i.opener.next=2 end
    assert(choice.decide(i).kind=='wait')
    i.spells={row('SPCL144')}
    i.frame.enemies[1].x=160
    adapter.encounterInput(i)
    assert(adapter.response(choice.decide(i))=='SpellRES("SPCL144",Myself)')
end
do
    local direct=frame(o.HASEO,4)
    direct.spells={row('SPCL144')}
    direct.opener={steps={'SPCL144'},next=1}
    assert(orders.openerStep(direct,{})==nil)
    direct.frame.enemies[1].x=160
    local meleeStep=orders.openerStep(direct,{})
    assert(meleeStep and meleeStep.option.resref=='SPCL144' and meleeStep.step==1)
end

for _,bad in ipairs({0,6,2.5,'3',false}) do
    assert(not orders.check({contingencyFrom=bad}))
    assert(not orders.check({prebuff={{cast='SPPR601',spend='SPPR601',from=bad}}}))
    assert(not orders.check({opener={{reveal='SPWI609',dispel='SPWI302',from=bad}}}))
end
assert(not orders.check({contingency={spell='SPWI408',insaneCondition='bad'}}))
assert(not orders.check({battleBelt='yes'}) and not orders.check({meleeAbility='bad name'}))
for diff=1,5 do
    local available={}
    for _,e in ipairs(o.WUDEI.prebuff) do
        if talk.available(e,diff) then
            assert(e.cast==e.spend)
            available[#available+1]=e.cast
        end
    end
    assert(table.concat(available,',')==(diff==5 and 'SPPR406,SPPR108,SPPR601' or diff==4 and 'SPPR406,SPPR108' or ''))
end
local held={talkPrep={{cast='SPWI305',spend='SPWI305',from=5}}}
assert(#prebuff.select({orders=held,spells={row('SPWI305')},difficulty=4})==1)
assert(#prebuff.select({orders=held,spells={row('SPWI305')},difficulty=5})==0)

-- Run the adapter's real opener selection and slot spending with a synthetic spellbook.
local function encounter(name,diff,book,clue,quick,alone)
    local caster,foe=sprite(1,255,name),sprite(2,2,'HERO')
    caster.m_scriptName=str(name)
    caster.m_pArea={m_resref=str('BG0123'),m_lVertSortBack={}}
    caster.m_equipment={m_selectedWeapon=10,m_selectedWeaponAbility=0,m_items={get=function(_,slot)
        if slot==15 then return quick end
    end}}
    caster.m_typeAI.m_Class=name=='WUDEI' and 3 or name=='SHALDR' and 1 or 2
    local slots,buttons={},{}
    for _,r in ipairs(book) do
        slots[r]={m_spellId=str(r),m_flags=1}
        buttons[#buttons+1]={m_count=1,m_bDisabled=0,m_abilityId={m_res=str(r)}}
    end
    local function list(prefix)
        return {getReference=function(_,n)
            local result={}
            for r,slot in pairs(slots) do
                if (r:sub(1,4)==prefix or (prefix=='SPCL' and r=='C0BER#00')) and records[r].level==n+1 then
                    result[#result+1]=slot
                end
            end
            return result
        end}
    end
    caster.m_memorizedSpellsMage,caster.m_memorizedSpellsPriest,caster.m_memorizedSpellsInnate=list('SPWI'),list('SPPR'),list('SPCL')
    function caster:GetQuickButtons(kind) if kind==2 then return buttons end end
    local fired,actors={}, {caster,foe}
    local world={
        EngineGlobals={g_pBaldurChitin={m_pObjectGame={m_options={m_nDifficultyLevel=diff}}}},
        EEex_GameObject_Get=function(id) return actors[id] end,
        EEex_GameObject_IsSprite=function(s) return s~=nil end,
        EEex_Sprite_GetStat=function(_,n) return n==1 and 42 or n==34 and 12 or 0 end,
        EEex_Sprite_GetState=function() return 0 end,
        EEex_Sprite_GetCastTimer=function() return -1 end,
        EEex_Sprite_GetLocalInt=function() return 0 end,
        EEex_Sprite_SetLocalInt=function() end,
        EEex_GetUDAux=function() return {} end,
        EEex_Utility_IterateCPtrList=function(t,visit) for _,v in ipairs(t) do if visit(v) then break end end end,
        EEex_Utility_FreeCPtrList=function() end,
        EEex_Sprite_ForAllOfTypeStringInRange=function(_,_,_,visit) if not alone then visit(foe) end end,
        EEex_Area_ForAllOfTypeStringInRange=function(_,_,_,_,_,visit) visit(caster) end,
        EEex_GameObject_ApplyEffect=function(_,args) fired[#fired+1]=args.res end,
        EEex_Resource_Load2DA=function(n) return n end,
        EEex_Resource_Get2DADimensions=function() return 1,0 end,
        EEex_Resource_GetAt2DALabels=function() return 0 end,
        EEex_Resource_Find2DARowLabel=function() return -1 end,
    }
    local director=clue and {clues=function() return {clue} end,plan=function() return {} end,
        release=function() end,away=function() return {} end,group=function() return {} end} or nil
    local api=adapter.new(world,{orders=o,reader={lookup=lookup,get=lookup},seed=7,wit=false,prebuffs=true,director=director})
    api:attach({now=function() return 100 end})
    local function nextRound(family)
        local d=api:decide({id=1},family)
        assert(d and api:inspect().counts.errors==0,api:inspect().lastError or 'no claim for '..name)
        return d
    end
    return nextRound,slots,fired,api
end
for diff=1,5 do
    local decide,slots,fired=encounter('WUDEI',diff,{'SPPR406','SPPR108','SPPR601'})
    decide('priest')
    decide('priest')
    assert(table.concat(fired,',')==(diff==5 and 'SPPR406,SPPR108,SPPR601' or diff==4 and 'SPPR406,SPPR108' or ''))
    for r,slot in pairs(slots) do
        assert(slot.m_flags==(diff>=(r=='SPPR601' and 5 or 4) and 0 or 1))
    end
end
for _,case in ipairs({{'HASEO','SPCL144'},{'TAZOK2','C0BER#00'},{'TAZOK2','SPCL321'}}) do
    local decide=encounter(case[1],3,{case[2]})
    assert(decide('fighter').spell==case[2])
end
for diff=3,5 do
    for uses=0,1 do
        local decide=encounter('SEMAJ',diff,{},nil,{cResRef=str('SCRL2G'),m_useCount1=uses})
        local d=decide('mage')
        if diff>=4 and uses==1 then
            assert(d.kind=='summon' and d.use and d.response=='UseItemPoint("SCRL2G",[60.100],0)')
        else assert(not d.use) end
    end
end
local alone=encounter('SHALDR',4,{'SPWI305','SPWI609'},{id=2,x=100,y=120,tick=90},nil,true)
local detection=alone('mage')
-- The ordinary search can also pick True Seeing. This cast must advance the opener to Haste.
assert(detection.response=='SpellRES("SPWI609",Myself)' and detection.openerStep==1)
for _,age in ipairs({0,30,31}) do
    local decide,slots,fired,api=encounter('SHALDR',5,{'SPWI305','SPWI609'},{id=3,x=100,y=120,tick=100-age})
    assert(api:talkHold(1) and not api:talkHold(1))
    local d=decide('mage')
    assert(table.concat(fired,',')=='SPWI408' and slots.SPWI305.m_flags==1 and slots.SPWI609.m_flags==1)
    assert(d.spell==(age>30 and 'SPWI305' or 'SPWI609'))
end
return true
