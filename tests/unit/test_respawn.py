"""Tests for Fog-of-War respawn governance & rest-interruption perimeter (combat-intent/respawn.lua & adapters/eeex/respawn.lua)."""

import importlib
import struct
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]


def _run_lua(backend: str, script: str):
    runtime = importlib.import_module('lupa.' + backend).LuaRuntime()
    runtime.execute("package.path = ... .. '/?.lua;' .. package.path", ROOT.as_posix())
    return runtime.execute(script)


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_respawn_policy_tiers_distances_and_unbounded_cycles(backend):
    _run_lua(
        backend,
        """
        local respawn = require('combat-intent.respawn')

        -- Hardcoded infested areas = 1 turn (900 ticks)
        assert(respawn.tier({area = 'bg5201'}) == 'infested')
        assert(respawn.cooldownTicks({area = 'AR0404'}) == 900)

        -- Boss-gated infested areas (De'Arnise Keep & Umar Temple): 1 turn while boss lives, 2h after
        assert(respawn.tier({area = 'AR1302', bossDead = false}) == 'infested')
        assert(respawn.cooldownTicks({area = 'AR1302', bossDead = false}) == 900)
        assert(respawn.tier({area = 'AR1302', bossDead = true}) == 'dungeon')
        assert(respawn.cooldownTicks({area = 'AR1302', bossDead = true}) == 9000)
        assert(respawn.tier({area = 'AR1401', bossDead = false}) == 'infested')
        assert(respawn.tier({area = 'AR1401', bossDead = true}) == 'dungeon')

        -- High-density indoor threshold (>= 6 spawn points) -> infested; outdoor stays wilderness
        assert(respawn.tier({area = 'BG4101', outdoor = false, spawnCount = 6}) == 'infested')
        assert(respawn.tier({area = 'BG4101', outdoor = false, spawnCount = 5}) == 'dungeon')
        assert(respawn.cooldownTicks({area = 'BG4101', outdoor = false, spawnCount = 5}) == 9000)
        assert(respawn.tier({area = 'BG3200', outdoor = true, spawnCount = 10}) == 'wilderness')
        assert(respawn.cooldownTicks({area = 'BG3200', outdoor = true, spawnCount = 10}) == 54000)

        -- Distance floor scaling (640 px floor, 65% map diag up to 1100 px)
        assert(respawn.minDistance(nil) == 1100)
        assert(respawn.minDistance(2200) == 1100)
        assert(respawn.minDistance(1400) == 910)
        assert(respawn.minDistance(700) == 640)

        -- Firing detection
        assert(respawn.hasFired(150, 150, true) == true)
        assert(respawn.hasFired(15, 240, false) == true)
        assert(respawn.hasFired(150, 149, false) == false)

        -- Fresh initial room spawn untouched when party > 448 and not fired
        local fresh = respawn.evaluate({
            tick = 1000, saved = 0, partyDist = 700, countdown = 20,
            wasHeld = false, fired = false, cooldown = 9000, minDist = 1100,
        })
        assert(fresh.reason == 'fresh' and fresh.hold == false and fresh.saved == 0 and fresh.ready == nil)

        -- Seeing or firing an initial point arms governance and blocks immediate respawn
        local armed = respawn.evaluate({
            tick = 1000, saved = 0, partyDist = 350, countdown = 20,
            wasHeld = false, fired = false, cooldown = 9000, minDist = 1100,
        })
        assert(armed.reason == 'armed' and armed.hold == true and armed.saved == 10000 and armed.ready == 0)

        -- Even after cooldown passes, staying inside minDist blocks respawn ('distance')
        local heldDist = respawn.evaluate({
            tick = 12000, saved = 10000, partyDist = 900, countdown = 150,
            wasHeld = true, fired = false, cooldown = 9000, minDist = 1100,
        })
        assert(heldDist.reason == 'distance' and heldDist.hold == true and heldDist.ready == 0)

        -- Infinite respawn cycles (no wave cap): 12 consecutive fire -> cooldown -> distance -> release cycles
        local tick = 1000
        local saved = 10000
        for cycle = 1, 12 do
            local cool = respawn.evaluate({
                tick = tick + 100, saved = saved, partyDist = 1400, countdown = 150,
                wasHeld = true, fired = false, cooldown = 9000, minDist = 1100,
            })
            assert(cool.reason == 'cooldown' and cool.hold == true)

            tick = saved + 10
            local rel = respawn.evaluate({
                tick = tick, saved = saved, partyDist = 1400, countdown = 150,
                wasHeld = true, fired = false, cooldown = 9000, minDist = 1100,
            })
            assert(rel.reason == 'released' and rel.hold == false and rel.ready == 1 and rel.saved == 0 and rel.nextCountdown == 0)

            -- Party returns inside 448..800 px activation zone, point fires a real wave and re-arms
            local nextWave = respawn.evaluate({
                tick = tick + 5, saved = rel.saved, partyDist = 600, countdown = 240,
                wasHeld = false, fired = true, cooldown = 9000, minDist = 1100,
            })
            assert(nextWave.reason == 'armed' and nextWave.hold == true)
            saved = nextWave.saved
            assert(saved == tick + 5 + 9000)
        end
        """,
    )


def _bmp_header_bytes(w: int, h: int) -> bytes:
    header = struct.pack('<2sIHHI', b'BM', 118, 0, 0, 118)
    dib = struct.pack('<IIIHHIIIIII', 40, w, h, 1, 4, 0, 0, 0, 0, 16, 16)
    return header + dib


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_eeex_respawn_adapter_governance_and_rest_perimeter(backend):
    bmp = list(_bmp_header_bytes(80, 80))  # diag = sqrt(1280^2 + 960^2) = 1600 -> 1040 minDist
    _run_lua(
        backend,
        f"""
        local respawnMod = require('adapters.eeex.respawn')
        local bmpBytes = {{{','.join(str(b) for b in bmp)}}}

        local gameTime = 1000
        local areaVars = {{}}
        local globalVars = {{SPRITE_IS_DEADTORGAL = 0}}
        local queued = {{}}
        local area = {{
            m_resref = {{get = function() return 'AR1302' end}},
            m_header = {{m_areaType = 0}},
            m_lVertSort = {{}},
            m_lVertSortBack = {{}},
        }}
        local pc = {{
            m_id = 1, m_active = 1, m_pArea = area,
            m_pos = {{x = 1200, y = 400}},
            m_baseStats = {{m_hitPoints = 40, m_generalState = 0}},
        }}
        local sp1 = {{
            m_id = 101, m_objectType = 0x20, bReady = 1,
            m_pos = {{x = 400, y = 400}},
            m_countdown = 20,
        }}
        area.m_lVertSort = {{101}}
        local objs = {{[101] = sp1}}

        local g = {{
            CGameObjectType = {{SPAWNING = 0x20}},
            EngineGlobals = {{g_pBaldurChitin = {{m_pObjectGame = {{m_worldTime = {{m_gameTime = 1000}}}}}}}},
            EEex_Area_GetVisible = function() return area end,
            EEex_Sprite_GetInPortrait = function(i) return i == 0 and pc or nil end,
            EEex_GameObject_Get = function(id) return objs[id] end,
            EEex_GameObject_IsSprite = function(o) return o and o.m_objectType ~= 0x20 end,
            EEex_Area_GetVariableInt = function(_, k) return areaVars[k] or 0 end,
            EEex_Area_SetVariableInt = function(_, k, v) areaVars[k] = v end,
            EEex_GameState_GetGlobalInt = function(k) return globalVars[k] or 0 end,
            EEex_Resource_Fetch = function(res, kind)
                if res == 'AR1302SR' and kind == 'BMP' then
                    return {{Demand = function() return bmpBytes end, nSize = #bmpBytes}}
                end
                return nil
            end,
            EEex_UDToPtr = function(t) return type(t) == 'table' and 1000 or 0 end,
            EEex_ReadU8 = function(ptr) return bmpBytes[ptr - 1000 + 1] or 0 end,
            EEex_Area_GetNearestOpenPosition = function(_, px, py) return px, py end,
            EEex_Action_QueueResponseStringOnAIBase = function(cmd, sp)
                queued[#queued + 1] = {{id = sp.m_id, cmd = cmd}}
            end,
        }}
        local function setTime(t)
            gameTime = t
            g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime = t
        end

        local api = respawnMod.new(g, {{hookListeners = false, isEnabled = function() return true end}})

        -- Fresh point far from party (800 px > 448 sight): untouched
        api:step()
        assert(sp1.bReady == 1 and (areaVars['BGSE_SP_400_400_1'] or 0) == 0)

        -- Party sees sp1 (300 px <= 448 sight): arms governance (AR1302 boss alive => +900 = 1915)
        pc.m_pos.x = 700
        setTime(1015)
        api:step()
        assert(sp1.bReady == 0 and sp1.m_countdown == 150)
        assert(areaVars['BGSE_SP_400_400_1'] == 1915)

        -- Cooldown passes, but party is only 900 px away (< minDist 1040): still held!
        pc.m_pos.x = 1300
        setTime(2000)
        api:step()
        assert(sp1.bReady == 0 and sp1.m_countdown == 150)

        -- Party moves >= 1040 px away: released to 0 and bReady=1, area var reset to 0 for next FoW wave
        pc.m_pos.x = 1500
        setTime(2030)
        api:step()
        assert(sp1.bReady == 1 and sp1.m_countdown == 0)
        assert((areaVars['BGSE_SP_400_400_1'] or 0) == 0)

        -- Disable respawns cleanly unholds held points
        pc.m_pos.x = 700
        sp1.m_countdown = 240 -- simulate respawn fired & started new cooldown -> will hold
        setTime(2060)
        api:step()
        assert(sp1.bReady == 0 and sp1.m_countdown >= 150)
        api:setRespawnsEnabled(false)
        assert(sp1.bReady == 1 and sp1.m_countdown <= 90)

        -- Rest-interruption perimeter: time jump >= 4500 in same area moves close non-summoned hostile
        api:setRespawnsEnabled(true)
        local meleeHostile = {{
            m_id = 201, m_active = 1, m_pArea = area,
            m_pos = {{x = 750, y = 400}}, -- 50 px from PC at (700, 400)
            m_typeAI = {{m_EnemyAlly = 255}},
            m_lSummonedBy = {{m_Instance = -1}},
            m_nCopyParent = -1,
            m_baseStats = {{m_hitPoints = 20, m_generalState = 0}},
        }}
        local summonedHostile = {{
            m_id = 202, m_active = 1, m_pArea = area,
            m_pos = {{x = 730, y = 410}}, -- 32 px from PC, but summoned!
            m_typeAI = {{m_EnemyAlly = 255}},
            m_lSummonedBy = {{m_Instance = 99}},
            m_nCopyParent = -1,
            m_baseStats = {{m_hitPoints = 20, m_generalState = 0}},
        }}
        local clonedHostile = {{
            m_id = 203, m_active = 1, m_pArea = area,
            m_pos = {{x = 720, y = 410}}, -- clone!
            m_typeAI = {{m_EnemyAlly = 255}},
            m_lSummonedBy = {{m_Instance = -1}},
            m_nCopyParent = 201,
            m_baseStats = {{m_hitPoints = 20, m_generalState = 0}},
        }}
        local preExisting = {{
            m_id = 204, m_active = 1, m_pArea = area,
            m_pos = {{x = 760, y = 400}},
            m_typeAI = {{m_EnemyAlly = 255}},
            m_lSummonedBy = {{m_Instance = -1}},
            m_nCopyParent = -1,
            m_baseStats = {{m_hitPoints = 20, m_generalState = 0}},
        }}
        area.m_lVertSort = {{101, 204}}
        objs[204] = preExisting
        setTime(2100)
        api:step() -- 204 known before rest

        -- Rest happens: +4500 ticks, meleeHostile + summonedHostile + clonedHostile spawn next to party
        area.m_lVertSort = {{101, 201, 202, 203, 204}}
        objs[201] = meleeHostile
        objs[202] = summonedHostile
        objs[203] = clonedHostile
        setTime(6700)
        api:step()
        assert(#queued == 1 and queued[1].id == 201, 'expected only non-summoned new melee hostile moved')
        assert(queued[1].cmd:match('^JumpToPoint%(%[%d+%.%d+%]%)\\nFaceObject%(NearestEnemyOf%(Myself%)%)$'))
        local jx, jy = queued[1].cmd:match('%[(%d+)%.(%d+)%]')
        local d = math.sqrt((tonumber(jx) - 700)^2 + (tonumber(jy) - 400)^2)
        assert(d >= 280 and d <= 420)
        local st = api:inspect()
        assert(st.counts.restJumps == 1 and st.counts.restRelocated == 1)
        """,
    )


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_eeex_respawn_native_cgamespawning_memory_layout(backend):
    bmp = list(_bmp_header_bytes(80, 80))  # diag = 1600 -> minDist = 1040
    _run_lua(
        backend,
        f"""
        local respawnMod = require('adapters.eeex.respawn')
        local bmpBytes = {{{','.join(str(b) for b in bmp)}}}

        local gameTime = 1000
        local areaVars = {{}}
        local area = {{
            m_resref = {{get = function() return 'AR0701' end}},
            m_header = {{m_areaType = 0}},
            m_lVertSort = {{101, 102}},
            m_lVertSortBack = {{}},
        }}
        local pc = {{
            m_id = 1, m_active = 1, m_pArea = area,
            m_pos = {{x = 1200, y = 400}},
            m_baseStats = {{m_hitPoints = 40, m_generalState = 0}},
            m_typeAI = {{m_EnemyAlly = 2}},
        }}
        local pcAlly = {{
            m_id = 2, m_active = 1, m_pArea = area,
            m_pos = {{x = 1220, y = 400}},
            m_baseStats = {{m_hitPoints = 40, m_generalState = 0}},
            m_typeAI = {{m_EnemyAlly = 255}}, -- unreset recruited NPC EA must NEVER be treated as hostile
            m_lSummonedBy = {{m_Instance = -1}},
            m_nCopyParent = -1,
        }}

        -- Real native userdata mocks (EEex CGameSpawning layout: +0xDA wMethod, +0xE6 wEnabled, +0xF4 m_countdown)
        local mem = {{
            -- sp1: wMethod=0 (unconditional ready), wEnabled=1, .ARE garbage in +0xF4 (16843009)
            [0x20000 + 0xDA] = 0,
            [0x20000 + 0xE6] = 1,
            [0x20000 + 0xF4] = 16843009,
            -- sp2: wEnabled=0 (deactivated) -> never touched
            [0x30000 + 0xDA] = 0,
            [0x30000 + 0xE6] = 0,
            [0x30000 + 0xF4] = 0,
        }}
        local function makeSpawnUd(base, x, y)
            local ud = newproxy(true)
            getmetatable(ud).__index = {{
                m_id = base,
                m_objectType = 0x20,
                m_pos = {{x = x, y = y}},
                _ptr = base,
            }}
            return ud
        end
        local sp1 = makeSpawnUd(0x20000, 400, 400)
        local sp2 = makeSpawnUd(0x30000, 420, 400)
        local objs = {{[101] = sp1, [102] = sp2, [1] = pc, [2] = pcAlly}}
        area.m_lVertSort = {{101, 102, 1}}
        local queued = {{}}

        local g = {{
            CGameObjectType = {{SPAWNING = 0x20}},
            EngineGlobals = {{g_pBaldurChitin = {{m_pObjectGame = {{m_worldTime = {{m_gameTime = 1000}}}}}}}},
            EEex_Area_GetVisible = function() return area end,
            EEex_Sprite_GetInPortrait = function(i)
                if i == 0 then return pc end
                if i == 1 then return pcAlly end
                return nil
            end,
            EEex_GameObject_Get = function(id) return objs[id] end,
            EEex_GameObject_IsSprite = function(o) return o and o.m_objectType ~= 0x20 end,
            EEex_Area_GetVariableInt = function(_, k) return areaVars[k] or 0 end,
            EEex_Area_SetVariableInt = function(_, k, v) areaVars[k] = v end,
            EEex_GameState_GetGlobalInt = function() return 0 end,
            EEex_Resource_Fetch = function(res, kind)
                if res == 'AR0701SR' and kind == 'BMP' then
                    return {{Demand = function() return bmpBytes end, nSize = #bmpBytes}}
                end
                return nil
            end,
            EEex_UDToPtr = function(t)
                if type(t) == 'table' then return 1000 end
                if type(t) == 'userdata' then return t._ptr end
                return 0
            end,
            EEex_ReadU8 = function(ptr) return bmpBytes[ptr - 1000 + 1] or 0 end,
            EEex_ReadU16 = function(addr) return mem[addr] or 0 end,
            EEex_WriteU16 = function(addr, v) mem[addr] = v end,
            EEex_Read32 = function(addr) return mem[addr] or 0 end,
            EEex_Write32 = function(addr, v) mem[addr] = v end,
            EEex_Action_QueueResponseStringOnAIBase = function(cmd, sp)
                queued[#queued + 1] = {{id = sp.m_id, cmd = cmd}}
            end,
        }}
        local function setTime(t)
            gameTime = t
            g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime = t
        end

        local api = respawnMod.new(g, {{hookListeners = false, isEnabled = function() return true end}})

        -- Distant: sp1 untouched (wMethod stays 0), sp2 skipped
        api:step()
        assert(mem[0x20000 + 0xDA] == 0 and (areaVars['BGSE_SP_400_400_1'] or 0) == 0)

        -- Sight: holds sp1 via bits 1+4 (wMethod=5), m_countdown=150; sp2 still 0
        pc.m_pos.x = 700
        setTime(1015)
        api:step()
        assert(mem[0x20000 + 0xDA] == 5 and mem[0x20000 + 0xF4] == 150)
        assert(mem[0x30000 + 0xDA] == 0)

        -- After cooldown and >= 1040 px away: restores original wMethod=0, m_countdown=0, saved=0
        pc.m_pos.x = 1500
        pcAlly.m_pos.x = 1520
        setTime(2000)
        api:step()
        assert(mem[0x20000 + 0xDA] == 0 and mem[0x20000 + 0xF4] == 0)
        assert((areaVars['BGSE_SP_400_400_1'] or 0) == 0)

        -- Engine fires sp1 natively while party is at 600 px (wMethod flips 0->4, countdown=90):
        -- BGSE detects waiting edge and re-arms cooldown + holds countdown at >= 150
        pc.m_pos.x = 1000
        pcAlly.m_pos.x = 1020
        mem[0x20000 + 0xDA] = 4
        mem[0x20000 + 0xF4] = 90
        setTime(2030)
        api:step()
        assert(mem[0x20000 + 0xDA] == 5 and mem[0x20000 + 0xF4] == 150)
        assert(areaVars['BGSE_SP_400_400_1'] == 2930)

        -- Kill switch Respawns=false cleanly restores original wMethod=0 and clamps countdown <= 90
        api:setRespawnsEnabled(false)
        assert(mem[0x20000 + 0xDA] == 0 and mem[0x20000 + 0xF4] == 90)

        -- Portrait member pcAlly with EA=255 entering area on +4800 rest jump is never treated as hostile
        pcAlly.m_pos.x = pc.m_pos.x + 20
        area.m_lVertSort = {{101, 102, 1, 2}}
        setTime(7000)
        api:step()
        assert(#queued == 0 and api:inspect().counts.restRelocated == 0)
        """,
    )


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_antifarming_policy_and_adapter(backend):
    _run_lua(
        backend,
        """
        local ambush = require('combat-intent.ambush')
        local respawnMod = require('adapters.eeex.respawn')

        -- 1. Pure policy: rest attrition threshold (> 5)
        for i = 0, 5 do
            assert(ambush.shouldStripRestAmbush(i) == false)
        end
        assert(ambush.shouldStripRestAmbush(6) == true)
        assert(ambush.shouldStripRestAmbush(10) == true)
        assert(ambush.shouldStripRestAmbush(nil) == false)

        -- 2. Pure policy: petrification XP zeroing
        assert(ambush.shouldZeroPetrifiedXp({
            enabled = true, isParty = false, ea = 255, state = 0x80, stoneTicks = 36, wasSeenLive = true, xpValue = 7000
        }) == true)
        assert(ambush.shouldZeroPetrifiedXp({
            enabled = true, isParty = false, ea = 128, state = 0x81, stoneTicks = 36, wasSeenLive = true, xpValue = 1400
        }) == true)
        assert(ambush.shouldZeroPetrifiedXp({
            enabled = true, isParty = false, ea = 255, state = 0x80, stoneTicks = 35, wasSeenLive = true, xpValue = 7000
        }) == false)
        assert(ambush.shouldZeroPetrifiedXp({
            enabled = true, isParty = false, ea = 255, state = 0x80, stoneTicks = nil, wasSeenLive = true, xpValue = 7000
        }) == false)
        assert(ambush.shouldZeroPetrifiedXp({
            enabled = false, isParty = false, ea = 255, state = 0x80, stoneTicks = 36, wasSeenLive = true, xpValue = 7000
        }) == false)
        assert(ambush.shouldZeroPetrifiedXp({
            enabled = true, isParty = true, ea = 2, state = 0x80, stoneTicks = 36, wasSeenLive = true, xpValue = 7000
        }) == false)
        assert(ambush.shouldZeroPetrifiedXp({
            enabled = true, isParty = true, ea = 254, state = 0x80, stoneTicks = 36, wasSeenLive = true, xpValue = 7000
        }) == false)
        for _, friendlyEa in ipairs({2, 3, 5}) do
            assert(ambush.shouldZeroPetrifiedXp({
                enabled = true, isParty = false, ea = friendlyEa, state = 0x80, stoneTicks = 36, wasSeenLive = true, xpValue = 7000
            }) == false)
        end
        assert(ambush.shouldZeroPetrifiedXp({
            enabled = true, isParty = false, ea = 255, state = 0x80, stoneTicks = 36, wasSeenLive = false, xpValue = 7000
        }) == false)
        assert(ambush.shouldZeroPetrifiedXp({
            enabled = true, isParty = false, ea = 255, state = 0, stoneTicks = 36, wasSeenLive = true, xpValue = 7000
        }) == false)
        assert(ambush.shouldZeroPetrifiedXp({
            enabled = true, isParty = false, ea = 255, state = 0x80, stoneTicks = 36, wasSeenLive = true, xpValue = 0
        }) == false)

        -- 3. Adapter: Rest-ambush attrition (Area A: 1..5 full, 6+ stripped; Area B: fresh) + Petrify XP
        local gameTime = 1000
        local areaAVars, areaBVars = {}, {}
        local areaA = {
            m_resref = {get = function() return 'BG1401' end},
            m_header = {m_areaType = 0},
            m_lVertSort = {},
            m_lVertSortBack = {},
            m_lVertSortUnder = {},
            m_lVertSortFlight = {},
        }
        local areaB = {
            m_resref = {get = function() return 'BG4501' end},
            m_header = {m_areaType = 0},
            m_lVertSort = {},
            m_lVertSortBack = {},
            m_lVertSortUnder = {},
            m_lVertSortFlight = {},
        }
        local activeArea = areaA
        local activeVars = areaAVars
        local pc = {
            m_id = 1, m_active = 1, m_pArea = areaA,
            m_pos = {x = 500, y = 500},
            m_baseStats = {m_hitPoints = 40, m_generalState = 0, m_xpValue = 0},
            m_derivedStats = {m_nXPValue = 0, m_nGold = 0},
            m_typeAI = {m_EnemyAlly = 2},
        }
        local objs = {[1] = pc}

        local g = {
            CGameObjectType = {SPAWNING = 0x20},
            EngineGlobals = {g_pBaldurChitin = {m_pObjectGame = {m_worldTime = {m_gameTime = 1000}}}},
            EEex_Area_GetVisible = function() return activeArea end,
            EEex_Sprite_GetInPortrait = function(i) return i == 0 and pc or nil end,
            EEex_GameObject_Get = function(id) return objs[id] end,
            EEex_GameObject_IsSprite = function(o, allowDead)
                if not o or o.m_objectType == 0x20 then return false end
                if allowDead then return true end
                local st = o.m_baseStats and o.m_baseStats.m_generalState or 0
                return math.floor(st / 64) % 64 == 0
            end,
            EEex_Area_GetVariableInt = function(a, k)
                local store = (a == areaB) and areaBVars or areaAVars
                return store[k] or 0
            end,
            EEex_Area_SetVariableInt = function(a, k, v)
                local store = (a == areaB) and areaBVars or areaAVars
                store[k] = v
            end,
            EEex_GameState_GetGlobalInt = function() return 0 end,
            EEex_Area_GetNearestOpenPosition = function(_, px, py) return px, py end,
            EEex_Action_QueueResponseStringOnAIBase = function() end,
        }
        local function setTime(t)
            gameTime = t
            g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime = t
        end
        local function makeMob(id, xp, gold, itemFlags, summoned)
            local item = {m_flags = itemFlags}
            local items = {
                _slots = {[2] = item},
                get = function(self, s) return self._slots[s] end,
            }
            return {
                m_id = id, m_active = 1, m_pArea = activeArea,
                m_pos = {x = 900, y = 500},
                m_typeAI = {m_EnemyAlly = 255},
                m_lSummonedBy = {m_Instance = summoned and 1 or -1},
                m_nCopyParent = -1,
                m_baseStats = {m_hitPoints = 30, m_generalState = 0, m_xpValue = xp},
                m_derivedStats = {m_nXPValue = xp, m_nGold = gold},
                m_equipment = {m_items = items},
            }
        end

        -- Pre-placed statue on areaA entry keeps its XP until revived and re-petrified
        local preStatue = makeMob(50, 4000, 0, 0x01, false)
        preStatue.m_baseStats.m_generalState = 0x80
        -- Live basilisk on Front list (#spawns == 0) + live familiar (EA = 3)
        local basilisk = makeMob(51, 7000, 0, 0x01, false)
        local familiar = makeMob(52, 500, 0, 0x01, false)
        familiar.m_typeAI.m_EnemyAlly = 3
        objs[50], objs[51], objs[52] = preStatue, basilisk, familiar
        areaA.m_lVertSort = {1, 50, 52}
        areaA.m_lVertSortUnder = {51}

        local api = respawnMod.new(g, {hookListeners = false, isEnabled = function() return true end})
        api:step()
        assert(preStatue.m_baseStats.m_xpValue == 4000, 'pre-placed statue must keep 1st-time XP')
        assert(basilisk.m_baseStats.m_xpValue == 7000)

        -- Peaceful 8-hour rest (#newlyAppeared == 0) must NOT increment BGSE_RA_CNT
        setTime(1000 + 36000)
        api:step()
        assert((areaAVars['BGSE_RA_CNT'] or 0) == 0)

        -- Petrify basilisk and familiar + party member: XP stays intact on tick 0 (allows ApplyTriggers payout)
        basilisk.m_baseStats.m_generalState = 0x80
        familiar.m_baseStats.m_generalState = 0x80
        pc.m_baseStats.m_generalState = 0x80
        setTime(gameTime + 15)
        api:step()
        assert(basilisk.m_baseStats.m_xpValue == 7000, 'must preserve 1st-time XP on petrify tick 0')
        assert(api:inspect().counts.stoneXpZeroed == 0)
        -- After +30 ticks (inside grace window): still preserved; after STONE_XP_GRACE_TICKS (36 ticks): zeroed once; familiar and party stay untouched
        setTime(gameTime + 30)
        api:step()
        assert(basilisk.m_baseStats.m_xpValue == 7000, 'must preserve 1st-time XP through 30-tick ApplyTriggers window')
        setTime(gameTime + 6)
        api:step()
        assert(basilisk.m_baseStats.m_xpValue == 0 and basilisk.m_derivedStats.m_nXPValue == 0)
        assert(familiar.m_baseStats.m_xpValue == 500, 'familiar must never be zeroed')
        assert(pc.m_baseStats.m_generalState == 0x80)
        pc.m_baseStats.m_generalState = 0
        assert(api:inspect().counts.stoneXpZeroed == 1)

        -- Un-petrify preStatue, see it alive (clears stoneSeenAt), petrify it: keeps XP at +0 and +30, zeroed at +36
        preStatue.m_baseStats.m_generalState = 0
        setTime(gameTime + 15)
        api:step()
        assert(preStatue.m_baseStats.m_xpValue == 4000)
        preStatue.m_baseStats.m_generalState = 0x80
        setTime(gameTime + 15)
        api:step()
        assert(preStatue.m_baseStats.m_xpValue == 4000)
        setTime(gameTime + 30)
        api:step()
        assert(preStatue.m_baseStats.m_xpValue == 4000)
        setTime(gameTime + 6)
        api:step()
        assert(preStatue.m_baseStats.m_xpValue == 0)
        assert(api:inspect().counts.stoneXpZeroed == 2)

        -- Rest ambushes 1..5 in areaA keep full XP, gold, and item flags
        for wave = 1, 5 do
            local m = makeMob(100 + wave, 975, 120, 0x01, false)
            objs[100 + wave] = m
            areaA.m_lVertSort[#areaA.m_lVertSort + 1] = 100 + wave
            setTime(gameTime + 4600)
            api:step()
            assert(areaAVars['BGSE_RA_CNT'] == wave)
            assert(m.m_baseStats.m_xpValue == 975 and m.m_derivedStats.m_nGold == 120)
            assert(m.m_equipment.m_items._slots[2].m_flags == 0x01)
        end

        -- Rest ambush 6 in areaA with async CMessageHandler delivery:
        -- clock jumps +4600 with #newlyAppeared == 0, then m6 arrives at +2 ticks and m6b at +4 ticks in same window!
        -- Must count BGSE_RA_CNT == 6 ONCE and strip both m6 and m6b; summoned ignored.
        setTime(gameTime + 4600)
        api:step()
        assert(areaAVars['BGSE_RA_CNT'] == 5, 'async rest window must not increment until hostiles appear')
        local m6 = makeMob(106, 975, 120, 0x01, false)
        local sum6 = makeMob(107, 500, 50, 0x01, true)
        objs[106], objs[107] = m6, sum6
        areaA.m_lVertSort[#areaA.m_lVertSort + 1] = 106
        areaA.m_lVertSort[#areaA.m_lVertSort + 1] = 107
        setTime(gameTime + 2)
        api:step()
        assert(areaAVars['BGSE_RA_CNT'] == 6)
        assert(m6.m_baseStats.m_xpValue == 0 and m6.m_derivedStats.m_nXPValue == 0 and m6.m_derivedStats.m_nGold == 0)
        assert(m6.m_equipment.m_items._slots[2].m_flags == 0x0B)
        assert(sum6.m_baseStats.m_xpValue == 500 and sum6.m_equipment.m_items._slots[2].m_flags == 0x01)
        local m6b = makeMob(108, 975, 120, 0x01, false)
        objs[108] = m6b
        areaA.m_lVertSort[#areaA.m_lVertSort + 1] = 108
        setTime(gameTime + 2)
        api:step()
        assert(areaAVars['BGSE_RA_CNT'] == 6, 'second pack arrival in same rest window must not double-count')
        assert(m6b.m_baseStats.m_xpValue == 0 and m6b.m_equipment.m_items._slots[2].m_flags == 0x0B)

        -- Move to areaB: independent per-area counter starts at 1 with full rewards,
        -- and seenLiveSprites resets across area transitions (even if an actor ID matches areaA)
        activeArea = areaB
        pc.m_pArea = areaB
        local statueReusedId = makeMob(106, 4000, 0, 0x01, false)
        statueReusedId.m_baseStats.m_generalState = 0x80
        objs[106] = statueReusedId
        areaB.m_lVertSort = {1, 106}
        setTime(gameTime + 15)
        api:step()
        setTime(gameTime + 36)
        api:step()
        assert(statueReusedId.m_baseStats.m_xpValue == 4000, 'seenLiveSprites must reset on area transition')
        local wyvern = makeMob(201, 1400, 80, 0x01, false)
        objs[201] = wyvern
        areaB.m_lVertSort = {1, 106, 201}
        setTime(gameTime + 4600)
        api:step()
        assert(areaBVars['BGSE_RA_CNT'] == 1)
        assert(wyvern.m_baseStats.m_xpValue == 1400 and wyvern.m_derivedStats.m_nGold == 80)
        assert(wyvern.m_equipment.m_items._slots[2].m_flags == 0x01)

        -- Disable toggle stops both rest attrition and petrification XP zeroing
        api:setAntiFarmingEnabled(false)
        assert(api:inspect().antiFarming == false)
        areaBVars['BGSE_RA_CNT'] = 5
        local wyvern2 = makeMob(202, 1400, 80, 0x01, false)
        objs[202] = wyvern2
        areaB.m_lVertSort = {1, 201, 202}
        setTime(gameTime + 4600)
        api:step()
        assert(areaBVars['BGSE_RA_CNT'] == 5)
        assert(wyvern2.m_baseStats.m_xpValue == 1400 and wyvern2.m_equipment.m_items._slots[2].m_flags == 0x01)
        wyvern2.m_baseStats.m_generalState = 0x80
        setTime(gameTime + 15)
        api:step()
        setTime(gameTime + 40)
        api:step()
        assert(wyvern2.m_baseStats.m_xpValue == 1400)
        """,
    )


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_eeex_respawn_hold_survives_reload_and_area_change_and_leaves_one_time_points(backend):
    """A hold's original wMethod lives in the area's variables, so a reload or a trip to another area does not
    leave the hold's bits in the save; a one-time point (bit 2) is never held, and a hold an earlier version put
    on one is undone; a point the game itself set waiting keeps its own countdown."""
    bmp = list(_bmp_header_bytes(80, 80))  # diag = 1600 -> minDist = 1040
    _run_lua(
        backend,
        f"""
        local respawnMod = require('adapters.eeex.respawn')
        local bmpBytes = {{{','.join(str(b) for b in bmp)}}}

        local vars = {{}}
        local function areaOf(resref)
            return {{
                m_resref = {{get = function() return resref end}},
                m_header = {{m_areaType = 0}},
                m_lVertSort = {{}},
                m_lVertSortBack = {{}},
            }}
        end
        local area, elsewhere = areaOf('AR0701'), areaOf('AR0702')
        local visible = area
        local pc = {{
            m_id = 1, m_active = 1, m_pArea = area,
            m_pos = {{x = 1200, y = 400}},
            m_baseStats = {{m_hitPoints = 40, m_generalState = 0}},
            m_typeAI = {{m_EnemyAlly = 2}},
        }}
        -- sp1: a point that spawns whenever it can (wMethod 0); sp2: far off, the game set it waiting itself after
        -- a wave of its own (1 + 4, countdown 600); sp3: a one-time point (2) beside sp1; sp4: a one-time point an
        -- earlier version held (7, its own 2 kept in the area as 3).
        local mem = {{
            [0x20000 + 0xDA] = 0, [0x20000 + 0xE6] = 1, [0x20000 + 0xF4] = 16843009,
            [0x30000 + 0xDA] = 5, [0x30000 + 0xE6] = 1, [0x30000 + 0xF4] = 600,
            [0x40000 + 0xDA] = 2, [0x40000 + 0xE6] = 1, [0x40000 + 0xF4] = 16843009,
            [0x50000 + 0xDA] = 7, [0x50000 + 0xE6] = 1, [0x50000 + 0xF4] = 150,
        }}
        vars[area] = {{BGSE_SM_2000_800_1 = 3}}
        local function makeSpawnUd(base, x, y)
            local ud = newproxy(true)
            getmetatable(ud).__index = {{m_id = base, m_objectType = 0x20, m_pos = {{x = x, y = y}}, _ptr = base}}
            return ud
        end
        local objs = {{[101] = makeSpawnUd(0x20000, 400, 400), [102] = makeSpawnUd(0x30000, 2600, 400),
            [103] = makeSpawnUd(0x40000, 420, 420), [104] = makeSpawnUd(0x50000, 2000, 800), [1] = pc}}
        area.m_lVertSort = {{101, 102, 103, 104, 1}}
        local g = {{
            CGameObjectType = {{SPAWNING = 0x20}},
            EngineGlobals = {{g_pBaldurChitin = {{m_pObjectGame = {{m_worldTime = {{m_gameTime = 1000}}}}}}}},
            EEex_Area_GetVisible = function() return visible end,
            EEex_Sprite_GetInPortrait = function(i) if i == 0 then return pc end return nil end,
            EEex_GameObject_Get = function(id) return objs[id] end,
            EEex_GameObject_IsSprite = function(o) return o and o.m_objectType ~= 0x20 end,
            EEex_Area_GetVariableInt = function(a, k) return (vars[a] or {{}})[k] or 0 end,
            EEex_Area_SetVariableInt = function(a, k, v) vars[a] = vars[a] or {{}}; vars[a][k] = v end,
            EEex_GameState_GetGlobalInt = function() return 0 end,
            EEex_Resource_Fetch = function(res, kind)
                if res == 'AR0701SR' and kind == 'BMP' then
                    return {{Demand = function() return bmpBytes end, nSize = #bmpBytes}}
                end
                return nil
            end,
            EEex_UDToPtr = function(t)
                if type(t) == 'table' then return 1000 end
                if type(t) == 'userdata' then return t._ptr end
                return 0
            end,
            EEex_ReadU8 = function(ptr) return bmpBytes[ptr - 1000 + 1] or 0 end,
            EEex_ReadU16 = function(addr) return mem[addr] or 0 end,
            EEex_WriteU16 = function(addr, v) mem[addr] = v end,
            EEex_Read32 = function(addr) return mem[addr] or 0 end,
            EEex_Write32 = function(addr, v) mem[addr] = v end,
        }}
        local function at(t)
            g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime = t
        end
        local function var(name) return (vars[area] or {{}})[name] or 0 end
        local api = respawnMod.new(g, {{hookListeners = false, isEnabled = function() return true end}})

        -- Far from all: nothing held; the game's own wait on sp2 stays as the game set it; the earlier hold on
        -- the one-time sp4 is undone to its own 2 and the area forgets it.
        api:step()
        assert(mem[0x20000 + 0xDA] == 0 and mem[0x40000 + 0xDA] == 2)
        assert(mem[0x30000 + 0xDA] == 5 and mem[0x30000 + 0xF4] == 600, mem[0x30000 + 0xDA])
        assert(mem[0x50000 + 0xDA] == 2 and var('BGSE_SM_2000_800_1') == 0, mem[0x50000 + 0xDA])
        assert(api:inspect().held == 0 and api:inspect().counts.recovered == 1)

        -- In sight of sp1: held with bits 1 and 4 (0 -> 5), its own bits kept in the area (0 + 1). The one-time
        -- point beside it is not held.
        pc.m_pos.x = 700
        at(1015)
        api:step()
        assert(mem[0x20000 + 0xDA] == 5 and mem[0x20000 + 0xF4] == 150)
        assert(var('BGSE_SM_400_400_1') == 1 and var('BGSE_SP_400_400_1') == 1915)
        assert(mem[0x40000 + 0xDA] == 2 and var('BGSE_SM_420_420_1') == 0)

        -- A reload forgets the engine's memory: the hold comes back from the area and goes on.
        mem[0x20000 + 0xF4] = 20
        api:invalidate()
        at(1030)
        api:step()
        assert(api:inspect().held == 1 and api:inspect().counts.recovered == 2)
        assert(mem[0x20000 + 0xDA] == 5 and mem[0x20000 + 0xF4] == 150)

        -- The party leaves for another area and comes back after the cooldown, far off: the hold is undone to
        -- the point's own bits (0, not 1), and the area forgets it.
        visible = elsewhere
        at(1045)
        api:step()
        visible = area
        pc.m_pos.x = 1500
        at(2000)
        api:step()
        assert(mem[0x20000 + 0xDA] == 0 and mem[0x20000 + 0xF4] == 0, mem[0x20000 + 0xDA])
        assert(var('BGSE_SM_400_400_1') == 0 and var('BGSE_SP_400_400_1') == 0)
        assert(api:inspect().held == 0 and api:inspect().counts.recovered == 3)

        -- Held again, then a reload and the respawn switch off: the point gets its own bits back.
        pc.m_pos.x = 700
        at(2015)
        api:step()
        assert(mem[0x20000 + 0xDA] == 5 and var('BGSE_SM_400_400_1') == 1)
        api:invalidate()
        api:setRespawnsEnabled(false)
        assert(mem[0x20000 + 0xDA] == 0 and mem[0x20000 + 0xF4] == 90, mem[0x20000 + 0xDA])
        assert(var('BGSE_SM_400_400_1') == 0)

        -- The game's own wait on sp2 and the one-time sp3 were never touched.
        assert(mem[0x30000 + 0xDA] == 5 and mem[0x30000 + 0xF4] == 600)
        assert(mem[0x40000 + 0xDA] == 2)
        """,
    )
