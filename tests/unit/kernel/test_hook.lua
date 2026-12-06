-- Host contract of the BCS handoff gate: kill switch, family switches, fail-soft declines,
-- one answer per creature and script pass, one deciding script per creature.
local raw=require('kernel.hook')
local tick=100
local function clock() return tick end
local function pass() tick=tick+1 end
local function rejects(fn) assert(not pcall(fn)) end
-- Unless a case says otherwise: script s1 is hooked and nothing sits below it.
local hook={new=function(config)
    if config.hooked==nil then config.hooked={s1='mage'} end
    if config.below==nil then config.below=function() return {} end end
    return raw.new(config)
end}
local actor={id=7,script='s1'}

-- 1. With no decider the gate declines everything; it never raises on bad input.
local g=hook.new({now=clock})
assert(g:claim(actor,'mage')==false)
assert(g:claim(nil,'mage')==false and g:claim({id=-1},'mage')==false and g:claim({id=1.5},'mage')==false)
assert(g:claim({id=7},'mage')==false and g:claim({id=7,script=''},'mage')==false)
assert(g:claim(actor,'dragon')==false and g:claim(actor,nil)==false)
local s=g:inspect()
assert(s.counts.reached==3 and s.counts.claimed==0)
assert(s.declines['no-decider']==1 and s.declines['bad-actor']==3 and s.declines['unknown-family']==2)
assert(s.declines['bad-script']==2)
assert(g:act(actor)==false)
rejects(function() hook.new({}) end)
rejects(function() hook.new({now=clock,backoffTicks=-1}) end)

-- 2. A decision is claimed, then performed once by the response; the next act has nothing.
local performed,asked={},0
g=hook.new({now=clock,decide=function(a,family)
    asked=asked+1
    if a.id==7 then return {response='Attack(NearestEnemyOf(Myself))',family=family} end
end,perform=function(a,d) performed[#performed+1]=a.id..':'..d.response;return true end})
pass()
assert(g:claim({id=8,script='s1'},'priest')==false)
assert(g:claim(actor,'mage')==true)
assert(g:act(actor)==true and performed[1]=='7:Attack(NearestEnemyOf(Myself))')
local ok,why=g:act(actor);assert(ok==false and why=='no-pending')
s=g:inspect()
assert(s.counts.claimed==1 and s.counts.acted==1 and s.declines['no-decision']==1)
assert(s.trace[1].kind=='claim' and s.trace[2].kind=='act' and s.trace[2].family=='mage')

-- 3. Within one pass the guarded copies and the hook get the same answer; the decider runs
-- once. The next pass asks again.
pass();asked=0
assert(g:claim(actor,'mage')==true and g:claim(actor,'mage')==true and g:claim(actor,'mage')==true)
assert(asked==1 and g:inspect().counts.repeats==2)
assert(g:claim({id=8,script='s1'},'priest')==false and g:claim({id=8,script='s1'},'priest')==false and asked==2)
assert(g:act(actor)==true)
pass()
assert(g:claim(actor,'mage')==true and asked==3)
-- A special copy that fired ends the pass before the hook: the claim is never acted on and
-- the next pass decides afresh.
pass()
assert(g:claim(actor,'mage')==true and asked==4 and g:act(actor)==true and #performed==3)

-- 4. The global kill switch declines at once and drops a claim made before it was thrown.
pass()
assert(g:claim(actor,'mage')==true)
g:setEnabled(false)
ok,why=g:act(actor);assert(ok==false and why=='no-pending')
assert(g:claim(actor,'mage')==false and g:inspect().declines.disabled==1)
g:setEnabled(true)
assert(g:claim(actor,'mage')==true and g:act(actor)==true)
rejects(function() g:setEnabled(1) end)

-- 5. Family switches are independent; turning one off drops only its pending claims.
pass()
assert(g:claim(actor,'fighter')==true)
g:setFamily('fighter',false)
assert(g:act(actor)==false and g:claim(actor,'fighter')==false and g:claim(actor,'mage')==true)
assert(g:inspect().declines['family-off']==1 and g:inspect().families.fighter==false)
assert(g:act(actor)==true)
rejects(function() g:setFamily('dragon',true) end)
local off=hook.new({now=clock,enabled=false,families={monster=false},decide=function() return {} end})
assert(off:claim(actor,'mage')==false and off:inspect().enabled==false and off:inspect().families.monster==false)
off:setEnabled(true)
assert(off:claim(actor,'monster')==false and off:claim(actor,'mage')==true)

-- 6. Errors decline, back that actor off for a while and leave other actors alone.
local fail=true
tick=100
g=hook.new({now=clock,backoffTicks=10,decide=function(a)
    if fail and a.id==7 then error('boom') end
    return {response='NoAction()'}
end,perform=function() return true end})
assert(g:claim(actor,'mage')==false and g:inspect().counts.errors==1)
fail=false;pass()
assert(g:claim(actor,'mage')==false and g:inspect().declines.backoff==1)
assert(g:claim({id=9,script='s1'},'mage')==true)
tick=110
assert(g:claim(actor,'mage')==true)
-- A tick far below the backoff (a load restarted the count) does not keep the actor blocked.
pass();fail=true;assert(g:claim(actor,'mage')==false);fail=false
tick=3
assert(g:claim(actor,'mage')==true)
tick=110

-- 7. A decision that is not plain data, or a performer that fails, is an error, not a claim.
g=hook.new({now=clock,backoffTicks=0,decide=function() return {f=function() end} end,perform=function() return true end})
assert(g:claim(actor,'mage')==false and g:inspect().counts.errors==1)
g:setDecider(function() return 'text' end)
assert(g:claim(actor,'mage')==false and g:inspect().counts.errors==2)
g:setDecider(function() return {hold='yes'} end)
assert(g:claim(actor,'mage')==false and g:inspect().counts.errors==3)
g:setDecider(function() return {response='NoAction()'} end)
g:setPerformer(function() return false end)
assert(g:claim(actor,'mage')==true)
ok,why=g:act(actor);assert(ok==false and why=='error' and g:inspect().counts.errors==4)
g:setPerformer(function() error('queue failed') end)
assert(g:claim(actor,'mage')==true and g:act(actor)==false and g:inspect().counts.errors==5)
g:setPerformer(nil)
assert(g:claim(actor,'mage')==true and g:act(actor)==false)

-- 8. A held round is claimed but nothing is performed. config.held hears of it, with copies; its
-- errors change nothing.
local calls,heard=0,{}
g=hook.new({now=clock,decide=function() return {hold=true,own=true} end,perform=function() calls=calls+1;return true end,
    held=function(a,d) heard[#heard+1]={id=a.id,own=d.own};a.id=99 end})
pass()
assert(g:claim(actor,'priest')==true)
ok,why=g:act(actor);assert(ok==true and why=='held' and calls==0)
assert(g:inspect().counts.held==1 and g:inspect().counts.acted==0)
assert(#heard==1 and heard[1].id==7 and heard[1].own==true and actor.id==7)
g=hook.new({now=clock,decide=function() return {hold=true} end,held=function() error('boom') end})
pass()
assert(g:claim(actor,'priest')==true)
ok,why=g:act(actor);assert(ok==true and why=='held')
assert(g:inspect().counts.heldErrors==1 and g:inspect().counts.errors==0)
rejects(function() hook.new({now=clock,held=1}) end)

-- 9. A stale claim is not performed: too old, or from before the tick count restarted.
g=hook.new({now=clock,maxDecisionAgeTicks=5,decide=function() return {response='NoAction()'} end,
    perform=function() return true end})
assert(g:claim(actor,'mage')==true)
tick=tick+6
ok,why=g:act(actor);assert(ok==false and why=='stale' and g:inspect().counts.stale==1)
assert(g:claim(actor,'mage')==true)
tick=2
assert(g:act(actor)==false and g:inspect().counts.stale==2)
tick=110

-- 10. The decider and performer see copies; invalidate forgets claims, answers and backoffs.
local seen,decided=nil,0
g=hook.new({now=clock,decide=function(a) decided=decided+1;a.id=99;seen=a;return {response='NoAction()'} end,
    perform=function(a,d) d.response='changed';return true end})
assert(g:claim(actor,'mage')==true and actor.id==7 and seen.id==99 and decided==1)
g:invalidate()
assert(g:act(actor)==false and g:inspect().pending==0)
assert(g:claim(actor,'mage')==true and decided==2)

-- 11. A broken clock declines instead of raising.
g=hook.new({now=function() error('no clock') end,decide=function() return {} end})
assert(g:claim(actor,'mage')==false and g:inspect().declines['no-clock']==1)

-- 12. Several hooked scripts on one creature: the first that asks in a pass decides, with its
-- own family; the others decline in that pass. Script names are not case-sensitive.
tick=200
local families={}
g=hook.new({now=clock,hooked={tanari='monster',DW2MS2GE='fighter'},
    decide=function(a,family) families[#families+1]=a.script..'/'..family;return {hold=true} end})
assert(g:claim({id=7,script='TANARI'},'monster')==true)
assert(g:claim({id=7,script='dw2ms2ge'},'fighter')==false and g:inspect().declines['lower-script']==1)
assert(g:claim({id=7,script='tanari'},'monster')==true and g:inspect().counts.repeats==1)
assert(#families==1 and families[1]=='tanari/monster')
-- In a pass where the higher script never reaches its hook, the lower one decides.
pass()
assert(g:claim({id=7,script='dw2ms2ge'},'fighter')==true and families[2]=='dw2ms2ge/fighter')
-- When the deciding script declines, the lower one still does not take over in that pass.
g:setDecider(function() return nil end);pass()
assert(g:claim({id=7,script='tanari'},'monster')==false and g:claim({id=7,script='dw2ms2ge'},'fighter')==false)
assert(g:inspect().declines['no-decision']==1 and g:inspect().declines['lower-script']==2)

-- 13. The script stack: no script below declines, hooked or not (the engine drives the creature and
-- runs the lower scripts' duties, case 21); a script that is not in the creature's stack or a stack
-- reader that fails still declines.
local stacks={[7]={'dw2ms2ge'},[8]={'shoutdlg'},[9]={'DW2MS2GE','None'}}
g=hook.new({now=clock,hooked={tanari='monster',dw2ms2ge='fighter',none='x'},
    below=function(id,script) if id==10 then error('freed') end;return stacks[id] end,
    decide=function() return {hold=true} end})
pass()
assert(g:claim({id=7,script='tanari'},'monster')==true)
assert(g:claim({id=8,script='tanari'},'monster')==true and g:inspect().declines['script-below']==nil)
assert(g:claim({id=9,script='tanari'},'monster')==true)
assert(g:claim({id=11,script='tanari'},'monster')==false and g:inspect().declines['no-stack']==1)
assert(g:claim({id=10,script='tanari'},'monster')==false and g:inspect().counts.errors==1)

-- 14. Without the install's list of hooked scripts, or without a stack reader, the engine
-- declines; the list can arrive later.
g=raw.new({now=clock,decide=function() return {hold=true} end,below=function() return {} end})
pass()
assert(g:claim(actor,'mage')==false and g:inspect().declines['no-registry']==1)
assert(g:inspect().hookedScripts==nil)
g:setHooked({S1='mage'})
assert(g:claim(actor,'mage')==true and g:inspect().hookedScripts==1)
g=raw.new({now=clock,hooked={s1='mage'},decide=function() return {hold=true} end})
assert(g:claim(actor,'mage')==false and g:inspect().declines['no-stack']==1)
rejects(function() raw.new({now=clock,below=1}) end)
rejects(function() g:setHooked('s1') end)

-- 15. An observer (the director's check-in) sees each fresh question that passes the gate's
-- checks, with or without a decider; its errors are counted and change no answer. allows()
-- reports the switches.
local seen={}
g=hook.new({now=clock,observe=function(a,family)
    seen[#seen+1]=a.id..':'..a.script..':'..family
    if a.id==9 then error('observer broke') end
end})
pass()
assert(g:claim(actor,'mage')==false and g:claim(actor,'mage')==false)
assert(#seen==1 and seen[1]=='7:s1:mage' and g:inspect().declines['no-decider']==1)
assert(g:claim({id=9,script='s1'},'mage')==false and g:inspect().counts.observeErrors==1)
assert(g:inspect().counts.errors==0)
g:setFamily('mage',false);pass()
assert(g:claim(actor,'mage')==false and #seen==2 and g:allows('priest') and not g:allows('mage'))
g:setDecider(function() return {hold=true} end);g:setFamily('mage',true);pass()
assert(g:claim(actor,'mage')==true and #seen==3 and g:allows('mage') and not g:allows('dragon'))
g:setEnabled(false)
assert(not g:allows('mage'))
rejects(function() raw.new({now=clock,observe=1}) end)

-- 16. A performer may skip a decision that no longer fits (its target died meanwhile): no
-- error and no backoff, so the next pass decides again at once.
local skips=0
g=hook.new({now=clock,decide=function() return {response='NoAction()'} end,
    perform=function() skips=skips+1;return skips==1 and 'skipped' or true end})
pass()
assert(g:claim(actor,'mage')==true)
ok,why=g:act(actor);assert(ok==false and why=='skipped')
assert(g:inspect().counts.skipped==1 and g:inspect().counts.errors==0 and g:inspect().counts.acted==0)
pass()
assert(g:claim(actor,'mage')==true and g:act(actor)==true and g:inspect().counts.acted==1)

-- 17. drives() tells, without asking the decider, whether the gate would ask it: switches,
-- registry, a readable stack (any scripts below), a decider and no backoff after an error.
local drove=0
g=hook.new({now=clock,decide=function(a)
    drove=drove+1
    if a.id==9 then error('decider broke') end
    return {hold=true}
end,below=function(id) if id==8 then return {'other'} end;if id==12 then return nil end;return {} end})
pass()
assert(g:drives(actor,'mage')==true and drove==0)
assert(g:drives({id=8,script='s1'},'mage')==true and g:drives({id=12,script='s1'},'mage')==false)
assert(g:drives(nil,'mage')==false and g:drives({id=7},'mage')==false)
assert(g:drives(actor,'dragon')==false)
g:setFamily('mage',false);assert(g:drives(actor,'mage')==false);g:setFamily('mage',true)
g:setEnabled(false);assert(g:drives(actor,'mage')==false);g:setEnabled(true)
assert(g:claim({id=9,script='s1'},'mage')==false and g:drives({id=9,script='s1'},'mage')==false)
tick=tick+151
assert(g:drives({id=9,script='s1'},'mage')==true)
g:setDecider(nil);assert(g:drives(actor,'mage')==false)
assert(raw.new({now=clock,decide=function() end,below=function() return {} end}):drives(actor,'mage')==false)

-- 18. driver() names the family of the script that decides for the creature: the first hooked
-- script in its stack, when the gate would ask from it (drives). The script that asks must be in
-- the stack; a lower script follows the higher one's answer, not its own family's, and so does a
-- script without a hook above it (the game's own vanishing exits).
local stacks={[7]={'tanari','s1'},[8]={'other','s1'},[9]={'s1','other'},[10]={'s1'},[11]={}}
local function after(id,script)
    local list=stacks[id]
    if not list then return nil end
    for i,name in ipairs(list) do
        if name==script then
            local rest={}
            for j=i+1,#list do rest[#rest+1]=list[j] end
            return rest
        end
    end
end
local config={now=clock,hooked={tanari='monster',s1='mage'},decide=function() return {hold=true} end,below=after,
    stack=function(id) if id==12 then error('freed') end;return stacks[id] end}
g=raw.new(config)
pass()
assert(g:driver({id=7,script='s1'})=='monster' and g:driver({id=7,script='TANARI'})=='monster')
g:setFamily('monster',false)
assert(g:driver({id=7,script='s1'})==nil and g:drives({id=7,script='s1'},'mage')==true)
g:setFamily('monster',true)
assert(g:driver({id=8,script='s1'})=='mage')
assert(g:driver({id=8,script='OTHER'})=='mage' and g:driver({id=8,script='gone'})==nil)
assert(g:driver({id=7,script='other'})==nil)
-- A script without a hook below the deciding one no longer hands the creature back.
assert(g:driver({id=9,script='s1'})=='mage' and g:driver({id=9,script='other'})=='mage')
g:setFamily('mage',false);assert(g:driver({id=8,script='other'})==nil);g:setFamily('mage',true)
assert(g:driver({id=10,script='S1'})=='mage' and g:driver({id=10,script='tanari'})==nil)
assert(g:driver({id=11,script='s1'})==nil and g:driver({id=12,script='s1'})==nil and g:driver({id=13,script='s1'})==nil)
assert(g:driver(nil)==nil and g:driver({id=7})==nil and g:driver({id=-1,script='s1'})==nil)
assert(g:inspect().counts.errors==0 and g:inspect().counts.reached==0)
g:setEnabled(false);assert(g:driver({id=10,script='s1'})==nil);g:setEnabled(true)
config.stack=nil
assert(raw.new(config):driver({id=10,script='s1'})==nil)
assert(raw.new({now=clock,decide=config.decide,below=after,stack=function() return {'s1'} end}):driver({id=10,script='s1'})==nil)
rejects(function() raw.new({now=clock,stack=1}) end)

-- 19. A claim names its kind: a decision, a hold (the running action goes on) or an idle hold (the
-- creature stands still); a repeat in the pass names it again, a decline names none. An idle that
-- is no hold is a bad decision.
local answer={response='NoAction()'}
g=hook.new({now=clock,backoffTicks=0,decide=function() return answer end,perform=function() return true end})
pass()
local claimed,kind=g:claim(actor,'mage');assert(claimed==true and kind=='decision')
claimed,kind=g:claim(actor,'mage');assert(claimed==true and kind=='decision' and g:inspect().counts.repeats==1)
answer={hold=true};pass()
claimed,kind=g:claim(actor,'mage');assert(claimed==true and kind=='hold')
answer={hold=true,idle=true};pass()
claimed,kind=g:claim(actor,'mage');assert(claimed==true and kind=='idle')
local trail=g:inspect().trace
assert(trail[#trail].kind=='claim' and trail[#trail].reason=='idle' and trail[#trail-1].reason=='hold')
ok,why=g:act(actor);assert(ok==true and why=='held' and g:inspect().counts.held==1)
answer=nil;pass()
claimed,kind=g:claim(actor,'mage');assert(claimed==false and kind==nil)
answer={idle=true};pass()
claimed,kind=g:claim(actor,'mage');assert(claimed==false and kind==nil and g:inspect().counts.errors==1)
answer={hold=true,idle=1};pass()
assert(g:claim(actor,'mage')==false and g:inspect().counts.errors==2)

-- 20. The game runs a block's response only once its actions are gone, so a plain hold whose
-- response runs held nothing: config.held hears of it with the claim's family and may answer with
-- a new decision, performed once as a claimed one is ('renewed'). Its answer to an idle hold, or
-- a hold, changes nothing; one that is no decision is an error of held's. A renewed decision that
-- no longer fits is skipped.
local hold,reply,heardFamily={hold=true,own=true},nil,nil
performed={}
g=hook.new({now=clock,decide=function() return hold end,
    perform=function(a,d)
        if d.skip then return 'skipped' end
        performed[#performed+1]=d.response;return true
    end,
    held=function(a,d,family) heardFamily=family;return reply end})
pass();reply={response='AttackOneRound(EEex_Target("BGSE"))',own=true}
assert(g:claim(actor,'fighter')==true)
ok,why=g:act(actor);assert(ok==true and why=='renewed' and heardFamily=='fighter')
assert(#performed==1 and performed[1]=='AttackOneRound(EEex_Target("BGSE"))')
s=g:inspect()
assert(s.counts.held==1 and s.counts.renewed==1 and s.counts.acted==1 and s.trace[#s.trace].reason=='renewed')
ok,why=g:act(actor);assert(ok==false and why=='no-pending' and #performed==1)
hold={hold=true,idle=true,own=true};pass()
assert(g:claim(actor,'fighter')==true)
ok,why=g:act(actor);assert(ok==true and why=='held' and #performed==1 and g:inspect().counts.renewed==1)
hold={hold=true,own=true};reply={hold=true,own=true};pass()
assert(g:claim(actor,'fighter')==true)
ok,why=g:act(actor);assert(ok==true and why=='held' and #performed==1 and g:inspect().counts.heldErrors==0)
for _,wrong in ipairs({{hold='yes'},{idle=true},{f=function() end},'text'}) do
    reply=wrong;pass()
    assert(g:claim(actor,'fighter')==true)
    ok,why=g:act(actor);assert(ok==true and why=='held' and #performed==1)
end
assert(g:inspect().counts.heldErrors==4 and g:inspect().counts.errors==0)
reply={response='NoAction()',skip=true};pass()
assert(g:claim(actor,'fighter')==true)
ok,why=g:act(actor);assert(ok==false and why=='skipped' and g:inspect().counts.skipped==1 and g:inspect().counts.renewed==2)

-- 21. Scripts without a hook below the deciding one keep the creature on the engine (Christopher,
-- 2026-11-08). On a claim, and only then, config.owe hears of them, up to the next hooked script, once
-- a pass; the duty blocks it names are owed once each until the hook's response hands them to
-- perform before the decision, or alone with a hold. Duties too old are dropped, bad records and a
-- failing walk count as duty errors and change no answer.
local walks,handed,found={},{},{}
local lists={[7]={'bdsum00','gpshout'},[8]={'shout','DW2MS2GE','late'},[9]={},[10]={'broken'}}
answer={response='Attack(NearestEnemyOf(Myself))'}
g=raw.new({now=clock,hooked={tanari='monster',dw2ms2ge='fighter'},maxDutyAgeTicks=30,
    below=function(id) return lists[id] end,
    decide=function() return answer end,
    owe=function(id,scripts)
        walks[#walks+1]=id..':'..table.concat(scripts,',')
        if id==10 then error('walk broke') end
        return found[id]
    end,
    held=function() return nil end,
    perform=function(a,d,duties)
        local keys={}
        for _,item in ipairs(duties or {}) do keys[#keys+1]=item.key end
        handed[#handed+1]=(d.response or 'hold')..'|'..table.concat(keys,',')
        return true
    end})
local tanari={id=7,script='tanari'}
pass();found[7]={{key='bdsum00:3',level=7,block=3},{key='gpshout:2',level=5,block=2}}
assert(g:claim(tanari,'monster')==true and walks[1]=='7:bdsum00,gpshout')
assert(g:claim(tanari,'monster')==true and #walks==1)
s=g:inspect();assert(s.counts.owed==2 and s.owing==1 and s.declines['script-below']==nil)
pass();found[7]={{key='gpshout:2'},{key='gpshout:5'}}
assert(g:claim(tanari,'monster')==true and #walks==2 and g:inspect().counts.owed==3)
assert(g:act(tanari)==true)
assert(handed[1]=='Attack(NearestEnemyOf(Myself))|bdsum00:3,gpshout:2,gpshout:5')
s=g:inspect();assert(s.counts.dutiesHanded==3 and s.owing==0 and s.trace[#s.trace-1].kind=='duty')
-- What was handed is owed no more.
pass();found[7]=nil
assert(g:claim(tanari,'monster')==true and g:act(tanari)==true and handed[2]=='Attack(NearestEnemyOf(Myself))|')
-- A hooked script below ends the list; a decline walks nothing; nothing below, nothing to walk.
pass()
assert(g:claim({id=8,script='tanari'},'monster')==true and walks[#walks]=='8:shout')
local before=#walks
answer=nil;pass()
assert(g:claim(tanari,'monster')==false and #walks==before)
answer={hold=true};pass()
assert(g:claim({id=9,script='tanari'},'monster')==true and #walks==before)
-- A failing walk and bad records count, and the claim stands.
assert(g:claim({id=10,script='tanari'},'monster')==true and g:inspect().counts.dutyErrors==1)
pass();found[7]={{key=1},'text',{key='ok:1',f=function() end},{key='good:1'}}
assert(g:claim(tanari,'monster')==true and g:inspect().counts.dutyErrors==4 and g:inspect().counts.errors==0)
-- A hold that is not renewed hands the duties alone.
ok,why=g:act(tanari);assert(ok==true and why=='held' and handed[#handed]=='hold|good:1')
-- Duties older than maxDutyAgeTicks are dropped at the response.
answer={response='NoAction()'};pass();found[7]={{key='old:1'}}
assert(g:claim(tanari,'monster')==true)
tick=tick+31;found[7]=nil
assert(g:claim(tanari,'monster')==true and g:act(tanari)==true and handed[#handed]=='NoAction()|')
assert(g:inspect().counts.dutiesDropped==1)
-- At most eight duties a creature; the kill switch and a load forget them.
pass();found[7]={}
for i=1,10 do found[7][i]={key='many:'..i} end
assert(g:claim(tanari,'monster')==true and g:inspect().counts.owed==13)
g:setEnabled(false);assert(g:inspect().owing==0);g:setEnabled(true)
pass();found[7]={{key='again:1'}}
assert(g:claim(tanari,'monster')==true and g:inspect().owing==1)
g:invalidate();assert(g:inspect().owing==0)
rejects(function() raw.new({now=clock,owe=1}) end)
rejects(function() raw.new({now=clock,maxDutyAgeTicks=-1}) end)
-- A duty whose block holds again stays owed from then: found at a tick, again 20 ticks later, handed
-- 25 ticks after that (older than 30 since it was first found, not since it last held).
g=raw.new({now=clock,hooked={tanari='monster'},maxDutyAgeTicks=30,below=function() return {'gpshout'} end,
    decide=function() return {response='NoAction()'} end,owe=function() return found[7] end,
    perform=function(a,d,duties) handed[#handed+1]=#(duties or {});return true end})
pass();found[7]={{key='stays:1'}}
assert(g:claim(tanari,'monster')==true)
tick=tick+20
assert(g:claim(tanari,'monster')==true)
tick=tick+25;found[7]=nil
assert(g:claim(tanari,'monster')==true and g:act(tanari)==true and handed[#handed]==1)
assert(g:inspect().counts.dutiesDropped==0)

-- 22. The engine's own hook: a script registered as 'auto' asks with the family 'auto' and decides as
-- the family config.resolve gives the creature; one it gives none is declined. Above an SCS-hooked
-- script it decides as that script's family. Its own remainder is walked first, then auto and
-- unhooked scripts below it, up to an SCS-hooked one.
local kinds={[7]='monster',[8]='fighter',[9]='mage'}
local own={[7]={'wtasight','plain'},[8]={'plain','tanari','late'},[9]={},[10]={},[11]={'gnolldr','plain'}}
walks,found={},{}
local decided={}
g=raw.new({now=clock,hooked={gnolldr='auto',wtasight='auto',tanari='monster'},
    below=function(id) return own[id] end,
    stack=function(id)
        if id==11 then return {'tanari','gnolldr','plain'} end
        local list={'gnolldr'}
        for _,name in ipairs(own[id] or {}) do list[#list+1]=name end
        return list
    end,
    resolve=function(id) if id==12 then error('gone') end;return kinds[id] end,
    decide=function(a,family) decided[#decided+1]=a.id..':'..a.script..':'..family;return {hold=true} end,
    owe=function(id,scripts,_,deciding) walks[#walks+1]=id..':'..deciding..'>'..table.concat(scripts,',') end})
pass()
local gnoll={id=7,script='GNOLLDR'}
claimed,kind=g:claim(gnoll,'auto');assert(claimed==true and kind=='hold')
assert(decided[1]=='7:gnolldr:monster' and walks[1]=='7:gnolldr>gnolldr,wtasight,plain')
assert(g:claim(gnoll,'auto')==true and #decided==1 and g:inspect().counts.repeats==1)
-- Its second auto script, reached in a pass the first one let through, declines as the lower script.
assert(g:claim({id=7,script='wtasight'},'auto')==false and g:inspect().declines['lower-script']==1)
-- By class a mage; nothing below, so only its own remainder is walked.
assert(g:claim({id=9,script='gnolldr'},'auto')==true and decided[2]=='9:gnolldr:mage' and walks[2]=='9:gnolldr>gnolldr')
-- No family (not on the enemy side, switched off, or a failing resolver): declined, nothing asked.
assert(g:claim({id=10,script='gnolldr'},'auto')==false and g:claim({id=12,script='gnolldr'},'auto')==false)
assert(g:inspect().declines['no-family']==2 and #decided==2)
-- 'auto' from a script that is not registered so, and a concrete family from an auto script.
assert(g:claim({id=7,script='tanari'},'auto')==false and g:inspect().declines['unknown-family']==1)
-- Above an SCS-hooked script (UMBHUL01's See-AttackReevaluate above SCS's DW2MC2MO): the script's own
-- fight blocks would end every pass before SCS's are reached, so the own hook decides as the SCS
-- script's family, walking its own remainder and the unhooked scripts down to the SCS one; the SCS
-- script, should the pass reach it, declines as the lower one.
assert(g:claim({id=8,script='gnolldr'},'auto')==true and decided[3]=='8:gnolldr:monster')
assert(walks[3]=='8:gnolldr>gnolldr,plain' and g:inspect().counts.aboveScs==1 and g:inspect().declines['scs-script']==nil)
assert(g:claim({id=8,script='tanari'},'monster')==false and g:inspect().declines['lower-script']==2)
-- A creature the resolver gives no family stays declined, SCS script below or not.
kinds[8]=nil
pass()
assert(g:claim({id=8,script='gnolldr'},'auto')==false and g:inspect().declines['no-family']==3 and #decided==3)
kinds[8]='fighter'
-- An SCS-hooked script that asks first decides as itself; what is walked for it starts below it.
own[8]={'late'}
assert(g:claim({id=8,script='tanari'},'monster')==true and decided[4]=='8:tanari:monster' and walks[4]=='8:tanari>late')
own[8]={'plain','tanari','late'}
-- An SCS-hooked script above walks auto scripts below it like unhooked ones.
pass()
assert(g:claim({id=11,script='tanari'},'monster')==true and walks[5]=='11:tanari>gnolldr,plain')
-- driver: the first SCS-hooked script decides wherever it sits; without one the first auto script, as
-- the creature's family; none for a creature without a family.
assert(g:driver({id=7,script='plain'})=='monster' and g:driver({id=7,script='wtasight'})=='monster')
assert(g:driver({id=9,script='gnolldr'})=='mage' and g:driver({id=10,script='gnolldr'})==nil)
assert(g:driver({id=8,script='gnolldr'})=='monster' and g:driver({id=11,script='plain'})=='monster')
g:setFamily('monster',false)
assert(g:driver({id=7,script='plain'})==nil and g:driver({id=9,script='gnolldr'})=='mage')
g:setFamily('monster',true)
-- Without a resolver, or before the registry arrived, 'auto' is declined.
local bare=raw.new({now=clock,hooked={gnolldr='auto'},below=function() return {} end,decide=function() return {hold=true} end})
assert(bare:claim(gnoll,'auto')==false and bare:inspect().declines['no-family']==1)
bare=raw.new({now=clock,below=function() return {} end,resolve=function() return 'monster' end})
assert(bare:claim(gnoll,'auto')==false and bare:inspect().declines['no-registry']==1)
rejects(function() raw.new({now=clock,resolve=1}) end)

-- 23. Story targets (Christopher, 2026-11-10: what a creature was known for stays). While a creature
-- that asks from the engine's own hook has the one its script attacks by name around (config.yields,
-- with owe's list), the script keeps it: declined as 'story' before the observer and the decider hear
-- of it, and a decision claimed before is dropped. The answer stands for storyTicks; then the gate
-- asks again, and the engine takes the creature once the answer is no. A failing yields costs
-- nothing; an SCS-hooked script is never asked.
local there,asked,seen23,decided23={[7]=true},{},{},{}
g=raw.new({now=clock,hooked={xvarth='auto',tanari='monster'},storyTicks=45,
    below=function(id) return id==8 and {'tanari'} or id==9 and {'xvarth'} or {} end,
    resolve=function() return 'monster' end,
    observe=function(a) seen23[#seen23+1]=a.id end,
    decide=function(a) decided23[#decided23+1]=a.id;return {response='Attack'} end,
    perform=function() return true end,
    yields=function(id,scripts,_,deciding)
        asked[#asked+1]=id..':'..deciding..'>'..table.concat(scripts,',')
        if id==6 then error('gone') end
        return there[id]
    end})
pass()
local xvart={id=7,script='XVARTH'}
assert(g:claim(xvart,'auto')==false and g:inspect().declines.story==1 and asked[1]=='7:xvarth>xvarth')
assert(#seen23==0 and #decided23==0 and g:inspect().counts.stories==1 and g:inspect().storied==1)
assert(g:act(xvart)==false)
-- The answer stands: within 45 ticks nobody is asked again, also once the cow is dead.
there[7]=nil
tick=tick+45
assert(g:claim(xvart,'auto')==false and #asked==1 and g:inspect().declines.story==2)
-- Past them the gate asks again: the cow is gone, the engine decides.
pass()
assert(g:claim(xvart,'auto')==true and #asked==2 and decided23[1]==7 and seen23[1]==7 and g:inspect().storied==0)
assert(g:act(xvart)==true)
-- The cow is back (another one of that name): the script has the creature again, and the claim of
-- this pass is not performed.
pass()
there[7]=true
assert(g:claim(xvart,'auto')==false and g:inspect().counts.stories==2 and g:act(xvart)==false)
-- A yields that fails, or answers anything but true, leaves the creature to the engine.
there[5]='yes'
assert(g:claim({id=6,script='xvarth'},'auto')==true and g:inspect().counts.storyErrors==1)
assert(g:claim({id=5,script='xvarth'},'auto')==true and g:inspect().counts.stories==2)
-- An SCS-hooked script, also above an auto one, is never asked. An auto script above an SCS one runs
-- first in each pass, as the game had it, so its story holds there too: its own blocks run, its story
-- among them, and the SCS script, when the pass reaches it, decides as itself, not as the lower one
-- (Greywolf: GREYWOLF attacks Prism by name above SCS's dw1melge; lab 2026-12-06).
local count23=#asked
assert(g:claim({id=9,script='tanari'},'monster')==true and #asked==count23)
assert(g:claim({id=8,script='xvarth'},'auto')==true and asked[#asked]=='8:xvarth>xvarth' and decided23[#decided23]==8)
there[8]=true
pass()
local made23=#decided23
assert(g:claim({id=8,script='xvarth'},'auto')==false and g:inspect().declines.story>=4)
assert(g:claim({id=8,script='tanari'},'monster')==true and #decided23==made23+1 and decided23[#decided23]==8)
assert(g:inspect().declines['lower-script']==nil and #asked==count23+2)
there[8]=nil
-- A load forgets the stories.
g:invalidate()
there[7]=nil
pass()
assert(g:claim(xvart,'auto')==true and g:inspect().storied==0)
rejects(function() raw.new({now=clock,yields=1}) end)
rejects(function() raw.new({now=clock,storyTicks=-1}) end)
return 23
