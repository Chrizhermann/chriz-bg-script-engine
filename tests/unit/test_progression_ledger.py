"""The progression ledger on a tiny synthetic game: areas, creatures, stores, dialogs, scripts and items as
bytes (no installed game)."""
import io
import json
import struct

import pytest

from tools import progression_ledger as ledger
from tools import progression_party as party
from tools import progression_regions as regions

# --- byte builders ------------------------------------------------------------------------------------------


def ref(text):
    return text.encode('latin-1').ljust(8, b'\0')


def tlk(strings):
    entries, blob = b'', b''
    for text in strings:
        raw = text.encode('utf-8')
        entries += struct.pack('<H8sIIII', 1, b'', 0, 0, len(blob), len(raw))
        blob += raw
    start = 0x12 + len(entries)
    return b'TLK V1  ' + struct.pack('<HII', 0, len(strings), start) + entries + blob


def cre(ea=255, items=(), dialog='', scripts=()):
    """items: (resref, count, undroppable)."""
    head = bytearray(0x2D4)
    head[:8] = b'CRE V1.0'
    head[0x270] = ea
    for index, script in enumerate(scripts):
        head[0x248 + 8 * index:0x250 + 8 * index] = ref(script)
    head[0x2CC:0x2D4] = ref(dialog)
    table = b''.join(ref(item) + struct.pack('<HHHHI', 0, count, 0, 0, 0x8 if fixed else 0)
                     for item, count, fixed in items)
    struct.pack_into('<II', head, 0x2BC, len(head), len(items))
    return bytes(head) + table


def area(script='', actors=(), travel=(), region_scripts=(), containers=(), spawns=()):
    """actors: (cre, dialog); containers: (name, [(item, count)]); spawns: [cre]."""
    head = bytearray(0x11C)
    head[:8] = b'AREAV1.0'
    head[0x94:0x9C] = ref(script)
    body = bytearray()

    def place(block):
        at = len(head) + len(body)
        body.extend(block)
        return at

    actor_blocks = b''
    for name, dialog in actors:
        block = bytearray(0x110)
        block[0x48:0x50] = ref(dialog)
        block[0x80:0x88] = ref(name)
        actor_blocks += bytes(block)
    struct.pack_into('<IH', head, 0x54, place(actor_blocks), len(actors))
    regions_blob = b''
    for destination in travel:
        block = bytearray(0xC4)
        struct.pack_into('<H', block, 0x20, 2)
        block[0x38:0x40] = ref(destination)
        struct.pack_into('<I', block, 0x60, 0x100)  # deactivated: the story opens it later, it still links
        regions_blob += bytes(block)
    for script_name in region_scripts:
        block = bytearray(0xC4)
        block[0x7C:0x84] = ref(script_name)
        regions_blob += bytes(block)
    count = len(travel) + len(region_scripts)
    struct.pack_into('<H', head, 0x5A, count)
    struct.pack_into('<I', head, 0x5C, place(regions_blob))
    spawn_blob = b''
    for name in spawns:
        block = bytearray(0xC8)
        block[0x24:0x2C] = ref(name)
        struct.pack_into('<H', block, 0x74, 1)
        spawn_blob += bytes(block)
    struct.pack_into('<II', head, 0x60, place(spawn_blob), len(spawns))
    container_blob, item_blob, first = b'', b'', 0
    for name, items in containers:
        block = bytearray(0xC0)
        block[:len(name)] = name.encode()
        struct.pack_into('<II', block, 0x40, first, len(items))
        container_blob += bytes(block)
        for item, number in items:
            item_blob += ref(item) + struct.pack('<HHHHI', 0, number, 0, 0, 0)
        first += len(items)
    struct.pack_into('<IH', head, 0x70, place(container_blob), len(containers))
    struct.pack_into('<HI', head, 0x76, first, place(item_blob))
    return bytes(head) + bytes(body)


def store(items):
    """items: (resref, stock, infinite)."""
    head = bytearray(0x9C)
    head[:8] = b'STORV1.0'
    table = b''.join(ref(item) + bytes(12) + struct.pack('<II', stock, 1 if infinite else 0)
                     for item, stock, infinite in items)
    struct.pack_into('<II', head, 0x34, len(head), len(items))
    return bytes(head) + table


def dialog(transitions):
    """One state; transitions: (action text, trigger text or '')."""
    texts = []
    trans = b''
    triggers = []
    for action, trigger in transitions:
        flags = 0x4 | (0x2 if trigger else 0)
        trigger_index = len(triggers) if trigger else -1
        if trigger:
            triggers.append(trigger)
        trans += struct.pack('<IIIiI', flags, 0, 0, trigger_index, len(texts)) + bytes(12)
        texts.append(action)
    head_size = 0x34
    state_at = head_size
    trans_at = state_at + 16
    ttrig_at = trans_at + len(trans)
    act_at = ttrig_at + 8 * len(triggers)
    strings_at = act_at + 8 * len(texts)
    blob, table_t, table_a = b'', b'', b''
    for text in triggers:
        table_t += struct.pack('<II', strings_at + len(blob), len(text))
        blob += text.encode()
    for text in texts:
        table_a += struct.pack('<II', strings_at + len(blob), len(text))
        blob += text.encode()
    head = bytearray(head_size)
    head[:8] = b'DLG V1.0'
    struct.pack_into('<IIIIIIIIII', head, 0x08, 1, state_at, len(transitions), trans_at, 0, 0,
                     ttrig_at, len(triggers), act_at, len(texts))
    state = struct.pack('<IIIi', 0, 0, len(transitions), -1)
    return bytes(head) + state + trans + table_t + table_a + blob


def effect(opcode, p1=0, p2=0, res=''):
    return struct.pack('<HBBiIBBIBB8siiIiI', opcode, 1, 0, p1, p2, 2, 0, 0, 100, 0, ref(res), 0, 0, 0, 0, 0)


def itm(kind, name, equipping=(), abilities=(), usability=0, prof=0, enchant=0, flags=0x4):
    """abilities: (attack type, thac0, [effects])."""
    head = bytearray(0x72)
    head[:8] = b'ITM V1  '
    struct.pack_into('<II', head, 0x08, name, name)
    struct.pack_into('<I', head, 0x18, flags)
    struct.pack_into('<HI', head, 0x1C, kind, usability)
    head[0x31] = prof
    struct.pack_into('<I', head, 0x34, 100)
    struct.pack_into('<I', head, 0x60, enchant)
    blocks, effects = b'', list(equipping)
    for attack, thac0, ability_effects in abilities:
        block = bytearray(56)
        block[0] = attack
        struct.pack_into('<h', block, 0x14, thac0)
        struct.pack_into('<HH', block, 0x1E, len(ability_effects), len(effects))
        effects.extend(ability_effects)
        blocks += bytes(block)
    ab_off = len(head)
    fx_off = ab_off + len(blocks)
    struct.pack_into('<IHIHH', head, 0x64, ab_off, len(abilities), fx_off, 0, len(equipping))
    return bytes(head) + blocks + b''.join(effects)


def spl(name, kind, level):
    head = bytearray(0x72)
    head[:8] = b'SPL V1  '
    struct.pack_into('<I', head, 0x08, name)
    struct.pack_into('<H', head, 0x1C, kind)
    struct.pack_into('<I', head, 0x34, level)
    struct.pack_into('<IHIHH', head, 0x64, 0x72, 0, 0x72, 0, 0)
    return bytes(head)


def action(number, *strings, actor=''):
    """A compiled action as the game stores it: three objects with their own quoted names, then the two
    string parameters."""
    quoted = ' '.join(f'"{s}"' for s in (list(strings) + ['', ''])[:2])
    objects = f'0 0 0 0 0 0 0 0 0 0 0 0 "{actor}"OB\nOB\n0 0 0 0 0 0 0 0 0 0 0 0 ""OB\nOB\n' \
              '0 0 0 0 0 0 0 0 0 0 0 0 ""OB\n'
    return f'AC\n{number}OB\n{objects}0 0 0 0 0{quoted} AC\n'


def trigger(number, value, string1='', negated=0):
    return f'TR\n{number} {value} {negated} 0 0 "{string1}" "" OB\n0 0 0 0 0 0 0 0 0 0 0 0 0 OB\nTR\n'


def block(triggers, actions):
    return 'CR\nCO\n' + ''.join(triggers) + 'CO\nRS\nRE\n100' + ''.join(actions) + 'RE\nRS\nCR\n'


def bcs(*blocks):
    return ('SC\n' + ''.join(blocks) + 'SC\n').encode()


TABLES = {
    'XPLEVEL': '2DA V1.0\n-1\n 1 2 3 4 5 6\nFIGHTER 0 2000 4000 8000 16000 -1\nMAGE 0 2500 5000 10000 20000 -1\n',
    'THAC0': '2DA V1.0\n20\n 1 2 3 4 5 6\nFIGHTER 20 19 18 17 16 15\nMAGE 20 20 20 19 19 19\n',
    'HPCLASS': '2DA V1.0\nHPWAR\n TABLE\nFIGHTER HPWAR\nMAGE HPWIZ\n',
    'HPWAR': '2DA V1.0\n0\n SIDES ROLLS MODIFIER\n1 10 0 10\n2 10 1 0\n3 10 1 0\n4 10 1 0\n5 10 1 0\n',
    'HPWIZ': '2DA V1.0\n0\n SIDES ROLLS MODIFIER\n1 4 0 4\n2 4 1 0\n3 4 1 0\n4 4 1 0\n5 4 1 0\n',
    'HPCONBON': '2DA V1.0\n0\n OTHER WARRIOR MIN_ROLL\n14 0 0 1\n17 2 3 1\n',
    'SAVEWAR': '2DA V1.0\n0\n 1 2 3 4 5\nDEATH 14 14 13 13 11\nWANDS 16 16 15 15 13\nPOLY 15 15 14 14 12\n'
               'BREATH 17 17 16 16 13\nSPELL 17 17 16 16 14\n',
    'MXSPLWIZ': '2DA V1.0\n0\n 1 2 3\n1 1 0 0\n2 2 0 0\n3 2 1 0\n4 3 2 0\n5 4 2 1\n',
    'STRMOD': '2DA V1.0\n0\n TO_HIT DAMAGE\n9 0 0\n18 1 2\n',
    'STRMODEX': '2DA V1.0\n0\n TO_HIT DAMAGE\n75 2 3\n',
    'DEXMOD': '2DA V1.0\n0\n REACTION MISSILE AC\n16 1 1 -2\n17 2 2 -3\n',
    'WSPATCK': '2DA V1.0\n0\n LEVEL1 2 3 4 5\n1 0 0 0 0 0\n2 -1 -1 -1 -1 -1\n3 -1 -1 -1 -1 -1\n',
    'WSPECIAL': '2DA V1.0\n0\n HIT DAMAGE SPEED\n1 0 0 0\n2 1 2 0\n3 3 3 0\n',
    'CLSWPBON': '2DA V1.0\n0\n GETS_PROF_APR\nFIGHTER 1\nMAGE 0\n',
    'WEAPPROF': '2DA V1.0\n0\n ID NAME_REF DESC_REF MAGE FIGHTER\nLONGSWORD 90 1 1 0 5\nSLING 107 1 1 1 5\n',
    'RNDTRES': '2DA V1.0\n*\n 1 2 3\nRNDTRE01 POTHEAL POTHEAL CHAIN\n',
}
NAMES = ['', 'Breach', 'Scroll of Breach', 'Potion of Healing', 'Ring of Protection +1', 'Long Sword +2',
         'Chain Mail', 'Plate Mail', 'Ogre', 'Lion’s Way']
THIEF = 0x400000


@pytest.fixture(scope='module')
def game_root(tmp_path_factory):
    root = tmp_path_factory.mktemp('game')
    (root / 'lang' / 'en_us').mkdir(parents=True)
    (root / 'lang' / 'en_us' / 'dialog.tlk').write_bytes(tlk(NAMES))
    override = root / 'override'
    override.mkdir()
    chapter = 'GLOBALchapter'
    files = {
        'ACTION.IDS': b'IDS V1.0\n7 CreateCreature(S:NewObject*,P:Location*,I:Face*DIR)\n'
                      b'82 GiveItemCreate(S:ResRef*,O:Object*,I:Usage1*,I:Usage2*,I:Usage3*)\n'
                      b'150 StartStore(S:Store*,O:Target*)\n30 SetGlobal(S:Name*,S:Area*,I:Value*)\n'
                      b'202 IncrementChapter(S:Resref*)\n9 LeaveAreaLUA(S:Area*,S:Parchment*,P:Point*,I:Face*)\n'
                      b'120 StartCutScene(S:CutScene*)\n',
        'TRIGGER.IDS': b'IDS V1.0\n0x400F Global(S:Name*,S:Area*,I:Value*)\n0x4034 GlobalGT(S:Name*,S:Area*,I:Value*)\n'
                       b'0x4035 GlobalLT(S:Name*,S:Area*,I:Value*)\n0x4089 OR(I:OrCount*)\n',
        # BG1 chapter 1 world-map area: a chest, a hostile ogre, a merchant who is not hostile, a deactivated
        # travel region to an interior and a region script that moves the party to a hidden area.
        'BG2700.ARE': area('BG2700', actors=[('OGRE', ''), ('MERCHANT', '')], travel=['BG2701'],
                           region_scripts=['TRAVSCR', 'FL1T1'], containers=[('Chest', [('SCRLBR', 1)])]),
        'BG2701.ARE': area(containers=[('Pile', [('RNDTRE01', 1)])]),
        'BG2799.ARE': area(),
        'BG3500.ARE': area(),  # curated gate BG1:1, a party usually comes in chapter 3 (regions.TYPICAL)
        'BG1900.ARE': area(spawns=['BANDIT']),
        'AR0602.ARE': area(containers=[('Cell', [('RINGPRO', 1)])]),
        'OGRE.CRE': cre(255, items=[('POTHEAL', 2, False), ('SWORD2', 1, True), ('OGRERING', 1, False)]),
        'MERCHANT.CRE': cre(128, items=[('RINGPRO', 1, False)], dialog='MERCH'),
        'BANDIT.CRE': cre(255, items=[('RINGPRO', 1, False)]),
        'MERCH.DLG': dialog([('StartStore("STORE1",LastTalkedToBy())', '')]),
        'STORE1.STO': store([('PLATE', 0, True), ('CHAIN', 2, False)]),
        'BG2700.BCS': bcs(block([trigger(0x4034, 2, chapter)], [action(82, 'SWORD2', actor='Player1')]),
                          block([trigger(0x400F, 1, chapter, negated=1)], [action(82, 'POTHEAL')])),
        'TRAVSCR.BCS': bcs(block([], [action(9, 'BG2799')])),
        # Item Randomiser: FLTIER1 rolls one of two locations for SCRLDM; FL1T1 creates it at location 1.
        'FL1T1.BCS': bcs(block([trigger(0x400F, 1, 'GLOBALfl1t01')], [action(82, 'SCRLDM')])),
        'SCRLDM.ITM': itm(11, 2),
        'OGRERING.ITM': itm(10, 4, equipping=[effect(0, 20, 16)], flags=0),  # not Droppable: a monster ring
        'SCRLBR.ITM': itm(11, 2, abilities=[(3, 0, [effect(147, res='SPBREACH')])]),
        'SPBREACH.SPL': spl(1, 1, 5),
        'POTHEAL.ITM': itm(9, 3),
        'RINGPRO.ITM': itm(10, 4, equipping=[effect(0, 1, 0)] + [effect(op, 1) for op in (33, 34, 35, 36, 37)]),
        'SWORD2.ITM': itm(20, 5, abilities=[(1, 2, [])], prof=90, enchant=2),
        'CHAIN.ITM': itm(2, 6, equipping=[effect(0, 5, 16)]),
        'PLATE.ITM': itm(2, 7, equipping=[effect(0, 3, 16)], usability=THIEF),
    }
    files.update({f'{name}.2DA': text.encode() for name, text in TABLES.items()})
    files['fl#removeditems.2DA'] = b'2DA V1.0\n1 01\n'
    lists = root / 'randomiser' / 'lists'
    for kind, text in (('items', b'header\nSCRLDM 0 vanilla 1 01\n'),
                       ('locations', b'header\n01 1 Chest BG2700\n02 1 OGRE.CRE BG1900\n')):
        (lists / kind / 'base').mkdir(parents=True)
        (lists / kind / 'base' / 'bg1.2da').write_bytes(text)
    for name, data in files.items():
        (override / name).write_bytes(data)
    (root / 'chitin.key').write_bytes(b'KEY V1  ' + struct.pack('<IIII', 0, 0, 0x18, 0x18))
    return root


@pytest.fixture(scope='module')
def data(game_root):
    return ledger.build(game_root, label='synthetic')


def sources_of(data, item):
    return [s for s in data['sources'] if s[0] == item]


# --- staging ----------------------------------------------------------------------------------------------


def test_areas_take_their_stage_from_curated_gates_travel_regions_and_scripts(data):
    areas = data['areas']
    assert areas['BG2700']['stage'] == 'BG1:1' and areas['BG2700']['how'] == 'curated'
    assert areas['BG2701'] == {'stage': 'BG1:1', 'how': 'via BG2700', 'name': '', 'usual': 'BG1:1'}
    assert areas['BG2799']['stage'] == 'BG1:1' and areas['BG2799']['how'] == 'script in BG2700'
    assert areas['BG1900']['stage'] == 'BG1:3'
    assert areas['AR0602']['stage'] == 'SoA:13'
    assert data['unstagedAreas'] == []


def test_every_kind_of_source_is_read_with_its_stage(data):
    assert sources_of(data, 'SCRLBR') == [['SCRLBR', 'BG1:1', 'container', 'BG2700', 'Chest', 1, 1.0, 'BG1:1']]
    potions = sources_of(data, 'POTHEAL')
    assert ['POTHEAL', 'BG1:1', 'creature', 'BG2700', 'OGRE', 2, 1.0, 'BG1:1'] in potions
    # RNDTRES placeholder: two of three entries are the potion.
    assert ['POTHEAL', 'BG1:1', 'random:container', 'BG2701', 'Pile via RNDTRE01', 1, 0.6667, 'BG1:1'] in potions
    store_rows = sources_of(data, 'PLATE') + sources_of(data, 'CHAIN')
    assert ['PLATE', 'BG1:1', 'store', 'BG2700', 'STORE1', -1, 1.0, 'BG1:1'] in store_rows
    assert ['CHAIN', 'BG1:1', 'store', 'BG2700', 'STORE1', 2, 1.0, 'BG1:1'] in store_rows


def test_undroppable_items_are_not_loot_and_chapter_conditions_raise_the_stage(data):
    swords = sources_of(data, 'SWORD2')
    assert [s[2] for s in swords] == ['script']  # the ogre's sword is undroppable
    assert swords[0][1] == 'BG1:3'  # GlobalGT("Chapter","GLOBAL",2) in BG2700.BCS
    # A negated equality gives no bound: the second block stays at the area's stage.
    assert ['POTHEAL', 'BG1:1', 'script', 'BG2700', 'BG2700.BCS', 1, 1.0, 'BG1:1'] in sources_of(data, 'POTHEAL')


def test_item_randomiser_location_scripts_count_once_with_their_chance(data):
    rows = sources_of(data, 'SCRLDM')
    assert sorted((r[2], r[3], r[6]) for r in rows) == [('randomiser', 'BG1900', 0.5), ('randomiser', 'BG2700', 0.5)]
    pools = {'1': {}, '10': {}, 's9': {}}
    assert ledger.randomiser_script('FL10T5', pools) and ledger.randomiser_script('FLS9T3', pools)
    assert not ledger.randomiser_script('FLTIER1', pools) and not ledger.randomiser_script('FLAM10', pools)
    assert not ledger.randomiser_script('FL7T2', pools)  # no such pool in this game


def test_items_without_the_droppable_flag_stay_on_the_corpse(data):
    assert sources_of(data, 'OGRERING') == []
    assert data['items']['POTHEAL']['droppable'] and not data['items']['OGRERING']['droppable']


def test_items_of_creatures_that_are_not_hostile_never_count_as_found(data):
    rings = sources_of(data, 'RINGPRO')
    assert ['RINGPRO', 'BG1:1', 'npc', 'BG2700', 'MERCHANT', 1, 1.0, 'BG1:1'] in rings
    row = ledger.availability(data)['RINGPRO']
    assert row['first'] == 'BG1:3' and row['sure'] == 'BG1:3'  # the bandit spawn, not the merchant
    assert [n[2] for n in row['npc']] == ['BG2700']


def test_item_records_read_kinds_names_spells_and_protection(data):
    items = data['items']
    assert items['SCRLBR']['kind'] == 'scroll' and items['SCRLBR']['spellName'] == 'Breach'
    assert items['SCRLBR']['spellLevel'] == 5 and items['SCRLBR']['spellClass'] == 'wizard'
    assert items['RINGPRO']['kind'] == 'protection' and items['RINGPRO']['acBonus'] == 1
    assert items['RINGPRO']['saves'] == {k: 1 for k in ('death', 'wand', 'poly', 'breath', 'spell')}
    assert items['SWORD2']['toHit'] == 2 and items['SWORD2']['prof'] == 90
    assert items['PLATE']['acBase'] == 3 and items['PLATE']['kind'] == 'armor'
    assert data['spells']['SPBREACH'] == {'name': 'Breach', 'level': 5, 'class': 'wizard'}


def test_compiled_actions_read_their_own_strings_not_the_object_names():
    data = bcs(block([], [action(30, 'GLOBALchapter', actor='Imoen'), action(82, 'POTHEAL', actor='Player1')]))
    assert ledger.bcs_blocks(data) == [([], [(30, ['GLOBALchapter', '']), (82, ['POTHEAL', ''])])]


def test_to_hit_markers_do_not_count_as_a_bonus():
    assert ledger._to_hit([{'thac0': 32767}, {'thac0': 2}]) == 2
    assert ledger._to_hit([{'thac0': 32767}]) == 0


# --- scripts and dialogs ------------------------------------------------------------------------------------


@pytest.mark.parametrize('conditions, window', [
    ([('', 3, False)], (3, 3)),
    ([('GT', 2, False)], (3, None)),
    ([('GT', 5, True)], (None, 5)),
    ([('LT', 4, False)], (None, 3)),
    ([('LT', 4, True)], (4, None)),
    ([('', 3, True)], (None, None)),
    ([('GT', 1, False), ('LT', 5, False)], (2, 4)),
])
def test_chapter_window(conditions, window):
    assert ledger.chapter_window(conditions) == window


def test_dialog_trigger_windows_skip_or_conditions():
    assert ledger.text_window(['GlobalGT("Chapter","GLOBAL",3)', '']) == (4, None)
    assert ledger.text_window(['OR(2) Global("Chapter","GLOBAL",3) Global("X","GLOBAL",1)']) == (None, None)
    assert ledger.text_window(['!Global("chapter","GLOBAL",2)']) == (None, None)


def test_stage_of_raises_to_the_window_and_drops_closed_windows():
    stages = {'BG2700': ('BG1:1', 'curated')}
    assert ledger.stage_of(stages, 'BG2700', (None, None)) == 'BG1:1'
    assert ledger.stage_of(stages, 'BG2700', (4, None)) == 'BG1:4'
    assert ledger.stage_of(stages, 'BG2700', (None, 0)) is None
    assert ledger.stage_of(stages, 'BG2700', (9, None)) is None  # no chapter 9 in BG1
    assert ledger.stage_of(stages, 'NOPE', (None, None)) is None


def test_dialog_actions_keep_both_trigger_texts():
    data = dialog([('GiveItemCreate("POTHEAL",Player1,0,0,0)', 'Global("Chapter","GLOBAL",2)')])
    assert ledger.dialog_actions(data) == [('GiveItemCreate("POTHEAL",Player1,0,0,0)',
                                            ['', 'Global("Chapter","GLOBAL",2)'])]
    assert ledger.dialog_actions(b'nonsense') == []


def test_damaged_tables_are_skipped_not_raised():
    data = bytearray(area(containers=[('Chest', [('SCRLBR', 1)])]))
    struct.pack_into('<H', data, 0x74, 200)  # 200 containers do not fit
    parsed = ledger.read_area(bytes(data))
    assert parsed['containers'] == []
    assert ledger.read_area(b'AREAV1.0') is None
    assert ledger.read_cre(b'CRE V1.0') is None
    assert ledger.read_store(b'STORV1.0') is None


# --- reading the data back ----------------------------------------------------------------------------------


def test_build_and_queries_through_the_command_line(game_root, tmp_path, capsys):
    out = tmp_path / 'ledger.json.gz'
    assert ledger.main(['build', str(game_root), '--out', str(out), '--label', 'synthetic']) == 0
    data = ledger.load(out)  # gzip JSON, read back through load
    assert data['schema'] == ledger.SCHEMA and data['game']['label'] == 'synthetic'
    capsys.readouterr()
    assert ledger.main(['spell', 'Breach', 'Shield', '--data', str(out)]) == 0
    text = capsys.readouterr().out
    assert 'Breach [SCRLBR] wizard L5: first BG1:1, usual BG1:1, certain BG1:1, store -;' in text
    assert 'Shield: no scroll of that name in this game' in text
    assert ledger.main(['query', '--area', 'bg2701', '--data', str(out)]) == 0
    text = capsys.readouterr().out
    assert 'area BG2701: stage BG1:1 (via BG2700), usually BG1:1; 2 item sources here' in text
    assert 'wizard L5 Breach' in text
    assert ledger.main(['query', '--area', 'BG3500', '--data', str(out)]) == 0
    text = capsys.readouterr().out
    assert text.startswith('BG1:3 - BG1 chapter 3') and 'area BG3500: stage BG1:1 (curated), usually BG1:3' in text
    assert ledger.main(['query', '--area', 'XX0000', '--data', str(out)]) == 1
    assert 'XX0000: no stage known' in capsys.readouterr().out
    assert ledger.main(['party', '--chapter', 'BG1:3', '--json', '--data', str(out)]) == 0
    frame = json.loads(capsys.readouterr().out)
    assert frame['stage']['id'] == 'BG1:3' and frame['party']['fighter']['level'] == 5


def test_markdown_tables_cover_every_stage_and_the_report_lists(data):
    tables = ledger.markdown_tables(data)
    assert set(tables) == {'front', 'back', 'levels', 'weapons', 'scrolls', 'potions', 'wands'}
    stage_rows = [line for line in tables['front'].splitlines() if line.startswith('| BG1') or
                  line.startswith('| SoD') or line.startswith('| SoA') or line.startswith('| ToB')]
    assert len(stage_rows) == len(regions.STAGES)
    assert '| BG1:3 | 20,000 | 6/-1 |' in tables['front']  # ring and DEX 17; best adds the plate
    assert '| Breach | `SCRLBR` | wizard 5 | BG1:1 | BG1:1 | BG1:1 | - | 1 / 0 / 0 |' in tables['scrolls']
    assert '| Potion of Healing | `POTHEAL` | BG1:1 |' in tables['potions']
    assert '| BG1:3 | - | 1 / 1 / 1 | - | - | - | - |' in tables['weapons']


def test_load_refuses_other_files(tmp_path):
    path = tmp_path / 'x.json'
    path.write_text('{"schema": "other"}', encoding='utf-8')
    with pytest.raises(ValueError):
        ledger.load(path)


def test_chapter_frame_lists_what_is_new_at_a_stage(data):
    frame = ledger.chapter_frame(data, 'BG1:3')
    assert {e['item'] for e in frame['protection']} == {'RINGPRO'}
    assert 'RINGPRO' in {e['item'] for e in frame['newHere']}
    assert frame['weapons'] == {2: [frame['weapons'][2][0]]} and frame['weapons'][2][0]['item'] == 'SWORD2'
    out = io.StringIO()
    ledger._print_frame(data, frame, out)
    assert 'BG1:3 - BG1 chapter 3' in out.getvalue() and 'enchanted weapons reachable by tier: +2: 1' in out.getvalue()
    out = io.StringIO()
    ledger._print_frame(data, frame, out, resources=False)
    assert 'reference party' in out.getvalue() and 'key scrolls' not in out.getvalue()


# --- reference parties ----------------------------------------------------------------------------------------


def test_reference_party_levels_and_gear_follow_the_stage(data):
    fighter = data['parties']['BG1:3']['fighter']
    assert fighter['level'] == 5  # 16,000 XP cap of BG1:1-2 rises to 20,000 at BG1:3: still level 5
    # Typical: found gear only (the sword from the chapter 3 script, the bandit's ring); stores only in 'best'.
    assert fighter['gear']['typical'] == {'weapon': 'SWORD2', 'ring1': 'RINGPRO'}
    assert fighter['gear']['best']['armor'] == 'PLATE'
    # THAC0 at level 5: 16 - STR 18/75 (1 + 2) - specialisation (2 pips at level 1-2 ... 3 pips from level 3) - sword
    assert fighter['thac0']['typical'] == 16 - 3 - 3 - 2
    assert fighter['ac']['typical'] == 10 - 1 - 3  # ring and DEX 17
    assert fighter['ac']['best'] == 3 - 1 - 3
    assert data['parties']['BG1:1']['fighter']['gear']['typical'] == {}


def test_the_party_carries_nothing_into_shadows_of_amn(data):
    fighter = data['parties']['SoA:13']['fighter']
    assert fighter['gear']['best'] == {'ring1': 'RINGPRO'}  # only AR0602's ring, no BG1 store or loot
    frame = ledger.chapter_frame(data, 'SoA:13')
    assert frame['weapons'] == {} and [e['item'] for e in frame['protection']] == ['RINGPRO']
    assert [w[0] for w in ledger.availability(data, until='SoA:13')['RINGPRO']['where']] == ['SoA:13']
    assert regions.carried_into('SoD:9', 'BG1:3') and not regions.carried_into('ToB:20', 'SoD:12')
    assert regions.carried_into('ToB:20', 'SoA:14') and not regions.carried_into('SoA:13', None)


def test_typical_gear_is_shared_out_between_roles(data):
    # One ring in reach by BG1:3: the fighter takes it, the paladin after it does not.
    party_rows = data['parties']['BG1:3']
    assert 'ring1' not in party_rows['paladin']['gear']['typical']


# --- party rules --------------------------------------------------------------------------------------------


def test_level_for_stops_at_the_closing_minus_one():
    row = [0, 2000, 4000, 8000, -1]
    assert party.level_for(row, 0) == 1
    assert party.level_for(row, 3999) == 2
    assert party.level_for(row, 10 ** 7) == 4
    assert party.level_for([], 500) == 1


def test_hit_points_full_at_level_one_then_rolled_with_con_while_dice_roll():
    tables = {'hp': {'FIGHTER': [[10, 0, 10]] + [[10, 1, 0]] * 8 + [[10, 0, 3]] * 3},
              'conbon': {'17': [2, 3, 1]}}
    assert party.hit_points(tables, 'FIGHTER', 1, 17) == {'avg': 13, 'min': 13, 'max': 13}
    assert party.hit_points(tables, 'FIGHTER', 2, 17) == {'avg': 22, 'min': 17, 'max': 26}
    nine = party.hit_points(tables, 'FIGHTER', 9, 17)
    assert party.hit_points(tables, 'FIGHTER', 10, 17)['avg'] == nine['avg'] + 3  # no CON past the dice


@pytest.mark.parametrize('code, apr', [(0, 1), (1, 2), (2, 3), (-1, 1.5), (-2, 2.5), (-3, 3.5)])
def test_wspatck_codes(code, apr):
    assert party.apr_value(code) == apr


def test_proficiency_pips_by_class_and_level():
    assert [party.pips_for('FIGHTER', level, 5) for level in (1, 3, 6, 9, 20)] == [2, 3, 4, 5, 5]
    assert party.pips_for('FIGHTER', 9, 2) == 2
    assert party.pips_for('PALADIN', 9, 5) == 2
    assert party.pips_for('MAGE', 20, 1) == 1


def test_priest_slots_get_wisdom_bonus_only_where_the_level_is_open():
    role = {'slots': 'MXSPLPRS', 'wis': 17}
    tables = {'slots': {'MXSPLPRS': {'1': [1, 0, 0], '3': [2, 1, 0]}}, 'wis': {'17': [2, 2, 1]}}
    assert party.spell_slots(tables, role, 4) == [4, 3]
    assert party.spell_slots(tables, {'slots': 'MXSPLPRS', 'wis': 17},
                             0) == []
    assert party.spell_slots(tables, {'slots': None}, 9) is None


def test_bracers_only_when_better_than_the_armour():
    data = {'items': {
        'PLATE': {'kind': 'armor', 'name': 'Plate', 'acBase': 3, 'enchant': 0},
        'BRAC': {'kind': 'protection', 'name': 'Bracers', 'slot': 'bracers', 'acBase': 6, 'enchant': 0},
        'BRAC4': {'kind': 'protection', 'name': 'Bracers AC 4', 'slot': 'bracers', 'acBase': 4, 'enchant': 0}}}
    pool = {'PLATE': {'p': 1, 'copies': 1, 'store': False}, 'BRAC': {'p': 1, 'copies': 1, 'store': False},
            'BRAC4': {'p': 1, 'copies': 1, 'store': False}}
    fighter = party.ROLES['fighter']
    gear = party.equip(data, {'weapprof': {}}, party.Picker(data, {}, pool, True), fighter)
    assert gear == {'armor': 'PLATE'}
    mage = party.ROLES['mage']
    gear = party.equip(data, {'weapprof': {}}, party.Picker(data, {}, pool, True), mage)
    assert gear == {'bracers': 'BRAC4'}


def test_best_gear_takes_store_stock_as_it_is():
    data = {'items': {'RING': {'kind': 'protection', 'name': 'Ring'}, 'PLATE': {'kind': 'armor', 'name': 'Plate'}},
            'sources': [['RING', 'BG1:1', 'store', 'BG3202', 'HIGHHEDG', 1, 1.0, 'BG1:1'],
                        ['PLATE', 'BG1:1', 'store', 'BG3301', 'TAERUM', -1, 1.0, 'BG1:1'],
                        ['PLATE', 'BG1:1', 'container', 'BG3301', 'Chest', 1, 1.0, 'BG1:1']]}
    pool = party.gear_pool(data, 'BG1:1')
    assert pool['RING'] == {'p': 0.0, 'copies': 0.0, 'store': True, 'stock': 1}
    best = party.Picker(data, {}, pool, False)
    assert best.left == {'RING': 1, 'PLATE': 10 ** 6}  # one ring on the shelf, not one per party member
    assert party.Picker(data, {}, pool, True).left == {'PLATE': 1}  # typical gear is found, not bought


def test_hidden_joke_rewards_are_never_typical_gear():
    data = {'items': {'SECRET05': {'kind': 'armor', 'name': 'Big Metal Unit'}},
            'sources': [['SECRET05', 'ToB:21', 'dialog', 'AR5502', 'AMSMITH.DLG', 1, 1.0, 'ToB:21']]}
    assert 'SECRET05' not in party.gear_pool(data, 'ToB:21', usual=True)
    assert party.gear_pool(data, 'ToB:21')['SECRET05']['p'] == 1.0


def test_mages_wear_robes_only_and_usability_bits_hold():
    robe = {'kind': 'armor', 'name': 'Robe of the Good Archmagi', 'usability': 0}
    plate = {'kind': 'armor', 'name': 'Plate Mail', 'usability': THIEF}
    assert party.usable(robe, party.ROLES['mage'])
    assert not party.usable(plate, party.ROLES['mage'])
    assert not party.usable(plate, party.ROLES['thief'])
    assert party.usable(plate, party.ROLES['fighter'])


# --- regions --------------------------------------------------------------------------------------------------


def test_regions_are_consistent():
    order = regions.STAGE_ORDER
    assert [s[0] for s in regions.STAGES] == sorted(order, key=order.get)
    for table in (regions.REGIONS, regions.TYPICAL):
        for area, (stage_id, reason) in table.items():
            assert stage_id in order and reason, area
    for area, (usual, _) in regions.TYPICAL.items():
        if area in regions.REGIONS:  # interiors take their gate from the area that leads in
            assert order[usual] > order[regions.REGIONS[area][0]], area
    for prefix, gate, usual, reason in regions.PREFIX_REGIONS:
        assert gate in order and (usual is None or order[usual] >= order[gate]) and reason, prefix
    caps = [s[4] for s in regions.STAGES]
    assert caps == sorted(caps)


def test_parse_stage_and_prefixes():
    assert regions.parse_stage('3') == 'BG1:3'
    assert regions.parse_stage('sod9') == 'SoD:9'
    assert regions.parse_stage('SoA:14') == 'SoA:14'
    assert regions.parse_stage('15') == 'SoA:15'
    assert regions.parse_stage('nope') is None
    assert regions.prefix_region('AR1607')[0] == 'AR1607'  # the longer prefix wins over AR16...
    assert regions.prefix_region('AR1512')[0] == 'AR15'
    assert regions.outside('OH8100') and regions.outside('tu0015') and not regions.outside('OH5100')
