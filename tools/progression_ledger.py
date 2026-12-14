"""Progression ledger: what the party can really have at each point of the campaign, read from a game.

Read-only. It reads an installed lab game (never Christopher's own) and answers, with resrefs as
evidence, from which chapter each scroll, potion, wand, magic weapon, armour and protection item can
first be had, where, and how many: stores (with their stock), containers and piles in areas, the items
of creatures placed, spawned or created by scripts (dropped on death unless undroppable), rewards given
by dialogs and scripts, the game's random treasure rows and Item Randomiser's pools. Chapter conditions
in the block or dialog state that gives an item count. The story order of areas comes from
`progression_regions.py`; everything else from the game files.

    python -I tools/progression_ledger.py build <game_root> [--out FILE] [--label NAME]
    python -I tools/progression_ledger.py query --chapter 3 [--data FILE] [--json]
    python -I tools/progression_ledger.py query --area BG1900 [--data FILE] [--json]
    python -I tools/progression_ledger.py spell "Breach" ["True Seeing" ...] [--data FILE]
    python -I tools/progression_ledger.py party --chapter 5 [--data FILE] [--json]

`build` writes the JSON reference data (default docs/research/data/progression-ledger.json); the other
commands only read that file. See docs/research/PROGRESSION-01-party-and-world-reality.md.
"""
import argparse
import datetime
import gzip
import json
import re
import struct
import sys
from collections import defaultdict
from pathlib import Path

if __package__ in (None, ''):
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import ie_resources as ie  # noqa: E402
    import progression_party as party  # noqa: E402
    import progression_regions as regions  # noqa: E402
else:
    from . import ie_resources as ie
    from . import progression_party as party
    from . import progression_regions as regions

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_DATA = ROOT / 'docs' / 'research' / 'data' / 'progression-ledger.json.gz'
SCHEMA = 'bgse-progression-ledger-v1'

# --- small helpers --------------------------------------------------------------------------------


def _resref(raw):
    value = raw.split(b'\0')[0].rstrip(b' ').decode('latin-1').upper()
    return '' if value == 'NONE' else value


def _u16(data, at):
    return struct.unpack_from('<H', data, at)[0]


def _u32(data, at):
    return struct.unpack_from('<I', data, at)[0]


class Tlk:
    """The game's English dialog.tlk (UTF-8 in the Enhanced Editions); '' for an unknown reference."""

    def __init__(self, root):
        path = ie._resolve(root, 'lang/en_us/dialog.tlk') or ie._resolve(root, 'dialog.tlk')
        self.data = path.read_bytes() if path is not None and path.is_file() else b''
        ok = len(self.data) >= 0x12 and self.data[:4] == b'TLK '
        self.count, self.start = struct.unpack_from('<II', self.data, 0x0A) if ok else (0, 0)

    def text(self, ref):
        if not 0 <= ref < self.count:
            return ''
        at = 0x12 + 26 * ref
        if at + 26 > len(self.data):
            return ''
        offset, length = struct.unpack_from('<II', self.data, at + 18)
        raw = self.data[self.start + offset:self.start + offset + length]
        try:
            return raw.decode('utf-8')
        except UnicodeDecodeError:
            return raw.decode('latin-1')


def ids_names(game, name):
    """An IDS file as {number: symbol without its parameter list}."""
    out = {}
    for line in (game.text(name, 'IDS') or '').splitlines():
        parts = line.split(None, 1)
        if len(parts) < 2:
            continue
        try:
            number = int(parts[0], 0)
        except ValueError:
            continue
        out.setdefault(number, parts[1].split('(')[0].strip())
    return out


def table_2da(text):
    """A 2DA as (columns, {ROW: [cells]}); the default value and header lines are skipped."""
    lines = [line for line in (text or '').splitlines() if line.strip()]
    if len(lines) < 3:
        return [], {}
    columns = lines[2].split()
    rows = {}
    for line in lines[3:]:
        parts = line.split()
        if parts:
            rows.setdefault(parts[0].upper(), parts[1:])
    return columns, rows


# --- resource readers -------------------------------------------------------------------------------

# Item types (ITEMCAT.IDS) the ledger keeps, by kind.
WEAPONS = {16: 'dagger', 17: 'mace', 19: 'small sword', 20: 'large sword', 21: 'hammer', 22: 'morning star',
           23: 'flail', 24: 'dart', 25: 'axe', 26: 'quarterstaff', 28: 'fist', 29: 'spear', 30: 'halberd',
           44: 'club', 57: 'greatsword', 69: 'bastard sword', 15: 'bow', 18: 'sling', 27: 'crossbow'}
LAUNCHERS = {15, 18, 27}
AMMO = {5: 'arrow', 14: 'bullet', 31: 'bolt'}
ARMOR = {2}  # the Enhanced Editions file every body armour and mage robe as type 2
SHIELDS = {12, 41, 47, 49, 53}
WORN = {1: 'amulet', 3: 'belt', 4: 'boots', 6: 'bracers', 7: 'helmet', 10: 'ring', 32: 'cloak'}
POTION, SCROLL, WAND = 9, 11, 35
DROPPABLE = 0x4  # ITM header flag: without it a creature keeps the item when it dies
SAVE_OPCODES = {33: 'death', 34: 'wand', 35: 'poly', 36: 'breath', 37: 'spell'}


def _to_hit(abilities):
    """The best ability THAC0 bonus; markers such as 32767 (area ammunition that always lands) count as 0."""
    return max([a['thac0'] for a in abilities if -20 <= a['thac0'] <= 20] or [0])


def item_record(game, tlk, resref, spell_cache):
    """The ledger's view of an ITM: kind, name, enchantment, best to-hit, armour class, saves, spells."""
    data = game.get(resref, 'ITM')
    if not data:
        return None
    try:
        parsed = ie.parse_itm(data, resref)
    except ie.FormatError:
        return None
    kind_number = parsed['itemType']
    name = tlk.text(parsed['identifiedName']) or tlk.text(parsed['name']) or resref
    record = {'name': name.strip(), 'type': kind_number, 'price': _u32(data, 0x34),
              'enchant': parsed['enchantment'], 'usability': parsed['usability'], 'prof': parsed['proficiency'],
              'droppable': bool(parsed['flags'] & DROPPABLE)}
    if kind_number == SCROLL:
        spells = []
        for ability in parsed['abilities']:
            for effect in ability['effects']:
                if effect['opcode'] in (146, 147, 148) and effect['res']:
                    spells.append(effect['res'])
        record['kind'] = 'scroll'
        record['spells'] = [s for s in dict.fromkeys(spells)]
        for spell in record['spells']:
            if spell not in spell_cache:
                spell_cache[spell] = spell_record(game, tlk, spell)
        learnt = [s for s in record['spells'] if spell_cache.get(s)]
        if learnt:
            first = spell_cache[learnt[0]]
            record['spell'] = learnt[0]
            record['spellName'] = first['name']
            record['spellLevel'] = first['level']
            record['spellClass'] = first['class']
    elif kind_number == POTION:
        record['kind'] = 'potion'
    elif kind_number == WAND:
        record['kind'] = 'wand'
        record['charges'] = max([a['charges'] for a in parsed['abilities']] or [0])
    elif kind_number in WEAPONS:
        launcher = kind_number in LAUNCHERS
        record['kind'] = 'launcher' if launcher else 'weapon'
        record['class'] = WEAPONS[kind_number]
        wanted = (4,) if launcher else (1,)
        used = [a for a in parsed['abilities'] if a['attackType'] in wanted] or             [a for a in parsed['abilities'] if a['attackType'] == 2]
        record['toHit'] = _to_hit(used)
        record['twoHanded'] = bool(parsed['flags'] & 0x2)
        for effect in parsed['equipping']:
            if effect['opcode'] == 1 and effect['p2'] == 0:
                record['aprBonus'] = record.get('aprBonus', 0) + effect['p1']
            elif effect['opcode'] == 1 and effect['p2'] == 1:
                record['aprSet'] = effect['p1']
    elif kind_number in AMMO:
        record['kind'] = 'ammo'
        record['class'] = AMMO[kind_number]
        record['toHit'] = _to_hit(parsed['abilities'])
    else:
        ac_base, ac_bonus, saves = None, 0, {}
        for effect in parsed['equipping']:
            if effect['opcode'] == 0 and effect['p2'] == 16:
                ac_base = effect['p1'] if ac_base is None else min(ac_base, effect['p1'])
            elif effect['opcode'] == 0 and effect['p2'] == 0:
                ac_bonus += effect['p1']
            elif effect['opcode'] in SAVE_OPCODES:
                saves[SAVE_OPCODES[effect['opcode']]] = saves.get(SAVE_OPCODES[effect['opcode']], 0) + effect['p1']
            elif effect['opcode'] == 325:
                for key in SAVE_OPCODES.values():
                    saves[key] = saves.get(key, 0) + effect['p1']
        if kind_number in ARMOR:
            record['kind'] = 'armor'
        elif kind_number in SHIELDS:
            record['kind'] = 'shield'
        elif kind_number in WORN and (ac_base is not None or ac_bonus or saves):
            record['kind'] = 'protection'
            record['slot'] = WORN[kind_number]
        else:
            return None
        if ac_base is not None:
            record['acBase'] = ac_base
        if ac_bonus:
            record['acBonus'] = ac_bonus
        if saves:
            record['saves'] = saves
    return record


def spell_record(game, tlk, resref):
    """Name, level and class ('wizard', 'priest', 'innate') of a SPL, or None."""
    data = game.get(resref, 'SPL')
    if not data or len(data) < 0x38 or data[:8] != b'SPL V1  ':
        return None
    kind = {1: 'wizard', 2: 'priest', 4: 'innate'}.get(_u16(data, 0x1C), 'other')
    return {'name': tlk.text(_u32(data, 0x08)).strip() or resref, 'level': _u32(data, 0x34), 'class': kind}


def read_area(data):
    """The parts of an ARE V1.0 the ledger needs: actors, travel destinations, containers with items, spawn
    creatures and the area script. Damaged tables are skipped, not raised."""
    out = {'actors': [], 'travel': [], 'containers': [], 'spawns': [], 'script': '', 'regionScripts': []}
    if len(data) < 0xD4 or data[:8] != b'AREAV1.0':
        return None
    out['script'] = _resref(data[0x94:0x9C])
    actor_at, actor_count = struct.unpack_from('<IH', data, 0x54)
    if actor_at + 0x110 * actor_count <= len(data):
        for number in range(actor_count):
            at = actor_at + 0x110 * number
            embedded_at, embedded_size = struct.unpack_from('<II', data, at + 0x88)
            embedded = b''
            if embedded_at and embedded_size and embedded_at + embedded_size <= len(data):
                embedded = data[embedded_at:embedded_at + embedded_size]
            out['actors'].append({
                'cre': _resref(data[at + 0x80:at + 0x88]), 'dialog': _resref(data[at + 0x48:at + 0x50]),
                'scripts': [_resref(data[at + o:at + o + 8]) for o in (0x50, 0x58, 0x60, 0x68, 0x70)],
                'embedded': embedded if embedded[:8] == b'CRE V1.0' else b''})
    region_count, region_at = struct.unpack_from('<HI', data, 0x5A)
    if region_at + 0xC4 * region_count <= len(data):
        for number in range(region_count):
            at = region_at + 0xC4 * number
            kind = _u16(data, at + 0x20)
            destination = _resref(data[at + 0x38:at + 0x40])
            # A deactivated travel region (flag 0x100) is a way the story opens later: it still links.
            if kind == 2 and destination:
                out['travel'].append(destination)
            script = _resref(data[at + 0x7C:at + 0x84])
            if script:
                out['regionScripts'].append(script)
    spawn_at, spawn_count = struct.unpack_from('<II', data, 0x60)
    if spawn_at + 0xC8 * spawn_count <= len(data):
        for number in range(spawn_count):
            at = spawn_at + 0xC8 * number
            count = min(_u16(data, at + 0x74), 10)
            out['spawns'].extend(r for r in (_resref(data[at + 0x24 + 8 * i:at + 0x2C + 8 * i])
                                             for i in range(count)) if r)
    cont_at, cont_count = struct.unpack_from('<IH', data, 0x70)
    item_count, item_at = struct.unpack_from('<HI', data, 0x76)
    if cont_at + 0xC0 * cont_count <= len(data) and item_at + 0x14 * item_count <= len(data):
        for number in range(cont_count):
            at = cont_at + 0xC0 * number
            first, count = struct.unpack_from('<II', data, at + 0x40)
            items = []
            for index in range(first, min(first + count, item_count)):
                it = item_at + 0x14 * index
                items.append((_resref(data[it:it + 8]), max(1, _u16(data, it + 0x0A)), _u32(data, it + 0x10)))
            out['containers'].append({'name': data[at:at + 32].split(b'\0')[0].decode('latin-1'),
                                      'type': _u16(data, at + 0x24), 'items': items})
    return out


def read_cre(data):
    """Dialog, scripts and items (resref, count, droppable) of a CRE V1.0, or None."""
    if len(data) < 0x2D4 or data[:8] != b'CRE V1.0':
        return None
    items_at, items_count = struct.unpack_from('<II', data, 0x2BC)
    items = []
    if items_at + 0x14 * items_count <= len(data):
        for number in range(items_count):
            at = items_at + 0x14 * number
            resref = _resref(data[at:at + 8])
            flags = _u32(data, at + 0x10)
            if resref:
                items.append((resref, max(1, _u16(data, at + 0x0A)), not flags & 0x8))
    return {'dialog': _resref(data[0x2CC:0x2D4]), 'ea': data[0x270],
            'scripts': [_resref(data[o:o + 8]) for o in range(0x248, 0x270, 8)], 'items': items}


def read_store(data):
    """Type, name and the items for sale (resref, stock, infinite) of a STO V1.0, or None."""
    if len(data) < 0x9C or data[:8] != b'STORV1.0':
        return None
    sale_at, sale_count = struct.unpack_from('<II', data, 0x34)
    items = []
    if sale_at + 0x1C * sale_count <= len(data):
        for number in range(sale_count):
            at = sale_at + 0x1C * number
            items.append((_resref(data[at:at + 8]), _u32(data, at + 0x14), bool(_u32(data, at + 0x18))))
    return {'type': _u32(data, 0x08), 'name': _u32(data, 0x0C), 'markup': _u32(data, 0x14), 'items': items}


def dialog_actions(data):
    """[(action text, [trigger texts on the way: state trigger, transition trigger])] of a DLG V1.0."""
    if len(data) < 0x30 or data[:8] != b'DLG V1.0':
        return []
    (states, states_at, trans, trans_at, strig_at, strig_count, ttrig_at, ttrig_count, act_at,
     act_count) = struct.unpack_from('<IIIIIIIIII', data, 0x08)

    def entry(table, count, index):
        if index < 0 or index >= count or table + 8 * (index + 1) > len(data):
            return ''
        offset, length = struct.unpack_from('<II', data, table + 8 * index)
        return data[offset:offset + length].decode('latin-1', 'replace')

    out = []
    if states_at + 16 * states > len(data) or trans_at + 32 * trans > len(data):
        return out
    for state in range(states):
        _, first, count, trigger = struct.unpack_from('<IIIi', data, states_at + 16 * state)
        state_trigger = entry(strig_at, strig_count, trigger)
        for index in range(first, min(first + count, trans)):
            flags, _, _, t_trigger, action = struct.unpack_from('<IIIiI', data, trans_at + 32 * index)
            if not flags & 0x4:
                continue
            text = entry(act_at, act_count, action)
            if text:
                out.append((text, [state_trigger, entry(ttrig_at, ttrig_count, t_trigger) if flags & 0x2 else '']))
    return out


BCS_BLOCK = re.compile(rb'CR\n(.*?)CR\n', re.S)
BCS_TRIGGER = re.compile(rb'TR\n(\d+) (-?\d+) (\d+) (-?\d+) (-?\d+) "([^"]*)" "([^"]*)" OB')
BCS_ACTION = re.compile(rb'AC\n(\d+)OB\n(.*?)(?=AC\n|RE\n)', re.S)
QUOTED = re.compile(rb'"([^"]*)"')


def bcs_blocks(data):
    """[(triggers [(id, int1, negated, string1)], actions [(id, [string1, string2])])] of a compiled script.
    A compiled action carries three objects, each with its own quoted name, before its two string parameters:
    only those last two are the action's strings (SetGlobal's area and name come joined, "GLOBALchapter")."""
    out = []
    for block in BCS_BLOCK.finditer(data):
        body = block.group(1)
        cond, _, response = body.partition(b'CO\nRS\n')
        triggers = [(int(m.group(1)), int(m.group(2)), int(m.group(3)) & 1, m.group(6).decode('latin-1'))
                    for m in BCS_TRIGGER.finditer(cond)]
        actions = [(int(m.group(1)), [q.decode('latin-1') for q in QUOTED.findall(m.group(2))[-2:]])
                   for m in BCS_ACTION.finditer(response)]
        out.append((triggers, actions))
    return out


CHAPTER_TEXT = re.compile(r'(!?)\s*Global(GT|LT)?\(\s*"chapter"\s*,\s*"GLOBAL"\s*,\s*(-?\d+)\s*\)', re.I)


def chapter_window(conditions):
    """(lowest, highest) CHAPTER a list of (operator, value, negated) conditions allows; None for no bound.
    operator is '', 'GT' or 'LT'. A plain negated equality gives no bound."""
    low, high = None, None
    for operator, value, negated in conditions:
        if operator == '' and not negated:
            lo, hi = value, value
        elif operator == 'GT':
            lo, hi = (None, value) if negated else (value + 1, None)
        elif operator == 'LT':
            lo, hi = (value, None) if negated else (None, value - 1)
        else:
            continue
        if lo is not None:
            low = lo if low is None else max(low, lo)
        if hi is not None:
            high = hi if high is None else min(high, hi)
    return low, high


def text_window(texts):
    """The chapter window of dialog trigger texts; a text with OR() is not read (its terms are optional)."""
    conditions = []
    for text in texts:
        if not text or re.search(r'\bOR\s*\(', text, re.I):
            continue
        for match in CHAPTER_TEXT.finditer(text):
            conditions.append(((match.group(2) or '').upper(), int(match.group(3)), match.group(1) == '!'))
    return chapter_window(conditions)


# --- the game model -----------------------------------------------------------------------------------


class World:
    """Everything the ledger reads from one game, loaded once."""

    def __init__(self, root):
        self.root = Path(root)
        self.game = ie.Game(root)
        self.tlk = Tlk(root)
        self.problems = self.game.problems
        self.actions = ids_names(self.game, 'ACTION')
        self.triggers = ids_names(self.game, 'TRIGGER')
        self.areas = {}
        for name in self.game.names('ARE'):
            parsed = read_area(self.game.get(name, 'ARE') or b'')
            if parsed is not None:
                self.areas[name] = parsed
        self._cre = {}

    def cre(self, resref):
        if resref not in self._cre:
            self._cre[resref] = read_cre(self.game.get(resref, 'CRE') or b'')
        return self._cre[resref]

    def action_ids(self, *names):
        wanted = {n.upper() for n in names}
        return {number for number, name in self.actions.items() if name.upper() in wanted}

    def trigger_ids(self, *names):
        wanted = {n.upper() for n in names}
        return {number for number, name in self.triggers.items() if name.upper() in wanted}


def block_window(world, triggers):
    """The chapter window of a compiled block's triggers ((None, None) when an OR() makes them optional)."""
    if any(t[0] in world.trigger_ids('OR') for t in triggers):
        return None, None
    plain, gt, lt = world.trigger_ids('Global'), world.trigger_ids('GlobalGT'), world.trigger_ids('GlobalLT')
    conditions = []
    for number, value, negated, string in triggers:
        if string.upper() != 'GLOBALCHAPTER':
            continue
        op = '' if number in plain else 'GT' if number in gt else 'LT' if number in lt else None
        if op is not None:
            conditions.append((op, value, bool(negated)))
    return chapter_window(conditions)


QUOTED_TEXT = re.compile(r'"([^"]{1,8})"')


CALL_TEXT = re.compile(r'(StartCutScene|ChangeAIScript)\s*\(\s*"([^"]{1,8})"', re.I)


def script_calls(world, own):
    """Gives cutscenes and scripts that are started from an area's script or dialog (StartCutScene,
    ChangeAIScript) that area as their owner too, until nothing changes."""
    calls = world.action_ids('StartCutScene', 'ChangeAIScript')
    edges = []
    for name in world.game.names('BCS'):
        for _, actions in bcs_blocks(world.game.get(name, 'BCS') or b''):
            for number, strings in actions:
                if number in calls and strings:
                    edges.append((own['scripts'], name, strings[0].upper()))
    for name in world.game.names('DLG'):
        for text, _ in dialog_actions(world.game.get(name, 'DLG') or b''):
            for match in CALL_TEXT.finditer(text):
                edges.append((own['dialogs'], name, match.group(2).upper()))
    for _ in range(4):
        changed = False
        for table, caller, callee in edges:
            for area in list(table.get(caller, ())):
                if area not in own['scripts'][callee]:
                    own['scripts'][callee].add(area)
                    changed = True
        if not changed:
            break


def script_links(world, own):
    """Areas that scripts and dialogs move the party to: ({owner area: [(target, window)]}, [(target, window)]
    for scripts and dialogs with no known area, such as the global scripts and joinable NPCs' dialogs)."""
    script_calls(world, own)
    links, orphans = defaultdict(list), []

    def note(owner_areas, target, window):
        if target not in world.areas:
            return
        if owner_areas:
            for area in owner_areas:
                if area != target:
                    links[area].append((target, window))
        else:
            orphans.append((target, window))

    for name in world.game.names('BCS'):
        data = world.game.get(name, 'BCS') or b''
        if not re.search(rb'"(AR|BG|BD|OH|RR|C0)[0-9A-Z#]{2,6}"', data, re.I):
            continue
        places = own['scripts'].get(name)
        for triggers, actions in bcs_blocks(data):
            window = None
            for _, strings in actions:
                for text in strings:
                    if text.upper() in world.areas:
                        window = window or block_window(world, triggers)
                        note(places, text.upper(), window)
    for name in world.game.names('DLG'):
        places = own['dialogs'].get(name)
        for text, triggers in dialog_actions(world.game.get(name, 'DLG') or b''):
            for match in QUOTED_TEXT.finditer(text):
                if match.group(1).upper() in world.areas:
                    note(places, match.group(1).upper(), text_window(triggers))
    return links, orphans


def _raise(stage_id, window):
    """A stage raised to a window's lowest chapter in the same campaign, or None when the window closes first."""
    return stage_of({'x': (stage_id, '')}, 'x', window) if window else stage_id


def _chapter_stage(window):
    """The first stage of a window's lowest chapter, for links with no owner area."""
    low = window[0] if window else None
    return regions.parse_stage(low) if low is not None else None


def area_stages(world, usual=False, links=None, orphans=()):
    """{area: (stage id, how)}: curated world-map gates (regions.REGIONS) are fixed; every other area takes
    the earliest stage of an area whose travel region, script or dialog leads into it (raised by the
    chapter condition of the script block or dialog). A script with no known area stages its target only
    through its chapter condition. With usual, the side areas of regions.TYPICAL are fixed at the stage a
    party usually goes there instead."""
    order = regions.STAGE_ORDER
    links = links or {}
    stages = {}
    fixed = dict(regions.REGIONS)
    if usual:
        fixed.update(regions.TYPICAL)
    for area, (stage_id, _) in fixed.items():
        if area in world.areas:
            stages[area] = (stage_id, 'curated')
    for area in world.areas:
        row = regions.prefix_region(area) if area not in stages else None
        if row:
            stages[area] = ((row[2] or row[1]) if usual else row[1], 'curated by prefix ' + row[0])

    def offer(target, stage_id, how):
        if stage_id is None or target not in world.areas or stages.get(target, (None, ''))[1] == 'curated':
            return False
        current = stages.get(target)
        if current is None or order[stage_id] < order[current[0]]:
            stages[target] = (stage_id, how)
            return True
        return False

    for target, window in orphans:
        offer(target, _chapter_stage(window), 'script chapter')
    queue = sorted(stages, key=lambda a: order[stages[a][0]])
    while queue:
        area = queue.pop(0)
        stage_id = stages[area][0]
        edges = [(t, None, f'via {area}') for t in world.areas[area]['travel']]
        edges += [(t, w, f'script in {area}') for t, w in links.get(area, ())]
        for target, window, how in edges:
            if offer(target, _raise(stage_id, window), how):
                queue.append(target)
                queue.sort(key=lambda a: order[stages[a][0]])
    return stages


def chapter_changes(world):
    """Every IncrementChapter / SetGlobal("Chapter") in scripts and dialogs: the evidence for the stages."""
    out = []
    increment = world.action_ids('IncrementChapter')
    setters = world.action_ids('SetGlobal')
    for name in world.game.names('BCS'):
        data = world.game.get(name, 'BCS') or b''
        if b'hapter' not in data.lower() and b'HAPTER' not in data and not any(
                f'AC\n{i}OB'.encode() in data for i in increment):
            continue
        for _, actions in bcs_blocks(data):
            for number, strings in actions:
                if number in increment:
                    out.append({'resource': f'{name}.BCS', 'change': 'IncrementChapter',
                                'text': strings[0] if strings else ''})
                elif number in setters and strings and strings[0].upper() == 'GLOBALCHAPTER':
                    out.append({'resource': f'{name}.BCS', 'change': 'SetGlobal Chapter', 'text': ''})
    unique = []
    for row in out:
        if row not in unique:
            unique.append(row)
    return unique


# --- sources ------------------------------------------------------------------------------------------


class Ledger:
    """Collects item sources: (item, kind, area, detail, count, chance, chapter window)."""

    def __init__(self, world, stages):
        self.world = world
        self.stages = stages
        self.sources = []
        self.random_rows = self._random_rows()

    def _random_rows(self):
        """RNDTRES.2DA rows: {placeholder resref: [entries]} ('*' left out)."""
        rows = {}
        text = self.world.game.text('RNDTRES', '2DA') or ''
        for line in text.splitlines()[3:]:
            parts = line.split()
            if len(parts) >= 2:
                rows[parts[0].upper()] = [p for p in parts[1:] if p != '*']
        return rows

    def add(self, item, kind, area, detail, count=1, chance=1.0, window=(None, None)):
        item = item.upper()
        if not item:
            return
        if item in self.random_rows:
            entries = self.random_rows[item]
            for entry in dict.fromkeys(entries):
                resref, _, times = entry.partition('*')
                if resref.upper() in ('DW#BLANK', ''):
                    continue
                share = entries.count(entry) / len(entries)
                amount = int(times) if times.isdigit() else 1
                self.sources.append((resref.upper(), 'random:' + kind, area, f'{detail} via {item}', count * amount,
                                     round(chance * share, 4), window))
            return
        self.sources.append((item, kind, area, detail, count, round(chance, 4), window))

    # stores ---------------------------------------------------------------------------------------------

    def stores(self, owners):
        """Store stock; a store's area is its dialog owner's area."""
        for store, places in owners['stores'].items():
            parsed = read_store(self.world.game.get(store, 'STO') or b'')
            if parsed is None:
                continue
            for area, window in places:
                for resref, stock, infinite in parsed['items']:
                    self.add(resref, 'store', area, store, -1 if infinite else stock, 1.0, window)

    # areas ----------------------------------------------------------------------------------------------

    def containers(self):
        for area, parsed in self.world.areas.items():
            for container in parsed['containers']:
                for resref, count, flags in container['items']:
                    self.add(resref, 'container', area, container['name'] or 'container', count)

    def creature_items(self, cre_bytes, resref, kind, area, window=(None, None)):
        """A creature's droppable items. A creature that is not hostile when placed (EA below EVILCUTOFF, 200)
        counts as 'npc': its items need theft, murder or a quest that turns it, so they never count as found."""
        parsed = read_cre(cre_bytes) if cre_bytes else self.world.cre(resref)
        if not parsed:
            return
        if parsed['ea'] < 200:
            kind = 'npc'
        for item, count, droppable in parsed['items']:
            if droppable:
                self.add(item, kind, area, resref, count, 1.0, window)

    def placed(self):
        for area, parsed in self.world.areas.items():
            for actor in parsed['actors']:
                self.creature_items(actor['embedded'], actor['cre'], 'creature', area)
            for spawn in dict.fromkeys(parsed['spawns']):
                self.creature_items(b'', spawn, 'spawn', area)


def owners(world):
    """Who owns each dialog and script, and where: {'dialogs': {DLG: [area]}, 'scripts': {BCS: [area]},
    'stores': {STO: [(area, window)]}}. Stores and windows are filled by script_sources/dialog_sources."""
    dialogs, scripts = defaultdict(set), defaultdict(set)
    for area, parsed in world.areas.items():
        if parsed['script']:
            scripts[parsed['script']].add(area)
        for script in parsed['regionScripts']:
            scripts[script].add(area)
        for actor in parsed['actors']:
            cre = read_cre(actor['embedded']) if actor['embedded'] else world.cre(actor['cre'])
            dialog = actor['dialog'] or (cre['dialog'] if cre else '')
            if dialog:
                dialogs[dialog].add(area)
            for script in actor['scripts'] + (cre['scripts'] if cre else []):
                if script:
                    scripts[script].add(area)
        for spawn in parsed['spawns']:
            cre = world.cre(spawn)
            if cre:
                if cre['dialog']:
                    dialogs[cre['dialog']].add(area)
                for script in cre['scripts']:
                    if script:
                        scripts[script].add(area)
    return {'dialogs': dialogs, 'scripts': scripts, 'stores': defaultdict(list)}


def randomiser_script(name, pools):
    """Item Randomiser's location scripts FL<tier>T<n>: each block creates one pool item when FLTIER<tier>
    rolled location n for it. randomiser_sources already counts these with their chance, so they are not
    certain script gifts."""
    match = re.fullmatch(r'FL(\w+?)T(\d+)', name.upper())
    return bool(match) and match.group(1).lower() in pools


def script_sources(ledger, own, pools=None):
    """Creatures created, items given and stores opened by compiled scripts, with each block's chapter
    window; created creatures also own their dialogs and scripts in that area (one pass deep). Item
    Randomiser's location scripts are left to randomiser_sources."""
    world = ledger.world
    create = world.action_ids('CreateCreature', 'CreateCreatureImpassable', 'CreateCreatureObject',
                              'CreateCreatureOffScreen', 'CreateCreatureDoor', 'CreateCreatureObjectDoor',
                              'CreateCreatureObjectOffScreen', 'CreateCreatureAtLocation',
                              'CreateCreatureImpassableAllowOverlap', 'CreateCreatureObjectCopy',
                              'CreateCreatureEffect', 'CreateCreatureObjectEffect')
    give = world.action_ids('GiveItemCreate', 'CreateItem', 'CreateItemNumGlobal', 'CreateItemGlobal')
    store = world.action_ids('StartStore')
    created = []
    for name in world.game.names('BCS'):
        if pools and randomiser_script(name, pools):
            continue
        places = own['scripts'].get(name)
        data = world.game.get(name, 'BCS') or b''
        for triggers, actions in bcs_blocks(data):
            relevant = [a for a in actions if a[0] in create or a[0] in give or a[0] in store]
            if not relevant:
                continue
            window = block_window(world, triggers)
            for number, strings in relevant:
                if not strings:
                    continue
                target = strings[0].upper()
                for area in sorted(places or [None]):
                    if number in create:
                        created.append((target, area, window, f'{name}.BCS'))
                    elif number in give:
                        ledger.add(target, 'script', area, f'{name}.BCS', 1, 1.0, window)
                    else:
                        own['stores'][target].append((area, window))
    return created


def dialog_sources(ledger, own):
    """Items given, creatures created and stores opened by dialogs; each with the chapter window of the
    state and transition triggers on the way."""
    world = ledger.world
    pattern = re.compile(r'(GiveItemCreate|CreateItem|StartStore|CreateCreature\w*)\s*\(\s*"([^"]+)"', re.I)
    created = []
    for name in world.game.names('DLG'):
        places = own['dialogs'].get(name)
        for text, triggers in dialog_actions(world.game.get(name, 'DLG') or b''):
            for match in pattern.finditer(text):
                verb, target = match.group(1).lower(), match.group(2).upper()
                window = text_window(triggers)
                for area in sorted(places or [None]):
                    if verb.startswith('createcreature'):
                        created.append((target, area, window, f'{name}.DLG'))
                    elif verb == 'startstore':
                        own['stores'][target].append((area, window))
                    else:
                        ledger.add(target, 'dialog', area, f'{name}.DLG', 1, 1.0, window)
    return created


def created_sources(ledger, own, created):
    """Items of creatures that scripts and dialogs create; the creature also brings its dialog."""
    for resref, area, window, origin in created:
        cre = ledger.world.cre(resref)
        if not cre:
            continue
        ledger.creature_items(b'', resref, 'created', area, window)
        if area and cre['dialog']:
            own['dialogs'][cre['dialog']].add(area)


# --- Item Randomiser ------------------------------------------------------------------------------------


def _eet_names(path):
    """fl#bg1pal's EET renames: {'cre': {old: new}, 'itm': {...}, 'dlg': {...}} (lower case)."""
    out = defaultdict(dict)
    if path is None or not path.is_file():
        return out
    current = None
    for line in path.read_text(encoding='latin-1').splitlines():
        start = re.match(r'\s*ACTION_DEFINE_ASSOCIATIVE_ARRAY\s+fl#bg1pal#eet#(\w+)\s+BEGIN', line)
        if start:
            current = start.group(1).lower()
            continue
        if current and line.strip().upper() == 'END':
            current = None
            continue
        pair = re.match(r'\s*(\S+)\s*=>\s*(\S+)', line)
        if current and pair:
            out[current][pair.group(1).lower()] = pair.group(2).lower()
    return out


def randomiser_pools(world):
    """Item Randomiser (Mode 1) pools in this game: {tier: {'campaign', 'items': [(resref, from)], 'locations':
    [(area, target)]}} for the items its install removed (override/fl#removeditems.2da). Empty without it."""
    lists = ie._resolve(world.root, 'randomiser/lists')
    removed_path = ie._resolve(world.root, 'override/fl#removeditems.2da')
    if lists is None or removed_path is None:
        return {}
    removed = set()
    for line in removed_path.read_text(encoding='latin-1').splitlines()[1:]:
        parts = line.split()
        if len(parts) >= 2:
            removed.add((parts[0].lower(), parts[1]))
    renames = _eet_names(ie._resolve(world.root, 'randomiser/lib/fl#bg1pal.tpa'))
    eet = world.game.get('BD0010', 'ARE') is not None

    def area_name(value, campaign):
        value = value.lower()
        if campaign == 'bg1' and eet and re.fullmatch(r'ar\d{4}', value):
            value = 'bg' + value[2:]
        return value.upper()

    def renamed(value, ext, campaign):
        value = value.lower()
        if campaign == 'bg1' and eet:
            value = renames.get(ext, {}).get(value, value)
        return value.upper()

    pools = {}
    for campaign in ('bg1', 'bg2'):
        items_path = lists / 'items' / 'base' / f'{campaign}.2da'
        places_path = lists / 'locations' / 'base' / f'{campaign}.2da'
        if not items_path.is_file() or not places_path.is_file():
            continue
        for line in items_path.read_text(encoding='latin-1').splitlines()[1:]:
            parts = line.split()
            if len(parts) < 5 or (parts[3].lower(), parts[4]) not in removed:
                continue
            pool = pools.setdefault(parts[3].lower(), {'campaign': campaign, 'items': [], 'locations': []})
            pool['items'].append((renamed(parts[0], 'itm', campaign), parts[2].lower()))
        for line in places_path.read_text(encoding='latin-1').splitlines()[1:]:
            parts = line.split()
            if len(parts) < 4 or parts[1].lower() not in pools:
                continue
            target = parts[2]
            if target.lower().endswith('.cre'):
                target = renamed(target[:-4], 'cre', campaign) + '.CRE'
            pools[parts[1].lower()]['locations'].append((area_name(parts[3], campaign), target))
    return pools


def randomiser_sources(ledger, pools):
    """One source per pool location, with the chance 1/locations that the item lands there."""
    for tier, pool in sorted(pools.items()):
        locations = pool['locations']
        if not locations:
            continue
        for item, origin in pool['items']:
            for area, target in locations:
                ledger.add(item, 'randomiser', area, f'tier {tier} {target} (from {origin})', 1,
                           1.0 / len(locations))


# --- building the ledger --------------------------------------------------------------------------------


def stage_of(stages, area, window):
    """The stage a source opens in: its area's stage, raised by a block's lowest allowed chapter. None when the
    area has no stage or the window closes before the area opens."""
    if area is None or area not in stages:
        return None
    stage_id = stages[area][0]
    row = regions.stage(stage_id)
    low, high = window
    if high is not None and high < row[2]:
        return None
    if low is not None and low > row[2]:
        for candidate in regions.STAGES:
            if candidate[1] == row[1] and candidate[2] >= low:
                return candidate[0]
        return None
    return stage_id


KEY_SPELLS = (
    'Breach', 'Secret Word', 'Ruby Ray of Reversal', 'Lower Resistance', 'True Seeing', 'True Sight',
    'Chaotic Commands', 'Death Ward', 'Stoneskin', 'Protection from Normal Weapons',
    'Protection from Magical Weapons', 'Spell Thrust', 'Pierce Magic', "Khelben's Warding Whip", 'Spellstrike',
    'Remove Magic', 'Dispel Magic', 'Free Action', 'Spell Immunity', 'Minor Globe of Invulnerability',
    'Globe of Invulnerability', 'Spell Turning', 'Spell Deflection', 'Minor Spell Deflection',
    'Minor Spell Turning', 'Mislead', 'Improved Invisibility', 'Mirror Image', 'Haste', 'Improved Haste',
    'Spell Shield', 'Protection from Evil', 'Protection from Fire', 'Negative Plane Protection',
    'Remove Paralysis', 'Greater Malison', 'Dispel Illusion', 'Detect Invisibility', 'Oracle',
    'Protection From Magical Energy', 'Spell Trap', 'Absolute Immunity', "Mordenkainen's Sword",
    'Shield', 'Blur', 'Ghost Armor', 'Fireshield (Red)', 'Fireshield (Blue)', 'Contingency',
    'Chain Contingency', 'Spell Sequencer', 'Minor Sequencer')


NOT_FOUND = ('npc', 'random:npc')  # kinds that never count as found gear
# Kinds of a creature's own inventory: an item whose ITM lacks the Droppable flag stays on the corpse
# (monster rings such as INVULNER, AC -20 on Gorgon's imps).
CREATURE_KINDS = ('creature', 'created', 'spawn', 'npc')


def build(root, label=None):
    world = World(root)
    own = owners(world)
    links, orphans = script_links(world, own)
    stages = area_stages(world, links=links, orphans=orphans)
    usual = area_stages(world, usual=True, links=links, orphans=orphans)
    ledger = Ledger(world, stages)
    pools = randomiser_pools(world)
    created = script_sources(ledger, own, pools)
    created += dialog_sources(ledger, own)
    created_sources(ledger, own, created)
    # Dialogs of created creatures may open stores or give items in their new area: one more pass.
    dialog_sources(ledger, own)
    ledger.stores(own)
    ledger.containers()
    ledger.placed()
    randomiser_sources(ledger, pools)

    spell_cache = {}
    items = {}
    sources = []
    seen = set()
    for item, kind, area, detail, count, chance, window in ledger.sources:
        if item not in items:
            items[item] = item_record(world.game, world.tlk, item, spell_cache)
        if items[item] is None:
            continue
        if kind.rpartition(':')[2] in CREATURE_KINDS and not items[item]['droppable']:
            continue
        if area is None:
            # Global scripts and joinable NPCs' dialogs: only their chapter condition places them.
            stage_id = usual_id = _chapter_stage(window)
        else:
            stage_id = stage_of(stages, area, window)
            usual_id = stage_of(usual, area, window) or stage_id
        if stage_id is not None and regions.STAGE_ORDER[usual_id] < regions.STAGE_ORDER[stage_id]:
            usual_id = stage_id
        key = (item, kind, area, detail, count, chance, stage_id)
        if key in seen:
            continue
        seen.add(key)
        sources.append([item, stage_id, kind, area or '', detail, count, chance, usual_id])
    items = {k: v for k, v in items.items() if v is not None}
    sources.sort(key=lambda s: (s[0], regions.STAGE_ORDER.get(s[1], 99), s[2], s[3], s[4]))

    names = {}
    wmp = world.game.get('WORLDMAP', 'WMP') or b''
    if wmp[:8] == b'WMAPV1.0':
        count, at = struct.unpack_from('<II', wmp, 8)
        for number in range(count):
            m = at + 184 * number
            area_count, area_at = struct.unpack_from('<II', wmp, m + 0x20)
            for index in range(area_count):
                a = area_at + 240 * index
                if a + 240 <= len(wmp):
                    title = world.tlk.text(_u32(wmp, a + 0x40))
                    if title:
                        names.setdefault(_resref(wmp[a:a + 8]), title)
    area_rows = {area: {'stage': stage_id, 'how': how, 'name': names.get(area, ''),
                        'usual': usual.get(area, (stage_id, ''))[0]}
                 for area, (stage_id, how) in sorted(stages.items())}

    tables = party.read_tables(world.game)
    stage_rows = []
    for stage_id, campaign, chapter, title, cap in regions.STAGES:
        stage_rows.append({'id': stage_id, 'campaign': campaign, 'chapter': chapter, 'label': title, 'xpCap': cap,
                           'levels': party.levels_at(tables, cap)})
    data = {
        'schema': SCHEMA,
        'generated': datetime.date.today().isoformat(),
        'game': {'label': label or world.root.parent.name, 'mods': installed_mods(world.root)},
        'stages': stage_rows,
        'chapterChanges': chapter_changes(world),
        'areas': area_rows,
        'unstagedAreas': sorted(a for a in world.areas if a not in stages and not regions.outside(a)),
        'outsideAreas': sorted(a for a in world.areas if regions.outside(a)),
        'items': items,
        'spells': {k: v for k, v in sorted(spell_cache.items()) if v},
        'sources': sources,
        'randomiser': {tier: {'campaign': p['campaign'], 'items': [i for i, _ in p['items']],
                              'locations': len(p['locations'])} for tier, p in sorted(pools.items())},
        'keySpells': list(KEY_SPELLS),
        'tables': tables,
        'problems': list(world.problems),
    }
    data['parties'] = party.reference_parties(data)
    return data


def installed_mods(root):
    """The installed components that change items, stores, treasure or the party rules (from WeiDU.log)."""
    path = ie._resolve(root, 'WeiDU.log')
    if path is None:
        return []
    keep = re.compile(r'randomis|scroll|potion|wand|store|treasure|ammunition|fine|helpful|max hp|hp at|'
                      r'spell progression|grandmaster|chapter|experience|xp|stack', re.I)
    out = []
    for line in path.read_bytes().decode('utf-8', errors='replace').splitlines():
        match = re.match(r'~([^~]+)~\s+#\d+\s+#(\d+)\s+//\s*(.*)', line)
        if match and keep.search(match.group(3)):
            mod = Path(match.group(1).replace('\\', '/')).stem.upper().replace('SETUP-', '')
            out.append(f'{mod} #{match.group(2)}: {match.group(3).strip()}')
    return out


# --- reading the reference data ---------------------------------------------------------------------------


def load(path=None):
    path = Path(path) if path else DEFAULT_DATA
    raw = path.read_bytes()
    data = json.loads((gzip.decompress(raw) if raw[:2] == b'\x1f\x8b' else raw).decode('utf-8'))
    if data.get('schema') != SCHEMA:
        raise ValueError(f'{path} is not {SCHEMA} data')
    return data


def by_stage(order, stage_id):
    return order.get(stage_id, 99)


def availability(data, until=None, kinds=None):
    """{item: {'first', 'usual', 'sure', 'buy', 'stock', 'free', 'where', 'npc'}}.
    'first' is the earliest stage with any chance to find or buy it; 'usual' the earliest stage a party usually
    gets there (regions.TYPICAL); 'sure' the earliest certain source (chance 1); 'buy' the earliest store.
    Items of creatures that are not hostile (kind 'npc') never count; they are listed under 'npc'.
    until (stage id) limits to sources up to that stage that the party still holds there: from SoA on, BG1
    and SoD sources are gone (regions.carried_into)."""
    order = regions.STAGE_ORDER
    limit = order.get(until, 99) if until else 99
    out = {}
    for item, stage_id, kind, area, detail, count, chance, usual in data['sources']:
        if stage_id is None or order[stage_id] > limit or (until and not regions.carried_into(until, stage_id)):
            continue
        record = data['items'].get(item)
        if record is None or (kinds and record['kind'] not in kinds):
            continue
        row = out.setdefault(item, {'first': None, 'usual': None, 'sure': None, 'buy': None, 'stock': 0,
                                    'free': 0, 'where': [], 'npc': []})
        if kind in NOT_FOUND:
            row['npc'].append((stage_id, kind, area, detail, count, chance))
            continue
        if row['first'] is None or order[stage_id] < order[row['first']]:
            row['first'] = stage_id
        if row['usual'] is None or order[usual] < order[row['usual']]:
            row['usual'] = usual
        if chance >= 1 and (row['sure'] is None or order[stage_id] < order[row['sure']]):
            row['sure'] = stage_id
        if kind == 'store':
            if row['buy'] is None or order[stage_id] < order[row['buy']]:
                row['buy'] = stage_id
            row['stock'] = -1 if count < 0 or row['stock'] < 0 else row['stock'] + count
        elif chance >= 1:
            row['free'] += count
        row['where'].append((stage_id, kind, area, detail, count, chance))
    return {item: row for item, row in out.items() if row['first'] is not None}


def spell_items(data, names):
    """Scrolls whose spell name matches one of names (case-insensitive, exact), grouped by spell name."""
    wanted = {n.lower() for n in names}
    out = defaultdict(list)
    for resref, record in data['items'].items():
        if record['kind'] == 'scroll' and record.get('spellName', '').lower() in wanted:
            out[record['spellName']].append(resref)
    return out


def describe_where(row, limit=4):
    parts = []
    for stage_id, kind, area, detail, count, chance in sorted(row['where'], key=lambda w: (
            regions.STAGE_ORDER.get(w[0], 99), -w[5]))[:limit]:
        amount = 'unlimited' if count < 0 else f'{count}x'
        odds = '' if chance >= 1 else f' {chance:.0%}'
        parts.append(f'{stage_id} {kind} {area} {detail} {amount}{odds}')
    more = len(row['where']) - limit
    return '; '.join(parts) + (f'; +{more} more' if more > 0 else '')


def chapter_frame(data, stage_id, area=None):
    """The party and resource frame at a stage (and optionally the area's own sources)."""
    order = regions.STAGE_ORDER
    stage_row = next(s for s in data['stages'] if s['id'] == stage_id)
    avail = availability(data, until=stage_id)
    frame = {'stage': stage_row, 'party': data['parties'].get(stage_id, {}), 'scrolls': [], 'potions': [],
             'wands': [], 'weapons': {}, 'armor': [], 'protection': []}
    for item, row in sorted(avail.items()):
        record = data['items'][item]
        entry = {'item': item, 'name': record['name'], 'first': row['first'], 'usual': row['usual'],
                 'sure': row['sure'], 'buy': row['buy'], 'stock': row['stock'], 'free': row['free']}
        if record['kind'] == 'scroll' and record.get('spellName'):
            entry.update(spell=record['spellName'], level=record.get('spellLevel'), cls=record.get('spellClass'))
            frame['scrolls'].append(entry)
        elif record['kind'] == 'potion':
            frame['potions'].append(entry)
        elif record['kind'] == 'wand':
            frame['wands'].append(entry)
        elif record['kind'] in ('weapon', 'ammo', 'launcher') and record['enchant'] > 0:
            frame['weapons'].setdefault(record['enchant'], []).append(entry)
        elif record['kind'] in ('armor', 'shield'):
            frame['armor'].append(entry)
        elif record['kind'] == 'protection':
            frame['protection'].append(entry)
    if area:
        frame['area'] = {'area': area, **data['areas'].get(area, {'stage': None, 'how': 'not staged'}),
                         'sources': [s for s in data['sources'] if s[3] == area]}
    frame['newHere'] = [e for group in ('scrolls', 'potions', 'wands', 'armor', 'protection')
                        for e in frame[group] if e['first'] == stage_id]
    frame['order'] = order[stage_id]
    return frame


# --- tables for the research page ---------------------------------------------------------------------------

REPORT_SPELLS = (
    'Breach', 'Secret Word', 'Spell Thrust', 'Ruby Ray of Reversal', 'Pierce Magic', "Khelben's Warding Whip",
    'Spellstrike', 'Lower Resistance', 'Dispel Magic', 'Remove Magic', 'True Sight', 'Detect Invisibility',
    'Oracle', 'Chaotic Commands', 'Free Action', 'Stoneskin', 'Protection From Normal Weapons',
    'Protection From Magical Weapons', 'Minor Globe of Invulnerability', 'Globe of Invulnerability',
    'Spell Immunity', 'Spell Shield', 'Spell Deflection', 'Spell Turning', 'Mislead', 'Improved Invisibility',
    'Mirror Image', 'Haste', 'Improved Haste', 'Absolute Immunity', 'Spell Trap')
REPORT_POTIONS = (
    'Potion of Healing', 'Potion of Extra Healing', 'Potion of Superior Healing', 'Potion of Heroism',
    'Potion of Invisibility', 'Potion of Invulnerability', 'Oil of Speed', 'Potion of Magic Shielding',
    'Potion of Magic Protection', 'Potion of Mind Focusing', 'Potion of Clarity', 'Potion of Freedom',
    'Potion of Fire Resistance', 'Potion of Cold Resistance', 'Antidote', 'Potion of Mirrored Eyes',
    'Potion of Defense', 'Potion of Regeneration', 'Potion of Power', 'Potion of Absorption',
    'Potion of Stone Giant Strength', 'Potion of Fire Giant Strength', 'Potion of Storm Giant Strength',
    'Potion of Fortitude', 'Elixir of Health')
SAVE_ORDER = ('death', 'wand', 'poly', 'breath', 'spell')
CAMPAIGN_GROUPS = (('BG1',), ('SoD',), ('SoA', 'ToB'))


def _pair(value):
    return str(value['typical']) if value['typical'] == value['best'] else f"{value['typical']}/{value['best']}"


def _certain_copies(row):
    """Copies found for certain (not bought) in BG1 / SoD / SoA and ToB."""
    counts = []
    for group in CAMPAIGN_GROUPS:
        counts.append(sum(w[4] for w in row['where']
                          if w[5] >= 1 and w[1] != 'store' and regions.stage(w[0])[1] in group))
    return ' / '.join(map(str, counts))


def markdown_tables(data):
    """The research page's tables, from the ledger: {'front', 'back', 'levels', 'weapons', 'scrolls',
    'potions', 'wands'}: markdown text each."""
    order = regions.STAGE_ORDER
    parties = data['parties']
    out = {}
    lines = ['| Stage | XP cap | Fighter AC | Paladin AC | Cleric AC | Druid AC | Fighter THAC0 | Fighter APR '
             '| Fighter HP avg (min-max) | Fighter saves D/W/P/B/S |',
             '| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |']
    for stage_row in data['stages']:
        party_row = parties[stage_row['id']]
        fighter = party_row['fighter']
        saves = '/'.join(str(fighter['saves']['typical'][k]) for k in SAVE_ORDER)
        lines.append(f"| {stage_row['id']} | {stage_row['xpCap']:,} | {_pair(fighter['ac'])} "
                     f"| {_pair(party_row['paladin']['ac'])} | {_pair(party_row['cleric']['ac'])} "
                     f"| {_pair(party_row['druid']['ac'])} | {_pair(fighter['thac0'])} "
                     f"| {_apr(fighter['apr']['typical'])} | {fighter['hp']['avg']} "
                     f"({fighter['hp']['min']}-{fighter['hp']['max']}) | {saves} |")
    out['front'] = '\n'.join(lines)
    lines = ['| Stage | Thief AC | Bard AC | Mage AC | Sorcerer AC | Thief THAC0 / APR | Mage HP avg (min-max) '
             '| Mage saves D/W/P/B/S |',
             '| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |']
    for stage_row in data['stages']:
        party_row = parties[stage_row['id']]
        mage, thief = party_row['mage'], party_row['thief']
        saves = '/'.join(str(mage['saves']['typical'][k]) for k in SAVE_ORDER)
        lines.append(f"| {stage_row['id']} | {_pair(thief['ac'])} | {_pair(party_row['bard']['ac'])} "
                     f"| {_pair(mage['ac'])} | {_pair(party_row['sorcerer']['ac'])} "
                     f"| {_pair(thief['thac0'])} / {_apr(thief['apr']['typical'])} "
                     f"| {mage['hp']['avg']} ({mage['hp']['min']}-{mage['hp']['max']}) | {saves} |")
    out['back'] = '\n'.join(lines)
    roles = ('fighter', 'paladin', 'cleric', 'druid', 'thief', 'bard', 'mage', 'sorcerer')
    lines = ['| Stage | Levels F/P/C/D/T/B/M/S | Cleric slots | Druid slots | Mage slots | Sorcerer slots |',
             '| --- | --- | --- | --- | --- | --- |']
    for stage_row in data['stages']:
        party_row = parties[stage_row['id']]
        levels = '/'.join(str(party_row[r]['level']) for r in roles)
        slots = [' '.join(map(str, party_row[r]['slots'] or [])) or '-'
                 for r in ('cleric', 'druid', 'mage', 'sorcerer')]
        lines.append(f"| {stage_row['id']} | {levels} | " + ' | '.join(slots) + ' |')
    out['levels'] = '\n'.join(lines)
    lines = ['| Stage | +1 | +2 | +3 | +4 | +5 | +6 |', '| --- | --- | --- | --- | --- | --- | --- |']
    for stage_row in data['stages']:
        frame = chapter_frame(data, stage_row['id'])
        cells = []
        for enchant in range(1, 7):
            rows = frame['weapons'].get(enchant, [])
            usual = [r for r in rows if r['usual'] and order[r['usual']] <= order[stage_row['id']]]
            certain = [r for r in usual if r['sure']]
            cells.append(f'{len(certain)} / {len(usual)} / {len(rows)}' if rows else '-')
        lines.append(f"| {stage_row['id']} | " + ' | '.join(cells) + ' |')
    out['weapons'] = '\n'.join(lines)
    avail = availability(data)
    groups = spell_items(data, REPORT_SPELLS)
    lines = ['| Spell | Scroll | Class, level | First | Usual | Certain | First store '
             '| Copies found for certain BG1 / SoD / SoA+ToB |',
             '| --- | --- | --- | --- | --- | --- | --- | --- |']
    for name in REPORT_SPELLS:
        found = next((k for k in groups if k.lower() == name.lower()), None)
        rows = sorted(((i, avail[i]) for i in groups.get(found, []) if i in avail),
                      key=lambda x: order[x[1]['first']])
        if not rows:
            lines.append(f'| {name} | none placed | | | | | | |')
        for item, row in rows:
            record = data['items'][item]
            lines.append(f"| {found} | `{item}` | {record.get('spellClass')} {record.get('spellLevel')} "
                         f"| {row['first']} | {row['usual']} | {row['sure'] or 'never'} | {row['buy'] or '-'} "
                         f"| {_certain_copies(row)} |")
    out['scrolls'] = '\n'.join(lines)
    by_name = defaultdict(list)
    for item, row in avail.items():
        record = data['items'][item]
        if record['kind'] == 'potion':
            by_name[record['name'].strip().lower()].append((item, row))
    lines = ['| Potion | Resref | First | Usual | Certain | First store | Copies found for certain BG1 / SoD / SoA+ToB |',
             '| --- | --- | --- | --- | --- | --- | --- |']
    for name in REPORT_POTIONS:
        rows = sorted(by_name.get(name.lower(), []), key=lambda x: order[x[1]['first']])
        if not rows:
            lines.append(f'| {name} | none placed | | | | | |')
        for item, row in rows:
            lines.append(f"| {name} | `{item}` | {row['first']} | {row['usual']} | {row['sure'] or 'never'} "
                         f"| {row['buy'] or '-'} | {_certain_copies(row)} |")
    out['potions'] = '\n'.join(lines)
    lines = ['| Wand or rod | Resref | First | Usual | Certain | First store |', '| --- | --- | --- | --- | --- | --- |']
    for item, row in sorted(((i, r) for i, r in avail.items() if data['items'][i]['kind'] == 'wand'),
                            key=lambda x: (order[x[1]['first']], x[0])):
        lines.append(f"| {data['items'][item]['name']} | `{item}` | {row['first']} | {row['usual']} "
                     f"| {row['sure'] or 'never'} | {row['buy'] or '-'} |")
    out['wands'] = '\n'.join(lines)
    return out


# --- command line -------------------------------------------------------------------------------------------


def _apr(value):
    return str(int(value)) if value == int(value) else f'{value:g}'


def _print_frame(data, frame, out, resources=True):
    stage_row = frame['stage']
    print(f"{stage_row['id']} - {stage_row['label']} (XP cap {stage_row['xpCap']:,})", file=out)
    levels = stage_row['levels']
    print('  levels at the cap: ' + ', '.join(f'{k} {v}' for k, v in levels.items()), file=out)
    if 'area' in frame:
        a = frame['area']
        title = f" {a['name']}" if a.get('name') else ''
        print(f"  area {a['area']}{title}: stage {a['stage']} ({a['how']}), usually {a.get('usual')}; "
              f"{len(a['sources'])} item sources here", file=out)
    print('  reference party (single-class humans at the cap; typical gear / best reachable gear):', file=out)
    print('    role       lvl  HP avg (min-max)  AC      THAC0   APR      saves D/W/P/B/S (typical)  spell slots',
          file=out)
    for role, row in frame['party'].items():
        saves = '/'.join(str(row['saves']['typical'][k]) for k in ('death', 'wand', 'poly', 'breath', 'spell'))
        hp = f"{row['hp']['avg']} ({row['hp']['min']}-{row['hp']['max']})"
        print(f"    {role:10} L{row['level']:<3} {hp:<16} {row['ac']['typical']:>3}/{row['ac']['best']:<3} "
              f"{row['thac0']['typical']:>3}/{row['thac0']['best']:<3} {_apr(row['apr']['typical'])}/"
              f"{_apr(row['apr']['best']):<4} {saves:<26} {row['slots'] or '-'}", file=out)
    if not resources:
        return
    key = {n.lower() for n in data['keySpells']}
    scrolls = [s for s in frame['scrolls'] if s['spell'].lower() in key]
    print(f"  key scrolls reachable ({len(scrolls)} of {len(frame['scrolls'])} scroll kinds):", file=out)
    for s in sorted(scrolls, key=lambda s: (s['cls'] or '', s['level'] or 0, s['spell'])):
        sure = s['sure'] or 'not yet'
        print(f"    {s['cls'] or '?':6} L{s['level']} {s['spell']:<34} {s['item']:<8} first {s['first']}, "
              f"usual {s['usual']}, certain {sure}, store {s['buy'] or '-'}", file=out)
    print('  enchanted weapons reachable by tier: ' + (', '.join(
        f"+{e}: {len(v)} items" for e, v in sorted(frame['weapons'].items())) or 'none'), file=out)
    potions = sorted(frame['potions'], key=lambda p: p['name'])
    print(f"  potions ({len(potions)} kinds): " + ', '.join(
        f"{p['name']} [{p['item']}]{' buy' if p['buy'] else ''}" for p in potions[:30]), file=out)
    wands = frame['wands']
    if wands:
        print(f"  wands reachable (do not assume them; ENCOUNTERS.md): " + ', '.join(
            f"{w['name']} [{w['item']}]" for w in wands), file=out)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    sub = parser.add_subparsers(dest='command', required=True)
    b = sub.add_parser('build')
    b.add_argument('game')
    b.add_argument('--out', default=str(DEFAULT_DATA))
    b.add_argument('--label')
    q = sub.add_parser('query')
    q.add_argument('--chapter')
    q.add_argument('--area')
    q.add_argument('--data')
    q.add_argument('--json', action='store_true')
    s = sub.add_parser('spell')
    s.add_argument('names', nargs='+')
    s.add_argument('--data')
    p = sub.add_parser('party')
    p.add_argument('--chapter', required=True)
    p.add_argument('--data')
    p.add_argument('--json', action='store_true')
    t = sub.add_parser('tables', help='the research page tables as markdown')
    t.add_argument('--data')
    args = parser.parse_args(argv)
    out = sys.stdout

    if args.command == 'build':
        data = build(args.game, args.label)
        target = Path(args.out)
        target.parent.mkdir(parents=True, exist_ok=True)
        text = (json.dumps(data, sort_keys=True, separators=(',', ':')) + '\n').encode('utf-8')
        # gzip without a time stamp: the same game gives the same bytes.
        target.write_bytes(gzip.compress(text, mtime=0) if target.suffix == '.gz' else text)
        print(f"wrote {target}: {len(data['sources'])} sources, {len(data['items'])} items, "
              f"{len(data['areas'])} staged areas, {len(data['unstagedAreas'])} unstaged", file=out)
        for problem in data['problems'][:20]:
            print(f'problem: {problem}', file=sys.stderr)
        return 0

    data = load(args.data)
    if args.command == 'tables':
        for name, text in markdown_tables(data).items():
            print(f'<!-- {name} -->\n{text}\n', file=out)
        return 0
    if args.command == 'spell':
        groups = spell_items(data, args.names)
        avail = availability(data)
        for name in args.names:
            found = next((k for k in groups if k.lower() == name.lower()), None)
            if not found:
                print(f'{name}: no scroll of that name in this game', file=out)
                continue
            for item in groups[found]:
                record = data['items'][item]
                row = avail.get(item)
                if not row:
                    print(f"{found} [{item}] {record.get('spellClass')} L{record.get('spellLevel')}: "
                          f'not placed anywhere staged', file=out)
                    continue
                print(f"{found} [{item}] {record.get('spellClass')} L{record.get('spellLevel')}: first {row['first']}, "
                      f"usual {row['usual']}, certain {row['sure'] or 'never'}, store {row['buy'] or '-'}; "
                      f"{describe_where(row, 6)}", file=out)
        return 0

    chapter = getattr(args, 'chapter', None)
    area = getattr(args, 'area', None)
    if area:
        area = area.upper()
        if area not in data['areas']:
            print(f'{area}: no stage known for this area (not in the game or not reachable by travel regions)',
                  file=out)
            return 1
    # An area alone answers for the stage a party usually reaches it (its gate is printed beside it).
    stage_id = regions.parse_stage(chapter) if chapter else (
        (data['areas'][area].get('usual') or data['areas'][area]['stage']) if area else None)
    if stage_id is None:
        print('give --chapter (e.g. 3, BG1:3, SoD:9, 15) or --area', file=out)
        return 2
    frame = chapter_frame(data, stage_id, area)
    if args.command == 'party':
        if args.json:
            print(json.dumps({'stage': frame['stage'], 'party': frame['party']}, indent=1), file=out)
        else:
            _print_frame(data, frame, out, resources=False)
        return 0
    if args.json:
        print(json.dumps(frame, indent=1), file=out)
    else:
        _print_frame(data, frame, out)
    return 0


if __name__ == '__main__':
    sys.exit(main())
