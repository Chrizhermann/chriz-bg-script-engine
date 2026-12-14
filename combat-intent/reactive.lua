-- Phase 2 Reactive AI pure policy module (REACTIVE-01):
-- Incoming area projectile dodge/shield/isolation, party burst-buff counters, and
-- leader-commanded anti-AoE spacing bias. Plain scalar inputs only; zero EEex or native calls.
local targeting=require('combat-intent.targeting')
local ids=require('combat-intent.ids')
local threat=require('combat-intent.threat')
local defence=require('combat-intent.defence')
local care=require('combat-intent.care')
local weapons=require('combat-intent.weapons')
local zones=require('combat-intent.zones')
local search=require('combat-intent.search')
local M={}

M.ROUND=6
M.ticksPerSecond=15
M.DEFAULT_DELAY={mastermind=0.45,clever=0.85}
M.BURST_DELAY={mastermind=0.5,clever=0.75}
M.VALID_REFLEX={none=true,dull=true,normal=true,clever=true,mastermind=true}
M.abortHpShare=0.65
M.cleverRimShare=0.55
M.minThreatWorth=0.08
M.preImpactWorth=0.25
M.preImpactSaveFloor=0.15
M.splashRadiusMargin=32
M.dodgeCooldown=20
M.burstCooldown=28
M.burstRange=240
M.burstThreatRange=160
M.spacingWeight=0.06
M.spacingStepWorth=0.08

local function number(v) return type(v)=='number' and v==v and v>-math.huge and v<math.huge end
local function clamp(v,a,b) if v<a then return a elseif v>b then return b end return v end
local function list(t) return type(t)=='table' and t or {} end
local function copyTable(t)
    local c={}
    for k,v in pairs(type(t)=='table' and t or {}) do c[k]=type(v)=='table' and copyTable(v) or v end
    return c
end

-- Effective reflex tier: orders.reflex override if set, else mind.wit ('none' for mindless/dull/normal).
function M.reflex(input)
    local mind=type(input)=='table' and input.mind or nil
    local orders=type(input)=='table' and type(input.orders)=='table' and input.orders or nil
    if orders and M.VALID_REFLEX[orders.reflex] then
        if orders.reflex=='dull' or orders.reflex=='normal' then return 'none',true end
        return orders.reflex,true
    end
    if type(mind)~='table' or mind.painless==true then return 'none',false end
    if mind.wit=='mastermind' or mind.wit=='clever' then return mind.wit,false end
    return 'none',false
end

-- Human reaction delay in seconds for projectile reactions (never tick-0).
function M.reactionDelay(tier,input)
    local _,overridden=M.reflex(input)
    local mind=type(input)=='table' and input.mind or nil
    if not overridden and type(mind)=='table' and number(mind.projectileReactionDelay) and
        mind.projectileReactionDelay>=0 and mind.projectileReactionDelay<10 then
        return mind.projectileReactionDelay
    end
    return M.DEFAULT_DELAY[tier] or 99
end

local function onCooldown(input)
    return number(input.reactiveCooldownUntil) and number(input.tick) and input.tick<input.reactiveCooldownUntil
end

local function hasWeaponWard(actor)
    if type(actor)~='table' then return false end
    if actor.weaponWard==true then return true end
    for _,p in ipairs(list(actor.protections)) do
        if type(p)=='table' and p.opcode==120 then return true end
    end
    return false
end

-- Safe point outside center+clearRadius along the ray away from center (or 8 compass directions),
-- avoiding active hurt zones (zones.blocksPoint).
local function safePointAway(input,self,center,clearRadius)
    if not number(self.x) or not number(self.y) or not number(center.x) or not number(center.y) then return nil end
    local dx,dy=self.x-center.x,(self.y-center.y)*4/3
    local d=math.sqrt(dx*dx+dy*dy)
    local dirs={}
    if d>1e-6 then dirs[1]={dx/d,dy/d} end
    for k=0,7 do dirs[#dirs+1]={math.cos(k*math.pi/4),math.sin(k*math.pi/4)} end
    local distNeeded=clearRadius+zones.margin
    local best,bestWalk
    for _,v in ipairs(dirs) do
        local p={x=math.floor(center.x+v[1]*distNeeded+0.5),y=math.floor(center.y+v[2]*distNeeded*3/4+0.5)}
        if p.x>=0 and p.y>=0 and not zones.blocksPoint(input,p) then
            local walkDist=targeting.distance(self,p)
            if not best or walkDist<bestWalk then best,bestWalk=p,walkDist end
        end
    end
    return best,bestWalk
end

-- Expected net damage from a harm.spread array.
local function expectedFromSpread(spread)
    if type(spread)~='table' then return nil end
    local exp=0
    for i=2,#spread do exp=exp+(i-1)*spread[i] end
    return exp
end

-- Clone actor with candidate defensive shield applied for zones.hit pre-impact evaluation.
local function withShield(self,gives,shield)
    local c=copyTable(self)
    c.resist=copyTable(self.resist)
    for label,v in pairs(list(shield.resist)) do
        if number(v) then c.resist[label]=math.max(number(c.resist[label]) and c.resist[label] or 0,v) end
    end
    c.mr=math.max(number(self.mr) and self.mr or 0,number(shield.mr) and shield.mr or 0)
    if number(shield.saves) and shield.saves~=0 and type(c.saves)=='table' then
        for k,v in pairs(c.saves) do if number(v) then c.saves[k]=v-shield.saves end end
    end
    if type(c.protections)~='table' then c.protections={} end
    local p=type(gives)=='table' and type(gives.protection)=='table' and gives.protection or nil
    if p then
        local function addProt(op,p1,p2,res) c.protections[#c.protections+1]={opcode=op,p1=p1,p2=p2,res=res} end
        local imm=type(p.immuneBy)=='table' and p.immuneBy or {}
        for lvl in pairs(list(imm.levels)) do addProt(102,lvl,0) end
        for op in pairs(list(imm.opcodes)) do addProt(101,0,op) end
        for sch in pairs(list(imm.schools)) do addProt(204,0,sch) end
        for sec in pairs(list(imm.secondaries)) do addProt(205,0,sec) end
        for pr in pairs(list(imm.projectiles)) do addProt(83,0,pr) end
        for res in pairs(list(imm.spells)) do addProt(206,0,0,res) end
        for lvl,cnt in pairs(type(p.deflectBy)=='table' and list(p.deflectBy.levels) or {}) do addProt(201,cnt,lvl) end
        for lvl,cnt in pairs(type(p.bounceBy)=='table' and list(p.bounceBy.levels) or {}) do addProt(200,cnt,lvl) end
        for lvl,cnt in pairs(type(p.trapBy)=='table' and list(p.trapBy.levels) or {}) do addProt(259,cnt,lvl) end
    end
    return c
end

-- Pick best pre-impact fast defence or healing potion that completes before timeToImpact.
local function bestPreImpactCounter(input,proj,worth,netHarm)
    local self=input.frame.self
    if number(self.aura) and self.aura>0 then return nil end
    local hp=number(self.hp) and self.hp>0 and self.hp or 1
    local maxHp=number(self.maxHp) and self.maxHp>0 and self.maxHp or hp
    local killBonus=number(input.mind.killBonus) and input.mind.killBonus or 0
    local economy=number(input.mind.economy) and input.mind.economy or 1
    local z={spell=proj.spell,side=proj.side or 'enemy',filter=proj.filter or (type(proj.spell)=='table' and type(proj.spell.area)=='table' and proj.spell.area.filter)}
    local best
    local function tryCandidate(resref,effect,level,speed,isItem)
        local actSec=(number(speed) and speed or 0)*defence.speedSeconds
        if actSec>=proj.timeToImpact then return end
        local cost=economy*defence.costPerLevel*level
        local saved=0
        local kind='defence'
        local gives=defence.defence(effect)
        if gives then
            local shield=defence.shield(gives)
            if type(proj.spell)=='table' then
                local afterActor=withShield(self,gives,shield)
                local afterWorth,afterStopped=zones.hit(input,z,afterActor)
                if afterStopped==math.huge or afterStopped>=1 then saved=worth
                else saved=math.max(0,worth-afterWorth) end
                if shield.invisible and proj.pointTargeted==false then saved=math.max(saved,worth*0.5) end
            elseif shield.invisible or shield.sanctuary or (shield.mirror or 0)>0 or (shield.stoneskin or 0)>0 then
                saved=worth*0.5
            end
        end
        if saved<=0 then
            local heal=care.care(effect)
            if heal and heal.heal and netHarm>=0.45*hp then
                local healed=care.healed(heal.heal,self)
                if healed>0 then
                    local survivesBefore=hp>netHarm
                    local survivesAfter=(hp+healed)>netHarm
                    saved=math.min(healed,netHarm)/maxHp+((not survivesBefore and survivesAfter) and killBonus or 0)
                    kind='heal'
                end
            end
        end
        if saved<M.preImpactSaveFloor then return end
        local score=saved-cost
        if score>0 and (not best or score>best.score) then
            best={resref=resref,kind=kind,mode='self',self=true,worth=saved,cost=cost,score=score,
                hits={self.id},slack=0,speed=number(speed) and speed or 0,use=isItem or nil,
                preImpact=true,reactiveCooldown=M.dodgeCooldown,reason='pre-impact-counter'}
        end
    end
    for _,it in ipairs(list(input.items)) do
        if type(it)=='table' and type(it.resref)=='string' then
            for _,ab in ipairs(list(it.abilities)) do
                local effect=type(ab)=='table' and ab.effect
                if type(effect)=='table' and effect.target~='point' and (not number(ab.uses) or ab.uses>0) then
                    local spd=number(ab.speed) and ab.speed or (number(effect.speed) and effect.speed or 0)
                    tryCandidate(it.resref,effect,defence.itemLevel,spd,true)
                    break
                end
            end
        end
    end
    for _,row in ipairs(list(input.spells)) do
        if type(row)=='table' and number(row.ready) and row.ready>0 and row.usable and type(row.spell)=='table' and
            (row.spell.target=='self' or row.spell.target=='creature') then
            local lvl=number(row.level) and row.level or (number(row.spell.level) and row.spell.level or 1)
            local spd=number(row.spell.speed) and row.spell.speed or 0
            tryCandidate(row.resref,row.spell,lvl,spd,false)
        end
    end
    return best
end

-- Step away from nearby allied casters when carrying a target-tracking AoE projectile.
local function splashIsolation(input,proj,worth)
    if proj.pointTargeted~=false then return nil end
    local self=input.frame.self
    if self.rooted==true or not number(self.x) or not number(self.y) then return nil end
    local cx,cy,n=0,0,0
    for _,ally in ipairs(list(input.frame.allies)) do
        if type(ally)=='table' and ally.id~=self.id and targeting.alive(ally) and not targeting.charmed(ally) and
            ids.caster(ally) and targeting.distance(self,ally)<=proj.radius+M.splashRadiusMargin then
            cx,cy,n=cx+ally.x,cy+ally.y,n+1
        end
    end
    if n==0 then return nil end
    local center={x=cx/n,y=cy/n}
    local dx,dy=self.x-center.x,(self.y-center.y)*4/3
    local d=math.sqrt(dx*dx+dy*dy)
    local ux,uy=d>1e-6 and dx/d or -1,d>1e-6 and dy/d or 0
    local distNeeded=proj.radius+zones.margin
    local pt={x=math.max(0,math.floor(center.x+ux*distNeeded+0.5)),
        y=math.max(0,math.floor(center.y+uy*distNeeded*3/4+0.5))}
    if zones.blocksPoint(input,pt) or targeting.distance(self,pt)<16 then
        pt=safePointAway(input,self,center,proj.radius)
    end
    if not pt then return nil end
    local walkDist=targeting.distance(self,pt)
    local speed=number(self.speed) and self.speed>0 and self.speed or zones.walkSpeed
    local walk=walkDist/speed
    return {resref='ISOLATE',kind='dodge',mode='point',point=pt,isolate=true,
        worth=worth*0.5,cost=0,score=worth*0.5,hits={},slack=0,speed=0,walk=walk,
        reactiveCooldown=M.dodgeCooldown,reason='splash-isolation'}
end

-- Evaluate incoming in-flight area projectiles (REACTIVE-01 §4.2A).
function M.evaluateProjectiles(input)
    if type(input)~='table' or type(input.frame)~='table' or type(input.frame.self)~='table' or type(input.mind)~='table' then
        return nil
    end
    if input.mind.reactiveProjectiles==false then return nil end
    local listIn=type(input.inFlight)=='table' and input.inFlight or (type(input.projectiles)=='table' and input.projectiles or nil)
    if type(listIn)~='table' or #listIn==0 then return nil end
    local tier=M.reflex(input)
    if tier~='clever' and tier~='mastermind' then return nil end
    if onCooldown(input) then return nil end
    local delay=M.reactionDelay(tier,input)
    local self=input.frame.self
    local hp=number(self.hp) and self.hp>0 and self.hp or 1
    local maxHp=number(self.maxHp) and self.maxHp>0 and self.maxHp or hp
    local realSpeed=number(self.speed) and self.speed>0 and self.speed or nil
    local castingLeft=number(self.castingRemaining) and self.castingRemaining>0 and self.castingRemaining or nil
    local bestChoice
    for _,proj in ipairs(listIn) do
        if type(proj)=='table' and number(proj.elapsedSeconds) and proj.elapsedSeconds>=delay and
            number(proj.timeToImpact) and proj.timeToImpact>0 and number(proj.radius) and proj.radius>0 then
            local dest=proj.dest or (number(proj.destX) and number(proj.destY) and {x=proj.destX,y=proj.destY}) or
                (number(proj.x) and number(proj.y) and {x=proj.x,y=proj.y})
            if proj.pointTargeted==false and proj.targetId==self.id and number(self.x) and number(self.y) then
                dest={x=self.x,y=self.y}
            end
            if dest and number(dest.x) and number(dest.y) then
                local dist=targeting.distance(self,dest)
                local hitsSelf=(proj.pointTargeted==false and proj.targetId==self.id) or dist<=proj.radius
                if hitsSelf then
                    local worth,netHarm=0,0
                    if type(proj.spell)=='table' then
                        local w,stopped,_,spread=zones.hit(input,{spell=proj.spell,side=proj.side or 'enemy',
                            filter=proj.filter or (type(proj.spell.area)=='table' and proj.spell.area.filter)},self)
                        if stopped~=math.huge and stopped<1 and w>0 then
                            worth=w
                            netHarm=expectedFromSpread(spread) or (w*maxHp)
                        end
                    elseif number(proj.expectedHarm) then
                        netHarm=proj.expectedHarm
                        worth=netHarm/maxHp
                    end
                    if worth>=M.minThreatWorth or netHarm>=M.minThreatWorth*hp then
                        if castingLeft then
                            -- Finish winning casts; abort ONLY for mastermind under near-lethal point-targeted blast.
                            if castingLeft<proj.timeToImpact then return nil end
                            if tier=='mastermind' and netHarm>=M.abortHpShare*hp and proj.pointTargeted==true and
                                realSpeed and self.rooted~=true then
                                local clearDist=math.max(0,proj.radius+16-dist)
                                local walkSec=clearDist/realSpeed
                                if walkSec<proj.timeToImpact then
                                    local pt=safePointAway(input,self,dest,proj.radius)
                                    if pt then
                                        local opt={resref='DODGE',kind='dodge',mode='point',point=pt,abortCast=true,
                                            worth=worth,cost=0,score=worth,hits={},slack=0,speed=0,walk=walkSec,
                                            reactiveCooldown=M.dodgeCooldown,reason='emergency-abort-dodge'}
                                        if not bestChoice or opt.score>bestChoice.score then bestChoice=opt end
                                    end
                                end
                            end
                        else
                            local dodged=false
                            if proj.pointTargeted==true and self.rooted~=true then
                                local speed=realSpeed or zones.walkSpeed
                                local clearDist=math.max(0,proj.radius+16-dist)
                                local walkSec=clearDist/speed
                                local isHasted=targeting.has(self.state,targeting.STATE.hasted) or
                                    self.hasted==true or self.improvedHaste==true
                                local canRim=(tier=='mastermind') or (tier=='clever' and isHasted and dist>=M.cleverRimShare*proj.radius)
                                if canRim and walkSec<proj.timeToImpact then
                                    local pt=safePointAway(input,self,dest,proj.radius)
                                    if pt then
                                        local opt={resref='DODGE',kind='dodge',mode='point',point=pt,
                                            worth=worth,cost=0,score=worth,hits={},slack=0,speed=0,walk=walkSec,
                                            reactiveCooldown=M.dodgeCooldown,reason='rim-dodge'}
                                        if not bestChoice or opt.score>bestChoice.score then bestChoice=opt end
                                        dodged=true
                                    end
                                end
                            end
                            if not dodged then
                                local counter=(tier=='mastermind' or worth>=M.preImpactWorth or netHarm>=0.30*hp) and
                                    bestPreImpactCounter(input,proj,worth,netHarm) or nil
                                local iso=not counter and splashIsolation(input,proj,worth) or nil
                                local cand=counter or iso
                                if cand and (not bestChoice or cand.score>bestChoice.score) then bestChoice=cand end
                            end
                        end
                    end
                end
            end
        end
    end
    return bestChoice
end

-- Evaluate party burst-buff counters (Whirlwind, Kai, Enrage, Improved Haste; REACTIVE-01 §4.2B).
-- Returns: disengageOption (or nil), burstTargets (map enemyId -> burstKind) for counter-spell boosts.
function M.evaluateBurst(input)
    if type(input)~='table' or type(input.frame)~='table' or type(input.frame.self)~='table' or type(input.mind)~='table' then
        return nil,{}
    end
    local mind=input.mind
    if mind.reactiveBurstCounters==false then return nil,{} end
    local tier=M.reflex(input)
    if tier~='clever' and tier~='mastermind' then return nil,{} end
    local delay=M.BURST_DELAY[tier] or 0.75
    local self=input.frame.self
    local observed,closeMelee={},{}
    for _,e in ipairs(list(input.frame.enemies)) do
        if type(e)=='table' and targeting.alive(e) and not targeting.disabled(e) and type(e.burst)=='table' and
            number(e.burst.elapsedSeconds) and e.burst.elapsedSeconds>=delay then
            local kind=e.burst.kind or (e.burst.whirlwind and 'whirlwind') or (e.burst.kai and 'kai') or
                (e.burst.enrage and 'enrage') or (e.burst.improvedHaste and 'improvedHaste') or 'burst'
            observed[e.id]=kind
            if not threat.attack(e).ranged and targeting.distance(self,e)<=M.burstThreatRange then
                closeMelee[#closeMelee+1]=e
            end
        end
    end
    if next(observed)==nil then return nil,observed end
    -- Frontline fighters (mind.alwaysAttack) always stand and fight (never kite HLAs).
    if mind.alwaysAttack==true or tier~='mastermind' or #closeMelee==0 then return nil,observed end
    -- Only unwarded mastermind casters/archers (skins <= 0, no weapon ward) may disengage/teleport.
    local skins=number(self.skins) and self.skins or 0
    if skins>0 or hasWeaponWard(self) then return nil,observed end
    if onCooldown(input) or self.rooted==true or (number(self.castingRemaining) and self.castingRemaining>0) then
        return nil,observed
    end
    -- Try teleport escape first if available and aura is free, else bounded step away.
    local aura=number(self.aura) and self.aura>0 and self.aura or 0
    local cx,cy,n=0,0,0
    for _,e in ipairs(closeMelee) do
        if number(e.x) and number(e.y) then cx,cy,n=cx+e.x,cy+e.y,n+1 end
    end
    if n==0 then return nil,observed end
    local center={x=cx/n,y=cy/n}
    local pt,walkDist=safePointAway(input,self,center,M.burstThreatRange+64)
    if pt and type(input.teleports)=='table' and #input.teleports>0 and aura<=0.5 then
        local chosen
        for _,o in ipairs(input.teleports) do
            if type(o)=='table' and type(o.resref)=='string' and number(o.range) and o.range>0 then
                local gap=(o.innate and search.jumpGap or search.jumpSlotGap)*M.ticksPerSecond
                local recent=number(input.jumped) and not (number(input.tick) and input.tick-input.jumped>=gap)
                if not recent and (not chosen or (o.innate and not chosen.innate) or
                    ((o.innate==chosen.innate) and (o.level or 9)<(chosen.level or 9))) then
                    chosen=o
                end
            end
        end
        if chosen then
            local at=pt
            if walkDist>chosen.range then
                local k=chosen.range/walkDist
                at={x=math.floor(self.x+(pt.x-self.x)*k+0.5),y=math.floor(self.y+(pt.y-self.y)*k+0.5)}
            end
            if at.x>=0 and at.y>=0 and not zones.blocksPoint(input,at) and
                weapons.meleeAt(input.frame,at)<weapons.meleeAt(input.frame,self) then
                return {resref=chosen.resref,kind='teleport',mode='point',point=at,worth=0.65,cost=0,score=0.65,
                    hits={},slack=0,speed=number(chosen.speed) and chosen.speed or 0,innate=chosen.innate,
                    reactiveCooldown=M.burstCooldown,reason='burst-disengage'},observed
            end
        end
    end
    if pt and weapons.meleeAt(input.frame,pt)<weapons.meleeAt(input.frame,self) then
        local speed=number(self.speed) and self.speed>0 and self.speed or zones.walkSpeed
        return {resref='DISENGAGE',kind='kite',mode='point',point=pt,worth=0.55,cost=0,score=0.55,
            hits={},slack=0,speed=0,walk=math.min(4,walkDist/speed),
            reactiveCooldown=M.burstCooldown,reason='burst-disengage'},observed
    end
    return nil,observed
end

-- Counter-spell priority bonus against an enemy with an observed burst buff (clever/mastermind casters).
function M.burstBonus(input,option,bursts)
    if type(input)~='table' or type(option)~='table' or type(bursts)~='table' or next(bursts)==nil then return 0 end
    local mind=input.mind
    if type(mind)~='table' or mind.reactiveBurstCounters==false or mind.alwaysAttack==true then return 0 end
    if mind.wit~='clever' and mind.wit~='mastermind' then return 0 end
    if option.kind=='defence' then
        local self=input.frame.self
        local closeBurst=false
        for _,e in ipairs(list(input.frame.enemies)) do
            if bursts[e.id] and not threat.attack(e).ranged and targeting.distance(self,e)<=M.burstRange then
                closeBurst=true;break
            end
        end
        if closeBurst and (number(option.speed) and option.speed<=2 or option.use) then return 0.30 end
        return 0
    end
    if option.target~=nil and bursts[option.target] then
        if option.kind=='disable' or option.kind=='debuff' or option.kind=='removal' then return 0.30 end
    end
    return 0
end

-- Gentle outward bias from plan.spacingOrder center when mind.leaderSpacing and obeysLeader are active.
function M.spacingBias(input,spot)
    if type(input)~='table' or type(spot)~='table' or type(input.mind)~='table' or type(input.plan)~='table' then
        return 0
    end
    local mind,plan=input.mind,input.plan
    if mind.leaderSpacing==false or mind.wit=='dull' or mind.painless==true or plan.obeysLeader~=true then return 0 end
    local sp=plan.spacingOrder
    if type(sp)~='table' or not number(sp.x) or not number(sp.y) then return 0 end
    local radius=number(sp.radius) and sp.radius>0 and sp.radius or 200
    local self=input.frame.self
    local d0=targeting.distance(sp,self)
    local d1=targeting.distance(sp,spot)
    if d0>=radius and d1>=radius then return 0 end
    return clamp((d1-d0)/radius*M.spacingWeight,-M.spacingWeight,M.spacingWeight)
end

-- Outward anti-AoE spacing step when clustered inside plan.spacingOrder (never interrupts running actions).
function M.spacingStep(input)
    if type(input)~='table' or type(input.frame)~='table' or type(input.frame.self)~='table' or
        type(input.mind)~='table' or type(input.plan)~='table' then return nil end
    local mind,plan=input.mind,input.plan
    if mind.leaderSpacing==false or mind.wit=='dull' or mind.painless==true or plan.obeysLeader~=true then return nil end
    local sp=plan.spacingOrder
    if type(sp)~='table' or not number(sp.x) or not number(sp.y) then return nil end
    local self=input.frame.self
    if self.rooted==true or not number(self.x) or not number(self.y) then return nil end
    local radius=number(sp.radius) and sp.radius>0 and sp.radius or 200
    local d=targeting.distance(sp,self)
    if d>=radius then return nil end
    local pt,walkDist=safePointAway(input,self,sp,radius)
    if not pt or walkDist<16 then return nil end
    if not mind.alwaysAttack and weapons.meleeAt(input.frame,pt)>0 then return nil end
    local speed=number(self.speed) and self.speed>0 and self.speed or zones.walkSpeed
    return {resref='SPACE',kind='position',mode='point',point=pt,worth=M.spacingStepWorth,cost=0,
        score=M.spacingStepWorth,hits={},slack=0,speed=0,walk=walkDist/speed,reason='leader-spacing'}
end

return M
