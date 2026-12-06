local mode=arg[1]or 'observed'
local T=dofile('test-native-healprediction-fixture.lua')
local E=T.E
local provider
LibStub={GetLibrary=function(_,name)if name=='LibHealComm-4.0'then return provider end end}
local targets={player='Tester',target='Friend',mouseover='Other'}
UnitName=function(unit)return targets[unit]end
T.units.mouseover={guid='hover-guid',hp=500,max=1000}
UnitCanAssist=function(_,unit)return unit~='mouseover'end
GetSpellInfo=function(id)return id==700 and 'Mend' or 'Other Spell',id==700 and 'Rank 1' or 'Rank 2' end
local castRank,ending='Rank 1',102
UnitCastingInfo=function()return 'Mend',castRank,nil,nil,T.now*1000,ending*1000 end
local incoming={['target']=120}
if mode=='native'then UnitGetIncomingHeals=function(unit)return incoming[unit]end end
dofile('epoch-mods-healing-provider.lua')
local backend=E.HealPredictionBackend.GetLibrary()
local function query(guid,filter,horizon)return backend:GetHealAmount(guid,filter or backend.ALL_HEALS,horizon or T.now+5)end
T.loadHost();T.login()
local N=T.N
assert(N.ready and #N.engine.entries==4)
assert((N.driver.scripts.OnUpdate~=nil)==(mode=='native'))
local driver=T.objects[1]
for _,object in ipairs(T.objects)do if object.events.ADDON_LOADED and object~=N.driver then driver=object end end
local function fire(event,...)
 assert(driver.events[event],'missing provisioned event '..event)
 driver.scripts.OnEvent(driver,event,...)
end
local entry=N.engine.entries[2]
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a)..' != '..tostring(b))end
if mode=='native'then
 assert(not driver.events.COMBAT_LOG_EVENT_UNFILTERED)
 assert(driver.events.UNIT_HEAL_PREDICTION)
 near(query('target-guid'),120)
 near(query('target-guid',backend.HOT_HEALS),0)
 assert(entry.texture:IsShown());near(entry.texture.width,12)
 incoming.target=240
 fire('UNIT_HEAL_PREDICTION','target');near(entry.texture.width,24)
 incoming.target=0
 fire('UNIT_HEAL_PREDICTION','target');assert(not entry.texture:IsShown()and not N.driver.scripts.OnUpdate)
else
 local function sent(target)
  fire('UNIT_SPELLCAST_SENT','player','Mend',castRank,target)
  fire('UNIT_SPELLCAST_START','player','Mend',castRank,1,700)
 end
 sent('Friend');near(query('target-guid'),0)
 fire('COMBAT_LOG_EVENT_UNFILTERED',T.now,'SPELL_HEAL','player-guid','Tester',0,'target-guid','Friend',0,700,'Mend',2,240,40,0,false)
 castRank='Rank 2'
 sent('Friend');near(query('target-guid'),0)
 castRank='Rank 1'
 sent('Other');near(query('hover-guid'),0)
 T.units.mouseover.guid='other-guid';targets.mouseover='Friend'
 sent('Friend');near(query('target-guid'),0)
 targets.mouseover='Other'
 sent('Friend')
 assert(entry.texture:IsShown());near(query('target-guid'),240);near(entry.texture.width,24)
 near(query('target-guid',backend.HOT_HEALS),0);near(query('target-guid',nil,T.now+1),0)
 ending=T.now+9
 fire('UNIT_SPELLCAST_DELAYED','player')
 assert(not entry.texture:IsShown()and N.driver.scripts.OnUpdate,'out-of-horizon prediction waits for cast')
 T.step(4.1);assert(entry.texture:IsShown())
 fire('UNIT_SPELLCAST_INTERRUPTED','player','Mend',castRank,1,700)
 assert(not entry.texture:IsShown()and not N.driver.scripts.OnUpdate)
 ending=T.now+2;sent('Friend');assert(entry.texture:IsShown());T.step(2.1)
 assert(not entry.texture:IsShown()and not N.driver.scripts.OnUpdate)

 local oldInfo,oldFrame=GetSpellInfo,CreateFrame
 local oldCanAssist=UnitCanAssist
 GetSpellInfo=function(id)
  if id==5185 then return 'Healing Touch','Rank 1' end
  if id==8903 then return 'Healing Touch','Rank 7' end
  return oldInfo(id)
 end
 E.SpellRules={Spellbook=function()return {['Healing Touch']={ranks={['Rank 7']=42}}}end}
 local scans=0
 CreateFrame=function(kind,...)
  if kind~='GameTooltip'then return oldFrame(kind,...)end
  local description
  StormUIHealingSpellTooltipTextLeft2={GetText=function()return description end}
  return {SetOwner=function()end,ClearLines=function()description=nil end,NumLines=function()return 2 end,Hide=function()end,
   SetSpell=function(_,slot)
    assert(slot==42,'the rank comes from the legacy SENT event when casting info omits it')
    scans=scans+1;description='Heals a friendly target for 936 to 1,120.'
   end}
 end
 GetSpellLink=function(slot)if slot==42 then return '|Hspell:8903|h[Healing Touch]|h'end end
 UnitCastingInfo=function()return 'Healing Touch',nil,nil,nil,T.now*1000,(T.now+2)*1000 end
 local function castTouch(target)
  fire('UNIT_SPELLCAST_SENT','player','Healing Touch','Rank 7',target)
  fire('UNIT_SPELLCAST_START','player','Healing Touch','Rank 7',1)
 end
 castTouch('Tester')
 near(query('player-guid'),1028);near(query('target-guid'),0)
 fire('UNIT_SPELLCAST_INTERRUPTED','player','Healing Touch','Rank 7',1)
 near(query('player-guid'),0)
 castTouch('Friend')
 near(query('target-guid'),1028)
 fire('COMBAT_LOG_EVENT_UNFILTERED',T.now,'SPELL_HEAL','player-guid','Tester',0,'target-guid','Friend',0,8903,'Healing Touch',8,1100,0,0,false)
 near(query('target-guid'),0)
 GetCVar=function(name)if name=='autoSelfCast'then return '1'end end
 castTouch('')
 near(query('player-guid'),0);near(query('target-guid'),0)
 UnitCanAssist=function(_,unit)return unit~='target'and oldCanAssist('player',unit)end
 castTouch('')
 near(query('player-guid'),1100);near(query('target-guid'),0)
 assert(scans==2,'observed heals replace the tooltip estimate and empty hostile targets can auto-self-cast')
 fire('UNIT_SPELLCAST_STOP','player','Healing Touch','Rank 7',1)
 GetSpellInfo,CreateFrame,UnitCanAssist=oldInfo,oldFrame,oldCanAssist
 GetCVar,GetSpellLink=nil,nil
end
local callbacks={}
provider={ALL_HEALS=23,HOT_HEALS=4}
function provider:GetHealAmount(guid,kind)
 if guid=='target-guid'then return kind==4 and 90 or 290 end
 return 0
end
function provider:GetHealModifier()return .5 end
function provider.RegisterCallback(owner,event,fn)callbacks[event]={owner,fn}end
function provider.UnregisterAllCallbacks(owner)
 for event,registered in pairs(callbacks)do if registered[1]==owner then callbacks[event]=nil end end
end
fire('ADDON_LOADED','ExternalHealProvider')
assert(backend==E.HealPredictionBackend.GetLibrary()and not driver.events.COMBAT_LOG_EVENT_UNFILTERED and not driver.events.UNIT_HEAL_PREDICTION)
assert(callbacks.HealComm_HealUpdated and entry.hotBackground:IsShown())
near(entry.texture.width,10);near(entry.hotBackground.width,4.5)
local original=callbacks.HealComm_HealUpdated
function provider:GetHealAmount()return 0 end
original[2](original[1],'HealComm_HealUpdated','other-caster',700,1,T.now+1,'target-guid')
assert(not entry.texture:IsShown()and not entry.hotBackground:IsShown())
E.Settings('playerframe').nativeHealPrediction.enabled=false;N.ApplySettings()
assert(not next(callbacks)and not next(driver.events)and not driver.scripts.OnUpdate)
assert(not N.driver.scripts.OnUpdate and not N.driver.events.UNIT_AURA)
print('Owned healing provider '..mode..': forecast, optional peer data, render updates, cancellation, and zero idle pollers passed')
