-- EEex side of Challenge Mode #15 Phase 1: Off-Screen First-Contact Survival AI.
-- Watches good-side cast starts (chorus windup) and live in-flight offensive projectiles
-- (448 px LoS sight), wakes threatened unsealed groups once (Permanent First-Contact Seal),
-- turns ambushed hooked neutrals hostile under 5 strict safety gates, and triggers honest
-- pre-impact survival reflexes via choice:firstContactWake.
local hook=require('adapters.eeex.hook')
local sense=require('adapters.eeex.sense')
local resources=require('adapters.eeex.resources')
local spells=require('combat-intent.spells')
local targeting=require('combat-intent.targeting')
local doorReader=require('adapters.eeex.doors')
local firstcontact=require('combat-intent.firstcontact')
local M={}

M.GOOD_CUTOFF=30
M.DEAD_STATE_MASK=0xFC0
M.DEFAULT_RADIUS=160
M.WATCH_SPAN=90
M.MAX_ACTIVE=64
M.CAST_ACTIONS={[31]=true,[95]=true,[113]=true,[114]=true,[181]=true,[191]=true,[192]=true,[337]=true}
M.ITEM_ACTIONS={[34]=true,[97]=true}
M.MIN_HP_OP=208

local function number(v) return type(v)=='number' and v==v and v>-math.huge and v<math.huge end
local function clean(raw)
    if type(raw)~='string' then return '' end
    return ((raw:match('^[^%z]*') or ''):gsub(' +$','')):upper()
end

local function readText(field)
    if field==nil then return '' end
    local ok,raw=pcall(function() return field:get() end)
    if not ok or type(raw)~='string' then
        ok,raw=pcall(function() return field.m_pchData:get() end)
    end
    return ok and clean(raw) or ''
end

local function iterateList(g,list,fn)
    if not list then return end
    local iter=rawget(g,'EEex_Utility_IterateCPtrList')
    if type(iter)=='function' then
        pcall(iter,list,fn)
        return
    end
    if type(list)=='table' then
        for _,v in ipairs(list) do fn(v) end
    end
end

local function currentTick(g,getRoot)
    local root=type(getRoot)=='function' and getRoot() or rawget(g,'BGSE')
    if type(root)=='table' and type(root.now)=='function' then
        local ok,t=pcall(root.now)
        if ok and number(t) then return t end
    end
    local ok,t=pcall(hook.gameTime,g)
    if ok and number(t) then return t end
    return nil
end

local function isAlive(g,sprite)
    if not sprite then return false end
    if sprite.m_active~=nil and sprite.m_active==0 then return false end
    local state
    local getState=rawget(g,'EEex_Sprite_GetState')
    if type(getState)=='function' then
        local ok,v=pcall(getState,sprite)
        if ok and number(v) then state=v end
    end
    local stats=sprite.m_baseStats
    if not number(state) then state=stats and stats.m_generalState end
    if not number(state) then return false end
    local band=rawget(g,'EEex_BAnd')
    if type(band)=='function' then
        if band(state,M.DEAD_STATE_MASK)~=0 then return false end
    elseif math.floor(state/64)%64~=0 then
        return false
    end
    local hp=stats and stats.m_hitPoints
    return number(hp) and hp>0
end

local function spriteEA(sprite)
    local okLive,ea=pcall(function() return sprite.m_liveTypeAI.m_EnemyAlly end)
    if okLive and number(ea) then return ea end
    local okType,ea2=pcall(function() return sprite.m_typeAI.m_EnemyAlly end)
    if okType and number(ea2) then return ea2 end
    return 0
end

local function inCutscene(g)
    local ok,res=pcall(function()
        local chitin=rawget(g,'EEex_EngineGlobal_CBaldurChitin')
        if not chitin and rawget(g,'EngineGlobals') then chitin=g.EngineGlobals.g_pBaldurChitin end
        local game=chitin and chitin.m_pObjectGame
        if not game then return false end
        if type(game.CutsceneModeActive)=='function' and game:CutsceneModeActive() then return true end
        if number(game.m_inCutScene) and game.m_inCutScene~=0 then return true end
        return false
    end)
    return ok and res==true
end

local function minHpOf(g,sprite)
    local okStat,val=pcall(g.EEex_Sprite_GetStat,sprite,sense.stats.minHp)
    if okStat and number(val) and val>0 then return val end
    return 0
end

local function fireFlag(spell)
    local dmg=type(spell)=='table' and type(spell.roles)=='table' and spell.roles.damage
    local types=type(dmg)=='table' and dmg.types
    return type(types)=='table' and number(types.fire) and types.fire>0 or false
end

local function radiusOf(spell)
    local a=type(spell)=='table' and spell.area
    return type(a)=='table' and number(a.radius) and a.radius or 0
end

local function currentArea(g)
    local getArea=rawget(g,'EEex_Area_GetVisible')
    if type(getArea)=='function' then
        local ok,a=pcall(getArea)
        if ok and a~=nil then return a end
    end
    local getter=rawget(g,'EEex_Sprite_GetInPortrait')
    if type(getter)=='function' then
        for i=0,5 do
            local ok,sp=pcall(getter,i)
            if ok and sp and sp.m_pArea~=nil then return sp.m_pArea end
        end
    end
    return nil
end

-- Check whether a flat segment a -> b crosses a closed door's bounding box (blocking chorus earshot).
local function segmentCrossesDoor(ax,ay,bx,by,box)
    if type(box)~='table' then return false end
    local x0,x1=math.min(tonumber(box.left) or 0,tonumber(box.right) or 0),math.max(tonumber(box.left) or 0,tonumber(box.right) or 0)
    local y0,y1=math.min(tonumber(box.top) or 0,tonumber(box.bottom) or 0),math.max(tonumber(box.top) or 0,tonumber(box.bottom) or 0)
    if x1<=x0 and y1<=y0 then return false end
    for step=1,8 do
        local t=step/9
        local x=ax+(bx-ax)*t
        local y=ay+(by-ay)*t
        if x>=x0-16 and x<=x1+16 and y>=y0-16 and y<=y1+16 then return true end
    end
    return false
end

function M.new(g,options)
    options=options or {}
    local enabled=options.enabled~=false
    local choice=options.choice
    local getRoot=options.getRoot
    local reader=options.reader or resources.new(g)
    local config=options.config
    local activeCasts,activeProjectiles,pendingWakes={},{},{}
    local spellCache,itemCache={},{}
    local watchUntilTick,lastStepTick=-1,nil
    local mutatorName='BGSE_FirstContactMutator'
    local counts={casts=0,projectiles=0,wakes=0,chorusWakes=0,projectileWakes=0,neutralsTurned=0,errors=0}
    local adapter={}

    local function classifySpell(resref,level)
        resref=clean(resref)
        if resref=='' then return nil end
        level=math.max(1,number(level) and math.floor(level) or 1)
        local key=resref..':'..level
        if spellCache[key]==nil then
            local rec=reader.get('SPL',resref)
            local idx=rec and spells.abilityForLevel(rec,level)
            spellCache[key]=idx and spells.classify(rec,idx,reader.lookup,{level=level}) or false
        end
        return spellCache[key] or nil
    end

    local function classifyItem(resref,abilityNum)
        resref=clean(resref)
        if resref=='' then return nil end
        local abIdx=math.max(1,(number(abilityNum) and abilityNum or 0)+1)
        local key=resref..':'..abIdx
        if itemCache[key]==nil then
            local rec=reader.get('ITM',resref)
            itemCache[key]=rec and type(rec.abilities)=='table' and rec.abilities[abIdx] and
                spells.classify(rec,abIdx,reader.lookup,{level=1}) or false
        end
        return itemCache[key] or nil
    end

    local function hookedFamily(sprite)
        if not sprite then return nil end
        local list=hook.stack(g,sprite)
        local hookedTable=rawget(g,'BGSE_HOOKED')
        if type(list)=='table' and type(hookedTable)=='table' then
            local ownFound=false
            for _,name in ipairs(list) do
                local f=hookedTable[name]
                if f and f~='auto' then return f end
                if f=='auto' then ownFound=true end
            end
            if ownFound then
                local okCls,cls=pcall(function() return sprite.m_typeAI.m_Class end)
                return (okCls and hook.CLASS_FAMILY[cls]) or 'monster'
            end
        end
        if type(sprite.m_hookedFamily)=='string' then return sprite.m_hookedFamily end
        return nil
    end

    local function isSealed(sprite,id)
        if choice and type(choice.hasFirstContactSeal)=='function' then
            local ok,sealed=pcall(choice.hasFirstContactSeal,choice,sprite,id)
            if ok and sealed==true then return true end
        end
        local getInt=rawget(g,'EEex_Sprite_GetLocalInt')
        if type(getInt)=='function' then
            local ok,val=pcall(getInt,sprite,'BGSE_FC')
            if ok and number(val) and val>=1 then return true end
        end
        return false
    end

    local function areaKeyOf(sprite)
        local ok,key=pcall(function() return sprite.m_pArea and readText(sprite.m_pArea.m_resref) end)
        return ok and key or ''
    end

    local function castProjectile(obj)
        local getType=rawget(g,'EEex_Projectile_GetType')
        local types=rawget(g,'EEex_Projectile_Type')
        if type(getType)=='function' and type(types)=='table' then
            local okT,pType=pcall(getType,obj)
            if not okT or pType==nil or pType==types.Unknown then return nil,false end
            local isArea=(pType==types.CProjectileArea)
            local castName=isArea and 'CProjectileArea' or 'CProjectile'
            local p=type(g.EEex_CastUD)=='function' and g.EEex_CastUD(obj,castName) or obj
            return p,isArea
        end
        if type(obj)~='table' or obj.m_pos==nil then return nil,false end
        return obj,obj.m_explosionRange~=nil
    end

    local function registerProjectile(id,obj,areaRes,tick)
        if not obj or activeProjectiles[id] then return end
        local okData,info=pcall(function()
            local p,isArea=castProjectile(obj)
            if not p then return nil end
            local reached=number(p.m_bReachedDestination) and p.m_bReachedDestination or 0
            if reached~=0 then return nil end
            local srcId=number(p.m_sourceId) and p.m_sourceId or -1
            local srcObj=srcId>=0 and g.EEex_GameObject_Get(srcId) or nil
            if not srcObj or not g.EEex_GameObject_IsSprite(srcObj,true) then return nil end
            if spriteEA(srcObj)>M.GOOD_CUTOFF then return nil end
            local resref=''
            local offensive,fire,radius=false,false,0
            local lvl=1
            iterateList(g,p.m_effectList,function(e)
                if resref=='' then resref=readText(e.m_sourceRes) end
                if number(e.m_casterLevel) and e.m_casterLevel>lvl then lvl=e.m_casterLevel end
            end)
            local spl=resref~='' and (classifySpell(resref,lvl) or classifyItem(resref,0)) or nil
            if spl then
                offensive=firstcontact.isOffensiveSpell(spl)
                fire=fireFlag(spl)
                radius=radiusOf(spl)
            else
                -- Built-in or effect-only projectile: inspect effects directly for damage/disable opcodes.
                iterateList(g,p.m_effectList,function(e)
                    local op=number(e.m_effectId) and e.m_effectId or 0
                    if op==12 or op==5 or op==24 or op==39 or op==45 or op==109 or op==128 or op==175 or op==209 then
                        offensive=true
                        if op==12 and number(e.m_dWFlags) and math.floor(e.m_dWFlags/0x80000)%2==1 then fire=true end
                    end
                end)
            end
            if not offensive then return nil end
            local expR=(isArea and number(p.m_explosionRange)) and p.m_explosionRange or 0
            if expR>radius then radius=expR end
            return {
                id=id,tick=tick,area=areaRes,offensive=true,fire=fire,radius=radius,
                targetId=number(p.m_targetId) and p.m_targetId>=0 and p.m_targetId or nil,
                origin={id=srcId,x=srcObj.m_pos.x,y=srcObj.m_pos.y},
                pos={x=p.m_pos.x,y=p.m_pos.y},
                dest=p.m_posDest and {x=p.m_posDest.x,y=p.m_posDest.y} or {x=p.m_pos.x,y=p.m_pos.y},
            }
        end)
        if okData and info then
            activeProjectiles[id]=info
            counts.projectiles=counts.projectiles+1
            if tick+M.WATCH_SPAN>watchUntilTick then watchUntilTick=tick+M.WATCH_SPAN end
        end
    end

    local function installGlobalMutator()
        local reg=rawget(g,'EEex_Projectile_RegisterGlobalMutator')
        if type(reg)~='function' or rawget(g,'_BGSE_FirstContactMutatorInstalled') then return end
        g[mutatorName]={
            projectileMutator=function(context)
                pcall(function()
                    local root=type(getRoot)=='function' and getRoot() or rawget(g,'BGSE')
                    local inst=type(root)=='table' and root.firstContact or nil
                    if type(inst)=='table' and type(inst._onProjectileMutated)=='function' then
                        inst._onProjectileMutated(context)
                    end
                end)
            end
        }
        pcall(reg,mutatorName)
        g._BGSE_FirstContactMutatorInstalled=true
    end
    installGlobalMutator()

    function adapter._onProjectileMutated(context)
        if not enabled or type(context)~='table' then return end
        local ok=pcall(function()
            local src=context.originatingSprite
            if not src or spriteEA(src)>M.GOOD_CUTOFF then return end
            local tick=currentTick(g,getRoot)
            if not number(tick) then return end
            if lastStepTick==tick then lastStepTick=nil end
            if tick+M.WATCH_SPAN>watchUntilTick then watchUntilTick=tick+M.WATCH_SPAN end
        end)
        if not ok then counts.errors=counts.errors+1 end
    end

    local function onCastStart(sprite,action)
        if not enabled or not sprite or not action then return end
        if spriteEA(sprite)>M.GOOD_CUTOFF then return end
        local aid=action.m_actionID
        local isCast=M.CAST_ACTIONS[aid]==true
        local isItem=M.ITEM_ACTIONS[aid]==true
        if not isCast and not isItem then return end
        local tick=currentTick(g,getRoot)
        if not number(tick) then return end
        local areaRes=areaKeyOf(sprite)
        local resref=sense.spellOf(action) or ''
        local classified
        if isCast then
            local lvl=1
            if type(g.EEex_Sprite_GetCasterLevelForSpell)=='function' and resref~='' then
                local okL,l=pcall(g.EEex_Sprite_GetCasterLevelForSpell,sprite,resref,false)
                if okL and number(l) then lvl=l end
            end
            classified=classifySpell(resref,lvl)
        else
            if resref=='' and number(action.m_specificID) and action.m_specificID>=0 then
                local okIt,itemRes=pcall(function()
                    local item=sprite.m_equipment.m_items:get(action.m_specificID)
                    return item and readText(item.cResRef) or ''
                end)
                if okIt and type(itemRes)=='string' then resref=itemRes end
            end
            local ab=number(action.m_specificID2) and action.m_specificID2 or 0
            classified=classifyItem(resref,ab)
        end
        if not classified or not firstcontact.isOffensiveSpell(classified) then return end
        local targetId=action.m_acteeID and number(action.m_acteeID.m_Instance) and action.m_acteeID.m_Instance>=0 and
            action.m_acteeID.m_Instance or nil
        local dest=action.m_dest and number(action.m_dest.x) and number(action.m_dest.y) and
            {x=action.m_dest.x,y=action.m_dest.y} or nil
        if not dest and targetId then
            local tObj=g.EEex_GameObject_Get(targetId)
            if tObj and tObj.m_pos then dest={x=tObj.m_pos.x,y=tObj.m_pos.y} end
        end
        if not dest and not targetId then return end
        if lastStepTick==tick then lastStepTick=nil end
        watchUntilTick=math.max(watchUntilTick,tick+M.WATCH_SPAN)
        if #activeCasts>=M.MAX_ACTIVE then table.remove(activeCasts,1) end
        counts.casts=counts.casts+1
        activeCasts[#activeCasts+1]={
            casterId=sprite.m_id,tick=tick,area=areaRes,resref=resref,offensive=true,
            fire=fireFlag(classified),radius=radiusOf(classified),targetId=targetId,dest=dest,
            origin={id=sprite.m_id,x=sprite.m_pos.x,y=sprite.m_pos.y},
        }
    end

    function adapter:onStarted(sprite,action)
        local ok,err=pcall(onCastStart,sprite,action)
        if not ok then counts.errors=counts.errors+1 end
    end

    local function collectCandidates(area,areaRes,center,maxDist,extraQueryPos,extraDist)
        local map={}
        local function addSprite(obj,seesProj)
            if not obj or not isAlive(g,obj) then return end
            local id=obj.m_id
            if not number(id) then return end
            local ea=spriteEA(obj)
            if not (ea==128 or (ea>=200 and ea~=254)) then return end
            local entry=map[id]
            if not entry then
                local family=hookedFamily(obj)
                local sealed=isSealed(obj,id)
                local minHp=minHpOf(g,obj)
                entry={id=id,sprite=obj,ea=ea,alive=true,hooked=family~=nil,family=family,sealed=sealed,
                    minHp=minHp,x=obj.m_pos.x,y=obj.m_pos.y,seesProjectile=seesProj==true and true or false}
                map[id]=entry
            elseif seesProj==true then
                entry.seesProjectile=true
            end
        end
        local query=rawget(g,'EEex_Area_ForAllOfTypeStringInRange')
        if type(query)=='function' and area~=nil then
            if extraQueryPos then
                pcall(query,area,math.floor(extraQueryPos.x+0.5),math.floor(extraQueryPos.y+0.5),'[ANYONE]',extraDist,
                    function(obj) if g.EEex_GameObject_IsSprite(obj,false) then addSprite(obj,true) end end,1,0)
            end
            if center then
                pcall(query,area,math.floor(center.x+0.5),math.floor(center.y+0.5),'[ANYONE]',maxDist,
                    function(obj) if g.EEex_GameObject_IsSprite(obj,false) then addSprite(obj,nil) end end,0,0)
            end
        elseif area~=nil then
            for _,listName in ipairs({'m_lVertSort','m_lVertSortBack'}) do
                iterateList(g,area[listName],function(id)
                    local obj=type(id)=='number' and g.EEex_GameObject_Get(id) or nil
                    if obj and g.EEex_GameObject_IsSprite(obj,false) then
                        local seesProj=nil
                        if extraQueryPos then
                            local losOk=sense.sees(g,obj,extraQueryPos.x,extraQueryPos.y)
                            if losOk then seesProj=true else seesProj=false end
                        end
                        addSprite(obj,seesProj)
                    end
                end)
            end
        end
        local list={}
        for _,e in pairs(map) do list[#list+1]=e end
        table.sort(list,function(a,b) return a.id<b.id end)
        return map,list
    end

    local function hasHostileNear(area,dest,radius)
        if not dest or not area then return false end
        local r=math.max(0,number(radius) and radius or M.DEFAULT_RADIUS)+firstcontact.CONFIG.hostileNearMargin
        local found=false
        local query=rawget(g,'EEex_Area_ForAllOfTypeStringInRange')
        if type(query)=='function' then
            pcall(query,area,math.floor(dest.x+0.5),math.floor(dest.y+0.5),'[ENEMY]',r,function(obj)
                if found or not obj then return end
                if g.EEex_GameObject_IsSprite(obj,false) and isAlive(g,obj) then
                    local ea=spriteEA(obj)
                    if ea>=200 and ea~=254 then found=true end
                end
            end,0,0)
            return found
        end
        for _,listName in ipairs({'m_lVertSort','m_lVertSortBack'}) do
            iterateList(g,area[listName],function(id)
                if found then return end
                local obj=type(id)=='number' and g.EEex_GameObject_Get(id) or nil
                if obj and g.EEex_GameObject_IsSprite(obj,false) and isAlive(g,obj) then
                    local ea=spriteEA(obj)
                    if ea>=200 and ea~=254 and targeting.distance(obj.m_pos,dest)<=r then found=true end
                end
            end)
        end
        return found
    end

    local function scheduleWakes(wakes,candMap)
        for _,w in ipairs(wakes) do
            local prev=pendingWakes[w.id]
            if not prev or w.wakeTick<prev.wakeTick then
                w.family=candMap[w.id] and candMap[w.id].family or nil
                pendingWakes[w.id]=w
            end
        end
    end

    local function turnHostile(sprite)
        local exec=rawget(g,'EEex_Action_ExecuteResponseStringOnAIBaseInstantly')
        if type(exec)=='function' then
            pcall(exec,'Enemy()',sprite)
        end
        if spriteEA(sprite)==128 then
            pcall(function() if sprite.m_typeAI~=nil then sprite.m_typeAI.m_EnemyAlly=255 end end)
            pcall(function() if sprite.m_liveTypeAI~=nil then sprite.m_liveTypeAI.m_EnemyAlly=255 end end)
        end
        counts.neutralsTurned=counts.neutralsTurned+1
    end

    local function hasFlight(area)
        local fl=area and area.m_lVertSortFlight
        if fl==nil then return false end
        if number(fl.m_nCount) then return fl.m_nCount>0 end
        return type(fl)=='table' and #fl>0
    end

    local function step(tick)
        if not enabled then return end
        local area=currentArea(g)
        local flyingNow=hasFlight(area)
        if not flyingNow and next(activeCasts)==nil and next(activeProjectiles)==nil and
            next(pendingWakes)==nil and tick>watchUntilTick then
            return
        end
        local cut=inCutscene(g)
        local areaRes=area and readText(area.m_resref) or ''

        -- Prune stale casts and check synchronized chorus windup.
        local freshCasts={}
        for _,c in ipairs(activeCasts) do
            if tick>=c.tick and tick-c.tick<=firstcontact.CONFIG.chorusWindowTicks+15 then
                freshCasts[#freshCasts+1]=c
            end
        end
        activeCasts=freshCasts
        if area and #activeCasts>=firstcontact.CONFIG.chorusCount then
            local areaCasts={}
            for _,c in ipairs(activeCasts) do
                if c.area==areaRes or c.area=='' then areaCasts[#areaCasts+1]=c end
            end
            if #areaCasts>=firstcontact.CONFIG.chorusCount then
                local center=areaCasts[1].dest or areaCasts[1].origin
                local cMap,cands=collectCandidates(area,areaRes,center,
                    firstcontact.CONFIG.chorusEarshot+firstcontact.CONFIG.groupRadius)
                local okDoors,doorList=pcall(doorReader.read,g,area)
                for _,c in ipairs(areaCasts) do
                    c.doorBlocked=false
                    if okDoors and type(doorList)=='table' and c.origin then
                        local dst=c.dest or center
                        for _,d in ipairs(doorList) do
                            local doorBox=d.box or d.closedBox
                            if not d.open and d.blocks~=false and segmentCrossesDoor(c.origin.x,c.origin.y,dst.x,dst.y,doorBox) then
                                c.doorBlocked=true;break
                            end
                        end
                    end
                end
                local ctx={cutscene=cut,hostileNearTarget=hasHostileNear(area,center,areaCasts[1].radius)}
                local wakes=firstcontact.evaluateChorus(areaCasts,cands,ctx,tick,config)
                scheduleWakes(wakes,cMap)
            end
        end

        -- Scan flight list whenever anything is flying, and all area object lists inside the watch window.
        if area then
            local function scanList(listName)
                iterateList(g,area[listName],function(id)
                    if type(id)=='number' and not activeProjectiles[id] then
                        local obj=g.EEex_GameObject_Get(id)
                        if obj and not g.EEex_GameObject_IsSprite(obj,true) then
                            registerProjectile(id,obj,areaRes,tick)
                        end
                    end
                end)
            end
            if flyingNow then
                scanList('m_lVertSortFlight')
            end
            if tick<=watchUntilTick then
                for _,listName in ipairs(sense.areaLists) do
                    if not (flyingNow and listName=='m_lVertSortFlight') then
                        scanList(listName)
                    end
                end
            end
        end

        -- Evaluate live flying projectiles for 448 px LoS perception.
        for pid,p in pairs(activeProjectiles) do
            local obj=type(pid)=='number' and g.EEex_GameObject_Get(pid) or nil
            local stillFlying=true
            if type(pid)=='number' then
                if not obj then stillFlying=false
                else
                    local okPos=pcall(function()
                        local cast=castProjectile(obj)
                        if not cast then stillFlying=false;return end
                        if number(cast.m_bReachedDestination) and cast.m_bReachedDestination~=0 then
                            stillFlying=false;return
                        end
                        p.pos={x=cast.m_pos.x,y=cast.m_pos.y}
                        if cast.m_posDest then p.dest={x=cast.m_posDest.x,y=cast.m_posDest.y} end
                    end)
                    if not okPos then stillFlying=false end
                end
            elseif tick-p.tick>M.WATCH_SPAN then
                stillFlying=false
            end
            if not stillFlying then
                activeProjectiles[pid]=nil
            elseif area and (p.area==areaRes or p.area=='') then
                local cMap,cands=collectCandidates(area,areaRes,p.dest or p.pos,
                    math.max(p.radius or 0,M.DEFAULT_RADIUS)+firstcontact.CONFIG.groupRadius+64,
                    p.pos,firstcontact.CONFIG.sightRange)
                local ctx={cutscene=cut,hostileNearTarget=hasHostileNear(area,p.dest or p.pos,p.radius)}
                local wakes=firstcontact.evaluateProjectile(p,cands,ctx,tick,config)
                scheduleWakes(wakes,cMap)
            end
        end

        -- Fire scheduled wakes once reaction delay (3 ticks = 0.2s) elapses.
        local due={}
        for id,w in pairs(pendingWakes) do
            if tick>=w.wakeTick then due[#due+1]=w end
        end
        table.sort(due,function(a,b) return a.id<b.id end)
        for _,w in ipairs(due) do
            pendingWakes[w.id]=nil
            local sprite=g.EEex_GameObject_Get(w.id)
            if sprite and g.EEex_GameObject_IsSprite(sprite,false) and isAlive(g,sprite) and not cut and
                not isSealed(sprite,w.id) then
                local family=w.family or hookedFamily(sprite)
                if family then
                    if w.turnHostile and spriteEA(sprite)==128 then turnHostile(sprite) end
                    if choice and type(choice.firstContactWake)=='function' then
                        local okWake=pcall(choice.firstContactWake,choice,sprite,family,w,tick)
                        if okWake then
                            counts.wakes=counts.wakes+1
                            if w.reason=='chorus' then counts.chorusWakes=counts.chorusWakes+1
                            elseif w.reason=='projectile' then counts.projectileWakes=counts.projectileWakes+1 end
                        else
                            counts.errors=counts.errors+1
                        end
                    end
                end
            end
        end
    end

    function adapter:fastStep()
        local tick=currentTick(g,getRoot)
        if not number(tick) then return end
        if tick==lastStepTick then return end
        lastStepTick=tick
        local ok=pcall(step,tick)
        if not ok then counts.errors=counts.errors+1 end
    end

    function adapter:setEnabled(value)
        assert(type(value)=='boolean')
        enabled=value
        if not value then activeCasts,activeProjectiles,pendingWakes,watchUntilTick,lastStepTick={},{},{},-1,nil end
    end

    function adapter:onDestroyed()
        activeCasts,activeProjectiles,pendingWakes,watchUntilTick,lastStepTick={},{},{},-1,nil
        spellCache,itemCache={},{}
    end

    function adapter:inspect()
        local c={}
        for k,v in pairs(counts) do c[k]=v end
        local pc,wc=0,0
        for _ in pairs(activeProjectiles) do pc=pc+1 end
        for _ in pairs(pendingWakes) do wc=wc+1 end
        return {enabled=enabled,activeCasts=#activeCasts,activeProjectiles=pc,pendingWakes=wc,counts=c}
    end

    return adapter
end

return M
