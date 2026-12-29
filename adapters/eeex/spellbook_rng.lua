-- Mutate ready memorization records in place. This preserves the level,
-- slot count, spent copies and all flags. No engine handles survive this call.
local books=require('combat-intent.spellbooks')
local resources=require('adapters.eeex.resources')
local M={}
local rolled,seedName='BGSE_BOOK_ROLLED','BGSE_BOOK_SEED'
local saved={}
for name in pairs(books.POOLS) do saved['*'..name:sub(2)]=name end
-- EET also has TIANA and FALDOR. Resolve these saved names by script name.
local ambiguous={['*IANA']='DIANA',['*ALDOR']='GALDOR'}

local function seedFor(g)
    local seed=g.EEex_GameState_GetGlobalInt(seedName)
    if seed==0 then
        local clock=g.Infinity_GetClockTicks and g.Infinity_GetClockTicks() or 0
        local seconds=os and os.time and os.time() or 0
        seed=1+math.floor(seconds+clock*257+math.random()*2147483646)%2147483646
        g.EEex_GameState_SetGlobalInt(seedName,seed)
    end
    return seed
end

local function replace(g,sprite,record,old,new)
    -- CAbilityId and CheckQuickLists keep the engine's offered spell buttons
    -- in step with the list read by creature.read. Never append another slot.
    g.EEex_RunWithStackManager({{name='ability',struct='CAbilityId'}},function(manager)
        local ability=manager:getUD('ability')
        ability.m_itemType=1
        local function adjust(name,delta)
            ability.m_res:set(name)
            sprite:CheckQuickLists(ability,delta,0,0)
        end
        record.m_spellId:set(new)
        local debited=false
        local ok,err=pcall(function()
            adjust(old,-1)
            debited=true
            adjust(new,1)
        end)
        if not ok then
            record.m_spellId:set(old)
            if debited then adjust(old,1) end
            error(err,0)
        end
    end)
end

local function roll(g,reader,sprite)
    if not sprite or not sprite.m_resref then return false end
    local name=sprite.m_resref:get():match('^[^%z]*'):upper()
    if ambiguous[name] and (not sprite.m_scriptName or
        sprite.m_scriptName:get():match('^[^%z]*'):upper()~=ambiguous[name]) then return false end
    name=saved[name] or name
    local pool=books.POOLS[name]
    if not pool or g.EEex_Sprite_GetLocalInt(sprite,rolled)~=0 then return false end
    local lists=sprite[pool.priest and 'm_memorizedSpellsPriest' or 'm_memorizedSpellsMage']
    if not lists or not lists.getReference or not g.EEex_Sprite_SetLocalInt then return false end
    local difficulty
    if pool[5] then
        local chitin=g.EngineGlobals and g.EngineGlobals.g_pBaldurChitin
        local game=chitin and chitin.m_pObjectGame
        difficulty=game and game.m_options and game.m_options.m_nDifficultyLevel
        if not difficulty or difficulty<1 or difficulty>5 then return false end
    end
    local slots,records,available={},{},{}
    for level=1,9 do
        local rule=pool[level]
        if rule and (not rule.from or difficulty<rule.from) then
            local list=lists:getReference(level-1)
            if not list then return false end
            slots[level],records[level]={},{}
            g.EEex_Utility_IterateCPtrList(list,function(record)
                local ref=record and record.m_spellId
                if not ref or type(record.m_flags)~='number' then return end
                local i=#records[level]+1
                records[level][i]=record
                slots[level][i]=ref:get():match('^[^%z]*'):upper()
            end)
            for _,res in ipairs(rule.choices) do available[res]=reader.get('SPL',res) end
        end
    end
    local seed=seedFor(g)
    if not seed or seed<1 then return false end
    local result=books.roll(name,slots,seed,available,difficulty)
    for level,refs in pairs(result) do
        for i,res in ipairs(refs) do
            local record=records[level][i]
            local old=slots[level][i]
            if old~=res and record.m_flags%2==1 then replace(g,sprite,record,old,res) end
        end
    end
    g.EEex_Sprite_SetLocalInt(sprite,rolled,1)
    return true
end

function M.new(g,gate,reader)
    reader=reader or resources.new(g)
    local reported,busy=false,false
    return function(sprite)
        if busy or not gate:on() then return false end
        busy=true
        local ok,value=pcall(roll,g,reader,sprite)
        busy=false
        if not ok and not reported then
            reported=true
            (g.print or print)('[BGSE] Could not roll encounter spellbook: '..tostring(value))
        end
        return ok and value
    end
end

return M
