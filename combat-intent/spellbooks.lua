-- One flex copy per listed level. Match by occurrence, not file position:
-- WeiDU can reverse the order of a level. Everything else is fixed, including
-- the first 'keep' copies of each named spell.
local rng=require('kernel.rng')
local M={}

local function flex(original,keep,...)
    return {original=original,keep=keep,choices={original,...}}
end

-- The installer stocks one screen. Below Hard, restore that slot's normal
-- spell before the first snapshot, so it also works during ordinary combat.
local function screen(normal)
    return {original='SPWI510',keep=0,choices={'SPWI510',normal},from=4}
end

M.POOLS={
    BASSIL={priest=true,
        [1]=flex('SPPR108',0,'SPPR102','SPPR113'),
        [2]=flex('SPPR201',0,'SPPR203','SPPR211','SPPR213')},
    MUTAMI={kit=0x80,
        [1]=flex('SPWI112',1,'SPWI106','SPWI118'),
        [2]=flex('SPWI212',1,'SPWI211','SPWI224','SPWI220')},
    DENAK={kit=0x80,[1]=flex('SPWI118',1,'SPWI112','SPWI102')},
    DIANA={kit=0x800,[1]=flex('SPWI112',1,'SPWI103','SPWI118')},
    BRENDA={kit=0x1000,[1]=flex('SPWI119',1,'SPWI112','SPWI118')},
    LASALA={kit=0x2000,[1]=flex('SPWI112',1,'SPWI103','SPWI116')},
    KAHRK={kit=0x800,
        [1]=flex('SPWI112',1,'SPWI118','SPWI103'),
        [2]=flex('SPWI212',1,'SPWI204','SPWI226'),[5]=screen('SPWI503')},
    LENDAR={kit=0x800,[1]=flex('SPWI112',1,'SPWI103','SPWI118')},
    OGREMA02={[1]=flex('SPWI112',1,'SPWI103','SPWI118')},
    PRAT={[1]=flex('SPWI102',0,'SPWI114','SPWI118')},
    SAKUL={[1]=flex('SPWI121',1,'SPWI112','SPWI118')},
    CYTHAN={kit=0x800,[1]=flex('SPWI112',1,'SPWI118','SPWI103'),[5]=screen('SPWI503')},
    NARCIL={[1]=flex('SPWI122',1,'SPWI112','SPWI118')},
    KYSUS={kit=0x80,[5]=screen('SPWI520')},
    REZDAN={kit=0x200,[5]=screen('SPWI508')},
    NAAMAN={kit=0x200,[5]=screen('SPWI508')},
    DAVAEO={kit=0x800,[5]=screen('SPWI522')},
    KRYSTI={[5]=screen('SPWI513')},
    SHALDR={kit=0x1000,[5]=screen('SPWI506')},
    GALDOR={[5]=screen('SPWI522')},
    SEMAJ={kit=0x80,[5]=screen('SPWI513')},
}

-- The explicit school rules apply even when a replacement SPL omits its
-- exclusion mask. The installed SPL can exclude further kits or classes.
local forbidden={
    [0x80]={[3]=true}, [0x200]={[6]=true}, [0x800]={[2]=true,[4]=true},
    [0x1000]={[5]=true}, [0x2000]={[1]=true,[7]=true},
}
local function bit(mask,flag) return math.floor(mask/flag)%2==1 end
local function legal(pool,level,spell)
    if type(spell)~='table' or spell.level~=level or spell.spellType~=(pool.priest and 2 or 1)
        or type(spell.abilities)~='table' or not spell.abilities[1] then return false end
    local mask=spell.exclusion or 0
    -- Bassilus is a chaotic evil cleric.
    if pool.priest then return not (bit(mask,0x40000000) or bit(mask,1) or bit(mask,2)) end
    local kit=pool.kit
    return not kit or not (bit(mask,kit) or forbidden[kit][spell.school])
end

-- The same resref can be the Spell Immunity selector on other installs.
local function realScreen(spell)
    if not (spell and spell.abilities and spell.abilities[1]) then return false end
    local ward,selector=false,false
    local function scan(effects)
        for _,fx in ipairs(effects or {}) do
            if fx.opcode==214 then selector=true end
            if (fx.opcode==101 and fx.p2==58) or
                (fx.opcode==206 and (fx.res=='SPWI513B' or fx.res=='CBHDSRM')) then ward=true end
        end
    end
    scan(spell.casting)
    for _,ability in ipairs(spell.abilities) do scan(ability.effects) end
    return ward and not selector
end

-- Independent streams: a missing candidate or exhausted slot on one level
-- cannot shift another roll. All integer products fit exactly in doubles.
local function pick(seed,cre,level,index,n)
    local value=seed
    for i=1,#cre do value=(value*257+cre:byte(i))%2147483647 end
    value=(value*257+level*31+index)%2147483646
    return rng.new(value+1):nextInt(1,n)
end

-- book[level] is an array of resrefs, available[resref] a parsed SPL.
-- No changes to the input, no invented records, no dependence on pairs order.
function M.roll(cre,book,seed,available,difficulty)
    local pool=M.POOLS[cre]
    local result={}
    for level,slots in pairs(book) do
        local rule=pool and pool[level]
        local copies=0
        result[level]={}
        for i,res in ipairs(slots) do
            result[level][i]=res
            if rule and rule.original==res then
                copies=copies+1
                if rule.from then
                    local normal=rule.choices[2]
                    if copies==1 and difficulty and difficulty<rule.from and realScreen(available[res])
                        and legal(pool,level,available[normal]) then result[level][i]=normal end
                elseif copies==rule.keep+1 then
                    local options={}
                    for _,name in ipairs(rule.choices) do
                        if legal(pool,level,available[name]) then options[#options+1]=name end
                    end
                    if #options>0 then result[level][i]=options[pick(seed,cre,level,i,#options)] end
                end
            end
        end
    end
    return result
end

return M
