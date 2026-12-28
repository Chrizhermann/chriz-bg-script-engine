-- The designed encounters (docs/research/BOSS-01-bg1-early-encounters.md, designed one by one with
-- Christopher in story order, SCS as the blueprint, credit DavidW): what the fight's designer tells
-- each creature, by its creature file. The runtime passes the orders to the engine's choice
-- (combat-intent/orders.lua); worth decides whatever they leave open. Plain values; nothing here
-- touches the engine.
local M={}

-- A light preference for the protagonist (Christopher, 2026-11-03, for Tarnesh: a small, light
-- preference, not "always"): an attack on the protagonist counts this much more.
M.LIGHT=0.25

local dukes={target={'BELT','LIIA'},bonus=M.LIGHT}
local harmony={{cast='SPPR406',spend='SPPR406',from=4},{cast='SPPR108',spend='SPPR108',from=4},
    {cast='SPPR601',spend='SPPR601',from=5}}
local rage={'C0BER#00','SPCL321'}

-- Orders by creature file, the resref in capitals.
M.ORDERS={
    -- Tarnesh, Friendly Arm Inn: hired to kill the protagonist (2026-11-03).
    TARNES={target='protagonist',bonus=M.LIGHT},
    -- Karlat, Red Sheaf, Beregost: carries the bounty notice on the protagonist (2026-11-04). A bounty
    -- hunter who finds his mark drinks his battle potion in sight of the party, then speaks at once
    -- ("solange er versucht sofort mit der Gruppe zu sprechen, ja"); from Hard, as every encounter's hard
    -- parts; below it he drinks in the fight as SCS's Karlat does. His talk is his own copy of the game's
    -- INITDLG (bgse/encounters.tpa).
    KARLAT={target='protagonist',bonus=M.LIGHT,talkPrep={'buff-potion'},talkFrom=4},
    -- Neira, Nashkel Inn: carries the later bounty notice on the protagonist (2026-11-04). From Hard
    -- she prepares in sight before she speaks: her own Aid and Protection From Good, cast at once and
    -- spent (SCS's own preparation adds Armor of Faith and her hammer). After the talk she opens like a
    -- priestess of Mask: a Potion of Invisibility, a moment's watch from invisibility, then Doom or Hold
    -- Person, and Hold Person after Doom; worth decides each step ("das muss alles nicht komplett starr
    -- sein"). Her book, WIS 15 and the potion come from the installer (bgse/encounters.tpa).
    NEIRA={target='protagonist',bonus=M.LIGHT,
        talkPrep={{cast='SPPR201',spend='SPPR201'},{cast='SPPR117',spend='SPPR117'}},talkFrom=4,
        opener={'POTN10',{watch=4},{'SPPR113','SPPR208'},'SPPR208'},openerFrom=4},
    -- Greywolf, Prism's quest (2026-11-04): his archer Kestrel comes in with him, very weak on Core and
    -- below (a young apprentice), clearly stronger above (a seasoned partner); both creature files come from
    -- the installer (bgse/encounters.tpa). Greywolf himself stays as SCS has him.
    GREYWO={companion={weak='BGSEKES1',strong='BGSEKES2',strongFrom=4}},
    -- Mulahey, Nashkel Mines (BOSS-02, 2026-11-12): WIS 17 and Prayer in his 3rd-level book come from the
    -- installer, together with the staggered second reinforcement wave from the northern passage on Hard+.
    -- From Hard he opens with Prayer on himself and his guards/skeletons, or enemy-only Silence by worth.
    MULAHE={opener={{'SPPR316','SPPR211'}},openerFrom=4},
    -- Lamalha's assassin party, Valley of the Tombs exit (BOSS-02, 2026-11-12): bounty hunters sent after
    -- the protagonist. From Hard, Zeela's Animate Dead skeletons stand beside her right as the fight starts
    -- and her AoE Bless catches the skeletons too; Lamalha prepares before speaking (BGSELAMA) and opens
    -- with Silence or Hold Person. Telka stays out of stealth as the dedicated elemental-arrow sniper, while
    -- Maneira handles stealth pressure and Darts of Wounding.
    LAMALH={target='protagonist',bonus=M.LIGHT,opener={{'SPPR211','SPPR208'}},openerFrom=4},
    ZEELA={target='protagonist',bonus=M.LIGHT,
        prebuff={{cast='SPPR301',spend='SPPR301'},{cast='SPPR101',spend='SPPR101'}},prebuffFrom=4},
    TELKA={target='protagonist',bonus=M.LIGHT,hide=false},
    MANEIR={target='protagonist',bonus=M.LIGHT,hide=true},
    -- Molkar's bounty-hunter party (BOSS-02, 2026-11-12): kept close to SCS; Molkar's talk waits while the
    -- group prepares (BGSEMOLK), Drakar gets a slotted Potion of Heroism in the installer and opens from
    -- Hard with Hold Person for the three melee fighters or Draw Upon Holy Might.
    MOLKAR={target='protagonist',bonus=M.LIGHT},
    DRAKAR={target='protagonist',bonus=M.LIGHT,opener={{'SPPR208','SPPR214'}},openerFrom=4},
    HALACA={target='protagonist',bonus=M.LIGHT},
    MORVIN={target='protagonist',bonus=M.LIGHT},
    -- Bandit Camp & Tazok's tent (BOSS-02, 2026-11-12): inside the infiltrated tent (BG1901/AR1901) nobody
    -- expects an attack, so Venkt holds back SCS's short combat prebuffs and wears only his long Armor
    -- (SPWI102); when the outdoor camp alarm brings him out into BG1900 two rounds in, he steps out fully
    -- prepared. From Hard he opens with Remove Magic or Monster Summoning I; Britik guards the tent post.
    TAUGOS={leader=true,opener={'POTN28'},openerFrom=4},
    ARDENO={deputy=true},
    VENKT={noPrepIn={'BG1901','AR1901'},prebuff={{cast='SPWI102',spend='SPWI102'}},prebuffFrom=2,
        opener={{'SPWI302','SPWI309'}},openerFrom=4},
    BRITIK={guard=true},
    -- Centeol holds her nest. Her spiders can fight inside her Web.
    CENTEO={guard=true,ruthless=true,
        talkPrep={{cast='SPWI408',spend='SPWI408'},{cast='SPWI212',spend='SPWI212'}},talkFrom=4,
        opener={{'SPWI412','SPWI215','SPWI312'},'SPWI215'},openerFrom=4},
    -- Drasus, Genthore, Kysus & Rezdan, Cloakwood Mine entrance (BOSS-02, 2026-11-12): full Iron Throne
    -- guard prebuffs stay. From Hard, Drasus drinks his battle potion before speaking (BGSEDRAS), Genthore
    -- drinks his Oil of Speed on round 1, Rezdan opens with Chaos or Glitterdust, and Kysus opens with
    -- Remove Magic, Slow or Monster Summoning III (never gambling round 1 on the 3-round Lesser Elemental
    -- contest) followed by his twin Acid Arrow Minor Sequencer.
    DRASUS={talkPrep={'buff-potion'},talkFrom=4},
    GENTHO={opener={'POTN14'},openerFrom=4},
    REZDAN={opener={{'SPWI508','SPWI224'}},openerFrom=4},
    KYSUS={opener={{'SPWI302','SPWI312','SPWI504'},'DW#MS0'},openerFrom=4},
    -- Hareishan leads the mine guards and prepares Chromatic Orb and Blindness together.
    HAREIS={leader=true,opener={{'SPWI508','SPWI411','SPWI302'}},openerFrom=4,
        sequencers={minor={'SPWI118','SPWI106'}}},
    -- Natasha, Cloakwood Mines L3 (BOSS-03, 2026-11-13): ruthless Invoker who fires AoE spells even when
    -- prison guards stand in the blast, backed by a twin Snilloc's Snowball Swarm Minor Sequencer.
    NATASH={ruthless=true,sequencers={minor={'SPWI204','SPWI204'}}},
    -- Oni / Ogre Mage, Cloakwood Mines L3 (BOSS-03, 2026-11-13): opens instantly hasted on every difficulty.
    OGREMA03={talkPrep={{cast='SPWI305',spend='SPWI305'}},talkFrom=1,
        prebuff={{cast='SPWI305',spend='SPWI305'}},prebuffFrom=1},
    -- Davaeorn, Cloakwood Mines L4 (BOSS-03, 2026-11-13): from Hard, enters combat with his Lesser Fire
    -- Elemental already bound (BGSE516P, no 3-round self-paralysis; prebuff only so WIZELSUM sees ENEMY).
    DAVAEO={prebuff={{cast='BGSE516P',spend='SPWI516'}},prebuffFrom=4},
    -- Iron Throne top floor, Baldur's Gate (BOSS-03, 2026-11-13): from Core, Alai hastes the team and Diyab
    -- lays down Protection from Evil 10' Radius and Defensive Harmony.
    ZHALIM={leader=true,talkPrep={'buff-potion'},talkFrom=4},
    NAAMAN={deputy=true,opener={{'SPWI302','SPWI312'}},openerFrom=4},
    ALAI={talkPrep={{cast='SPWI305',spend='SPWI305'}},talkFrom=3,
        prebuff={{cast='SPWI305',spend='SPWI305'}},prebuffFrom=3},
    DIYAB={talkPrep={{cast='SPPR408',spend='SPPR408'},{cast='SPPR406',spend='SPPR406'}},talkFrom=3,
        prebuff={{cast='SPPR408',spend='SPPR408'},{cast='SPPR406',spend='SPPR406'}},prebuffFrom=3},
    -- Candlekeep on the return journey. The ordinary Ogre Mages elsewhere keep their own orders.
    BGSEONI1={leader=true,target='protagonist',bonus=M.LIGHT,
        prebuff={{cast='SPWI305',spend='SPWI305'},{cast='SPWI212',spend='SPWI212'}},prebuffFrom=3,
        opener={{'SPWI312','SPWI211'}},openerFrom=4},
    BGSEONI4={deputy=true,opener={{'SPWI312','SPWI224','SPWI327','SPWI308'}},openerFrom=4},
    BGSEONI5={hide=true,target='protagonist',bonus=M.LIGHT},
    -- Only the three combat forms after Replace Self.
    BGSEDPE1={leader=true,opener={{'SPWI305','SPWI401','SPWI312'}},openerFrom=4},
    BGSEDPG1={deputy=true,opener={{'SPWI303','SPWI308'}},openerFrom=4},
    BGSEDPT1={opener={{'SPPR503','SPPR211','SPPR208'}},openerFrom=4},
    -- Escape caves. Prat spends a real combat round hasting the archers.
    PRAT={leader=true,prepSkip={'SPWI305'},opener={'SPWI305',{'SPWI401','SPWI224'}},openerFrom=4,
        scrolls=true,scrollsFrom=4},
    SAKUL={deputy=true,opener={{'SPWI312','SPWI431'}},openerFrom=4,scrolls=true,scrollsFrom=4},
    TAM={stacks={AROW07={0,0,0,1,2}}},
    -- Cythandria can cast through her own stone golems.
    CYTHAN={ruthless=true,caution=1.8,sequencers={minor={'SPWI215','SPWI215'}},
        talkPrep={{cast='SPWI408',spend='SPWI408'},{cast='SPWI114',spend='SPWI114'},
            {cast='SPWI212',spend='SPWI212'},{cast='SPWI311',spend='SPWI311'},
            {cast='SPWI406',spend='SPWI406'}},talkFrom=4,
        opener={{'SPWI421','SPWI504','SPWI423','SPWI213'}},openerFrom=4},
    -- Undercellar. Hunt together without calling the bystanders into the fight.
    SLYTHE={wit='clever',guard=false,call='silent',hide=true,talkPrep={'buff-potion'},talkFrom=4,
        opener={{'POTN34','C0AS#P1','SPCL423'},{'C0AS#P1','SPCL423'}},openerFrom=4},
    KRYSTI={wit='clever',guard=false,call='silent',allySpells={'SPWI613'},
        contingency={spell='SPWI611',condition='emergency'},
        sequencers={minor={'SPWI215','SPWI224'},sequencer={'SPWI312','SPWI224','SPWI412'}},sequencerFrom=4,
        opener={{'SPWI613','SPWI609'}},openerFrom=3},
    BGSESTLK={guard=false,call='silent'},
    -- Coronation. Only the three swordsmen hunt the dukes. Anyone in the way is fair game.
    ['DW#HDP7']=dukes,['DW#HDP71']=dukes,['DW#HDP72']=dukes,
    GDOPP7=dukes,GDOPP71=dukes,GDOPP72=dukes,
    -- Undercity. Shaldrissa spends a live round on Haste, even on Insane. Her optional
    -- counter takes a round of its own. Summon the servant on contact, on Wudei's combat side.
    RAHVIN={leader=true,stacks={AROW07={0,0,1,1,2}}},
    CARSTO={stacks={AROW06={0,0,0,2,2}}},
    SHALDR={deputy=true,prepSkip={'SPWI305'},
        contingency={spell='SPWI408',condition='ward-broken'},contingencyFrom=4,
        sequencers={minor={'SPWI224','SPWI211'}},
        opener={{reveal='SPWI609',dispel='SPWI302',from=4},'SPWI305','BGSE#MS'}},
    WUDEI={deputy=true,prepSkip={'SPPR406','SPPR108','SPPR601'},prebuff=harmony,prebuffFrom=4},
    HASEO={opener={'POTN09','SPCL144'},openerFrom=4,meleeAbility='SPCL144'},
    -- Temple of Bhaal. The belt and quivers are real inventory, scaled once per sprite.
    SAREVO={leader=true,wit='mastermind',witFrom=5,priorWit='clever',battleBelt=true,
        opener={'POTN14'},openerFrom=3,
        stacks={POTN14={0,0,2,3,5},POTN41={0,0,1,1,2},POTN45={0,0,1,1,1},
            POTN34={0,0,1,1,1},POTN35={0,0,0,1,1},POTN52={2,2,3,4,5}}},
    GALDOR={deputy=true,contingency=false,sequencers={minor={'SPWI212','SPWI201'}},
        opener={{'SPWI305','SPWI302','SPWI508'}},openerFrom=3,
        stacks={AROW07={0,0,1,2,2},POTN11={0,0,0,1,1},POTN34={0,0,0,1,1}}},
    SEMAJ={deputy=true,contingency={spell='SPWI408',condition='hp50',insaneCondition='ward-broken'},
        contingencyFrom=4,sequencers={minor={'SPWI215','SPWI224'}},scrolls=true,scrollsFrom=4,
        opener={'BGSE#MS',{'SPWI624','SPWI504','SPWI423'}},openerFrom=4,
        stacks={POTN11={0,0,0,1,1},SCRL2G={0,0,0,1,1},SCRL5I={0,0,0,0,1}}},
    TAZOK2={opener={'POTN14',rage},openerFrom=4,meleeAbility=rage,stacks={POTN14={0,0,1,2,2}}},
    ['DW#DIARM']={stacks={AROW07={0,0,1,2,2},POTN14={0,0,1,2,2},POTN11={0,0,0,1,1}}},
    -- Wilderness. Let the dialogue end the delusion and the jar script
    -- handle Kahrk's first hostile round. Neither gets automatic wards.
    BASSIL={prep=false},
    MUTAMI={prebuff={{cast='SPWI311',spend='SPWI311'},{cast='SPWI212',spend='SPWI212'},
        {cast='SPWI317',spend='SPWI317'}},prebuffFrom=4,prepSkip={'SPWI311'}},
    BAERIN={stacks={AROW11={0,0,0,30,30}}},
    DENAK={leader=true},
    KAHRK={prep=false},
    SIL={leader=true},
    -- Ulcaster and Firewine (BOSS-07).
    BGSEULCF={prep=false},
    OGREMA02={leader=true},
    SIRINE={},
}

-- Boss arena exit region names keyed by area resref (BG1-in-EET BG*, SoD BD*, BG2/ToB AR*,
-- plus non-colliding standalone BG:EE aliases). String entries match travel triggers
-- (type 2); {name=..., type=1} entries match explicit script portals (e.g. Watcher's Keep / Odamaron).
M.ARENA_LOCKS={
    -- BG1 (EET BG* + non-colliding standalone BG:EE aliases)
    BG5405={'Door5404'},
    AR5405={'Door5404'},
    BG1901={'DOOR1900'},
    BG2101={'Door2100'},
    AR2101={'Door2100','EXIT2100'},
    BG1803={'Door1802','Door1801'},
    AR1803={'Door1802','Door1801'},
    BG0615={'Door0614','Door0621'},
    AR0615={'Door0614','Door0621'},
    BG2626={'Door2605a','Door2606a','Door2602a','Door2616a','Door2607a','Door2608a'},
    AR2626={'Door2605a','Door2606a','Door2602a','Door2616a','Door2607a','Door2608a'},
    BG0112={'DOOR0225','Door0114','Door0226','Door0224'},
    AR0112={'DOOR0225','Door0114','Door0226','Door0224'},
    BG1009={'DOOR1008','DOOR1010'},
    BG1010={'DOOR1008','DOOR1009'},
    BG1504={'DOOR1503'},
    BG0506={'DOOR0514'},
    BG0516={'DOOR0514'},
    BG1002={'DOOR1003'},
    BG0125={'DOOR0123'},
    AR0125={'DOOR0123'},
    BG0108={'DOOR0200','DOOR0109A','DOOR0109B','DOOR0111'},
    -- Siege of Dragonspear (excludes mass battles BD2000/BD3000/BD4000/BD4300)
    BD1200={'TRANBD1100'},
    BD7110={'TRANBD7100'},
    BD7210={'TRAN_BD7200','TRANBD7220'},
    BD7230={'TRANBD7220'},
    BD5110={'TRANBD5100'},
    BD5300={'TRANBD5100'},
    -- BG2 SoA (Liches & major boss arenas)
    AR0082={'TRAN0021'},
    AR0331={'TRAN0330'},
    AR0528={'TRAN0527'},
    AR0206={'TRAN0201A','TRAN0201B'},
    AR2207={'TRAN2200'},
    AR0205={'TRAN0201','TRAN0202'},
    AR0410={'TRAN0412B','TRAN0419','TRAN0420'},
    AR0414={'EXIT0414'},
    AR0705={'TRAN0701','TRAN0500'},
    AR0804={'TRAN0801','TRAN0808'},
    AR0808={'TRAN0800','TRAN0802','TRAN0804','TRAN0809'},
    AR0809={'TRAN0808'},
    AR0907={'TRAN0906A','TRAN0906B'},
    AR1203={'TRAN1202'},
    AR1301={'TRAN1303'},
    AR1402={'TRAN1400','TRAN1401','TRAN1404'},
    AR1512={'DOOR1513','DOOR1513A','DOOR1514'},
    AR2400={'TRAN2100'},
    AR2806={'TRAN2805'},
    AR2807={'TRAN2800'},
    AR2808={'TRAN2800'},
    AR2901={'TRAN2900'},
    AR2902={'TRAN2900'},
    AR2903={'TRAN2900'},
    AR2904={'TRAN2900'},
    AR2905={'TRAN2900'},
    -- ToB & Watcher's Keep (includes type-1 script portals)
    AR3027={'TRAN3022'},
    AR3024={'TRAN3019'},
    AR3021={'TRAN3017'},
    AR3015={{name='TRAN3014',type=1},{name='TRAN3016',type=1}},
    AR3020={{name='TRAN3000',type=1},{name='TRAN3019',type=1}},
    AR5002={'TRAN5000','TRAN5001'},
    AR5006={'TRAN5000','TRAN5007'},
    AR5007={'TRAN5001','TRAN5006','TRAN5013'},
    AR5204={'TRAN5201'},
    AR6003={'TRAN6001'},
    AR6004={'TRAN6001','TRAN6005'},
    AR6005={'TRAN6004'},
    AR6012={'TRAN6001'},
    AR6105={'TRAN6104','TRAN6106'},
    AR6108={'TRAN6100','TRAN6107'},
    AR6110={{name='TRAN6104',type=1}},
}

local function copy(v)
    if type(v)~='table' then return v end
    local c={}
    for k,x in pairs(v) do c[k]=copy(x) end
    return c
end
-- A copy of the orders, so that whoever takes them cannot change this book.
function M.orders() return copy(M.ORDERS) end
-- A copy of the boss arena exit lock table.
function M.arenaLocks() return copy(M.ARENA_LOCKS) end
return M
