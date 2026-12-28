"""Install the bgse component into a synthetic game with SCS-like scripts.

WeiDU's result must match tools/hook_rule.py block for block; scripts the rule leaves alone
must keep their exact bytes; reinstall and uninstall must be clean.
"""
import os
import re
import shutil
import struct
import subprocess
from collections import Counter
from pathlib import Path

import pytest

from tools import build_runtime, hook_rule
from tools.ie_resources import parse_cre, parse_eff, parse_itm, parse_spl

ROOT = Path(__file__).resolve().parents[2]
FIXTURES = ROOT / 'tests/fixtures/hook'
HOOKED = {'B-HKMAG': ('mage', 7), 'B-HKPRI': ('priest', 2), 'B-HKRNG': ('fighter', 0),
          'B-HKMON': ('monster', 9), 'B-HKTHF': ('fighter', 3), 'B-HKFEN': ('monster', 0), 'B-HKPRP': ('mage', 0),
          'B-HKEXT': ('monster', 6), 'B-HKGAT': ('priest', 0)}
UNTOUCHED = ('B-HKNOA', 'B-HKOLD', 'B-HKCST', 'B-HKNON', 'B-HKVAN', 'B-HKTLX', 'B-HKPLT', 'B-HKSWP')
# Scripts that are not SCS's and that a creature carries: a fight script in a creature file's slot (with a talk
# script that does not fight, B-HKPLT), one only an area's actor names and one only a creature stored in the area
# names. And the fight scripts the game gives a creature while it plays: one a script's ChangeAIScript names (in an
# ActionOverride, in B-HKSWP, which does not fight and names the talk script B-HKPLT too), one a dialogue's
# ChangeAIScript names, and ones the effect that sets a script (opcode 82) names in a spell, an effect file and a
# creature's own effects (RUNTIME). They get the engine's own hook. The fight scripts nobody carries (B-HKNON and
# others above) do not.
RUNTIME = ('B-HKCHG', 'B-HKDLG', 'B-HKSPL', 'B-HKEFF', 'B-HKCRE')
OWN = ('B-HKGEN', 'B-HKACT', 'B-HKEMB') + RUNTIME
# The files that give those scripts while the game plays: the dialogue, the spell, the effect file and the creature.
RUNTIME_FILES = ('b-hksay.dlg', 'b-hkmis.spl', 'b-hkimg.eff', 'b-hksim.cre')
OWN_CREATURE = ('B-HKGNL', ['B-HKPLT', '', 'B-HKGEN', '', ''])
OWN_AREA = ('B-HKARE', ['', '', 'B-HKACT', '', '', ''], ['', 'B-HKEMB', '', '', ''])
# The fake game's spells that move their caster: the monster's chase and jump spells, and a
# creature's own innate teleport.
TELEPORTS = frozenset({'B-HKFIT', 'INNATE_FIEND_TELEPORT', 'B-HKBLK'})
# The fake game's spells that make their target invisible, as the scripts name them: the thief's
# b-hksil, SPWI206 by number (SPELL.IDS lacks it) and Improved Invisibility by name; the fiend's
# wizard invisibility b-hkinv and its innate ones b-hkshd (improved, with a recharge of its own) and
# b-hketh. The innate ones as the scripts name them, the resrefs of the spells they name, and the
# game's timer names.
HIDES = {'B-HKSIL': 'plain', '2206': 'plain', 'WIZARD_IMPROVED_INVISIBILITY': 'improved', 'B-HKINV': 'plain',
         'B-HKSHD': 'improved', 'B-HKETH': 'plain'}
INNATES = frozenset({'B-HKSIL', 'B-HKSHD', 'B-HKETH'})
RESREFS = {'2206': 'SPWI206', 'WIZARD_IMPROVED_INVISIBILITY': 'SPWI405', 'WIZARD_BLUR': 'SPWI201'}
GTIMES = {'ONE_ROUND': 6, 'TWO_ROUNDS': 12}
# The fake game's spell that takes its target out of the game (opcode 68 at its caster), as the exit
# script casts it at itself: b-hkgon, as SCS's Dryad Teleport and dw#mfesc. Its b-hkheal only heals.
VANISH = frozenset({'B-HKGON'})
# Creatures: one whose script teleports by script and that has no teleport of its own (the innate
# goes to it), one that has its own, and one whose scripts do not teleport.
CREATURES = {'B-HKFND': (['', 'B-HKMON', '', '', ''], ['B-HKPOW']),
             'B-HKFN2': (['B-HKMON', '', '', '', ''], ['B-HKBLK']),
             'B-HKMGC': (['B-HKMAG', '', '', '', ''], [])}
# Thieves (scripts, class, three class levels, kit, Hide in Shadows, Move Silently, script name): ones
# whose script makes them invisible for free (a thief, an assassin with more Hide in Shadows than its
# level gives, a fighter/thief by its thief level and a shadowdancer), and ones that keep their skills
# (a joinable NPC, a fighter and a thief whose scripts do not do that).
THIEVES = {'B-HKTH1': (['', 'B-HKTHF', '', '', ''], 4, (9, 0, 0), 0x4000, 10, 50, 'HKTH1'),
           'B-HKTH2': (['B-HKTHF', '', '', '', ''], 4, (9, 0, 0), 0x400A, 75, 0, 'HKTH2'),
           'B-HKTH3': (['', '', 'B-HKTHF', '', ''], 9, (10, 7, 0), 0, 5, 5, ''),
           'B-HKTH4': (['', 'B-HKTHF', '', '', ''], 4, (5, 0, 0), 0x4021, 0, 0, 'HKTH4'),
           'B-HKNPC': (['', 'B-HKTHF', '', '', ''], 4, (9, 0, 0), 0, 10, 10, 'B-HKNPC'),
           'B-HKWAR': (['', 'B-HKTHF', '', '', ''], 2, (9, 0, 0), 0, 0, 0, 'HKWAR'),
           'B-HKTHN': (['', 'B-HKMAG', '', '', ''], 4, (9, 0, 0), 0, 0, 0, 'HKTHN')}
# Fiends whose script makes them invisible for free (scripts, memorized innates, class, three class
# levels, script name): one that gets every gift, one with an innate Improved Invisibility of its own, a
# thief and a joinable NPC.
FIENDS = {'B-HKFE1': (['', '', 'B-HKFEN', '', ''], [], 0, (0, 0, 0), 'HKFE1'),
          'B-HKFE2': (['B-HKFEN', '', '', '', ''], ['B-HKSHD'], 0, (0, 0, 0), 'HKFE2'),
          'B-HKFE3': (['', 'B-HKFEN', '', '', ''], [], 4, (7, 0, 0), 'HKFE3'),
          'B-HKFE4': (['', '', 'B-HKFEN', '', ''], [], 0, (0, 0, 0), 'B-HKFE4')}
PARTY = frozenset({'B-HKNPC', 'B-HKFE4'})
# The fake game's thief skill tables, as hook_rule.hide_skill reads them: THIEFSKL.2DA names its
# columns in another order than the game's, KITLIST.2DA's first row lacks its last columns.
POINTS = {'THIEF': (40, 25), 'ASSASIN': (40, 10), 'SHADOWDANCER': (30, 20), 'FIGHTER_THIEF': (40, 25)}
KITS = {0x400A: 'ASSASIN', 0x4021: 'SHADOWDANCER'}
TABLES = {
    'THIEFSKL': ('2DA V1.0\n0\n               LEVEL_POINTS   START_POINTS\nTHIEF          25             40\n'
                 'ASSASIN        10             40\nSHADOWDANCER   20             30\nFIGHTER_THIEF  25             40\n'),
    'KITLIST': ('2DA V1.0\n*\n     ROWNAME       LOWER  MIXED  HELP  ABILITIES  PROFICIENCY  UNUSABLE  CLASS  KITIDS\n'
                '0    RESERVE       *      *      *     *          *            *\n'
                '10   ASSASIN       1      2      3     CLABTH02   *            0         4      0x0000400A\n'
                '33   SHADOWDANCER  1      2      3     CLABTH04   *            0         4      0x00004021\n'),
    'PDIALOG': ('2DA V1.0\n***\n         POST_DIALOG_FILE  JOIN_DIALOG_FILE\nB-HKNPC  B-HKNPCP          B-HKNPCJ\n'
                'B-HKFE4  B-HKFE4P          B-HKFE4J\n'),
}

# Authored synthetic identifiers with the signature shapes the fixtures use.
TRIGGER = """IDS V1.0
0x0002 Heard(O:Object*,I:ID*)
0x4001 Global(S:Name*,S:Area*,I:Value*)
0x4002 GlobalGT(S:Name*,S:Area*,I:Value*)
0x4003 GlobalTimerExpired(S:Name*,S:Area*)
0x4004 GlobalTimerNotExpired(S:Name*,S:Area*)
0x4005 See(O:Object*)
0x4006 HaveSpell(I:Spell*Spell)
0x4007 HaveSpellRES(S:Spell*)
0x4008 HasItem(S:ResRef*,O:Object*)
0x4009 False()
0x400A True()
0x400B ActionListEmpty()
0x400C CheckStatGT(O:Object*,I:Value*,I:StatNum*Stats)
0x400D INI(S:Name*,I:Number*)
0x400E HPPercentLT(O:Object*,I:Hit Points*)
0x400F Die()
0x4010 Range(O:Object*,I:Range*)
0x4011 Detect(O:Object*)
0x4012 OpenState(O:Object*,I:Open*Boolean)
0x4013 Allegiance(O:Object*,I:Allegiance*EA)
0x4014 GlobalLT(S:Name*,S:Area*,I:Value*)
0x4015 CheckSpellState(O:Object*,I:State*SplState)
0x4016 HPLT(O:Object*,I:Hit Points*)
0x4017 NumTimesTalkedTo(I:Num*)
0x4018 NumTimesTalkedToGT(I:Num*)
0x4019 AttackedBy(O:Object*,I:Style*AStyles)
0x401A Exists(O:Object*)
0x401B DifficultyGT(I:Amount*Difflev)
0x401C Difficulty(I:Amount*Difflev)
0x401D Dead(S:Name*)
0x401E NearLocation(O:Object*,I:PointX*,I:PointY*,I:Range*)
0x401F AreaCheck(S:ResRef*)
0x4020 StateCheck(O:Object*,I:State*State)
0x4021 Name(S:Name*,O:Object*)
0x4022 HitBy(O:Object*,I:DamageType*)
0x40E0 NextTriggerObject(O:Object*)
0x4089 OR(I:OrCount*)
"""
ACTION = """IDS V1.0
0 NoAction()
1 SetGlobal(S:Name*,S:Area*,I:Value*)
2 SetGlobalTimer(S:Name*,S:Area*,I:Time*GTimes)
3 IncrementGlobal(S:Name*,S:Area*,I:Value*)
4 Continue()
5 Spell(O:Target*,I:Spell*Spell)
6 ForceSpell(O:Target,I:Spell*Spell)
7 ForceSpellRES(S:RES*,O:Target)
8 ReallyForceSpellRES(S:RES*,O:Target)
9 RemoveSpell(I:Spell*Spell)
10 GiveItemCreate(S:ResRef*,O:Object*,I:Usage1*,I:Usage2*,I:Usage3*)
11 DestroyItem(S:ResRef*)
12 ApplySpellRES(S:RES*,O:Target)
13 Turn()
14 RandomWalkContinuous()
15 RunAwayFromNoLeaveArea(O:Creature*,I:Time*)
16 ClearActions(O:Object*)
17 AttackReevaluate(O:Target*,I:ReevaluationPeriod*)
18 UseItem(S:Object*,O:Target*)
19 CreateCreatureObject(S:ResRef*,O:Object*,I:Usage1*,I:Usage2*,I:Usage3*)
20 DestroySelf()
21 Enemy()
22 SpellNoDec(O:Target*,I:Spell*Spell)
23 SpellNoDecRES(S:RES*,O:Target*)
24 ApplySpell(O:Target,I:Spell*Spell)
25 MoveToObject(O:Object*)
26 SetInterrupt(I:State*Boolean)
27 OpenDoor(O:Object*)
28 ReallyForceSpell(O:Target*,I:Spell*Spell)
29 RemoveSpellRES(S:Spell*)
30 DisplayStringHead(O:Object*,I:StrRef*)
31 SetGlobalTimerRandom(S:Name*,S:Area*,I:Min*,I:Max*)
32 DropInventory()
33 CreateVisualEffectObject(S:DialogFile*,O:Target*)
34 SmallWait(I:Time*)
35 StartCutSceneMode()
36 EndCutSceneMode()
37 Dialog(O:Object*)
38 StartDialogNoSet(O:Object*)
39 CutSceneId(O:Object*)
40 MoveViewPoint(P:Target*,I:ScrollSpeed*Scroll)
41 Wait(I:Time*)
42 StartDialogue(S:DialogFile*,O:Target*)
43 MoveToPoint(P:Point*)
44 ClearAllActions()
45 StartCutSceneEx(S:Cutscene*,I:CheckTriggers*Boolean)
46 JumpToPoint(P:Target*)
47 EscapeArea()
48 CreateCreature(S:NewObject*,P:Location*,I:Face*Dir)
49 FaceObject(O:Object*)
50 StartDialogNoSetInterrupt(O:Object*)
51 ChangeAIScript(S:ScriptFile*,I:Level*)
52 ActionOverride(O:Actor*,A:Action*)
53 FadeToColor(P:Point*,I:Blue*)
54 FadeFromColor(P:Point*,I:Blue*)
55 AttackOneRound(O:Target*)
56 MoveToPointNoInterrupt(P:Point*)
57 StartDialog(S:DialogFile*,O:Target*)
"""
IDS = {
    'STATE': 'IDS V1.0\n0x80000000 STATE_CONFUSED\n0x2000 STATE_CHARMED\n0xfc0 STATE_REALLY_DEAD\n',
    'OBJECT': ('IDS V1.0\n0 Nothing\n1 Myself\n10 LastAttackerOf\n12 NearestEnemyOf\n18 LastSeenBy\n20 LastHeardBy\n21 Player1\n22 Player2\n'
               '14 Nearest\n23 Player3\n24 Player4\n25 Player5\n26 Player6\n40 NearestDoor\n'),
    'DIFFLEV': 'IDS V1.0\n1 EASIEST\n2 EASY\n3 NORMAL\n4 HARD\n5 HARDEST\n',
    'DIR': 'IDS V1.0\n0 S\n5 NW\n',
    'GTIMES': 'IDS V1.0\n6 ONE_ROUND\n',
    'EA': 'IDS V1.0\n0 ANYONE\n2 PC\n30 GOODCUTOFF\n128 NEUTRAL\n255 ENEMY\n',
    'ASTYLES': 'IDS V1.0\n0 DEFAULT\n',
    'GENERAL': 'IDS V1.0\n0 ANYONE\n1 HUMANOID\n',
    'RACE': 'IDS V1.0\n0 ANYONE\n',
    'CLASS': 'IDS V1.0\n0 ANYONE\n',
    'SPECIFIC': 'IDS V1.0\n0 ANYONE\n',
    'GENDER': 'IDS V1.0\n0 ANYONE\n',
    'ALIGN': 'IDS V1.0\n0 ANYONE\n',
    'SPELL': ('IDS V1.0\n1308 CLERIC_INVISIBILITY_PURGE\n2101 WIZARD_MAGIC_MISSILE\n2102 WIZARD_MIRROR_IMAGE\n'
              '2201 WIZARD_BLUR\n2405 WIZARD_IMPROVED_INVISIBILITY\n2420 WIZARD_ORACLE\n2525 WIZARD_DIMENSION_DOOR\n'
              '2987 DOPPLEGANGER_CHANGE_DEFAULT_LESSER\n2988 DOPPLEGANGER_CHANGE_DEFAULT\n'
              '3101 DEMILICH_TRAP_SOUL\n3159 INNATE_FIEND_TELEPORT\n'),
    'STATS': 'IDS V1.0\n18 RESISTMAGIC\n200 WIZARD_IMPROVED_ALACRITY\n',
    'BOOLEAN': 'IDS V1.0\n0 FALSE\n1 TRUE\n',
    'SCROLL': 'IDS V1.0\n0 INSTANT\n',
    'SPLSTATE': 'IDS V1.0\n12 CONTINGENCY_TRIGGERED\n',
}


def _weidu() -> Path:
    binary = Path(os.environ.get('BGSE_WEIDU', ROOT / '.work/task6/effective-pilot-20260927/weidu.exe'))
    assert binary.is_file(), f'WeiDU binary missing: {binary} (set BGSE_WEIDU)'
    return binary


def _tlk(strings) -> bytes:
    """A TLK V1 file with these strings, from index 0."""
    entries, data = bytearray(), bytearray()
    for text in strings:
        raw = text.encode('ascii')
        entries += struct.pack('<H8sIIII', 1 if raw else 0, b'', 0, 0, len(data), len(raw))
        data += raw
    return b'TLK V1  ' + struct.pack('<HII', 0, len(strings), 0x12 + len(entries)) + bytes(entries) + bytes(data)


def _tlk_text(data: bytes, index: int) -> str:
    count, start = struct.unpack_from('<II', data, 0x0A)
    assert 0 <= index < count, (index, count)
    offset, length = struct.unpack_from('<II', data, 0x12 + 0x1A * index + 0x12)
    return data[start + offset:start + offset + length].decode('utf-8')


def _spl(spell_type: int, name: int = 0xFFFFFFFF, description: int = 0xFFFFFFFF, opcode: int = 124, target: int = 1,
         parameter2: int = 0, speed: int = 1, extra=()) -> bytes:
    """A spell with one ability aimed at a point that moves its caster there (opcode 124 on the
    caster): an innate (type 4) or a wizard spell (type 1) such as SCS's scripted teleport. Another
    opcode, target and parameter 2 make another spell, such as an invisibility (opcode 20); its casting
    speed, and more effects after that one ((opcode, target, parameter 2, timing, duration, resource)
    each)."""
    header = bytearray(0x72)
    header[:8] = b'SPL V1  '
    struct.pack_into('<II', header, 0x08, name, 0xFFFFFFFF)
    struct.pack_into('<H', header, 0x1C, spell_type)
    struct.pack_into('<I', header, 0x34, 1 if spell_type == 4 else 4)
    struct.pack_into('<I', header, 0x50, description)
    struct.pack_into('<IHIHH', header, 0x64, 0x72, 1, 0x9A, 0, 0)
    ability = bytearray(0x28)
    ability[0] = 1
    struct.pack_into('<H', ability, 0x02, 4 if spell_type == 4 else 2)
    ability[0x0C] = 4
    struct.pack_into('<HHH', ability, 0x0E, 200, 1, speed)
    struct.pack_into('<HH', ability, 0x1E, 1 + len(extra), 0)
    struct.pack_into('<H', ability, 0x26, 1)
    effects = [(opcode, target, parameter2, 1, 0, '')] + list(extra)
    return bytes(header + ability) + b''.join(
        struct.pack('<HBBiIBBIBB8siiIiI', op, aim, 0, 0, p2, timing, 0, duration, 100, 0, res.encode('ascii'), 0, 0, 0, 0, 0)
        for op, aim, p2, timing, duration, res in effects)


def _cre(scripts, memorized, cls=0, levels=(0, 0, 0), kit=0, hide=0, silent=0, name='') -> bytes:
    """A creature with these scripts (override, class, race, general and default slot) and these
    innate spells known and memorized, no items or effects, and the memorization levels a real
    creature has (seven priest, nine wizard, one innate); with its class, three class levels, kit (the
    high word, as KIT.IDS numbers it), Hide in Shadows, Move Silently and script name."""
    head = bytearray(0x2D4)
    head[:8] = b'CRE V1.0'
    struct.pack_into('<II', head, 0x08, 0xFFFFFFFF, 0xFFFFFFFF)
    for i, script in enumerate(scripts):
        head[0x248 + 8 * i:0x250 + 8 * i] = script.encode('ascii').ljust(8, b'\0')
    head[0x45], head[0x68], head[0x273] = hide, silent, cls
    head[0x234:0x237] = bytes(levels)
    struct.pack_into('<HH', head, 0x244, 0, kit)
    head[0x280:0x2A0] = name.encode('ascii').ljust(32, b'\0')
    known = b''.join(s.encode('ascii').ljust(8, b'\0') + struct.pack('<HH', 0, 2) for s in memorized)
    levels = [(level, 0) for level in range(7)] + [(level, 1) for level in range(9)] + [(0, 2)]
    info = b''.join(struct.pack('<HHHHII', level, len(memorized) if kind == 2 else 0,
                                len(memorized) if kind == 2 else 0, kind, 0, len(memorized) if kind == 2 else 0)
                    for level, kind in levels)
    spells = b''.join(s.encode('ascii').ljust(8, b'\0') + struct.pack('<I', 1) for s in memorized)
    slots = struct.pack('<40H', *([0xFFFF] * 38 + [0, 0]))
    at = 0x2D4
    struct.pack_into('<II', head, 0x2A0, at, len(memorized))
    struct.pack_into('<II', head, 0x2A8, at + len(known), len(levels))
    struct.pack_into('<II', head, 0x2B0, at + len(known) + len(info), len(memorized))
    end = at + len(known) + len(info) + len(spells)
    struct.pack_into('<III', head, 0x2B8, end, end + len(slots), 0)
    struct.pack_into('<II', head, 0x2C4, end + len(slots), 0)
    return bytes(head) + known + info + spells + slots


def _are(actor_scripts, stored_scripts) -> bytes:
    """An area with one actor: its six script slots (override, general, class, race, default, specific) and
    a creature stored in the area with its own five."""
    head, actor = bytearray(0x11C), bytearray(0x110)
    head[:8] = b'AREAV1.0'
    for i, script in enumerate(actor_scripts):
        actor[0x50 + 8 * i:0x58 + 8 * i] = script.encode('ascii').ljust(8, b'\0')
    stored = _cre(stored_scripts, [])
    struct.pack_into('<IH', head, 0x54, len(head), 1)
    struct.pack_into('<II', actor, 0x88, len(head) + len(actor), len(stored))
    return bytes(head) + bytes(actor) + stored


def _dlg(actions) -> bytes:
    """A dialogue with one state whose one reply runs each of these action texts in turn and ends it."""
    transitions = len(actions)
    head = bytearray(0x34)
    head[:8] = b'DLG V1.0'
    state_at = len(head)
    transition_at = state_at + 0x10
    action_at = transition_at + 0x20 * transitions
    text_at = action_at + 8 * len(actions)
    struct.pack_into('<IIIIIIIIIII', head, 0x08, 1, state_at, transitions, transition_at, 0, 0, 0, 0,
                     action_at, len(actions), 0)
    state = struct.pack('<IIIi', 0, 0, transitions, -1)
    replies = b''.join(struct.pack('<IIIII8sI', 0x4 | 0x8, 0, 0, 0, i, b'', 0) for i in range(len(actions)))
    texts = [a.encode('ascii') for a in actions]
    table, at = bytearray(), text_at
    for text in texts:
        table += struct.pack('<II', at, len(text))
        at += len(text)
    return bytes(head) + state + replies + bytes(table) + b''.join(texts)


def _eff(opcode: int, resource: str) -> bytes:
    """An effect file (EFF V2.0) with this opcode and resource."""
    data = bytearray(0x110)
    data[:16] = b'EFF V2.0EFF V2.0'
    struct.pack_into('<I', data, 0x10, opcode)
    data[0x30:0x38] = resource.encode('ascii').ljust(8, b'\0')
    return bytes(data)


def _with_effect(creature: bytes, opcode: int, resource: str) -> bytes:
    """The creature with two effects of its own (version 2, 0x108 bytes each, as the EE games keep them)
    after its other parts: an armour bonus first, then one of this opcode and resource, so that the
    installer must step from effect to effect by the version 2 size."""
    data = bytearray(creature)
    first = bytearray(0x108)
    effect = bytearray(0x108)
    struct.pack_into('<I', effect, 0x08, opcode)
    effect[0x28:0x30] = resource.encode('ascii').ljust(8, b'\0')
    data[0x33] = 1
    struct.pack_into('<II', data, 0x2C4, len(data), 2)
    return bytes(data + first + effect)


def _spells(data: bytes, table: int):
    """(resref, two words) of a creature's known (0x2A0) or memorized (0x2B0) spells."""
    offset, count = struct.unpack_from('<II', data, table)
    return [(data[offset + 12 * i:offset + 12 * i + 8].rstrip(b'\0').decode('ascii').upper(),
             struct.unpack_from('<HH', data, offset + 12 * i + 8)) for i in range(count)]


def _fake_game(root: Path, eeex: bool = True, lua_trigger: bool = True, fiend_teleport: bool = True,
               times=None, game=None) -> None:
    (root / 'data').mkdir(parents=True)
    (root / 'override').mkdir()
    (root / 'lang/en_us').mkdir(parents=True)
    trigger = TRIGGER + '0x410E EEex_LuaTrigger(S:Chunk*)\n'
    action = ACTION + '472 EEex_LuaAction(S:Chunk*)\n'
    gtimes = 'IDS V1.0\n' + ''.join(f'{seconds} {name}\n' for name, seconds in (times or GTIMES).items())
    resources = [('TRIGGER', trigger), ('ACTION', action)] + sorted({**IDS, 'GTIMES': gtimes}.items())
    markers = {None: (), 'bgee': ('OH1000',), 'bg2ee': ('OH6000',), 'eet': ('OH1000', 'OH6000')}[game]
    resources.extend((name, 'AREAV1.0') for name in markers)
    if game == 'eet':
        (root / 'override/eet.flag').write_bytes(b'EET')
    table_offset = 0x14
    payload_offset = table_offset + len(resources) * 0x10
    payload, entries = bytearray(), bytearray()
    for index, (name, text) in enumerate(resources):
        data = text.encode('ascii')
        entries += struct.pack('<IIIHH', index, payload_offset + len(payload), len(data), 1010 if name in markers else 1008, 0)
        payload += data
    bif = b'BIFFV1  ' + struct.pack('<III', len(resources), 0, table_offset) + entries + payload
    (root / 'data/bgse-test.bif').write_bytes(bif)
    bif_name = b'data\\bgse-test.bif\x00'
    bif_offset, res_offset = 0x18, 0x18 + 0x0C
    name_offset = res_offset + len(resources) * 0x0E
    key = b'KEY V1  ' + struct.pack('<IIII', 1, len(resources), bif_offset, res_offset)
    key += struct.pack('<IIHH', len(bif), name_offset, len(bif_name), 0)
    for index, (name, _) in enumerate(resources):
        key += struct.pack('<8sHI', name.encode('ascii').ljust(8, b'\x00'), 1010 if name in markers else 1008, index)
    (root / 'chitin.key').write_bytes(key + bif_name)
    tlk = _tlk(['', 'Its description', 'Fiendish Teleport'])
    (root / 'dialog.tlk').write_bytes(tlk)
    (root / 'lang/en_us/dialog.tlk').write_bytes(tlk)
    if eeex:
        (root / 'override/M___EEex.lua').write_text('-- synthetic EEex marker\n', encoding='ascii')
    # The chase's scripted teleport (a wizard spell, as SCS's dw#fitel), a creature's own innate
    # teleport and, in a game that has it, the game's fiend teleport with its own name.
    (root / 'override/B-HKFIT.SPL').write_bytes(_spl(1))
    (root / 'override/B-HKBLK.SPL').write_bytes(_spl(4))
    if fiend_teleport:
        (root / 'override/SPIN159.SPL').write_bytes(_spl(4, name=2, description=1))
    # The thief's free invisibility on itself, the game's Invisibility on its target and Improved
    # Invisibility (parameter 2 is 1, slower than a gift may be), and the game's Blur, which ends an
    # earlier Blur (opcode 321 names itself). The fiend's wizard invisibility on itself, and its innate
    # ones: an Improved Invisibility that recharges by itself (172 and a delayed 171 name it) and a plain
    # one.
    (root / 'override/B-HKSIL.SPL').write_bytes(_spl(4, opcode=20, target=1))
    (root / 'override/SPWI206.SPL').write_bytes(_spl(1, opcode=20, target=2, speed=3))
    (root / 'override/SPWI405.SPL').write_bytes(_spl(1, opcode=20, target=2, parameter2=1, speed=4))
    (root / 'override/SPWI201.SPL').write_bytes(_spl(1, opcode=65, target=2, extra=[(321, 2, 0, 1, 0, 'SPWI201')]))
    (root / 'override/B-HKINV.SPL').write_bytes(_spl(1, opcode=20, target=1))
    (root / 'override/B-HKSHD.SPL').write_bytes(_spl(4, opcode=20, target=1, parameter2=1, extra=[
        (172, 1, 0, 1, 0, 'B-HKSHD'), (171, 1, 0, 4, 30, 'B-HKSHD')]))
    (root / 'override/B-HKETH.SPL').write_bytes(_spl(4, opcode=20, target=1))
    # The exit script's vanishing spell (Unsummon at the caster) and its heal on itself.
    (root / 'override/B-HKGON.SPL').write_bytes(_spl(1, opcode=68, target=2))
    (root / 'override/B-HKHEAL.SPL').write_bytes(_spl(1, opcode=17, target=1))
    for name, (scripts, memorized) in CREATURES.items():
        (root / f'override/{name}.CRE').write_bytes(_cre(scripts, memorized))
    for name, (scripts, cls, levels, kit, hide, silent, script_name) in THIEVES.items():
        (root / f'override/{name}.CRE').write_bytes(_cre(scripts, [], cls, levels, kit, hide, silent, script_name))
    for name, (scripts, memorized, cls, levels, script_name) in FIENDS.items():
        (root / f'override/{name}.CRE').write_bytes(_cre(scripts, memorized, cls, levels, name=script_name))
    (root / f'override/{OWN_CREATURE[0]}.CRE').write_bytes(_cre(OWN_CREATURE[1], []))
    (root / f'override/{OWN_AREA[0]}.ARE').write_bytes(_are(OWN_AREA[1], OWN_AREA[2]))
    # The game gives creatures fight scripts while it plays: a dialogue's reply (with the spacing and case a
    # hand-written one has, beside an action that names no script), a spell's and an effect file's effect that
    # sets a creature's script (opcode 82), and a creature's own such effect.
    (root / 'override/B-HKSAY.DLG').write_bytes(_dlg(['SetGlobal("B-HKSWAP","GLOBAL",1)',
                                                     'ChangeAIScript( "b-hkdlg" ,0)']))
    (root / 'override/B-HKMIS.SPL').write_bytes(_spl(1, opcode=17, target=1, extra=[(82, 2, 0, 1, 0, 'B-HKSPL')]))
    (root / 'override/B-HKIMG.EFF').write_bytes(_eff(82, 'B-HKEFF'))
    (root / 'override/B-HKSIM.CRE').write_bytes(_with_effect(_cre(['', '', '', '', ''], []), 82, 'B-HKCRE'))
    for name, text in TABLES.items():
        (root / f'override/{name}.2DA').write_text(text, encoding='ascii')
    (root / 'fixture').mkdir()
    for path in FIXTURES.glob('*.baf'):
        shutil.copy(path, root / 'fixture' / path.name)
    compile_list = '\n'.join(f'COMPILE ~fixture/{p.name}~' for p in sorted(FIXTURES.glob('*.baf')))
    (root / 'fixture/fixture.tp2').write_text(
        'BACKUP ~fixture/backup~\nAUTHOR ~BGSE test~\nBEGIN ~synthetic SCS-like scripts~\n' + compile_list + '\n',
        encoding='ascii')
    _run(root, 'fixture/fixture.tp2', '--force-install-list', '0')
    if not lua_trigger:
        # A game whose TRIGGER.IDS lacks the EEex symbol (the fixtures were compiled before).
        (root / 'override/TRIGGER.IDS').write_text(TRIGGER, encoding='ascii')
    shutil.copytree(ROOT / 'bgse', root / 'bgse', ignore=shutil.ignore_patterns('backup'))


def _invoke(root: Path, *args: str) -> subprocess.CompletedProcess[str]:
    cmd = [str(_weidu()), *args, '--language', '0', '--use-lang', 'en_US',
           '--no-exit-pause', '--quick-log', '--noautoupdate']
    return subprocess.run(cmd, cwd=root, text=True, encoding='utf-8', errors='replace',
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, timeout=120, check=False)


def _run(root: Path, *args: str) -> str:
    result = _invoke(root, *args)
    assert result.returncode == 0, result.stdout
    return result.stdout


def _install(root: Path, *selection: str) -> str:
    return _run(root, 'bgse/setup-bgse.tp2', *selection)


def _snapshot(root: Path) -> dict[str, bytes]:
    return {p.relative_to(root).as_posix().casefold(): p.read_bytes()
            for p in (root / 'override').rglob('*') if p.is_file()}


def _decompile(root: Path, names) -> dict[str, str]:
    out = root / 'decompiled'
    shutil.rmtree(out, ignore_errors=True)
    out.mkdir()
    result = subprocess.run([str(_weidu()), '--game', str(root), '--use-lang', 'en_us', '--noautoupdate', '--no-exit-pause',
                             '--out', str(out), *[str(root / 'override' / f'{n}.bcs') for n in names]],
                            cwd=root, text=True, encoding='utf-8', errors='replace',
                            stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            timeout=120, check=False)
    assert result.returncode == 0, result.stdout
    return {p.stem.upper(): p.read_text(encoding='latin-1').replace('\r', '') for p in out.glob('*.baf')}


def _creatures():
    """Every fake creature: (scripts, memorized innates, class, script name)."""
    out = {name: (scripts, memorized, 0, '') for name, (scripts, memorized) in CREATURES.items()}
    out.update({name: (scripts, [], cls, script_name) for name, (scripts, cls, *_, script_name) in THIEVES.items()})
    out.update({name: (scripts, memorized, cls, script_name)
                for name, (scripts, memorized, cls, _, script_name) in FIENDS.items()})
    return out


def _expected_gifts(originals, times=None):
    """What each creature gets for its scripts' free invisibility, as tools/hook_rule.py says: each
    grant's resref and how often (the most of two gifts of one name)."""
    gifts_of = {name.lower(): hook_rule.script_gifts(text, HIDES, INNATES, times or GTIMES)
                for name, text in originals.items()}
    out = {}
    for name, (scripts, memorized, cls, script_name) in _creatures().items():
        own = {HIDES[spell] for spell in memorized if spell in INNATES and spell in HIDES}
        grants = {}
        for spell, _, charges, recharge in hook_rule.creature_gifts(scripts, gifts_of, cls in hook_rule.THIEF_LEVEL,
                                                                    own, script_name, PARTY):
            resref = RESREFS.get(spell, spell)
            grant = hook_rule.grant_resref(resref, resref in INNATES, recharge)
            grants[grant] = max(grants.get(grant, 0), charges or 1)
        out[name] = grants
    return out


def _check_gifts(before, installed, expected) -> None:
    """Each creature knows its grants as innate abilities and has them memorized as often as expected,
    besides the innate teleport and what it had; one that gets nothing else is left as it was."""
    for name, grants in expected.items():
        old, new = before[f'override/{name.casefold()}.cre'], installed[f'override/{name.casefold()}.cre']
        added = Counter(s for s, _ in _spells(new, 0x2B0)) - Counter(s for s, _ in _spells(old, 0x2B0))
        assert added == Counter(grants) + Counter(['BGSETELE'] if name == 'B-HKFND' else []), name
        for grant in grants:
            assert (grant, (0, 2)) in _spells(new, 0x2A0), (name, grant)
        if not added and new[0x45] == old[0x45] and new[0x68] == old[0x68]:
            assert new == old, name


def _gift_spell(installed, name):
    """A gift's spell: its type, level, ability location and speed, and its effects (opcode, timing,
    duration, resource)."""
    spell = parse_spl(installed[f'override/{name.casefold()}.spl'], name)
    [ability] = spell['abilities']
    return ((spell['spellType'], spell['level'], ability['location'], ability['speed']),
            [(e['opcode'], e['timing'], e['duration'], e['res']) for e in ability['effects']])


CHAPTER7_BOOKS = {
    'SHALDR': ['114 112 112 118 119 119', '224 211 205 212 212 219', '305 312 313 311 302 302',
               '402 414 406 419 408', '501 508 506 522 513', '609 626 611'],
    'GALDOR': ['114 112 118 104', '212 212 201 203 224', '305 312 322 302', '408 406 411 402', '508 503 522'],
    'SEMAJ': ['114 112 112 118 118', '215 224 224 212 212 219', '312 311 321 302 309',
              '408 406 423 407 412', '504 505 522 513 513', '611 624'],
}


def _chapter7_gear(out: Path, edited: bool) -> None:
    for rows in CHAPTER7_BOOKS.values():
        for number in ' '.join(rows).split():
            (out / f'SPWI{number}.SPL').write_bytes(_spl(1, opcode=17))
    for number in '113 109 111 108 101 208 211 203 314 323 318 317 308 416 403 406 512 518 601 603'.split():
        (out / f'SPPR{number}.SPL').write_bytes(_spl(2, opcode=17))
    for name in ['DW#MS4', 'DW#MS11', 'SPCL144', 'SPCL321'] + ([] if edited else ['C0BER#00']):
        (out / f'{name}.SPL').write_bytes(_spl(4, opcode=17))
    for name in ('AROW04 AROW05 AROW06 AROW07 AROW08 AROW10 AROW11 AROW16 POTN09 POTN11 POTN14 POTN18 POTN34 '
                 'POTN35 POTN41 POTN44 POTN45 POTN52 SW1H04 RING07 SW2H05 SCRL2G SCRL5I SCRL07 PLAT02 MISC38'
                 + ('' if edited else ' AROW09')).split():
        (out / f'{name}.ITM').write_bytes(_itm_file())
    fixture = out.parent / 'fixture'
    (fixture / 'RAHVIN.baf').write_text(
        'IF See([PC]) NumTimesTalkedTo(0) THEN RESPONSE #100 SmallWait(2) StartDialogue("rahvin",[PC]) END\n',
        encoding='ascii')
    (fixture / 'DW2RS2GE.baf').write_text('IF True() THEN RESPONSE #100 NoAction() END\n', encoding='ascii')
    (fixture / 'chapter7.tp2').write_text(
        'BACKUP ~fixture/backup-chapter7~\nAUTHOR ~BGSE test~\nBEGIN ~Chapter 7 actors~\n'
        'COMPILE ~fixture/RAHVIN.baf~ ~fixture/DW2RS2GE.baf~\n', encoding='ascii')
    _run(out.parent, 'fixture/chapter7.tp2', '--force-install-list', '0')

    def actor(name, *, items=(), book=None, scripts=(), effects=()):
        if not edited and name in ('GALDOR', 'SEMAJ', 'TAZOK2'):
            items = [*items, ('MAGE01', 5)]
        data = bytearray(_patch_cre(_book_cre(book or {}, items=items, name=name), scripts=scripts))
        if name == 'SAREVO':
            data[0x59:0x64] = bytes([55] * 11)
            struct.pack_into('<I', data, 0x14, 9999)
        if edited:
            # A spell known without a memorized copy, plus a ready spell missing from the known list.
            if name in CHAPTER7_BOOKS:
                known, = struct.unpack_from('<I', data, 0x2A0)
                data[known:known + 8] = b'SPWI999\0'
            data[0x33] = 1
            struct.pack_into('<II', data, 0x2C4, len(data), len(effects))
            for op, p1, p2 in effects:
                effect = bytearray(0x108)
                struct.pack_into('<II4xIII', effect, 8, op, 1, p1, p2, 9)
                data.extend(effect)
        else:
            data = _patch_cre(data, effs=[_fx_v1(op, p1=p1, p2=p2, timing=9) for op, p1, p2 in effects])
        (out / f'{name}.CRE').write_bytes(data)

    for name in ('BELT', 'LIIA'):
        actor(name, effects=[(101, 0, 24), (101, 0, 148)] + ([(101, 0, 128)] if edited else []))
    junk = [('BOW03', None), ('AROW02', None), ('AROW01', None), ('AROW04', None)]
    actor('RAHVIN', items=junk + [('BOW01', 9), ('AROW06', 13), ('AROW07', None)],
          scripts=['DW#GPSHT', 'RAHVIN', '', '', 'DW1RANGE'])
    if not edited:  # No ice arrows on the second installation. Exercise Angelo's fallback.
        actor('CARSTO', items=junk + [('AROW06', None), ('AROW11', None), ('AROW10', None), ('AROW05', 15)])
    actor('SHALDR', items=[('BULL02', None), ('BULL03', None), ('LEAT02', None), ('SLNG02', None)],
          book={(1, 2): ['SPWI205'] * 5, (2, 1): ['DW#MS14' if edited else 'DW#MS8']})
    actor('WUDEI', items=[('LEAT01', None)], book={(0, 6): ['SPPR601', 'SPPR601']})
    actor('HASEO', items=[('PLAT01', None), ('SHLD13A', None), ('HELM01', None), ('POTN09', None),
                          ('SW1H04', None), ('SW1H04', 2), ('SW1H05', 9)],
          book={(2, 1): ['C0KN#S1', 'C0KN#S2', 'C0FIG01']})
    actor('GORF_', items=[('OGRE1', 9)])
    actor('SAREVO', items=[('MAGE06', 4), ('DW#SARR1', 5), ('DW#SARR2', 8), ('DW#SARR3', 3), ('DW#SARR4', 7),
                           ('DW#RND06', 21), ('DW#RND22', 22), ('DW#RND30', 23), ('RING07', None), ('POTN14', 18, 37),
                           ('DW#PTN52', 19), ('POTN52', 20), ('MINHP1', None), ('MISC42', 25)],
          effects=[(233, 4, 93), (233, 2, 113), (233, 1, 109), (86, 25, 0), (98, 2, 3), (208, 10, 0)]
          + ([(233, 4, 0x1005D), (233, 3, 111)] if edited else []))
    actor('GALDOR', items=[('MAGE06', 4), ('WAND07', 18), ('DW#ANGAR', 13), ('DW#ANGAR', 14),
                           ('AROW07', None), ('AROW05', None), ('DW#RND05', 21), ('DW#RND24', 22),
                           ('DW#RND30', 23), ('MAGEAMUL', 6)],
          book={(1, 6): ['SPWI611', 'SPWI613'], (1, 7): ['SPWI711'], (1, 8): ['EXTRA'], (2, 1): ['SPIN105']},
          effects=[(42, 5, 511)])
    actor('SEMAJ', items=[('DART01', None), ('POTN08', None), ('POTN08', None), ('DW#RND24', 21),
                          ('SCRL1G', 18), ('SCRL1Q', 19)],
          book={(1, 5): ['SPWI516', 'SPWI521'], (1, 6): ['SPWI621', 'SPWI609']})
    actor('TAZOK2', items=[('PLAT01', 1), ('PLAT02', None), ('SW2H01', None), ('SW1H04', None), ('MISC38', 20)],
          book={(2, 1): ['SPCL321', 'C0BER#00', 'C0FIG01']})
    actor('DW#DIARM', items=[('DW#DIAAR', 13), ('DW#DIARM', 5), ('SCRL07', 23)],
          scripts=['DW#DIARM', '', '', '', 'OTHER' if edited else 'DW2RS2GE'])


@pytest.mark.parametrize('game', ['eet', 'bgee'])
def test_boss05_creature_loadouts(tmp_path: Path, game: str) -> None:
    _fake_game(tmp_path, game=game)
    edited = game == 'bgee'
    _chapter7_gear(tmp_path / 'override', edited)
    before = _snapshot(tmp_path)
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output and 'ERROR' not in output, output
    installed = _snapshot(tmp_path)
    actors = {Path(k).stem.upper(): data for k, data in installed.items() if k.endswith('.cre')}

    def effects(name):
        data = actors[name]
        assert data[0x33] == int(edited)
        start, count = struct.unpack_from('<II', data, 0x2C4)
        if edited:
            return [struct.unpack_from('<II4xIII', data, start + 0x108 * i + 8) for i in range(count)]
        return [row[:5] for row in _cre_effects_v1(data)]

    def inventory(name, slots):
        data = actors[name]
        # An orphan record or second stack could leak loot or defeat one-time scaling.
        assert Counter(parse_cre(data, name)['items']) == Counter(_items_of(data).values()), name
        for slot, resref, count in slots:
            _assert_droppable(data, slot, resref, count)
            assert list(_items_of(data).values()).count(resref) == 1

    for name in ('BELT', 'LIIA'):
        assert sorted(effects(name)) == [(101, 1, 0, 24, 9), (101, 1, 0, 128, 9)]
    assert actors['RAHVIN'][0x250:0x258] == b'BGSERAHV'
    talk = _decompile(tmp_path, ['BGSERAHV'])['BGSERAHV']
    assert talk.index('BGSE_TalkHold') < talk.index('SmallWait(2)') < talk.index('StartDialogue(')
    assert actors['RAHVIN'][0x273] == 2 and actors['RAHVIN'][0x234] == 11
    inventory('RAHVIN', [(13, 'AROW07', 2), (14, 'AROW06', 2), (15, 'AROW10', 10), (16, 'AROW11', 20)])
    assert {'POTN09', 'POTN52', 'BOW01'} <= set(_items_of(actors['RAHVIN']).values())
    if not edited:
        inventory('CARSTO', [(13, 'AROW08', 10), (14, 'AROW09', 10), (15, 'AROW05', 10), (16, 'AROW06', 2)])
    assert actors['GORF_'] == before['override/gorf_.cre']
    for name, rows in CHAPTER7_BOOKS.items():
        data = actors[name]
        _assert_book(data, [' '.join('SPWI' + n for n in row.split()) for row in rows])
        book, known = _book_of(data)
        assert {level for kind, level in book if kind == 1} == set(range(1, len(rows) + 1))
        assert {(spell, level) for spell, level, kind in known if kind == 1} == {
            ('SPWI' + n, level) for level, row in enumerate(rows) for n in row.split()}
        start, count = struct.unpack_from('<II', data, 0x2A8)
        for i in range(count):
            level, base, total, kind, _, ready = struct.unpack_from('<HHHHII', data, start + 16 * i)
            if kind == 1:
                assert base == total == ready == len(book.get((1, level + 1), []))
    assert _book_of(actors['SHALDR'])[0][2, 1] == ['DW#MS4']
    assert parse_cre(actors['SHALDR'], 'SHALDR')['kit'] == 0x1000
    assert not parse_cre(actors['SHALDR'], 'SHALDR')['items']
    priest = _book_of(actors['WUDEI'])[0]
    for level, spell in [(1, '108'), (2, '208'), (2, '211'), (3, '314'), (4, '406'), (5, '512'), (5, '518'), (6, '601')]:
        assert 'SPPR' + spell in priest[0, level]
    assert priest[0, 6].count('SPPR601') == 1 and not parse_cre(actors['WUDEI'], 'WUDEI')['items']
    inventory('HASEO', [(18, 'POTN09', 1)])
    assert _items_of(actors['HASEO']) == {9: 'SW1H05', 2: 'SW1H04', 18: 'POTN09'}
    assert parse_cre(actors['HASEO'], 'HASEO')['kit'] == 0x4003
    assert Counter(_book_of(actors['HASEO'])[0][2, 1]) == Counter({'SPCL144': 3, 'C0FIG01': 1})

    for name, xp, levels in [('SAREVO', 1750000, [15]), ('GALDOR', 1150000, [10, 11]), ('SEMAJ', 750000, [12])]:
        assert struct.unpack_from('<I', actors[name], 0x18)[0] == xp
        assert actors[name][0x234:0x234 + len(levels)] == bytes(levels)
    sarevok = actors['SAREVO']
    assert struct.unpack_from('<I', sarevok, 0x14)[0] == 9999
    assert struct.unpack_from('<I', sarevok, 0x28)[0] == 0x6404 and sarevok[0x273] == 2
    assert sarevok[0x59:0x64] == bytes(11)
    assert sorted(effects('SAREVO')) == [(233, 1, 1, 109, 9), (233, 1, 2, 111, 9), (233, 1, 5, 93, 9)]
    for name in ('SAREVO', 'GALDOR', 'SEMAJ', 'TAZOK2', 'DW#DIARM'):
        items = parse_cre(actors[name], name)['items']
        assert not any(item.startswith(('DW#RND', 'DW#PTN', 'DW#SARR')) for item in items)
        assert not set(items) & {'MAGE01', 'MAGE06', 'WAND07', 'MAGEAMUL', 'DW#ANGAR', 'DW#DIAAR', 'DW#DIARM', 'MINHP1'}
    for name in ('GALDOR', 'SEMAJ', 'TAZOK2'):
        assert [fx for fx in effects(name) if fx[0] == 20] == [(20, 1, 0, 0, 9)]
    inventory('SAREVO', [(4, 'RING07', 0), (9, 'SW2H05', 0), (18, 'POTN14', 5), (19, 'POTN41', 2),
                         (20, 'POTN52', 5), (34, 'POTN45', 1), (35, 'POTN34', 1), (36, 'POTN35', 1)])
    assert _items_of(sarevok)[25] == 'MISC42'
    inventory('GALDOR', [(13, 'AROW07', 2), (14, 'AROW05', 20), (15, 'AROW16' if edited else 'AROW09', 20),
                         (34, 'POTN11', 1), (35, 'POTN34', 1), (36, 'POTN52', 2)])
    assert actors['GALDOR'][0x273] == 7 and _book_of(actors['GALDOR'])[0][2, 1] == ['SPIN105']
    _assert_wizard_slots(actors['GALDOR'], 1, 10)
    inventory('SEMAJ', [(18, 'SCRL2G', 1), (19, 'SCRL5I', 1), (35, 'POTN11', 1), (36, 'POTN52', 2)])
    assert parse_cre(actors['SEMAJ'], 'SEMAJ')['kit'] == 0x80
    _assert_wizard_slots(actors['SEMAJ'], 1, 2)
    inventory('TAZOK2', [(1, 'PLAT02', 0), (18, 'POTN44', 1), (19, 'POTN14', 2), (33, 'POTN09', 1),
                         (34, 'POTN18', 1), (35, 'POTN45', 1), (36, 'POTN52', 2)])
    assert _items_of(actors['TAZOK2'])[20] == 'MISC38'
    assert Counter(_book_of(actors['TAZOK2'])[0][2, 1]) == Counter({'SPCL321' if edited else 'C0BER#00': 3, 'C0FIG01': 1})
    inventory('DW#DIARM', [(13, 'AROW07', 2), (14, 'AROW05', 20), (15, 'AROW04', 30), (18, 'SCRL07', 1),
                           (33, 'POTN14', 2), (34, 'POTN09', 1), (35, 'POTN11', 1), (36, 'POTN52', 3)])
    assert actors['DW#DIARM'][0x268:0x270].rstrip(b'\0') == b'DW2RS2GE'
    _install(tmp_path, '--force-uninstall-list', '0', '--force-install-list', '0')
    assert _snapshot(tmp_path) == installed
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


def _chapter7_scripts(root, prefix, sar):
    """Independent fixtures for the story actions on either side of a combat hook."""
    (root / 'override/ACTION.IDS').write_text(
        ACTION + '472 EEex_LuaAction(S:Chunk*)\n58 CreateCreatureDoor(S:NewObject*,P:Location*,I:Face*Dir)\n'
        '59 ReallyForceSpellDeadRES(S:Spell*,O:Target*)\n60 Attack(O:Target*)\n'
        '61 CreateItem(S:ResRef*,I:Usage1*,I:Usage2*,I:Usage3*)\n62 Shout(I:ID*)\n', encoding='ascii')
    attack = ('IF AttackedBy([GOODCUTOFF],DEFAULT) THEN RESPONSE #100 '
              'SetGlobal("SarevokBehavior","GLOBAL",3) END\n')
    scripts = {
        'BELT': attack, 'LIIA': attack,
        'FLAM10': 'IF Heard("FlamingFist10",1) THEN RESPONSE #100 Enemy() END',
        'DW#URBHL': ('IF OR(2) HitBy([PC],0) AttackedBy([PC],DEFAULT) THEN RESPONSE #100 Enemy() END\n'
                     'IF Heard([ANYONE],119) THEN RESPONSE #100 Shout(129) END\n'
                     'IF Heard([ANYONE],129) THEN RESPONSE #100 Enemy() END\n'
                     'IF Heard("Sarevok",2) THEN RESPONSE #100 NoAction() END'),
        sar: attack + (
            'IF Global("SarevokBehavior","GLOBAL",2) Global("DMWWSarevokFight","GLOBAL",0) THEN RESPONSE #100 '
            'SetGlobal("DMWWSarevokFight","GLOBAL",1) StartDialogue("SAREVO",LastSeenBy(Myself)) '
            'SetGlobalTimer("SarevokBackup","LOCALS",3) END\n'
            'IF GlobalTimerExpired("SarevokBackup","LOCALS") THEN RESPONSE #100 '
            'SetGlobal("backup","LOCALS",1) CreateCreatureDoor("galdor",[965.482],S) '
            'CreateCreatureDoor("dw#diarm",[362.631],S) END\n')
            + ''.join(f'IF Global("{name}","LOCALS",0) THEN RESPONSE #100 StartDialogue("SAREVO",Player1) END\n'
                      for name in ('BanteredYet', 'FirstDeath', 'FourthDeath'))
            + 'IF See([PC]) THEN RESPONSE #100 AttackReevaluate([PC],15) END',
        prefix + '0123': 'IF True() THEN RESPONSE #100 NoAction() END',
        prefix + '0125': ('IF Dead("Sarevok") Global("FinalFinalSave","GLOBAL",0) THEN RESPONSE #100 '
                          'SetGlobal("FinalFinalSave","GLOBAL",1) END\n'
                          'IF Dead("Sarevok") Global("EndOfBG1","GLOBAL",0) THEN RESPONSE #100 '
                          'StartCutSceneMode() StartCutSceneEx("BDSODTRN",TRUE) END'),
    }
    for actor, token in [('ANGEL', 'ang'), ('SEMAJ', 'sem'), ('DIARM', 'dia'), ('TAZOK', 'taz')]:
        trigger = 'Die()' if actor == 'ANGEL' else 'OR(2) Die() StateCheck(Myself,STATE_REALLY_DEAD)'
        scripts['DW#' + actor] = (f'IF {trigger} THEN RESPONSE #100 ReallyForceSpellDeadRES("PYRE",Myself) '
                                  f'ReallyForceSpellDeadRES("dw#{token}sk",Myself) DestroySelf() END\n')
    scripts['DW#ANGEL'] += 'IF Global("Departure","GLOBAL",0) THEN RESPONSE #100 DestroySelf() END'
    scripts['DW#TAZOK'] += 'IF True() THEN RESPONSE #100 CreateItem("potn52",1,0,0) END'
    scripts['DW#DIARM'] += ('IF Global("DMWWSarevokFight","GLOBAL",0) THEN RESPONSE #100 NoAction() END\n'
                            'IF HasItem("scrl07",Myself) THEN RESPONSE #100 UseItem("scrl07",Myself) END\n'
                            'IF See([PC]) THEN RESPONSE #100 Attack([PC]) END')
    commands = ['BACKUP ~fixture/backup-room~', 'AUTHOR ~BGSE test~', 'BEGIN ~Room scripts~']
    for name, text in scripts.items():
        (root / f'fixture/{name}.baf').write_text(text + '\n', encoding='ascii')
        commands.append(f'COMPILE ~fixture/{name}.baf~')
    (root / 'fixture/room.tp2').write_text('\n'.join(commands) + '\n', encoding='ascii')
    _run(root, 'fixture/room.tp2', '--force-install-list', '0')
    path = root / 'override/SAREVO.CRE'
    data = bytearray(path.read_bytes())
    struct.pack_into('8s', data, 0x250, sar.encode('ascii'))
    path.write_bytes(data)
    return scripts.keys()


def _check_temple_powers(files, media):
    def effects(name):
        spell = parse_spl(files['override/' + name.lower() + '.spl'], name)
        ability, = spell['abilities']
        assert ability['target'] == (3 if name == 'BGSEBLOD' else 1)
        assert ability['projectile'] == 1 and not spell['casting']
        fx = ability['effects']
        assert fx and all(e['resist'] == 0 and e['target'] == 2 and e['prob1'] == 100 for e in fx)
        return fx

    resistances = {27, 28, 29, 30, 84, 85, 86, 87, 88, 89}
    for living, dr, mr in [(4, 95, 25), (3, 90, 20), (2, 80, 15), (1, 55, 10), (0, 0, 0)]:
        fx = effects(f'BGSESRB{living}')
        assert [(e['opcode'], e['res'], e['p2']) for e in fx[:4]] == [
            (321, f'BGSESRB{i}', 0) for i in (4, 3, 2, 1)]
        assert Counter((e['opcode'], e['p1'], e['timing']) for e in fx if e['opcode'] in resistances | {166, 208}) == (
            Counter([(op, dr, 9) for op in resistances] + [(166, mr, 9), (208, 10, 9)]) if living else Counter())
        assert [(e['p1'], e['p2'], e['duration']) for e in fx if e['opcode'] == 98] == (
            [(2, 3, 86400)] if living == 4 else [])
        assert [e['res'] for e in fx if e['opcode'] == 174] == (
            ['BHAAL07' if living % 2 else 'BHAAL08'] if media and living < 4 else [])
        assert any(e['opcode'] == 9 for e in fx) == (living < 4)
    blood, dread, lust, chosen = (effects(f'BGSESRA{i}') for i in range(1, 5))
    assert [e['p1'] for e in blood if e['opcode'] == 17] == [25]
    for op in (337, 101):
        assert {e['p2'] for e in blood if e['opcode'] == op} == {154, 157, 158}
    assert [(e['opcode'], e['p1'], e['duration'], e['save']) for e in dread] == [(24, 0, 6, 4), (54, -2, 18, 4)]
    assert [(e['opcode'], e['p1'], e['timing']) for e in lust] == [(1, 6, 9), (73, 2, 9)]
    assert {40, 109, 154, 157} <= {e['p2'] for e in chosen if e['opcode'] == 337}
    assert [(e['res'], e['timing']) for e in chosen if e['opcode'] == 248] == [('BGSESARH', 9)]
    assert effects('BGSEPER1') == [e for e in blood if e['timing'] == 9]
    assert effects('BGSEPER4') == [e for e in chosen if e['timing'] == 9]
    hit = parse_eff(files['override/bgsesarh.eff'], 'BGSESARH')['effect']
    assert (hit['opcode'], hit['p2'], hit['target'], hit['prob1'], hit['prob2'], hit['res']) == (
        146, 1, 2, 13, 0, 'BGSESARD')
    strike = effects('BGSESARD')
    assert [(e['p1'], e['p2'], e['dice'], e['sides'], e['save']) for e in strike if e['opcode'] == 12] == [
        (9, 0, 1, 3, 0), (14, 0, 1, 4, 4)]
    assert [(e['opcode'], e['p2'], e['duration'], e['save']) for e in strike if e['opcode'] in (45, 142)] == [
        (45, 0, 6, 4), (142, 55, 6, 4)]
    assert all(any(e['opcode'] == 269 for e in fx) for fx in (chosen, strike))
    assert all(any(e['res'] == 'SAREVO33' for e in fx) == media for fx in (chosen, strike))
    assert any(e['res'] == 'SPBOLTGL' for e in strike) == media
    assert any(e['opcode'] == 9 for e in effects('BGSEBLOD'))
    assert effects('BGSEEXEC')[-1]['opcode'] == 13
    assert effects('BGSESNIF')[0]['opcode'] == 116


@pytest.mark.parametrize('game', ['eet', 'bgee'])
def test_boss05_palace_and_temple_scripts(tmp_path: Path, game: str) -> None:
    _fake_game(tmp_path, game=game)
    out = tmp_path / 'override'
    media = game == 'eet'
    prefix, sar = ('BG', 'SAREVOK_') if media else ('AR', 'SAREVOK')
    _chapter7_gear(out, not media)
    names = _chapter7_scripts(tmp_path, prefix, sar)
    if media:
        for name in ['BHAAL07.WAV', 'BHAAL08.WAV', 'SAREVO33.WAV', 'SPBOLTGL.VVC', 'SPUNHOLY.VVC', 'SPDIMNDR.BAM']:
            (out / name).write_bytes(b'fixture')
    regions = [(0, 0, b'CUSTOM'), (1, 1, b'OTHER')] + [
        (1, 0, n) for n in (b'SAREVSTI', b'sarevweb', b'BATTLEHO', b'GTST', b'GTAR', b'GTLB')]
    regions += [(1, 0, b'INFO'), (2, 1, b'GTLB')]
    area = bytearray(0x184 + len(regions) * 0xc4)
    area[:8] = b'AREAV1.0'
    struct.pack_into('<HI', area, 0x5a, len(regions), 0x184)
    for i, (kind, trapped, script) in enumerate(regions):
        r = 0x184 + i * 0xc4
        struct.pack_into('<32sH', area, r, b'Door0123' if kind == 2 else b'Region', kind)
        struct.pack_into('<I', area, r + 0x60, 0x204)
        struct.pack_into('<H', area, r + 0x6c, trapped)
        struct.pack_into('8s', area, r + 0x7c, script)
    (out / f'{prefix}0125.ARE').write_bytes(area)
    tlk = tmp_path / 'lang/en_us/dialog.tlk'
    old = tlk.read_bytes()
    old_count, = struct.unpack_from('<I', old, 10)
    for i in range(len(regions) - 2):
        r = 0x184 + i * 0xc4
        if i == 0:
            area[r + 0x61] |= 1
        struct.pack_into('<H', area, r + 0x6c, 0)
        struct.pack_into('8s', area, r + 0x7c, b'')
    before = _snapshot(tmp_path)
    _install(tmp_path, '--force-install-list', '0')
    installed = _snapshot(tmp_path)
    assert installed[f'override/{prefix.lower()}0125.are'] == bytes(area)
    _check_temple_powers(installed, media)
    scripts = {n: t.upper() for n, t in _decompile(tmp_path, names).items()}

    def block(name, token):
        result, = [b for b in scripts[name].split('\nEND') if token in b]
        return result

    off = 'RETURN NOT (BGSE~=NIL AND BGSE.GATE~=NIL AND BGSE.GATE:ON()==TRUE)'
    for name in ['BELT', 'LIIA', 'FLAM10', 'DW#URBHL', sar]:
        first = block(name, 'SETGLOBAL("BGSE_PALACEFF","LOCALS",1)')
        second = block(name, 'SETGLOBAL("BGSE_PALACEFF","LOCALS",2)')
        for b in (first, second):
            assert f'AREACHECK("{prefix}0108")' in b and 'ATTACKEDBY([PC],DEFAULT)' in b
            assert 'ALLEGIANCE(LASTATTACKEROF(MYSELF),PC)' in b and 'BGSE.GATE:ON()==TRUE' in b
            assert all(f'!STATECHECK(LASTATTACKEROF(MYSELF),STATE_{s})' in b for s in ('CONFUSED', 'CHARMED'))
        assert 'ENEMY()' not in first and 'SETGLOBAL("SAREVOKBEHAVIOR"' not in first
        assert 'SETGLOBALTIMER("BGSE_PALACEFFTIME","LOCALS",ONE_ROUND)' in first and 'CONTINUE()' not in first
        assert 'GLOBALTIMERNOTEXPIRED("BGSE_PALACEFFTIME","LOCALS")' in second
        assert 'GLOBAL("BGSE_PALACEFF","LOCALS",1)' in second and 'SETGLOBAL("SAREVOKBEHAVIOR","GLOBAL",3)' in second
        assert scripts[name].index(second) < scripts[name].index(first)
        if name != 'DW#URBHL':
            assert scripts[name].index(first) < scripts[name].index('BGSE_CLAIM')
    for name, token in [('BELT', '[GOODCUTOFF]'), ('LIIA', '[GOODCUTOFF]'), ('FLAM10', 'HEARD('),
                        ('DW#URBHL', 'HITBY('), ('DW#URBHL', ',119)'), ('DW#URBHL', ',129)')]:
        b = block(name, token)
        assert off in b and f'!AREACHECK("{prefix}0108")' in b
    assert off not in block('DW#URBHL', 'HEARD("SAREVOK",2)')
    assert off in block(sar, f'!AREACHECK("{prefix}0108")')
    assert 'BGSE_UNSEEN' in scripts[sar]
    assert scripts[sar].count('BGSE_CLAIM(') == 1
    opening = block(sar, 'STARTDIALOGUE("SAREVO",LASTSEENBY')
    assert off not in opening and 'SETGLOBALTIMER("SAREVOKBACKUP","LOCALS",3)' in opening
    backup = block(sar, 'GLOBALTIMEREXPIRED("SAREVOKBACKUP"')
    assert off not in backup and 'SETGLOBAL("BACKUP","LOCALS",1)' in backup
    assert 'CREATECREATUREDOOR("GALDOR",[965.482]' in backup and 'CREATECREATUREDOOR("DW#DIARM",[362.631]' in backup
    assert scripts[sar].index(opening) < scripts[sar].index(backup) < scripts[sar].index('BGSE_CLAIM')
    for flag in ['BANTEREDYET', 'FIRSTDEATH', 'FOURTHDEATH']:
        assert off in block(sar, flag)
    for name in ['DW#ANGEL', 'DW#DIARM', 'DW#SEMAJ', 'DW#TAZOK']:
        death = block(name, 'DIE()')
        assert off in death and 'REALLYFORCESPELLDEADRES' in death and 'DESTROYSELF()' in death
    assert off not in block('DW#ANGEL', 'DEPARTURE')
    arrival = block('DW#SEMAJ', 'JUMPTOPOINT([824.672])')
    assert 'GLOBALGT("DMWWSAREVOKFIGHT","GLOBAL",0)' in arrival and 'ALLEGIANCE(MYSELF,ENEMY)' in arrival
    assert 'GLOBAL("BGSE_ARRIVED","LOCALS",0)' in arrival and 'SETGLOBAL("BGSE_ARRIVED","LOCALS",1)' in arrival
    assert ('CREATEVISUALEFFECTOBJECT("SPDIMNDR"' in arrival) == media
    assert off in block('DW#TAZOK', 'CREATEITEM(') and off in block('DW#DIARM', 'ATTACK([PC])')
    diarm = scripts['DW#DIARM']
    assert off not in block('DW#DIARM', 'USEITEM("SCRL07"')
    assert diarm.index('NOACTION()') < diarm.index('USEITEM("SCRL07"') < diarm.index('BGSE_CLAIM')
    assert diarm.count('BGSE_CLAIM(') == 1
    under = scripts[prefix + '0123']
    assert all(f'ACTIONOVERRIDE("{actor}",EEEX_LUAACTION("BGSE_SCALEITEMS' in under for actor in ('RAHVIN', 'CARSTON'))
    room = scripts[prefix + '0125']
    assert f'BGSE_TEMPLE(TRUE,{str(media).upper()},' in room and 'CONTINUE()' in block(prefix + '0125', 'BGSE_TEMPLE(')
    refs = re.search(r'BGSE_TEMPLE\(TRUE,(?:TRUE|FALSE),([\d,]+)\)', room)
    assert refs
    strings = tlk.read_bytes()
    assert [_tlk_text(strings, int(index)) for index in refs[1].split(',')] == [
        'All blood returns to Bhaal — now face His chosen!',
        'Your strength is spent — your blood completes the ritual!',
        'For... Bhaal...', 'My lord— wait—!', "I smell your fear in my father's house!"]
    assert room.index('BGSE_TEMPLE(') < room.index('FINALFINALSAVE') < room.index('ENDOFBG1') < room.index('BDSODTRN')
    assert room.count('STARTCUTSCENEMODE()') == 1 and 'STARTDIALOGUE(' not in room
    _install(tmp_path, '--force-uninstall-list', '0', '--force-install-list', '0')
    assert _snapshot(tmp_path) == installed
    assert tlk.read_bytes() == strings
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before
    # WeiDU retains unused appended strings. Every pre-existing entry must be intact.
    restored = tlk.read_bytes()
    assert all(_tlk_text(restored, i) == _tlk_text(old, i) for i in range(old_count))


def test_recorder_installs_without_the_engine_component(tmp_path: Path) -> None:
    _fake_game(tmp_path, lua_trigger=False)
    before = _snapshot(tmp_path)
    output = _install(tmp_path, '--force-install-list', '10')
    assert 'SUCCESSFULLY INSTALLED' in output, output
    installed = _snapshot(tmp_path)
    assert installed['override/m_bgserc.lua'] == build_runtime.build_recorder().encode('utf-8')
    assert 'override/m_bgse.lua' not in installed
    assert (tmp_path / 'bgse-playtest').is_dir()
    _install(tmp_path, '--force-uninstall-list', '10')
    assert _snapshot(tmp_path) == before

    # A normal engine install and recorder install can also coexist; component 10 itself only
    # requires EEex, so this checks it does not accidentally depend on component 0's artefacts.
    second = tmp_path / 'with-engine'
    _fake_game(second)
    output = _install(second, '--force-install-list', '0', '--force-install-list', '10')
    assert 'SUCCESSFULLY INSTALLED' in output, output
    installed = _snapshot(second)
    assert 'override/m_bgse.lua' in installed and 'override/m_bgserc.lua' in installed
    assert (second / 'bgse-playtest').is_dir()


def test_installer_matches_reference_and_is_reversible(tmp_path: Path) -> None:
    _fake_game(tmp_path)
    before = _snapshot(tmp_path)
    originals = _decompile(tmp_path, HOOKED)
    own = _decompile(tmp_path, ['B-HKOWN'])['B-HKOWN']
    talk = _decompile(tmp_path, ['B-HKTLK'])['B-HKTLK']
    helper = _decompile(tmp_path, ['B-HKHLP'])['B-HKHLP']
    carried = _decompile(tmp_path, OWN)

    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output, output
    assert "BGSE own: 8 fight scripts that are not SCS's ask the engine first." in output, output
    assert ('BGSE hunt: 5 walks at party members a creature does not perceive, in scripts the SCS rule did not hook, '
            "yield to the engine's search.") in output, output
    assert ('BGSE hook: 9 SCS scripts hooked, 27 SCS blocks guarded, 5 SCS cloud blocks yield to the engine, '
            "14 SCS hunting blocks yield to the engine's search, 3 left as they are.") in output, output
    assert ("BGSE teleport: 1 SCS jumps into the fight yield to the creatures' own teleports, 1 creatures that "
            'teleport only by script got the innate teleport BGSETELE.') in output, output
    assert ('BGSE hide: 9 SCS blocks of free invisibility yield where the engine hides the creature its own way, '
            '5 thieves got hide skills for their level.') in output, output
    assert ('BGSE gift: 8 creatures SCS makes invisible for free got real innate abilities for it, 7 innate copies '
            'of spells made.') in output, output
    assert ('BGSE prep: 7 SCS preparation blocks (prebuffs, contingencies, chains, first-round casts) ask the engine '
            'and tell it what ran.') in output, output
    assert 'BGSE stay: 5 SCS vanishing exits yield while the engine keeps the creature in the fight.' in output, output
    assert ("BGSE stay: 2 vanishing exits in the game's own scripts yield while the engine keeps the creature in the "
            'fight.') in output, output
    assert 'BGSE talk: 4 SCS talk-on-sight blocks wait while the engine prepares the creature.' in output, output
    assert ('BGSE idle: 2 SCS idle gates (no enemy perceived, not in a fight: do nothing) ask the engine first.'
            ) in output, output
    for name, reason in (('B-HKNOA', 'no-anchor'), ('B-HKOLD', 'already-hooked'), ('B-HKCST', 'no-castspell')):
        assert f'left {name} as it is ({reason})'.casefold() in output.casefold(), output
    installed = _snapshot(tmp_path)
    assert installed['override/m_bgse.lua'] == build_runtime.build().encode('utf-8')
    for name in UNTOUCHED:
        assert installed[f'override/{name.casefold()}.bcs'] == before[f'override/{name.casefold()}.bcs'], name
    copies = {'BGW20606', 'BGW20600', 'BGW405RS', 'BGW40500', 'BGW201RS', 'BGB-HK0C', 'BGB-HK0U'}
    assert set(installed) - set(before) == {'override/m_bgse.lua', 'override/m_bgsehk.lua', 'override/bgsetele.spl'} | {
        f'override/{copy.casefold()}.spl' for copy in copies}
    # The registry lists exactly the hooked scripts, in lower case, with their family.
    registry = installed['override/m_bgsehk.lua'].decode('ascii')
    entries = sorted(line.strip() for line in registry.splitlines() if line.strip().startswith("['"))
    assert entries == sorted([f"['{n.lower()}']='{f}'," for n, (f, _) in HOOKED.items()] +
                             [f"['{n.lower()}']='auto'," for n in OWN]), registry
    assert 'BGSE_HOOKED={' in registry
    assert 'BGSE_CALL_STRREFS={' in registry
    import importlib
    lua = importlib.import_module('lupa.lua51').LuaRuntime()
    lua.execute("package.path=... .. '/?.lua;' .. package.path", ROOT.as_posix())
    lua.execute(registry)
    all_lines = lua.execute("return require('combat-intent.calls').allLines()")
    call_strrefs = lua.globals().BGSE_CALL_STRREFS
    for idx in range(1, len(all_lines) + 1):
        entry = all_lines[idx]
        assert isinstance(call_strrefs[entry['key']], int) and call_strrefs[entry['key']] >= 0, entry['key']
    # The engine's own hook: the fight scripts creatures carry that are not SCS's have it at their top and are
    # otherwise as they were, as tools/hook_rule.py says of their compiled form; the talk script beside one, the
    # fight scripts nobody carries and the SCS-hooked ones (which ask already) are not touched (UNTOUCHED, HOOKED
    # below). The creature file and the area that name them stay as they are.
    ids = hook_rule.fight_ids(ACTION + '472 EEex_LuaAction(S:Chunk*)\n')
    assert ids == {5, 6, 7, 8, 17, 22, 23, 28, 55}  # including AttackOneRound
    with_hook = _decompile(tmp_path, OWN)
    for name in OWN:
        assert hook_rule.wants_own(before[f'override/{name.casefold()}.bcs'], ids), name
        assert not hook_rule.wants_own(installed[f'override/{name.casefold()}.bcs'], ids), name
        assert with_hook[name] == hook_rule.patch_auto(carried[name], name), name
    assert not hook_rule.fights(before['override/b-hkplt.bcs'], ids)
    assert hook_rule.wants_own(before['override/b-hknon.bcs'], ids)
    assert not any(hook_rule.wants_own(installed[f'override/{name.casefold()}.bcs'], ids) for name in HOOKED)
    for name in (f'{OWN_CREATURE[0]}.cre', f'{OWN_AREA[0]}.are') + RUNTIME_FILES:
        assert installed[f'override/{name.casefold()}'] == before[f'override/{name.casefold()}'], name
    # What gives a script while the game plays was read from the compiled script: the ActionOverride's actor
    # sits in the first object, the script in the first string after it.
    swap = before['override/b-hkswp.bcs'].decode('latin-1')
    assert swap.count('AC\n51OB') == 2 and '"b-hkbody"' in swap and '"B-HKCHG" ""' in swap, swap
    # The creature that teleports only by script got the innate teleport, known and memorized;
    # the one with a teleport of its own and the one whose scripts do not teleport did not.
    fiend = installed['override/b-hkfnd.cre']
    assert ('BGSETELE', (0, 2)) in _spells(fiend, 0x2A0)
    assert sorted(s for s, _ in _spells(fiend, 0x2B0)) == ['B-HKPOW', 'BGSETELE']
    assert ('BGSETELE', (1, 0)) in _spells(fiend, 0x2B0)
    info, levels = struct.unpack_from('<II', fiend, 0x2A8)
    innate = [struct.unpack_from('<HHHHII', fiend, info + 16 * i) for i in range(levels)]
    assert [(e[0], e[4], e[5]) for e in innate if e[3] == 2] == [(0, 0, 2)]
    for name in ('B-HKFN2', 'B-HKMGC'):
        assert installed[f'override/{name.casefold()}.cre'] == before[f'override/{name.casefold()}.cre'], name
    _check_teleport(installed['override/bgsetele.spl'], 'Fiendish Teleport', tmp_path)
    # The thieves SCS makes invisible for free got the hide skills of their kit or class and thief
    # level, or kept higher ones; nothing else in their headers changed. The joinable NPC, the fighter
    # and the thief whose scripts do not do that kept theirs.
    thieves = {name: (scripts, cls, levels, kit, hide, silent, script_name)
               for name, (scripts, cls, levels, kit, hide, silent, script_name) in THIEVES.items()}
    thieves.update({name: (scripts, cls, levels, 0, 0, 0, script_name)
                    for name, (scripts, _, cls, levels, script_name) in FIENDS.items()})
    for name, (scripts, cls, levels, kit, hide, silent, script_name) in thieves.items():
        old, new = before[f'override/{name.casefold()}.cre'], installed[f'override/{name.casefold()}.cre']
        skill = hook_rule.hide_skill(cls, levels, kit, POINTS, KITS)
        if hook_rule.raises_skills(scripts, {'b-hkthf', 'b-hkfen'}, script_name, PARTY) and skill is not None:
            assert (new[0x45], new[0x68]) == (max(hide, skill), max(silent, skill)), name
            assert new[:0x45] + new[0x46:0x68] + new[0x69:0x2A0] == old[:0x45] + old[0x46:0x68] + old[0x69:0x2A0], name
        else:
            assert (new[0x45], new[0x68]) == (old[0x45], old[0x68]), name
    assert [installed[f'override/b-hkth{i}.cre'][0x45] for i in range(1, 5)] == [120, 75, 95, 55]
    assert [installed[f'override/b-hkth{i}.cre'][0x68] for i in range(1, 5)] == [120, 60, 95, 55]
    assert installed['override/b-hkfe3.cre'][0x45] == 95
    # Every creature SCS makes invisible for free got real innate abilities for it, as tools/hook_rule.py
    # says: the fiend each of its script's, one with an innate Improved Invisibility of its own only the
    # plain ones and the Blur, the thieves no plain one, the joinable NPC nothing.
    expected = _expected_gifts(originals)
    assert expected['B-HKFE1'] == {'BGW20606': 1, 'BGW405RS': 1, 'BGW201RS': 1, 'BGB-HK0C': 1, 'B-HKETH': 3,
                                   'BGW20600': 1}
    assert expected['B-HKFE2'] == {'BGW20606': 1, 'BGW201RS': 1, 'B-HKETH': 3, 'BGW20600': 1}
    assert expected['B-HKFE3'] == {'BGW405RS': 1, 'BGW201RS': 1, 'BGB-HK0C': 1}
    assert expected['B-HKWAR'] == {'B-HKSIL': 1, 'BGW20600': 1, 'BGB-HK0U': 1, 'BGW40500': 1}
    assert all(expected[f'B-HKTH{i}'] == {'BGW40500': 1} for i in range(1, 5))
    assert not any(expected[name] for name in ('B-HKFE4', 'B-HKNPC', 'B-HKTHN', 'B-HKFND', 'B-HKFN2', 'B-HKMGC'))
    _check_gifts(before, installed, expected)
    # The copies are innate abilities of the first level; the game's Improved Invisibility casts no
    # slower than speed 2, the rest as fast as their spells. Blur's end of an earlier Blur names its
    # copy; b-hkshd's own recharge gives way to its copy's. A copy that comes back is removed when used
    # and back after its recharge.
    for name, speed, kept, recharge in (('BGW20606', 3, [(20, 1, 0, '')], 6), ('BGW20600', 3, [(20, 1, 0, '')], 0),
                                        ('BGW405RS', 2, [(20, 1, 0, '')], 1000), ('BGW40500', 2, [(20, 1, 0, '')], 0),
                                        ('BGW201RS', 1, [(65, 1, 0, ''), (321, 1, 0, 'BGW201RS')], 1000),
                                        ('BGB-HK0C', 1, [(20, 1, 0, '')], 12), ('BGB-HK0U', 1, [(20, 1, 0, '')], 30)):
        assert _gift_spell(installed, name) == ((4, 1, 4, speed), kept + (
            [(172, 1, 0, name), (171, 4, recharge, name)] if recharge else [])), name

    hooked = _decompile(tmp_path, HOOKED)
    for name, (family, copies) in HOOKED.items():
        expected, reason, got_family, got_copies = hook_rule.patch(originals[name], name, TELEPORTS, HIDES, VANISH)
        assert (reason, got_family, got_copies) == ('hooked', family, copies)
        assert hooked[name] == expected, name
    # SCS's free invisibility stands aside where the engine hides the creature its own way: the
    # thief's three plain ones above the hook and its contingency's Improved Invisibility below it
    # and in its copy, the fiend's three plain and two improved ones, but not its real contingency; no
    # other script has any.
    for name in HOOKED:
        plain = hooked[name].count(hook_rule.hide_guard(HOOKED[name][0], name.lower(), 'plain'))
        improved = hooked[name].count(hook_rule.hide_guard(HOOKED[name][0], name.lower(), 'improved'))
        assert (plain, improved) == {'B-HKTHF': (3, 2), 'B-HKFEN': (3, 2)}.get(name, (0, 0)), name
    # The mage's cloud escape, its run from a Cloudkill's marker and its stand-still take the
    # condition last, the ranged fighter's escape (whose triggers end in an OR group that lacks a
    # member) first and its walk at the party out of a cloud last; the fighter's escape below the
    # hook stays.
    for name, count in (('B-HKMAG', 3), ('B-HKRNG', 2), ('B-HKPRI', 0), ('B-HKMON', 0)):
        assert hooked[name].count(hook_rule.zones_guard(HOOKED[name][0], name.lower())) == count, name
    # SCS's hunt stands aside above and below the hook: the mage's free Oracle, chase and random
    # walk while an unseen attacker puzzles it, the priest's free Invisibility Purge, the fighter's
    # walk at the party it does not see out of a cloud, chase reset and walk to the door (whose
    # triggers end in an OR group that lacks a member), the monster's end of a chase, teleport after
    # the party member it chases and walk and teleport to one it does not detect, and its jump into
    # the fight; not an ally's walk after the party.
    for name, count in (('B-HKMAG', 6), ('B-HKRNG', 3), ('B-HKPRI', 1), ('B-HKMON', 5)):
        assert hooked[name].count(hook_rule.search_guard(HOOKED[name][0], name.lower())) == count, name
    # SCS's idle gates hold only when the engine has no decision: the caster's gate and the monster's take the
    # hook's own question last. The gate of a creature that is no enemy, a block that notes something out of a
    # fight and a gate below the hook stay as they are, and no other script has one.
    for name in HOOKED:
        asks = hooked[name].count('  !' + hook_rule.guard(HOOKED[name][0], name.lower()))
        assert asks == {'B-HKGAT': 2}.get(name, 0), name
    # SCS's vanishing exits wait while the engine keeps the creature in the fight, in place and in their
    # copies: the exit script's escapes above the hook (a flayer's and one whose triggers end in an OR
    # group that lacks a member) and below it (an Erinyes' and a Balor's gate away), and the monster's
    # gate away; not a story death in a cutscene, an escape that sets a global variable, a death in an OR
    # group nor a heal on itself.
    for name in HOOKED:
        stays = hooked[name].count(hook_rule.stay_guard(HOOKED[name][0], name.lower()))
        assert stays == {'B-HKEXT': 6, 'B-HKMON': 2}.get(name, 0), name
    # The game's own script: its two exits that no story decides (a hurt teleport away, and a hurt
    # vanish with an enemy in sight, a message and an effect) wait the same way, with no family; its
    # story exits (a variable of its own), the exit that sets a variable and its heal stay as they are.
    expected_own, count = hook_rule.patch_own(own, 'B-HKOWN', VANISH)
    assert count == 2 and expected_own.count(hook_rule.stay_guard('', 'b-hkown')) == 2
    assert _decompile(tmp_path, ['B-HKOWN'])['B-HKOWN'] == expected_own
    # SCS's talk-on-sight script: its four talk blocks wait while the engine prepares the creature, with no family
    # (the one whose triggers end in an OR group that lacks a member takes the condition first). The script that
    # does more besides its talk on sight stays as it is (UNTOUCHED).
    expected_talk, talks = hook_rule.patch_talk(talk, 'B-HKTLK')
    assert talks == 4 and expected_talk.count(hook_rule.talk_guard('', 'b-hktlk')) == 4
    assert 'IF\n  !' + hook_rule.talk_guard('', 'b-hktlk') + '\n  NumTimesTalkedTo(0)\n' in expected_talk
    assert _decompile(tmp_path, ['B-HKTLK'])['B-HKTLK'] == expected_talk
    # The helper above a combat script (as SCS's helpers for its ambushes): its three walks at party members the
    # creature does not perceive ask the engine first, with no family and naming the member; the walk to the
    # nearest one, whose triggers end in a full OR group, takes the condition last as well. Its two walks to the
    # creature whose call for help it heard, with no enemy in sight, ask the same way, naming the caller as the
    # script does. Its walk to a party member it sees, an ally's walk, its bookkeeping, a call that turns the
    # creature hostile first and a walk to the caller with an enemy in sight stay as they are. The SCS-hooked
    # scripts' own walks at the party keep BGSE_Search's condition and get none of this.
    expected_helper, walks = hook_rule.patch_hunt(helper, 'B-HKHLP')
    assert walks == 5 and [expected_helper.count(hook_rule.hunt_guard('b-hkhlp', t)) for t in (
        'Player1', 'Player2', '[PC]', 'LastHeardBy(Myself)')] == [1, 1, 1, 2]
    assert ('    Global("B-HKALERT","GLOBAL",2)\n  !' + hook_rule.hunt_guard('b-hkhlp', '[PC]') + '\nTHEN\n'
            ) in expected_helper
    assert _decompile(tmp_path, ['B-HKHLP'])['B-HKHLP'] == expected_helper
    assert not any('BGSE_Hunt' in text for text in hooked.values())
    # SCS's preparation above the hook asks the engine first and tells it what ran, once in each response
    # that casts: the mage's prebuff and first-round cast, and the preparation script's two prebuffs (one
    # spends a spell by its file, one casts a name SCS left unfilled), contingency, chain at the party and
    # first-round cast. Not a block whose instantprep check is one of an OR group, a cast at an enemy, nor
    # the prebuff below the hook; no other script has any. Each first-round cast is followed by its twin,
    # which asks the other way round and ends SCS's preparation without the cast: each response keeps
    # what it sets of SCS's state but the round timer, then continues.
    preps = {name: hook_rule.preparations(originals[name], *hook_rule.plan(originals[name], TELEPORTS)[:2])
             for name in HOOKED}
    assert preps['B-HKPRP'] == {0: ('prebuff', 'dwsw408', 'dwsw408'), 1: ('prebuff', '', 'WIZARD_MIRROR_IMAGE'),
                                4: ('contingency', 'dwsw305', ''), 5: ('chain', 'dw#cc12', ''),
                                6: ('opener', 'dwsw305', '')}
    assert preps['B-HKMAG'] == {1: ('prebuff', 'dwsw212', 'WIZARD_MIRROR_IMAGE'), 2: ('opener', 'WIZARD_MIRROR_IMAGE', '')}
    for name in HOOKED:
        asks = hooked[name].count('BGSE_Prep(EEex_LuaTrigger_Object')
        tells = hooked[name].count('BGSE_Prepped(EEex_LuaAction_Object')
        twins = hooked[name].count('\n  EEex_LuaTrigger("return BGSE_Prep and')
        assert (asks, tells, twins) == {'B-HKPRP': (6, 4, 1), 'B-HKMAG': (3, 1, 1)}.get(name, (0, 0, 0)), name
    assert ('\nTHEN\n  RESPONSE #80\n    SetGlobal("instantprep","LOCALS",1)\n    Continue()\n  RESPONSE #20\n'
            '    SetGlobalTimer("redefend","LOCALS",TWO_ROUNDS)\n    SetGlobal("instantprep","LOCALS",1)\n'
            '    Continue()\nEND\n') in hooked['B-HKPRP']

    _install(tmp_path, '--force-uninstall-list', '0', '--force-install-list', '0')
    assert _snapshot(tmp_path) == installed

    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


def _check_teleport(data: bytes, name: str, root: Path) -> None:
    """The innate teleport: instant, cast at a point, it moves the caster, lights where it lands,
    glows and sounds, and is gone for 18 seconds, then back; named as given."""
    spell = parse_spl(data, 'BGSETELE')
    assert (spell['spellType'], spell['level'], spell['school'], spell['secondary']) == (4, 1, 8, 13)
    assert struct.unpack_from('<H', data, 0x22)[0] == 9
    [ability] = spell['abilities']
    assert (ability['location'], ability['target'], ability['range'], ability['speed'], ability['projectile']) == (
        4, 4, 200, 0, 1)
    assert [(e['opcode'], e['target'], e['timing'], e['duration'], e['res']) for e in ability['effects']] == [
        (172, 1, 1, 0, 'BGSETELE'), (171, 1, 4, 18, 'BGSETELE'), (124, 1, 1, 0, ''), (141, 1, 4, 1, ''),
        (50, 1, 0, 2, ''), (174, 1, 0, 0, 'EFF_M09')]
    assert _tlk_text((root / 'lang/en_us/dialog.tlk').read_bytes(), spell['name']) == name


def test_without_the_fiend_teleport_the_jump_stays_and_the_innate_overwrites_a_taken_name(tmp_path: Path) -> None:
    # A game without the fiend teleport: the monster's jump casts a spell that moves nobody there, so
    # it stays a special copied above the hook; its chase still teleports by script, so its creature
    # gets the innate teleport, named in English.
    _fake_game(tmp_path, fiend_teleport=False)
    (tmp_path / 'override/BGSETELE.SPL').write_bytes(_spl(1, opcode=17, target=1))
    before = _snapshot(tmp_path)
    originals = _decompile(tmp_path, ['B-HKMON'])
    output = _install(tmp_path, '--force-install-list', '0')
    assert ('BGSE hook: 9 SCS scripts hooked, 28 SCS blocks guarded, 5 SCS cloud blocks yield to the engine, '
            "14 SCS hunting blocks yield to the engine's search, 3 left as they are.") in output, output
    assert ("BGSE teleport: 0 SCS jumps into the fight yield to the creatures' own teleports, 1 creatures that "
            'teleport only by script got the innate teleport BGSETELE.') in output, output
    hooked = _decompile(tmp_path, ['B-HKMON'])
    assert hooked['B-HKMON'] == hook_rule.patch(originals['B-HKMON'], 'B-HKMON', TELEPORTS - {'INNATE_FIEND_TELEPORT'})[0]
    installed = _snapshot(tmp_path)
    _check_teleport(installed['override/bgsetele.spl'], 'Teleport Without Error', tmp_path)
    assert 'another mod has BGSETELE' not in output
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


def test_a_gift_overwrites_a_taken_name_but_two_ours_do_not_share_one(tmp_path: Path) -> None:
    # A game where another mod has a spell named as the fiend's round invisibility would be, and where
    # two rounds last 30 seconds: BGSE owns and overwrites the first name. b-hkshd's copy and the thief
    # script's b-hksil copy still share a generated name, so the first source owns it and creatures of
    # the other source go without that gift.
    _fake_game(tmp_path, times={'ONE_ROUND': 6, 'TWO_ROUNDS': 30})
    foreign = _spl(1, opcode=17, target=1)
    (tmp_path / 'override/BGW20606.SPL').write_bytes(foreign)
    before = _snapshot(tmp_path)
    originals = _decompile(tmp_path, HOOKED)
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output, output
    installed = _snapshot(tmp_path)
    assert installed['override/bgw20606.spl'] != foreign
    assert _gift_spell(installed, 'BGW20606') == ((4, 1, 4, 3), [(20, 1, 0, ''), (172, 1, 0, 'BGW20606'),
                                                                  (171, 4, 6, 'BGW20606')])
    # b-hkshd is Improved Invisibility (parameter 2 is 1), b-hksil plain.
    _, effects = _gift_spell(installed, 'BGB-HK0U')
    source = 'B-HKSHD' if parse_spl(installed['override/bgb-hk0u.spl'], 'BGB-HK0U')['abilities'][0]['effects'][0][
        'p2'] == 1 else 'B-HKSIL'
    assert effects == [(20, 1, 0, ''), (172, 1, 0, 'BGB-HK0U'), (171, 4, 30, 'BGB-HK0U')]
    expected = _expected_gifts(originals, {'ONE_ROUND': 6, 'TWO_ROUNDS': 30})
    gifts_of = {name.lower(): hook_rule.script_gifts(text, HIDES, INNATES, {'ONE_ROUND': 6, 'TWO_ROUNDS': 30})
                for name, text in originals.items()}
    for name, grants in expected.items():
        scripts = _creatures()[name][0]
        wants = {spell for s in scripts for spell, _, _, recharge in gifts_of.get(s.lower(), []) if recharge == 30}
        if 'BGB-HK0U' in grants and source not in wants:
            del grants['BGB-HK0U']
    assert expected['B-HKFE1'].get('BGB-HK0U') == (1 if source == 'B-HKSHD' else None)
    assert expected['B-HKWAR'].get('BGB-HK0U') == (1 if source == 'B-HKSIL' else None)
    assert 'another mod has' not in output
    _check_gifts(before, installed, expected)
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


@pytest.mark.parametrize('missing', ['eeex', 'lua_trigger'])
def test_without_eeex_nothing_is_installed(tmp_path: Path, missing: str) -> None:
    _fake_game(tmp_path, eeex=missing != 'eeex', lua_trigger=missing != 'lua_trigger')
    before = _snapshot(tmp_path)
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SKIPPING' in output, output
    assert _snapshot(tmp_path) == before


# Neira as the no-SR lab has her (BOSS-01): priest spells by spell level, an innate ability and a wizard
# spell another mod might give her, and her items with their slot words (2 shield, 9 weapon 1, 18 quick
# item 1, 21 the first pack slot).
NEIRA_BOOK = {(0, 1): ['SPPR111', 'SPPR108', 'SPPR101'], (0, 2): ['SPPR211', 'SPPR208', 'SPPR213'],
              (0, 3): ['SPPR314'], (1, 1): ['SPWI112'], (2, 1): ['SPIN101']}
NEIRA_ITEMS = [('SHLD03A', 2), ('BLUN01', 9), ('SCRLNEI', 18), ('DW#RND02', 21)]
# The book bgse/encounters.tpa gives her (Christopher, 2026-11-04).
DESIGNED = {(0, 1): ['SPPR111', 'SPPR117', 'SPPR113', 'SPPR102', 'SPPR101'],
            (0, 2): ['SPPR201', 'SPPR208', 'SPPR211', 'SPPR213'], (0, 3): ['SPPR314']}
PRIEST_LEVELS = {'SPPR101': 1, 'SPPR102': 1, 'SPPR108': 1, 'SPPR111': 1, 'SPPR113': 1, 'SPPR117': 1, 'SPPR201': 2,
                 'SPPR208': 2, 'SPPR211': 2, 'SPPR213': 2, 'SPPR314': 3}


def _book_cre(book, wis=14, items=(), name='') -> bytes:
    """A level-5 cleric with these memorized spells by (type, spell level) (type 0 priest, 1 wizard, 2
    innate), each known once, WIS wis, these items (resref, slot word), script name name and the memorization
    rows a real creature has, five slots in each of its first three priest levels; no effects."""
    head = bytearray(0x2D4)
    head[:8] = b'CRE V1.0'
    struct.pack_into('<II', head, 0x08, 0xFFFFFFFF, 0xFFFFFFFF)
    head[0x238:0x23F] = bytes([12, 0, 14, wis, 16, 10, 13])
    head[0x234], head[0x273] = 5, 3
    head[0x248:0x250] = b'DW#SHDLG'
    head[0x280:0x2A0] = name.encode('ascii').ljust(32, b'\0')
    rows = [(level, 0) for level in range(7)] + [(level, 1) for level in range(9)] + [(0, 2)]
    known, info, memorized, index = b'', b'', b'', 0
    for level, kind in rows:
        spells = book.get((kind, level + 1), [])
        for spell in dict.fromkeys(spells):
            known += spell.encode('ascii').ljust(8, b'\0') + struct.pack('<HH', level, kind)
        memorized += b''.join(s.encode('ascii').ljust(8, b'\0') + struct.pack('<I', 1) for s in spells)
        slots = 5 if kind == 0 and level < 3 else len(spells)
        info += struct.pack('<HHHHII', level, slots, slots, kind, index, len(spells))
        index += len(spells)
    words = [0xFFFF] * 38 + [0, 0]
    records = b''
    for i, entry in enumerate(items):
        item, slot = entry[0], entry[1]
        charges = entry[2] if len(entry) > 2 else 0
        records += item.encode('ascii').ljust(8, b'\0') + struct.pack('<HHHHI', 0, charges, 0, 0, 0)
        if slot is not None:
            words[slot] = i
    slots = struct.pack('<40H', *words)
    at = 0x2D4
    struct.pack_into('<II', head, 0x2A0, at, len(known) // 12)
    struct.pack_into('<II', head, 0x2A8, at + len(known), len(rows))
    struct.pack_into('<II', head, 0x2B0, at + len(known) + len(info), len(memorized) // 12)
    end = at + len(known) + len(info) + len(memorized)
    struct.pack_into('<III', head, 0x2B8, end, end + len(slots), len(items))
    struct.pack_into('<II', head, 0x2C4, end + len(slots) + len(records), 0)
    return bytes(head) + known + info + memorized + slots + records


def _book_of(data: bytes):
    """A creature's memorized spells by (type, spell level), and its known spells (resref, level, type)."""
    info, rows = struct.unpack_from('<II', data, 0x2A8)
    at, _ = struct.unpack_from('<II', data, 0x2B0)
    book = {}
    for i in range(rows):
        level, _, _, kind, first, many = struct.unpack_from('<HHHHII', data, info + 16 * i)
        if many:
            book[(kind, level + 1)] = [data[at + 12 * j:at + 12 * j + 8].rstrip(b'\0').decode('ascii').upper()
                                       for j in range(first, first + many)]
    known_at, known_count = struct.unpack_from('<II', data, 0x2A0)
    known = [(data[known_at + 12 * i:known_at + 12 * i + 8].rstrip(b'\0').decode('ascii').upper(),
              *struct.unpack_from('<HH', data, known_at + 12 * i + 8)) for i in range(known_count)]
    return book, known


def _items_of(data: bytes):
    """A creature's items by slot word."""
    slot_at, item_at, count = struct.unpack_from('<III', data, 0x2B8)
    words = struct.unpack_from('<40H', data, slot_at)
    items = [data[item_at + 20 * i:item_at + 20 * i + 8].rstrip(b'\0').decode('ascii').upper() for i in range(count)]
    return {slot: items[word] for slot, word in enumerate(words[:38]) if word < count}


@pytest.mark.parametrize('variant', ['plain', 'strong', 'mismatched', 'full', 'absent'])
def test_a_designed_creature_gets_its_scores_book_and_items(tmp_path: Path, variant: str) -> None:
    # Neira's entry (bgse/encounters.tpa): WIS is exactly 15, her priest levels 1 to 3 are the book's,
    # and she gets one Potion of Invisibility. 'strong' has higher WIS and the potion already; it is
    # lowered and not duplicated. 'mismatched' gives Doom another file level, which does not move it out
    # of the entry's priest level 1. 'full' replaces the last pack item. 'absent' has no Neira.
    _fake_game(tmp_path)
    levels = dict(PRIEST_LEVELS)
    if variant == 'mismatched':
        levels['SPPR113'] = 2
    for spell, level in levels.items():
        data = bytearray(_spl(2))
        struct.pack_into('<I', data, 0x34, level)
        (tmp_path / f'override/{spell}.SPL').write_bytes(bytes(data))
    (tmp_path / 'override/POTN10.ITM').write_bytes(b'ITM V1  ' + bytes(0x72 - 8))
    items = list(NEIRA_ITEMS)
    if variant == 'strong':
        items.append(('POTN10', 23))
    if variant == 'full':
        items += [(f'MISC{slot:02d}', slot) for slot in range(22, 37)]
    if variant != 'absent':
        (tmp_path / 'override/NEIRA.CRE').write_bytes(_book_cre(NEIRA_BOOK, 17 if variant == 'strong' else 14, items))
    before = _snapshot(tmp_path)
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output, output
    installed = _snapshot(tmp_path)
    if variant == 'absent':
        assert 'BGSE encounter: neira.cre is not in this game, left out' in output, output
        assert 'BGSE encounter: 0 designed creatures changed, 0 lines added to dialogues, 0 new creatures made.' in output, output
        assert 'override/neira.cre' not in installed
    else:
        assert 'BGSE encounter: 1 designed creatures changed, 0 lines added to dialogues, 0 new creatures made.' in output, output
        new = installed['override/neira.cre']
        assert new[0x23B] == 15
        assert new[0x238:0x23B] == before['override/neira.cre'][0x238:0x23B]
        assert new[0x23C:0x23F] == before['override/neira.cre'][0x23C:0x23F]
        book, known = _book_of(new)
        wanted = {key: list(spells) for key, spells in DESIGNED.items()}
        # Each level holds its spells as often as named; WeiDU may put them in any order.
        assert {key: Counter(spells) for key, spells in book.items()} == {
            key: Counter(spells) for key, spells in {**wanted, (1, 1): ['SPWI112'], (2, 1): ['SPIN101']}.items()}, book
        expected_known = Counter((spell, level - 1, kind) for (kind, level), spells in book.items()
                                 for spell in dict.fromkeys(spells))
        assert Counter(known) == expected_known, known
        have = _items_of(new)
        for item, slot in items:
            assert have[slot] == ('POTN10' if variant == 'full' and slot == 36 else item), (slot, have)
        added = {slot: item for slot, item in have.items() if slot not in dict((s, i) for i, s in items)}
        if variant in ('plain', 'mismatched'):
            assert added == {22: 'POTN10'}, added
        else:
            assert added == {}, added
        assert 'file says another kind or level' not in output, output
        assert 'pack is full' not in output, output
    for name in before:
        if name != 'override/neira.cre' and not name.endswith('.bcs') and name in installed:
            assert installed[name] == before[name] or not name.endswith(('.spl', '.itm')), name
    _install(tmp_path, '--force-uninstall-list', '0', '--force-install-list', '0')
    assert _snapshot(tmp_path) == installed
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


@pytest.mark.parametrize('variant', ['plain', 'elsewhere', 'full', 'taken'])
def test_a_designed_creature_gets_its_own_talk_script(tmp_path: Path, variant: str) -> None:
    # Karlat's entry (bgse/encounters.tpa): his own copy of the game's INITDLG, BGSEKARL, whose talk waits while the
    # engine prepares him as tools/hook_rule.py patches it (own=True); his slot names the copy, and INITDLG and every
    # other creature that uses it stay as they were. 'elsewhere' puts the copy in Karlat's first empty script slot;
    # 'full' replaces Karlat's override script when none is empty; 'taken' overwrites a BGSEKARL another mod left.
    _fake_game(tmp_path)
    compiled = next(p for p in (tmp_path / 'override').iterdir() if p.name.lower() == 'b-hkidl.bcs').read_bytes()
    (tmp_path / 'override/INITDLG.BCS').write_bytes(compiled)
    if variant == 'taken':
        (tmp_path / 'override/BGSEKARL.BCS').write_bytes(compiled)
    scripts = (['DW#OTHER', '', '', '', 'DW1MELGE'] if variant == 'elsewhere' else
               ['DW#OTHER', 'DW#CLASS', 'DW#RACE', 'DW#GENERAL', 'DW1MELGE'] if variant == 'full' else
               ['INITDLG', '', '', '', 'DW1MELGE'])
    (tmp_path / 'override/KARLAT.CRE').write_bytes(_cre(scripts, []))
    (tmp_path / 'override/B-HKTALK.CRE').write_bytes(_cre(['INITDLG', '', '', '', ''], []))
    before = _snapshot(tmp_path)
    source = _decompile(tmp_path, ['INITDLG'])['INITDLG']
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output, output
    installed = _snapshot(tmp_path)
    assert installed['override/initdlg.bcs'] == before['override/initdlg.bcs']
    assert installed['override/b-hktalk.cre'] == before['override/b-hktalk.cre']
    karlat, old = installed['override/karlat.cre'], before['override/karlat.cre']
    assert 'BGSE encounter: 1 designed creatures changed, 0 lines added to dialogues, 0 new creatures made.' in output, output
    changed = 0x250 if variant == 'elsewhere' else 0x248
    assert karlat[changed:changed + 8] == b'BGSEKARL'
    assert karlat[:changed] + karlat[changed + 8:] == old[:changed] + old[changed + 8:]
    assert _decompile(tmp_path, ['BGSEKARL'])['BGSEKARL'] == hook_rule.patch_talk(source, 'BGSEKARL', own=True)[0]
    assert 'has no script INITDLG' not in output and 'another mod has BGSEKARL' not in output
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


# Silke's cutscene as the game has it (SILKECUT: she watches her "thugs" walk up, then starts the talk), and
# Garrick's offer, whose last state starts his cutscene to the Red Sheaf.
SILKECUT = """IF
  True()
THEN
  RESPONSE #100
    CutSceneId("Silke")
    MoveViewPoint([3522.2108],INSTANT)
    Wait(6)
    StartDialogue("cutsilk",Player1)
    EndCutSceneMode()
END

IF
  True()
THEN
  RESPONSE #100
    CutSceneId("Merchant1")
    MoveToPoint([3522.2108])
END
"""
GARRIC = """BEGIN ~GARRIC~
IF ~Global("CDNoRepeat","LOCALS",0)~ THEN BEGIN 0
  SAY ~Hail, adventurers.~
  IF ~~ THEN REPLY ~Tell us more.~ GOTO 1
END
IF ~~ THEN BEGIN 1
  SAY ~I'm Garrick, and I work for Silke Rosena.~
  IF ~~ THEN REPLY ~Show us to your mistress.~ GOTO 2
END
IF ~~ THEN BEGIN 2
  SAY ~Now just meet me outside of the Red Sheaf Inn.~
  IF ~~ THEN DO ~ClearAllActions() StartCutSceneMode() StartCutSceneEx("Garrcut",FALSE)~ EXIT
END
"""


def _decompile_dlg(root: Path, name: str) -> str:
    out = root / 'decompiled-dlg'
    shutil.rmtree(out, ignore_errors=True)
    out.mkdir()
    result = subprocess.run([str(_weidu()), '--game', str(root), '--noautoupdate', '--no-exit-pause', '--out', str(out),
                             str(root / 'override' / f'{name}.dlg')],
                            cwd=root, text=True, encoding='utf-8', errors='replace', stdin=subprocess.DEVNULL,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120, check=False)
    assert result.returncode == 0, result.stdout
    return next(out.glob('*.d')).read_text(encoding='latin-1').replace('\r', '')


@pytest.mark.parametrize('variant', ['plain', 'lacking', 'two'])
def test_silke_prepares_in_her_cutscene_and_garrick_warns_of_her_songs(tmp_path: Path, variant: str) -> None:
    # Silke's entry (bgse/encounters.tpa): in SILKECUT, before her wait, she drinks her Potion of Invulnerability
    # and casts one of her Mirror Images at herself, the slot spent; Garrick's line follows the state that starts
    # his cutscene and takes its transition over. 'lacking' has neither the potion nor Mirror Image, but is given
    # the potion and casts the spell anyway; its Garrick starts no cutscene. 'two' has two matching dialogue
    # states, and the first gets the line. Uninstall restores the files; the TLK keeps the game's strings as they
    # were (WeiDU leaves a string it added in the TLK, unused).
    _fake_game(tmp_path)
    (tmp_path / 'fixture/b-hkcut.baf').write_text(SILKECUT, encoding='ascii')
    garric = GARRIC if variant != 'lacking' else GARRIC.replace(' StartCutSceneEx("Garrcut",FALSE)', '')
    if variant == 'two':
        garric += ('IF ~~ THEN BEGIN 3\n  SAY ~A second way to start the cutscene.~\n'
                   '  IF ~~ THEN DO ~StartCutSceneEx("Garrcut",FALSE)~ EXIT\nEND\n')
    (tmp_path / 'fixture/garric.d').write_text(garric, encoding='ascii')
    (tmp_path / 'fixture/extra.tp2').write_text(
        'BACKUP ~fixture/backup-extra~\nAUTHOR ~BGSE test~\nBEGIN ~Silke and Garrick~\n'
        'COMPILE ~fixture/b-hkcut.baf~\nCOMPILE ~fixture/garric.d~\n', encoding='ascii')
    _run(tmp_path, 'fixture/extra.tp2', '--force-install-list', '0')
    compiled = next(p for p in (tmp_path / 'override').iterdir() if p.name.lower() == 'b-hkcut.bcs').read_bytes()
    (tmp_path / 'override/SILKECUT.BCS').write_bytes(compiled)
    (tmp_path / 'override/POTN11.ITM').write_bytes(b'ITM V1  ' + bytes(0x72 - 8))
    (tmp_path / 'override/SPWI212.SPL').write_bytes(_spl(1))
    book = {(1, 1): ['SPWI112'], (1, 2): ['SPWI211', 'SPWI212', 'SPWI212'] if variant != 'lacking' else ['SPWI211']}
    items = [('POTN11', 18)] if variant != 'lacking' else []
    (tmp_path / 'override/SILKE.CRE').write_bytes(_book_cre(book, 12, items, 'SILKE'))
    tlk = tmp_path / 'lang/en_us/dialog.tlk'
    before, before_tlk = _snapshot(tmp_path), tlk.read_bytes()
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output, output
    installed = _snapshot(tmp_path)
    if variant == 'lacking':
        assert _items_of(installed['override/silke.cre'])[21] == 'POTN11'
    else:
        assert installed['override/silke.cre'] == before['override/silke.cre']
    # WeiDU's comments after names it shows (// POTN11) do not count.
    cut = re.sub(r' *//[^\n]*', '', _decompile(tmp_path, ['SILKECUT'])['SILKECUT'])
    prep = '    UseItem("POTN11",Myself)\n    ForceSpellRES("SPWI212",Myself)\n    RemoveSpellRES("SPWI212")\n'
    assert '    MoveViewPoint([3522.2108],INSTANT)\n' + prep + '    Wait(6)\n' in cut, cut
    assert cut.count('UseItem(') == 1 and 'CutSceneId("Merchant1")\n    MoveToPoint([3522.2108])\nEND' in cut, cut
    dialogue = _decompile_dlg(tmp_path, 'GARRIC')
    line = 'And when she sings, folks forget their own minds. Best stay on her good side!'
    if variant != 'lacking':
        assert ('BGSE encounter: 1 designed creatures changed, 1 lines added to dialogues, 0 new creatures made.') in output, output
        state2 = dialogue[dialogue.index('BEGIN 2'):]
        new_state = 4 if variant == 'two' else 3
        assert f'IF ~~ THEN GOTO {new_state}\nEND' in state2, dialogue
        state = dialogue[dialogue.index(f'BEGIN {new_state}'):]
        assert line in state and 'StartCutSceneEx("Garrcut",FALSE)' in state and 'EXIT' in state, dialogue
        assert dialogue.count('StartCutSceneEx(') == (2 if variant == 'two' else 1), dialogue
        assert 'has 2 states that do' not in output, output
    else:
        assert 'BGSE encounter: 1 designed creatures changed, 0 lines added to dialogues, 0 new creatures made.' in output, output
        assert 'silke.cre neither carries SPWI212 nor has it memorized' not in output, output
        assert 'garric.dlg has 0 states that do StartCutSceneEx("Garrcut"' in output, output
        assert installed['override/garric.dlg'] == before['override/garric.dlg'] and line not in dialogue
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before
    count = struct.unpack_from('<I', before_tlk, 0x0A)[0]
    assert [_tlk_text(tlk.read_bytes(), i) for i in range(count)] == [_tlk_text(before_tlk, i) for i in range(count)]


# Greywolf's cutscene as the game has it (PRISMCUT: he jumps in, walks up and starts the talk).
PRISMCUT = """IF
  True()
THEN
  RESPONSE #100
    CutSceneId("Greywolf")
    Wait(5)
    JumpToPoint([1267.2579])
    MoveToPoint([785.2742])
    Wait(1)
    StartDialogNoSet(Player1)
END

IF
  True()
THEN
  RESPONSE #100
    CutSceneId("Prism")
    Wait(1)
END
"""
KESTRELS = {'bgsekes1': (3, 17, 18, 16, {1: 'LEAT01', 9: 'BOW05', 10: 'SW1H07', 13: 'AROW01'}, {13: 40},
                         {(105, 2), (91, 1)}),
            'bgsekes2': (6, 44, 15, 18, {1: 'LEAT04', 9: 'BOW01', 10: 'SW1H07', 13: 'AROW10', 14: 'AROW09', 15: 'AROW08',
                                         16: 'AROW01'}, {13: 10, 14: 10, 15: 10, 16: 20}, {(104, 4), (91, 2)})}
# A warriors' saving throw table in the game's layout, its rows out of order and each value its own (tens: the
# save, ones: the level), so that a wrong row or column shows; 'short' ends at level 4.
SAVEWAR = ('2DA    V1.0\n0\n       1  2  3  4  5  6\n' + ''.join(
    f'{row:<7}' + ' '.join(str(10 * tens + level) for level in range(1, 7)) + '\n'
    for row, tens in (('SPELL', 5), ('DEATH', 1), ('BREATH', 4), ('WANDS', 2), ('POLY', 3))))
CHASSIS_SAVES = bytes([2, 3, 4, 5, 6])


def _proficiencies(data: bytes):
    """A creature's own weapon proficiencies (opcode 233 effects, version 1): {(proficiency, stars)}."""
    at, count = struct.unpack_from('<II', data, 0x2C4)
    assert data[0x33] == 0
    found = set()
    for i in range(count):
        opcode, _, _, stars, prof = struct.unpack_from('<HBBiI', data, at + 48 * i)
        if opcode == 233:
            found.add((prof, stars))
    return found


@pytest.mark.parametrize('variant', ['plain', 'short', 'bare', 'taken'])
def test_greywolf_brings_kestrel(tmp_path: Path, variant: str) -> None:
    # Greywolf's entry (bgse/encounters.tpa): two Kestrels made from the game's archers HUNTER and BAERIN, set as the
    # entry says (level, hit points, THAC0, dexterity, a warrior's saving throws at his level, neutral, his own
    # script over SCS's ranged one, no dialog, his death variable, only his own items and weapon proficiencies),
    # his script compiled, and in PRISMCUT, as Greywolf arrives, the line that has the engine bring the Kestrel the
    # difficulty calls for. 'short': the game's table of warriors' saving throws ends below level 6, so the seasoned
    # Kestrel keeps his chassis's, with a warning. 'taken' overwrites an existing BGSEKES1. 'bare': a game without
    # those archers makes neither, compiles nothing and leaves the cutscene as it is.
    _fake_game(tmp_path)
    (tmp_path / 'fixture/b-hkpcut.baf').write_text(PRISMCUT, encoding='ascii')
    (tmp_path / 'fixture/extra.tp2').write_text(
        'BACKUP ~fixture/backup-extra~\nAUTHOR ~BGSE test~\nBEGIN ~Greywolf~\nCOMPILE ~fixture/b-hkpcut.baf~\n',
        encoding='ascii')
    _run(tmp_path, 'fixture/extra.tp2', '--force-install-list', '0')
    compiled = next(p for p in (tmp_path / 'override').iterdir() if p.name.lower() == 'b-hkpcut.bcs').read_bytes()
    (tmp_path / 'override/PRISMCUT.BCS').write_bytes(compiled)
    (tmp_path / 'override/DW1RANGE.BCS').write_bytes(compiled)
    for item in ('LEAT01', 'BOW05', 'SW1H07', 'AROW01', 'LEAT04', 'BOW01', 'AROW10', 'AROW09', 'AROW08'):
        (tmp_path / f'override/{item}.ITM').write_bytes(b'ITM V1  ' + bytes(0x72 - 8))
    if variant != 'bare':
        # The chassis trained in other weapons (two stars in the long sword) than the entry gives Kestrel, with
        # saving throws of their own.
        for chassis in ('HUNTER', 'BAERIN'):
            data = bytearray(_cre(['DW#GPSHT', '', '', '', 'DW1RANGE'], [], 2, (5, 0, 0)))
            data[0x54:0x59] = CHASSIS_SAVES
            struct.pack_into('<II', data, 0x2C4, len(data), 1)
            data += struct.pack('<HBBiIBBI', 233, 1, 0, 2, 90, 9, 0, 0).ljust(48, b'\0')
            (tmp_path / f'override/{chassis}.CRE').write_bytes(bytes(data))
        table = SAVEWAR if variant in ('plain', 'taken') else re.sub(r' (?:\d5|\d6|5|6)(?= |\n|$)', '', SAVEWAR)
        (tmp_path / 'override/SAVEWAR.2DA').write_text(table, encoding='ascii')
    if variant == 'taken':
        (tmp_path / 'override/BGSEKES1.CRE').write_bytes(_cre(['DW#OTHER', '', '', '', ''], []))
    tlk = tmp_path / 'lang/en_us/dialog.tlk'
    before = _snapshot(tmp_path)
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output, output
    installed = _snapshot(tmp_path)
    cut = re.sub(r' *//[^\n]*', '', _decompile(tmp_path, ['PRISMCUT'])['PRISMCUT'])
    line = 'EEex_LuaAction("if BGSE_Companion then BGSE_Companion(EEex_LuaAction_Object) end")'
    if variant == 'bare':
        assert 'this game lacks hunter.cre, so bgsekes1.cre is not made' in output, output
        assert 'BGSE encounter: 0 designed creatures changed, 0 lines added to dialogues, 0 new creatures made.' in output
        assert not any(name.startswith(('override/bgsekes', 'override/bgsekest')) for name in installed)
        assert installed['override/prismcut.bcs'] == before['override/prismcut.bcs'] and line not in cut
    else:
        assert 'BGSE encounter: 1 designed creatures changed, 0 lines added to dialogues, 2 new creatures made.' in output
        assert ('    JumpToPoint([1267.2579])\n    ' + line + '\n    MoveToPoint([785.2742])\n') in cut, cut
        assert cut.count('EEex_LuaAction(') == 1, cut
        kept = 'BGSE encounter: bgsekes2.cre keeps the saving throws of baerin.cre: this game has no table for its class at level 6'
        assert (kept in output) == (variant == 'short'), output
        assert 'bgsekes1.cre keeps the saving throws' not in output, output
        assert 'another mod has bgsekes1.cre' not in output, output
        for name, (level, hp, thac0, dex, items, charges, profs) in KESTRELS.items():
            assert _proficiencies(installed[f'override/{name}.cre']) == profs, name
            data = installed[f'override/{name}.cre']
            saves = CHASSIS_SAVES if variant == 'short' and level == 6 else bytes(10 * t + level for t in range(1, 6))
            assert data[0x54:0x59] == saves, (name, list(data[0x54:0x59]))
            assert (data[0x234], struct.unpack_from('<hh', data, 0x24), data[0x52], data[0x23C]) == (level, (hp, hp), thac0, dex)
            assert (data[0x270], data[0x27B]) == (128, 0x22)
            scripts = [data[o:o + 8].rstrip(b'\0') for o in range(0x248, 0x270, 8)]
            assert scripts == [b'BGSEKEST', b'', b'', b'', b'DW1RANGE'], scripts
            assert data[0x280:0x2A0].rstrip(b'\0') == b'Kestrel' and data[0x2CC:0x2D4].rstrip(b'\0') == b''
            assert _tlk_text(tlk.read_bytes(), struct.unpack_from('<I', data, 0x08)[0]) == 'Kestrel'
            assert _items_of(data) == items, (name, _items_of(data))
            slot_at, item_at, _ = struct.unpack_from('<III', data, 0x2B8)
            words = struct.unpack_from('<40H', data, slot_at)
            for slot, count in charges.items():
                assert struct.unpack_from('<H', data, item_at + 20 * words[slot] + 10)[0] == count, (name, slot)
        script = _decompile(tmp_path, ['BGSEKEST'])['BGSEKEST']
        assert 'Allegiance("Greywolf",ENEMY)' in script and 'EscapeArea()' in script and 'MoveToObject("Greywolf")' in script
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


MULAHEY_AREA = """IF
  Global("DMWWMulaheyFlunky","MYAREA",1)
  Global("DW#Mulahey_Override","GLOBAL",0)
  DifficultyGT(3)
THEN
  RESPONSE #100
    SetGlobal("DMWWMulaheyFlunky","MYAREA",0)
    CreateCreature("dw#mulkc",[217.591],5)
END
"""
LAMALHA_BAF = """IF
  See([PC])
  NumTimesTalkedTo(0)
THEN
  RESPONSE #100
    SmallWait(2)
    FaceObject([PC])
    StartDialogue("lamalh",[PC])
END
"""
DRASUS_BAF = """IF
  See([PC])
  NumTimesTalkedTo(0)
THEN
  RESPONSE #100
    StartDialogNoSetInterrupt(LastSeenBy)
END
"""


@pytest.mark.parametrize('variant', ['plain', 'edited'])
def test_boss02_encounters_overwrite_slots_unslotted_items_talks_and_mulahey_waves(tmp_path: Path, variant: str) -> None:
    _fake_game(tmp_path)
    (tmp_path / 'fixture/bg5405.baf').write_text(MULAHEY_AREA, encoding='ascii')
    (tmp_path / 'fixture/lamalha.baf').write_text(LAMALHA_BAF, encoding='ascii')
    (tmp_path / 'fixture/drasus.baf').write_text(DRASUS_BAF, encoding='ascii')
    (tmp_path / 'fixture/extra.tp2').write_text(
        'BACKUP ~fixture/backup-extra~\nAUTHOR ~BGSE test~\nBEGIN ~BOSS-02~\n'
        'COMPILE ~fixture/bg5405.baf~\nCOMPILE ~fixture/lamalha.baf~\nCOMPILE ~fixture/drasus.baf~\n',
        encoding='ascii')
    _run(tmp_path, 'fixture/extra.tp2', '--force-install-list', '0')
    for res in ('SPPR312', 'SPPR308', 'SPPR316', 'SPPR314'):
        s = bytearray(_spl(2))
        struct.pack_into('<I', s, 0x34, 3)
        (tmp_path / f'override/{res}.SPL').write_bytes(bytes(s))
    for res in ('SPWI118', 'SPWI104', 'SPWI116', 'SPWI102', 'SPWI114'):
        s = bytearray(_spl(1))
        struct.pack_into('<I', s, 0x34, 1)
        (tmp_path / f'override/{res}.SPL').write_bytes(bytes(s))
    for item in ('AROW08', 'AROW09', 'AROW04', 'AROW01', 'AROW10', 'POTN09', 'POTN08', 'POTN14', 'POTN28'):
        (tmp_path / f'override/{item}.ITM').write_bytes(b'ITM V1  ' + bytes(0x72 - 8))

    mulahe_book = {(0, 3): ['SPPR312', 'SPPR312', 'SPPR308', 'SPPR316'] if variant == 'plain' else ['SPPR314']}
    (tmp_path / 'override/MULAHE.CRE').write_bytes(_book_cre(mulahe_book, 11 if variant == 'plain' else 22))
    (tmp_path / 'override/DW#MULKC.CRE').write_bytes(_cre(['', '', '', '', ''], []))
    (tmp_path / 'override/LAMALH.CRE').write_bytes(_cre(['', 'LAMALHA', '', '', ''], []))
    (tmp_path / 'override/DRASUS.CRE').write_bytes(_cre(['', 'DRASUS', '', '', ''], []))
    telka_items = ([('AROW08', 13, 20), ('AROW09', None, 20), ('AROW04', None, 20)] if variant == 'plain' else
                   [('AROW01', 13, 40), ('AROW01', 14, 12), ('AROW10', 15, 5)])
    (tmp_path / 'override/TELKA.CRE').write_bytes(_book_cre({}, 7, telka_items))
    maneir = bytearray(_cre(['', '', '', '', ''], []))
    maneir[0x238] = 12 if variant == 'plain' else 18
    (tmp_path / 'override/MANEIR.CRE').write_bytes(bytes(maneir))
    # Drakar's only POTN09 is unslotted (slot None); carries must ignore unslotted records and place a real one.
    (tmp_path / 'override/DRAKAR.CRE').write_bytes(_book_cre({}, 11, [('POTN08', 18, 2), ('POTN09', None, 1)]))
    venkt_items = ([('POTN08', 18, 1), ('POTN08', 19, 1), ('POTN08', None, 1)] if variant == 'plain' else
                   [('POTN08', 18, 1), ('POTN08', 19, 1), ('POTN09', 20, 3)])
    venkt_book = {(1, 1): ['SPWI118', 'SPWI104', 'SPWI116', 'SPWI116', 'SPWI114'] if variant == 'plain' else ['SPWI114']}
    (tmp_path / 'override/VENKT.CRE').write_bytes(_book_cre(venkt_book, 9, venkt_items))
    (tmp_path / 'override/TAUGOS.CRE').write_bytes(_patch_cre(
        _book_cre({}, items=[('POTN28' if variant == 'plain' else 'MISC01', 18), ('POTN27', 19)]),
        scripts=['DW#TAUG', 'BANDIT', '', '', 'DW1MELGE']))
    ardeno_items = [('COMPS01', 9), ('SW1H01', 21 if variant == 'plain' else None)]
    if variant == 'edited':
        ardeno_items.extend(('MISC01', slot) for slot in range(21, 37))
    (tmp_path / 'override/ARDENO.CRE').write_bytes(_book_cre({}, items=ardeno_items))
    (tmp_path / 'override/GENTHO.CRE').write_bytes(_book_cre({}, 13, []))

    before = _snapshot(tmp_path)
    lam_src = _decompile(tmp_path, ['LAMALHA'])['LAMALHA']
    dra_src = _decompile(tmp_path, ['DRASUS'])['DRASUS']
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output, output
    installed = _snapshot(tmp_path)

    mulahe = installed['override/mulahe.cre']
    assert mulahe[0x23B] == 17
    assert Counter(_book_of(mulahe)[0][(0, 3)]) == Counter(['SPPR312', 'SPPR308', 'SPPR316'])
    area_baf = _decompile(tmp_path, ['BG5405'])['BG5405']
    assert 'BGSEMulaheyWave' in area_baf and '[360.380]' in area_baf and 'BGSE.gate:on()' in area_baf

    assert installed['override/lamalh.cre'][0x250:0x258] == b'BGSELAMA'
    assert installed['override/drasus.cre'][0x250:0x258] == b'BGSEDRAS'
    assert _decompile(tmp_path, ['BGSELAMA'])['BGSELAMA'] == hook_rule.patch_talk(lam_src, 'BGSELAMA', own=True)[0]
    assert _decompile(tmp_path, ['BGSEDRAS'])['BGSEDRAS'] == hook_rule.patch_talk(dra_src, 'BGSEDRAS', own=True)[0]

    telka = installed['override/telka.cre']
    assert {s: _items_of(telka)[s] for s in (13, 14, 15)} == {13: 'AROW08', 14: 'AROW09', 15: 'AROW04'}
    slot_at, item_at, _ = struct.unpack_from('<III', telka, 0x2B8)
    words = struct.unpack_from('<40H', telka, slot_at)
    assert [struct.unpack_from('<H', telka, item_at + 20 * words[s] + 10)[0] for s in (13, 14, 15)] == [20, 20, 20]

    assert installed['override/maneir.cre'][0x238] == 15
    assert _items_of(installed['override/drakar.cre'])[21] == 'POTN09'

    venkt = installed['override/venkt.cre']
    assert Counter(_book_of(venkt)[0][(1, 1)]) == Counter(['SPWI118', 'SPWI104', 'SPWI116', 'SPWI116', 'SPWI102'])
    assert _items_of(venkt)[20] == 'POTN08'
    vslot, vitem, _ = struct.unpack_from('<III', venkt, 0x2B8)
    vwords = struct.unpack_from('<40H', venkt, vslot)
    assert struct.unpack_from('<H', venkt, vitem + 20 * vwords[20] + 10)[0] == 1
    assert _items_of(installed['override/gentho.cre'])[21] == 'POTN14'
    taugos = installed['override/taugos.cre']
    assert taugos[0x248:0x270] == before['override/taugos.cre'][0x248:0x270]
    assert _items_of(taugos) == {18: 'POTN28', 19: 'POTN27'}
    ardeno = installed['override/ardeno.cre']
    assert _items_of(ardeno)[9] == 'COMPS01' and b'SW1H01' in ardeno
    assert {'POTN08', 'POTN09'} <= set(_items_of(ardeno).values())
    for cre, potions in ((taugos, {'POTN28'}), (ardeno, {'POTN08', 'POTN09'})):
        slots, items = struct.unpack_from('<II', cre, 0x2b8)
        for slot, item in _items_of(cre).items():
            if item in potions:
                index = struct.unpack_from('<H', cre, slots + 2 * slot)[0]
                assert struct.unpack_from('<H', cre, items + 20 * index + 10)[0] == 1

    _install(tmp_path, '--force-uninstall-list', '0', '--force-install-list', '0')
    assert _snapshot(tmp_path) == installed
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


@pytest.mark.parametrize('variant', ['typo', 'edited', 'fallback'])
def test_ppdjinn2_overwrite_assigns_hooked_djinni_script_and_restores_cleanly(tmp_path: Path, variant: str) -> None:
    _fake_game(tmp_path)
    bcs_name = 'DJINNI01' if variant == 'fallback' else 'PPDJINN2'
    (tmp_path / f'fixture/{bcs_name.lower()}.baf').write_text(
        'IF\n  See(NearestEnemyOf(Myself))\nTHEN\n  RESPONSE #100\n    AttackReevaluate(NearestEnemyOf(Myself),30)\nEND\n',
        encoding='ascii')
    (tmp_path / 'fixture/djinni.tp2').write_text(
        f'BACKUP ~fixture/backup-djinni~\nAUTHOR ~BGSE test~\nBEGIN ~djinni~\nCOMPILE ~fixture/{bcs_name.lower()}.baf~\n',
        encoding='ascii')
    _run(tmp_path, 'fixture/djinni.tp2', '--force-install-list', '0')
    old_default = '"djinni0' if variant == 'typo' else ('CUSTOMDJ' if variant == 'edited' else '')
    (tmp_path / 'override/PPDJINN2.CRE').write_bytes(_cre(['', '', '', '', old_default], []))

    before = _snapshot(tmp_path)
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output, output
    installed = _snapshot(tmp_path)
    assert installed['override/ppdjinn2.cre'][0x268:0x270] == bcs_name.encode('ascii').ljust(8, b'\x00')
    registry = installed['override/m_bgsehk.lua'].decode('ascii')
    assert f"['{bcs_name.lower()}']='auto'," in registry

    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


def _fx_v1(opcode: int, target: int = 1, p1: int = 0, p2: int = 0, timing: int = 1, duration: int = 0,
           res: str = '', prob1: int = 100, prob2: int = 0, save: int = 0, resist: int = 0) -> bytes:
    return struct.pack('<HBBiIBBIBB8siiIiI', opcode, target, 0, p1, p2, timing, resist, duration,
                       prob1, prob2, res.encode('ascii'), 0, 0, save, 0, 0)


def _patch_cre(data: bytes, *, cls: int | None = None, level: int | None = None, hp: int | None = None,
               thac0: int | None = None, scripts: list[str] | None = None, effs=()) -> bytes:
    buf = bytearray(data)
    if cls is not None:
        buf[0x273] = cls
    if level is not None:
        buf[0x234] = level
    if hp is not None:
        struct.pack_into('<HH', buf, 0x24, hp, hp)
    if thac0 is not None:
        buf[0x52] = thac0 & 0xFF
    if scripts is not None:
        for i, name in enumerate(scripts):
            buf[0x248 + 8 * i:0x250 + 8 * i] = name.encode('ascii').ljust(8, b'\0')
    if effs:
        fx_off, fx_cnt = struct.unpack_from('<II', buf, 0x2C4)
        assert fx_cnt == 0 and buf[0x33] == 0
        blob = b''.join(effs)
        assert fx_off == len(buf)
        struct.pack_into('<II', buf, 0x2C4, fx_off, len(effs))
        buf.extend(blob)
    return bytes(buf)


def _cre_effects_v1(data: bytes):
    assert data[0x33] == 0
    fx_off, fx_cnt = struct.unpack_from('<II', data, 0x2C4)
    out = []
    for i in range(fx_cnt):
        op, target, _, p1, p2, timing, resist, dur = struct.unpack_from('<HBBiIBBI', data, fx_off + 48 * i)
        out.append((op, target, p1, p2, timing, resist, dur))
    return out


def _itm_file(*, flags: int = 0x2C, usab3: int = 0x2F, ab_cnt: int = 1, eq_effects=(), hdr_effects=()) -> bytes:
    head = bytearray(0x72)
    head[:8] = b'ITM V1  '
    struct.pack_into('<II', head, 0x08, 0xFFFFFFFF, 0xFFFFFFFF)
    struct.pack_into('<IH', head, 0x18, flags, 20)
    head[0x29] = usab3
    head[0x31] = 94
    struct.pack_into('<I', head, 0x34, 750)
    ab_off = 0x72
    fx_off = ab_off + 56 * ab_cnt
    struct.pack_into('<IHIHH', head, 0x64, ab_off, ab_cnt, fx_off, 0, len(eq_effects))
    abilities = bytearray()
    all_fx = b''.join(eq_effects)
    fx_idx = len(eq_effects)
    for i in range(ab_cnt):
        ab = bytearray(56)
        ab[0] = 1
        ab[2] = 3 if i > 0 else 1
        if ab_cnt == 1 or i > 0:
            ab[4:12] = b'ISW1H44\0'
        ab[0x0C] = 1
        struct.pack_into('<H', ab, 0x0E, 1)
        ab[0x12] = 5
        struct.pack_into('<hBBBBhH', ab, 0x14, 0, 8, 0, 1, 0, 0, 3)
        hfx = hdr_effects[i] if i < len(hdr_effects) else ()
        struct.pack_into('<HH', ab, 0x1E, len(hfx), fx_idx)
        fx_idx += len(hfx)
        all_fx += b''.join(hfx)
        abilities += ab
    return bytes(head + abilities + all_fx)


@pytest.mark.parametrize('variant', ['vanilla', 'edited', 'magic', 'no-dispel', 'absent'])
def test_dispel_arrow_only_replaces_ranged_dispels(tmp_path: Path, variant: str) -> None:
    _fake_game(tmp_path)
    dispel = _fx_v1(58, 2)
    other = _fx_v1(146, 2, res='ONHIT', p2=2)
    ranged = [dispel] if variant != 'no-dispel' else [other]
    if variant == 'edited':
        ranged = [other, _fx_v1(58, 1, -7, 5, 9, 15, 'OLD', 14, 3, 8, 1), dispel, other]
    last = [_fx_v1(402, 2, res='cbmarow')] if variant == 'magic' else [other]
    data = bytearray(_itm_file(flags=0x6c, ab_cnt=3, eq_effects=[dispel], hdr_effects=[[dispel], ranged, last]))
    data[0x72 + 56] = data[0x72 + 112] = 2
    if variant != 'absent':
        (tmp_path / 'override/AROW07.ITM').write_bytes(data)
    before = _snapshot(tmp_path)
    output = _install(tmp_path, '--force-install-list', '0')
    installed = _snapshot(tmp_path)
    arrow = installed.get('override/arow07.itm')
    if variant == 'absent':
        assert arrow is None and output.count('AROW07.ITM is not in this game') == 1
    elif variant in ('magic', 'no-dispel'):
        assert arrow == data
    else:
        fx = parse_itm(arrow, 'AROW07')
        a, b, c = fx['abilities']
        assert fx['equipping'][0]['opcode'] == a['effects'][0]['opcode'] == 58
        assert [e['res'] for e in c['effects']] == ['ONHIT']
        expected = ['ONHIT', 'BGSEARW', 'ONHIT'] if variant == 'edited' else ['BGSEARW']
        assert [e['res'] for e in b['effects']] == expected
        pos = struct.unpack_from('<I', arrow, 0x6a)[0] + (2 + expected.index('BGSEARW')) * 48
        assert arrow[pos:pos + 48] == _fx_v1(402, 2, res='BGSEARW', resist=2)
    _install(tmp_path, '--force-uninstall-list', '0', '--force-install-list', '0')
    assert _snapshot(tmp_path) == installed
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


@pytest.mark.parametrize('game', ['bgee', 'eet', 'bg2ee'])
def test_party_required_entrances(tmp_path: Path, game: str) -> None:
    _fake_game(tmp_path, game=game)
    routes = {'5404': ['5405'], '1900': ['1901'], '2100': ['2101'], '1802': ['1803'],
              '0614': ['0615', '0615'], '0621': ['0615'], '1008': ['1009', '1010'], '1010': ['1009'],
              '1009': ['1010'], '1503': ['1504'], '0514': ['0506', '0516'], '1003': ['1002'],
              '0123': ['0125'], '0200': ['0108'], '0109': ['0108', '0108'], '0111': ['0108'],
              '0108': ['0109', '0109', '0111', '0200'], '2600': [], '9999': [],
              '2608': ['2626'], '2627': ['2626'], '2628': ['2626'], '2629': ['2626'],
              '2632': ['2626'], '2633': ['2626'], '0114': ['0112'], '0224': ['0112'],
              '0225': ['0112'], '0226': ['0112'], '0112': ['0114', '0224', '0225', '0226']}
    expected = {}
    for prefix in ('BG', 'AR'):
        for source, destinations in routes.items():
            entries = [(2, prefix.lower() + d, 0x80000200) for d in destinations]
            entries += [(2, prefix + '2600', 0), (2, prefix + '5506', 0), (1, prefix + '0125', 0), (2, 'ZZ0125', 1),
                        (2, prefix + '0125', 0x804), (2, prefix + '9999', 8)]
            if source != '0123':
                entries.append((2, prefix + '0125', 0))
            area = bytearray(0x184 + 0xc4 * len(entries))
            area[:8] = b'AREAV1.0'
            struct.pack_into('<HI', area, 0x5a, len(entries), 0x184)
            for i, (kind, dest, flags) in enumerate(entries):
                off = 0x184 + 0xc4 * i
                stairs = {'0109': [b'Door0108a', b'Door0108b'], '0111': [b'Door0108'], '0200': [b'Dor0108'],
                          '0108': [b'Door0109a', b'Door0109b', b'Door0111', b'Door0200']}
                door = stairs[source][i] if source in stairs and i < len(destinations) else b'OtherName'
                struct.pack_into('<32sH', area, off, door, kind)
                struct.pack_into('<8s', area, off + 0x38, dest.encode('ascii'))
                struct.pack_into('<I', area, off + 0x60, flags)
            name = f'override/{prefix}{source}.are'
            (tmp_path / name).write_bytes(area)
            if (game, prefix) in [('bgee', 'AR'), ('eet', 'BG')]:
                for i in range(len(destinations)):
                    area[0x184 + 0xc4 * i + 0x60] |= 4
            expected[name.lower()] = bytes(area)
    before = _snapshot(tmp_path)
    _install(tmp_path, '--force-install-list', '0')
    installed = _snapshot(tmp_path)
    for name, wanted in expected.items():
        assert installed[name] == wanted, name
    _install(tmp_path, '--force-uninstall-list', '0', '--force-install-list', '0')
    assert _snapshot(tmp_path) == installed
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


@pytest.mark.parametrize('variant', ['plain', 'edited'])
def test_boss03_encounters_and_resources(tmp_path: Path, variant: str) -> None:
    _fake_game(tmp_path)
    (tmp_path / 'override/STATE.IDS').write_text(
        'IDS V1.0\n0x00000FC0 STATE_REALLY_DEAD\n0x00000001 STATE_CHARMED\n0x00000020 STATE_HELPLESS\n',
        encoding='ascii')
    (tmp_path / 'override/SNDSLOT.IDS').write_text(
        'IDS V1.0\n0 INITIAL_MEETING\n1 BATTLE_CRY3\n2 BATTLE_CRY4\n3 BATTLE_CRY5\n', encoding='ascii')
    (tmp_path / 'override/GTIMES.IDS').write_text(
        'IDS V1.0\n' + ''.join(f'{s} {n}\n' for n, s in GTIMES.items()) + '12 TWO_ROUNDS\n24 FOUR_ROUNDS\n',
        encoding='ascii')
    (tmp_path / 'override/TRIGGER.IDS').write_text(
        TRIGGER + '0x410E EEex_LuaTrigger(S:Chunk*)\n0x4037 StateCheck(O:Object*,I:State*State)\n', encoding='ascii')
    (tmp_path / 'override/ACTION.IDS').write_text(
        ACTION + '472 EEex_LuaAction(S:Chunk*)\n139 VerbalConstant(O:Object*,I:Constant*SndSlot)\n'
        '337 ReallyForceSpellPoint(P:Target*,I:Spell*Spell)\n', encoding='ascii')

    (tmp_path / 'fixture/bg2101.baf').write_text(
        'IF\n  Global("EnteredArea","MYAREA",0)\nTHEN\n  RESPONSE #100\n    SetGlobal("EnteredArea","MYAREA",1)\nEND\n',
        encoding='ascii')
    (tmp_path / 'fixture/ar2101.baf').write_text(
        'IF\n  Global("UnrelatedBG2","MYAREA",0)\nTHEN\n  RESPONSE #100\n    SetGlobal("UnrelatedBG2","MYAREA",1)\nEND\n',
        encoding='ascii')
    (tmp_path / 'fixture/centeol.baf').write_text(
        'IF\n  See([PC])\n  !Allegiance(Myself,ENEMY)\n  !StateCheck(Myself,STATE_CHARMED)\n'
        '  NumTimesTalkedTo(0)\nTHEN\n  RESPONSE #100\n    SmallWait(2)\n'
        '    StartDialogue("centeo",[PC])\nEND\n', encoding='ascii')
    (tmp_path / 'fixture/zhalimar.baf').write_text(
        'IF\n  See([PC])\n  NumTimesTalkedTo(0)\nTHEN\n  RESPONSE #100\n    SmallWait(2)\n'
        '    StartDialogue("zhalim",[PC])\nEND\n', encoding='ascii')
    (tmp_path / 'fixture/davaeorn.baf').write_text(
        'IF\n  Detect([PC])\n  NumTimesTalkedTo(0)\nTHEN\n  RESPONSE #100\n'
        '    VerbalConstant(Myself,INITIAL_MEETING)\n'
        '    StartDialogue("davaeo",LastSeenBy(Myself))\nEND\n\n'
        'IF\n  !GlobalTimerNotExpired("castspell","LOCALS")\n  Range(NearestEnemyOf(Myself),5)\n'
        '  !StateCheck(LastSeenBy(Myself),STATE_HELPLESS)\n  Global("DavaeornTelTrack","LOCALS",0)\n'
        '  HaveSpell(WIZARD_DIMENSION_DOOR)\nTHEN\n  RESPONSE #100\n'
        '    SetGlobal("DavaeornTelTrack","LOCALS",1)\n'
        '    ReallyForceSpellPoint([788.460],WIZARD_DIMENSION_DOOR)\n'
        '    RemoveSpell(WIZARD_DIMENSION_DOOR)\nEND\n\n'
        'IF\n  !GlobalTimerNotExpired("castspell","LOCALS")\n  Range(NearestEnemyOf(Myself),5)\n'
        '  Global("DavaeornTelTrack","LOCALS",1)\n  HaveSpell(WIZARD_DIMENSION_DOOR)\nTHEN\n  RESPONSE #100\n'
        '    SetGlobal("DavaeornTelTrack","LOCALS",0)\n'
        '    ReallyForceSpellPoint([714.888],WIZARD_DIMENSION_DOOR)\n'
        '    RemoveSpell(WIZARD_DIMENSION_DOOR)\nEND\n\n'
        'IF\n  See(NearestEnemyOf(Myself))\nTHEN\n  RESPONSE #100\n'
        '    AttackReevaluate(NearestEnemyOf(Myself),30)\nEND\n', encoding='ascii')
    (tmp_path / 'fixture/boss03.tp2').write_text(
        'BACKUP ~fixture/backup-boss03~\nAUTHOR ~BGSE test~\nBEGIN ~BOSS-03~\n'
        'COMPILE ~fixture/bg2101.baf~\nCOMPILE ~fixture/ar2101.baf~\n'
        'COMPILE ~fixture/centeol.baf~\nCOMPILE ~fixture/zhalimar.baf~\nCOMPILE ~fixture/davaeorn.baf~\n',
        encoding='ascii')
    _run(tmp_path, 'fixture/boss03.tp2', '--force-install-list', '0')

    wiz_by_lvl = {
        1: ('SPWI101', 'SPWI103', 'SPWI106', 'SPWI112', 'SPWI114', 'SPWI116', 'SPWI118'),
        2: ('SPWI201', 'SPWI204', 'SPWI205', 'SPWI206', 'SPWI211', 'SPWI212', 'SPWI215', 'SPWI219'),
        3: ('SPWI302', 'SPWI303', 'SPWI304', 'SPWI305', 'SPWI306', 'SPWI308', 'SPWI311', 'SPWI312',
            'SPWI316', 'SPWI318', 'SPWI319'),
        4: ('SPWI402', 'SPWI404', 'SPWI406', 'SPWI408', 'SPWI411', 'SPWI412'),
        5: ('SPWI503', 'SPWI508', 'SPWI512', 'SPWI522', 'SPWI523', 'SPWI524'),
    }
    for lvl, names in wiz_by_lvl.items():
        for res in names:
            s = bytearray(_spl(1))
            struct.pack_into('<I', s, 0x34, lvl)
            (tmp_path / f'override/{res}.SPL').write_bytes(bytes(s))
    sp516_extra = [(215, 1, 0, 0, 18, 'SPELEMND'), (177, 1, 0, 1, 0, 'CBMWLF'), (142, 1, 131, 0, 18, '')]
    if variant == 'edited':
        sp516_extra = [(165, 1, 0, 0, 12, ''), (142, 1, 131, 0, 12, ''), (215, 1, 0, 0, 12, 'SPELEMND')] + sp516_extra
    sp516 = bytearray(_spl(1, opcode=165, target=1, extra=sp516_extra))
    struct.pack_into('<I', sp516, 0x34, 5)
    (tmp_path / 'override/SPWI516.SPL').write_bytes(bytes(sp516))

    pri_by_lvl = {
        1: ('SPPR101',),
        3: ('SPPR306', 'SPPR308', 'SPPR314', 'SPPR321'),
        4: ('SPPR404', 'SPPR406', 'SPPR408'),
        5: ('SPPR502', 'SPPR503'),
    }
    for lvl, names in pri_by_lvl.items():
        for res in names:
            s = bytearray(_spl(2))
            struct.pack_into('<I', s, 0x34, lvl)
            (tmp_path / f'override/{res}.SPL').write_bytes(bytes(s))
    for res in ('DW#MS11', 'DW#MS4'):
        (tmp_path / f'override/{res}.SPL').write_bytes(_spl(4))

    for item in ('WAND06', 'WAND07', 'WAND11', 'SCRL1O', 'POTN08', 'POTN09', 'POTN14', 'BRAC02', 'DW#SWD02'):
        (tmp_path / f'override/{item}.ITM').write_bytes(b'ITM V1  ' + bytes(0x72 - 8))
    if variant == 'plain':
        sw1h44 = _itm_file(flags=0x2C, usab3=0x2F, ab_cnt=1)
    else:
        sw1h44 = _itm_file(
            flags=0x2E, usab3=0x3F, ab_cnt=2,
            eq_effects=[_fx_v1(0, 1, 1, 0, 2), _fx_v1(319, 2, 0, 9, 2, res='C0SHAPE_')],
            hdr_effects=[[_fx_v1(12, 2, 0, 0x10000, 1)], [_fx_v1(12, 2, 0, 0x10000, 1)]],
        )
    (tmp_path / 'override/SW1H44.ITM').write_bytes(sw1h44)

    (tmp_path / 'override/SPIDPH.CRE').write_bytes(_cre(['', '', '', '', ''], []))
    cent_items = [('WAND06', 18, 1)] if variant == 'plain' else [('WAND06', 18, 1), ('WAND06', None, 2)]
    cent_book = {} if variant == 'plain' else {(1, 1): ['SPWI101', 'SPWI101'], (1, 4): ['SPWI402']}
    (tmp_path / 'override/CENTEO.CRE').write_bytes(_patch_cre(
        _book_cre(cent_book, items=cent_items, name='CENTEOL'),
        cls=3 if variant == 'plain' else 2, hp=30 if variant == 'plain' else 99,
        scripts=['CIT', 'CENTEOL', '', '', 'DW1MELGE'] if variant == 'plain' else ['', '', 'CENTEOL', '', 'EDITED'],
    ))
    (tmp_path / 'override/HAREIS.CRE').write_bytes(_book_cre(
        {(2, 1): ['DW#MS11'], (1, 1): ['SPWI101']},
        items=[('SCRL1I', None if variant == 'plain' else 18), ('DAGG01', None), ('POTN26', 20)]))

    nat_items = [('SCRL1O', 18, 1)] if variant == 'plain' else [('SCRL1O', 18, 1), ('SCRL1O', None, 1)]
    nat_book = {(2, 1): ['DW#MS11']} if variant == 'plain' else {(2, 1): ['DW#MS11', 'DW#MS4'], (1, 1): ['SPWI101']}
    (tmp_path / 'override/NATASH.CRE').write_bytes(_patch_cre(
        _book_cre(nat_book, items=nat_items, name='NATASHA'),
        scripts=['', '', '', '', ''],
    ))

    ogre_items = [] if variant == 'plain' else [('WAND06', 9, 1)]
    ogre_effs = () if variant == 'plain' else (_fx_v1(98, 1, 1, 2, 9), _fx_v1(0, 1, 1, 0, 9))
    ogre_book = {} if variant == 'plain' else {(1, 1): ['SPWI101', 'SPWI101'], (1, 3): ['SPWI302']}
    (tmp_path / 'override/OGREMA03.CRE').write_bytes(_patch_cre(
        _book_cre(ogre_book, items=ogre_items),
        cls=19, level=4 if variant == 'plain' else 10, hp=40 if variant == 'plain' else 110,
        thac0=16 if variant == 'plain' else 7, scripts=['', '', '', '', ''], effs=ogre_effs,
    ))

    dava_book = {} if variant == 'plain' else {(1, 3): ['SPWI302', 'SPWI302'], (1, 5): ['SPWI503']}
    (tmp_path / 'override/DAVAEO.CRE').write_bytes(_patch_cre(
        _book_cre(dava_book, items=[('WAND02', None if variant == 'plain' else 18), ('MAGE05', 4)], name='Davaeorn'),
        scripts=['DAVAEORN', '', '', '', ''] if variant == 'plain' else ['', 'DAVAEORN', '', '', ''],
    ))

    (tmp_path / 'override/ZHALIM.CRE').write_bytes(_patch_cre(
        _book_cre({}, items=[] if variant == 'plain' else [('POTN09', 19)], name='ZHALIMAR'),
        scripts=['', 'ZHALIMAR', '', '', ''] if variant == 'plain' else ['', '', 'ZHALIMAR', '', ''],
    ))
    alai_items = [('WAND07', 18, 5)] if variant == 'plain' else [('WAND07', 3, 5), ('WAND07', None, 2)]
    (tmp_path / 'override/ALAI.CRE').write_bytes(_patch_cre(
        _book_cre({} if variant == 'plain' else {(1, 3): ['SPWI302']}, items=alai_items),
        scripts=['', '', '', '', ''],
    ))
    aasim_items = [('WAND11', 18, 5)] if variant == 'plain' else [('WAND11', 18, 5), ('WAND11', None, 1)]
    (tmp_path / 'override/AASIM.CRE').write_bytes(_patch_cre(
        _book_cre({} if variant == 'plain' else {(0, 3): ['SPPR308']}, items=aasim_items),
        scripts=['', '', '', '', ''],
    ))
    (tmp_path / 'override/DIYAB.CRE').write_bytes(_patch_cre(
        _book_cre({} if variant == 'plain' else {(0, 1): ['SPPR101'], (0, 3): ['SPPR321'], (0, 5): ['SPPR502']}),
        scripts=['', '', '', '', ''],
    ))
    (tmp_path / 'override/NAAMAN.CRE').write_bytes(_patch_cre(
        _book_cre({} if variant == 'plain' else {(1, 3): ['SPWI303', 'SPWI303']}),
        scripts=['', '', '', '', ''],
    ))
    (tmp_path / 'override/GARDUS.CRE').write_bytes(_patch_cre(
        _book_cre({}, items=[] if variant == 'plain' else [('BRAC02', 9, 1)]),
        scripts=['', '', '', '', ''],
    ))

    before = _snapshot(tmp_path)
    cent_src = _decompile(tmp_path, ['CENTEOL'])['CENTEOL']
    zhal_src = _decompile(tmp_path, ['ZHALIMAR'])['ZHALIMAR']
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output, output
    installed = _snapshot(tmp_path)

    centeo = installed['override/centeo.cre']
    assert centeo[0x273] == 1
    assert struct.unpack_from('<HH', centeo, 0x24) == (54, 54)
    assert 'WAND06' not in _items_of(centeo).values()
    assert centeo[0x268:0x270] == b'BGSECENF'
    assert b"['bgsecenf']='auto'," in installed['override/m_bgsehk.lua']
    fallback = _decompile(tmp_path, ['BGSECENF'])['BGSECENF']
    assert fallback.index('BGSE_Claim') < fallback.index('AttackReevaluate(NearestEnemyOf(Myself),30)')
    assert b'BGSECENT' in centeo[0x248:0x270] and b'CENTEOL' not in centeo[0x248:0x270]
    assert _decompile(tmp_path, ['BGSECENT'])['BGSECENT'] == hook_rule.patch_talk(cent_src, 'BGSECENT', own=True)[0]
    cbook = {k: Counter(v) for k, v in _book_of(centeo)[0].items()}
    assert cbook == {
        (1, 1): Counter(['SPWI112', 'SPWI112', 'SPWI106', 'SPWI118', 'SPWI118']),
        (1, 2): Counter(['SPWI215', 'SPWI215', 'SPWI211', 'SPWI205', 'SPWI212']),
        (1, 3): Counter(['SPWI312', 'SPWI303', 'SPWI311']),
        (1, 4): Counter(['SPWI412', 'SPWI408']),
    }, cbook
    assert installed['override/ar2101.bcs'] == before['override/ar2101.bcs']
    bg2101_baf = _decompile(tmp_path, ['BG2101'])['BG2101']
    assert 'BGSE_Spidph' in bg2101_baf and 'CreateCreature("SPIDPH",[649.269],S)' in bg2101_baf

    hareis = installed['override/hareis.cre']
    assert b'SCRL1I' not in hareis and b'DAGG01' in hareis
    assert {'POTN08', 'POTN26'} <= set(_items_of(hareis).values())
    assert {k: Counter(v) for k, v in _book_of(hareis)[0].items()} == {
        (1, 1): Counter(['SPWI116', 'SPWI116', 'SPWI106', 'SPWI118', 'SPWI114']),
        (1, 2): Counter(['SPWI219', 'SPWI212', 'SPWI212', 'SPWI206']),
        (1, 3): Counter(['SPWI316', 'SPWI312', 'SPWI311', 'SPWI302']),
        (1, 4): Counter(['SPWI411', 'SPWI411', 'SPWI406']),
        (1, 5): Counter(['SPWI508', 'SPWI508']),
        (2, 1): Counter(['DW#MS11']),
    }
    natash = installed['override/natash.cre']
    assert 'SCRL1O' not in _items_of(natash).values()
    assert 'POTN08' in _items_of(natash).values()
    nbook_raw, nknown = _book_of(natash)
    nbook = {k: Counter(v) for k, v in nbook_raw.items()}
    assert 'DW#MS11' not in nbook.get((2, 1), {})
    assert ('DW#MS4', 0, 2) in nknown and nbook[(2, 1)]['DW#MS4'] == 1
    for lvl, expected in (
        (1, ['SPWI112', 'SPWI112', 'SPWI103', 'SPWI118', 'SPWI114']),
        (2, ['SPWI204', 'SPWI204', 'SPWI219', 'SPWI212']),
        (3, ['SPWI319', 'SPWI312', 'SPWI311', 'SPWI304', 'SPWI302']),
        (4, ['SPWI404', 'SPWI406', 'SPWI408']),
        (5, ['SPWI503', 'SPWI512']),
    ):
        assert nbook[(1, lvl)] == Counter(expected), (lvl, nbook)

    kspell = parse_spl(installed['override/bgsekt1c.spl'], 'BGSEKT1C')
    assert kspell['spellType'] == 4 and len(kspell['abilities']) == 1
    assert [(e['opcode'], e['timing'], e['duration'], e['p2'], e['resist'], e['res'])
            for e in kspell['abilities'][0]['effects']] == [
        (321, 1, 0, 0, 0, 'BGSEKT1C'),
        (40, 0, 12, 0, 3, ''),
        (142, 0, 12, 41, 3, ''),
    ]
    kitem_bytes = installed['override/bgsekt01.itm']
    kitem = parse_itm(kitem_bytes, 'BGSEKT01')
    assert (kitem['flags'] & 0x2) == 0 and (kitem['flags'] & 0x44) == 0x44
    assert (kitem_bytes[0x29] & 0x10) == 0
    assert kitem['proficiency'] == 94 and kitem['enchantment'] == 1
    assert not any(e['opcode'] == 319 for e in kitem['equipping'])
    if variant == 'edited':
        assert [e['opcode'] for e in kitem['equipping']] == [0]
    assert len(kitem['abilities']) == 1
    kab = kitem['abilities'][0]
    assert (kab['attackType'], kab['location'], kab['speed'], kab['thac0'],
            kab['dice'], kab['sides'], kab['damageBonus'], kab['damageType']) == (1, 1, 2, 1, 1, 10, 1, 3)
    assert [(e['opcode'], e['target'], e['p1'], e['p2'], e['prob1'], e['prob2'], e['save'], e['res'])
            for e in kab['effects']] == [
        (12, 2, 1, 0x20000, 100, 0, 0, ''),
        (146, 2, 1, 1, 14, 0, 1, 'BGSEKT1C'),
    ]

    ogre = installed['override/ogrema03.cre']
    assert ogre[0x234] == 7 and struct.unpack_from('<HH', ogre, 0x24) == (62, 62) and ogre[0x52] == 13
    assert _items_of(ogre)[9] == 'BGSEKT01'
    ogre_slot_at = struct.unpack_from('<I', ogre, 0x2B8)[0]
    assert struct.unpack_from('<H', ogre, ogre_slot_at + 38 * 2)[0] == 0
    ogre_fx = _cre_effects_v1(ogre)
    assert [(op, p1, p2, tm) for op, _, p1, p2, tm, _, _ in ogre_fx if op == 98] == [(98, 6, 3, 9)]
    if variant == 'edited':
        assert any(op == 0 for op, *_ in ogre_fx)
    obook = {k: Counter(v) for k, v in _book_of(ogre)[0].items()}
    assert {k: obook[k] for k in ((1, 1), (1, 2), (1, 3), (1, 4))} == {
        (1, 1): Counter(['SPWI112', 'SPWI112', 'SPWI103', 'SPWI114']),
        (1, 2): Counter(['SPWI212', 'SPWI212', 'SPWI201']),
        (1, 3): Counter(['SPWI305', 'SPWI318', 'SPWI303']),
        (1, 4): Counter(['SPWI408']),
    }, obook

    sp516p = parse_spl(installed['override/bgse516p.spl'], 'BGSE516P')
    assert [(e['opcode'], e['res']) for e in sp516p['abilities'][0]['effects']] == [(177, 'CBMWLF')]
    dava_baf = _decompile(tmp_path, ['BGSEDAVA'])['BGSEDAVA']
    assert 'BGSE_NoDavaSeq' in dava_baf
    assert 'BGSE_TalkExtras' in dava_baf
    assert 'BGSE_TalkHold' in dava_baf
    assert 'not (BGSE~=nil and BGSE.gate~=nil and BGSE.gate:on()==true)' in dava_baf
    assert "['bgsedava']='auto'," in installed['override/m_bgsehk.lua'].decode('ascii')
    davaeo = installed['override/davaeo.cre']
    assert _items_of(davaeo)[4] == 'MAGE05'
    for enemy in ('centeo', 'davaeo', 'alai', 'aasim'):
        assert b'WAND' not in installed[f'override/{enemy}.cre']
    assert b'BGSEDAVA' in davaeo[0x248:0x270] and b'DAVAEORN' not in davaeo[0x248:0x270]
    dbook = {k: Counter(v) for k, v in _book_of(davaeo)[0].items()}
    assert {k: dbook[k] for k in ((1, 3), (1, 4), (1, 5))} == {
        (1, 3): Counter(['SPWI319', 'SPWI302', 'SPWI308', 'SPWI304', 'SPWI304', 'SPWI311']),
        (1, 4): Counter(['SPWI408', 'SPWI406', 'SPWI402', 'SPWI402']),
        (1, 5): Counter(['SPWI516', 'SPWI523', 'SPWI524', 'SPWI522']),
    }, dbook

    zhalim = installed['override/zhalim.cre']
    assert list(_items_of(zhalim).values()).count('POTN09') == 1
    assert b'BGSEZHAL' in zhalim[0x248:0x270] and b'ZHALIMAR' not in zhalim[0x248:0x270]
    assert _decompile(tmp_path, ['BGSEZHAL'])['BGSEZHAL'] == hook_rule.patch_talk(zhal_src, 'BGSEZHAL', own=True)[0]

    alai = installed['override/alai.cre']
    alai_items = _items_of(alai)
    assert alai_items[3] == 'BRAC02' and 'WAND07' not in alai_items.values()
    assert {'POTN08', 'POTN14'} <= set(alai_items.values())
    assert Counter(_book_of(alai)[0][(1, 3)]) == Counter(['SPWI305', 'SPWI319', 'SPWI306'])

    aasim = installed['override/aasim.cre']
    aasim_items = _items_of(aasim)
    assert 'WAND11' not in aasim_items.values() and 'POTN08' in aasim_items.values()
    assert Counter(_book_of(aasim)[0][(0, 3)]) == Counter(['SPPR306', 'SPPR314', 'SPPR321'])

    diyab_book = {k: Counter(v) for k, v in _book_of(installed['override/diyab.cre'])[0].items()}
    assert {k: diyab_book[k] for k in ((0, 3), (0, 4), (0, 5))} == {
        (0, 3): Counter(['SPPR306', 'SPPR314', 'SPPR308']),
        (0, 4): Counter(['SPPR408', 'SPPR406', 'SPPR404']),
        (0, 5): Counter(['SPPR502', 'SPPR503']),
    }, diyab_book

    assert Counter(_book_of(installed['override/naaman.cre'])[0][(1, 3)]) == Counter(
        ['SPWI319', 'SPWI306', 'SPWI312', 'SPWI311', 'SPWI302'])
    assert _items_of(installed['override/gardus.cre'])[9] == 'DW#SWD02'

    _install(tmp_path, '--force-uninstall-list', '0', '--force-install-list', '0')
    assert _snapshot(tmp_path) == installed
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


def _boss04_scripts(root: Path, prefix: str, edited: bool) -> None:
    # Give both namespaces the same neighbours. The unused campaign and the prologue must survive intact.
    story = 'IF True() THEN RESPONSE #100 SetGlobal("Untouched","MYAREA",1) END\n'
    scripts = {f'{p}{n}': story for p in ('BG', 'AR') for n in ('2600', '2626', '2619', '5506', '0112')}
    scripts[prefix + '2619'] = (
        'IF Global("K#DOPPLEGANGER_CHANGE","MYAREA",0) Dead("ELMINS4") THEN RESPONSE #100 '
        'SetGlobal("K#DOPPLEGANGER_CHANGE","MYAREA",1) '
        'ActionOverride("GORION3",ApplySpell(Myself,DOPPLEGANGER_CHANGE_DEFAULT_LESSER)) END\n' + story)
    scripts.update({
        'GDCHANGE': 'IF AttackedBy([ANYONE],DEFAULT) THEN RESPONSE #100 ApplySpellRES("SPWI988",Myself) END',
        'LDCHANGE': 'IF AttackedBy([ANYONE],DEFAULT) THEN RESPONSE #100 ApplySpellRES("SPWI987",Myself) END',
        'ELMINS4': 'IF See([PC]) NumTimesTalkedTo(0) THEN RESPONSE #100 Dialog(Player1) END',
        'PRAT': 'IF See([PC]) NumTimesTalkedTo(0) THEN RESPONSE #100 StartDialogNoSet(Player1) END',
        'CYTHANDR': 'IF See([PC]) NumTimesTalkedTo(0) THEN RESPONSE #100 StartDialog("CYTHAN",[PC]) END',
        'CYTHAN': 'IF HPPercentLT(Myself,50) Global("TalkedToCythan","GLOBAL",1) THEN RESPONSE #100 Dialog(Player1) END',
    })
    commands = ['BACKUP ~fixture/backup-boss04~', 'AUTHOR ~BGSE test~', 'BEGIN ~BOSS-04~']
    for name, source in scripts.items():
        (root / f'fixture/{name}.baf').write_text(source + '\n', encoding='ascii')
        commands.append(f'COMPILE ~fixture/{name}.baf~')
    # Alter the old path and action in one campaign. Preserve a mod-added state outside the trap.
    dlg = ['BEGIN ~ELMINS4~']
    for state in range(6 if edited else 9):
        action = f'SetGlobal("Story{state}","GLOBAL",1)'
        if 4 <= state <= 7 and not edited:
            action = ('MoveToPoint([555.1111]) ' if state == 4 else '') + 'ApplySpell(Myself,DOPPLEGANGER_CHANGE_DEFAULT)'
        dlg.append(f'IF ~False()~ THEN BEGIN {state}\n SAY ~Story line {state}~\n IF ~~ THEN DO ~{action}~ EXIT\nEND')
    (root / 'fixture/ELMINS4.d').write_text('\n'.join(dlg), encoding='ascii')
    commands.append('COMPILE ~fixture/ELMINS4.d~')
    (root / 'fixture/boss04.tp2').write_text('\n'.join(commands) + '\n', encoding='ascii')
    _run(root, 'fixture/boss04.tp2', '--force-install-list', '0')
    ogre = bytearray(_dlg(['Enemy()' if not edited else 'NoAction()']))
    struct.pack_into('<I', ogre, 0x34, 211828 if not edited else 1)
    struct.pack_into('<III', ogre, 0x44, 0x1C, 0, 310835 if not edited else 2)
    (root / 'override/OGRELEAD.DLG').write_bytes(ogre)


def _boss04_resources(out: Path, edited: bool) -> None:
    for kind, numbers in [('SPWI', '102 106 112 114 118 121 201 206 211 212 213 215 219 224 302 303 305 '
                                   '308 309 311 312 321 323 401 402 403 406 407 408 412 419 423 431 '
                                   '503 504 505 506 508 513 521 609 611 613 622' + ('' if edited else ' 327 421')),
                          ('SPPR', '101 111 113 208 211 214 314 316 403 406 503')]:
        for n in numbers.split():
            spell = bytearray(_spl(1 if kind == 'SPWI' else 2, opcode=17))
            struct.pack_into('<I', spell, 0x34, int(n[0]))
            (out / f'{kind}{n}.SPL').write_bytes(spell)
    for spell in ['DW#MS4', 'DW#MS10', 'SPCL321', 'SPCL423'] + ([] if edited else ['C0BER#00', 'C0AS#P1']):
        (out / f'{spell}.SPL').write_bytes(_spl(4, opcode=17))
    for name, dest in [('SPWI988', 'DOPPGR'), ('SPWI987', 'DOPPLE')]:
        transforms = [(151, 2, 0, 1, 0, dest)]
        if edited:
            transforms = [] if name == 'SPWI988' else [(151, 2, 0, 1, 0, 'OTHER')] * 2
        spell = bytearray(_spl(1, opcode=141, extra=transforms))
        spell[0x72 + 0x0C] = 5
        (out / f'{name}.SPL').write_bytes(spell)
    items = ('MAGE01 DW#OGSCR SW1H04 SW1H07 SW2H01 POTN08 POTN10 POTN34 S1-12 HELM01 BOW04 '
             'AROW07 AROW04 AROW11' + ('' if edited else ' SW1H43 SW1H46'))
    for item in items.split():
        (out / f'{item}.ITM').write_bytes(_itm_file())
    for table in ('SAVEWAR', 'SAVEWIZ', 'SAVEROG', 'SAVEPRS'):
        (out / f'{table}.2DA').write_text(SAVEWAR, encoding='ascii')

    def actor(name, cls, *, book=None, items=(), scripts=(), dv=None, animation=0, hp=45, level=9):
        data = bytearray(_patch_cre(_book_cre(book or {}, wis=24 if edited else 3, items=items, name=dv or name),
                                    cls=cls, level=level, hp=hp, scripts=scripts or ['DONOR', '', '', '', 'OTHER']))
        struct.pack_into('<I', data, 0x28, animation)
        data[0x270] = 128
        if name == 'SLYTHE':
            # A matching count can still leave both poison uses spent.
            start, = struct.unpack_from('<I', data, 0x2B0)
            for i, (spell, _) in enumerate(_spells(data, 0x2B0)):
                if spell == 'C0AS#P1':
                    struct.pack_into('<I', data, start + 12 * i + 8, 0)
        if edited:
            if name == 'TAM':
                # Even an already identified two-arrow stack has to become loot.
                slots, records = struct.unpack_from('<II', data, 0x2B8)
                first, = struct.unpack_from('<H', data, slots + 2 * 13)
                struct.pack_into('<I', data, records + 20 * first + 16, 9)
            data = _with_effect(data, 101, '')
            if name == 'STALKE':
                # The effects can precede all spell and equipment records in a real donor.
                start, = struct.unpack_from('<I', data, 0x2C4)
                data = bytearray(data[:0x2D4] + data[start:] + data[0x2D4:start])
                struct.pack_into('<I', data, 0x2C4, 0x2D4)
                for pointer in (0x2A0, 0x2A8, 0x2B0, 0x2B8, 0x2BC):
                    orig, = struct.unpack_from('<I', data, pointer)
                    struct.pack_into('<I', data, pointer, orig + len(data) - start)
        (out / f'{name}.CRE').write_bytes(data)

    actor('OGREMA', 126, animation=0x2200, book={(1, 1): ['SPWI101']}, items=[('MAGE01', 4)])
    actor('OGRE', 125, animation=0x9000)
    if not edited:
        actor('OGREMA_D', 126, animation=0x2200, items=[('MAGE01', 4), ('DW#OGSCR', 22)])
        actor('OGREMA_A', 126, animation=0x2200)
        actor('OGREBERZ', 125, animation=0x9000)
    for name, cls in [('DOPPGR', 112), ('DOPPLE', 111)]:
        actor(name, cls, animation=0x7501 if cls == 112 else 0x7500,
              book={(1, 2): ['SPWI212'], (1, 3): ['SPWI305']}, items=[('S1-12', 9)])
    for name in ('ELMINS4', 'GORION3', 'TETHTO3'):
        actor(name, 111 if name == 'TETHTO3' else 112,
              scripts=['', 'ELMINS4' if name == 'ELMINS4' else '', 'LDCHANGE' if name == 'TETHTO3' else 'GDCHANGE', '', ''])
    actor('PRAT', 7, book={(1, 3): ['SPWI305']}, items=[('MAGE06', 5), ('SCRL83', 19)],
          scripts=['DW#GPSHT', 'PRAT', '', '', ''])
    actor('SAKUL', 1, level=7, book={(1, 4): ['SPWI401' if edited else 'SPWI431']},
          items=[('SCRL98', 20, 3), ('SCRL1S', 23), ('SCRL1I', 25), ('SCRL1O', 26)])
    actor('BOR', 2, dv='ROB', items=[('HELM01', None), ('DART03', 9, 20)])
    first = ('AROW07', 13, 2) if edited else ('AROW04', 13, 20)
    actor('TAM', 2, items=[('HELM01', None), ('BOW04', None), ('AROW11', None), ('BOW01', 9), ('SW1H07', 10),
                           first, ('AROW01', 14, 20)])
    actor('SPIDPH', 139, items=[('ANTIWEB', 4)], scripts=['DW#GPSHM', 'PSPIDER', '', '', ''])
    actor('CYTHAN', 1, level=11, hp=81 if edited else 66, book={(1, 4): ['SPWI431'], (2, 1): ['DW#MS10']},
          scripts=['CYTHANDR', 'CYTHAN', '', '', ''])
    actor('SLYTHE', 9, book={(2, 1): ['C0A_A01'] + ([] if edited else ['C0AS#P1'] * 2)},
          items=[('MAGE06', 5), ('SW1H10', 9), ('POTN36', 18), ('MISC78', 21),
                 ('SCRL2K', 22 if edited else 20), ('POTN34', 26)])
    actor('KRYSTI', 1, level=13, dv='KRYSTIN', book={(1, 5): ['SPWI521'] * 2, (1, 6): ['SPWI622', 'SPWI611']})
    actor('STALKE', 255, items=[('STALKESU', 9)], scripts=['', '', '', '', 'DW2MC2MO'])


@pytest.fixture(scope='module', params=['eet', 'bgee'])
def boss04(tmp_path_factory, request):
    """One install per campaign. Standalone BG:EE has edited donors, V2 effects and no optional kit resources."""
    root = tmp_path_factory.mktemp('boss04')
    edited = request.param == 'bgee'
    prefix, other = ('AR', 'BG') if edited else ('BG', 'AR')
    _fake_game(root, game=request.param)
    _boss04_scripts(root, prefix, edited)
    _boss04_resources(root / 'override', edited)
    before = _snapshot(root)
    tlk = root / 'lang/en_us/dialog.tlk'
    original = tlk.read_bytes()
    output = _install(root, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output and 'ERROR' not in output, output
    installed = _snapshot(root)
    for res in ('ogrema.cre', 'ogrelead.dlg', 'doppgr.cre', 'dopple.cre', 'gdchange.bcs', 'ldchange.bcs',
                'spwi987.spl', 'spwi988.spl', 'spidph.cre', 'stalke.cre', 'cythan.bcs', 'bg2600.bcs', 'ar2600.bcs',
                *(other.lower() + n + '.bcs' for n in ('2626', '2619', '5506', '0112'))):
        assert installed['override/' + res] == before['override/' + res], res
    # Decode the installed code, including the normal hook pass over newly created scripts.
    names = [Path(k).stem for k in installed if k.endswith('.bcs') and k.startswith('override/bgse')]
    names += [prefix + n for n in ('2626', '2619', '5506', '0112')]
    scripts = {k: re.sub(r' *//[^\n]*', '', v).upper() for k, v in _decompile(root, names).items()}
    for n in ('2626', '2619', '5506', '0112'):
        assert scripts[prefix + n].index('BGSE') < scripts[prefix + n].index('UNTOUCHED')
    yield root, prefix, {Path(k).name.upper(): v for k, v in installed.items()}, scripts
    _install(root, '--force-uninstall-list', '0', '--force-install-list', '0')
    assert _snapshot(root) == installed
    _install(root, '--force-uninstall-list', '0')
    assert _snapshot(root) == before
    restored = tlk.read_bytes()
    for i in range(struct.unpack_from('<I', original, 0x0A)[0]):
        assert _tlk_text(restored, i) == _tlk_text(original, i)


def _assert_book(data: bytes, rows: list[str], kind=1) -> None:
    """Each level has the requested multiplicities, regardless of WeiDU's record order."""
    book, known = _book_of(data)
    for level, row in enumerate(rows, 1):
        spells = row.split()
        assert Counter(book[kind, level]) == Counter(spells), (level, book)
        for spell in set(spells):
            assert known.count((spell, level - 1, kind)) == 1, (spell, known)


def _assert_droppable(data: bytes, slot: int, resref: str, count: int) -> None:
    assert _items_of(data)[slot] == resref
    slots, items = struct.unpack_from('<II', data, 0x2B8)
    index = struct.unpack_from('<H', data, slots + slot * 2)[0]
    charges, flags = struct.unpack_from('<H4xI', data, items + 20 * index + 10)
    assert charges == count and not flags & 8, (resref, charges, flags)


def _assert_wizard_slots(data: bytes, extra: int, levels: int) -> None:
    start, count = struct.unpack_from('<II', data, 0x2C4)
    if data[0x33]:
        effects = [struct.unpack_from('<II4xIII', data, start + i * 0x108 + 8) for i in range(count)]
    else:
        effects = [struct.unpack_from('<HBxIIB', data, start + i * 0x30) for i in range(count)]
    assert [fx for fx in effects if fx[0] == 42] == [(42, 1, extra, levels, 9)]


def test_boss04_mahrok_and_veiled_mercenaries(boss04) -> None:
    root, prefix, files, scripts = boss04
    edited = prefix == 'AR'
    tlk = (root / 'lang/en_us/dialog.tlk').read_bytes()
    scene = scripts[prefix + '2626']
    assert 'GLOBAL("CHAPTER","GLOBAL",6)' in scene and '!GLOBAL("DMWWOGREAMBUSH","GLOBAL",1)' in scene
    assert 'BGSE.GATE:ON()' in scene and 'SETGLOBAL("DMWWOGREAMBUSH","GLOBAL",1)' in scene
    assert 'STARTCUTSCENEMODE()' in scene and 'FADEFROMCOLOR([20.0],0)' in scene
    assert re.search(r'ENDCUTSCENEMODE\(\)\s+ACTIONOVERRIDE\("BGSE_MAHROK",STARTDIALOGNOSET\(PLAYER1\)\)', scene)
    for n in range(1, 7):
        assert f'ACTIONOVERRIDE(PLAYER{n},JUMPTOPOINT(' in scene
    for i, (name, dv, cls, point) in enumerate([
        ('Mahrok', 'BGSE_MAHROK', 7, '4860.3374'),
        ('Ogre Berserker', 'BGSE_ONIBERZ1', 2, '4743.2930'),
        ('Ogre Berserker', 'BGSE_ONIBERZ2', 2, '5044.3060'),
        ('Oni Mage', 'BGSE_ONIMAGE', 1, '4933.2925'),
        ('Oni Shadowblade', 'BGSE_ONITHIEF', 13, '4602.3194'),
    ], 1):
        res = f'BGSEONI{i}'
        assert scene.count(f'CREATECREATURE("{res}",[{point}],') == 1
        data = files[res + '.CRE']
        cre = parse_cre(data, res)
        assert (cre['ea'], cre['class']) == (128, cls)
        assert data[0x280:0x2A0].rstrip(b'\0').upper() == dv.encode('ascii')
        assert data[0x248:0x250].rstrip(b'\0').upper() == b'BGSEONI'
        assert _tlk_text(tlk, struct.unpack_from('<I', data, 8)[0]) == name
        assert (20 in cre['opcodes']) == (i != 1)
        if edited:
            assert data[0x33] == 1 and 101 in cre['opcodes']
        items = _items_of(data)
        if i <= 3:
            assert cre['hp'] == cre['maxHp'] == (62 if i == 1 else 56)
            assert (cre['thac0'], cre['apr']) == (11, 2)
            assert 'POTN08' in items.values()
        if i == 1:
            assert data[0x2CC:0x2D4].upper() == b'BGSEMAHR'
            assert items[9] == ('SW1H04' if edited else 'SW1H43')
            assert 'MAGE01' in items.values() and 'MAGE01' not in (items.get(4), items.get(5))
            if not edited:
                assert 'DW#OGSCR' in [item for slot, item in items.items() if 21 <= slot <= 36]
            _assert_book(data, ['SPWI118 SPWI118 SPWI112 SPWI114', 'SPWI211 SPWI212 SPWI212', 'SPWI305 SPWI312'])
        elif i <= 3:
            assert items[9] == 'SW2H01'
            assert ('SPCL321' if edited else 'C0BER#00') in _book_of(data)[0][2, 1]
        elif i == 4:
            assert cre['hp'] == cre['maxHp'] == 45
            assert {'SPWI224', 'SPWI312', 'SPWI308' if edited else 'SPWI327', 'SPWI212', 'SPWI114', 'SPWI112'} <= {
                name for name, _ in _spells(data, 0x2B0)}
        else:
            assert items[9] == ('SW1H07' if edited else 'SW1H46')
            assert 'MAGE01' in (items.get(4), items.get(5)) and 'POTN10' in items.values()
            assert data[0x45] and data[0x68] and data[0x235] >= 5
            assert struct.unpack_from('<I', data, 0x28)[0] == 0x2200
            _assert_book(data, ['SPWI114', 'SPWI212 SPWI224 SPWI206'])
    talk = _decompile_dlg(root, 'BGSEMAHR').upper()
    assert f'SAY #{1 if edited else 211828} ' in talk and f'JOURNAL #{2 if edited else 310835} ' in talk
    assert 'SETGLOBAL("BGSE_MAHROKHOSTILE","MYAREA",1)' in talk and 'ENEMY()' in talk
    allied = scripts['BGSEONI']
    assert 'BGSE_CLAIM' in allied and b"['bgseoni']='auto'," in files['M_BGSEHK.LUA']
    for action in ('GLOBAL("BGSE_MAHROKHOSTILE","MYAREA",1)', 'ALLEGIANCE("BGSE_MAHROK",ENEMY)',
                   'ATTACKEDBY([GOODCUTOFF],DEFAULT)', 'SETGLOBAL("BGSE_MAHROKHOSTILE","MYAREA",1)', 'ENEMY()'):
        assert action in allied


def test_boss04_catacomb_lure_and_private_combat_forms(boss04) -> None:
    root, prefix, files, scripts = boss04
    dialogue = _decompile_dlg(root, 'ELMINS4').upper()
    states = dialogue.split('THEN BEGIN ')[1:]
    assert len(states) == (6 if prefix == 'AR' else 9)
    for i, state in enumerate(states):
        assert f'STORY LINE {i}' in state
        if i == 4:
            assert 'SETGLOBAL("BGSE_CATACOMBLURE","MYAREA",1)' in state
            assert 'SETGLOBALTIMER("BGSE_CATACOMBLURET","MYAREA",24)' in state
            assert 'ACTIONOVERRIDE("GORION3",MOVETOPOINT([554.1133]))' in state
            assert 'ACTIONOVERRIDE("TETHTO3",MOVETOPOINT([610.1163]))' in state
            assert 'MOVETOPOINT([635.1106])' in state and 'APPLYSPELL' not in state
        elif 5 <= i <= 7:
            assert 'SETGLOBAL("BGSE_CATACOMBLURE","MYAREA",2)' in state and 'APPLYSPELL' not in state
        else:
            assert f'SETGLOBAL("STORY{i}","GLOBAL",1)' in state
    area = scripts[prefix + '2619']
    assert area.index('SETGLOBAL("BGSE_CATACOMBLURE","MYAREA",2)') < area.index('APPLYSPELL(')
    assert 'GLOBALTIMEREXPIRED("BGSE_CATACOMBLURET","MYAREA")' in area
    assert 'SETGLOBAL("K#DOPPLEGANGER_CHANGE","MYAREA",1)' in area
    assert files['ELMINS4.CRE'][0x250:0x258].rstrip(b'\0') == b'ELMINS4'
    assert "['bgsedop']='auto'," in files['M_BGSEHK.LUA'].decode('ascii')
    assert 'BGSE_CLAIM' in scripts['BGSEDOP']
    for disguise, script, change, form, hp, wis in [
        ('ELMINS4', 'BGSEGDCE', 'BGSE988E', 'BGSEDPE1', 72, 16),
        ('GORION3', 'BGSEGDCG', 'BGSE987G', 'BGSEDPG1', 65, 15),
        ('TETHTO3', 'BGSELDCT', 'BGSE987T', 'BGSEDPT1', 62, 18),
    ]:
        assert f'DEAD("{disguise}")' in area and f'NEARLOCATION("{disguise}",595,1135,12)' in area
        donor = files[disguise + '.CRE']
        assert donor[0x248:0x250].upper() == script.encode('ascii') and donor[0x258:0x260] == bytes(8)
        trigger = scripts[script]
        native = 'SPWI988' if disguise == 'ELMINS4' else 'SPWI987'
        assert 'ATTACKEDBY(' in trigger and 'SETGLOBAL("BGSE_CATACOMBLURE","MYAREA",2)' in trigger
        assert (trigger.index('BGSE.GATE:ON()') < trigger.index(f'APPLYSPELLRES("{change}",MYSELF)')
                < trigger.index(f'APPLYSPELLRES("{native}",MYSELF)'))
        spell = parse_spl(files[change + '.SPL'], change)
        effects = spell['abilities'][0]['effects']
        assert [(fx['target'], fx['res']) for fx in effects if fx['opcode'] == 151] == [(2, form)]
        assert any(fx['opcode'] == 141 for fx in effects)
        data = files[form + '.CRE']
        cre = parse_cre(data, form)
        assert (cre['ea'], cre['hp'], cre['maxHp'], data[0x23B]) == (255, hp, hp, wis)
        assert data[0x280:0x2A0].rstrip(b'\0').upper() == disguise.encode('ascii')
        assert data[0x248:0x250].rstrip(b'\0').upper() == b'BGSEDOP'
        assert _items_of(data)[9] == 'S1-12' and struct.unpack_from('<I', data, 0x28)[0] == 0x7501
        if disguise == 'TETHTO3':
            assert cre['class'] == 3 and all(kind == 0 for kind, _ in _book_of(data)[0])
            _assert_book(data, ['SPPR101 SPPR113 SPPR111', 'SPPR208 SPPR211 SPPR214', 'SPPR314 SPPR316',
                                'SPPR406 SPPR403', 'SPPR503 SPPR503'], kind=0)
        elif disguise == 'GORION3':
            assert cre['class'] == 1 and data[0x23A] == 17
            _assert_wizard_slots(data, 2, 4)
            _assert_book(data, ['SPWI114 SPWI112 SPWI112', 'SPWI212 SPWI211', 'SPWI308 SPWI308 SPWI303 SPWI303 SPWI303'])
        else:
            assert cre['class'] == 1 and data[0x23A] == 18
            _assert_book(data, ['SPWI114 SPWI106 SPWI112', 'SPWI212 SPWI212 SPWI201 SPWI224', 'SPWI305 SPWI312',
                                'SPWI401 SPWI408', 'SPWI505'])


def test_boss04_escape_caves(boss04) -> None:
    root, prefix, files, scripts = boss04
    prat = files['PRAT.CRE']
    assert b'MAGE06' not in prat
    _assert_droppable(prat, 19, 'SCRL83', 1)
    assert _book_of(prat)[0][1, 3] == ['SPWI305']
    sakul = files['SAKUL.CRE']
    _assert_wizard_slots(sakul, 2, 8)
    for slot, res, uses in [(20, 'SCRL98', 3), (23, 'SCRL1S', 1), (25, 'SCRL1I', 1), (26, 'SCRL1O', 1)]:
        _assert_droppable(sakul, slot, res, uses)
    assert Counter(_book_of(sakul)[0][1, 4]) == Counter(['SPWI431', 'SPWI402', 'SPWI406'])
    bor = files['BOR.CRE']
    assert bor[0x280:0x2A0].rstrip(b'\0') == b'ROB' and _items_of(bor)[0] == 'HELM01'
    _assert_droppable(bor, 9, 'DART03', 20)
    tam = files['TAM.CRE']
    assert _items_of(tam) == {0: 'HELM01', 9: 'BOW04', 10: 'SW1H07', 13: 'AROW07', 14: 'AROW04', 15: 'AROW11'}
    assert Counter(parse_cre(tam, 'TAM')['items']) == Counter(_items_of(tam).values())
    for slot, name, count in [(13, 'AROW07', 2), (14, 'AROW04', 20), (15, 'AROW11', 30)]:
        _assert_droppable(tam, slot, name, count)
    spider = files['BGSE55SP.CRE']
    assert spider[0x270] == 128 and spider[0x280:0x2A0].rstrip(b'\0').upper() == b'BGSE_5506SPID'
    assert spider[0x248:0x270].rstrip(b'\0').upper() == b'BGSE55SS'
    assert _items_of(spider)[4] == 'ANTIWEB'
    attack = scripts['BGSE55SS']
    assert 'SEE(NEAREST([0.HUMANOID]))' in attack and 'ATTACKONEROUND(LASTSEENBY(MYSELF))' in attack
    assert 'BGSE_CLAIM' not in attack and b'bgse55ss' not in files['M_BGSEHK.LUA'].lower()
    cave = scripts[prefix + '5506']
    assert 'ACTIONOVERRIDE("TAM",EEEX_LUAACTION(' in cave and 'BGSE_SCALEITEMS' in cave
    assert '"BGSE_STACKS","LOCALS",0' in cave and 'EEEX_GAMEOBJECT_GET(EEEX_LUAACTION_OBJECT.M_ID)' in cave
    assert 'DIFFICULTYGT(NORMAL)' in cave and 'ALLEGIANCE("PRAT",ENEMY)' in cave
    assert cave.count('CREATECREATURE("BGSE55SP",') == 2 and 'BGSE.GATE:ON()' in cave
    for point in ('728.762', '1128.438'):
        assert f'CREATECREATURE("BGSE55SP",[{point}],' in cave
    bark = re.search(r'DISPLAYSTRINGHEAD\("PRAT",(\d+)\)', cave)
    assert bark and _tlk_text((root / 'lang/en_us/dialog.tlk').read_bytes(), int(bark[1])) == (
        "Let's see how ye like the eight-legged locals down here!")


def test_boss04_cythandria_preserves_surrender(boss04) -> None:
    _, prefix, files, scripts = boss04
    data = files['CYTHAN.CRE']
    _assert_wizard_slots(data, 1, 8)
    assert struct.unpack_from('<HH', data, 0x24) == (66, 66)
    assert data[0x248:0x258].rstrip(b'\0').upper() == b'BGSECYTHCYTHAN'
    assert 'BGSE_TALKHOLD' in scripts['BGSECYTH'] and 'BGSE_TALKEXTRAS' in scripts['BGSECYTH']
    assert 'POTN08' in _items_of(data).values() and b'DW#MS10' not in data
    assert _book_of(data)[0][2, 1] == ['DW#MS4']
    _assert_book(data, ['SPWI112 SPWI112 SPWI118 SPWI102 SPWI114', 'SPWI215 SPWI215 SPWI213 SPWI212 SPWI212',
                        'SPWI309 SPWI312 SPWI311 SPWI302 SPWI323',
                        'SPWI407 SPWI423 SPWI408 SPWI406' + ('' if prefix == 'AR' else ' SPWI421'),
                        'SPWI504 SPWI513 SPWI505 SPWI503'])


def test_boss04_silent_duo_and_stalker(boss04) -> None:
    _, prefix, files, scripts = boss04
    slythe = files['SLYTHE.CRE']
    assert slythe[0x23B] == 14 and b'MAGE06' not in slythe
    assert {'MISC78', 'SCRL2K', 'SW1H10'} <= set(_items_of(slythe).values())
    assert parse_cre(slythe, 'SLYTHE')['items'].count('POTN34') == 1
    _assert_droppable(slythe, 18, 'POTN34', 1)
    poison, uses = ('SPCL423', 1) if prefix == 'AR' else ('C0AS#P1', 2)
    assert {'C0A_A01', poison} <= set(_book_of(slythe)[0][2, 1])
    assert _spells(slythe, 0x2A0).count((poison, (0, 2))) == 1
    assert [flags for res, flags in _spells(slythe, 0x2B0) if res == poison] == [(1, 0)] * uses
    krystin = files['KRYSTI.CRE']
    _assert_wizard_slots(krystin, 1, 59)
    assert b'SPWI521' not in krystin and b'SPWI622' not in krystin
    _assert_book(krystin, ['SPWI112 SPWI112 SPWI112 SPWI121 SPWI118 SPWI114',
                           'SPWI215 SPWI224 SPWI211 SPWI212 SPWI212 SPWI219',
                           'SPWI312 SPWI312 SPWI311 SPWI302 SPWI321', 'SPWI412 SPWI402 SPWI406 SPWI419 SPWI408',
                           'SPWI505 SPWI513 SPWI513 SPWI506 SPWI508', 'SPWI611 SPWI613 SPWI609'])
    stalker = files['BGSESTLK.CRE']
    assert stalker[0x270] == 128 and stalker[0x248:0x250].upper() == b'BGSESTLS'
    assert 20 in parse_cre(stalker, 'BGSESTLK')['opcodes'] and _items_of(stalker)[9] == 'STALKESU'
    if prefix == 'AR':
        assert stalker[0x33] == 1 and 101 in parse_cre(stalker, 'BGSESTLK')['opcodes']
    area = scripts[prefix + '0112']
    for guard in ('GLOBAL("CHAPTER","GLOBAL",7)', 'DIFFICULTY(HARDEST)', 'BGSE.GATE:ON()',
                  'GLOBAL("BGSE_UNDERCELLARSTALKER","MYAREA",0)', 'SETGLOBAL("BGSE_UNDERCELLARSTALKER","MYAREA",1)'):
        assert guard in area
    assert area.count('CREATECREATURE("BGSESTLK",') == 1 and '[1320.954]' in area
    for ally in ('SLYTHE', 'KRYSTIN'):
        assert f'EXISTS("{ally}")' in area and f'ALLEGIANCE("{ally}",ENEMY)' in scripts['BGSESTLS']
    assert 'ENEMY()' in scripts['BGSESTLS']


THAYANS = {
    'DENAK': (7, 42, 0x0080, ['114 118 118 112', '215 224 212', '309 302', '407']),
    'DIANA': (6, 36, 0x0800, ['103 112 112 118', '211 212', '304 303']),
    'BRENDA': (5, 30, 0x1000, ['106 119 119 112', '205 212', '313']),
    'LASALA': (5, 30, 0x2000, ['116 112 112 104', '204 212', '312']),
}


def _wilderness(root, area, edited):
    out, src = root / 'override', root / 'fixture'
    (out / 'ACTION.IDS').write_text(ACTION + '58 SpellRES(S:RES*,O:Target*)\n472 EEex_LuaAction(S:Chunk*)\n')
    (out / 'TRIGGER.IDS').write_text(TRIGGER + '0x4023 IsValidForPartyDialogue(O:Creature*)\n'
                                    '0x410E EEex_LuaTrigger(S:Chunk*)\n')
    (out / 'STATE.IDS').write_text(IDS['STATE'] + '16 STATE_INVISIBLE\n4194304 STATE_IMPROVEDINVISIBILITY\n')
    (out / 'THAC0.2DA').write_text('2DA V1.0\n0\n  1 2 3 4 5 6 7\nMAGE 20 20 20 19 19 19 18\n')
    (out / 'SAVEWIZ.2DA').write_text('2DA V1.0\n0\n  1 2 3 4 5 6 7\nDEATH 14 14 14 14 14 13 13\n'
                                    'WANDS 11 11 11 11 11 9 9\nPOLY 13 13 13 13 13 11 11\n'
                                    'BREATH 15 15 15 15 15 13 13\nSPELL 12 12 12 12 12 10 10\n')
    (src / f'{area}.baf').write_text('IF True() THEN RESPONSE #100 SetGlobal("Story","GLOBAL",1) END\n')
    dlg = ['BEGIN ~DENAK~']
    for i in range(5):
        trigger = 'WEIGHT #0 ~IsValidForPartyDialogue("EDWIN")~' if i == 3 else '~False()~'
        action = 'Enemy()' if edited else 'EscapeArea()'
        extra = 'IF ~~ THEN DO ~NoAction()~ EXIT' if edited and i == 3 else ''
        dlg.append(f'IF {trigger} THEN BEGIN {i}\n SAY ~Line {i}~\n IF ~~ THEN DO ~{action}~ EXIT\n{extra}\nEND')
    (src / 'denak.d').write_text('\n'.join(dlg))
    (src / 'wilderness.tp2').write_text('BACKUP ~fixture/wild-backup~\nAUTHOR ~Test~\nBEGIN ~Wilderness~\n'
                                        f'COMPILE ~fixture/{area}.baf~ ~fixture/denak.d~\n')
    _run(root, 'fixture/wilderness.tp2', '--force-install-list', '0')
    for name in ('AROW02 AROW05 AROW11 HELM01 BOW04 BOW05 COMPB05 SIRINE1 POTN09 POTN18 PLAT01').split():
        (out / f'{name}.ITM').write_bytes(_itm_file())
    # Real resources are never part of this game. Include the earlier casters' other levels too.
    for code in set(re.findall(r'SP(?:WI|PR)\d{3}', (ROOT / 'bgse/encounters.tpa').read_text(encoding='utf-8'))):
        if code != 'SPWI510' and not (edited and code in ('SPPR323', 'SPPR520', 'SPPR250')):
            (out / f'{code}.spl').write_bytes(_spl(1 if code.startswith('SPWI') else 2, opcode=17))
    (out / 'DW#MS0.SPL').write_bytes(_spl(4))
    if not edited:
        (out / 'DW#MS4.SPL').write_bytes(_spl(4))

    def actor(name, book=None, items=(), effects=(), cls=1):
        data = _book_cre(book or {}, items=items, name=name)
        data = _patch_cre(data, hp=1 if edited else 91, level=18, cls=cls, effs=effects,
                          scripts=['DW#SHDLG', '', '', '', 'B-HKMAG'])
        (out / f'{name}.CRE').write_bytes(data)

    for name in THAYANS:
        actor(name, {(1, 4): ['SPWI408', 'SPWI406'], (1, 5): ['SPWI508'] * 3, (1, 8): ['ODD'],
                     (2, 1): ['DW#MS88' if edited else 'DW#MS0', 'STORY']}, effects=[_fx_v1(42)])
    for name in 'KYSUS REZDAN DAVAEO NAAMAN CYTHAN KRYSTI SHALDR GALDOR SEMAJ'.split():
        actor(name, {(1, 5): ['SPWI521', 'SPWI520', 'SPWI504', 'SPWI505']
               if name == 'KYSUS' and not edited else ['SPWI508'] * 2})
    actor('BASSIL', {(0, 5): ['SPPR517'], (0, 6): ['EXTRA']}, cls=3)
    actor('MUTAMI', {(1, 1): ['SPWI116'] * 3, (1, 5): ['EXTRA']})
    gear = [('HELM01', None), ('POTN09', None)]
    actor('KIRIAN', items=gear + [('SCRL69', 18), ('SCRL76', 19), ('SCRL78', 20)])
    actor('LINDIN', items=gear)
    actor('PETER', items=[('POTN26', 18), ('POTN13', 19), ('POTN18', None), ('POTN09', None), ('PLAT01', None)])
    actor('BAERIN', items=[('BOW04', None), ('HELM01', None), ('AROW11', None), ('AROW02', 13), ('AROW02', 14)])
    actor('KAHRK', {(2, 1): ['DW#MS13']}, [('DW#UDKAK', 9), ('DW#KAKAT', 22), ('MAGE06', 4)],
          [_fx_v1(233, p1=1, p2=94), _fx_v1(42)], cls=126)
    actor('SIL', items=[('SIRINE1', 9), ('COMPB05', 10), ('AROW05', 13), ('BOW05', 21)],
          effects=[_fx_v1(233, p1=1, p2=0x10069 if edited else 105)])
    actor('SIRINE', items=[('COMPB05', 9), ('SIRINE1', 10), ('BOW05', None)])
    (out / 'AROW03.ITM').write_bytes(_itm_file())
    for name in ('OSMADI', 'CORSONE'):
        actor(name, {(0, 4): ['SPPR406', 'SPPR406']}, cls=11)


@pytest.mark.parametrize('variant', ['ward', 'selector', 'redirect', 'missing', 'no-header', 'wrong-ward',
                                     'casting-ward', 'casting-selector'])
def test_boss06_wilderness(tmp_path, variant):
    real = variant in ('ward', 'redirect', 'casting-ward')
    edited = variant in ('selector', 'redirect', 'missing')
    area = 'AR3500' if edited else 'BG3500'
    _fake_game(tmp_path, game='bgee' if edited else 'eet')
    _wilderness(tmp_path, area, edited)
    spl = bytearray(_spl(1, opcode=101, parameter2=58 if variant != 'wrong-ward' else 59))
    if variant == 'selector':
        spl = _spl(1, opcode=214, extra=[(101, 1, 58, 0, 300, '')])
    if variant == 'redirect':
        spl = _spl(1, opcode=17, extra=[(206, 1, 0, 0, 300, 'CBHDSRM')])
    if variant in ('casting-ward', 'casting-selector'):
        selector = variant == 'casting-selector'
        spl = bytearray(_spl(1, opcode=214 if selector else 206,
                             extra=[(101, 1, 58 if selector else 5, 0, 300, '')]))
        struct.pack_into('<HH', spl, 0x6e, 0, 1)
        struct.pack_into('<HH', spl, 0x72 + 0x1e, 1, 1)
        struct.pack_into('8s', spl, 0x9a + 0x14, b'SPWI513B')
    if variant == 'no-header':
        struct.pack_into('<H', spl, 0x68, 0)
    if variant != 'missing':
        (tmp_path / 'override/SPWI510.SPL').write_bytes(spl)
    before = _snapshot(tmp_path)
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output and 'ERROR' not in output, output
    files = _snapshot(tmp_path)
    actors = {Path(k).stem.upper(): data for k, data in files.items() if k.endswith('.cre')}
    bassil = actors['BASSIL']
    assert bassil[0x23b] == 16 and b'SPPR517' not in bassil and b'EXTRA' not in bassil
    _assert_book(bassil, ['SPPR102 SPPR113 SPPR109 SPPR111 SPPR101 SPPR108',
                          'SPPR211 SPPR208 SPPR208 SPPR208 SPPR214 SPPR201',
                          ('SPPR304' if edited else 'SPPR323') + ' SPPR314 SPPR316 SPPR301',
                          'SPPR405 SPPR403 SPPR416', 'SPPR512 ' + ('SPPR503' if edited else 'SPPR520')], 0)
    assert [fx[2:4] for fx in _cre_effects_v1(bassil) if fx[0] == 62] == [(1, 4)]
    assert sorted(fx[2:4] for fx in _cre_effects_v1(actors['MUTAMI']) if fx[0] == 42) == [(1, 4), (2, 2)]
    assert struct.unpack_from('<HH', actors['MUTAMI'], 0x24) == (32, 32)
    _assert_book(actors['MUTAMI'], ['SPWI112 SPWI112 SPWI118 SPWI106 SPWI114',
                                    'SPWI212 SPWI212 SPWI211 SPWI220 SPWI205', 'SPWI302 SPWI311 SPWI312 SPWI317'])
    slots = {name: _items_of(data) for name, data in actors.items()}
    assert actors['KIRIAN'][0x23a] == 16 and slots['KIRIAN'][0] == 'HELM01'
    assert [slots['KIRIAN'][i] for i in (18, 19, 20, 21)] == ['SCRL69', 'SCRL76', 'SCRL78', 'POTN09']
    assert actors['PETER'][0x23b] == 15
    assert [slots['PETER'][i] for i in (1, 18, 19, 20, 21)] == ['PLAT01', 'POTN26', 'POTN13', 'POTN09', 'POTN18']
    assert [len(_book_of(actors['PETER'])[0][0, i]) for i in (1, 2, 3)] == [5, 4, 1]
    assert slots['LINDIN'] == {0: 'HELM01', 20: 'POTN09'}
    assert slots['BAERIN'] == {0: 'HELM01', 9: 'BOW04', 13: 'AROW11', 14: 'AROW02', 15: 'AROW02'}
    for i, res, count in [(13, 'AROW11', 30), (14, 'AROW02', 20), (15, 'AROW02', 20)]:
        _assert_droppable(actors['BAERIN'], i, res, count)
    for name, (level, hp, kit, rows) in THAYANS.items():
        data = actors[name]
        assert data[0x234:0x237] == bytes([level, 1, 1])
        assert struct.unpack_from('<I', data, 0x244)[0] == kit << 16
        assert struct.unpack_from('<HH', data, 0x24) == (hp, hp)
        assert data[0x52] == (18 if level == 7 else 19)
        assert data[0x54:0x59] == bytes([14, 11, 13, 15, 12] if level == 5 else [13, 9, 11, 13, 10])
        _assert_book(data, [' '.join('SPWI' + n for n in row.split()) for row in rows])
        assert set(_book_of(data)[0]) == {(1, i + 1) for i in range(len(rows))} | {(2, 1)}
        assert _book_of(data)[0][2, 1] == ['STORY']
        assert not any(x[0] == 42 for x in _cre_effects_v1(data))
        assert all(ref not in data for ref in (b'SPWI408', b'SPWI406', b'DW#MS', b'EXTRA', b'ODD'))
    denak = files['override/denak.dlg']
    states = struct.unpack_from('<I', denak, 0xc)[0]
    assert struct.unpack_from('<I', denak, states + 3 * 16 + 8)[0] == 2
    dialog = _decompile_dlg(tmp_path, 'denak')
    assert 'IsValidForPartyDialogue("EDWIN")' in dialog and 'THEN BEGIN 4' in dialog
    for who in ('BRENDAN', 'LASALA', 'DIANA'):
        for action in ('EscapeArea', 'Enemy'):
            assert f'ActionOverride("{who}",{action}())' in dialog
    tlk = (tmp_path / 'lang/en_us/dialog.tlk').read_bytes()
    assert b'Very well. Leave in peace while Edwin vouches for you.' in tlk
    assert "Edwin's ties to Thay won't save you today — defend yourselves!".encode() in tlk
    kahrk = actors['KAHRK']
    assert kahrk[0x248:0x260].startswith(b'DW#SHDLGBGSEKAHR') and kahrk[0x273] == 126
    assert kahrk[0x234:0x237] == bytes([12, 12, 1]) and kahrk[0x238] == 19
    assert struct.unpack_from('<I', kahrk, 0x244)[0] == 0x08000000
    assert kahrk[0x52:0x54] == bytes([9, 3]) and struct.unpack_from('<HH', kahrk, 0x24) == (103, 103)
    assert slots['KAHRK'] == {9: 'DW#UDKAK', 22: 'DW#KAKAT'} and b'MAGE06' not in kahrk
    assert _proficiencies(kahrk) == {(94, 4), (113, 2)}
    assert not any(x[0] == 42 for x in _cre_effects_v1(kahrk))
    assert _book_of(kahrk)[0][2, 1] == ['DW#MS0' if edited else 'DW#MS4']
    _assert_book(kahrk, ['SPWI112 SPWI112 SPWI114 SPWI118', 'SPWI212 SPWI212 SPWI219 SPWI204',
                         'SPWI302 SPWI311 SPWI304 SPWI308', 'SPWI408 SPWI429 SPWI406 SPWI402',
                         'SPWI505 SPWI503 SPWI523 ' + ('SPWI510' if real else 'SPWI503'), 'SPWI615 SPWI613 SPWI611'])
    for name, count in zip('KYSUS REZDAN DAVAEO NAAMAN CYTHAN KRYSTI SHALDR GALDOR SEMAJ KAHRK'.split(),
                           [2 if edited else 4, 2, 4, 2, 4, 5, 5, 3, 5, 4]):
        fifth = _book_of(actors[name])[0][1, 5]
        assert len(fifth) == count and fifth.count('SPWI510') == int(real), (name, fifth)
    scripts = _decompile(tmp_path, ['bgsekahr', area])
    assert 'BGSE_ScaleItems' in scripts[area] and 'BAERIN' in scripts[area] and 'Story' in scripts[area]
    plan = scripts['BGSEKAHR']
    assert ('SPWI510' in plan) == real and plan.index('BGSE_Claim') > plan.index('SPWI613')
    for marker in ['SPWI505', 'SPWI408', 'SPWI212', 'SPWI611', 'BGSE_RollSpellbook', 'RunAwayFromNoLeaveArea']:
        assert marker in plan
    assert actors['SIL'][0x52] == 11 and actors['SIL'][0x23c] == 18 and _proficiencies(actors['SIL']) == {(105, 2)}
    assert slots['SIL'] == {9: 'COMPB05', 10: 'SIRINE1', 13: 'AROW05'}
    assert (b'SPPR250' in actors['SIL']) == (not edited)
    assert slots['SIRINE'] == {9: 'COMPB05', 10: 'SIRINE1'} and b'BOW05' not in actors['SIRINE']
    for name, spells in [('OSMADI', ['SPPR419', 'SPPR410']), ('CORSONE', ['SPPR410', 'SPPR402'])]:
        assert Counter(_book_of(actors[name])[0][0, 4]) == Counter(spells) and b'SPPR406' not in actors[name]
    assert files['override/arow03.itm'] == before['override/arow03.itm']
    if variant == 'ward':
        _install(tmp_path, '--force-uninstall-list', '0', '--force-install-list', '0')
        assert _snapshot(tmp_path) == files
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


# BOSS-07. Synthetic maps in the tour's layout, plus a reordered layout
# with preexisting doors, nested pointers and nonempty optional sections.
_VAULT_TABLES = {
    'actors': (0x54, 0x58, 'H', 0x110), 'regions': (0x5c, 0x5a, 'H', 0xc4),
    'spawns': (0x60, 0x64, 'I', 0xc8), 'entrances': (0x68, 0x6c, 'I', 0x68),
    'containers': (0x70, 0x74, 'H', 0xc0), 'items': (0x78, 0x76, 'H', 20),
    'verts': (0x7c, 0x80, 'H', 4), 'ambients': (0x84, 0x82, 'H', 0xd4),
    'variables': (0x88, 0x8c, 'I', 0x54), 'doors': (0xa8, 0xa4, 'I', 0xc8),
    'anims': (0xb0, 0xac, 'I', 0x4c), 'tiled': (0xb8, 0xb4, 'I', 0x68),
    'explored': (0xa0, 0x9c, 'I', 1), 'songs': (0xbc, None, None, 0x90),
    'rest': (0xc0, None, None, 0xe4), 'notes': (0xc4, 0xc8, 'I', 0x34),
    'projectiles': (0xcc, 0xd0, 'I', 0x1c),
}
_GRATES = [
    ((1184, 1140, 1264, 1188), (1160, 1158, 1288, 1170),
     [(74, 95), (74, 96), (74, 97), (75, 95), (75, 96), (75, 97), (76, 95),
      (76, 96), (76, 97), (77, 96), (77, 97), (77, 98), (78, 97), (78, 98)]),
    ((1376, 1248, 1456, 1296), (1352, 1254, 1480, 1302),
     [(86, 106), (87, 105), (87, 106), (87, 107), (88, 105), (88, 106),
      (88, 107), (89, 104), (89, 105), (89, 106), (90, 106)]),
]


def _vault_area(area, edited):
    data = bytearray(0x11c)
    struct.pack_into('<8s8s', data, 0, b'AREAV1.0', area.encode())
    struct.pack_into('<8s', data, 0x94, area.encode())
    counts = dict(zip(_VAULT_TABLES, (5, 4, 8, 1, 8, 23, 313, 0, 0, 0, 56, 0, 0, 1, 1, 0, 0)))
    if edited:
        counts.update(actors=7, verts=9, doors=1, anims=2, notes=1, projectiles=1,
                      ambients=1, variables=1, tiled=1, explored=27)
        order = ['doors', 'anims', 'verts'] + [n for n in counts if n not in ('doors', 'anims', 'verts')]
    else:
        order = [n for n in counts if n not in ('ambients', 'variables', 'doors', 'tiled')]
    for name in order:
        field, quantity, fmt, stride = _VAULT_TABLES[name]
        struct.pack_into('<I', data, field, len(data))
        if quantity:
            struct.pack_into('<' + fmt, data, quantity, counts[name])
        data += bytes(counts[name] * stride)
    if not edited:
        for field in (0x84, 0x88, 0xa8, 0xb8):
            struct.pack_into('<I', data, field, 0x17f0)
        assert len(data) == 12008 and _u32(data, 0xb0) == 0x1cd4 and _u32(data, 0xc0) == 0x2e04
    target = _u32(data, 0x54) + (4 if edited else 1) * 0x110
    struct.pack_into('<HH', data, target + 0x20, 1295, 1206)
    struct.pack_into('<I', data, target + 0x40, 0x1234 if edited else 0xffffff)
    struct.pack_into('<8s', data, target + 0x80, b'DW#ULCWO' if edited else b'dw#ulcwo')
    struct.pack_into('<I', data, _u32(data, 0x54) + 0x40, 0xffffff)
    struct.pack_into('<8s', data, _u32(data, 0xb0), b'OLDLIGHT')
    struct.pack_into('<8s', data, _u32(data, 0x70), b'Old pile')
    if edited:
        struct.pack_into('<8s', data, _u32(data, 0xa8) + 32, b'OLDDOOR')
        nested = _book_cre({}, name='Stored')
        struct.pack_into('<II', data, _u32(data, 0x54) + 0x88, len(data), len(nested))
        data += nested
        struct.pack_into('<IH', data, _u32(data, 0xcc) + 8, len(data), 0x108)
        data += b'F' * 0x108
    return data


def _u32(data, at):
    return struct.unpack_from('<I', data, at)[0]


def _vault_wed(edited):
    # In the second variant, even the overlay and secondary headers move.
    layers, doors = (2, 1) if edited else (5, 0)
    w, h = (10, 7) if edited else (37, 26)
    table = 0x20 if edited else 0xac
    ovl = 0x20 + doors * 26 if edited else 0x20
    secondary = ovl + layers * 24
    data = bytearray(secondary + 20)
    grid = len(data)
    for i in range(w * h):
        data += struct.pack('<HHH4x', i, 1, 0xffff)
    dtile = len(data)
    data += bytes(2 * doors)
    lookup = len(data)
    data += b''.join(struct.pack('<H', i) for i in range(w * h))
    walls = len(data)
    data += struct.pack('<HH', 0, 1) * (((w + 9) // 10) * ((2 * h + 14) // 15))
    polys = len(data)
    n = 1 if edited else 144
    data += struct.pack('<II10x', 0, 4) * (n + 2 * doors)
    indices = len(data)
    data += bytes(2 if edited else 448)
    verts = len(data)
    data += struct.pack('<8H', 4, 5, 7, 6, 8, 1, 4, 2)
    if not edited:
        data += bytes(17976 - len(data))
        assert (grid, dtile, walls, polys, verts) == (0xac, 0x2640, 0x2dc4, 0x2e04, 0x39e4)
    struct.pack_into('<8s6I', data, 0, b'WED V1.3', layers, doors, ovl, secondary, table, dtile)
    struct.pack_into('<5I', data, secondary, n, polys, verts, walls, indices)
    for i in range(layers):
        struct.pack_into('<HH8s4xII', data, ovl + 24 * i, w if not i else 0, h if not i else 0,
                         b'DUNGEON', grid if not i else lookup, lookup if not i else walls)
    if edited:
        struct.pack_into('<8s5HII', data, table, b'OLDDOOR', 1, 0, 1, 1, 1, polys + 18, polys + 36)
    return data


def _boss07_game(root, game, edited):
    _fake_game(root, game=game)
    out = root / 'override'
    area = 'AR3901' if game == 'bgee' else 'BG3901'
    (out / 'ACTION.IDS').write_text(ACTION + '472 EEex_LuaAction(S:Chunk*)\n'
        '213 StaticStart(O:Object*)\n214 StaticStop(O:Object*)\n153 ChangeEnemyAlly(O:Object*,I:Value*EA)\n'
        '340 PlaySound(S:Sound*)\n341 DisplayString(O:Object*,I:StrRef*)\n342 StartRainNow()\n343 DayNight(I:Time*)\n')
    (out / 'TRIGGER.IDS').write_text(TRIGGER + '0x410E EEex_LuaTrigger(S:Chunk*)\n'
        '0x4023 DifficultyLT(I:Amount*Difflev)\n0x0036 OnCreation()\n')
    (out / 'SPELL.IDS').write_text(IDS['SPELL'] + '1214 CLERIC_DRAW_UPON_HOLY_MIGHT\n'
        '1314 CLERIC_UNHOLY_BLIGHT\n1416 CLERIC_CLOAK_OF_FEAR\n3999 RESTORE_FULL_HEALTH\n')
    scripts = {'DW#ICHAR': 'StartRainNow() DayNight(0) ReallyForceSpell(Myself,RESTORE_FULL_HEALTH) '
                             'ReallyForceSpellRES("dw#ichar",Player1)',
               'SHARED': 'SetGlobal("OldGroup","LOCALS",1)', 'WTASIGHT': 'AttackOneRound(Player1)'}
    if not edited:
        scripts.update({area: 'SetGlobal("OldArea","MYAREA",1)', 'DW#MG214': 'AttackOneRound(Player1)',
                        'DW2MP2GE': 'AttackOneRound(Player1)'})
    fixture = root / 'fixture'
    for name, actions in scripts.items():
        (fixture / f'{name}.baf').write_text(f'IF True() THEN RESPONSE #100 {actions} END\n')
    (fixture / 'vault.tp2').write_text('BACKUP ~fixture/vault~\nAUTHOR ~BGSE~\nBEGIN ~Vault~\n' +
                                      ''.join(f'COMPILE ~fixture/{n}.baf~\n' for n in scripts))
    _run(root, 'fixture/vault.tp2', '--force-install-list', '0')
    (out / f'{area}.ARE').write_bytes(_vault_area(area, edited))
    (out / f'{area}.WED').write_bytes(_vault_wed(edited))
    for name in ('WOLFVA1', 'IMMUNE1', 'RING95', 'BLUN03', 'MINHP1'):
        (out / f'{name}.itm').write_bytes(_itm_file())
    if not edited:
        for name in ('WOLF08', 'ABISH01'):
            (out / f'{name}.wav').write_bytes(b'RIFF')
        (out / 'SPPR314.spl').write_bytes(_spl(2))
    for code in '103 112 114 118 205 211 212 217 224 302 308 312 317 327 401 406 408 430'.split():
        if not (edited and code in ('327', '430')):
            (out / f'SPWI{code}.spl').write_bytes(_spl(1))
    for name in ('ICHARY', 'GHOUL', 'OGREMA', 'WOLFVA01', 'LENDAR', 'OGREMA02'):
        if edited and name == 'OGREMA':
            continue
        items = [('WOLFVA1', 9), ('IMMUNE1', 4), ('RING95', 5)] if name == 'WOLFVA01' else [('JUNK', 11)]
        if name == 'ICHARY' and not edited:
            items = [('BLUN03', 9), ('MINHP1', 6), ('IMMUNE1', 5), ('RING99', 4)]
        src = _book_cre({(1, 7): ['EXTRA'], (2, 1): ['DONOR']} if edited else {}, items=items, name=name)
        scripts = ['' if edited else 'SHARED', 'DIALOG', '', '', 'WTASIGHT']
        cre = bytearray(_patch_cre(src, cls=126, hp=3, thac0=20, scripts=scripts, effs=[_fx_v1(42)] if edited else []))
        struct.pack_into('<8s', cre, 0x2cc, b'OGRMA3')
        if not edited:
            cre = _with_effect(cre, 326, 'OTHER')
        (out / f'{name}.cre').write_bytes(cre)
    return area


@pytest.mark.parametrize('game', ['eet', 'bgee'])
def test_boss07_ulcaster_and_firewine(tmp_path, game):
    edited = game == 'bgee'
    area = _boss07_game(tmp_path, game, edited)
    before = _snapshot(tmp_path)
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output and 'ERROR' not in output and 'WARNING' not in output, output
    files = _snapshot(tmp_path)
    assert 'override/bgsegrt.bam' in files, output
    _check_vault_area(files, before, area, edited)
    _check_vault_wed(files, before, area)
    _check_boss07_actors(files, edited)
    assert files['override/blun03.itm'] == before['override/blun03.itm']
    _check_boss07_scripts(tmp_path, area, edited)
    _install(tmp_path, '--force-uninstall-list', '0', '--force-install-list', '0')
    assert _snapshot(tmp_path) == files
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


def _area_sections(data):
    assert data[:8] == b'AREAV1.0'
    spans = [(0, 0x11c)]
    tables = {}
    for name, (field, quantity, fmt, stride) in _VAULT_TABLES.items():
        start = _u32(data, field)
        count = struct.unpack_from('<' + fmt, data, quantity)[0] if quantity else 1
        end = start + count * stride
        assert 0x11c <= start <= end <= len(data), name
        tables[name] = data[start:end]
        if count:
            spans.append((start, end))
    for offset in range(0, len(tables['actors']), 0x110):
        start, size = struct.unpack_from('<II', tables['actors'], offset + 0x88)
        if size:
            assert data[start:start + 8] == b'CRE V1.0'
            spans.append((start, start + size))
    for offset in range(0, len(tables['projectiles']), 0x1c):
        start, size = struct.unpack_from('<IH', tables['projectiles'], offset + 8)
        assert data[start:start + size] == b'F' * size
        spans.append((start, start + size))
    spans.sort()
    assert spans[-1][1] == len(data)
    assert all(end == start for (_, end), (start, _) in zip(spans, spans[1:])), spans
    return tables


def _check_vault_area(files, before, area, edited):
    key = f'override/{area.lower()}.are'
    old, new = before[key], files[key]
    assert len(new) == len(old) + 41 * 4 + 2 * (0xc8 + 0x4c)
    assert new[8:16].rstrip(b'\0') == new[0x94:0x9c].rstrip(b'\0') == area.encode()
    initial, tables = _area_sections(old), _area_sections(new)
    if not edited:
        assert (_u32(new, 0xa8), _u32(new, 0xb0)) == (0x1d78, 0x1f08)
        assert [_u32(new, f) for f in (0x84, 0x88, 0xb8)] == [0x17f0] * 3
    extra = {'doors': 400, 'verts': 164, 'anims': 152}
    for name, prev in initial.items():
        assert len(tables[name]) == len(prev) + extra.get(name, 0), name
        if name not in ('actors', 'projectiles'):
            assert tables[name].startswith(prev), name
    actors = bytearray(initial['actors'])
    wolf = actors.upper().index(b'DW#ULCWO') - 0x80
    struct.pack_into('<I', actors, wolf + 0x40, 0)
    if edited:
        struct.pack_into('<I', actors, 0x88, _u32(actors, 0x88) + 716)
    assert tables['actors'] == actors
    points = list(struct.iter_unpack('<HH', tables['verts']))
    first = len(initial['verts']) // 4
    for i, (box, dest, cells) in enumerate(_GRATES, 1):
        door = len(initial['doors']) + (i - 1) * 0xc8
        d = tables['doors'][door:door + 0xc8]
        assert d[:32].rstrip(b'\0') == f'Iron Grate {i}'.encode()
        assert d[32:40] == f'BGSEGRT{i}'.encode()
        assert struct.unpack_from('<IIHHI', d, 0x28) == (0x202, first, 4, 4, first + 4)
        assert struct.unpack_from('<8H', d, 0x38) == box * 2
        x, y, right, bottom = box
        assert points[first:first + 8] == [(right, bottom), (x, bottom), (x, y), (right, y)] * 2
        assert struct.unpack_from('<IHHI', d, 0x48) == (first + 8, 0, len(cells), first + 8)
        assert points[first + 8:first + 8 + len(cells)] == cells
        first += 8 + len(cells)
        assert struct.unpack_from('<HH', d, 0x54) == (60, 4) and _u32(d, 0x68) == 30
        assert not any(d[0x6c:0x88])
        assert struct.unpack_from('<II4HI', d, 0x88) == (35, 35, *dest, 0xffffffff)
        at = len(initial['anims']) + (i - 1) * 0x4c
        anim = tables['anims'][at:at + 0x4c]
        assert anim[:32].rstrip(b'\0') == f'BGSEGRT{i}_BARS'.encode()
        assert struct.unpack_from('<HHI8sHHI', anim, 32) == (x + 40, y + 24, 0xffffffff, b'BGSEGRT\0', 0, 0, 0x41)
    assert first == len(points)
    bam = files['override/bgsegrt.bam']
    assert bam == (ROOT / 'bgse/assets/bgsegrt.bam').read_bytes()
    assert struct.unpack_from('<8sHBB', bam) == (b'BAM V1  ', 1, 1, 0)
    frame, palette, lookup = struct.unpack_from('<III', bam, 12)
    w, h, cx, cy, offset = struct.unpack_from('<HHhhI', bam, frame)
    assert (w, h, cx, cy) == (96, 96, 48, 92) and offset & 0x80000000
    assert struct.unpack_from('<HH', bam, frame + 12) == (1, 0)
    assert _u32(bam, palette) == 0x00ff00 and palette + 1024 == lookup
    assert struct.unpack_from('<H', bam, lookup) == (0,)
    pixels = bam[offset & 0x7fffffff:]
    assert len(pixels) == w * h and 0 < pixels.count(0) < len(pixels)


def _check_vault_wed(files, before, area):
    key = f'override/{area.lower()}.wed'
    old, new = before[key], files[key]
    assert new[:8] == b'WED V1.3' and len(new) == len(old) + 52
    layers, doors, ovl, sec, table, tiles = struct.unpack_from('<6I', new, 8)
    assert doors == _u32(old, 12) + 2 and table == _u32(old, 24)
    at = table + (doors - 2) * 26
    for i in range(2):
        assert struct.unpack_from('<8s5HII', new, at + 26 * i) == (f'BGSEGRT{i+1}'.encode(), 1, 0, 0, 0, 0, 0, 0)
    # Reverse only the specified relocations, then require the exact old WED.
    restored = bytearray(new[:at] + new[at + 52:])
    struct.pack_into('<I', restored, 12, doors - 2)
    fields = [16, 20, 28] + [_u32(old, 20) + i for i in (4, 8, 12, 16)]
    fields.extend(_u32(old, 16) + 24 * i + j for i in range(layers) for j in (16, 20))
    fields.extend(table + 26 * i + j for i in range(doors - 2) for j in (18, 22))
    for field in fields:
        value = _u32(old, field)
        assert _u32(restored, field) == value + (52 if value >= at else 0)
        struct.pack_into('<I', restored, field, value)
    assert restored == old

    n, polys, vertices, walls, indices = struct.unpack_from('<5I', new, sec)
    w, h = struct.unpack_from('<HH', new, ovl)
    groups = ((w + 9) // 10) * ((h * 2 + 14) // 15)
    spans = [(0, 32), (table, table + 26 * doors), (ovl, ovl + 24 * layers), (sec, sec + 20),
             (walls, walls + groups * 4), (polys, polys + 18 * n), (indices, vertices), (vertices, len(new))]
    for i in range(layers):
        width, height, grid, lookup = struct.unpack_from('<HH12xII', new, ovl + 24 * i)
        if width * height:
            rows = [struct.unpack_from('<HH', new, grid + j * 10) for j in range(width * height)]
            spans.extend([(grid, grid + 10 * len(rows)), (lookup, lookup + 2 * max(a + b for a, b in rows))])
    for i in range(groups):
        a, b = struct.unpack_from('<HH', new, walls + i * 4)
        assert indices + (a + b) * 2 <= vertices
    for i in range(doors - 2):
        idx, count, opened, closed, op, cl = struct.unpack_from('<4HII', new, table + 26 * i + 10)
        spans.extend([(tiles + 2 * idx, tiles + 2 * (idx + count)), (op, op + 18 * opened), (cl, cl + 18 * closed)])
    for pos in range(polys, indices, 18):
        first, count = struct.unpack_from('<II', new, pos)
        assert vertices + (first + count) * 4 <= len(new)
    spans.sort()
    assert all(a < b <= len(new) for a, b in spans)
    assert all(end == start for (_, end), (start, _) in zip(spans, spans[1:])), spans


def _check_boss07_actors(files, edited):
    def actor(name, hp, thac0):
        data = files[f'override/{name}.cre']
        assert data[:8] == b'CRE V1.0' and struct.unpack_from('<HH', data, 0x24) == (hp, hp)
        assert data[0x52] == thac0
        return data

    ichary = actor('ichary', 80, 5)
    assert ichary[0x53] == 3 and ichary[0x5d] == 90 and ichary[0x250:0x258] == b'DW#ICHAR'
    assert _items_of(ichary)[9] == 'BGSEICFL' and _items_of(ichary)[6] == 'MINHP1'
    if not edited:
        assert _items_of(ichary)[4] == 'RING99' and _items_of(ichary)[5] == 'IMMUNE1'
    flail = parse_itm(files['override/bgseicfl.itm'], 'BGSEICFL')
    assert flail['enchantment'] == 1 and flail['flags'] & 0x44 == 0x40
    assert [(ab['thac0'], ab['dice'], ab['sides'], ab['damageBonus'], ab['damageType'])
            for ab in flail['abilities']] == [(1, 1, 6, 2, 2)]
    fiend = actor('bgseulcf', 58, 13)
    wolf = actor('cbulcwlf', 68, 11)
    for cre, dv, ai in ((fiend, b'bgse_ulc_fiend', b'DW#MG214'), (wolf, b'bgse_ulc_wolf', b'DW2MP2GE')):
        assert cre[0x53] == 2 and cre[0x270] == 128 and cre[0x280:0x2a0].rstrip(b'\0') == dv
        assert cre[0x248:0x268].rstrip(b'\0') == b'BGSEULCV' and not any(cre[0x2cc:0x2d4])
        assert cre[0x268:0x270] == (b'WTASIGHT' if edited else ai) and b'DW#ULCWO' not in cre.upper()
    assert _u32(fiend, 0x28) == 0x7f58 and fiend[0x273] == 7 and fiend[0x234:0x236] == b'\6\6'
    assert _u32(fiend, 0x2c8) == 0 and _items_of(fiend) == {9: 'BGSEULCT'}
    assert _items_of(wolf) == {9: 'WOLFVA1', 4: 'IMMUNE1', 5: 'RING95'}
    claw = parse_itm(files['override/bgseulct.itm'], 'BGSEULCT')
    assert claw['enchantment'] == 1 and claw['flags'] & 0x40 and not claw['equipping']
    assert claw['abilities'][0]['attackType'] == 1 and claw['abilities'][0]['damageBonus'] == 1
    book, known = _book_of(fiend)
    assert set(book) == {(1, 2), (1, 3)} and len(known) == 3
    assert book[1, 2] == ['SPWI205'] and sorted(book[1, 3]) == ['SPWI302', 'SPWI312']

    def effects(name):
        data = files[f'override/{name}.spl']
        spl = parse_spl(data, name)
        assert len(spl['abilities']) == 1 and not spl['casting']
        ab = spl['abilities'][0]
        assert ab['target'] == 5 and ab['speed'] == 0 and ab['minLevel'] == 1
        assert len(data) == 0x9a + len(ab['effects']) * 48
        assert all((fx['power'], fx['target'], fx['resist'], fx['prob1']) == (0, 2, 0, 100) for fx in ab['effects'])
        return ab['effects']

    ward, release = effects('bgseulcw'), effects('bgseulcr')
    assert all(fx['timing'] == 9 for fx in ward)
    assert Counter((fx['opcode'], fx['p1'], fx['p2']) for fx in ward) == Counter(
        [(102, level, 0) for level in range(1, 10)] + [(120, 0, 1), (120, 0, 2), (208, 1, 0)])
    assert [(fx['opcode'], fx['res'], fx['p2']) for fx in release] == [(321, 'BGSEULCW', 0)]
    registry = files['override/m_bgsehk.lua']
    assert b"['dw#ichar']='fighter'" in registry and b"['bgseulcv']='auto'" in registry
    invoker = actor('lendar', 43, 13)
    assert invoker[0x234] == 7 and invoker[0x273] == 1 and _u32(invoker, 0x244) == 0x08000000
    assert parse_cre(invoker, 'LENDAR')['opcodes'] == ([] if edited else [0, 326])
    _assert_book(invoker, ['SPWI112 SPWI112 SPWI118 SPWI103 SPWI114', 'SPWI217 SPWI217 SPWI211 SPWI212',
                           'SPWI308 SPWI308 ' + ('SPWI302' if edited else 'SPWI327') + ' SPWI302',
                           'SPWI406 ' + ('SPWI408' if edited else 'SPWI430')])
    oni = actor('ogrema02', 64, 11)
    assert oni[0x234:0x236] == bytes((8, 8)) and oni[0x53] == 2 and oni[0x23a] == 17 and oni[0x273] == 126
    assert oni[0x248:0x258].rstrip(b'\0') == b'BGSEOGM2DIALOG' and oni[0x2cc:0x2d4].rstrip(b'\0') == b'OGRMA3'
    _assert_book(oni, ['SPWI112 SPWI112 SPWI118 SPWI114', 'SPWI212 SPWI224 SPWI211',
                       'SPWI312 SPWI308 SPWI317', 'SPWI408 SPWI401'])
    assert b'EXTRA' not in invoker + oni
    if edited:
        assert b'DONOR' in invoker and b'DONOR' in oni


def _check_boss07_scripts(root, area, edited):
    scripts = _decompile(root, [area, 'BGSEULCV', 'DW#ICHAR', 'BGSEOGM2'])
    storm = scripts['DW#ICHAR']
    assert not any(s in storm.lower() for s in ('daynight', 'startrainnow', 'restore_full_health',
                                                'reallyforcespellres', 'setglobaltimer'))
    assert 'See([PC])' in storm and 'NumTimesTalkedTo(0)' in storm and 'Dialog([PC])' in storm
    assert 'HPPercentLT(Myself,50)' in storm and 'Detect([PC])' in storm and 'StartDialogNoSet([PC])' in storm
    assert 'Global("DMWWIcharydStorm","GLOBAL",0)' in storm
    surge = [b for b in storm.split('\nEND') if 'ReallyForceSpell(' in b]
    assert len(surge) == 2 and storm.index('BGSE_Claim') > storm.rindex('ReallyForceSpell(')
    for block, check, cast in zip(surge, ('DifficultyLT(HARD)', 'DifficultyGT(NORMAL)'),
                                  ('CLOAK_OF_FEAR' if edited else 'UNHOLY_BLIGHT', 'CLOAK_OF_FEAR')):
        assert check in block and 'Global("DMWWIcharydStorm","GLOBAL",1)' in block
        assert block.index('DestroyItem("minhp1")') < block.index('SetGlobal("DMWWIcharydStorm","GLOBAL",2)')
        assert re.findall(r'ReallyForceSpell\(Myself,CLERIC_(\w+)\)', block) == ['DRAW_UPON_HOLY_MIGHT', cast]
    chamber, duo = scripts[area], scripts['BGSEULCV']
    assert 'OnCreation()' in chamber and 'SetGlobal("BGSE_UlcVaultHint","MYAREA",0)' in chamber
    assert 'Global("BGSE_UlcVaultSpawn","MYAREA",0)' in chamber and chamber.count('CreateCreature(') == 2
    assert chamber.count('NearLocation(') == 6 and 'NearLocation(Player6,1386,1135,28)' in chamber
    assert chamber.count('PlaySound(') == (0 if edited else 2)
    assert ('OldArea' in chamber) == (not edited)
    for n in (1, 2):
        assert f'OpenState("Iron Grate {n}",TRUE)' in chamber and f'OpenState("BGSEGRT{n}",TRUE)' in duo
        assert f'StaticStop("BGSEGRT{n}_BARS")' in chamber and f'StaticStart("BGSEGRT{n}_BARS")' in chamber
    assert 'SetGlobal("BGSE_UlcVaultOpen","MYAREA",0)' not in chamber + duo
    assert duo.count('ReallyForceSpellRES("BGSEULCW",Myself)') == 1
    assert 'Global("BGSE_UlcWarded","LOCALS",0)' in duo and 'ChangeEnemyAlly(Myself,NEUTRAL)' in duo
    assert duo.index('NoAction()') < duo.index('ReallyForceSpellRES("BGSEULCR",Myself)') < duo.index('Enemy()')
    assert duo.count('CreateCreature("GHOUL",') == 4 and duo.index('BGSE_Claim') > duo.rindex('CreateCreature')
    assert 'Name("bgse_ulc_fiend",Myself)' in duo and 'Global("BGSE_UlcVaultRaised","MYAREA",0)' in duo
    assert duo.index('SetGlobal("BGSE_UlcVaultRaised","MYAREA",1)') < duo.index('CreateCreature')
    assert 'SetGlobal("BGSE_UlcVaultRaised","MYAREA",0)' not in chamber + duo
    bark = scripts['BGSEOGM2']
    assert 'Allegiance(Myself,ENEMY)' in bark and 'See(NearestEnemyOf(Myself))' in bark
    assert 'Global("BGSE_Ogm2Bark","LOCALS",0)' in bark and 'SetGlobal("BGSE_Ogm2Bark","LOCALS",1)' in bark
    assert bark.count('DisplayStringHead(') == 1
    if not edited:
        assert bark.index('DisplayStringHead(') < bark.index('OldGroup')
        assert b'BGSE_Ogm2Bark' not in (root / 'override/SHARED.bcs').read_bytes()
    tlk = (root / 'lang/en_us/dialog.tlk').read_bytes()
    assert _tlk_text(tlk, int(re.search(r'DisplayStringHead\(Myself,(\d+)', bark)[1])) == (
        'Seal the tunnel to Gullykin — leave no witnesses!')
    assert _tlk_text(tlk, int(re.search(r'DisplayString\(Player1,(\d+)', chamber)[1])) == (
        'From behind the rusted iron bars echoes a low, starving snarl — and a rasping infernal whisper...')


@pytest.mark.parametrize('variant', ['standalone', 'missing-wed', 'bad-are', 'bad-wed'])
def test_boss07_vault_requires_a_writable_pair(tmp_path, variant):
    area = _boss07_game(tmp_path, 'bg2ee' if variant == 'standalone' else 'eet', False)
    out = tmp_path / 'override'
    if variant == 'missing-wed':
        (out / f'{area}.WED').unlink()
        (out / 'DW#ICHAR.bcs').unlink()
    elif variant == 'bad-are':
        data = _vault_area(area, False)
        struct.pack_into('<I', data, 0x70, len(data) - 1)
        (out / f'{area}.ARE').write_bytes(data)
    elif variant == 'bad-wed':
        data = _vault_wed(False)
        struct.pack_into('<I', data, 0x34, len(data) - 1)
        (out / f'{area}.WED').write_bytes(data)
    before = _snapshot(tmp_path)
    output = _install(tmp_path, '--force-install-list', '0')
    assert 'SUCCESSFULLY INSTALLED' in output and 'ERROR' not in output, output
    files = _snapshot(tmp_path)
    assert not any(n.startswith(('override/bgseulc', 'override/bgsegrt', 'override/cbulcwlf')) for n in files)
    if variant in ('standalone', 'missing-wed'):
        assert 'override/bgseicfl.itm' not in files
    for key, data in before.items():
        if '3901.' in key or (variant == 'standalone' and key.split('/')[-1].split('.')[0] in
                             ('dw#ichar', 'ichary', 'lendar', 'ogrema02')):
            assert files[key] == data
    if variant == 'missing-wed':
        assert 'override/dw#ichar.bcs' not in files
    assert ('override/bgseogm2.bcs' in files) == (variant != 'standalone')
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before


def test_boss07_empty_tables_without_offsets(tmp_path):
    area = _boss07_game(tmp_path, 'eet', False)
    out = tmp_path / 'override'
    wed = _vault_wed(False)
    struct.pack_into('<I', wed, 0x18, 0)
    (out / f'{area}.WED').write_bytes(wed)
    # No previous geometry or animations. Their old space is unrelated
    # padding that the installer must not reuse.
    data = _vault_area(area, False)
    for field in (0x7c, 0x80, 0xa8, 0xac, 0xb0):
        struct.pack_into('<I', data, field, 0)
    (out / f'{area}.ARE').write_bytes(data)
    before = _snapshot(tmp_path)
    _install(tmp_path, '--force-install-list', '0')
    installed = _snapshot(tmp_path)
    new = installed['override/bg3901.wed']
    assert _u32(new, 0x18) == len(wed) and new[len(wed):len(wed)+8] == b'BGSEGRT1'
    assert new[-26:-18] == b'BGSEGRT2'
    new = installed['override/bg3901.are']
    assert _u32(new, 0x7c) == len(data) and _u32(new, 0xa8) == len(data) + 164
    assert _u32(new, 0xb0) == len(data) + 564 and len(new) == len(data) + 716
    _install(tmp_path, '--force-uninstall-list', '0')
    assert _snapshot(tmp_path) == before
