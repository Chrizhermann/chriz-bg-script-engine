"""Unit tests for EEex reactive sensing, director enrichment/leaderCall, and runtime INI/tactics API
(adapters/eeex/sense.lua, adapters/eeex/director.lua, adapters/eeex/runtime.lua) on lua51 & luajit21."""
import importlib
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]

COMMON_PRELUDE = """
local function band(a, b)
    a, b = a % 4294967296, b % 4294967296
    local r, bit = 0, 1
    while a > 0 and b > 0 do
        local x, y = a % 2, b % 2
        if x == 1 and y == 1 then r = r + bit end
        a, b, bit = (a - x) / 2, (b - y) / 2, bit * 2
    end
    return r
end
local function str(v) return {get = function() return v end} end
local function effect(op, p1, p2, res, durType, dur)
    return {
        m_effectId = op,
        m_effectAmount = p1 or 0,
        m_dWFlags = p2 or 0,
        m_res = str(res or ''),
        m_sourceRes = str(res or ''),
        m_durationType = durType or 1,
        m_duration = dur or 0,
        m_spellLevel = 3,
        m_casterLevel = 9,
        m_flags = 1,
        m_probabilityUpper = 100,
        m_probabilityLower = 0,
        m_numDice = 6,
        m_diceSize = 6,
        m_savingThrow = 2,
        m_saveMod = 0,
        m_special = 0,
    }
end
local function makeArea(resref)
    return {
        m_resref = str(resref or 'AR0001'),
        m_lVertSort = {m_nCount = 0},
        m_lVertSortBack = {m_nCount = 0},
        m_lVertSortFlight = {m_nCount = 0},
        m_lVertSortUnder = {m_nCount = 0},
    }
end
local function sprite(id, x, y, ea, area, fields)
    local s = {
        m_id = id,
        m_pos = {x = x, y = y},
        m_typeAI = {m_EnemyAlly = ea, m_General = 1, m_Race = 1, m_Class = 1, m_Specifics = 0, m_Gender = 1, m_Alignment = 0},
        m_baseStats = {m_hitPoints = 40, m_generalState = 0},
        m_curAction = {m_actionID = 0, m_string1 = {m_pchData = str('')}, m_specificID = 0, m_acteeID = {m_Instance = -1}},
        m_pArea = area,
        m_timedEffectList = {},
        m_equipedEffectList = {},
        m_resref = str('UNIT' .. id),
        state = 0,
        stats = {[1] = 40, [38] = 15, [39] = 12},
        levels = {[7] = 'S1'},
        locals = {},
    }
    for k, v in pairs(fields or {}) do s[k] = v end
    return s
end
local function makeWorld()
    local area = makeArea('AR0001')
    local g = {
        ticks = 100,
        objects = {},
        order = {},
        listeners = {destroyed = {}, started = {}},
        BGSE_HOOKED = {s1 = 'mage'},
        area = area,
        ini = {},
    }
    local time = setmetatable({}, {__index = function(_, key) if key == 'm_gameTime' then return g.ticks end end})
    g.EngineGlobals = {g_pBaldurChitin = {m_pObjectGame = {m_worldTime = time, m_options = {m_nDifficultyLevel = 3}}}}
    g.EEex_BAnd = band
    g.EEex_GameObject_Get = function(id) return g.objects[id] end
    g.EEex_GameObject_IsSprite = function(o, allowDead)
        if o == nil or o.isProj then return false end
        return allowDead or band(o.state or 0, 0xFC0) == 0
    end
    g.EEex_Sprite_GetState = function(s) return s.state or 0 end
    g.EEex_Sprite_GetStat = function(s, n) return (s.stats and s.stats[n]) or 0 end
    g.EEex_Sprite_GetCastTimer = function(s) return s.castTimer or -1 end
    g.EEex_Sprite_GetCasterLevelForSpell = function(s) return s.casterLevel or 10 end
    g.EEex_Sprite_GetLocalInt = function(s, k) return (s.locals and s.locals[k]) or 0 end
    g.EEex_Sprite_SetLocalInt = function(s, k, v) s.locals = s.locals or {}; s.locals[k] = v end
    g.EEex_Utility_IterateCPtrList = function(t, fn)
        for _, x in ipairs(t or {}) do
            if fn(x) then break end
        end
    end
    g.EEex_AIBase_GetScriptLevelResRef = function(o, lv) return (o.levels and o.levels[lv]) or '' end
    g.EEex_GetUDAux = function(o) o.aux = o.aux or {}; return o.aux end
    g.EEex_Utility_GetOrCreateTable = function(t, k) t[k] = t[k] or {}; return t[k] end
    g.EEex_Action_QueueResponseStringOnAIBase = function() end
    g.EEex_GameState_AddDestroyedListener = function(fn) g.listeners.destroyed[#g.listeners.destroyed + 1] = fn end
    g.EEex_Action_AddSpriteStartedActionListener = function(fn) g.listeners.started[#g.listeners.started + 1] = fn end
    g.EEex_Sprite_ForAllOfTypeStringInRange = function(s, _, range, fn)
        for _, id in ipairs(g.order) do
            local o = g.objects[id]
            if not o.isProj then
                local dx, dy = o.m_pos.x - s.m_pos.x, o.m_pos.y - s.m_pos.y
                if dx * dx + dy * dy <= range * range then fn(o) end
            end
        end
    end
    g.EEex_Area_ForAllOfTypeStringInRange = function(_, x, y, _, range, fn)
        for _, id in ipairs(g.order) do
            local o = g.objects[id]
            if not o.isProj then
                local dx, dy = o.m_pos.x - x, o.m_pos.y - y
                if dx * dx + dy * dy <= range * range then fn(o) end
            end
        end
    end
    g.Infinity_GetINIValue = function(sec, key, fallback)
        if sec == 'BGSE' and g.ini[key] ~= nil then return g.ini[key] end
        return fallback
    end
    g.Infinity_SetINIValue = function(sec, key, val)
        if sec == 'BGSE' then g.ini[key] = val end
    end
    function g.add(o)
        g.objects[o.m_id] = o
        g.order[#g.order + 1] = o.m_id
        return o
    end
    return g
end
"""


def _run(backend: str, script: str):
    runtime = importlib.import_module('lupa.' + backend).LuaRuntime()
    runtime.execute("package.path = ... .. '/?.lua;' .. package.path", ROOT.as_posix())
    return runtime.execute(COMMON_PRELUDE + '\n' + script)


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_actor_movement_speed(backend):
    assert _run(backend, """
        local sense = require('adapters.eeex.sense')
        local g = makeWorld()
        local selfSp = g.add(sprite(1, 0, 0, 255, g.area))
        local enemySp = g.add(sprite(11, 100, 0, 2, g.area))

        -- 1. Baseline fallback = 100 when EEex_Sprite_GetCurrentMovementRate & derivedStats are absent
        local f = sense.frame(g, selfSp, 100, false)
        assert(f.self.speed == 100 and f.enemies[1].speed == 100)

        -- 2. Haste (0x8000) doubles speed; Slow (0x10000) halves speed; both cancel out
        selfSp.state = 0x8000
        enemySp.state = 0x10000
        f = sense.frame(g, selfSp, 101, false)
        assert(f.self.speed == 200 and f.enemies[1].speed == 50)
        selfSp.state = 0x8000 + 0x10000
        assert(sense.actor(g, selfSp).speed == 100)
        selfSp.state, enemySp.state = 0, 0

        -- 3. Derived stat fallback m_derivedStats.m_nMovementRate (13.5 -> 150)
        enemySp.m_derivedStats = {m_nMovementRate = 13.5}
        assert(math.abs(sense.actor(g, enemySp).speed - 150) < 1e-6)
        enemySp.m_derivedStats = nil

        -- 4. EEex_Sprite_GetCurrentMovementRate takes precedence and is pcall-guarded
        g.EEex_Sprite_GetCurrentMovementRate = function(sp)
            if sp.m_id == 1 then return 18 end
            error('native failure')
        end
        local mem = sense.memory(g)
        f = sense.frame(g, selfSp, 102, false, mem)
        assert(f.self.speed == 200)
        assert(f.enemies[1].speed == 100)

        -- Hasted + rate 18 => 400
        selfSp.state = 0x8000
        assert(sense.actor(g, selfSp).speed == 400)
        return true
    """) is True


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_humanized_cast_observation(backend):
    assert _run(backend, """
        local sense = require('adapters.eeex.sense')
        local g = makeWorld()
        local caster = g.add(sprite(11, 100, 0, 2, g.area, {casterLevel = 12}))
        local reader = {
            get = function(kind, resref)
                if kind == 'SPL' and resref == 'SPWI304' then
                    return {
                        kind = 'SPL', resref = 'SPWI304', school = 6, level = 3,
                        abilities = {{minLevel = 1, speed = 3}, {minLevel = 10, speed = 2}},
                    }
                end
                if kind == 'SPL' and resref == 'SPWI508' then
                    return {
                        kind = 'SPL', resref = 'SPWI508', school = 4, level = 5,
                        abilities = {{minLevel = 1, speed = 5}},
                    }
                end
            end
        }
        local mem = sense.memory(g)

        -- Not casting yet -> nil
        assert(sense.casting(g, caster, 100, mem, reader) == nil)

        -- Start Fireball (SPWI304, Invocation=6, level=3, speed=2 at CL 12) at target 1
        caster.m_curAction = {
            m_actionID = 31,
            m_string1 = {m_pchData = str('spwi304')},
            m_specificID = 0,
            m_acteeID = {m_Instance = 1},
        }
        caster.castTimer = 2
        local c0 = sense.casting(g, caster, 100, mem, reader)
        assert(c0.resref == 'SPWI304' and c0.school == 6 and c0.level == 3 and c0.speed == 2)
        assert(c0.timer == 2 and c0.startedAt == 100 and c0.elapsedSeconds == 0)

        -- 6 ticks later (0.40s) -> same startedAt, elapsedSeconds = 0.4
        caster.castTimer = 8
        local c1 = sense.casting(g, caster, 106, mem, reader)
        assert(c1.startedAt == 100 and math.abs(c1.elapsedSeconds - 6 / 15) < 1e-9)

        -- Target changes (1 -> 2): resets startedAt!
        caster.m_curAction.m_acteeID.m_Instance = 2
        local c2 = sense.casting(g, caster, 110, mem, reader)
        assert(c2.startedAt == 110 and c2.elapsedSeconds == 0)

        -- Timer restarts (consecutive cast of same spell at same target): resets startedAt!
        caster.castTimer = 1
        local c3 = sense.casting(g, caster, 120, mem, reader)
        assert(c3.startedAt == 120 and c3.elapsedSeconds == 0)

        -- Cast ends -> nil and clears memory; next cast starts fresh
        caster.m_curAction = {m_actionID = 0, m_string1 = {m_pchData = str('')}, m_acteeID = {m_Instance = -1}}
        assert(sense.casting(g, caster, 125, mem, reader) == nil)

        caster.m_curAction = {
            m_actionID = 95,
            m_string1 = {m_pchData = str('SPWI508')},
            m_specificID = 0,
            m_acteeID = {m_Instance = -1},
            m_dest = {x = 200, y = 250},
        }
        caster.castTimer = -1
        local c4 = sense.casting(g, caster, 130, mem, reader)
        assert(c4.resref == 'SPWI508' and c4.school == 4 and c4.level == 5 and c4.speed == 5)
        assert(c4.startedAt == 130 and c4.elapsedSeconds == 0)

        -- Moving SpellPoint destination resets startedAt
        caster.m_curAction.m_dest = {x = 300, y = 250}
        local c5 = sense.casting(g, caster, 135, mem, reader)
        assert(c5.startedAt == 135 and c5.elapsedSeconds == 0)

        -- Clock rewind (load) resets startedAt
        local c6 = sense.casting(g, caster, 50, mem, reader)
        assert(c6.startedAt == 50 and c6.elapsedSeconds == 0)

        -- Legacy 2-arg call without tick keeps working
        local legacy = sense.casting(g, caster)
        assert(legacy.resref == 'SPWI508' and legacy.elapsedSeconds == nil)
        return true
    """) is True


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_enemy_burst_markers(backend):
    assert _run(backend, """
        local sense = require('adapters.eeex.sense')
        local g = makeWorld()
        local selfSp = g.add(sprite(1, 0, 0, 255, g.area))
        local enemy = g.add(sprite(11, 100, 0, 2, g.area))
        local mem = sense.memory(g)

        -- No buffs -> nil
        assert(sense.burst(g, enemy, 100, mem) == nil)

        -- Plain Haste (op=16, p2=0) is NOT Improved Haste
        enemy.m_timedEffectList = {effect(16, 0, 0, 'SPWI305', 4096, 300)}
        assert(sense.burst(g, enemy, 100, mem) == nil)

        -- Whirlwind (SPCL900 / op=1 p2=1 p1=10) observed at tick 100
        enemy.m_timedEffectList = {effect(1, 10, 1, 'SPCL900', 4096, 200)}
        local b1 = sense.burst(g, enemy, 100, mem)
        assert(b1.whirlwind == true and not b1.kai and not b1.enrage and not b1.improvedHaste)
        assert(b1.startedAt == 100 and b1.elapsedSeconds == 0)

        -- Tick 109 (0.6s later)
        local b2 = sense.burst(g, enemy, 109, mem)
        assert(b2.startedAt == 100 and math.abs(b2.elapsedSeconds - 9 / 15) < 1e-9)

        -- Adding Kai (op=250, p1=20) at tick 115 resets latest startedAt to 115 (prevents tick-0 reaction to new burst)
        enemy.m_timedEffectList = {
            effect(1, 10, 1, 'SPCL900', 4096, 200),
            effect(250, 20, 0, 'SPCL144', 4096, 200),
        }
        local b3 = sense.burst(g, enemy, 115, mem)
        assert(b3.whirlwind == true and b3.kai == true and b3.startedAt == 115 and b3.elapsedSeconds == 0)

        -- Improved Haste (op=16, p2=1) + SPLSTATE rage (state 77 BERSERKER_RAGE)
        g.EEex_Sprite_GetSpellState = function(sp, st) return sp.m_id == 11 and st == 77 end
        enemy.m_timedEffectList = {effect(16, 0, 1, 'SPWI613', 4096, 400)}
        local f = sense.frame(g, selfSp, 130, true, mem)
        local eb = f.enemies[1].burst
        assert(eb.improvedHaste == true and eb.enrage == true and eb.rage == true)
        assert(f.enemies[1].raging == true)
        assert(eb.startedAt == 130 and eb.elapsedSeconds == 0)

        -- Expired effect + cleared spell state -> nil
        g.EEex_Sprite_GetSpellState = function() return false end
        enemy.m_timedEffectList = {effect(16, 0, 1, 'SPWI613', 4096, 120)}
        assert(sense.burst(g, enemy, 140, mem) == nil)
        return true
    """) is True


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_in_flight_area_projectiles(backend):
    assert _run(backend, """
        local sense = require('adapters.eeex.sense')
        local g = makeWorld()
        local caster = g.add(sprite(1, 0, 0, 2))
        local area = g.area

        g.EEex_Projectile_Type = {Unknown = 1, CProjectile = 2, CProjectileArea = 8}
        local scans = 0
        local rawIter = g.EEex_Utility_IterateCPtrList
        g.EEex_Utility_IterateCPtrList = function(t, fn)
            if t == area.m_lVertSortFlight then scans = scans + 1 end
            return rawIter(t, fn)
        end

        local fireFx = effect(12, 0, 8 * 65536, 'SPWI304', 0, 0)
        local inFlightPoint = {
            m_id = 501, isProj = true, pType = 8,
            m_bReachedDestination = 0,
            m_pos = {x = 150, y = 0},
            m_posDest = {x = 450, y = 0},
            m_explosionRange = 256,
            m_nRepetitionCount = 1,
            m_nDelay = 0,
            m_nDelayCount = 0,
            m_sourceId = 1,
            m_targetId = -1,
            m_projectileType = 2,
            m_resref = str('FIREBALL'),
            m_effectList = {fireFx},
        }
        local inFlightTrack = {
            m_id = 502, isProj = true, pType = 8,
            m_bReachedDestination = 0,
            m_pos = {x = 0, y = 0},
            m_posDest = {x = 300, y = 0},
            m_explosionRange = 160,
            m_nRepetitionCount = 1,
            m_nDelay = 0,
            m_nDelayCount = 0,
            m_sourceId = 1,
            m_targetId = 11,
            m_projectileType = 2,
            m_resref = str('FIREBALL'),
            m_effectList = {fireFx},
        }
        local landedZone = {
            m_id = 503, isProj = true, pType = 8,
            m_bReachedDestination = 1,
            m_pos = {x = 100, y = 0},
            m_posDest = {x = 100, y = 0},
            m_explosionRange = 200,
            m_nRepetitionCount = 5,
            m_nDelay = 15,
            m_nDelayCount = 10,
            m_sourceId = 1,
            m_targetId = -1,
            m_projectileType = 2,
            m_resref = str('CLOUD'),
            m_effectList = {fireFx},
        }
        local badProj = setmetatable({m_id = 504, isProj = true, pType = 8}, {
            __index = function(_, k)
                if k == 'm_bReachedDestination' then error('corrupt projectile') end
            end
        })
        g.objects[501], g.objects[502], g.objects[503], g.objects[504] = inFlightPoint, inFlightTrack, landedZone, badProj
        area.m_lVertSortFlight = {501, 502, 503, 504, m_nCount = 4}

        g.EEex_Projectile_GetType = function(obj) return obj.pType end
        g.EEex_CastUD = function(obj, cls) assert(cls == 'CProjectileArea'); return obj end

        local reader = {
            get = function(kind, res)
                if kind == 'PRO' and res == 'FIREBALL' then
                    return {kind = 'PRO', resref = 'FIREBALL', type = 3, speed = 20, flags = 0, extFlags = 0, areaFlags = 0, radius = 256}
                end
            end,
            lookup = function(kind, key)
                if kind == 'PRO' and key == 3 then
                    return {kind = 'PRO', resref = 'FIREBALL', type = 3, speed = 20, flags = 0, extFlags = 0, areaFlags = 0, radius = 256}
                end
            end,
        }
        local mem = sense.memory(g)

        -- Tick 100: distance 300 at speed 20 px/tick (300 px/sec) => timeToImpact = 1.0s
        local list, failed = sense.projectiles(g, area, 100, reader, mem)
        assert(#list == 2 and failed == 1)
        local p1, p2 = list[1], list[2]
        assert(p1.id == 501 and p1.pointTargeted == true and p1.targetId == nil)
        assert(p1.radius == 256 and p1.proSpeed == 20 and p1.speed == 300)
        assert(math.abs(p1.timeToImpact - 1.0) < 1e-6)
        assert(p1.firstSeenTick == 100 and p1.elapsedSeconds == 0)
        assert(type(p1.spell) == 'table' and p1.spell.roles.damage ~= nil)
        assert(p2.id == 502 and p2.pointTargeted == false and p2.targetId == 11)

        -- Same tick: cached once-per-area-per-tick (zero additional list scans)
        local scansBefore = scans
        local listAgain = sense.projectiles(g, area, 100, reader, mem)
        assert(listAgain == list and scans == scansBefore)

        -- Tick 106 (0.4s later), projectile 501 moved to x=270 (180 px left -> 0.6s to impact)
        inFlightPoint.m_pos.x = 270
        local list2 = sense.projectiles(g, area, 106, reader, mem)
        assert(list2[1].firstSeenTick == 100 and math.abs(list2[1].elapsedSeconds - 6 / 15) < 1e-9)
        assert(math.abs(list2[1].timeToImpact - 0.6) < 1e-6)

        -- Zones still returns only landedZone (503)
        local z = sense.zones(g, area, 106, mem)
        assert(#z == 1 and z[1].id == 503)

        -- Missing EEex projectile APIs -> safe empty table
        g.EEex_Projectile_GetType = nil
        assert(#sense.projectiles(g, area, 107, reader, mem) == 0)
        return true
    """) is True


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_director_enriched_checkin_and_leader_call(backend):
    assert _run(backend, """
        local dirAdapter = require('adapters.eeex.director')
        local callsMod = require('combat-intent.calls')
        local g = makeWorld()

        -- Add fake calls:leaderCall if Wave-1 leader-mind hasn't merged yet, or use real one if present
        local hadLeaderCall = type(callsMod.new().leaderCall) == 'function'
        local leaderCallInvoked = 0
        if not hadLeaderCall then
            local origNew = callsMod.new
            callsMod.new = function(cfg)
                local cm = origNew(cfg)
                function cm:leaderCall(leader, kind, members, diff, tick, rng)
                    leaderCallInvoked = leaderCallInvoked + 1
                    return {shouts = {{id = leader.id, key = 'ldr_foc_1', text = 'Focus your attacks!'}}}
                end
                return cm
            end
        end

        local displayed = {}
        g.EEex_Sprite_DisplayTextRef = function(sp, strref, opts)
            displayed[#displayed + 1] = {id = sp.m_id, strref = strref, overHead = opts and opts.overHead}
        end
        g.BGSE_CALL_STRREFS = {ldr_foc_1 = 91001, ldr_spr_1 = 91002, war_1 = 91003}
        for i, entry in ipairs(callsMod.allLines()) do
            g.BGSE_CALL_STRREFS[entry.key] = g.BGSE_CALL_STRREFS[entry.key] or (90000 + i)
        end

        local reader = {
            problems = {},
            get = function() return nil end,
            lookup = function() return nil end,
            idsName = function(tbl, val)
                if tbl == 'RACE' and val == 1 then return 'HUMAN' end
                if tbl == 'GENERAL' and val == 1 then return 'HUMANOID' end
                if tbl == 'CLASS' and val == 1 then return 'MAGE' end
            end,
        }

        -- Mage leader (id=1, INT=18, WIS=14, silenced=false, targeting enemy 11) + enemy 11
        local leader = g.add(sprite(1, 0, 0, 255, g.area, {
            stats = {[1] = 40, [38] = 18, [39] = 14, [34] = 12},
            m_resref = str('LEADER01'),
            m_curAction = {m_actionID = 3, m_string1 = {m_pchData = str('')}, m_acteeID = {m_Instance = 11}},
        }))
        local ally = g.add(sprite(2, 40, 0, 255, g.area, {
            state = 0x1000, -- STATE_SILENCED
            levels = {[7] = 'S1'},
            stats = {[1] = 40, [38] = 10, [39] = 10, [34] = 4},
        }))
        local enemy = g.add(sprite(11, 100, 0, 2, g.area))

        -- Intercept director:checkIn calls via core wrapper or inspect
        local captured = {}
        local coreMod = require('combat-intent.director')
        local origCoreNew = coreMod.new
        coreMod.new = function(cfg)
            local d = origCoreNew(cfg)
            local origCheckIn = d.checkIn
            function d:checkIn(member, frame)
                captured[member.id] = member
                return origCheckIn(self, member, frame)
            end
            return d
        end

        local dir = dirAdapter.new(g, {reader = reader, shouts = true})
        dir:attach({now = function() return g.ticks end})
        dir:setChoice({
            orderFor = function(_, res) if res == 'LEADER01' then return {leader = true} end end,
            rng = function() return function() return 0.1 end end,
        })

        dir:observe({id = 1}, 'mage')
        dir:observe({id = 2}, 'fighter')

        local m1 = captured[1]
        assert(m1 ~= nil and m1.race == 'HUMAN' and m1.general == 'HUMANOID')
        assert(m1.silenced == false and m1.disabled == false and m1.target == 11)
        assert(type(m1.wit) == 'string' and type(m1.witScore) == 'number')
        assert(type(m1.orders) == 'table' and m1.orders.leader == true)

        local m2 = captured[2]
        assert(m2 ~= nil and m2.silenced == true and m2.disabled == false)

        -- Within 45s cooldown from observe's callHelp (tick 100 -> 775), leaderCall is rate-limited
        local beforeDisplay = #displayed
        local resEarly = dir:leaderCall({id = 1, area = 'AR0001'}, 'focus', nil, 150)
        assert(resEarly ~= nil and #resEarly.shouts == 0 and dir:inspect().counts.leaderCalls == 0)

        -- Advance past 45s (675 ticks) shout cooldown while still inside 60s alertSeconds (900 ticks)
        g.ticks = 800
        dir:observe({id = 1}, 'mage')
        dir:observe({id = 2}, 'fighter')
        local res = dir:leaderCall({id = 1, area = 'AR0001'}, 'focus', nil, 800)
        assert(res ~= nil and #res.shouts == 1 and dir:inspect().counts.leaderCalls == 1)
        assert(#displayed == beforeDisplay + 1 and displayed[#displayed].id == 1 and displayed[#displayed].overHead == true)

        -- Also supports 'spacing' alias -> 'spread' after 45s cooldown (explicit members)
        g.ticks = 1500
        local resSpread = dir:leaderCall({id = 1, area = 'AR0001'}, 'spacing', {m1, m2}, 1500)
        assert(resSpread ~= nil and #resSpread.shouts == 1 and resSpread.shouts[1].key == 'ldr_spr_1')
        assert(dir:inspect().counts.leaderCalls == 2)

        -- setLeaderCalls(false) suppresses leaderCall
        dir:setLeaderCalls(false)
        assert(dir:leaderCall({id = 1, area = 'AR0001'}, 'focus', nil, 2200) == nil)
        assert(dir:inspect().counts.leaderCalls == 2 and dir:inspect().leaderCalls == false)

        -- Difficulty wiring: Insane (5) unlocks extended earshot (850px vs 600px on Easy) and
        -- sharedImmunities (gated on effDiff >= 4) in d:plan(tick, id, difficulty()).
        g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_options.m_nDifficultyLevel = 5
        local farSub = g.add(sprite(3, 820, 0, 255, g.area, {
            levels = {[7] = 'S1'},
            stats = {[1] = 40, [38] = 10, [39] = 10, [34] = 4},
        }))
        g.ticks = 2300
        dir:observe({id = 3}, 'fighter')
        dir:observe({id = 1}, 'mage')
        assert(dir:recordImmunity(1, 11, 'SPWI304', 2300) == true)
        local insanePlan = dir:plan(3, 2300)
        assert(insanePlan ~= nil and insanePlan.leaderActive == true and insanePlan.obeysLeader == true)
        assert(insanePlan.sharedImmunities[11] and insanePlan.sharedImmunities[11].SPWI304 == true)

        -- Dropping difficulty to Easy (1) shrinks warband earshot to 600px and clears sharedImmunities
        g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_options.m_nDifficultyLevel = 1
        local easyPlan = dir:plan(3, 2301)
        assert(easyPlan ~= nil and easyPlan.leaderActive == false)
        assert(next(easyPlan.sharedImmunities) == nil)

        -- Restore monkeypatches
        coreMod.new = origCoreNew
        return true
    """) is True


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_runtime_ini_and_tactics_api(backend):
    assert _run(backend, """
        local runtime = require('adapters.eeex.runtime')
        local g = makeWorld()

        -- 1. Default INI values: Stufe 1+2 ON except AllyPeel=0 and WoundedRally=0 (OFF per AI-01!)
        local root = runtime.install(g, {version = 'test', arena = false, respawn = false, ui = false})
        local st = root.inspect()
        assert(st.tactics.decoySense == true)
        assert(st.tactics.allyPeel == 0)
        assert(st.tactics.woundedRally == false)
        assert(st.tactics.antiCast == true)
        assert(st.tactics.chokepoint == true)
        assert(st.tactics.tacticalPacing == true)
        assert(st.tactics.crisisPlanB == true)
        assert(st.tactics.leaderCalls == true)
        assert(st.tactics.reactiveProjectiles == true)
        assert(st.tactics.reactiveBurstCounters == true)
        assert(st.tactics.leaderSpacing == true)
        assert(type(st.startupErrors) == 'table')

        -- 2. setTactic + persistence + invalid rejection
        assert(root.setTactic('decoySense', false, true) == true)
        assert(g.ini.DecoySense == 0 and root.inspect().tactics.decoySense == false)
        assert(root.director:inspect().decoySense == false)

        assert(root.setTactic('allyPeel', true, true) == true)
        assert(g.ini.AllyPeel == 1 and root.inspect().tactics.allyPeel > 0)

        assert(root.setTactic('woundedRally', true, true) == true)
        assert(g.ini.WoundedRally == 1 and root.inspect().tactics.woundedRally == true)

        assert(root.setTactic('leaderCalls', false, true) == true)
        assert(g.ini.LeaderCalls == 0 and root.director:inspect().leaderCalls == false)

        assert(root.setTactic('reactiveProjectiles', false, true) == true)
        assert(g.ini.ReactiveProjectiles == 0 and root.inspect().tactics.reactiveProjectiles == false)

        assert(root.setTactic('reactiveBurstCounters', false, true) == true)
        assert(g.ini.ReactiveBurstCounters == 0 and root.inspect().tactics.reactiveBurstCounters == false)

        assert(root.setTactic('leaderSpacing', false, true) == true)
        assert(g.ini.LeaderSpacing == 0 and root.inspect().tactics.leaderSpacing == false)

        local okBad, errBad = root.setTactic('unknownKnob', true)
        assert(okBad == false and errBad == 'unknownKnob')
        local okType = root.setTactic('antiCast', 'yes')
        assert(okType == false)

        -- 3. setCreativeTactics(false) turns off Stufe 1 levers; setCreativeTactics(true) restores
        -- them while keeping AllyPeel=0 and WoundedRally=false OFF by default!
        assert(root.setCreativeTactics(false, true) == true)
        assert(g.ini.CreativeTactics == 0)
        st = root.inspect().tactics
        assert(st.antiCast == false and st.chokepoint == false and st.tacticalPacing == false and st.crisisPlanB == false)

        assert(root.setCreativeTactics(true, true) == true)
        assert(g.ini.CreativeTactics == 1)
        st = root.inspect().tactics
        assert(st.decoySense == true and st.antiCast == true and st.chokepoint == true and st.tacticalPacing == true and st.crisisPlanB == true)
        assert(st.allyPeel == 0 and st.woundedRally == false)

        -- 4. setReactiveAI(true/false, persist) toggles Phase 2 reactive switches
        assert(root.setReactiveAI(false, true) == true)
        assert(g.ini.ReactiveAI == 0)
        st = root.inspect().tactics
        assert(st.leaderCalls == false and st.reactiveProjectiles == false and st.reactiveBurstCounters == false and st.leaderSpacing == false)

        assert(root.setReactiveAI(true, true) == true)
        assert(g.ini.ReactiveAI == 1)
        st = root.inspect().tactics
        assert(st.leaderCalls == true and st.reactiveProjectiles == true and st.reactiveBurstCounters == true and st.leaderSpacing == true)

        -- 5. INI CreativeTactics=0 + explicit AllyPeel=1 / WoundedRally=1 on fresh install
        local g2 = makeWorld()
        g2.ini = {CreativeTactics = 0, AllyPeel = 1, WoundedRally = 1, ReactiveBurstCounters = 0}
        local root2 = runtime.install(g2, {version = 'test', arena = false, respawn = false, ui = false})
        local t2 = root2.inspect().tactics
        assert(t2.decoySense == false and t2.antiCast == false and t2.chokepoint == false)
        assert(t2.tacticalPacing == false and t2.crisisPlanB == false)
        assert(t2.allyPeel > 0 and t2.woundedRally == true)
        assert(t2.reactiveProjectiles == true and t2.reactiveBurstCounters == false and t2.leaderSpacing == true)
        return true
    """) is True
