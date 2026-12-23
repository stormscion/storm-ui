local now=0
GetTime=function()return now end
time=function()return 1700000000+math.floor(now)end
date=function(format,value)return os.date(format,value or time())end
function wipe(t)for key in pairs(t)do t[key]=nil end end

local function eq(actual,expected)
 assert(actual==expected,('expected %s, got %s'):format(tostring(expected),tostring(actual)))
end

local E={CombatMeterLoader={historyLimit=8,encounterLimit=12}}
EpochModsStormscion=E
assert(loadfile('epoch-mods-client.lua'))(nil,E)
dofile('epoch-mods-combat-meter-model.lua')
local M=E.CombatMeter
M.LoadHistory(nil)
M.SelectSession('raid:example','The Keep',true,now)
M.roster.player={guid='player',name='Mage',class='MAGE'}
M.roster.priest={guid='priest',name='Priest',class='PRIEST'}
M.pets.pet='player'
local names={player='Mage',priest='Priest',pet='Guardian',boss='The Keeper'}
local function event(at,kind,source,target,...)
 now=at
 M.CombatLog(at,kind,source,names[source],0,target,names[target],0,...)
end

eq(M.GetPullReview(nil),nil)
eq(M.GetPullReview(M.session),nil)
M.StartEncounter(10,1,'The Keeper')
local pull=M.pull
local review=M.GetPullReview(pull,12)
eq(review.active,true)
eq(review.duration,2)
eq(review.name,'The Keeper')
eq(review.instance,'The Keep')
eq(review.result,nil)
eq(review.defensiveCount,0)
eq(review.dispelCount,0)
eq(review.stealCount,0)
eq(review.interruptCount,0)
eq(review.deathCount,0)
eq(review.healing.events,0)

event(11,'SPELL_DAMAGE','boss','player',11,'Flame',4,150,60,4,0,0,20)
event(12,'SPELL_DAMAGE','boss','priest',12,'Slam',1,100,0,1,0,0,0)
event(13,'SPELL_MISSED','boss','player',13,'Bolt',4,'ABSORB',false)
event(14,'SPELL_HEAL','priest','player',2061,'Flash Heal',2,100,25)
event(15,'SPELL_PERIODIC_HEAL','priest','player',139,'Renew',2,20,nil)
event(16,'SPELL_HEAL','priest','player',2061,'Flash Heal',2,100,100)
event(17,'SPELL_CAST_SUCCESS','player','boss',2139,'Counterspell',64)
event(18,'SPELL_INTERRUPT','pet','boss',19647,'Spell Lock',32,133,'Fireball',4)
event(19,'SPELL_CAST_SUCCESS','priest','player',33206,'Pain Suppression',2)
event(19,'SPELL_AURA_APPLIED','priest','player',33206,'Pain Suppression',2,'BUFF')
event(20,'SPELL_DISPEL_FAILED','priest','player',527,'Dispel Magic',2,11,'Flame',4)
event(21,'SPELL_DISPEL','priest','player',527,'Dispel Magic',2,11,'Flame',4,'DEBUFF')
event(22,'SPELL_STOLEN','player','boss',30449,'Spellsteal',64,14,'Ward',64,'BUFF')
event(23,'UNIT_DIED',nil,'player')
event(23.4,'UNIT_DIED',nil,'player')
event(24,'UNIT_DIED',nil,'priest')

review=M.GetPullReview(pull,now)
eq(review.duration,14)
eq(review.incoming.total,190)
eq(review.incoming.absorbed,20)
eq(review.incoming.unknownAbsorbs,1)
eq(review.incoming.peak.name,'Slam')
eq(review.incoming.peak.target,'Priest')
eq(review.incoming.peak.elapsed,2)
eq(review.incoming.peak.total,100)
eq(review.interruptCount,1)
eq(review.interrupt.source,'Mage')
eq(review.interrupt.pet,'Guardian')
eq(review.interrupt.stoppedName,'Fireball')
eq(review.interrupt.elapsed,8)
eq(review.defensiveCount,1)
eq(review.defensive.source,'Priest')
eq(review.defensive.target,'Mage')
eq(review.defensive.elapsed,9)
eq(review.dispelCount,2)
eq(review.stealCount,1)
eq(review.dispel.stolen,true)
eq(review.dispel.removedName,'Ward')
eq(review.dispel.target,'The Keeper')
eq(review.healing.effective,75)
eq(review.healing.overheal,125)
eq(review.healing.unknown,1)
eq(review.healing.events,3)
eq(review.deathCount,2)
eq(review.deaths[1].name,'Priest')
eq(review.deaths[2].name,'Mage')
assert(#review.deaths[2].events>0)

-- Pinned review data and recaps retain their own outcome and duration during the next pull.
M.FinishEncounter(26,2,1)
eq(M.fighting,true)
M.FinishEncounter(26,1,1)
local archive=M.encounters[1]
eq(M.GetPullSnapshot(pull),archive)
M.StartEncounter(30,2,'Next pull')
review=M.GetPullReview(archive,32)
eq(review.active,false)
eq(review.result,'Defeated')
eq(review.duration,16)
eq(review.deathCount,2)
eq(review.deaths[2].name,'Mage')
eq(review.incoming.peak.total,100)
eq(M.GetPullReview(M.pull,32).deathCount,0)
M.FinishEncounter(33,2,0)
eq(M.GetPullReview(M.encounters[1]).result,'Wipe')
M.StartEncounter(40,3,'Abandoned pull')
M.EndPull(75)
eq(M.GetPullReview(M.encounters[1]).result,'Incomplete')
event(80,'SWING_DAMAGE','player','boss',50,0,1,0,0,0)
M.EndPull(83)
eq(M.GetPullReview(M.encounters[1]).result,nil)

M.StartEncounter(100,4,'Long pull')
for i=1,27 do
 local kind=i%2==0 and 'SPELL_DISPEL'or 'SPELL_STOLEN'
 event(100+i,kind,'player','boss',30449,'Spellsteal',64,1000+i,'Aura '..i,64,'BUFF')
 event(100+i,'SPELL_INTERRUPT','player','boss',2139,'Counterspell',64,2000+i,'Cast '..i,4)
 event(100+i,'UNIT_DIED',nil,'priest')
end
review=M.GetPullReview(M.pull,now)
eq(#M.pull.analysis.timeline.dispel,24)
eq(#M.pull.analysis.timeline.interrupt,24)
eq(review.dispelCount,27)
eq(review.stealCount,14)
eq(review.dispel.removedName,'Aura 27')
eq(review.interruptCount,27)
eq(review.interrupt.stoppedName,'Cast 27')
eq(review.deathCount,27)
eq(#review.deaths,8)
eq(review.deaths[1].number,27)
eq(review.deaths[8].number,20)
M.FinishEncounter(128,4,1)
local longPull=M.encounters[1]
local saved=M.history
M.LoadHistory(saved)
review=M.GetPullReview(longPull)
eq(review.dispel.removedName,'Aura 27')
eq(review.interrupt.stoppedName,'Cast 27')
eq(review.deathCount,27)

for i=1,15 do
 M.StartEncounter(150+i*2,i,'Short pull')
 M.FinishEncounter(151+i*2,i,1)
end
eq(#M.encounters,12)

-- Old entries may have recaps or an interrupt total without the later review fields.
local old={encounter=true,name='Older pull',duration=7,interrupts=2,deaths={{name='Priest'}}}
review=M.GetPullReview(old)
eq(review.duration,7)
eq(review.interruptCount,2)
eq(review.interrupt,nil)
eq(review.deathCount,nil)
eq(review.deaths[1].name,'Priest')
eq(review.incoming,nil)
eq(review.defensiveCount,nil)
old.analysis={timeline={dispel={count=0,next=1}}}
review=M.GetPullReview(old)
eq(review.dispelCount,0)
eq(review.stealCount,nil)
eq(review.healing,nil)
print('PASS: pull summaries, observed moments, legacy coverage, archive results and bounded retention')
