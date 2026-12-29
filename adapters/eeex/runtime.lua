-- The installed runtime: the BCS handoff gate with the fight director and the engine's own
-- choice attached. Without the director or the choice (either failed to start) the gate still
-- installs, and SCS runs its rounds as before. The choice follows Baldur.lua's [BGSE] Choice
-- (on unless 0) and takes the designed encounters' orders (combat-intent/encounters.lua).
-- A part that fails to start is named with its error in inspect().startupErrors and once in the
-- log (print), never in the game.
local hook=require('adapters.eeex.hook')
local director=require('adapters.eeex.director')
local choice=require('adapters.eeex.choice')
local dispelArrow=require('adapters.eeex.dispel_arrow')
local ui=require('adapters.eeex.ui')
local arena=require('adapters.eeex.arena')
local respawn=require('adapters.eeex.respawn')
local firstcontact=require('adapters.eeex.firstcontact')
local temple=require('adapters.eeex.temple')
local encounters=require('combat-intent.encounters')
local mind=require('combat-intent.mind')
local M={}
local TACTIC_INI={
    decoySense='DecoySense',
    allyPeel='AllyPeel',
    woundedRally='WoundedRally',
    antiCast='AntiCast',
    chokepoint='Chokepoint',
    tacticalPacing='TacticalPacing',
    crisisPlanB='CrisisPlanB',
    leaderCalls='LeaderCalls',
    reactiveProjectiles='ReactiveProjectiles',
    reactiveBurstCounters='ReactiveBurstCounters',
    leaderSpacing='LeaderSpacing',
}
local function allyPeelStrength()
    local c=type(mind)=='table' and type(mind.CREATIVE)=='table' and mind.CREATIVE.allyPeel
    return (type(c)=='number' and c>0) and c or 0.45
end
local function copyTable(t)
    local out={}
    for k,v in pairs(t) do out[k]=v end
    return out
end
local function tacticDefaults(g)
    local creativeMaster=hook.ini(g,'CreativeTactics',1)~=0
    local creativeFallback=creativeMaster and 1 or 0
    local reactiveMaster=hook.ini(g,'ReactiveAI',1)~=0
    local reactiveFallback=reactiveMaster and 1 or 0
    -- Per AI-01: AllyPeel and WoundedRally stay OFF (0) by default in general AI.
    local allyOn=hook.ini(g,'AllyPeel',0)~=0
    return {
        decoySense=hook.ini(g,'DecoySense',creativeFallback)~=0,
        allyPeel=allyOn and allyPeelStrength() or 0,
        woundedRally=hook.ini(g,'WoundedRally',0)~=0,
        antiCast=hook.ini(g,'AntiCast',creativeFallback)~=0,
        chokepoint=hook.ini(g,'Chokepoint',creativeFallback)~=0,
        tacticalPacing=hook.ini(g,'TacticalPacing',creativeFallback)~=0,
        crisisPlanB=hook.ini(g,'CrisisPlanB',creativeFallback)~=0,
        leaderCalls=hook.ini(g,'LeaderCalls',reactiveFallback)~=0,
        reactiveProjectiles=hook.ini(g,'ReactiveProjectiles',reactiveFallback)~=0,
        reactiveBurstCounters=hook.ini(g,'ReactiveBurstCounters',reactiveFallback)~=0,
        leaderSpacing=hook.ini(g,'LeaderSpacing',reactiveFallback)~=0,
    }
end
-- The BAF calls this on the actual owner at encounter start, before anyone needs to see an
-- enemy. LOCALS survives saves and area re-entry, so spent arrows never come back. Use the
-- engine's remove-item operation for zero. A zero-charge CItem would still occupy a slot.
local function scaleItems(g,sprite)
    local name=sprite.m_resref:get():match('^[^%z]*'):upper()
    local orders=encounters.ORDERS[name=='*AERIN' and 'BAERIN' or name]
    if not orders or not orders.stacks or g.EEex_Sprite_GetLocalInt(sprite,'BGSE_STACKS')~=0 then return false end
    local difficulty=g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_options.m_nDifficultyLevel
    if not difficulty or difficulty<1 or difficulty>5 then return false end
    local slots=sprite.m_equipment.m_items
    for name,counts in pairs(orders.stacks) do
        local ref=name:upper()
        for slot=0,38 do
            local item=slots:get(slot)
            if item and (not g.EEex_UDToPtr or g.EEex_UDToPtr(item)~=0) and
                item.cResRef:get():match('^[^%z]*'):upper()==ref then
                local amount=counts[difficulty]
                if amount==0 then
                    local pack=slot>=18 and slot<=33
                    g.EEex_GameObject_ApplyEffect(sprite,{effectID=pack and 123 or 112,res=ref,
                        effectAmount=3,durationType=1,sourceID=sprite.m_id})
                else
                    item.m_useCount1=amount
                end
                break
            end
        end
    end
    g.EEex_Sprite_SetLocalInt(sprite,'BGSE_STACKS',1)
    return true
end

function M.install(g,options)
    dispelArrow.install(g)
    options=options or {}
    local tacticsState=tacticDefaults(g)
    local startupErrors={}
    local function start(name,make,...)
        local ok,value=pcall(make,...)
        if ok then return value end
        startupErrors[name]=tostring(value):sub(1,200)
        local say=rawget(g,'print') or print
        if type(say)=='function' then pcall(say,'[BGSE] '..name..' did not start: '..startupErrors[name]) end
        return nil
    end
    if options.director==nil then
        options.director=start('director',director.new,g,{shouts=hook.ini(g,'Shouts')~=0,
            decoySense=tacticsState.decoySense,leaderCalls=tacticsState.leaderCalls})
    end
    local ambushesOn=hook.ini(g,'Ambushes')~=0
    local respawnsOn=hook.ini(g,'Respawns')~=0
    local antiFarmingOn=hook.ini(g,'AntiFarming')~=0
    options.ambushes=ambushesOn
    if options.choice==nil then
        options.choice=start('choice',function()
            return choice.new(g,{director=options.director,enabled=hook.ini(g,'Choice')~=0,
                prebuffs=hook.ini(g,'Prebuffs')~=0,contingencies=hook.ini(g,'Contingencies')~=0,
                defensiveContingencies=hook.ini(g,'DefensiveContingencies',0)==1,
                shouts=hook.ini(g,'Shouts')~=0,ambushes=ambushesOn,orders=encounters.orders(),
                tactics=copyTable(tacticsState)})
        end)
    end
    local own=options.choice
    if own then
        if options.decide==nil then options.decide=function(view,family) return own:decide(view,family) end end
        if options.prepare==nil then options.prepare=function(object,decision) return own:prepare(object,decision) end end
        if options.held==nil then options.held=function(object,decision,family) return own:held(object,decision,family) end end
        if options.replaced==nil then options.replaced=function(object,info) return own:replaced(object,info) end end
        if options.director then options.director:setChoice(own) end
    end
    local challengeOn=hook.ini(g,'ChallengeMode',0)==1
    local challengeDefault=challengeOn and 1 or 0
    local uiInstance=options.ui
    if uiInstance==nil then
        uiInstance=start('ui',ui.new,g,
            {playerDefensiveContingencies=hook.ini(g,'PlayerDefensiveContingencies',challengeDefault)==1})
    end
    local rootRef=nil
    local respawnInstance=options.respawn
    if respawnInstance==nil then
        respawnInstance=start('respawn',respawn.new,g,{respawns=respawnsOn,ambushes=ambushesOn,
            antiFarming=antiFarmingOn,
            hookListeners=(options.arena==false),hookDestroyed=true,
            isEnabled=function() return rootRef~=nil and rootRef.gate~=nil and rootRef.gate:on()==true end})
    end
    local firstContactInstance=options.firstContact
    if firstContactInstance==nil then
        local ok,value=pcall(firstcontact.new,g,{enabled=hook.ini(g,'FirstContact')~=0,
            choice=own,getRoot=function() return rootRef end})
        if ok then firstContactInstance=value end
    end
    options.firstContact=firstContactInstance
    local arenaInstance=options.arena
    if arenaInstance==nil then
        arenaInstance=start('arena',function()
            return arena.new(g,{enabled=hook.ini(g,'ArenaLocks',challengeDefault)==1,
                locks=encounters.arenaLocks(),hookDestroyed=true,
                isEnabled=function() return rootRef~=nil and rootRef.gate~=nil and rootRef.gate:on()==true end,
                onTick=function()
                    if respawnInstance then respawnInstance:fastStep() end
                    if firstContactInstance then firstContactInstance:fastStep() end
                end,
                onInit=function() if respawnInstance then respawnInstance:invalidate() end end})
        end)
    end
    local root=hook.install(g,options)
    rootRef=root
    g.BGSE_RollSpellbook=require('adapters.eeex.spellbook_rng').new(g,root.gate)
    g.BGSE_ScaleItems=function(sprite)
        if not root.gate:on() then return false end
        local ok,scaled=pcall(scaleItems,g,sprite)
        if not ok then (g.print or print)('[BGSE] Could not scale encounter items: '..tostring(scaled)) end
        return ok and scaled
    end
    root.ui=uiInstance
    temple.install(g,root.gate)
    root.arena=arenaInstance
    root.respawn=respawnInstance
    root.firstContact=firstContactInstance
    root.startupErrors=startupErrors
    function root.setDefensiveContingencies(value,persist)
        if own then own:setDefensiveContingencies(value) end
        if persist then hook.store(g,'DefensiveContingencies',value) end
    end
    function root.setPlayerDefensiveContingencies(value,persist)
        if uiInstance then uiInstance:setPlayerDefensiveContingencies(value) end
        if persist then hook.store(g,'PlayerDefensiveContingencies',value) end
    end
    function root.setArenaLocks(value,persist)
        if arenaInstance then arenaInstance:setEnabled(value) end
        if persist then hook.store(g,'ArenaLocks',value) end
    end
    function root.setRespawns(value,persist)
        if respawnInstance then respawnInstance:setRespawnsEnabled(value) end
        if persist then hook.store(g,'Respawns',value) end
    end
    function root.setAntiFarming(value,persist)
        if respawnInstance then respawnInstance:setAntiFarmingEnabled(value) end
        if persist then hook.store(g,'AntiFarming',value) end
    end
    function root.setFirstContact(value,persist)
        if firstContactInstance then firstContactInstance:setEnabled(value) end
        if persist then hook.store(g,'FirstContact',value) end
    end
    local baseSetAmbushes=root.setAmbushes
    function root.setAmbushes(value,persist)
        baseSetAmbushes(value,persist)
        if respawnInstance then respawnInstance:setAmbushesEnabled(value) end
    end
    local baseSetEnabled=root.setEnabled
    function root.setEnabled(value,persist)
        baseSetEnabled(value,persist)
        if arenaInstance then arenaInstance:invalidate(); arenaInstance:guardedStep() end
        if respawnInstance then respawnInstance:invalidate(); respawnInstance:guardedStep() end
    end
    function root.setChallengeMode(value,persist)
        challengeOn=(value==true)
        if uiInstance then uiInstance:setPlayerDefensiveContingencies(challengeOn) end
        if arenaInstance then arenaInstance:setEnabled(challengeOn) end
        if persist then hook.store(g,'ChallengeMode',challengeOn) end
    end
    local function applyTactics(patch)
        if own and type(own.setTactics)=='function' then
            local ok,err=own:setTactics(patch)
            if not ok then return false,err end
        end
        for k,v in pairs(patch) do tacticsState[k]=v end
        if patch.decoySense~=nil and options.director and type(options.director.setDecoySense)=='function' then
            options.director:setDecoySense(patch.decoySense==true)
        end
        if patch.leaderCalls~=nil and options.director and type(options.director.setLeaderCalls)=='function' then
            options.director:setLeaderCalls(patch.leaderCalls==true)
        end
        return true
    end
    function root.setCreativeTactics(value,persist)
        local on=(value==true)
        local patch={decoySense=on,allyPeel=0,woundedRally=false,antiCast=on,chokepoint=on,
            tacticalPacing=on,crisisPlanB=on}
        local ok,err=applyTactics(patch)
        if not ok then return false,err end
        if persist then hook.store(g,'CreativeTactics',on) end
        return true
    end
    function root.setReactiveAI(value,persist)
        local on=(value==true)
        local patch={leaderCalls=on,reactiveProjectiles=on,reactiveBurstCounters=on,leaderSpacing=on}
        local ok,err=applyTactics(patch)
        if not ok then return false,err end
        if persist then hook.store(g,'ReactiveAI',on) end
        return true
    end
    function root.setTactic(name,value,persist)
        local iniKey=TACTIC_INI[name]
        if not iniKey then return false,tostring(name) end
        local normalized=value
        if name=='allyPeel' then
            if type(value)=='boolean' then normalized=value and allyPeelStrength() or 0
            elseif type(value)~='number' or value~=value or value<0 or value>1000 then
                return false,tostring(name)
            end
        elseif type(value)~='boolean' then
            return false,tostring(name)
        end
        local ok,err=applyTactics({[name]=normalized})
        if not ok then return false,err end
        if persist then hook.store(g,iniKey,normalized~=false and normalized~=0) end
        return true
    end
    local baseInspect=root.inspect
    function root.inspect()
        local state=baseInspect()
        state.challengeMode=challengeOn
        local failed={}
        for name,err in pairs(startupErrors) do failed[name]=err end
        state.startupErrors=failed
        if uiInstance then state.ui=uiInstance:inspect() end
        if arenaInstance then state.arena=arenaInstance:inspect() end
        if respawnInstance then state.respawn=respawnInstance:inspect() end
        if firstContactInstance then state.firstContact=firstContactInstance:inspect() end
        local tactics=copyTable(tacticsState)
        if own and type(own.tactics)=='function' then
            local ok,fromChoice=pcall(own.tactics,own)
            if ok and type(fromChoice)=='table' then
                for k,v in pairs(fromChoice) do tactics[k]=v end
            end
        end
        state.tactics=tactics
        return state
    end
    return root
end
return M
