-- Live-room decisions use world ticks, never accumulated callback counts.
local temple=require('adapters.eeex.temple')
local names={'GALDOR','DIARMI','SEMAJ','TAZOK'}
local function room(diff)
    return {difficulty=diff,active=true,backup=true,now=0,dead={},allies={},
        boss={hp=65,maxHp=100}}
end
local function survivor()
    return {hp=50,maxHp=100,skins=0,ward=false,distance=300}
end
for diff=1,5 do
    local f,s=room(diff),{}
    f.backup=false
    f.dead.GALDOR=true
    f.dead.DIARMI=true
    local first=temple.step(s,f)
    assert(first.initial and #first==0 and s.mask==0)
    assert(not temple.step(s,f).initial)
    f.dead={};f.backup=true
    for i,name in ipairs(names) do
        f.dead[name]=true
        local out=temple.step(s,f)
        assert(#out==1 and out[1].bonds==4-i and out[1].name==name)
        assert(out[1].aspect==(diff>=3 and i or nil))
        assert(#temple.step(s,f)==0)
    end
    assert(s.mask==15)
end
local function lastStanding(diff,name)
    local f,s=room(diff),{}
    for _,key in ipairs(names) do f.dead[key]=key~=name end
    f.allies[name]=survivor()
    return f,s
end
for _,name in ipairs(names) do
    local f,s=lastStanding(4,name)
    local a=f.allies[name]
    a.skins=1
    local burst=temple.step(s,f)
    assert(#burst==3 and burst[1].bonds==3 and burst[2].bonds==2 and burst[3].bonds==1 and not burst.rush)
    a.skins=0;a.ward=true
    assert(not temple.step(s,f).rush)
    a.ward=false;a.hp=51
    assert(not temple.step(s,f).rush)
    a.hp=50;a.distance=301
    assert(not temple.step(s,f).rush)
    a.distance=300;f.active=false
    assert(not temple.step(s,f).rush)
    f.active=true;f.backup=false
    assert(not temple.step(s,f).rush)
    f.backup=true
    assert(temple.step(s,f).rush==name)
    f.now=29;a.distance=96
    local early=temple.step(s,f)
    assert(not early.strike and not early.rush)
    f.now=30
    assert(temple.step(s,f).strike==name)
    f.dead[name]=true
    local last=temple.step(s,f)
    assert(last[1].bonds==0 and last[1].aspect==4 and not last.strike)
end
for diff=1,5 do
    local f,s=lastStanding(diff,'TAZOK')
    f.allies.TAZOK.ward=true
    assert(not temple.step(s,f).rush)
    f.boss.hp=64
    assert(temple.step(s,f).rush==(diff>=3 and 'TAZOK' or nil))
    f.now=59
    assert(not temple.step(s,f).strike)
    f.now=60
    assert(temple.step(s,f).strike==(diff>=3 and 'TAZOK' or nil))
end
assert(not temple.canExecute(2,{hp=10,maxHp=100},survivor()))
assert(temple.canExecute(3,{hp=10,maxHp=100},survivor()))
local f,s=lastStanding(5,'SEMAJ')
assert(temple.step(s,f).rush)
f.dead.SEMAJ=true
f.now=61
assert(not temple.step(s,f).strike and not s.windup)
f,s=room(4),{}
f.hidden=true;f.dead.GALDOR=true
temple.step(s,f)
assert(not s.scent)
f.dead.SEMAJ=true;f.backup=false
temple.step(s,f)
assert(not s.scent)
f.backup=true;f.active=false
temple.step(s,f)
assert(not s.scent)
f.active=true;f.now=15
temple.step(s,f)
assert(s.scent==150)
f.hidden=false;f.now=149
assert(not temple.step(s,f).reveal)
f.now=150
assert(temple.step(s,f).reveal and s.cooldown==420)
f.unseenHit=true;f.now=419
assert(not temple.step(s,f).reveal and not s.scent)
f.now=420
assert(not temple.step(s,f).reveal and s.scent==555)
f.now=555
assert(temple.step(s,f).reveal)

-- Exercise the installed callback, scripted death without a body, both actor lists,
-- fear immunity, reinforcements, save/load and a body-blocked execution.
local function ref(text) return {get=function() return text end} end
-- Exercise the installed entry points with the engine's quiver, quick and pack
-- slot numbers. The maximum stacks live on the CRE until the first room pass.
do
    local settings={}
    local env={BGSE_HOOKED={},EngineGlobals={g_pBaldurChitin={m_pObjectGame={m_options=settings}}},
        EEex_Sprite_GetLocalInt=function(s,k) return s.vars[k] or 0 end,
        EEex_Sprite_SetLocalInt=function(s,k,v) s.vars[k]=v end,
        EEex_GameObject_ApplyEffect=function(s,e)
            local slots=s.m_equipment.m_items
            for index=11,33 do
                local it=slots[index]
                if it and it.cResRef:get()==e.res then
                    assert(e.effectID==(index>=18 and 123 or 112) and e.durationType==1)
                    slots[index]=nil
                    return
                end
            end
            error('unknown removal')
        end,print=error}
    require('adapters.eeex.runtime').install(env,{director=false,choice=false,ui=false,arena=false,
        respawn=false,firstContact=false})
    assert(type(env.BGSE_Temple)=='function')
    local stacks={
        RAHVIN={[11]={'AROW07','00112'}},CARSTO={[14]={'AROW06','00022'}},
        SAREVO={[15]={'POTN14','00235'},[16]={'POTN41','00112'},[17]={'POTN52','22345'},
            [31]={'POTN45','00111'},[32]={'POTN34','00111'},[33]={'POTN35','00011'}},
        SEMAJ={[15]={'SCRL2G','00011'},[16]={'SCRL5I','00001'},[32]={'POTN11','00011'}},
        GALDOR={[11]={'AROW07','00122'},[31]={'POTN11','00011'},[32]={'POTN34','00011'}},
        TAZOK2={[16]={'POTN14','00122'}},
        ['DW#DIARM']={[11]={'AROW07','00122'},[30]={'POTN14','00122'},[32]={'POTN11','00011'}}}
    for name,slots in pairs(stacks) do
        for diff=1,5 do
            settings.m_nDifficultyLevel=diff
            local items={get=function(self,slot) return self[slot] end}
            local s={m_id=1,vars={},m_resref=ref(name:lower()),m_equipment={m_items=items}}
            for index,row in pairs(slots) do items[index]={cResRef=ref(row[1]),m_useCount1=9} end
            assert(env.BGSE_ScaleItems(s))
            for index,row in pairs(slots) do
                local count=tonumber(row[2]:sub(diff,diff))
                if count==0 then assert(not items[index])
                else assert(items[index].m_useCount1==count);items[index].m_useCount1=count-1 end
            end
            settings.m_nDifficultyLevel=5
            assert(not env.BGSE_ScaleItems(s))
            for index,row in pairs(slots) do
                local count=tonumber(row[2]:sub(diff,diff))
                assert((items[index] and items[index].m_useCount1 or -1)==count-1)
            end
        end
    end
end
local area={m_resref=ref('BG0125'),m_lVertSort={},m_lVertSortBack={}}
local game={m_worldTime={m_gameTime=0},m_options={m_nDifficultyLevel=5}}
local actors,globals={},{}
local function spawn(name,x,ea)
    local id=#actors+1
    local a={m_id=id,m_scriptName=ref(name),m_pos={x=x,y=0},m_typeAI={m_EnemyAlly=ea or 255},
        m_baseStats={m_hitPoints=100},m_timedEffectList={},m_equipedEffectList={},vars={},fx={},lines={},actions={}}
    function a:virtual_ClearActions(flag) assert(flag==false);self.actions={} end
    actors[id]=a
    area.m_lVertSort[#area.m_lVertSort+1]=id
    return a
end
local boss=spawn('Sarevok',0)
local taz=spawn('Tazok',300)
local sem=spawn('Semaj',100)
local near=spawn('PC',220,2)
local warded=spawn('PC',30,2)
warded.m_equipedEffectList[1]={m_effectId=101,m_dWFlags=24}
local far=spawn('PC',450,2)
local outside=spawn('PC',451,2)
local friend=spawn('guard',20)
local on=true
local gate={on=function() return on end}
local g={EngineGlobals={g_pBaldurChitin={m_pObjectGame=game}},
    EEex_Area_GetVisible=function() return area end,
    EEex_Utility_IterateCPtrList=function(list,fn) for _,x in ipairs(list) do if fn(x) then break end end end,
    EEex_GameObject_Get=function(id) return actors[id] end,
    EEex_GameObject_IsSprite=function(a,dead) return a~=nil and (dead or not a.dead) end,
    EEex_Sprite_GetState=function(a) return a.state or 0 end,
    EEex_BAnd=function(state,mask) assert(mask==0x400010);return state end,
    EEex_GameState_GetGlobalInt=function(key) return globals[key] or 0 end,
    EEex_Sprite_GetLocalInt=function(a,key) return a.vars[key] or 0 end,
    EEex_Sprite_SetLocalInt=function(a,key,n) a.vars[key]=n end,
    EEex_Sprite_GetStat=function(a,key) assert(key==1 or key==88);return key==1 and 100 or 0 end,
    EEex_Sprite_DisplayTextRef=function(a,line,opt) assert(opt.overHead);a.lines[#a.lines+1]=line end,
    EEex_GameObject_ApplyEffect=function(a,e)
        assert(e.sourceID==boss.m_id)
        if e.effectID==146 then assert(e.sourceTarget==a.m_id and e.dwFlags==1 and e.noSave==1)
        else assert(e.effectID==321) end
        if e.res=='BGSEEXEC' and a.instantDeath then a.dead=true end
        a.fx[#a.fx+1]=e.res
    end,
    EEex_Action_QueueResponseStringOnAIBase=function(line,a) a.actions[#a.actions+1]=line end,
    BGSE_ScaleItems=function(a) a.scaled=true end,
    print=error}
temple.install(g,gate)
local function tick(n)
    game.m_worldTime.m_gameTime=n
    g.BGSE_Temple(true,false,101,102,103,104,105)
end
g.BGSE_Temple(false,false)
assert(#boss.fx==0)
tick(0)
assert(boss.scaled and sem.scaled and taz.scaled and boss.fx[1]=='BGSESRB4')
tick(1)
assert(#boss.fx==1)
globals.DMWWSAREVOKFIGHT=1
local angel=spawn('Galdor',400)
local archer=spawn('Diarmi',300)
boss.vars.BACKUP=1
tick(45)
assert(angel.scaled and archer.scaled and #boss.fx==1)
sem.dead=true
area.m_lVertSortBack={sem.m_id}
tick(46)
assert(sem.fx[1]=='BGSEBLOD' and boss.fx[2]=='BGSESRB3' and boss.fx[3]=='BGSESRA1')
angel.dead=true
outside.state=16
tick(47)
assert(boss.fx[4]=='BGSESRB2' and near.fx[1]=='BGSESRA2')
assert(#warded.fx==0 and #far.fx==0 and #friend.fx==0 and not boss.vars.BGSE_SCENT)
far.state=0x400000
tick(48)
assert(boss.vars.BGSE_SCENT==184)
actors[archer.m_id]=nil
globals.SPRITE_IS_DEADDIARMI=1
taz.m_timedEffectList[1]={m_effectId=120}
taz.m_baseStats.m_hitPoints=50
tick(49)
assert(boss.fx[5]=='BGSESRB1' and boss.fx[6]=='BGSESRA3' and #taz.lines==0)
taz.m_timedEffectList={}
tick(50)
assert(boss.lines[1]==102 and taz.lines[1]==103 and taz.actions[1]:find('FaceObject'))
assert(boss.actions[1]:find('TAZOK'))
temple.install(g,gate)
tick(109)
assert(#taz.fx==0 and #boss.lines==1)
tick(110)
assert(taz.fx[1]=='BGSEEXEC' and #boss.fx==6)
taz.dead=true
tick(111)
assert(boss.fx[7]=='BGSESRB0' and boss.fx[8]=='BGSESRA4' and boss.lines[2]==101)
tick(182)
assert(#boss.lines==2 and #boss.fx==8)
tick(183)
assert(boss.lines[3]==105 and far.fx[1]=='BGSESNIF' and #outside.fx==0 and #friend.fx==0)
on=false
tick(184)
assert(boss.vars.BGSE_BONDS==16 and boss.fx[9]=='BGSESRB1' and boss.fx[12]=='BGSESRB4')
local removed=#boss.fx
tick(185)
assert(#boss.fx==removed)
on=true
tick(186)
local passives={}
for i=removed+1,#boss.fx do passives[boss.fx[i]]=true end
assert(#boss.fx==removed+3 and passives.BGSEPER1 and passives.BGSESRA3 and passives.BGSEPER4)
assert(#boss.lines==3 and #near.fx==2)
tick(187)
assert(#boss.fx==removed+3)
-- The other execution line, an immediate death, and a reload after a mid-fight toggle.
area.m_resref=ref('AR0125')
boss.vars={BACKUP=1}
boss.fx,boss.lines={},{}
angel.dead=false
angel.m_pos.x=90
angel.m_baseStats.m_hitPoints=50
angel.instantDeath=true
tick(200)
assert(angel.lines[1]==104 and boss.vars.BGSE_BONDS==15 and boss.lines[1]==102)
on=false
tick(201)
on=true
temple.install(g,gate)
tick(202)
assert(boss.fx[16]=='BGSESRB1' and #boss.lines==2 and not angel.dead)
tick(232)
assert(angel.dead and boss.vars.BGSE_BONDS==16 and boss.lines[3]==101)
assert(boss.fx[#boss.fx-1]=='BGSESRB0' and boss.fx[#boss.fx]=='BGSESRA4')
tick(233)
assert(#boss.lines==3)
return true
