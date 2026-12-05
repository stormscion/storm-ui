-- Native 3.3.5 mocks, with the independently built shield runtime.
local resourcePath,hostPath,enginePath=arg[1],arg[2],arg[3]or'storm-shield-engine.lua'
local function read(path)
 local stream=assert(io.open(path))
 local result=stream:read('*a');stream:close()
 return result
end
local fixture=read('test-cpa-shield.lua')
fixture=fixture:sub(assert(fixture:find('local body=[=[',1,true))+#'local body=[=[')
fixture=fixture:sub(1,assert(fixture:find('local S=R.Shield;S.Apply()',1,true))-1)
local prefix=read('test-cpa-resource.lua')
prefix=prefix:sub(1,assert(prefix:find('dofile(modulePath)',1,true))-1)
arg={resourcePath or'cpa-resource.lua',hostPath,'--owned'}
local tests=[=[
assert(loadfile(OWNED_ENGINE))()
local S=R.Shield;S.Apply()
assert(S.IsActive()and S.status=='Storm UI Shield',S.error)
local ns=S.engine;local visual=ns.TestState();local driver=ns.ownerFrames[1]
local cfg=settings.shield
advance(.5)
assert(ns.GetAbsorb()==1000 and #visual.segments==20)
near(visual.segments[20].epochFraction,1,'full shield')
assert(visual.shieldGate:IsShown()and visual.soulGate:IsShown(),
 'configured duration bars: '..tostring(ns.externalTimers)..' '..tostring(cfg.shieldDurationVisual)..' '..tostring(cfg.weakenedSoulVisual))
assert(visual.segments[1]:GetTexture():find([[Media\Shield]],1,true))
assert(visual.root:GetScale()==R.meters.health.root:GetScale())
effect[3]=975;ns.OnChanged();advance(.25)
near(visual.segments[20].epochFraction,.5,'partial shield segment')
assert(visual.segments[20]:GetWidth()<visual.segments[19]:GetWidth())
assert(visual.segments[20]:GetHeight()==visual.segments[19]:GetHeight())
local other={nil,nil,300,400}
lib.Core.activeEffects.bySpell['GUID-player'][11426]=other
assert(ns.GetAbsorb()==1275 and ns.GetPowerWordShieldAbsorb()==975,'merged shell excludes other shields')
ns.OnChanged();advance(.3)
R.Set('shield.displayMode',2)
assert(R.MergedShield.enabled and not visual.root:IsShown()and S.IsActive())
R.Set('shield.displayMode',1)
assert(not R.MergedShield.enabled and visual.root:IsShown())
lib.Core.activeEffects.bySpell['GUID-player'][11426]=nil
ns.OnChanged()

R.Preview(true);advance(.3)
assert(ns.PreviewUntil and ns.GetAbsorb()==635)
R.Preview(false);advance(.3)
assert(not ns.PreviewUntil and ns.GetAbsorb()==975)
R.Set('segmentCount',0);advance(.3)
assert(S.continuous.ribbons.shield.gate:IsShown()and not visual.bars[1]:IsShown())
near(S.continuous.ribbons.shield.gate:GetValue(),.975,'continuous shield fill')
R.Set('segmentCount',20)
R.Set('parallelHorizontal',true)
local m=R.meters.health
near(visual.bars[20].points[4],19*m.geometry.spacing/2,'horizontal endpoint')
R.Set('parallelHorizontal',false)
near(visual.bars[20].points[5],19*m.geometry.spacing/2,'vertical endpoint')

-- Reload can restore an observed amount only for the same aura.
lib.Enabled=false
cfg.epochTracking={guid='GUID-player',id=17,expires=expires,remaining=750,capacity=1000}
ns.ResetTracking();ns.OnChanged()
assert(ns.GetAbsorb()==750 and ns.capacity==1000)
ns.CombatLog(now,'SWING_DAMAGE','enemy','Enemy',0,'GUID-player','Player',0,10,0,1,0,0,25)
assert(ns.GetAbsorb()==725 and cfg.epochTracking.remaining==725)
ns.CombatLog(now,'SPELL_MISSED','enemy','Enemy',0,'GUID-player','Player',0,1,'Hit',4,'ABSORB',false,125)
assert(ns.GetAbsorb()==600,'client miss suffix gives the absorbed amount')
ns.CombatLog(now,'SPELL_DAMAGE','enemy','Enemy',0,'someone-else','Other',0,1,'Hit',4,10,0,4,0,0,100)
assert(ns.GetAbsorb()==600,'unrelated destinations cannot spend shields')
ns.CombatLog(now,'ENVIRONMENTAL_DAMAGE','world','World',0,'GUID-player','Player',0,'FALLING',10,0,1,0,0,50)
assert(ns.GetAbsorb()==550,'environmental absorption spends the known shield')

local originalAura=UnitAura
UnitAura=function(unit,i,filter)
 if i==2 and filter=='HELPFUL'then return 'Ice Barrier',nil,1,1,nil,30,expires,'player',false,false,11426 end
 return originalAura(unit,i,filter)
end
ns.OnChanged()
assert(ns.GetAbsorb()==nil and visual.text.text=='?' and not cfg.epochTracking,'overlapping shields invalidate unknown attribution')
UnitAura=originalAura
ns.OnChanged();assert(ns.GetAbsorb()==nil,'an invalidated estimate cannot return when competing auras leave')

GetSpellDescription=function(id)if id==17 then return 'Shields the target, absorbing up to 1,200 damage.'end end
expires=now+30
ns.CombatLog(now,'SPELL_AURA_REFRESH','GUID-player','Player',0,'GUID-player','Player',0,17,'Shield',2)
advance(.3)
assert(ns.GetAbsorb()==1200 and cfg.epochTracking.capacity==1200,'a new own cast uses the rank description')
UnitGetTotalAbsorbs=function()return 800 end
ns.OnChanged()
assert(ns.GetAbsorb()==800 and ns.capacity==1200,'native amount overrides a combat-log estimate')
UnitGetTotalAbsorbs=nil
advance(.2)
ns.CombatLog(now,'SPELL_AURA_REFRESH','GUID-player','Player',0,'GUID-player','Player',0,17,'Shield',2)
assert(ns.GetAbsorb()==nil,'refresh before the aura update cannot apply a new amount to the old aura')
expires=now+30
driver.scripts.OnEvent(driver,'UNIT_AURA','player')
assert(ns.GetAbsorb()==1200,'delayed aura update completes the verified refresh')

cfg.shieldDurationVisual=false;cfg.weakenedSoulVisual=false
R.ApplySettings();advance(.25)
assert(not driver.scripts.OnUpdate,'no steady updater for hidden duration bars')
advance(expires-now+.01);advance(.3)
assert(ns.GetAbsorb()==0 and not visual.state.active and not visual.text:IsShown(),'native deadline clears an expired shield')
assert(not driver.scripts.OnUpdate,'expiry stops the update handler')
R.Set('shield.enabled',false)
assert(ns.suspended and not next(driver.events)and not driver.scripts.OnEvent and not driver.scripts.OnUpdate)
R.Set('shield.enabled',true)
assert(S.IsActive()and driver.events.UNIT_AURA)
print('PASS: Storm UI shield lifecycle, native and provider readings, conservative 3.3.5 estimates, controls, crop and merge')
]=]
OWNED_ENGINE=enginePath
assert(loadstring(prefix..fixture..tests,'Storm UI shield runtime'))()
