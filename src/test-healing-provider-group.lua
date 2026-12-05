local T=dofile('test-native-healprediction-fixture.lua')
local E=T.E
local party,raid=2,0
local targets={player='Tester',target='Friend',party2='Friend',focus='Outsider'}
UnitName=function(unit)
 if unit=='party1'or unit=='raid2'then return 'Healer','Test Realm'end
 return targets[unit]
end
UnitCanAssist=function()return true end
GetNumPartyMembers=function()return party end
GetNumRaidMembers=function()return raid end
T.units.party1={guid='healer-guid',hp=500,max=1000}
T.units.party2=T.units.target
LibStub=nil
local spell={[700]='Mend',[701]='Renew',[702]='Recovery'}
GetSpellInfo=function(id)return spell[id],'Rank 1'end
local ending=103
UnitCastingInfo=function()return 'Mend','Rank 1',nil,nil,T.now*1000,ending*1000 end
local messages,notifications={},{}
RegisterAddonMessagePrefix=function(tag)assert(tag=='StormUIHeal1');return true end
SendAddonMessage=function(tag,message,channel)messages[#messages+1]={tag,message,channel}end
dofile('epoch-mods-healing-provider.lua')
local B=E.HealPredictionBackend.GetLibrary()
local observer={}
for _,event in ipairs({'HealComm_HealStarted','HealComm_HealDelayed','HealComm_HealStopped','HealComm_ModifierChanged'})do
 B.RegisterCallback(observer,event,function(_,e,...)notifications[#notifications+1]={e,...}end)
end
local driver=T.objects[#T.objects]
assert(driver.events.CHAT_MSG_ADDON and driver.events.UNIT_AURA and not driver.scripts.OnUpdate)
local function fire(event,...)
 assert(driver.events[event],'missing registered event '..event)
 driver.scripts.OnEvent(driver,event,...)
end
local function combat(event,id,caster,amount,critical)
 fire('COMBAT_LOG_EVENT_UNFILTERED',T.now,event,caster,'Healer Name',0,'target-guid','Friend',0,id,spell[id],2,amount,0,0,critical)
end
local function peer(message,sender,channel,tag)
 fire('CHAT_MSG_ADDON',tag or 'StormUIHeal1',message,channel or 'PARTY',sender or 'Healer-TestRealm')
end
local function query(filter,horizon)
 return B:GetHealAmount('target-guid',filter or B.ALL_HEALS,horizon or T.now+5)
end
local hot,direct=B.HOT_HEALS,B.ALL_HEALS-B.HOT_HEALS
local function aura(id,caster,expires)
 return {spell[id],'Rank 1','icon',1,false,15,expires,caster,false,false,id}
end

T.auras.target={aura(701,'player',116)}
combat('SPELL_PERIODIC_HEAL',701,'player-guid',90)
assert(query(hot)==0,'learn cadence from consecutive ticks before estimating')
T.now=103
combat('SPELL_PERIODIC_HEAL',701,'player-guid',90)
assert(query(hot)==90 and query(direct)==0 and B:GetNextHealAmount('target-guid',hot)==106)
assert(query(hot,110)==180 and query(hot,105)==0)
T.now=106
combat('SPELL_PERIODIC_HEAL',701,'player-guid',140,true)
assert(query(hot)==90,'a critical tick advances cadence without inflating the heal amount')
T.auras.target={}
combat('SPELL_AURA_REMOVED',701,'player-guid')
assert(query(hot)==0)
T.now=107
combat('SPELL_AURA_APPLIED',701,'player-guid')
assert(query(hot)==0,'wait until the aura is visible')
T.auras.target={aura(701,'player',122),aura(702,'party1',122)}
fire('UNIT_AURA','target')
assert(query(hot)==90 and B:GetNextHealAmount('target-guid',hot)==110)
combat('SPELL_PERIODIC_HEAL',702,'healer-guid',60)
T.now=109
combat('SPELL_PERIODIC_HEAL',702,'healer-guid',60)
assert(query(hot)==300,'sum observed group and player periodic healing')

peer('1:7:target-guid:700:250:2000')
assert(query(direct)==250 and query()==550)
assert(B:GetNextHealAmount('target-guid',direct)==111 and query(direct,110)==0)
assert(notifications[#notifications][1]=='HealComm_HealStarted')
peer('1:7:target-guid:700:250:7000')
assert(query(direct)==0 and B:GetNextHealAmount('target-guid',direct)==116)
assert(notifications[#notifications][1]=='HealComm_HealDelayed')
peer('1:6:target-guid:700:950:2000')
peer('1:9:target-guid:700:950:2000','Outsider')
peer('1:9:target-guid:700:950:2000','Healer','WHISPER')
peer('1:9:target-guid:700:950:2000','Tester')
peer('1:9:target-guid:700:950:2000',nil,nil,'WrongPrefix')
peer('1:9:focus-guid:700:950:2000')
peer('1:9:target-guid:700:1000001:2000')
peer('1:9:target-guid:700:950:15001')
peer('0:6')
assert(query(direct)==0 and B:GetNextHealAmount('target-guid',direct)==116,'ignore stale and untrusted packets')
peer('0:7')
peer('1:7:target-guid:700:950:2000')
assert(not B:GetNextHealAmount('target-guid',direct),'a cancellation rejects late duplicates')
peer('1:8:target-guid:700:250:2000')
assert(query(direct)==250)
T.now=112
assert(query(direct)==0,'expire silently when the final packet is lost')

combat('SPELL_HEAL',700,'player-guid',320)
ending=T.now+2
fire('UNIT_SPELLCAST_SENT','player','Mend','Rank 1','Friend')
fire('UNIT_SPELLCAST_START','player','Mend','Rank 1',1,700)
assert(query(direct)==320 and #messages==1 and messages[1][3]=='PARTY')
assert(messages[1][2]:match('^1:%d+:target%-guid:700:320:2000$'))
ending=T.now+4
fire('UNIT_SPELLCAST_DELAYED','player')
assert(#messages==2 and messages[2][2]:match(':4000$'))
fire('UNIT_SPELLCAST_INTERRUPTED','player','Mend','Rank 1',1,700)
assert(query(direct)==0 and #messages==3 and messages[3][2]:match('^0:%d+$'))
UnitCastingInfo=function()return 'Mend','Mend','icon',T.now*1000,ending*1000,false,'Cast-1',false,700 end
fire('UNIT_SPELLCAST_SENT','player','Friend','Cast-1',700)
fire('UNIT_SPELLCAST_START','player','Cast-1',700)
assert(query(direct)==320,'compatible clients with newer cast arguments keep the observed rank estimate')
combat('SPELL_HEAL',700,'player-guid',480,true)
assert(query(direct)==0,'landing a critical heal cancels its outstanding cast')

peer('1:9:target-guid:700:250:2000')
assert(query(direct)==250)
party=0
fire('PARTY_MEMBERS_CHANGED')
assert(query(direct)==0 and query(hot)==180,'drop a departed healer without dropping the player aura')
peer('1:10:target-guid:700:250:2000')
assert(query(direct)==0,'ignore party messages when solo')

raid=2
T.units.raid1,T.units.raid2=T.units.target,T.units.party1
fire('RAID_ROSTER_UPDATE')
peer('1:1:target-guid:700:260:2000',nil,'RAID')
assert(query(direct)==260,'the current raid can forecast after a party forms')
T.auras.target={}
fire('UNIT_AURA','target')
assert(query(hot)==0,'clear dispelled auras even without the combat-log removal')
T.loadHost();T.login()
local entry=T.N.engine.entries[2]
assert(entry.texture:IsShown()and entry.texture.width==26,'a raid peer forecast appears on the native unit frame')
peer('0:1',nil,'RAID')
assert(not entry.texture:IsShown(),'removing a raid peer forecast clears its unit frame')
E.Settings('playerframe').nativeHealPrediction.enabled=false;T.N.ApplySettings()
B.UnregisterAllCallbacks(observer)
assert(not next(driver.events)and not driver.scripts.OnUpdate and query()==0)
print('Standalone group healing: player/group HoTs, peer casts, cancellation, rank samples, packet validation, and zero idle polling passed')
