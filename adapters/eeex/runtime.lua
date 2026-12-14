-- The installed runtime: the BCS handoff gate with the fight director and the engine's own
-- choice attached. Without the director or the choice (either failed to start) the gate still
-- installs, and SCS runs its rounds as before. The choice follows Baldur.lua's [BGSE] Choice
-- (on unless 0) and takes the designed encounters' orders (combat-intent/encounters.lua).
-- A part that fails to start is named with its error in inspect().startupErrors and once in the
-- log (print), never in the game.
local hook=require('adapters.eeex.hook')
local director=require('adapters.eeex.director')
local choice=require('adapters.eeex.choice')
local ui=require('adapters.eeex.ui')
local arena=require('adapters.eeex.arena')
local respawn=require('adapters.eeex.respawn')
local firstcontact=require('adapters.eeex.firstcontact')
local encounters=require('combat-intent.encounters')
local M={}
function M.install(g,options)
    options=options or {}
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
        options.director=start('director',director.new,g,{shouts=hook.ini(g,'Shouts')~=0})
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
                shouts=hook.ini(g,'Shouts')~=0,ambushes=ambushesOn,orders=encounters.orders()})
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
    root.ui=uiInstance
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
        return state
    end
    return root
end
return M
