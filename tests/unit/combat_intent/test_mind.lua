-- Profiles and wit (combat-intent/mind.lua): 7 archetype groups, non-linear 2e stats, cautious level
-- nuance, proportional difficulty shift, mastermind guard, overrides, and continuous profile scaling.
local mind=require('combat-intent.mind')
local groups=0
local function near(a,b,eps) return math.abs(a-b)<(eps or 1e-9) end

-- 1. Kinds by IDS name: high/elder races keep their tier even when casting; regular casters get
-- 'caster'; mindless constructs/undead and feral animals are separated; skeleton warrior is average;
-- dread wolf (UNDEAD + WOLF) is feral.
assert(mind.group({family='mage',general='ANIMAL'})=='caster' and mind.group({family='priest',race='SKELETON'})=='caster')
assert(mind.group({family='mage',race='LICH'})=='elder' and mind.group({family='priest',race='VAMPIRE'})=='high')
assert(mind.group({family='monster',general='ANIMAL'})=='feral' and mind.group({general='WEAPON'})=='mindless')
assert(mind.group({general='UNDEAD',race='ZOMBIE'})=='mindless' and mind.group({general='HUMANOID',race='GIBBERLING'})=='feral')
assert(mind.group({general='GIANTHUMANOID',race='GOLEM'})=='mindless' and mind.group({general='UNDEAD',class='SKELETON'})=='mindless')
assert(mind.group({general='MONSTER',race='SLIME'})=='mindless' and mind.group({general='MONSTER',class='GOLEM_ICE'})=='mindless')
assert(mind.group({general='UNDEAD',race='SKELETON',class='FIGHTER'})=='mindless')
assert(mind.group({general='UNDEAD',race='SKELETON',class='SKELETON_WARRIOR'})=='average')
assert(mind.group({general='UNDEAD',race='WOLF',class='WOLF_DREAD'})=='feral')
assert(mind.group({family='fighter',general='GIANTHUMANOID',race='OGRE'})=='low' and
    mind.group({family='monster',general='MONSTER',race='TROLL'})=='low' and mind.group({race='GIANT'})=='low')
assert(mind.group({general='MONSTER',race='BEHOLDER'})=='elder' and mind.group({race='MIND_FLAYER'})=='elder' and
    mind.group({race='WILL-O-WISP'})=='high' and mind.group({race='SUCCUBUS'})=='high')
assert(mind.group({family='fighter',general='HUMANOID',race='HUMAN'})=='average' and mind.group({race='ORC'})=='average')
assert(mind.group({race='NEWRACE'})=='average' and mind.group({general='GIANTHUMANOID'})=='average')
assert(mind.group({general=2,race=148,class=134})=='average' and mind.group({})=='average')
groups=groups+1

-- 2. Meant stats, 2e stat curve plateau (8..13), cautious level nuance, and 4 score steps.
assert(not mind.meant(9,9) and not mind.meant(16,9) and not mind.meant(0,12) and not mind.meant(nil,9))
assert(mind.meant(7,7) and mind.meant(9,12) and mind.meant(16,16) and mind.meant(3,9))
assert(mind.statPoints(10)==0 and mind.statPoints(12)==0 and mind.statPoints(13)==0)
assert(mind.statPoints(14)==3 and mind.statPoints(18)==21 and mind.statPoints(19)==29)
assert(mind.levelPoints(2,'average')==-2 and mind.levelPoints(4,'average')==0 and mind.levelPoints(22,'average')==6)
assert(mind.levelPoints(20,'low')==0 and mind.levelPoints(20,'mindless')==0 and mind.levelPoints(20,'feral')==0)
assert(mind.step(24)=='dull' and mind.step(25)=='normal' and mind.step(54)=='normal' and
    mind.step(55)=='clever' and mind.step(84)=='clever' and mind.step(85)=='mastermind')
groups=groups+1

-- 3. Multi-factor Wit across real archetypes:
-- Mindless golems/skeletons are dull & painless; wolves are dull & feral with high survival danger.
local golem=mind.wit({family='monster',general='UNDEAD',class='GOLEM_STONE',level=14,int=9,wis=9,difficulty=5})
assert(golem.step=='dull' and golem.group=='mindless' and golem.painless==true and not golem.feral and near(golem.danger,0.5))
local wolfCore=mind.wit({family='monster',general='ANIMAL',race='WOLF',level=3,int=16,wis=9,difficulty=3})
assert(wolfCore.step=='dull' and wolfCore.group=='feral' and wolfCore.feral==true and not wolfCore.painless and near(wolfCore.danger,1.35))
local wolf=mind.wit({family='monster',general='ANIMAL',race='WOLF',level=3,int=16,wis=9,difficulty=5})
assert(wolf.step=='dull' and wolf.feral==true and wolf.score==wolfCore.score and wolf.int==wolfCore.int and near(wolf.danger,1.35))

-- Lazy-stat humanoids (Bandit 12/12 Lv2, Hobgoblin 9/9 Lv1) stay normal even on Insane!
local banditCore=mind.wit({family='fighter',race='HUMAN',level=2,int=12,wis=12,difficulty=3})
local banditIns=mind.wit({family='fighter',race='HUMAN',level=2,int=12,wis=12,difficulty=5})
assert(banditCore.step=='normal' and banditIns.step=='normal' and banditIns.score<55)
assert(mind.wit({family='fighter',race='HUMAN',level=1,int=9,wis=9,difficulty=5}).step=='normal')

-- Brutes: ogre (16/9 template) is normal on Core/Insane, dull below Normal; ettin (7/7) is dull on Easy, normal on Core+.
assert(mind.wit({family='fighter',race='OGRE',int=16,wis=9,difficulty=3}).step=='normal')
assert(mind.wit({family='fighter',race='OGRE',int=16,wis=9,difficulty=5}).step=='normal')
assert(mind.wit({family='fighter',race='OGRE',int=16,wis=9,difficulty=1}).step=='dull')
assert(mind.wit({family='fighter',race='ETTIN',int=5,wis=7,difficulty=3}).step=='dull')
assert(mind.wit({family='fighter',race='ETTIN',int=5,wis=7,difficulty=5}).step=='dull')

-- Mid-to-late BG1 pros: Slythe (Lv9, 15/10) is normal on Core, clever on Insane, never mastermind.
local slytheCore=mind.wit({family='fighter',race='HUMAN',level=9,int=15,wis=10,difficulty=3})
local slytheIns=mind.wit({family='fighter',race='HUMAN',level=9,int=15,wis=10,difficulty=5})
assert(slytheCore.step=='normal' and slytheIns.step=='clever' and slytheIns.score<85)

-- Mid-level INT 18 casters (Sakul Lv7 18/16, Cythandria Lv11 18/16) stay capped at clever on Insane (raw < 76).
local sakulIns=mind.wit({family='mage',race='HUMAN',level=7,int=18,wis=16,difficulty=5})
local cythIns=mind.wit({family='mage',race='HALF_ELF',level=11,int=18,wis=16,difficulty=5})
assert(sakulIns.step=='clever' and cythIns.step=='clever' and cythIns.raw<76)

-- Elder apex minds & legendary mages reach mastermind: Mind Flayer, Beholder (Insane), Firkraag (lazy WIS 3 guarded),
-- and Irenicus (Lv30, 18/18 -> raw >= 76, mastermind on Insane).
assert(mind.wit({family='monster',race='MIND_FLAYER',level=12,int=18,wis=9,difficulty=3}).step=='mastermind')
assert(mind.wit({family='monster',race='BEHOLDER',level=9,int=16,wis=9,difficulty=3}).step=='clever')
assert(mind.wit({family='monster',race='BEHOLDER',level=9,int=16,wis=9,difficulty=5}).step=='mastermind')
local firk=mind.wit({family='monster',race='DRAGON',level=23,int=17,wis=3,difficulty=3})
assert(firk.step=='mastermind' and near(firk.danger,1))
local irenicus=mind.wit({family='mage',race='ELF',level=30,int=18,wis=18,difficulty=5})
assert(irenicus.step=='mastermind' and irenicus.score>=90)
assert(mind.wit(nil).step=='normal' and mind.wit('x').from=='kind')
groups=groups+1

-- 4. Overrides & modifiers: lab step overrides shift with difficulty, whereas encounter wit/witBonus/witFrom
-- lock or shift scores explicitly (e.g. Sarevok tactical mastermind on Hard+/Insane).
local overrides={DUMWAR={step='clever',wis=8},CAREFUL={wis=18},ODD={step='genius'}}
local w=mind.wit({resref='dumwar',general=1,int=5,wis=6,difficulty=3},overrides)
assert(w.step=='clever' and w.from=='override' and near(w.danger,0.9))
assert(mind.wit({resref='DUMWAR',general=1,int=5,wis=6,difficulty=1},overrides).step=='normal')
w=mind.wit({resref='CAREFUL',general=1,int=7,wis=7,difficulty=3},overrides)
assert(w.step=='normal' and w.from=='stats' and near(w.danger,1.4))
assert(mind.wit({resref='ODD',general=1,int=4,wis=7},overrides).step=='dull')
-- Inline order overrides: hard lock (witOverride) and score modifier (witBonus) with witFrom gate.
local sarevCore=mind.wit({resref='SAREVO',family='fighter',race='HUMAN',level=15,int=14,wis=12,difficulty=3,
    witBonus=32})
local sarevIns=mind.wit({resref='SAREVO',family='fighter',race='HUMAN',level=15,int=14,wis=12,difficulty=5,
    witBonus=32})
assert(sarevCore.step=='clever' and sarevCore.from=='override' and sarevIns.step=='mastermind')
assert(mind.wit({resref='SAREVO',family='fighter',level=15,int=14,wis=12,difficulty=3,
    witOverride='mastermind',witFrom=5}).step=='normal')
assert(mind.wit({resref='SAREVO',family='fighter',level=15,int=14,wis=12,difficulty=5,
    witOverride='mastermind',witFrom=5}).step=='mastermind')
groups=groups+1

-- 5. The profile a wit makes, and profile checks for the new knobs (4 steps, painless, witScore).
local base=mind.new()
assert(base.wit=='clever' and base.danger==1 and base.clouds=='learned' and base.painless==false)
assert(mind.withWit(base,{step='mastermind',danger=1.2}).clouds=='learned')
local normal=mind.withWit(base,{step='normal',danger=0.8})
assert(normal.wit=='normal' and normal.clouds=='best' and base.clouds=='learned')
assert(mind.withWit(base,{step='dull',danger=1,painless=true}).painless==true)
assert(mind.withWit(base,{step='dull',danger=1}).clouds=='once')
assert(mind.withWit(mind.new({clouds='once'}),{step='normal',danger=1}).clouds=='once')
normal.allySpells.X=true
assert(base.allySpells.X==nil)
local bad,why=mind.new({wit='genius'});assert(bad==nil and why=='wit')
bad,why=mind.new({danger=0});assert(bad==nil and why=='danger')
bad,why=mind.new({witScore=150});assert(bad==nil and why=='witScore')
assert(mind.new({wit='mastermind',danger=0.6}).wit=='mastermind')
groups=groups+1

-- 6. A group's top bounds only what the difficulty adds: a step the creature's own INT or an override
-- gives stays.
assert(mind.wit({general='ANIMAL',race='BEETLE',int=3,wis=3,difficulty=5}).step=='dull')
assert(mind.wit({general='ANIMAL',race='DOG',int=4,wis=4,difficulty=5}).step=='dull')
w=mind.wit({family='monster',race='TROLL',int=10,wis=14,difficulty=5})
assert(w.step=='normal' and w.from=='stats')
assert(mind.wit({family='monster',race='TROLL',int=10,wis=14,difficulty=3}).step=='normal')
w=mind.wit({family='monster',race='ELEMENTAL',int=17,wis=16,difficulty=3})
assert(w.step=='clever' and w.group=='low' and w.from=='stats')
assert(mind.wit({family='monster',race='ELEMENTAL',int=17,wis=16,difficulty=5}).step=='clever')
assert(mind.wit({family='monster',race='ELEMENTAL',int=17,wis=16,difficulty=1}).step=='normal')
assert(mind.wit({general='ANIMAL',race='CAT',int=8,wis=8,difficulty=5}).step=='normal')
local ogres={BOSS={step='clever'},BRUTE={step='normal'}}
assert(mind.wit({resref='BOSS',race='OGRE',int=16,wis=9,difficulty=3},ogres).step=='clever')
assert(mind.wit({resref='BRUTE',race='OGRE',int=16,wis=9,difficulty=5},ogres).step=='normal')
assert(mind.wit({race='DRAGON',int=12,wis=12,difficulty=5}).step=='mastermind')
assert(mind.statPoints(13)==0 and mind.statPoints(14)==3)
assert(mind.wit({race='OGRE',level=20,int=10,wis=10,difficulty=3}).raw==32)
groups=groups+1

-- 7. Continuous tactics, best, coordination and killBonus curves by Wit score & mindless/feral traits.
assert(base.tactics==1 and base.interrupt==0.1)
local pWolf=mind.withWit(base,wolf)
local pGolem=mind.withWit(base,golem)
local pBandit=mind.withWit(base,banditIns)
local pSlythe=mind.withWit(base,slytheIns)
local pIren=mind.withWit(base,irenicus)
assert(pGolem.tactics==0 and pGolem.painless==true and pGolem.coordination<pWolf.coordination and pGolem.killBonus<pWolf.killBonus)
assert(pWolf.tactics==0 and pWolf.killBonus>base.killBonus and near(pWolf.coordination,0.65))
assert(pBandit.tactics>0.40 and pBandit.tactics<0.58 and pBandit.best>0.55 and pBandit.best<0.70)
assert(pSlythe.tactics>pBandit.tactics and pSlythe.tactics<0.75 and pSlythe.best>pBandit.best)
assert(pIren.tactics>0.90 and pIren.best>0.90 and pIren.coordination>0.95)
-- Fallback step-only calls keep clean monotonic defaults and respect base.tactics / base.best=1.
assert(mind.withWit(base,{step='mastermind',danger=1}).tactics==0.95)
assert(mind.withWit(base,{step='clever',danger=1}).tactics==0.75)
assert(mind.withWit(base,{step='normal',danger=1}).tactics==0.45)
assert(mind.withWit(base,{step='dull',danger=1}).tactics==0)
assert(mind.withWit(mind.new({tactics=0.5}),{step='normal',danger=1}).tactics==0.225)
bad,why=mind.new({tactics=2});assert(bad==nil and why=='tactics')
bad,why=mind.new({interrupt=-1});assert(bad==nil and why=='interrupt')
groups=groups+1

-- 8. Step-only best-option fallback & STRAY checks.
assert(near(mind.withWit(base,{step='mastermind',danger=1}).best,0.92))
assert(near(mind.withWit(base,{step='clever',danger=1}).best,0.8) and near(mind.withWit(base,{step='normal',danger=1}).best,0.6))
assert(near(mind.withWit(base,{step='dull',danger=1}).best,0.4) and base.best==0.6)
for _,step in ipairs({'mastermind','clever','normal','dull'}) do
    assert(mind.withWit(mind.new({best=1}),{step=step,danger=1}).best==1)
end
assert(near(mind.withWit(mind.new({best=0}),{step='clever',danger=1}).best,0.5))
assert(mind.withWit(mind.new({best=0}),{step='dull',danger=1}).best==0)
assert(near(mind.withWit(mind.new({best=0.9}),{step='dull',danger=1}).best,0.85))
assert(near(mind.withWit(base,{step='genius',danger=1}).best,0.6))
local stray=mind.STRAY.clever;mind.STRAY.clever=0
assert(mind.withWit(base,{step='clever',danger=1}).best==1)
mind.STRAY.clever=stray
groups=groups+1

return groups
