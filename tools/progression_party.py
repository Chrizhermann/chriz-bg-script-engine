"""Reference parties for the progression ledger: what a realistic party looks like at each chapter cap.

Read-only and deterministic. `read_tables` copies the rule tables the numbers come from out of a game
(XP, THAC0, hit points, Constitution, saves, spell slots, Strength and Dexterity, proficiency and attacks
per round), so a ledger built from another install shows that install's rules. `reference_parties` then
builds one single-classed human per role at each stage's XP cap, with the gear the ledger says is reachable
by then.

The assumptions are stated here once and printed in docs/research/PROGRESSION-01-party-and-world-reality.md:
- Every member is at the chapter's XP cap (modpack 652), single-classed, human, no kit.
- Hit points: the game's own tables. Level 1 gives the table's level-1 row (full hit points in this stack),
  every later level rolls its dice: 'avg' uses the mean roll, 'min' and 'max' the extremes. The CON bonus is
  added at level 1 and at every level that still rolls dice (none after the warrior's 9th level).
- Abilities are typical companion values (ROLES); the difficulty is Insane without doubled damage, which
  changes nothing here but enemy damage.
- Gear: 'typical' takes, per slot, the best item that is more likely than not to be in reach by the stage
  (found or given, chance >= 0.5, counted from the stage a party usually gets there, no store, shared out
  between roles in ROLE order while copies last); 'best' takes anything with any chance from its gate stage,
  stores included. Items of creatures that are not hostile when placed never count (theft or murder). The party loses everything it carries at the
  SoD to SoA transition (EET puts it into K#ImportContainer), so SoA and ToB stages count only SoA and ToB
  sources.
- Proficiency: fighters put 2 pips into their weapon at level 1 and one more at levels 3, 6 and 9 up to the
  class maximum from WEAPPROF; paladins 2; everyone else 1. Paladins get +2 to all saves (class feature).
"""
from collections import defaultdict

if __package__ in (None, ''):
    import progression_regions as regions  # noqa: E402
else:
    from . import progression_regions as regions

CLASSES = ('FIGHTER', 'PALADIN', 'CLERIC', 'DRUID', 'THIEF', 'BARD', 'MAGE', 'SORCERER')

# role: class, abilities (STR, STR percentile, DEX, CON, WIS), fighting mode, uses shields, save and spell
# tables. Abilities are typical companion values (Minsc/Ajantis, Keldorn, Viconia/Anomen, Jaheira/Cernd,
# Imoen/Yoshimo, Garrick/Haer'Dalis, Edwin/Xan, Baeloth), not maxima.
ROLES = {
    'fighter': {'class': 'FIGHTER', 'str': 18, 'pct': 75, 'dex': 17, 'con': 17, 'wis': 10, 'mode': 'melee',
                'shield': True, 'saves': 'SAVEWAR', 'slots': None, 'line': 'front'},
    'paladin': {'class': 'PALADIN', 'str': 17, 'pct': 0, 'dex': 14, 'con': 16, 'wis': 13, 'mode': 'melee',
                'shield': True, 'saves': 'SAVEWAR', 'slots': 'MXSPLPAL', 'line': 'front'},
    'cleric': {'class': 'CLERIC', 'str': 16, 'pct': 0, 'dex': 14, 'con': 16, 'wis': 17, 'mode': 'melee',
               'shield': True, 'saves': 'SAVEPRS', 'slots': 'MXSPLPRS', 'line': 'front'},
    'druid': {'class': 'DRUID', 'str': 13, 'pct': 0, 'dex': 15, 'con': 15, 'wis': 17, 'mode': 'melee',
              'shield': True, 'saves': 'SAVEPRS', 'slots': 'MXSPLDRU', 'line': 'back'},
    'thief': {'class': 'THIEF', 'str': 12, 'pct': 0, 'dex': 18, 'con': 15, 'wis': 10, 'mode': 'ranged',
              'shield': False, 'saves': 'SAVEROG', 'slots': None, 'line': 'back'},
    'bard': {'class': 'BARD', 'str': 12, 'pct': 0, 'dex': 17, 'con': 14, 'wis': 10, 'mode': 'ranged',
             'shield': False, 'saves': 'SAVEROG', 'slots': 'MXSPLBRD', 'line': 'back'},
    'mage': {'class': 'MAGE', 'str': 9, 'pct': 0, 'dex': 16, 'con': 14, 'wis': 10, 'mode': 'ranged',
             'shield': False, 'saves': 'SAVEWIZ', 'slots': 'MXSPLWIZ', 'line': 'back'},
    'sorcerer': {'class': 'SORCERER', 'str': 9, 'pct': 0, 'dex': 16, 'con': 14, 'wis': 10, 'mode': 'ranged',
                 'shield': False, 'saves': 'SAVEWIZ', 'slots': 'MXSPLSRC', 'line': 'back'},
}
WARRIORS = {'FIGHTER', 'PALADIN', 'RANGER'}
PRIEST_SLOTS = {'MXSPLPRS', 'MXSPLDRU'}
SAVE_TABLES = ('SAVEWAR', 'SAVEPRS', 'SAVEROG', 'SAVEWIZ')
SLOT_TABLES = ('MXSPLWIZ', 'MXSPLSRC', 'MXSPLPRS', 'MXSPLDRU', 'MXSPLPAL', 'MXSPLBRD')
SAVE_KEYS = ('death', 'wand', 'poly', 'breath', 'spell')
SAVE_ROWS = {'DEATH': 'death', 'WANDS': 'wand', 'POLY': 'poly', 'BREATH': 'breath', 'SPELL': 'spell'}
# ITM usability bits (offset 0x1E) of the single classes; sorcerers use the mage bit.
USABILITY = {'BARD': 0x40, 'CLERIC': 0x80, 'FIGHTER': 0x800, 'MAGE': 0x40000, 'SORCERER': 0x40000,
             'PALADIN': 0x100000, 'THIEF': 0x400000, 'DRUID': 0x40000000}
HUMAN = 0x08000000
PROTECTION_SLOTS = {'ring': 2, 'cloak': 1, 'amulet': 1, 'helmet': 1, 'boots': 1, 'belt': 1, 'bracers': 1}
LAUNCHER_PROF = {'bow': (104, 105), 'sling': (107,), 'crossbow': (103,)}
AMMO_FOR = {'bow': 'arrow', 'sling': 'bullet', 'crossbow': 'bolt'}


def _rows(text):
    """A 2DA as (columns, [(label, cells)]) in file order; header lines skipped."""
    lines = [line for line in (text or '').splitlines() if line.strip()]
    if len(lines) < 3:
        return [], []
    return lines[2].split(), [(line.split()[0].upper(), line.split()[1:]) for line in lines[3:]]


def _int(value, default=0):
    try:
        return int(value)
    except (TypeError, ValueError):
        return default


def read_tables(game):
    """The rule tables, as plain JSON-able data. Missing tables give empty entries, never errors."""
    def text(name):
        return game.text(name, '2DA') or ''

    tables = {'xp': {}, 'thac0': {}, 'hp': {}, 'conbon': {}, 'saves': {}, 'slots': {}, 'wis': {}, 'str': {},
              'strex': {}, 'dex': {}, 'wspatck': {}, 'wspecial': {}, 'profApr': {}, 'weapprof': {}}
    for label, cells in _rows(text('XPLEVEL'))[1]:
        if label in CLASSES:
            tables['xp'][label] = [_int(c) for c in cells]
    for label, cells in _rows(text('THAC0'))[1]:
        if label in CLASSES:
            tables['thac0'][label] = [_int(c, 20) for c in cells]
    hp_names = {label: cells[0].upper() for label, cells in _rows(text('HPCLASS'))[1] if cells}
    for cls in CLASSES:
        name = hp_names.get(cls)
        if name:
            tables['hp'][cls] = [[_int(c) for c in cells[:3]] for _, cells in _rows(text(name))[1]]
    for label, cells in _rows(text('HPCONBON'))[1]:
        tables['conbon'][label] = [_int(c) for c in cells[:3]]
    for name in SAVE_TABLES:
        tables['saves'][name] = {SAVE_ROWS[label]: [_int(c, 20) for c in cells]
                                 for label, cells in _rows(text(name))[1] if label in SAVE_ROWS}
    for name in SLOT_TABLES:
        tables['slots'][name] = {label: [_int(c) for c in cells] for label, cells in _rows(text(name))[1]}
    tables['wis'] = {label: [_int(c) for c in cells] for label, cells in _rows(text('MXSPLWIS'))[1]}
    tables['str'] = {label: [_int(c) for c in cells[:2]] for label, cells in _rows(text('STRMOD'))[1]}
    tables['strex'] = {label: [_int(c) for c in cells[:2]] for label, cells in _rows(text('STRMODEX'))[1]}
    tables['dex'] = {label: [_int(c) for c in cells[1:3]] for label, cells in _rows(text('DEXMOD'))[1]}
    tables['wspatck'] = {label: [_int(c) for c in cells] for label, cells in _rows(text('WSPATCK'))[1]}
    tables['wspecial'] = {label: [_int(c) for c in cells[:3]] for label, cells in _rows(text('WSPECIAL'))[1]}
    for label, cells in _rows(text('CLSWPBON'))[1]:
        if label in CLASSES:
            tables['profApr'][label] = _int(cells[0]) if cells else 0
    columns, rows = _rows(text('WEAPPROF'))
    for label, cells in rows:
        number = _int(cells[0], -1) if cells else -1
        if number < 89:
            continue
        tables['weapprof'][str(number)] = {cls: _int(cells[columns.index(cls)]) for cls in CLASSES
                                           if cls in columns and columns.index(cls) < len(cells)}
    return tables


def level_for(xp_row, xp):
    """The level an XP total reaches in one XPLEVEL row (1 when the row is missing). The row ends at its first
    entry that does not rise (XPLEVEL closes with -1)."""
    level, last = 1, -1
    for index, needed in enumerate(xp_row):
        if needed <= last and index > 0:
            break
        last = needed
        if xp >= needed:
            level = index + 1
    return level


def levels_at(tables, cap):
    """{class: level} for a single-classed character at the XP cap."""
    return {cls.lower(): level_for(row, cap) for cls, row in tables['xp'].items()}


def _at(row, level, default=0):
    """Entry for a level (1-based) in a per-level list; past the end, the last entry."""
    if not row:
        return default
    return row[min(level, len(row)) - 1]


def hit_points(tables, cls, level, con):
    """{'avg', 'min', 'max'} hit points for a single class at a level with a CON score."""
    rows = tables['hp'].get(cls) or []
    bonus_row = tables['conbon'].get(str(con), [0, 0, 1])
    bonus = bonus_row[1] if cls in WARRIORS else bonus_row[0]
    min_roll = max(1, bonus_row[2] if len(bonus_row) > 2 else 1)
    avg = low = high = 0.0
    for number in range(1, level + 1):
        sides, rolls, modifier = _at(rows, number, [0, 0, 0])
        avg += rolls * (sides + 1) / 2 + modifier
        low += rolls * min(min_roll, sides) + modifier
        high += rolls * sides + modifier
        if number == 1 or rolls > 0:
            avg, low, high = avg + bonus, low + bonus, high + bonus
    return {'avg': int(round(avg)), 'min': int(low), 'max': int(high)}


def apr_value(code):
    """WSPATCK's code to attacks per round: 0 -> 1, 1 -> 2, -1 -> 1.5, -2 -> 2.5."""
    return 1 + code if code >= 0 else 0.5 + abs(code)


def pips_for(cls, level, class_max):
    if cls == 'FIGHTER':
        pips = 2 + sum(1 for step in (3, 6, 9) if level >= step)
    elif cls in WARRIORS:
        pips = 2
    else:
        pips = 1
    return max(1, min(pips, class_max or 1))


def spell_slots(tables, role, level):
    """Spell slots per spell level (list) at a level, priests with their WIS bonus; None for non-casters."""
    name = role['slots']
    if not name:
        return None
    table = tables['slots'].get(name) or {}
    if not table:
        return None
    keys = sorted((_int(k) for k in table if _int(k, -1) >= 0))
    usable = [k for k in keys if k <= level]
    if not usable:
        return []
    slots = list(table[str(usable[-1])])
    if name in PRIEST_SLOTS:
        extra = tables['wis'].get(str(role['wis'])) or []
        for index, add in enumerate(extra[:len(slots)]):
            if slots[index] > 0:
                slots[index] += add
    while slots and slots[-1] == 0:
        slots.pop()
    return slots


# --- gear ---------------------------------------------------------------------------------------------------


def _campaign_ok(stage_id, source_stage):
    """Gear does not survive into SoA (regions.carried_into)."""
    return regions.carried_into(stage_id, source_stage)


NOT_FOUND = ('npc', 'random:npc')


def gear_pool(data, stage_id, usual=False):
    """{item: {'p': chance it is in reach (capped at 1), 'copies': expected copies, 'store': bool, 'stock':
    store copies, -1 unlimited}} up to a stage, from the ledger's sources. With usual, a source counts from the stage a party usually gets there
    (regions.TYPICAL), not from its gate, and hidden joke rewards (regions.HIDDEN_REWARDS) do not count. Items
    of non-hostile creatures ('npc') never count."""
    order = regions.STAGE_ORDER
    limit = order[stage_id]
    pool = defaultdict(lambda: {'p': 0.0, 'copies': 0.0, 'store': False, 'stock': 0})
    for item, gate, kind, _area, _detail, count, chance, typical in data['sources']:
        source_stage = typical if usual else gate
        if kind in NOT_FOUND or source_stage is None or order[source_stage] > limit \
                or not _campaign_ok(stage_id, source_stage) or (usual and item in regions.HIDDEN_REWARDS):
            continue
        row = pool[item]
        if kind == 'store':
            row['store'] = True
            row['stock'] = -1 if count < 0 or row['stock'] < 0 else row['stock'] + count
            continue
        row['p'] = min(1.0, row['p'] + chance)
        row['copies'] += max(count, 1) * chance
    return pool


def usable(record, role):
    flags = record.get('usability', 0)
    if flags & HUMAN or flags & USABILITY[role['class']]:
        return False
    if role['class'] in ('MAGE', 'SORCERER') and record['kind'] in ('armor', 'shield'):
        return record['kind'] == 'armor' and 'robe' in record['name'].lower()
    return True


def _prof_ok(tables, record, role):
    allowed = tables['weapprof'].get(str(record.get('prof', -1)))
    return bool(allowed) and allowed.get(role['class'], 0) > 0


class Picker:
    """Picks the best item per slot for each role in ROLE order and shares the copies out: 'typical' counts the
    expected copies of items more likely than not in reach, 'best' at least one copy of anything with a chance
    plus what stores hold (unlimited stock without limit)."""

    def __init__(self, data, tables, pool, typical):
        self.items, self.tables, self.typical = data['items'], tables, typical
        self.left = {}
        for item, row in pool.items():
            if item not in self.items:
                continue
            if typical:
                if row['p'] >= 0.5:
                    self.left[item] = max(1, int(row['copies'] + 0.5))
            elif row['store'] and row.get('stock', -1) < 0:
                self.left[item] = 10 ** 6
            elif row['p'] > 0 or row['store']:
                found = max(1, int(row['copies'] + 0.999)) if row['p'] > 0 else 0
                self.left[item] = found + max(row.get('stock', 0), 0)

    def pick(self, role, accept, score, take=True):
        best = None
        for item, left in self.left.items():
            record = self.items[item]
            if left <= 0 or not usable(record, role) or not accept(record):
                continue
            value = score(record)
            if best is None or value > best[0] or (value == best[0] and item < best[1]):
                best = (value, item)
        if best is None:
            return None
        if take:
            self.left[best[1]] -= 1
        return best[1]


def _ac_of(record):
    return record.get('acBase', 10) - record.get('acBonus', 0)


def _save_total(record):
    return sum((record.get('saves') or {}).values())


def equip(data, tables, picker, role):
    """The role's gear: weapon (and launcher with ammunition), armour, shield and protection items."""
    items = data['items']
    gear = {}
    if role['mode'] == 'melee':
        gear['weapon'] = picker.pick(role, lambda r: r['kind'] == 'weapon' and _prof_ok(tables, r, role)
                                     and not (role['shield'] and r.get('twoHanded')),
                                     lambda r: (r.get('toHit', 0), r['enchant']))
    else:
        best = None
        for family, profs in LAUNCHER_PROF.items():
            launcher = picker.pick(role, lambda r, f=family, p=profs: r['kind'] == 'launcher'
                                   and r.get('class', '').endswith(f) and r.get('prof') in p
                                   and _prof_ok(tables, r, role),
                                   lambda r: (r.get('toHit', 0), r.get('aprSet', 0) or r.get('aprBonus', 0)),
                                   take=False)
            if launcher is None:
                continue
            ammo = picker.pick(role, lambda r, f=family: r['kind'] == 'ammo' and r.get('class') == AMMO_FOR[f],
                               lambda r: (r.get('toHit', 0), r['enchant']), take=False)
            hit = items[launcher].get('toHit', 0) + (items[ammo].get('toHit', 0) if ammo else 0)
            rate = _ranged_apr(items[launcher])
            candidate = ((hit + 2 * rate, hit), launcher, ammo)
            if best is None or candidate[0] > best[0]:
                best = candidate
        if best is not None:
            gear['launcher'] = picker.pick(role, lambda r, item=best[1]: r is items[item], lambda r: 0)
            if best[2]:
                gear['ammo'] = best[2]
    gear['armor'] = picker.pick(role, lambda r: r['kind'] == 'armor', lambda r: (-_ac_of(r), _save_total(r)))
    base = items[gear['armor']].get('acBase', 10) if gear['armor'] else 10
    if role['shield']:
        gear['shield'] = picker.pick(role, lambda r: r['kind'] == 'shield', lambda r: (r.get('acBonus', 0),))
    for slot, count in PROTECTION_SLOTS.items():
        for number in range(count):
            # Bracers of Defense set a base AC: worth a slot only when better than the armour's.
            def gain(r):
                return r.get('acBonus', 0) + _save_total(r) / 5 + max(0, base - r.get('acBase', 10))
            choice = picker.pick(role, lambda r, s=slot: r['kind'] == 'protection' and r.get('slot') == s
                                 and gain(r) > 0, lambda r: (gain(r),))
            if choice:
                gear[f'{slot}{number + 1}' if count > 1 else slot] = choice
                base = min(base, items[choice].get('acBase', 10))
    return {k: v for k, v in gear.items() if v}


def _ranged_apr(record):
    if record.get('aprSet'):
        return record['aprSet']
    return 1 + record.get('aprBonus', 0)


def fighting_numbers(data, tables, role, level, gear):
    """AC, THAC0, APR and saves of a role at a level with its gear."""
    items = data['items']
    cls = role['class']
    dex_missile, dex_ac = tables['dex'].get(str(role['dex']), [0, 0])
    armour = items[gear['armor']] if gear.get('armor') else {}
    base = min([armour.get('acBase', 10)] + [items[i]['acBase'] for k, i in gear.items()
                                             if k.startswith('bracers') and 'acBase' in items[i]])
    bonus = sum(items[i].get('acBonus', 0) for k, i in gear.items() if k not in ('weapon', 'launcher', 'ammo'))
    ac = base - bonus + dex_ac
    saves = {key: _at(tables['saves'].get(role['saves'], {}).get(key), level, 20) for key in SAVE_KEYS}
    if cls == 'PALADIN':
        saves = {k: v - 2 for k, v in saves.items()}
    for slot, item in gear.items():
        for key, value in (items[item].get('saves') or {}).items():
            saves[key] -= value
    thac0 = _at(tables['thac0'].get(cls), level, 20)
    weapon = items[gear['weapon']] if gear.get('weapon') else None
    launcher = items[gear['launcher']] if gear.get('launcher') else None
    profs = tables['weapprof']
    record = weapon or launcher
    class_max = profs.get(str(record.get('prof', -1)), {}).get(cls, 1) if record else 1
    pips = pips_for(cls, level, class_max)
    hit, _, _ = tables['wspecial'].get(str(pips), [0, 0, 0])
    apr = apr_value(_at(tables['wspatck'].get(str(pips)), level, 0)) if tables['profApr'].get(cls) else 1
    if role['mode'] == 'melee':
        strength = tables['str'].get(str(role['str']), [0, 0])[0]
        if role['str'] == 18 and role['pct']:
            strength += tables['strex'].get(str(role['pct']), [0, 0])[0]
        thac0 -= strength + hit + (weapon.get('toHit', 0) if weapon else 0)
    else:
        ammo = items[gear['ammo']] if gear.get('ammo') else {}
        thac0 -= dex_missile + hit + (launcher.get('toHit', 0) if launcher else 0) + ammo.get('toHit', 0)
        if launcher:
            rate = _ranged_apr(launcher)
            apr = rate if launcher.get('aprSet') else apr + rate - 1
    return {'ac': ac, 'thac0': thac0, 'apr': apr, 'saves': saves, 'pips': pips}


def reference_parties(data):
    """{stage: {role: {'class', 'level', 'line', 'hp', 'ac': {typical, best}, 'thac0': {typical, best},
    'apr', 'saves': {typical, best}, 'slots', 'gear': {typical, best}}}} for every stage of the ledger."""
    tables = data['tables']
    out = {}
    for stage_row in data['stages']:
        stage_id = stage_row['id']
        pickers = {'typical': Picker(data, tables, gear_pool(data, stage_id, usual=True), True),
                   'best': Picker(data, tables, gear_pool(data, stage_id), False)}
        party = {}
        for name, role in ROLES.items():
            level = stage_row['levels'].get(role['class'].lower(), 1)
            row = {'class': role['class'].lower(), 'level': level, 'line': role['line'], 'mode': role['mode'],
                   'hp': hit_points(tables, role['class'], level, role['con']),
                   'slots': spell_slots(tables, role, level), 'gear': {}, 'ac': {}, 'thac0': {}, 'apr': {},
                   'saves': {}}
            for tier, picker in pickers.items():
                gear = equip(data, tables, picker, role)
                numbers = fighting_numbers(data, tables, role, level, gear)
                row['gear'][tier] = gear
                row['ac'][tier] = numbers['ac']
                row['thac0'][tier] = numbers['thac0']
                row['apr'][tier] = numbers['apr']
                row['saves'][tier] = numbers['saves']
            party[name] = row
        out[stage_id] = party
    return out
