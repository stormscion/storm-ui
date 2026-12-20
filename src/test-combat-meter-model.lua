local now=0
GetTime=function()return now end
time=function()return 1700000000+math.floor(now)end
date=function(format,value)return os.date(format,value or time())end
function wipe(t)for key in pairs(t)do t[key]=nil end end
bit={band=function(flags,mask)
 local result,place=0,1
 while flags>0 and mask>0 do
  if flags%2==1 and mask%2==1 then result=result+place end
  flags,mask,place=math.floor(flags/2),math.floor(mask/2),place*2
 end
 return result
end}
EpochModsStormscion={CombatMeterLoader={historyLimit=8,encounterLimit=12}}
local E=EpochModsStormscion

local function setup(saved)
 dofile('epoch-mods-combat-meter-model.lua')
 local meter=E.CombatMeter
 meter.LoadHistory(saved)
 meter.SelectSession('raid:a','Citadel',true,now)
 for guid,name in pairs({p='Player',q='Friend'})do meter.roster[guid]={guid=guid,name=name,class='MAGE'}end
 meter.pets.pet='p'
 return meter
end
local function eq(actual,expected)
 assert(actual==expected,('expected %s, got %s'):format(tostring(expected),tostring(actual)))
end
local function count(t)
 local n=0
 for _ in pairs(t)do n=n+1 end
 return n
end
local names={p='Player',q='Friend',boss='Boss',pet='Pet',guardian='Guardian',npc='Stranger'}
local function event(m,t,kind,source,dest,sourceFlags,destFlags,...)
 now=t
 m.CombatLog(12345,kind,source,names[source],sourceFlags or 0,dest,names[dest],destFlags or 0,...)
end
local function kick(m,t,source,target,spell,cast)
 event(m,t,'SPELL_INTERRUPT',source,target,nil,nil,spell or 1766,'Kick',1,cast or 133,'Fireball',4)
end
local function swing(m,t,source,target,amount,extra)
 event(m,t,'SWING_DAMAGE',source,target,nil,nil,amount,extra,1,0,0,0)
end

local old={name='Prior run',date='2026-01-01 00:00',damage=100,healing=5,duration=15,
 actors={p={guid='p',name='Old Player',damage=100,healing=5,damageSpells={[0]={id=0,total=100}}}}}
local m=setup({old})
event(m,1,'SPELL_SUMMON','p','guardian',16,8192,1,'Summon',1)
event(m,2,'SPELL_INTERRUPT','p','npc',16,16,1766,'Kick',1,133,'Fireball',4)
kick(m,3,'p','q')
kick(m,4,'boss','p')
kick(m,5,'npc','boss')
event(m,5,'SPELL_INTERRUPT','p','boss',16,0,nil)
eq(m.pull,nil)
kick(m,6,'p','boss')
local actor=m.pull.actors.p
eq(m.fighting,true)
kick(m,7,'guardian','boss')
kick(m,8,'pet','boss',1766,134)
eq(m.pull.interrupts,3)
eq(actor.interrupts,3)
eq(actor.petInterrupts,2)
local ranks=m.RankSpells(actor,'interrupts',{},true)
eq(#ranks,2)
eq(ranks[1].stoppedID,133)
eq(ranks[1].total,2)
eq(ranks[2].stoppedID,134)
eq(ranks[2].total,1)
event(m,8.5,'SPELL_CAST_SUCCESS','p','boss',nil,nil,1766,'Kick',1)
eq(m.pull.interrupts,3)
event(m,9,'SWING_DAMAGE','pet','boss',nil,nil,42,2,1,0,0,0,true)
event(m,10,'SPELL_HEAL','q','p',nil,nil,2061,'Heal',2,30,10,0,true)
eq(actor.damage,40)
eq(actor.overkill,2)
eq(actor.peakDamage.total,42)
eq(actor.peakDamage.critical,true)
eq(actor.petDamage,40)
eq(m.pull.actors.q.healing,20)
eq(m.pull.actors.q.overheal,10)
eq(m.GetTotal().damage,140)
eq(m.GetTotal().interrupts,3)

event(m,11,'SPELL_PERIODIC_DAMAGE','boss','p',nil,nil,100,'Burn',4,23,0,4,0,0,4)
event(m,12,'SPELL_MISSED','boss','p',nil,nil,101,'Bolt',4,'ABSORB',false,17)
event(m,13,'SPELL_PERIODIC_HEAL','npc','p',16,16,200,'Renew',2,30,3,0,false)
event(m,14,'SWING_DAMAGE','boss','p',nil,nil,450,10,1,0,0,12,true)
event(m,14.1,'UNIT_DIED',nil,'p')
event(m,14.15,'UNIT_DIED','0x0000000000000000','p')
event(m,14.2,'UNIT_DIED',nil,'pet')
event(m,14.21,'UNIT_DIED',nil,'boss')
local recap=m.pull.deaths[1]
eq(#m.pull.deaths,1)
eq(#m.session.deaths,1)
eq(recap.name,'Player')
eq(#recap.events,5)
eq(recap.events[1].id,0)
eq(recap.events[1].source,'Boss')
eq(recap.events[1].amount,440)
eq(recap.events[1].extra,10)
eq(recap.events[1].absorbed,12)
eq(recap.events[1].critical,true)
eq(recap.events[2].kind,'heal')
eq(recap.events[2].periodic,true)
eq(recap.events[2].amount,27)
eq(recap.events[3].kind,'absorb')
eq(recap.events[3].amount,17)
eq(recap.events[4].periodic,true)
eq(recap.events[5].critical,true)
eq(m.session.healing,20)
eq(m.session.damage,40)
event(m,16,'UNIT_DIED',nil,'p')
eq(#m.pull.deaths[1].events,0)
eq(#recap.events,5)

m.StartEncounter(17,123,'Raid Boss')
eq(#m.encounters,1)
eq(m.encounters[1].name,'Citadel')
eq(m.encounters[1].result,nil)
eq(m.encounters[1].duration,10)
local named=m.pull
m.StartEncounter(18,123,'Raid Boss')
eq(m.pull,named)
kick(m,19,'p','boss',1766,133)
m.FinishEncounter(20,456,0)
eq(m.fighting,true)
m.FinishEncounter(23,123,1)
m.FinishEncounter(24,123,0)
eq(#m.encounters,2)
eq(m.encounters[1].result,'Defeated')
eq(m.encounters[1].duration,6)
eq(m.encounters[1].interrupts,1)
eq(m.GetTotal().interrupts,4)
eq(m.GetTotal().duration,31)
eq(#m.GetTotal().deaths,2)
m.Reset(24)
eq(m.pull,nil)
eq(m.history[1].interrupts,4)
eq(m.GetTotal().interrupts,4)
eq(#m.GetTotal().deaths,2)
eq(m.RankSpells(m.GetTotal().actors.p,'interrupts')[1].total,3)
eq(m.history[2],old)

-- Empty native attempts retain their outcome. Instance transitions close a pull once.
m.StartEncounter(25,124,'Other Boss')
m.FinishEncounter(35,124,0)
eq(m.encounters[1].result,'Wipe')
m.StartEncounter(37,125,'Third Boss')
m.SelectSession(nil,nil,true,40)
eq(m.encounters[1].result,'Incomplete')
eq(m.session.name,'Open world')
local size=#m.encounters
m.SelectSession('raid:a','Citadel',true,42)
eq(m.pull.result,'Incomplete')
eq(#m.encounters,size)
eq(m.recent,nil)

-- Source-less environmental damage and instant kills can produce standalone recaps.
m.SelectSession(nil,nil,true,50)
event(m,50,'ENVIRONMENTAL_DAMAGE',nil,'p',nil,nil,'FALLING',300,5,1,0,0,10)
event(m,51,'UNIT_DIED',nil,'p')
local fall=m.pull.deaths[1].events[1]
eq(fall.name,'Falling')
eq(fall.amount,295)
eq(fall.absorbed,10)
eq(m.pull.damage,0)
m.EndPull(52)
event(m,53,'SPELL_INSTAKILL',nil,'q',nil,nil,333,'Scripted death',1)
event(m,54,'UNIT_DIED',nil,'q')
eq(m.pull.deaths[1].events[1].kind,'instant')
m.EndPull(55)

-- Bound the temporal window, event ring, spell buckets, recap list and both saved histories.
local bounded=setup()
swing(bounded,100,'boss','p',40,0)
swing(bounded,112,'boss','p',41,0)
swing(bounded,113,'boss','p',42,0)
event(bounded,124,'UNIT_DIED',nil,'p')
eq(#bounded.pull.deaths[1].events,2)
eq(bounded.pull.deaths[1].events[2].ago,12)
for i=1,27 do swing(bounded,125+i/20,'boss','p',i,0)end
event(bounded,127,'UNIT_DIED',nil,'p')
local events=bounded.pull.deaths[1].events
eq(#events,20)
eq(events[1].amount,27)
eq(events[20].amount,8)
for i=1,12 do event(bounded,130+i,'UNIT_DIED',nil,'p')end
eq(#bounded.pull.deaths,8)
eq(#bounded.session.deaths,8)
eq(events[20].amount,8)
for i=1,130 do
 kick(bounded,150+i/100,'p','boss',1766,1000+i)
 event(bounded,150+i/100,'SPELL_DAMAGE','p','boss',nil,nil,1000+i,'Hit',4,3,0,4,0,0,0)
end
eq(bounded.pull.interrupts,130)
eq(count(bounded.pull.actors.p.interruptSpells),97)
eq(bounded.pull.actors.p.interruptSpells[-1].total,34)
eq(count(bounded.pull.actors.p.damageSpells),97)
bounded.Reset(153)
eq(count(bounded.history[1].actors.p.interruptSpells),5)
eq(count(bounded.encounters[1].actors.p.interruptSpells),12)
eq(bounded.history[1].pull,nil)
eq(bounded.encounters[1].recent,nil)
for i=1,20 do
 swing(bounded,160+i*3,'q','boss',i,0)
 bounded.Reset(now+1)
end
eq(#bounded.encounters,12)
eq(#bounded.history,8)
eq(bounded.encounters[12].damage,9)
eq(bounded.history[8].damage,13)
eq(bounded.GetTotal().damage,132)

local reopened=setup(bounded.history)
eq(#reopened.encounters,12)
eq(reopened.encounters[1].damage,20)
eq(reopened.GetTotal().damage,132)
eq(reopened.pull,nil)
local pooled=setup()
kick(pooled,240,'p','boss')
local instanceSession=pooled.session
pooled.SelectSession('raid:b','Crypt',false,245)
eq(pooled.session,instanceSession)
eq(pooled.session.name,'Instances')
eq(pooled.fighting,false)
eq(pooled.encounters[1].name,'Citadel')
kick(pooled,246,'p','boss')
eq(pooled.pull.name,'Crypt')
eq(pooled.session.interrupts,2)
print('PASS: Wrath combat log, interrupt attribution and ranking, encounter lifecycle, recaps, saved history and caps')
