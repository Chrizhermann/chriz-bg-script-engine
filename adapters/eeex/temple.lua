-- The Temple of Bhaal runs on the room's script pass, independently of combat decisions.
-- Only the broken bonds and game-clock deadlines live in LOCALS. Reacquire every sprite.
local sense=require('adapters.eeex.sense')
local M={}
local champions={'GALDOR','DIARMI','SEMAJ','TAZOK'}
local ticks=sense.ticksPerSecond
local function broken(mask,index) return math.floor(mask/2^(index-1))%2==1 end

function M.canExecute(difficulty,boss,ally)
    if difficulty<3 or not ally or ally.distance>300 or ally.hp<=0 then return false end
    if boss.hp*100<boss.maxHp*65 then return true end
    return difficulty>=4 and ally.hp*2<=ally.maxHp and ally.skins==0 and not ally.ward
end

-- Pure transition on a fresh plain snapshot. Absence is not death (the two
-- reinforcements do not exist yet, and a living champion can be in Maze).
function M.step(state,f)
    local out={}
    local mask=state.mask or 0
    if state.mask==nil then out.initial=true end
    local living,last=4,nil
    for i,name in ipairs(champions) do
        if broken(mask,i) then living=living-1 end
    end
    for i,name in ipairs(champions) do
        if not broken(mask,i) then
            if (i>2 or f.backup) and f.dead[name] then
                mask=mask+2^(i-1)
                living=living-1
                out[#out+1]={name=name,bonds=living,aspect=f.difficulty>=3 and 4-living or nil}
            else
                last=name
            end
        end
    end
    state.mask=mask
    if not f.active or not f.backup then return out end

    local survivor=living==1 and f.allies[last] or nil
    if living~=1 or f.difficulty<3 then
        state.windup=nil
    elseif state.windup then
        -- Once committed, even a blocked path cannot buy another round.
        local elapsed=f.now-state.windup
        if survivor and (elapsed>=4*ticks or (elapsed>=2*ticks and survivor.distance<=96)) then
            out.strike=last
            state.windup=nil
        end
    elseif M.canExecute(f.difficulty,f.boss,survivor) then
        state.windup=f.now
        out.rush=last
    end

    if broken(mask,1) and broken(mask,3) then
        if state.scent and f.now>=state.scent then
            state.scent=nil
            state.cooldown=f.now+18*ticks
            out.reveal=true
        elseif not state.scent and f.now>=(state.cooldown or 0) and (f.hidden or f.unseenHit) then
            state.scent=f.now+9*ticks
        end
    end
    return out
end

local function nameOf(field) return field:get():match('^[^%z]*'):upper() end
local function distance(a,b)
    local dx,dy=a.m_pos.x-b.m_pos.x,(a.m_pos.y-b.m_pos.y)*4/3
    return math.sqrt(dx*dx+dy*dy)
end
local function protected(g,sprite,op,mode)
    local found=false
    for _,list in ipairs({sprite.m_timedEffectList,sprite.m_equipedEffectList}) do
        g.EEex_Utility_IterateCPtrList(list,function(e)
            if (e.m_done or 0)==0 and e.m_effectId==op and (mode==nil or e.m_dWFlags==mode) then
                found=true
                return true
            end
        end)
        if found then break end
    end
    return found
end
local function cast(g,source,target,res)
    g.EEex_GameObject_ApplyEffect(target,{effectID=146,dwFlags=1,targetType=2,durationType=1,
        sourceID=source.m_id,sourceTarget=target.m_id,res=res,noSave=1,immediateResolve=1,
        sourceX=source.m_pos.x,sourceY=source.m_pos.y,targetX=target.m_pos.x,targetY=target.m_pos.y})
end
local function bark(g,s,ref)
    g.EEex_Sprite_DisplayTextRef(s,ref,{overHead=true})
end
local function inventory(g,area,on)
    local named,enemies,seen={},{},{}
    for _,key in ipairs(sense.areaLists) do
        local list=area[key]
        if list then
            g.EEex_Utility_IterateCPtrList(list,function(id)
                if seen[id] then return end
                seen[id]=true
                local s=g.EEex_GameObject_Get(id)
                if not g.EEex_GameObject_IsSprite(s,true) then return end
                local name=nameOf(s.m_scriptName)
                local alive=g.EEex_GameObject_IsSprite(s,false)
                if alive and s.m_active==0 then return end
                if name=='SAREVOK' or name=='GALDOR' or name=='DIARMI' or name=='SEMAJ' or name=='TAZOK' then
                    if alive or not named[name] then named[name]=s end
                    if alive and on then g.BGSE_ScaleItems(s) end
                elseif alive and sense.side(s.m_typeAI.m_EnemyAlly)=='good' then
                    enemies[#enemies+1]=s
                end
            end)
        end
    end
    return named,enemies
end

local function snapshot(g,boss,named,enemies)
    local game=g.EngineGlobals.g_pBaldurChitin.m_pObjectGame
    local frame={now=game.m_worldTime.m_gameTime,difficulty=game.m_options.m_nDifficultyLevel,
        active=g.EEex_GameState_GetGlobalInt('DMWWSAREVOKFIGHT')>0,
        backup=g.EEex_Sprite_GetLocalInt(boss,'BACKUP')==1,
        unseenHit=g.EEex_Sprite_GetLocalInt(boss,'BGSE_UNSEEN')==1,
        boss={hp=boss.m_baseStats.m_hitPoints,maxHp=g.EEex_Sprite_GetStat(boss,1)},dead={},allies={}}
    for _,name in ipairs(champions) do
        local s=named[name]
        if s and g.EEex_GameObject_IsSprite(s,false) then
            frame.allies[name]={hp=s.m_baseStats.m_hitPoints,maxHp=g.EEex_Sprite_GetStat(s,1),
                distance=distance(boss,s),skins=g.EEex_Sprite_GetStat(s,sense.combat.stoneskins),
                ward=protected(g,s,120)}
        else
            frame.dead[name]=s~=nil or g.EEex_GameState_GetGlobalInt('SPRITE_IS_DEAD'..name)>0
        end
    end
    for _,s in ipairs(enemies) do
        if distance(boss,s)<=450 and g.EEex_BAnd(g.EEex_Sprite_GetState(s),sense.unseen)~=0 then
            frame.hidden=true
            break
        end
    end
    return frame
end

local function perform(g,boss,named,enemies,events,surge,chosen,execute,yield,wait,scent)
    if events.initial then cast(g,boss,boss,'BGSESRB4') end
    for _,event in ipairs(events) do
        local fallen=named[event.name]
        if fallen then
            cast(g,boss,fallen,'BGSEBLOD')
            if surge and g.EEex_GameObject_AttachVisualEffect then
                g.EEex_GameObject_AttachVisualEffect(boss,'SPUNHOLY',
                    {startX=fallen.m_pos.x,startY=fallen.m_pos.y,speed=24})
            end
        end
        cast(g,boss,boss,'BGSESRB'..event.bonds)
        if event.aspect==2 then
            -- Immunity to panic must also protect against the THAC0 penalty.
            for _,s in ipairs(enemies) do
                if distance(boss,s)<=220 and not protected(g,s,101,24) then cast(g,boss,s,'BGSESRA2') end
            end
        elseif event.aspect then
            cast(g,boss,boss,'BGSESRA'..event.aspect)
            if event.aspect==4 then bark(g,boss,chosen) end
        end
    end
    if events.rush then
        local ally=named[events.rush]
        bark(g,boss,execute)
        bark(g,ally,(events.rush=='SEMAJ' or events.rush=='TAZOK') and yield or wait)
        ally:virtual_ClearActions(false)
        boss:virtual_ClearActions(false)
        g.EEex_Action_QueueResponseStringOnAIBase(
            'SetInterrupt(FALSE)\nFaceObject("Sarevok")\nWait(4)\nSetInterrupt(TRUE)',ally)
        g.EEex_Action_QueueResponseStringOnAIBase('MoveToObjectNoInterrupt("'..events.rush..'")',boss)
    elseif events.strike then
        local ally=named[events.strike]
        boss:virtual_ClearActions(false)
        g.EEex_Action_QueueResponseStringOnAIBase('FaceObject("'..events.strike..'")\nSetSequence(SEQ_ATTACK)',boss)
        cast(g,boss,ally,'BGSEEXEC')
        -- Only an observed death breaks a bond. A resisted or delayed strike can retry.
    end
    if events.reveal then
        bark(g,boss,scent)
        for _,s in ipairs(enemies) do
            if distance(boss,s)<=450 then cast(g,boss,s,'BGSESNIF') end
        end
    end
end

local function run(g,on,four,surge,...)
    local area=g.EEex_Area_GetVisible()
    if not area then return end
    local key=nameOf(area.m_resref)
    if key~='BG0125' and key~='AR0125' then return end
    local named,enemies=inventory(g,area,on)
    local boss=named.SAREVOK
    if not four or not boss or not g.EEex_GameObject_IsSprite(boss,false) then return end
    local function get(key)
        local n=g.EEex_Sprite_GetLocalInt(boss,'BGSE_'..key)
        if n>0 then return n-1 end
    end
    local function put(key,value)
        if get(key)~=value then g.EEex_Sprite_SetLocalInt(boss,'BGSE_'..key,value and value+1 or 0) end
    end
    local state={mask=get('BONDS'),windup=get('WINDUP'),scent=get('SCENT'),cooldown=get('COOLDOWN')}
    local paused=get('PAUSED')
    local earned=get('ASPECTS') or 0
    if not on then
        -- Switching the engine off must never strand a minimum-HP effect.
        if state.mask~=nil and not paused then
            for _,res in ipairs({'BGSESRB1','BGSESRB2','BGSESRB3','BGSESRB4','BGSESRA1',
                                  'BGSESRA3','BGSESRA4','BGSEPER1','BGSEPER4'}) do
                g.EEex_GameObject_ApplyEffect(boss,{effectID=321,res=res,durationType=1,sourceID=boss.m_id})
            end
            put('PAUSED',1);put('WINDUP',nil);put('SCENT',nil);put('UNSEEN',nil)
        end
        return
    end
    if paused then
        local living=4
        for i=1,4 do if broken(state.mask,i) then living=living-1 end end
        if living>0 then cast(g,boss,boss,'BGSESRB'..living) end
        for index,res in pairs({[1]='BGSEPER1',[3]='BGSESRA3',[4]='BGSEPER4'}) do
            if broken(earned,index) then cast(g,boss,boss,res) end
        end
        put('PAUSED',nil)
    end
    local f=snapshot(g,boss,named,enemies)
    local events=M.step(state,f)
    perform(g,boss,named,enemies,events,surge,...)
    -- A normal death can resolve synchronously. Drop the floor in the same pass
    -- in that case. Deferred deaths are observed by the next room snapshot.
    if events.strike and not g.EEex_GameObject_IsSprite(named[events.strike],false) then
        f.dead[events.strike]=true
        local final=M.step(state,f)
        perform(g,boss,named,enemies,final,surge,...)
        events[#events+1]=final[1]
    end
    for _,event in ipairs(events) do
        if event.aspect then earned=earned+2^(event.aspect-1) end
    end
    put('ASPECTS',earned)
    put('BONDS',state.mask);put('WINDUP',state.windup);put('SCENT',state.scent);put('COOLDOWN',state.cooldown)
    if f.unseenHit then put('UNSEEN',nil) end
end

function M.install(g,gate)
    g.BGSE_Temple=function(...)
        local ok,err=pcall(run,g,gate:on(),...)
        if not ok then (g.print or print)('[BGSE] Temple: '..tostring(err)) end
    end
end
return M
