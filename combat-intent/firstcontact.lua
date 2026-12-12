-- Off-screen first-contact perception and honest survival reflexes (Challenge Mode #15, Phase 1).
-- Pure policy logic: zero engine calls, zero damage reduction, zero player cast blocks.
-- Enforces the Permanent First-Contact Seal so fast wake-ups apply at most once per creature before
-- combat begins and never trigger again during skirmishes or kiting.
local targeting=require('combat-intent.targeting')
local M={}

M.CONFIG={
    reactionTicks=3,
    windowTicks=30,
    sightRange=448,
    chorusCount=3,
    chorusWindowTicks=30,
    chorusEarshot=680,
    groupRadius=320,
    hostileNearMargin=160,
    threatMargin=48,
    stepMargin=24,
    maxStepWalk=360,
}

M.RAGE_INNATES={'C0BER#00','SPCL321','SPIN117'}
M.POTION_GROUPS={
    {fireOnly=false,resrefs={'POTN35','DW#PTN35'}},
    {fireOnly=false,resrefs={'POTN34','DW#PTN34'}},
    {fireOnly=false,resrefs={'POTN33','DW#PTN33'}},
    {fireOnly=true,resrefs={'POTN02','DW#PTN02'}},
    {fireOnly=false,resrefs={'POTN11','DW#PTN11'}},
}

local function number(v) return type(v)=='number' and v==v and v>-math.huge and v<math.huge end
local function list(t) return type(t)=='table' and t or {} end
local function upper(s) return type(s)=='string' and s:upper() or '' end

local function config(custom)
    if type(custom)~='table' then return M.CONFIG end
    local out={}
    for k,v in pairs(M.CONFIG) do out[k]=custom[k]~=nil and custom[k] or v end
    return out
end

local function reachesFoes(role)
    if type(role)~='table' or type(role.who)~='table' then return false end
    local who=role.who
    if who.target==true or who.point==true or who.everyone==true then return true end
    if who.area==true then
        local f=role.filters
        return type(f)~='table' or f.enemies==true or f.all==true or f.allies~=true
    end
    return false
end

-- Whether a classified spell (combat-intent/spells.lua) is offensive for off-screen first-contact.
-- Pure buffs, heals, summons, unlocks, and invisibility-only detection (Oracle, True Seeing,
-- Wizard Eye) return false so honest scouting and buffing never wake unengaged encounters.
function M.isOffensiveSpell(spell)
    if type(spell)~='table' or type(spell.roles)~='table' then return false end
    local r=spell.roles
    if reachesFoes(r.damage) or reachesFoes(r.disable) or reachesFoes(r.debuff) then return true end
    local rem=r.removal
    if reachesFoes(rem) and type(rem.kinds)=='table' then
        for kind,on in pairs(rem.kinds) do
            if on==true and kind~='invisibility' then return true end
        end
    end
    return false
end

function M.isSealed(actor)
    if type(actor)~='table' then return true end
    return actor.sealed==true or (number(actor.fcLocal) and actor.fcLocal>=1)
end

function M.inInitialWindow(sealTick,tick,custom)
    if not number(sealTick) or not number(tick) or tick<sealTick then return false end
    return (tick-sealTick)<=config(custom).windowTicks
end

local function baseEligible(actor,context)
    if type(actor)~='table' or actor.alive~=true or actor.hooked~=true then return false end
    if M.isSealed(actor) then return false end
    if type(context)=='table' and context.cutscene==true then return false end
    return true
end

function M.canWakeHostile(actor,context)
    if not baseEligible(actor,context) then return false end
    return number(actor.ea) and actor.ea>=200 and actor.ea~=254
end

function M.canWakeNeutral(actor,context)
    if not baseEligible(actor,context) then return false end
    if actor.ea~=128 then return false end
    if number(actor.minHp) and actor.minHp>0 then return false end
    if type(context)=='table' and context.hostileNearTarget==true then return false end
    return true
end

local function sideKey(actor,context)
    if M.canWakeHostile(actor,context) then return 'evil' end
    if M.canWakeNeutral(actor,context) then return 'neutral' end
    return nil
end

function M.threatens(attack,actor,custom)
    if type(attack)~='table' or type(actor)~='table' then return false end
    if attack.targetId~=nil and actor.id~=nil and attack.targetId==actor.id then return true end
    if type(attack.dest)=='table' then
        local radius=number(attack.radius) and math.max(0,attack.radius) or 0
        return targeting.distance(actor,attack.dest)<=radius+config(custom).threatMargin
    end
    return false
end

function M.collectGroup(seeds,candidates,context,custom)
    local cfg=config(custom)
    local chosen,out={},{}
    for _,seed in ipairs(list(seeds)) do
        local sSide=sideKey(seed,context)
        if sSide then
            if seed.id~=nil and not chosen[seed.id] then
                chosen[seed.id]=true
                out[#out+1]=seed
            end
            for _,cand in ipairs(list(candidates)) do
                if cand.id~=nil and not chosen[cand.id] and sideKey(cand,context)==sSide then
                    if targeting.distance(seed,cand)<=cfg.groupRadius then
                        chosen[cand.id]=true
                        out[#out+1]=cand
                    end
                end
            end
        end
    end
    table.sort(out,function(a,b) return a.id<b.id end)
    return out
end

local function blastOf(attack)
    if type(attack)~='table' or type(attack.dest)~='table' then return nil end
    return {x=attack.dest.x,y=attack.dest.y,radius=number(attack.radius) and math.max(0,attack.radius) or 0,
        fire=attack.fire==true}
end

-- Synchronized chorus windup earshot: 3+ distinct good-side casters winding up offensive casts
-- within chorusWindowTicks and chorusEarshot (680 px) of an eligible threatened group.
function M.evaluateChorus(casts,candidates,context,tick,custom)
    if not number(tick) then return {} end
    local cfg=config(custom)
    local active,casters,distinct={}, {}, 0
    for _,c in ipairs(list(casts)) do
        if type(c)=='table' and c.offensive==true and c.doorBlocked~=true and number(c.tick) then
            local age=tick-c.tick
            if age>=0 and age<=cfg.chorusWindowTicks then
                active[#active+1]=c
                if c.casterId~=nil and not casters[c.casterId] then
                    casters[c.casterId]=true
                    distinct=distinct+1
                end
            end
        end
    end
    if distinct<cfg.chorusCount then return {} end
    local seeds,blastById,clueById={},{},{}
    for _,cand in ipairs(list(candidates)) do
        if cand.id~=nil and sideKey(cand,context) then
            local hearCast,nearestDist=nil,math.huge
            for _,c in ipairs(active) do
                if type(c.origin)=='table' then
                    local d=targeting.distance(cand,c.origin)
                    if d<=cfg.chorusEarshot and M.threatens(c,cand,cfg) and d<nearestDist then
                        nearestDist=d
                        hearCast=c
                    end
                end
            end
            if hearCast then
                seeds[#seeds+1]=cand
                clueById[cand.id]=hearCast.origin
                blastById[cand.id]=blastOf(hearCast)
            end
        end
    end
    if #seeds==0 then return {} end
    local group=M.collectGroup(seeds,candidates,context,cfg)
    local out={}
    for _,m in ipairs(group) do
        local clue=clueById[m.id]
        local blast=blastById[m.id]
        if not clue then
            local bestD=math.huge
            for _,seed in ipairs(seeds) do
                local d=targeting.distance(m,seed)
                if d<bestD then
                    bestD=d
                    clue=clueById[seed.id]
                    blast=blast or blastById[seed.id]
                end
            end
        end
        out[#out+1]={id=m.id,wakeTick=tick+cfg.reactionTicks,turnHostile=(m.ea==128),reason='chorus',
            clue=clue,blast=blast}
    end
    return out
end

-- Mid-air projectile sight: an in-flight offensive projectile entering 448 px LoS of an eligible
-- viewer alerts all threatened members of its group and wakes the group after reactionTicks (3 = 0.2s).
function M.evaluateProjectile(proj,candidates,context,tick,custom)
    if type(proj)~='table' or proj.offensive~=true or not number(tick) then return {} end
    local cfg=config(custom)
    local viewers={}
    for _,cand in ipairs(list(candidates)) do
        if cand.id~=nil and sideKey(cand,context) then
            local sees=cand.seesProjectile
            if sees==nil and type(proj.pos)=='table' then
                sees=targeting.distance(cand,proj.pos)<=cfg.sightRange
            end
            if sees==true then viewers[#viewers+1]=cand end
        end
    end
    if #viewers==0 then return {} end
    local seeds,seenSeed={},{}
    for _,viewer in ipairs(viewers) do
        local vSide=sideKey(viewer,context)
        for _,cand in ipairs(list(candidates)) do
            if cand.id~=nil and not seenSeed[cand.id] and sideKey(cand,context)==vSide then
                if (cand.id==viewer.id or targeting.distance(viewer,cand)<=cfg.groupRadius) and M.threatens(proj,cand,cfg) then
                    seenSeed[cand.id]=true
                    seeds[#seeds+1]=cand
                end
            end
        end
    end
    if #seeds==0 then return {} end
    local group=M.collectGroup(seeds,candidates,context,cfg)
    local blast=blastOf(proj)
    local out={}
    for _,m in ipairs(group) do
        out[#out+1]={id=m.id,wakeTick=tick+cfg.reactionTicks,turnHostile=(m.ea==128),reason='projectile',
            clue=proj.origin,blast=blast}
    end
    return out
end

local function hasUsableUses(item)
    if type(item)~='table' then return false end
    if number(item.uses) then return item.uses>0 end
    if type(item.uses)=='table' then
        for _,u in ipairs(item.uses) do if number(u) and u>0 then return true end end
        return false
    end
    return true
end

-- 3-tier honest survival reflex upon first-contact wake:
-- dull: nothing; normal: own real prebuffs + defensive innate/potion (no dodge step);
-- clever: own real prebuffs + defensive innate/potion + at most 1 radial step out of AoE blast.
function M.defensiveReflex(actor,items,innates,blast,custom)
    if type(actor)~='table' or actor.wit=='dull' then
        return {prebuff=false,action=nil,step=nil}
    end
    local cfg=config(custom)
    local action=nil
    if actor.casting~=true and actor.family~='mage' and actor.family~='priest' then
        local readyInnates={}
        for _,row in ipairs(list(innates)) do
            if type(row)=='string' then readyInnates[upper(row)]=true
            elseif type(row)=='table' and (not number(row.ready) or row.ready>0) then
                readyInnates[upper(row.resref)]=true
            end
        end
        for _,res in ipairs(M.RAGE_INNATES) do
            if readyInnates[res] then
                action={kind='innate',resref=res}
                break
            end
        end
        if not action then
            local carried={}
            for _,it in ipairs(list(items)) do
                if type(it)=='string' then carried[upper(it)]=true
                elseif type(it)=='table' and hasUsableUses(it) then
                    carried[upper(it.resref)]=true
                end
            end
            local isFire=type(blast)=='table' and blast.fire==true
            for _,group in ipairs(M.POTION_GROUPS) do
                if not group.fireOnly or isFire then
                    for _,res in ipairs(group.resrefs) do
                        if carried[res] then
                            action={kind='potion',resref=res}
                            break
                        end
                    end
                    if action then break end
                end
            end
        end
    end
    local step=nil
    local canStep=(actor.wit=='clever') and (actor.group==nil or actor.group=='high')
    if canStep and actor.casting~=true and not action and type(blast)=='table' then
        local radius=number(blast.radius) and blast.radius or 0
        if radius>0 and number(actor.x) and number(actor.y) and number(blast.x) and number(blast.y) then
            local dx=actor.x-blast.x
            local dy=(actor.y-blast.y)*4/3
            local d=math.sqrt(dx*dx+dy*dy)
            local want=radius+cfg.stepMargin
            if d<want and (want-d)<=cfg.maxStepWalk then
                local ux,uy=-1,0
                if d>=1e-3 then ux,uy=dx/d,dy/d end
                step={
                    x=math.max(0,math.floor(blast.x+ux*want+0.5)),
                    y=math.max(0,math.floor((blast.y*4/3+uy*want)*3/4+0.5)),
                }
            end
        end
    end
    return {prebuff=true,action=action,step=step}
end

return M
