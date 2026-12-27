-- A physical Arrow of Dispelling removes one active spell group. Keep the choice of
-- layer shared between the archer's inspection and the actual hit (which can be later).
local spells=require('combat-intent.spells')
local M={}

-- Lower numbers are further outside. The first matching effect of equal rank wins.
local combat={[120]=1,[218]=2,[314]=2,[119]=7,[159]=7,[65]=8,[20]=9,[16]=10}
local bySource={
    SPWI414=3,SPWI317=3,SPWI102=3,SPWI114=3,SPWI311=4,
    SPWI418=5,SPWI403=5,SPPR603=5,
    SPPR210=6,SPPR306=6,SPPR331=6,SPPR407=6,SPPR431=6,SPWI319=6,SPWI320=6,
    SPWI512=6,SPWI517=6,SPWI606=6,SPWI702=6,SPWI803=6,
    SPPR406=11,SPPR508=11,SPPR403=11,SPPR409=11,SPPR108=11,SPWI210=11,
    SPPR201=11,SPPR101=11,SPPR203=11,SPPR203D=11,SPPR214=11,SPPR412=11,SPWI209=11,
}
local spellOnly={SPWI318=true,SPWI406=true,SPWI519=true,SPWI522=true,SPWI602=true,
    SPWI618=true,SPWI701=true,SPWI802=true,SPWI902=true}
local spellGuard={[102]=true,[198]=true,[199]=true,[200]=true,[201]=true,[202]=true,[203]=true,
    [204]=true,[205]=true,[259]=true}
local resistance={[27]=true,[28]=true,[29]=true,[30]=true,[31]=true,[84]=true,[85]=true,[166]=true}

local function name(res)
    if res==nil then return '' end
    if type(res)~='string' then res=res:get() end
    return res:match('^[^%z]*'):upper()
end

function M.screen(w)
    return (w.opcode==101 and w.p2==58) or w.screen or w.source=='CBM_DISPEL_SCREEN'
end

local function rank(w,src)
    local op=w.opcode
    if combat[op] then return combat[op] end
    if not w.dispellable then return nil end
    if bySource[src] then return bySource[src] end
    if op==83 then return 4 end
    if op==98 then return 12 end
    local roles=w.roles or {}
    if roles.protection or roles.buff then return resistance[op] and 6 or 11 end
end

-- op321 acts on the entire resource. A passive, hostile effect or spell shield
-- sharing a source rules that source out, even if encountered after a candidate.
function M.outermost(wards)
    local protected,screen,immune={},nil,false
    for _,w in ipairs(wards) do
        local src=name(w.source)
        local roles=w.roles or {}
        local passive=w.equipped or w.lasting or w.timed==false
        if M.screen(w) then
            if passive then immune=true else screen=screen or w end
        end
        -- MSECTYPE 1, 10 and 11 are spell barriers, offensive damage and disabling spells.
        if passive or spellOnly[src] or spellGuard[w.opcode] or w.secondary==1 or w.secondary==10 or w.secondary==11 or
            roles.debuff or roles.disable or roles.damage or w.opcode==40 or src=='SPPR203E' then
            protected[src~='' and src or w]=true
        end
    end
    if immune then return nil,nil,true end
    if screen then
        local src=name(screen.source)
        if protected[src~='' and src or screen] then return nil,nil,true end
        return screen,nil,true
    end
    local chosen,best
    for _,w in ipairs(wards) do
        local src=name(w.source)
        if not protected[src~='' and src or w] then
            local priority=rank(w,src)
            if priority and (not best or priority<best) then chosen,best=w,priority end
        end
    end
    return chosen,best,false
end

-- Resolve the optional state by name. Its number is allocated by the install.
local screens=setmetatable({},{__mode='k'})
local function screenId(g)
    if screens[g]==nil then
        screens[g]=false
        if g.EEex_Resource_LoadIDS and g.EEex_Resource_IterateUnpackedIDSEntries then
            pcall(function()
                g.EEex_Resource_IterateUnpackedIDSEntries(g.EEex_Resource_LoadIDS('SPLSTATE'),function(id,line,start)
                    local symbol=(start or line or ''):match('^%s*(%S+)')
                    if symbol and symbol:upper()=='CBM_DISPEL_SCREEN' then screens[g]=id end
                end)
            end)
        end
    end
    return screens[g]
end

-- Use the normal signed modifier rules for buffs (including saves and stat penalties).
-- Only the applied effect matters here, never a spell it might deliver later.
local function classify(e)
    local record={kind='SPL',resref='',flags=0,spellType=0,level=1,casting={},
        abilities={{target=5,flags=0,effects={e}}}}
    return spells.classify(record,1).roles
end

function M.inspect(g,sprite,tick,single)
    local wards={}
    local state=screenId(g)
    local function collect(list,equipped)
        if not list then return end
        g.EEex_Utility_IterateCPtrList(list,function(ef)
            if (ef.m_done or 0)~=0 then return end
            local timing=ef.m_durationType
            if not equipped and timing==4096 and ef.m_duration and ef.m_duration<=tick then return end
            local timed=not equipped and (timing==4096 or timing==0 or timing==10)
            if not timed and not equipped and timing~=1 and timing~=2 and timing~=9 then return end
            local op,p2=ef.m_effectId,ef.m_dWFlags or 0
            local w={opcode=op,p2=p2,source=name(ef.m_sourceRes),timed=timed,equipped=equipped,
                secondary=ef.m_secondaryType,dispellable=(ef.m_flags or 0)%2==1,
                screen=state and op==328 and p2==state}
            if timed then
                if w.source=='' then w.effect=ef end
                if not combat[op] and not M.screen(w) then
                    w.roles=(single or classify)({opcode=op,target=1,power=ef.m_spellLevel or 0,
                        p1=ef.m_effectAmount or 0,p2=p2,p3=0,p4=0,timing=0,resist=0,duration=1,
                        prob1=100,prob2=0,res=name(ef.m_res),dice=0,sides=0,save=0,saveBonus=0,special=ef.m_special or 0})
                end
            end
            wards[#wards+1]=w
        end)
    end
    collect(sprite.m_timedEffectList,false)
    collect(sprite.m_equipedEffectList,true)
    local row,priority,blocked=M.outermost(wards)
    if not blocked and state and g.EEex_Sprite_GetSpellState and g.EEex_Sprite_GetSpellState(sprite,state) then
        return nil,nil,true
    end
    return row,priority,blocked
end

-- Magic's public runArrow needs an operations table as its third argument.
local function operations(g)
    return {
        getWorldTime=function()
            local chitin=g.EngineGlobals and g.EngineGlobals.g_pBaldurChitin
            return chitin and chitin.m_pObjectGame.m_worldTime.m_gameTime or 0
        end,
        hasSpellState=function(sprite,id) return g.EEex_Sprite_GetSpellState(sprite,id) end,
        getTimedEffects=function(sprite)
            local effects={}
            g.EEex_Utility_IterateCPtrList(sprite.m_timedEffectList,function(ef) effects[#effects+1]=ef end)
            return effects
        end,
        markNewEffect=function(sprite) sprite.m_newEffect=1 end,
        removeResource=function(sprite,res,id)
            g.EEex_GameObject_ApplyEffect(sprite,{effectID=321,res=res,durationType=1,dwFlags=0,
                targetType=2,m_flags=2,sourceID=id or sprite.m_id,sourceTarget=sprite.m_id})
        end,
        displayString=function(sprite,ref,id)
            g.EEex_GameObject_ApplyEffect(sprite,{effectID=139,effectAmount=ref,durationType=1,
                targetType=2,m_flags=2,sourceID=id or sprite.m_id,sourceTarget=sprite.m_id})
        end,
    }
end

function M.install(g)
    if g.BGSEARW~=nil then return end
    local ops=operations(g)
    local tick,impacts
    local function hit(effect,sprite)
        -- Instant op402 can revisit the same native effect through a fresh Lua wrapper.
        if (effect.m_done or 0)~=0 then return end
        effect.m_done=1
        local now=ops.getWorldTime()
        if g.EEex_UDToPtr then
            local ok,ptr=pcall(g.EEex_UDToPtr,effect)
            if ok and ptr and ptr~=0 then
                if tick~=now then tick,impacts=now,{} end
                local prior=impacts[ptr]
                if prior and prior.source==effect.m_sourceId and prior.target==sprite.m_id then return end
                impacts[ptr]={source=effect.m_sourceId,target=sprite.m_id}
            end
        end
        local magic=g.CBMDispel
        if magic and type(magic.runArrow)=='function' then return magic.runArrow(effect,sprite,ops) end
        local w=M.inspect(g,sprite,now)
        if not w then return end
        if w.source~='' then
            ops.removeResource(sprite,w.source,effect.m_sourceId)
        else
            -- An empty resref is not a group. Expire just this effect on the next stat rebuild.
            w.effect.m_durationType=4096
            w.effect.m_duration=now
            ops.markNewEffect(sprite)
        end
    end
    -- EEex 1.3.1 supplies (effect, sprite). Also accept wrappers that prepend origin data.
    g.BGSEARW=function(a,b,c)
        local ok,result
        if c then ok,result=pcall(hit,b,c) else ok,result=pcall(hit,a,b) end
        if not ok then (g.print or print)('[BGSE] Arrow of Dispelling: '..tostring(result));return end
        return result
    end
end
return M
