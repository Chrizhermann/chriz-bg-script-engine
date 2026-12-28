local books=require('combat-intent.spellbooks')
local adapter=require('adapters.eeex.spellbook_rng')
local groups=0
local function spl(level,school,mask,kind)
    return {level=level,school=school or 6,spellType=kind or 1,exclusion=mask or 0,abilities={{}}}
end

-- 1. Every encounter has a live flex slot. Swaps do not move, mutate or
-- replace the core, and dropping another level never perturbs this one.
for name in ('BASSIL MUTAMI DENAK DIANA BRENDA LASALA KAHRK LENDAR OGREMA02 PRAT SAKUL CYTHAN NARCIL'):gmatch('%S+') do
    local pool=assert(books.POOLS[name],name)
    assert(pool[1])
    for level=1,2 do
        local rule=pool[level]
        if rule then
            local slots={'CORE'}
            for i=1,rule.keep+1 do slots[#slots+1]=rule.original end
            local book={[level]=slots,[3]={'SPWI302','SPWI311'},[6]={'SPWI611','SPWI613','SPWI615'}}
            local available={}
            for _,res in ipairs(rule.choices) do
                assert(res:sub(1,4)==(pool.priest and 'SPPR' or 'SPWI') and tonumber(res:sub(5,5))==level)
                available[res]=spl(level,6,0,pool.priest and 2 or 1)
            end
            local varied=false
            for seed=1,40 do
                local out=books.roll(name,book,seed,available)
                local again=books.roll(name,{[level]=slots},seed,available)
                assert(out~=book and out[level]~=slots and #out[level]==#slots and slots[#slots]==rule.original)
                for i=1,#slots-1 do assert(out[level][i]==slots[i],name) end
                assert(table.concat(out[3],',')=='SPWI302,SPWI311' and table.concat(out[6],',')=='SPWI611,SPWI613,SPWI615')
                local pick=out[level][#slots]
                assert(available[pick] and pick==again[level][#slots])
                if pick~=rule.original then varied=true end
            end
            assert(varied,name)
        end
    end
end
groups=groups+1

-- 2. No resources, wrong level/class, empty SPL, rewritten opposition school,
-- and extra kit, cleric or alignment restrictions can never supply a new spell.
local function only(name,invalid)
    local rule=books.POOLS[name][1]
    local slots={rule.original,rule.original}
    for seed=1,32 do
        local out=books.roll(name,{slots},seed,invalid)
        assert(out[1][1]==rule.original and out[1][2]==rule.original,name)
    end
end
only('KAHRK',{SPWI118=spl(1,4),SPWI103=spl(1,2)})
only('LASALA',{SPWI103=spl(1,1),SPWI116=spl(1,7)})
only('MUTAMI',{SPWI106=spl(1,3),SPWI118=spl(1,6,0x80)})
only('BRENDA',{SPWI112=spl(1,5),SPWI118=spl(2)})
only('BASSIL',{SPPR102=spl(1,4,0x40000000,2),SPPR113=spl(1,8,2,2)})
only('SAKUL',{SPWI118=spl(1,6,0,2),SPWI112={level=1,spellType=1,abilities={}}})
only('LENDAR',{})
local legal=books.roll('MUTAMI',{{'SPWI112','SPWI112'}},21,{SPWI106=spl(1,5)})
assert(legal[1][1]=='SPWI112' and legal[1][2]=='SPWI106')
groups=groups+1

-- 3. Fake the bound EEex records, zero-based lists, stack manager, quick
-- lists and saved variables. The first spell is spent and remains spent.
local globals,quick,enabled={},{},false
local gate={on=function() return enabled end}
local function ref(value)
    return {get=function() return value end,set=function(_,v) value=v end}
end
local function actor(name)
    local levels={[0]={{m_spellId=ref('SPWI112'),m_flags=2},{m_spellId=ref('SPWI112'),m_flags=5}},
        [1]={{m_spellId=ref('SPWI212'),m_flags=1},{m_spellId=ref('SPWI212'),m_flags=0}}}
    return {m_resref=ref(name),locals={},levels=levels,
        m_memorizedSpellsMage={getReference=function(_,index) return levels[index] end},
        CheckQuickLists=function(_,id,delta,a,b)
            assert(id.m_itemType==1 and a==0 and b==0)
            quick[#quick+1]=id.m_res:get()..':'..delta
        end}
end
local g={
    EEex_Sprite_GetLocalInt=function(s,k) return s.locals[k] or 0 end,
    EEex_Sprite_SetLocalInt=function(s,k,v) s.locals[k]=v end,
    EEex_GameState_GetGlobalInt=function(k) return globals[k] or 0 end,
    EEex_GameState_SetGlobalInt=function(k,v) globals[k]=v end,
    EEex_Utility_IterateCPtrList=function(list,fn) for _,entry in ipairs(list) do fn(entry) end end,
    EEex_RunWithStackManager=function(spec,fn)
        assert(spec[1].struct=='CAbilityId')
        fn({getUD=function(_,key) assert(key==spec[1].name);return {m_res=ref('')} end})
    end,
}
local reader={get=function(kind,key)
    assert(kind=='SPL')
    if key=='SPWI106' then return spl(1,5) end
    if key=='SPWI211' then return spl(2,2) end
end}
local roll=adapter.new(g,gate,reader)
local s=actor('mutami')
assert(not roll(s) and not next(globals) and not next(s.locals))
enabled=true
assert(not roll(nil) and not roll({}) and not roll(actor('ANYONE')) and not next(globals))
assert(roll(s) and s.locals.BGSE_BOOK_ROLLED==1)
local seed=globals.BGSE_BOOK_SEED
assert(seed>=1 and seed<2147483648 and seed==math.floor(seed))
assert(s.levels[0][1].m_spellId:get()=='SPWI112' and s.levels[0][1].m_flags==2)
assert(s.levels[0][2].m_spellId:get()=='SPWI106' and s.levels[0][2].m_flags==5)
assert(s.levels[1][2].m_spellId:get()=='SPWI212' and s.levels[1][2].m_flags==0)
assert(table.concat(quick,',')=='SPWI112:-1,SPWI106:1')
assert(not roll(s) and #quick==2)
local reload=adapter.new(g,gate,reader)
assert(not reload(s) and reload(actor('*UTAMI')) and globals.BGSE_BOOK_SEED==seed)
local saved=actor('*IANA')
saved.m_scriptName=ref('Tiana')
assert(not reload(saved) and not next(saved.locals))
saved.m_scriptName=ref('Diana')
assert(reload(saved))
groups=groups+1

-- 4. A missing binding or failed quick-list credit leaves the record intact
-- and permits a retry. Missing SPLs never cause additions.
local broken=actor('MUTAMI')
broken.m_memorizedSpellsMage=nil
assert(not roll(broken) and not next(broken.locals))
local retry=actor('MUTAMI')
local check=retry.CheckQuickLists
g.print=function() end
retry.CheckQuickLists=function(self,id,delta,a,b)
    if id.m_res:get()=='SPWI106' then error('no credit') end
    check(self,id,delta,a,b)
end
assert(not roll(retry) and not next(retry.locals) and retry.levels[0][2].m_spellId:get()=='SPWI112')
assert(quick[#quick]=='SPWI112:1')
retry.CheckQuickLists=check
assert(roll(retry))
local empty=actor('MUTAMI')
assert(adapter.new(g,gate,{get=function() end})(empty) and empty.levels[0][2].m_spellId:get()=='SPWI112')
groups=groups+1

-- 5. Screen is a difficulty slot, never a random pick. Restore the ordinary
-- spell only for the ward variant and only when the replacement is legal.
local ordinary={KYSUS='SPWI520',REZDAN='SPWI508',NAAMAN='SPWI508',DAVAEO='SPWI522',
    CYTHAN='SPWI503',KRYSTI='SPWI513',SHALDR='SPWI506',GALDOR='SPWI522',SEMAJ='SPWI513',KAHRK='SPWI503'}
local screen=spl(5,1)
screen.abilities[1].effects={{opcode=101,p2=58}}
local available={SPWI510=screen}
local book={[5]={'CORE','SPWI510','OTHER'}}
local function fifth(name,difficulty)
    return table.concat(books.roll(name,book,73,available,difficulty)[5],',')
end
for name,res in pairs(ordinary) do
    available[res]=spl(5,8)
    for difficulty=1,5 do
        assert(fifth(name,difficulty)=='CORE,'..(difficulty<4 and res or 'SPWI510')..',OTHER',name)
    end
end
available.SPWI503=spl(5,4)
assert(fifth('KAHRK',3)=='CORE,SPWI510,OTHER')
available.SPWI503=nil
assert(fifth('KAHRK',3)=='CORE,SPWI510,OTHER')
screen.casting={{opcode=214}}
assert(fifth('KYSUS',3)=='CORE,SPWI510,OTHER')
screen.casting={{opcode=206,res='SPWI513B'}}
screen.abilities[1].effects={}
assert(fifth('KYSUS',3)=='CORE,SPWI520,OTHER')
local options={m_nDifficultyLevel=3}
g.EngineGlobals={g_pBaldurChitin={m_pObjectGame={m_options=options}}}
local scale=adapter.new(g,gate,{get=function(_,key) return available[key] end})
local angelo=actor('*ALDOR')
angelo.levels[4]={{m_spellId=ref('SPWI510'),m_flags=1}}
angelo.m_scriptName=ref('Faldor')
assert(not scale(angelo) and not next(angelo.locals))
angelo.m_scriptName=ref('Galdor')
assert(scale(angelo) and angelo.levels[4][1].m_spellId:get()=='SPWI522')
for difficulty=3,4 do
    options.m_nDifficultyLevel=difficulty
    local mage=actor('*YSUS')
    mage.levels[4]={{m_spellId=ref('SPWI510'),m_flags=1}}
    assert(scale(mage) and mage.levels[4][1].m_spellId:get()==(difficulty==3 and 'SPWI520' or 'SPWI510'))
    assert(not scale(mage))
end
groups=groups+1
return groups
