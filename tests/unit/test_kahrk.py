"""Exercise the ordered responses in Kahrk's BAF. No engine timing is simulated."""
import re
from pathlib import Path

SOURCE = Path(__file__).resolve().parents[2] / 'bgse/scripts/bgsekahr.baf'
BLOCKS = re.findall(r'^IF\n(.*?)^THEN\n  RESPONSE #100\n(.*?)^END$',
                    SOURCE.read_text(encoding='utf-8'), re.M | re.S)


def response(step=0, *, plan=1, hostile=True, enabled=True, hard=True, hidden=False,
             improved=False, close=False, busy=False, aura=False, missing=()):
    """First matching block. Unknown triggers must fail the test."""
    values = {'Cont': int(plan != 0), 'Plan': plan, 'Step': step}
    predicates = {
        'Allegiance(Myself,ENEMY)': hostile, 'DifficultyGT(NORMAL)': hard,
        'ActionListEmpty()': not busy, 'Range(NearestEnemyOf(Myself),8)': close,
        'StateCheck(Myself,STATE_INVISIBLE)': hidden,
        'StateCheck(Myself,STATE_IMPROVEDINVISIBILITY)': improved,
        'GlobalTimerNotExpired("BGSE_KahrkAura","LOCALS")': aura,
    }

    def check(line):
        if line.startswith('!'):
            return not check(line[1:])
        if line.startswith('EEex_LuaTrigger'):
            assert 'BGSE.gate:on()' in line
            return enabled
        if match := re.fullmatch(r'Global(LT|GT)?\("BGSE_Kahrk(\w+)","LOCALS",(\d+)\)', line):
            test, key, rhs = match.groups()
            lhs, rhs = values[key], int(rhs)
            return {None: lhs == rhs, 'GT': lhs > rhs, 'LT': lhs < rhs}[test]
        if match := re.fullmatch(r'HaveSpellRES\("(\w+)"\)', line):
            return match[1] not in missing
        return predicates[line]

    for triggers, actions in BLOCKS:
        lines = iter(line.strip() for line in triggers.splitlines())
        for line in lines:
            group = re.fullmatch(r'OR\((\d+)\)', line)
            satisfied = any([check(next(lines)) for _ in range(int(group[1]))]) if group else check(line)
            if not satisfied:
                break
        else:
            return actions
    return ''


def test_kahrk_opening_and_handoff():
    for plan in (0, 1, 2):
        assert not response(plan=plan, enabled=False) and not response(plan=plan, hostile=False)
    for hard in (False, True):
        opening = response(plan=0, hard=hard)
        assert '"BGSE_KahrkCont","LOCALS",1' in opening and '"BGSE_KahrkPlan","LOCALS",1' in opening
        assert 'ReallyForceSpellRES("SPWI408",Myself)' in opening
        assert ('%bgse_screen_action%' in opening) == hard
    door = response()
    assert 'SpellRES("SPWI505"' in door and response(1, busy=True, missing={'SPWI505'}) == door
    walk = response(1, hidden=True)
    assert 'RunAwayFromNoLeaveArea' in walk and response(improved=True) == walk
    assert response(2, hidden=True, busy=True, aura=True) == walk
    for step in (2, 3):
        assert 'NoAction()' in response(step, hidden=True, aura=True)
    for step, spell in ((2, 'SPWI212'), (3, 'SPWI613')):
        cast = response(step, hidden=True)
        assert f'SpellRES("{spell}"' in cast
        assert response(step + 1, hidden=True, busy=True, aura=True, missing={spell}) == cast
    assert 'SpellRES("SPWI613"' in response(2, hidden=True, missing={'SPWI212'})
    assert '"BGSE_KahrkPlan","LOCALS",2' in response(4, hidden=True)
    assert 'BGSE_Act' in response(plan=2, close=True)


def test_kahrk_reveal_corner_and_missing_spells():
    abort = response(1)
    assert '"BGSE_KahrkStep","LOCALS",5' in abort and response(missing={'SPWI505'}) == abort
    for step in range(5):
        assert response(step, hidden=True, busy=True, close=True) == abort
        if step >= 2:
            assert response(step, busy=True, aura=True) == abort
    counter = response(5, close=True)
    assert 'SpellRES("SPWI611"' in counter
    assert response(6, busy=True, missing={'SPWI611'}) == counter
    for step in (5, 6):
        assert '"BGSE_KahrkPlan","LOCALS",2' in response(step, close=True, missing={'SPWI611'})
