"""Campaign stages and the curated map of world-map regions to the stage they open in (EET).

The progression ledger reads everything else from the installed game. What the game files cannot say
on their own is the story order: in which chapter the party can first enter a region. That knowledge is
kept here, one line per world-map area (or a special interior), each with its reason. Interiors are not
listed: the ledger gives an area the earliest stage of the areas whose travel regions lead into it.

Chapter numbers are EET's `CHAPTER` global (BG1 1-7, Siege of Dragonspear 7-12, SoA 13-19, ToB 20-22),
read from the games's own chapter changes (`IncrementChapter`/`SetGlobal("Chapter",...)`, listed by
`progression_ledger.py build` under `chapterChanges`). XP caps are `chriz-bg-modpack` component 652
(`campaign-xp/runtime/xp-banking/cbmbank_policy.lua`, `chapterCaps`); the BG1 prologue (`CHAPTER` 0)
uses chapter 1's cap, and the SoD prologue runs at `CHAPTER` 7 with chapter 7's cap.
"""

# (stage id, campaign, CHAPTER value, label, XP cap of component 652)
STAGES = (
    ('BG1:0', 'BG1', 0, 'BG1 prologue: Candlekeep', 16000),
    ('BG1:1', 'BG1', 1, 'BG1 chapter 1: the Sword Coast road (Friendly Arm, Beregost)', 16000),
    ('BG1:2', 'BG1', 2, 'BG1 chapter 2: Nashkel and the mines', 16000),
    ('BG1:3', 'BG1', 3, 'BG1 chapter 3: assassins and the Bandit Camp', 20000),
    ('BG1:4', 'BG1', 4, 'BG1 chapter 4: Cloakwood and its mines', 32000),
    ('BG1:5', 'BG1', 5, "BG1 chapter 5: Baldur's Gate", 64000),
    ('BG1:6', 'BG1', 6, 'BG1 chapter 6: return to Candlekeep', 85000),
    ('BG1:7', 'BG1', 7, 'BG1 chapter 7: the Undercity and Sarevok', 161000),
    ('SoD:7', 'SoD', 7, "SoD prologue: Baldur's Gate after Sarevok", 161000),
    ('SoD:8', 'SoD', 8, 'SoD chapter 8: Coast Way Crossing', 200000),
    ('SoD:9', 'SoD', 9, "SoD chapter 9: Troll Claw Woods and Boareskyr Bridge", 250000),
    ('SoD:10', 'SoD', 10, 'SoD chapter 10: the coalition camp', 350000),
    ('SoD:11', 'SoD', 11, 'SoD chapter 11: Dragonspear Castle', 420000),
    ('SoD:12', 'SoD', 12, 'SoD chapter 12: Avernus and the end', 500000),
    ('SoA:13', 'SoA', 13, "SoA chapter 1: Irenicus' dungeon", 500000),
    ('SoA:14', 'SoA', 14, 'SoA chapter 2: Athkatla and the Amn wilderness', 1000000),
    ('SoA:15', 'SoA', 15, 'SoA chapter 3: Bodhi or the Shadow Thieves', 2500000),
    ('SoA:16', 'SoA', 16, 'SoA chapter 4: Brynnlaw and Spellhold', 2900000),
    ('SoA:17', 'SoA', 17, 'SoA chapter 5: the Underdark', 3250000),
    ('SoA:18', 'SoA', 18, 'SoA chapter 6: back on the surface', 3500000),
    ('SoA:19', 'SoA', 19, 'SoA chapter 7: Suldanessellar and Hell', 3500000),
    ('ToB:20', 'ToB', 20, 'ToB chapter 8: Saradush', 5000000),
    ('ToB:21', 'ToB', 21, 'ToB chapter 9: Amkethran, Abazigal and Sendai', 8000000),
    ('ToB:22', 'ToB', 22, 'ToB chapter 10: the Throne of Bhaal', 8900000),
)

STAGE_ORDER = {stage[0]: index for index, stage in enumerate(STAGES)}

_OPEN = 'open from the start: no story gate (EET world map marks it reachable or revealed from a neighbour)'
_TOTSC = 'Tales of the Sword Coast: Ulgoth\'s Beard is on the map from the start; its quests lead on'

# Area resref -> (stage id, reason). World-map areas first, then special interiors whose story gate differs
# from the area that leads into them (a fixed entry is never lowered by its neighbours).
REGIONS = {
    # --- BG1 -------------------------------------------------------------------------------------------
    'BG2600': ('BG1:0', 'Candlekeep in the prologue; BG2600.BCS and CH1CUT04 move on to chapter 1'),
    'BG2700': ('BG1:1', "Lion's Way, the first area after Candlekeep"),
    'BG2300': ('BG1:1', 'Friendly Arm Inn, ' + _OPEN),
    'BG3300': ('BG1:1', 'Beregost, ' + _OPEN),
    'BG4800': ('BG1:2', 'Nashkel: arriving raises the chapter (BG4800.BCS IncrementChapter Chptxt2)'),
    'BG4900': ('BG1:2', 'Nashkel Carnival: arriving raises the chapter (BG4900.BCS Chptxt2)'),
    'BG5400': ('BG1:2', 'Nashkel Mines: arriving raises the chapter (BG5400.BCS Chptxt2)'),
    'BG1900': ('BG1:3', 'Bandit Camp: hidden on the map until chapter 3 (map flags 0); FIGHTS-01'),
    'BG2200': ('BG1:4', 'Cloakwood: hidden on the map until the Bandit Camp letters (map flags 0)'),
    'BG1600': ('BG1:4', 'Cloakwood Grove, entered through the Cloakwood (chapter 4)'),
    'BG1700': ('BG1:4', 'Cloakwood Crossings, entered through the Cloakwood (chapter 4)'),
    'BG1800': ('BG1:4', 'Cloakwood Mines, the chapter 4 goal; Davaeorn ends it (BG1803.BCS Chptxt5)'),
    'BG2100': ('BG1:4', 'Cloakwood Falls (spider nest), entered through the Cloakwood (chapter 4)'),
    'BG0100': ('BG1:5', "Baldur's Gate district; the city opens in chapter 5"),
    'BG0200': ('BG1:5', "Baldur's Gate district; the city opens in chapter 5"),
    'BG0300': ('BG1:5', "Baldur's Gate district; the city opens in chapter 5"),
    'BG0600': ('BG1:5', "Baldur's Gate district; the city opens in chapter 5"),
    'BG0700': ('BG1:5', "Baldur's Gate district; the city opens in chapter 5"),
    'BG0800': ('BG1:5', "Baldur's Gate district; the city opens in chapter 5"),
    'BG1100': ('BG1:5', "Baldur's Gate district; the city opens in chapter 5"),
    'BG1200': ('BG1:5', "Baldur's Gate district; the city opens in chapter 5"),
    'BG1300': ('BG1:5', "Baldur's Gate district; the city opens in chapter 5"),
    'BG0900': ('BG1:1', "Wyrm's Crossing (the bridge); the guards turn the party back until chapter 5"),
    'BG2626': ('BG1:6', 'Candlekeep on the return (CUTCKEEP Chptxt6); escaping it raises chapter 7 (BG2626.BCS)'),
    'BG5506': ('BG1:6', 'the caves the party flees through out of Candlekeep (FIGHTS-01 #28/#29)'),
    'BG0123': ('BG1:7', 'the Undercity, chapter 7 only (FIGHTS-01 #33)'),
    'BG0125': ('BG1:7', 'the Temple of Bhaal under the city, the final fight (FIGHTS-01 #35)'),
    'BG0108': ('BG1:7', 'the Ducal Palace coronation party, chapter 7 (FIGHTS-01 #32)'),
    'BG1000': ('BG1:1', _TOTSC),
    'BG0500': ('BG1:1', "Durlag's Tower; " + _TOTSC),
    'BG1008': ('BG1:1', 'Ice Island; ' + _TOTSC),
    'BG2000': ('BG1:1', "Balduran's Isle (Werewolf Island), by Mendas's ship; " + _TOTSC),
    'BG0400': ('BG1:1', 'Upper Chionthar, ' + _OPEN),
    'BG1400': ('BG1:1', 'Lower Chionthar, ' + _OPEN),
    'BG2400': ('BG1:1', 'Peldvale, ' + _OPEN),
    'BG2800': ('BG1:1', 'Coast Way, ' + _OPEN),
    'BG2900': ('BG1:1', 'Larswood, ' + _OPEN),
    'BG3000': ('BG1:1', 'Spider Wood, ' + _OPEN),
    'BG3100': ('BG1:1', 'Rocky Coast, ' + _OPEN),
    'BG3200': ('BG1:1', 'High Hedge, ' + _OPEN),
    'BG3400': ('BG1:1', 'Temple of Lathander, ' + _OPEN),
    'BG3500': ('BG1:1', 'Sharp Teeth Plain, ' + _OPEN),
    'BG3600': ('BG1:1', 'Seawatcher, ' + _OPEN),
    'BG3700': ('BG1:1', 'Red Canyons, ' + _OPEN),
    'BG3800': ('BG1:1', 'Trade Way North, ' + _OPEN),
    'BG3900': ('BG1:1', 'Ulcaster School, ' + _OPEN),
    'BG4000': ('BG1:1', 'Gullykin, ' + _OPEN),
    'BG4100': ('BG1:1', 'Ancient Ruins, ' + _OPEN),
    'BG4200': ('BG1:1', 'Wilderness Lake, ' + _OPEN),
    'BG4300': ('BG1:1', 'Trade Way South, ' + _OPEN),
    'BG4400': ('BG1:1', 'Lonely Peaks, ' + _OPEN),
    'BG4500': ('BG1:1', 'Firewine Bridge, ' + _OPEN),
    'BG4600': ('BG1:1', 'Bear River, ' + _OPEN),
    'BG4700': ('BG1:1', 'Xvart Village, ' + _OPEN),
    'BG5000': ('BG1:1', 'Valley of the Tombs, ' + _OPEN),
    'BG5100': ('BG1:1', 'Gnoll Stronghold, ' + _OPEN),
    'BG5200': ('BG1:1', 'Dryad Falls, ' + _OPEN),
    'BG5300': ('BG1:1', 'Fire Leaf Forest, ' + _OPEN),
    'BG5500': ('BG1:1', 'Gibberling Mountains, ' + _OPEN),
    'OH2000': ('BG1:2', "Adoy's Enclave, Neera's BG1 quest (offered once she has joined)"),
    'OH3000': ('BG1:2', "Cloud Peaks, Rasaad's BG1 quest (offered once he has joined in Nashkel)"),
    # --- Siege of Dragonspear (chapter changes: BDINTRO sets 7, BDCUT10 8, BD7100 9, BD3000 10, BD4000 11,
    #     BD4400 12) -------------------------------------------------------------------------------------
    'BD0010': ('SoD:7', "SoD prologue: Korlasz's tomb"),
    'BD0104': ('SoD:7', "SoD prologue: the Ducal Palace"),
    'BD0100': ('SoD:7', "SoD prologue: Baldur's Gate"),
    'BD1000': ('SoD:8', 'Coast Way Crossing, the first camp (BDCUT10 Chptxt8 on leaving the city)'),
    'BD7000': ('SoD:8', 'Coast Way Forest (removed by SoD Remix 210 in the collection)'),
    'BD7100': ('SoD:9', 'Troll Claw Woods: arriving raises the chapter (BD7100.BCS SODTXT9)'),
    'BD2000': ('SoD:9', 'Boareskyr Bridge, the chapter 9 battle'),
    'BD3000': ('SoD:10', 'the coalition camp: arriving raises the chapter (BD3000.BCS SODTXT10)'),
    'BD7200': ('SoD:10', 'Forest of Wyrms, a scouting map from the coalition camp'),
    'BD7300': ('SoD:10', "Dead Man's Pass, a scouting map from the coalition camp"),
    'BD7400': ('SoD:10', 'Bloodbark Grove, a scouting map from the coalition camp'),
    'BD5000': ('SoD:10', 'the Underground River, the way into Dragonspear'),
    'BD5100': ('SoD:10', 'the Underground River caves'),
    'BD5200': ('SoD:10', 'the Underground River caves'),
    'BD4000': ('SoD:11', 'Dragonspear Castle: arriving raises the chapter (BD4000.BCS chptxt11)'),
    'BD4100': ('SoD:11', 'Dragonspear Castle'),
    'BD4300': ('SoD:11', 'Dragonspear Castle'),
    'BD4400': ('SoD:12', 'below Dragonspear: arriving raises the chapter (BD4400.BCS chptxt12)'),
    'BD4500': ('SoD:12', 'below Dragonspear'),
    'BD6000': ('SoD:12', 'Avernus'),
    'BD6100': ('SoD:12', 'Avernus'),
    'BD6200': ('SoD:12', 'the end of SoD'),
    # --- Shadows of Amn (AR0602.BCS sets 13; GAELAN raises 14->15; CUT41C/CUT41D 15->16->17;
    #     AR2500.BCS 17->18; AR2800.BCS 18->19) --------------------------------------------------------
    'AR0602': ('SoA:13', "Irenicus' dungeon (AR0602.BCS sets chapter 13)"),
    'AR0020': ('SoA:14', "Athkatla, City Gates"),
    'AR0300': ('SoA:14', 'Athkatla, Docks'),
    'AR0400': ('SoA:14', 'Athkatla, Slums'),
    'AR0500': ('SoA:14', 'Athkatla, Bridge District'),
    'AR0700': ('SoA:14', "Athkatla, Waukeen's Promenade"),
    'AR0800': ('SoA:14', 'Athkatla, Graveyard'),
    'AR0900': ('SoA:14', 'Athkatla, Temple District'),
    'AR1000': ('SoA:14', 'Athkatla, Government District'),
    'AR1100': ('SoA:14', 'Umar Hills, open in chapter 2'),
    'AR1200': ('SoA:14', 'Windspear Hills, open in chapter 2'),
    'AR1300': ('SoA:14', "de'Arnise Hold, open in chapter 2"),
    'AR1304': ('SoA:14', "de'Arnise Hold, open in chapter 2"),
    'AR1400': ('SoA:14', 'Temple Ruins, open in chapter 2'),
    'AR1404': ('SoA:14', 'Temple Ruins, open in chapter 2'),
    'AR2000': ('SoA:14', 'Trademeet, open in chapter 2'),
    'AR1900': ('SoA:14', 'Druid Grove, open in chapter 2'),
    'AR1700': ('SoA:14', 'Small Teeth Pass, open in chapter 2'),
    'AR1800': ('SoA:14', 'North Forest, open in chapter 2'),
    'AR3000': ('SoA:14', "Watcher's Keep, open in chapter 2 (also on ToB's map)"),
    'OH4000': ('SoA:14', 'Abandoned Amphitheater, an EE NPC quest in Amn'),
    'OH4100': ('SoA:14', 'Heretic Temple, an EE NPC quest in Amn'),
    'OH4200': ('SoA:14', 'Deepstone Clanhold, an EE NPC quest'),
    'OH5100': ('SoA:14', 'Resurrection Gorge, an EE NPC quest in Amn'),
    'OH5300': ('SoA:14', 'Helmite Camp, an EE NPC quest in Amn'),
    'OH6000': ('SoA:14', 'Wild Forest, an EE NPC quest in Amn'),
    'OH6100': ('SoA:14', 'Hidden Refuge, an EE NPC quest in Amn'),
    'OH6200': ('SoA:14', 'Hidden Refuge, an EE NPC quest in Amn'),
    'AR1600': ('SoA:16', 'Brynnlaw, reached by ship in chapter 4 (CUT41C)'),
    'AR1500': ('SoA:16', 'Spellhold asylum, chapter 4'),
    'AR2100': ('SoA:17', 'the Underdark, chapter 5 (CUT41D)'),
    'AR2300': ('SoA:17', 'the Sahuagin city, on the chapter 5 way down'),
    'AR2500': ('SoA:18', 'Underdark exit: arriving raises the chapter (AR2500.BCS)'),
    'AR2600': ('SoA:18', 'Forest of Tethir, chapter 6'),
    'AR2800': ('SoA:19', 'Suldanessellar: arriving raises the chapter (AR2800.BCS)'),
    # --- Throne of Bhaal (AR4000.BCS sets 20, AR5500.BCS 21, CUT248A/FIN248A 22) ---------------------
    'AR4000': ('ToB:20', 'the Sacred Grove, ToB start (AR4000.BCS sets chapter 20)'),
    'AR5000': ('ToB:20', 'Saradush'),
    'AR5200': ('ToB:20', 'Marching Mountains'),
    'AR5202': ('ToB:20', 'Forest of Mir and the temple'),
    'AR5203': ('ToB:20', 'the siege camp'),
    'AR6400': ('ToB:20', 'North Forest (ToB)'),
    'OH6400': ('ToB:20', 'Clearing, an EE NPC quest in ToB'),
    'AR5500': ('ToB:21', 'Amkethran: arriving raises the chapter (AR5500.BCS sets 21)'),
    'AR6300': ('ToB:21', 'the Oasis'),
    'AR6000': ('ToB:21', "Abazigal's lair"),
    'AR6100': ('ToB:21', "Sendai's enclave"),
    'AR6200': ('ToB:22', 'the Throne of Bhaal (CUT248A sets chapter 22)'),
}


# Side areas that are open from their gate stage but where a party usually goes later, because the fights
# there are far above the gate's level (census levels from docs/research/FIGHTS-01-bg1-fight-list.md and the
# SoA quest levels). The ledger keeps both: 'first' (the gate) and 'usual' (this stage); the reference
# party's typical gear counts a source from its usual stage. Interiors follow the area that leads into them.
TYPICAL = {
    'BG1401': ('BG1:2', 'Ankheg nest: ankhegs of level 8 (FIGHTS-01 #45)'),
    'BG5100': ('BG1:2', 'Gnoll Stronghold, a chapter 2 detour (FIGHTS-01 #36)'),
    'BG3600': ('BG1:2', 'Seawatcher: Sil and two sirines, mages 5-6 (FIGHTS-01 #42)'),
    'BG3000': ('BG1:3', 'Spider Wood: Denak and his mages of level 7-9 (FIGHTS-01 #40)'),
    'BG3500': ('BG1:3', "Sharp Teeth: Mutamin's greater basilisks of level 10 (FIGHTS-01 #38)"),
    'BG3700': ('BG1:3', 'Red Canyons: Bassilus, cleric 10 (FIGHTS-01 #37)'),
    'BG3601': ('BG1:3', 'the coastal cave: flesh golems of level 9 (FIGHTS-01 #44)'),
    'BG5201': ('BG1:3', 'Firewine ruins: Lendarn and the ogre mage (FIGHTS-01 #48/#49)'),
    'BG4500': ('BG1:4', 'Firewine Bridge: Kahrk, ogre mage 12 (FIGHTS-01 #41)'),
    'BG3900': ('BG1:4', 'Ulcaster: Icharyd, skeleton warrior 15 (FIGHTS-01 #46/#47)'),
    'BG0500': ('BG1:6', "Durlag's Tower: Demon Knight 18, Ashirukuru, the Aspects (FIGHTS-01 #50-#54)"),
    'BG1000': ('BG1:6', "Ulgoth's Beard and the cult: mages 11-15, Aec'Letec (FIGHTS-01 #55/#56)"),
    'BG1008': ('BG1:6', 'Ice Island: Andris, mage 11 (FIGHTS-01 #60/#61)'),
    'BG2000': ('BG1:6', 'Werewolf Island: Karoug, wolfwere 11 (FIGHTS-01 #57-#59)'),
    'AR1200': ('SoA:15', 'Windspear Hills: Firkraag, a red dragon, usually after chapter 2'),
    'AR3000': ('SoA:18', "Watcher's Keep: its lower levels are ToB-strength; usually chapter 6 or later"),
}


# Rewards a usual party does not get: hidden jokes behind conditions nobody meets by playing the story. The
# reference party's typical gear never counts them; 'best' still does. Read 2026-12-06 from eet-nosr-2.
HIDDEN_REWARDS = {
    item: 'the Amkethran smith hands out joke weapons only after Global("PantArmorDone") (AMSMITH.DLG)'
    for item in ('SECRET01', 'SECRET02', 'SECRET03', 'SECRET04', 'SECRET05')
}


# Areas the ledger cannot reach by travel regions, scripts or dialogs, because a joinable NPC's dialog, a
# cutscene or the global script moves the party there. Matched by the longest prefix; (gate, usual or None,
# reason). Read 2026-12-06 from eet-nosr-2: actors, area scripts and the scripts that name each area.
PREFIX_REGIONS = (
    ('AR15', 'SoA:16', None, 'Spellhold asylum interiors (AR1500 and the maze), chapter 4'),
    ('AR1607', 'SoA:16', None, "Saemon's ship out of Brynnlaw (CUT41Q), chapter 4"),
    ('AR30', 'SoA:14', 'SoA:18', "Watcher's Keep levels, entered from AR3000 by the area's teleport scripts"),
    ('AR29', 'SoA:19', None, 'Hell, the end of SoA'),
    ('AR2208', 'SoA:17', None, "Jarlaxle's Underdark scene (CUT52A), chapter 5"),
    ('AR2601', 'SoA:18', None, 'Forest of Tethir interior, chapter 6'),
    ('AR2700', 'SoA:19', None, 'the Tree of Life approach (CUT70E), chapter 7'),
    ('AR2812', 'SoA:19', None, 'Suldanessellar interior (CUT59A), chapter 7'),
    ('AR0714', 'SoA:14', None, "Waukeen's Promenade interior (CUTD1)"),
    ('AR2018', 'SoA:14', None, 'Trademeet interior'),
    ('AR5009', 'ToB:20', None, 'Saradush interior'),
    ('BD00', 'SoD:7', None, "SoD prologue: Korlasz's tomb and Baldur's Gate"),
    ('BD01', 'SoD:7', None, "SoD prologue: Baldur's Gate interiors"),
    ('BD47', 'SoD:11', None, "Dragonspear Castle's inner keep (BDCUT55A/BDCUT56), chapter 11"),
    ('BD7220', 'SoD:10', None, 'Forest of Wyrms bugbear camp, a scouting map from the coalition camp'),
    ('BG05', 'BG1:1', 'BG1:6', "Durlag's Tower levels reached by its own scripts (DTOWER.BCS)"),
    ('BG1010', 'BG1:1', 'BG1:6', "Ice Island, Dezkiel's second placement"),
    ('BG1801A', 'BG1:4', None, 'Cloakwood Mines, the variant level'),
    ('BG26', 'BG1:6', None, 'Candlekeep in chapter 6: library, catacombs and caves'),
    ('BG4201', 'BG1:1', None, 'Wilderness Lake interior'),
    ('C0SIR1', 'SoA:14', None, 'Sirene NPC: her SoA quest (C0SIRE2J)'),
    ('C0SIR2', 'ToB:20', None, 'Sirene NPC: her ToB scenes (BC0SIR25)'),
    ('C0SIR3', 'ToB:20', None, 'Sirene NPC: her ToB scenes (C0SIRE25)'),
    ('OH4290', 'ToB:20', None, "Rasaad's ToB scene (RASA25)"),
    ('OH51', 'SoA:14', None, 'an EE NPC quest in Amn, reached by the NPC dialogs'),
    ('OH52', 'SoA:14', None, 'an EE NPC quest in Amn, reached by the NPC dialogs'),
    ('OH5400', 'SoA:14', None, "Dorn's quest in Amn (DORNJ)"),
    ('OH5500', 'ToB:20', None, "Dorn's ToB quest (DORN25, BALDUR25)"),
    ('OH60', 'SoA:14', None, "Neera's quest in Amn (OHNCUT1C)"),
    ('OH64', 'SoA:14', 'SoA:15', "Neera's quest: the Red Wizards (OHNCUT13, OHNSZASS)"),
    ('OH65', 'SoA:14', 'SoA:15', "Neera's quest: the Red Wizards' enclave (OHNCUT31)"),
    ('OH70', 'SoA:14', None, "Hexxat's quest: Dragomir's tomb (AR0811)"),
    ('OH71', 'SoA:14', None, "Hexxat's quest"),
    ('OH72', 'SoA:14', None, "Hexxat's quest"),
    ('OH73', 'ToB:20', None, "Hexxat's ToB quest (HEXXA25, OHHCUT25)"),
)

# Areas of the game files that are not part of the EET campaign or hold nothing a party can take: Black Pits
# II (its own campaign, OH8xxx and OH9xxx), the tutorial (TU, and AR0015-AR0018 with the tutorial's TT
# creatures), dreams and cutscene stages (AR0011-AR0014, AR0012/AR0028 Bhaal dream, AR0069-AR0072 movies,
# AR0083-AR0087, BG56xx-BG61xx BG1 dreams, ARO#D* a mod's dreams) and NPC talk stages (AR0041-AR0046).
OUTSIDE_PREFIXES = ('OH8', 'OH9', 'TU', 'AR001', 'AR0028', 'AR004', 'AR0069', 'AR007', 'AR008', 'ARO#D',
                    'BG56', 'BG57', 'BG58', 'BG59', 'BG60', 'BG61')


def outside(area):
    return area.upper().startswith(OUTSIDE_PREFIXES)


def prefix_region(area):
    """The PREFIX_REGIONS row whose prefix matches the area longest, or None."""
    best = None
    for row in PREFIX_REGIONS:
        if area.upper().startswith(row[0]) and (best is None or len(row[0]) > len(best[0])):
            best = row
    return best


def stage(stage_id):
    """The STAGES row of a stage id, or None."""
    for row in STAGES:
        if row[0] == stage_id:
            return row
    return None


def carried_into(stage_id, source_stage):
    """Whether a source of source_stage is still in the party's hands at stage_id. EET takes everything the
    party carries at the SoD -> SoA transition (K#ImportContainer in AR0602, never given back), so SoA and ToB
    stages only count SoA and ToB sources."""
    if source_stage is None or stage(source_stage) is None or stage(stage_id) is None:
        return False
    return stage(stage_id)[1] not in ('SoA', 'ToB') or stage(source_stage)[1] in ('SoA', 'ToB')


def parse_stage(text):
    """A stage id from user text: 'BG1:3', 'sod:9', '3' (BG1 for 0-7, SoD for 8-12, SoA 13-19, ToB 20-22),
    'sod7'. Returns None if nothing matches."""
    value = str(text).strip()
    if not value:
        return None
    lowered = value.lower().replace(' ', '')
    for row in STAGES:
        if row[0].lower() == lowered or row[0].lower().replace(':', '') == lowered:
            return row[0]
    try:
        number = int(lowered)
    except ValueError:
        return None
    for row in STAGES:
        if row[2] == number:
            return row[0]
    return None
