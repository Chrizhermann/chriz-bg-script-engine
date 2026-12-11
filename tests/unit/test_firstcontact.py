"""Off-screen first-contact survival AI and search zone-crossing (Challenge Mode #15, Phase 1)."""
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
def test_firstcontact_classification_seals_and_safety_gates(backend):
    _run_lua(
        backend,
        """
        local fc = require('combat-intent.firstcontact')

        -- Offensive spells vs scouting/buffs/invisibility-detection
        assert(fc.isOffensiveSpell({roles = {damage = {who = {area = true}, filters = {enemies = true}}}}) == true)
        assert(fc.isOffensiveSpell({roles = {disable = {who = {point = true}}}}) == true)
        assert(fc.isOffensiveSpell({roles = {debuff = {who = {target = true}}}}) == true)
        assert(fc.isOffensiveSpell({roles = {removal = {who = {area = true}, kinds = {magic = true}}}}) == true)
        assert(fc.isOffensiveSpell({roles = {removal = {who = {area = true}, kinds = {invisibility = true}}}}) == false)
        assert(fc.isOffensiveSpell({roles = {buff = {who = {party = true}}}}) == false)
        assert(fc.isOffensiveSpell({roles = {summon = {who = {point = true}}}}) == false)
        assert(fc.isOffensiveSpell(nil) == false)

        -- Permanent seal and initial window
        assert(fc.isSealed(nil) == true)
        assert(fc.isSealed({sealed = true, fcLocal = 0}) == true)
        assert(fc.isSealed({sealed = false, fcLocal = 1}) == true)
        assert(fc.isSealed({sealed = false, fcLocal = 0}) == false)
        assert(fc.inInitialWindow(100, 130) == true)
        assert(fc.inInitialWindow(100, 131) == false)
        assert(fc.inInitialWindow(100, 99) == false)

        -- 5-gate neutral safety & hostile eligibility
        local okNeutral = {id = 1, ea = 128, alive = true, hooked = true, sealed = false, fcLocal = 0, minHp = 0}
        local okHostile = {id = 2, ea = 255, alive = true, hooked = true, sealed = false, fcLocal = 0, minHp = 0}
        assert(fc.canWakeNeutral(okNeutral, {cutscene = false, hostileNearTarget = false}) == true)
        assert(fc.canWakeHostile(okNeutral, {}) == false)
        assert(fc.canWakeHostile(okHostile, {}) == true)
        assert(fc.canWakeNeutral(okHostile, {}) == false)

        -- Reject if any single gate fails
        assert(fc.canWakeNeutral({id = 3, ea = 128, alive = true, hooked = false, sealed = false, minHp = 0}, {}) == false)
        assert(fc.canWakeNeutral({id = 4, ea = 128, alive = true, hooked = true, sealed = false, minHp = 1}, {}) == false)
        assert(fc.canWakeNeutral({id = 5, ea = 128, alive = false, hooked = true, sealed = false, minHp = 0}, {}) == false)
        assert(fc.canWakeNeutral({id = 6, ea = 128, alive = true, hooked = true, sealed = true, minHp = 0}, {}) == false)
        assert(fc.canWakeNeutral(okNeutral, {cutscene = true}) == false)
        assert(fc.canWakeNeutral(okNeutral, {hostileNearTarget = true}) == false)
        assert(fc.canWakeHostile(okHostile, {cutscene = true}) == false)
        assert(fc.canWakeHostile({id = 7, ea = 254, alive = true, hooked = true, sealed = false}, {}) == false)
        assert(fc.canWakeHostile({id = 8, ea = 30, alive = true, hooked = true, sealed = false}, {}) == false)
        """,
    )


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_firstcontact_chorus_projectile_and_3tier_reflexes(backend):
    _run_lua(
        backend,
        """
        local fc = require('combat-intent.firstcontact')
        local targeting = require('combat-intent.targeting')

        local drasus = {id = 10, ea = 128, alive = true, hooked = true, sealed = false, minHp = 0, x = 1568, y = 1866}
        local rezdan = {id = 11, ea = 128, alive = true, hooked = true, sealed = false, minHp = 0, x = 1681, y = 1828}
        local bystander = {id = 12, ea = 128, alive = true, hooked = false, sealed = false, minHp = 0, x = 1600, y = 1880}
        local farFoe = {id = 13, ea = 128, alive = true, hooked = true, sealed = false, minHp = 0, x = 2500, y = 1866}
        local cands = {drasus, rezdan, bystander, farFoe}

        -- Single/dual casters do not wake on windup
        local twoCasts = {
            {casterId = 1, tick = 100, offensive = true, doorBlocked = false, origin = {x = 1050, y = 1866}, dest = {x = 1600, y = 1866}, radius = 256, fire = true},
            {casterId = 2, tick = 102, offensive = true, doorBlocked = false, origin = {x = 1060, y = 1870}, dest = {x = 1600, y = 1866}, radius = 256, fire = true},
        }
        assert(#fc.evaluateChorus(twoCasts, cands, {}, 105) == 0)

        -- 3 identical casterId is NOT 3 distinct casters
        local sameCaster = {
            twoCasts[1],
            {casterId = 1, tick = 102, offensive = true, doorBlocked = false, origin = {x = 1060, y = 1870}, dest = {x = 1600, y = 1866}, radius = 256},
            {casterId = 1, tick = 103, offensive = true, doorBlocked = false, origin = {x = 1060, y = 1870}, dest = {x = 1600, y = 1866}, radius = 256},
        }
        assert(#fc.evaluateChorus(sameCaster, cands, {}, 105) == 0)

        -- 3 distinct casters within 680 px wake whole threatened group at tick + 3, leaving unhooked/far untouched
        local threeCasts = {
            twoCasts[1],
            twoCasts[2],
            {casterId = 3, tick = 104, offensive = true, doorBlocked = false, origin = {x = 1080, y = 1866}, dest = {x = 1600, y = 1866}, radius = 256, fire = true},
        }
        local cw = fc.evaluateChorus(threeCasts, cands, {}, 105)
        assert(#cw == 2)
        assert(cw[1].id == 10 and cw[1].wakeTick == 108 and cw[1].turnHostile == true and cw[1].reason == 'chorus')
        assert(cw[2].id == 11 and cw[2].wakeTick == 108 and cw[2].blast.fire == true)

        -- Closed door blocking chorus skips blocked cast -> < 3 unblocked -> no wake
        threeCasts[3].doorBlocked = true
        assert(#fc.evaluateChorus(threeCasts, cands, {}, 105) == 0)
        threeCasts[3].doorBlocked = false

        -- Projectile perception: outside 448 px sight -> 0; inside 448 px LoS -> group wakes at tick + 3
        local projFar = {
            offensive = true, fire = true, radius = 256,
            origin = {id = 1, x = 900, y = 1866},
            pos = {x = 1000, y = 1866},
            dest = {x = 1600, y = 1866},
        }
        assert(#fc.evaluateProjectile(projFar, cands, {}, 110) == 0)
        local projNear = {
            offensive = true, fire = true, radius = 256,
            origin = {id = 1, x = 900, y = 1866},
            pos = {x = 1200, y = 1866}, -- 368 px from drasus -> <= 448 sightRange
            dest = {x = 1600, y = 1866},
        }
        local pw = fc.evaluateProjectile(projNear, cands, {}, 110)
        assert(#pw == 2 and pw[1].id == 10 and pw[2].id == 11 and pw[1].wakeTick == 113 and pw[1].reason == 'projectile')
        assert(pw[1].clue.x == 900 and pw[1].clue.y == 1866)

        -- Threat boundary: targetId match & radius + margin (48)
        assert(fc.threatens({targetId = 10}, drasus) == true)
        assert(fc.threatens({dest = {x = 1568 + 300, y = 1866}, radius = 256}, drasus) == true) -- 300 <= 256+48
        assert(fc.threatens({dest = {x = 1568 + 310, y = 1866}, radius = 256}, drasus) == false)

        -- 3-tier survival reflexes
        local dull = fc.defensiveReflex({x = 1600, y = 1866, wit = 'dull', family = 'fighter'}, {{resref = 'POTN35', uses = 1}}, {'C0BER#00'}, projNear.dest)
        assert(dull.prebuff == false and dull.action == nil and dull.step == nil)

        local normRage = fc.defensiveReflex({x = 1600, y = 1866, wit = 'normal', family = 'fighter'}, {{resref = 'POTN35', uses = 1}}, {{resref = 'C0BER#00', ready = 1}}, {x = 1600, y = 1866, radius = 256})
        assert(normRage.prebuff == true and normRage.action.kind == 'innate' and normRage.action.resref == 'C0BER#00' and normRage.step == nil)

        local normPot = fc.defensiveReflex({x = 1600, y = 1866, wit = 'normal', family = 'fighter'}, {{resref = 'POTN35', uses = 1}}, {}, {x = 1600, y = 1866, radius = 256})
        assert(normPot.prebuff == true and normPot.action.kind == 'potion' and normPot.action.resref == 'POTN35' and normPot.step == nil)

        -- Fire potion used ONLY when blast.fire == true
        local fireFalse = fc.defensiveReflex({x = 1600, y = 1866, wit = 'normal', family = 'fighter'}, {{resref = 'POTN02', uses = 1}}, {}, {x = 1600, y = 1866, radius = 256, fire = false})
        assert(fireFalse.action == nil)
        local fireTrue = fc.defensiveReflex({x = 1600, y = 1866, wit = 'normal', family = 'fighter'}, {{resref = 'POTN02', uses = 1}}, {}, {x = 1600, y = 1866, radius = 256, fire = true})
        assert(fireTrue.action and fireTrue.action.resref == 'POTN02')

        -- Clever mage (high group) steps out of blast circle when not casting;
        -- ordinary fighter lifted to clever on Insane (group='average') does NOT Matrix-dodge in mid-air!
        local avgFighter = fc.defensiveReflex({x = 1720, y = 1866, wit = 'clever', group = 'average', family = 'fighter', casting = false}, {}, {}, {x = 1600, y = 1866, radius = 256, fire = true})
        assert(avgFighter.prebuff == true and avgFighter.action == nil and avgFighter.step == nil)

        local cleverStep = fc.defensiveReflex({x = 1720, y = 1866, wit = 'clever', group = 'high', family = 'mage', casting = false}, {}, {}, {x = 1600, y = 1866, radius = 256, fire = true})
        assert(cleverStep.prebuff == true and cleverStep.action == nil and cleverStep.step ~= nil)
        assert(targeting.distance(cleverStep.step, {x = 1600, y = 1866}) >= 256 + 24 - 1)
        local cleverCasting = fc.defensiveReflex({x = 1720, y = 1866, wit = 'clever', family = 'mage', casting = true}, {}, {}, {x = 1600, y = 1866, radius = 256})
        assert(cleverCasting.step == nil)
        """,
    )


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_zones_blocks_walk_and_search_zone_crossing(backend):
    _run_lua(
        backend,
        """
        local zones = require('combat-intent.zones')
        local seekers = require('adapters.eeex.search')

        local webZone = {
            id = 50, x = 250, y = 0, radius = 120, left = 24, every = 6, side = 'enemy', filter = 'all',
            spell = {level = 2, roles = {disable = {who = {area = true}, kinds = {web = true}, save = 'spell', saveBonus = -2, duration = 6}}},
        }
        local function makeInput(extra)
            local s = {id = 1, x = 0, y = 0, hp = 60, maxHp = 60, saves = {spell = 10}, protections = {}}
            if extra then for k, v in pairs(extra) do s[k] = v end end
            return {
                frame = {self = s, enemies = {}, allies = {}},
                zones = {webZone},
                mind = {wit = extra and extra.wit or 'clever', danger = 1, killBonus = 0.5, tactics = 1},
            }
        end

        -- Corridor blocked mid-way: destination (500,0) is outside Web, but walking straight crosses (250,0)
        local vuln = makeInput({wit = 'normal'})
        assert(zones.blocksPoint(vuln, {x = 500, y = 0}) == false)
        assert(zones.blocksPoint(vuln, {x = 250, y = 0}) == true)
        assert(zones.blocksWalk(vuln, {x = 500, y = 0}) == true)

        -- Immune via Minor Globe (opcode 102 covers spell power 1..4, incl. Web level 2) walks right through!
        local immune = makeInput({wit = 'clever', protections = {{opcode = 102, p1 = 2}, {opcode = 102, p1 = 4}}})
        assert(zones.blocksWalk(immune, {x = 500, y = 0}) == false)

        -- Dull or raging creature walks right into Web!
        local dull = makeInput({wit = 'dull'})
        assert(zones.blocksWalk(dull, {x = 500, y = 0}) == false)
        assert(zones.blocksPoint(dull, {x = 250, y = 0}) == false)
        local raging = makeInput({wit = 'normal', raging = true})
        assert(zones.blocksWalk(raging, {x = 500, y = 0}) == false)
        assert(zones.blocksPoint(raging, {x = 250, y = 0}) == false)

        -- Creature already standing inside the zone is NOT blocked by blocksWalk (escape handles it)
        local inside = makeInput({x = 220, wit = 'clever'})
        assert(zones.blocksWalk(inside, {x = 500, y = 0}) == false)

        -- Seeker integration: vulnerable walker stops, immune walks through, teleport jumps OVER the Web
        local objs = {
            [1] = {m_id = 1, m_pos = {x = 0, y = 0}, m_baseStats = {m_generalState = 0}, m_pArea = {m_resref = {get = function() return 'BG1800' end}}},
            [11] = {m_id = 11, m_pos = {x = 500, y = 0}, m_baseStats = {m_generalState = 0}},
        }
        local g = {
            EEex_GameObject_Get = function(id) return objs[id] end,
            EEex_GameObject_IsSprite = function(o) return o ~= nil end,
            EEex_Sprite_GetState = function(o) return (o.m_baseStats and o.m_baseStats.m_generalState) or 0 end,
            EEex_Sprite_GetStat = function() return 0 end,
            EEex_BAnd = function(a, b)
                local res, bit = 0, 1
                while a > 0 and b > 0 do
                    if a % 2 == 1 and b % 2 == 1 then res = res + bit end
                    a, b, bit = math.floor(a / 2), math.floor(b / 2), bit * 2
                end
                return res
            end,
            EEex_Area_ForAllOfTypeStringInRange = function() end,
        }
        local director = {clues = function() return {{id = 11, x = 500, y = 0, tick = 100}} end, group = function() return {} end}
        local tpRows = {{resref = 'TPBLNK', ready = 1, usable = true, list = 'innate', level = 1,
            spell = {target = 'point', range = 40, speed = 0, roles = {move = {kinds = {teleport = true}, who = {self = true}}}}}}
        local frameV = {area = 'BG1800', self = {id = 1, x = 0, y = 0, hp = 60, maxHp = 60, ea = 255}, enemies = {}}

        local sVuln = seekers.new(g, {director = director})
        local dv = sVuln:decide(objs[1], frameV, 120, 'fighter', {wit = 'normal', tactics = 1}, {}, {},
            function(p) return zones.blocksPoint(vuln, p) end, nil, function(p) return zones.blocksWalk(vuln, p) end)
        assert(dv.kind == 'look' and dv.zone == true)

        local sImm = seekers.new(g, {director = director})
        local di = sImm:decide(objs[1], frameV, 120, 'mage', {wit = 'clever', tactics = 1}, {}, {},
            function(p) return zones.blocksPoint(immune, p) end, nil, function(p) return zones.blocksWalk(immune, p) end)
        assert(di.kind == 'search' and di.point.x == 500)

        -- Teleport jumps OVER mid-corridor Web (toward = 500 safe, landing point = 450 safe beyond Web at 250 +- 120!)
        local sTp = seekers.new(g, {director = director})
        local dt = sTp:decide(objs[1], frameV, 120, 'mage', {wit = 'clever', tactics = 1}, tpRows, {},
            function(p) return zones.blocksPoint(vuln, p) end, nil, function(p) return zones.blocksWalk(vuln, p) end)
        assert(dt.kind == 'teleport' and dt.resref == 'TPBLNK' and dt.point.x > 370)
        """,
    )


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_firstcontact_adapter_drasus_bridge_and_skirmish_lockout(backend):
    """End-to-end simulation on Cloakwood Bridge (Drasus + Rezdan + Kysus + Genthore vs off-screen Fireball + trigger object)."""
    _run_lua(
        backend,
        """
        local hook = require('adapters.eeex.hook')
        local choiceMod = require('adapters.eeex.choice')
        local fcAdapterMod = require('adapters.eeex.firstcontact')
        local spells = require('combat-intent.spells')

        local tick = 100
        local objects = {}
        local queued, appliedEffects = {}, {}
        local function ptrList(items)
            return {m_nCount = #items, _items = items}
        end
        local function cstr(s)
            return {get = function() return s end, m_pchData = {get = function() return s end}}
        end
        local function makeSprite(opts)
            local locals = opts.locals or {}
            local eqItems = {}
            for slot, res in pairs(opts.items or {}) do
                eqItems[slot] = {cResRef = cstr(res), m_flags = 0, m_useCount1 = 1, m_useCount2 = 0, m_useCount3 = 0}
            end
            local mageSlots = {}
            for lvl = 0, 8 do mageSlots[lvl] = ptrList({}) end
            for _, s in ipairs(opts.spells or {}) do
                table.insert(mageSlots[s.level - 1]._items, {m_spellId = cstr(s.resref), m_flags = 1})
                mageSlots[s.level - 1].m_nCount = #mageSlots[s.level - 1]._items
            end
            local innSlots = ptrList({})
            for _, r in ipairs(opts.innates or {}) do
                table.insert(innSlots._items, {m_spellId = cstr(r), m_flags = 1})
                innSlots.m_nCount = #innSlots._items
            end
            local sp = {
                m_id = opts.id,
                m_resref = cstr(opts.resref),
                m_scriptName = cstr(opts.resref),
                m_pos = {x = opts.x, y = opts.y},
                m_typeAI = {m_EnemyAlly = opts.ea, m_Class = opts.class or 2, m_Race = 1, m_General = 1},
                m_baseStats = {m_generalState = 0, m_hitPoints = opts.hp or 70, m_maxHitPoints = opts.hp or 70},
                m_curAction = {m_actionID = 0},
                m_queuedActions = ptrList({}),
                m_timedEffectList = ptrList({}),
                m_equipedEffectList = ptrList({}),
                m_memorizedSpellsMage = {getReference = function(_, lvl) return mageSlots[lvl] end},
                m_memorizedSpellsPriest = {getReference = function(_, lvl) return ptrList({}) end},
                m_memorizedSpellsInnate = {getReference = function(_, lvl) return innSlots end},
                m_equipment = {m_selectedWeapon = 0, m_selectedWeaponAbility = 0, m_items = {get = function(_, s) return eqItems[s] end}},
                m_lStats = {[1] = opts.hp or 70, [34] = 9, [36] = 17, [38] = opts.int or 14, [40] = 14},
                _levels = opts.scripts or {},
                _locals = locals,
                GetQuickButtons = function(_, kind)
                    local btns = ptrList({})
                    if kind == 2 then
                        for _, s in ipairs(opts.spells or {}) do
                            table.insert(btns._items, {m_count = 1, m_bDisabled = 0, m_abilityId = {m_res = cstr(s.resref)}})
                        end
                    end
                    btns.m_nCount = #btns._items
                    return btns
                end,
            }
            objects[opts.id] = sp
            return sp
        end

        local pc1 = makeSprite({id = 1, resref = 'PC1', x = 900, y = 1866, ea = 2, class = 1, hp = 50})
        local drasus = makeSprite({id = 10, resref = 'DRASUS', x = 1568, y = 1866, ea = 128, class = 2, int = 16,
            scripts = {[7] = 'dw1melbe'}, items = {[15] = 'POTN35'}, innates = {'C0BER#00'}})
        local rezdan = makeSprite({id = 11, resref = 'REZDAN', x = 1681, y = 1828, ea = 128, class = 1, int = 18,
            scripts = {[7] = 'dw#mg561'}, spells = {{level = 4, resref = 'SPWI406'}}})
        local kysus = makeSprite({id = 12, resref = 'KYSUS', x = 1792, y = 1898, ea = 128, class = 1, int = 18,
            scripts = {[7] = 'dw#mg560'}, spells = {{level = 4, resref = 'SPWI406'}}})
        local gentho = makeSprite({id = 13, resref = 'GENTHO', x = 1654, y = 1949, ea = 128, class = 2, int = 12,
            scripts = {[7] = 'dw1range'}, items = {[15] = 'POTN35'}})
        local shop = makeSprite({id = 14, resref = 'SHOP01', x = 1610, y = 1875, ea = 128, class = 2, int = 14,
            scripts = {[7] = 'merch'}})

        -- Non-projectile trigger object inside m_lVertSort (must NOT crash or cast to CProjectileArea!)
        local nonProjTrigger = {m_id = 90, m_objectType = 0x41}
        objects[90] = nonProjTrigger

        local projObj = {
            m_id = 91,
            m_projectileType = 250,
            m_bReachedDestination = 0,
            m_sourceId = 1,
            m_explosionRange = 256,
            m_pos = {x = 1200, y = 1866}, -- crosses into drasus 448 px LoS!
            m_posDest = {x = 1650, y = 1870},
            m_effectList = ptrList({{m_sourceRes = cstr('SPWI304'), m_casterLevel = 9, m_effectId = 12, m_dWFlags = 0x80000}}),
        }
        objects[91] = projObj

        local area = {
            m_resref = cstr('BG1800'),
            m_header = {m_areaType = 1},
            m_lVertSort = ptrList({1, 10, 11, 12, 13, 14, 90, 91}),
            m_lVertSortBack = ptrList({}),
            m_lVertSortFlight = ptrList({91}),
            m_lDoorList = ptrList({}),
        }
        for _, sp in pairs(objects) do
            if sp.m_resref then sp.m_pArea = area end
        end

        local fbRec = {kind = 'SPL', resref = 'SPWI304', level = 3, spellType = 1, exclusion = 0, flags = 0, school = 6, secondary = 10, casting = {},
            abilities = {{target = 4, range = 30, speed = 3, projectile = 251, effects = {
                {opcode = 12, target = 2, power = 3, p1 = 0, p2 = 0x80000, dice = 6, sides = 6, timing = 1,
                    resist = 1, save = 2, saveBonus = 0, duration = 0, prob1 = 100, prob2 = 0, special = 0, res = ''}
            }}}}
        local globeRec = {kind = 'SPL', resref = 'SPWI406', level = 4, spellType = 1, exclusion = 0, flags = 0, school = 1, secondary = 4, casting = {},
            abilities = {{target = 5, range = 0, speed = 4, projectile = 1, effects = {
                {opcode = 102, target = 1, power = 4, p1 = 3, p2 = 0, timing = 0, duration = 60, resist = 0,
                    dice = 0, sides = 0, save = 0, saveBonus = 0, prob1 = 100, prob2 = 0, special = 0, res = ''}
            }}}}
        local reader = {
            get = function(kind, res)
                if kind == 'SPL' and res == 'SPWI304' then return fbRec end
                if kind == 'SPL' and res == 'SPWI406' then return globeRec end
                if kind == 'ITM' and res == 'POTN35' then return {kind = 'ITM', resref = 'POTN35', itemType = 9, abilities = {}} end
                return nil
            end,
            idsName = function() return 'HUMAN' end,
            lookup = function(kind, id)
                if kind == 'PRO' and id == 251 then return {kind = 'PRO', type = 3, radius = 256, areaFlags = 0} end
                return nil
            end,
        }

        local g = {}
        g.BGSE_HOOKED = {dw1melbe = 'fighter', ['dw#mg561'] = 'mage', ['dw#mg560'] = 'mage', dw1range = 'fighter'}
        g.EngineGlobals = {g_pBaldurChitin = {m_pObjectGame = {m_worldTime = {m_gameTime = 100}, m_options = {m_nDifficultyLevel = 4}}}}
        g.EEex_GameObject_Get = function(id) return objects[id] end
        g.EEex_GameObject_IsSprite = function(o) return o ~= nil and o.m_resref ~= nil end
        g.EEex_Projectile_Type = {Unknown = 1, CProjectile = 2, CProjectileArea = 8}
        g.EEex_Projectile_GetType = function(o)
            if o and o.m_id == 91 then return 8 end
            return 1
        end
        g.EEex_CastUD = function(o) return o end
        g.EEex_AIBase_GetScriptLevelResRef = function(o, lvl) return o._levels[lvl] or '' end
        g.EEex_Utility_IterateCPtrList = function(list, fn)
            for _, v in ipairs(list and list._items or {}) do if fn(v) == true then break end end
        end
        g.EEex_Utility_FreeCPtrList = function() end
        g.EEex_Sprite_GetState = function(o) return o.m_baseStats.m_generalState end
        g.EEex_Sprite_GetStat = function(o, st) return (o.m_lStats and o.m_lStats[st]) or 0 end
        g.EEex_Sprite_GetCastTimer = function() return -1 end
        g.EEex_Sprite_GetLocalInt = function(o, k) return o._locals[k] or 0 end
        g.EEex_Sprite_SetLocalInt = function(o, k, v) o._locals[k] = v end
        g.EEex_Sprite_GetCasterLevelForSpell = function() return 9 end
        g.EEex_Sprite_GetInPortrait = function(i) return i == 0 and pc1 or nil end
        g.EEex_GetUDAux = function(o) o._aux = o._aux or {} return o._aux end
        g.EEex_Sprite_ForAllOfTypeStringInRange = function(sp, pat, range, fn)
            g.EEex_Area_ForAllOfTypeStringInRange(area, sp.m_pos.x, sp.m_pos.y, pat, range, fn, 1, 0)
        end
        g.EEex_BAnd = function(a, b)
            local res, bit = 0, 1
            while a > 0 and b > 0 do
                if a % 2 == 1 and b % 2 == 1 then res = res + bit end
                a, b, bit = math.floor(a / 2), math.floor(b / 2), bit * 2
            end
            return res
        end
        g.EEex_Area_GetVisible = function() return area end
        g.EEex_Area_ForAllOfTypeStringInRange = function(a, x, y, pattern, range, fn, los)
            for _, id in ipairs(a.m_lVertSort._items) do
                local o = objects[id]
                if o and o.m_resref then
                    local dx, dy = o.m_pos.x - x, (o.m_pos.y - y) * 4 / 3
                    if math.sqrt(dx * dx + dy * dy) <= range then fn(o) end
                end
            end
        end
        g.EEex_Action_ExecuteResponseStringOnAIBaseInstantly = function(text, o)
            if text == 'Enemy()' then o.m_typeAI.m_EnemyAlly = 255 end
        end
        g.EEex_Action_QueueResponseStringOnAIBase = function(text, o)
            queued[#queued + 1] = {id = o.m_id, text = text}
        end
        g.EEex_GameObject_ApplyEffect = function(o, fx)
            appliedEffects[#appliedEffects + 1] = {id = o.m_id, res = fx.res}
            return true
        end

        local root = {now = function() return tick end}
        local ch = choiceMod.new(g, {reader = reader, prebuffs = true, contingencies = false, wit = true})
        ch:attach(root)
        local fc = fcAdapterMod.new(g, {enabled = true, choice = ch, reader = reader, getRoot = function() return root end})
        root.firstContact = fc

        -- Step at tick 100: projectile enters LoS, schedules wakes at 103
        fc:fastStep()
        assert(drasus.m_typeAI.m_EnemyAlly == 128) -- still reaction delay before wakeTick
        tick = 103
        fc:fastStep()

        -- All 4 hooked squad members turned hostile & sealed; unhooked shopkeeper stayed neutral!
        assert(drasus.m_typeAI.m_EnemyAlly == 255 and drasus._locals.BGSE_FC == 1)
        assert(rezdan.m_typeAI.m_EnemyAlly == 255 and rezdan._locals.BGSE_FC == 1)
        assert(kysus.m_typeAI.m_EnemyAlly == 255 and kysus._locals.BGSE_FC == 1)
        assert(gentho.m_typeAI.m_EnemyAlly == 255 and gentho._locals.BGSE_FC == 1)
        assert(shop.m_typeAI.m_EnemyAlly == 128 and (shop._locals.BGSE_FC or 0) == 0)

        -- Rezdan and Kysus fired Minor Globe (SPWI406) BEFORE impact!
        local globeUsers = {}
        for _, fx in ipairs(appliedEffects) do
            if fx.res == 'SPWI406' then globeUsers[fx.id] = true end
        end
        assert(globeUsers[11] == true and globeUsers[12] == true)

        -- Drasus queued his real Berserker rage / potion instead of standing passive
        local drasusAct = false
        for _, q in ipairs(queued) do
            if q.id == 10 and (q.text:find('C0BER#00') or q.text:find('POTN35')) then drasusAct = true end
        end
        assert(drasusAct == true)

        local wakesBefore = fc:inspect().counts.wakes
        assert(wakesBefore == 4)

        -- Skirmish lockout: later Fog-of-War volley at tick 250 MUST NOT trigger any new first-contact wake
        tick = 250
        g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime = 250
        local proj2 = {
            m_id = 92, m_projectileType = 250, m_bReachedDestination = 0, m_sourceId = 1, m_explosionRange = 256,
            m_pos = {x = 1220, y = 1866}, m_posDest = {x = 1650, y = 1870},
            m_effectList = ptrList({{m_sourceRes = cstr('SPWI304'), m_casterLevel = 9, m_effectId = 12, m_dWFlags = 0x80000}}),
        }
        objects[92] = proj2
        table.insert(area.m_lVertSortFlight._items, 92)
        fc:fastStep()
        tick = 254
        g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime = 254
        fc:fastStep()
        assert(fc:inspect().counts.wakes == wakesBefore)
        """,
    )


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_firstcontact_adapter_door_box_and_under_list(backend):
    """doors.lua shape (box/blocks) muffles closed-door chorus while non-blocking does not; m_lVertSortUnder catches projectiles."""
    _run_lua(
        backend,
        """
        local choiceMod = require('adapters.eeex.choice')
        local fcAdapterMod = require('adapters.eeex.firstcontact')

        local tick = 100
        local objects = {}
        local function ptrList(items) return {m_nCount = #items, _items = items} end
        local function cstr(s) return {get = function() return s end, m_pchData = {get = function() return s end}} end
        local function makeSprite(id, res, x, y, ea, scripts)
            local sp = {
                m_id = id, m_resref = cstr(res), m_scriptName = cstr(res), m_pos = {x = x, y = y},
                m_typeAI = {m_EnemyAlly = ea, m_Class = 2, m_Race = 1, m_General = 1},
                m_baseStats = {m_generalState = 0, m_hitPoints = 60, m_maxHitPoints = 60},
                m_curAction = {m_actionID = 0}, m_queuedActions = ptrList({}),
                m_timedEffectList = ptrList({}), m_equipedEffectList = ptrList({}),
                m_memorizedSpellsMage = {getReference = function() return ptrList({}) end},
                m_memorizedSpellsPriest = {getReference = function() return ptrList({}) end},
                m_memorizedSpellsInnate = {getReference = function() return ptrList({}) end},
                m_equipment = {m_selectedWeapon = 0, m_selectedWeaponAbility = 0, m_items = {get = function() return nil end}},
                m_lStats = {[1] = 60, [34] = 9, [36] = 17, [38] = 12, [40] = 12},
                _levels = scripts or {}, _locals = {},
                GetQuickButtons = function() return ptrList({}) end,
            }
            objects[id] = sp
            return sp
        end

        local pc1 = makeSprite(1, 'PC1', 100, 500, 2)
        local pc2 = makeSprite(2, 'PC2', 120, 520, 2)
        local pc3 = makeSprite(3, 'PC3', 140, 480, 2)
        local guard = makeSprite(10, 'GUARD1', 620, 500, 128, {[7] = 'dw1melee'})

        -- Closed door at x=350..380 across y=440..560
        local doorsList = {}
        local doorId = 80
        objects[doorId] = {
            m_id = doorId, m_objectType = 5, m_dwFlags = 0, -- closed, unlocked
            m_rClosedBounding = {left = 350, top = 440, right = 380, bottom = 560},
            m_nClosedPolygon = 4, m_nClosedSearch = 4,
            m_ptDest1 = {x = 340, y = 500}, m_ptDest2 = {x = 390, y = 500},
            m_triggerName = cstr(''), m_keyType = cstr(''),
            m_trapActivated = 0, m_lockDifficulty = 0,
        }
        doorsList[1] = doorId

        local underProj = {
            m_id = 95, m_projectileType = 250, m_bReachedDestination = 0, m_sourceId = 1, m_explosionRange = 256,
            m_pos = {x = 350, y = 1000}, m_posDest = {x = 640, y = 1000},
            m_effectList = ptrList({{m_sourceRes = cstr('SPWI304'), m_casterLevel = 9, m_effectId = 12, m_dWFlags = 0x80000}}),
        }

        local area = {
            m_resref = cstr('AR0602'), m_header = {m_areaType = 0},
            m_lVertSort = ptrList({1, 2, 3, 10, doorId}),
            m_lVertSortBack = ptrList({}),
            m_lVertSortFlight = ptrList({}),
            m_lVertSortUnder = ptrList({}),
        }
        for _, sp in pairs(objects) do
            if sp.m_resref then sp.m_pArea = area end
        end

        local fbRec = {kind = 'SPL', resref = 'SPWI304', level = 3, spellType = 1, exclusion = 0, flags = 0, school = 6, secondary = 10, casting = {},
            abilities = {{target = 4, range = 30, speed = 3, projectile = 251, effects = {
                {opcode = 12, target = 2, power = 3, p1 = 0, p2 = 0x80000, dice = 6, sides = 6, timing = 1,
                    resist = 1, save = 2, saveBonus = 0, duration = 0, prob1 = 100, prob2 = 0, special = 0, res = ''}
            }}}}
        local reader = {
            get = function(kind, res) if kind == 'SPL' and res == 'SPWI304' then return fbRec end return nil end,
            idsName = function() return 'HUMAN' end,
            lookup = function(kind, id) if kind == 'PRO' and id == 251 then return {kind = 'PRO', type = 3, radius = 256, areaFlags = 0} end return nil end,
        }

        local g = {}
        g.BGSE_HOOKED = {dw1melee = 'fighter'}
        g.CGameObjectType = {DOOR = 5}
        g.EngineGlobals = {g_pBaldurChitin = {m_pObjectGame = {m_worldTime = {m_gameTime = 100}, m_options = {m_nDifficultyLevel = 4}}}}
        g.EEex_GameObject_Get = function(id) return objects[id] end
        g.EEex_GameObject_IsSprite = function(o) return o ~= nil and o.m_resref ~= nil end
        g.EEex_GameObject_CastUserType = function(o) return o end
        g.EEex_Projectile_Type = {Unknown = 1, CProjectile = 2, CProjectileArea = 8}
        g.EEex_Projectile_GetType = function(o) if o and o.m_id == 95 then return 8 end return 1 end
        g.EEex_CastUD = function(o) return o end
        g.EEex_AIBase_GetScriptLevelResRef = function(o, lvl) return o._levels[lvl] or '' end
        g.EEex_Utility_IterateCPtrList = function(list, fn)
            for _, v in ipairs(list and list._items or {}) do if fn(v) == true then break end end
        end
        g.EEex_Utility_FreeCPtrList = function() end
        g.EEex_Sprite_GetState = function(o) return o.m_baseStats.m_generalState end
        g.EEex_Sprite_GetStat = function(o, st) return (o.m_lStats and o.m_lStats[st]) or 0 end
        g.EEex_Sprite_GetCastTimer = function() return -1 end
        g.EEex_Sprite_GetLocalInt = function(o, k) return o._locals[k] or 0 end
        g.EEex_Sprite_SetLocalInt = function(o, k, v) o._locals[k] = v end
        g.EEex_Sprite_GetCasterLevelForSpell = function() return 9 end
        g.EEex_Sprite_GetInPortrait = function(i) return i == 0 and pc1 or nil end
        g.EEex_GetUDAux = function(o) o._aux = o._aux or {} return o._aux end
        g.EEex_Sprite_ForAllOfTypeStringInRange = function(sp, pat, range, fn)
            g.EEex_Area_ForAllOfTypeStringInRange(area, sp.m_pos.x, sp.m_pos.y, pat, range, fn, 1, 0)
        end
        g.EEex_BAnd = function(a, b)
            local res, bit = 0, 1
            while a > 0 and b > 0 do
                if a % 2 == 1 and b % 2 == 1 then res = res + bit end
                a, b, bit = math.floor(a / 2), math.floor(b / 2), bit * 2
            end
            return res
        end
        g.EEex_Area_GetVisible = function() return area end
        g.EEex_Area_ForAllOfTypeStringInRange = function(a, x, y, pattern, range, fn)
            for _, id in ipairs(a.m_lVertSort._items) do
                local o = objects[id]
                if o and o.m_resref then
                    local dx, dy = o.m_pos.x - x, (o.m_pos.y - y) * 4 / 3
                    if math.sqrt(dx * dx + dy * dy) <= range then fn(o) end
                end
            end
        end
        g.EEex_Action_ExecuteResponseStringOnAIBaseInstantly = function(text, o)
            if text == 'Enemy()' then o.m_typeAI.m_EnemyAlly = 255 end
        end
        g.EEex_Action_QueueResponseStringOnAIBase = function() end
        g.EEex_GameObject_ApplyEffect = function() return true end

        local root = {now = function() return tick end}
        local ch = choiceMod.new(g, {reader = reader, prebuffs = false, contingencies = false, wit = true})
        ch:attach(root)
        local fc = fcAdapterMod.new(g, {enabled = true, choice = ch, reader = reader, getRoot = function() return root end})
        root.firstContact = fc

        -- 1. Blocking closed door muffles 3-caster chorus
        for _, sp in ipairs({pc1, pc2, pc3}) do
            fc:onStarted(sp, {m_actionID = 95, m_string1 = cstr('SPWI304'), m_dest = {x = 620, y = 500}})
        end
        fc:fastStep()
        tick = 104
        g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime = 104
        fc:fastStep()
        assert(guard.m_typeAI.m_EnemyAlly == 128 and fc:inspect().counts.chorusWakes == 0)

        -- 2. Non-blocking door (m_nClosedSearch == 0) does NOT muffle chorus
        objects[doorId].m_nClosedSearch = 0
        tick = 105
        g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime = 105
        fc:fastStep()
        tick = 109
        g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime = 109
        fc:fastStep()
        assert(guard.m_typeAI.m_EnemyAlly == 255 and fc:inspect().counts.chorusWakes == 1)

        -- 3. m_lVertSortUnder catches projectile inside watchUntilTick
        local guard2 = makeSprite(11, 'GUARD2', 640, 1000, 128, {[7] = 'dw1melee'})
        guard2.m_pArea = area
        table.insert(area.m_lVertSort._items, 11)
        objects[95] = underProj
        table.insert(area.m_lVertSortUnder._items, 95)
        fc._onProjectileMutated({originatingSprite = pc1})
        tick = 110
        g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime = 110
        fc:fastStep()
        tick = 113
        g.EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime = 113
        fc:fastStep()
        assert(guard2.m_typeAI.m_EnemyAlly == 255 and fc:inspect().counts.projectileWakes == 1)
        """,
    )
