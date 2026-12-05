-- Actual ported PSV backend/compat/renderer under native-shaped mocks.
local f=assert(io.open('test-cpa-resource.lua'));local prefix=f:read('*a');f:close()
prefix=prefix:sub(1,assert(prefix:find('dofile(modulePath)',1,true))-1)
arg={arg[1]or'cpa-resource.lua',arg[2]}
local body=[=[
local function method(name,fn)frame[name]=fn;status[name]=fn end
method('SetParent',function(self,p)self.parent=p end)
method('GetScript',function(self,k)return self.scripts[k]end)
method('GetEffectiveScale',function(self)return self.scale*(self.parent and self.parent:GetEffectiveScale()or 1)end)
method('SetOrientation',function(self,v)self.orientation=v end)
method('GetPoint',function(self)return unpack(self.points)end)
font.SetFormattedText=function(self,format,...)self:SetText(string.format(format,...))end
local oldCreate=CreateFrame
CreateFrame=function(kind,name,parent,template)local v=oldCreate(kind,name,parent,template);if name then _G[name]=v end;return v end
SlashCmdList={};InterfaceOptionsFrame={};InterfaceOptions_AddCategory=noop
UnitGUID=function(unit)return 'GUID-'..unit end
local shieldPresent=true;local soulPresent=true;local expires=now+30
UnitAura=function(_,i,filter)
 if i~=1 then return end
 if filter=='HELPFUL'and shieldPresent then return 'Shield',nil,'shield-icon',1,nil,30,expires,'player',false,false,17 end
 if filter=='HARMFUL'and soulPresent then return 'Weakened Soul',nil,'soul-icon',1,nil,15,expires-15,'player',false,false,6788 end
end
local effect={nil,nil,1000,1000}
local lib={Enabled=true,Core={activeEffects={bySpell={['GUID-player']={[17]=effect}}}}}
LibStub={GetLibrary=function(_,name)if name=='AbsorbsMonitor-1.0'then return lib end end}
local nativeAnimations={}
function frame:CreateAnimationGroup()
 local animation={}
 function animation:SetScript(event,fn)assert(event=='OnFinished');self.finished=fn end
 function animation:SetDuration(duration)self.duration=duration end
 function animation:Play()self.deadline=now+self.duration end
 nativeAnimations[#nativeAnimations+1]=animation
 return {
  CreateAnimation=function()return animation end,
  Stop=function()animation.deadline=nil end,
 }
end
local function advance(dt)
 now=now+dt
 for _,v in ipairs(frames)do local fn=v.scripts.OnUpdate;if fn then fn(v,dt)end end
 for _,a in ipairs(nativeAnimations)do
  if a.deadline and a.deadline<=now then a.deadline=nil;a.finished(a)end
 end
end
EpochModsStormscion.Print=function(s)print(s)end
PriestShieldVisualDB=nil;PriestShieldVisualEpochBridge=nil
IsAddOnLoaded=function()return false end
dofile(modulePath);local R=EpochModsStormscion.Resources
R.HandleEvent('PLAYER_LOGIN');R.ApplySettings()
local initialX,initialY,initialScale=settings.parallelX,settings.parallelY,settings.parallelScale
settings.lanes={enabled=false}
local shieldPath=arg[2]or'staging-companion/EpochModsStormscion/CPAShield.lua'
local horizontalBars=loadfile((shieldPath:gsub('CPAShield%.lua$','HorizontalBars.lua')))
if horizontalBars then horizontalBars()end -- Historical comparison builds bundled this module into CPAShield.
dofile(shieldPath)
local S=R.Shield;S.Apply()
assert(not S.error,S.error)
assert(S.status=='Integrated PSV'and S.IsActive(),'self-contained engine owns shield')
local ns=S.engine;local state=ns.TestState();local cfg=settings.shield
local eventFrame=ns.ownerFrames[#ns.ownerFrames]
ns.SetSuspended(true);eventFrame:SetScript('OnUpdate',noop);assert(not eventFrame:GetScript('OnUpdate'),'suspended owner cannot restart updater');eventFrame:SetScript('OnUpdate',nil);ns.SetSuspended(false)
assert(state.segments[1]:GetTexture():find([[Interface\AddOns\EpochModsStormscion\Media\Shield\]],1,true),'owned artwork paths')
assert(#state.segments==20 and cfg.weakenedSoulVisual and cfg.shieldDurationVisual,'20 pills and duration defaults')
assert(state.root:GetScale()==R.meters.health.root:GetScale(),'shared group scale')
assert(state.root.points[2]==R.meters.health.root and state.root.points[4]<R.meters.health.geometry.offset,'default inner side of right-hand HP')
advance(.5)
assert(ns.GetAbsorb()==1000 and state.state.max==1000,'same shared tracker and capacity')
assert(state.segments[20]:GetAlpha()==1,'original entrance completes')
assert(not ns.ownerFrames[1]:GetScript('OnUpdate'),'shield expiry does not require a steady Lua updater')
effect[3]=975;ns.OnChanged();advance(.2)
assert(math.abs(state.segments[20].epochFraction-.5)<1e-8,'25 damage of 1000 yields half of one50HP pill')
assert(state.segments[20]:GetHeight()==state.segments[19]:GetHeight()and state.segments[20]:GetWidth()<state.segments[19]:GetWidth(),'fraction clips width, preserving pill height')
assert(state.soulGate:IsShown()and state.shieldGate:IsShown(),'both original timer ribbons visible')
local fraction=state.segments[20].epochFraction;cfg.meterColor={.2,.4,.8};R.ApplySettings()
assert(state.segments[20].epochFraction==fraction,'color/layout refresh preserves damaged pill fraction')
assert(cfg.textInherit and state.text.color[1]==.2 and state.text.color[3]==.8,'shield readout inherits its own segment color')
local savedText=cfg.textColor;cfg.textColor={.9,.2,.6};R.Set('statusTextInherit',false)
assert(state.text.color[1]==.9 and state.text.color[3]==.6,'shared toggle enables independent custom shield color')
R.Set('statusTextInherit',true);assert(state.text.color[1]==.2 and cfg.textColor[1]==.9,'inherit retains custom shield choice')
cfg.textColor=savedText
cfg.attach=2;cfg.outside=true;R.ApplySettings()
assert(state.root.points[2]==R.meters.mana.root,'attach to mana')
for _,horizontal in ipairs({false,true})do
 settings.parallelHorizontal=horizontal
 for _,swapped in ipairs({false,true})do
  settings.parallelSwapped=swapped;cfg.attach=1;cfg.outside=false;R.ApplySettings()
  local m=R.meters.health;local a=state.bars[1].points;local b=state.bars[20].points
  local low=horizontal and a[4]or a[5];local high=horizontal and b[4]or b[5]
  assert(math.abs(low+19*m.geometry.spacing/2)<1e-8 and math.abs(high-19*m.geometry.spacing/2)<1e-8,'endpoints match HP in both orientations and swaps')
 end
end
settings.segmentCount=40;R.ApplySettings()
local m=R.meters.health;local a=state.bars[1].points;local b=state.bars[32].points
assert(settings.segmentCount==32 and #state.bars==32,'shield follows the shared segment density cap')
assert(math.abs(a[4]+31*m.geometry.spacing/2)<1e-8 and math.abs(b[4]-31*m.geometry.spacing/2)<1e-8,'dense shield retains the HP endpoints')
settings.segmentCount=10;R.ApplySettings()
a=state.bars[1].points;b=state.bars[10].points
assert(math.abs(a[4]+9*m.geometry.spacing/2)<1e-8 and math.abs(b[4]-9*m.geometry.spacing/2)<1e-8,'sparse shield retains the HP endpoints')
settings.segmentCount=0;R.ApplySettings();advance(.5)
local stroke=S.continuous and S.continuous.ribbons and S.continuous.ribbons.shield
assert(ns.Continuous and stroke and stroke.gate:IsShown() and not state.bars[1]:IsShown(),'separate shield uses a continuous ribbon at zero segments')
assert(math.abs(stroke.gate:GetValue()-.975)<1e-8,'continuous shield retains its tracked fill')
settings.segmentCount=20;R.ApplySettings()
assert(not ns.Continuous and not stroke.gate:IsShown() and state.bars[1]:IsShown(),'switching back restores the separate shield pills')
R.Preview(true);assert(ns.PreviewUntil,'Resources preview includes shield')
R.Preview(false);assert(not ns.PreviewUntil and ns.GetAbsorb()==effect[3],'preview restores actual shield data')
cfg.enabled=false;R.ApplySettings()
assert(ns.suspended and not S.IsActive(),'off disables embedded display and tracker')
for _,v in ipairs(ns.ownerFrames)do assert(not v:GetScript('OnEvent')and not v:GetScript('OnUpdate'),'disabled tracker has no handlers')end
cfg.enabled=true;R.ApplySettings();assert(not ns.suspended and S.IsActive())
effect[3]=0;shieldPresent=false;ns.OnChanged();advance(.5)
assert(not state.state.active,'source break/expiry animation clears shield')
shieldPresent=true;expires=now+30;effect[3]=1200;effect[4]=1200;ns.OnChanged();advance(.5)
assert(state.state.max==1200,'new application captures new capacity')
effect[3]=200;ns.OnChanged();advance(.2)
expires=expires+1;effect[3]=1400;effect[4]=1400;ns.OnChanged();advance(.5)
assert(state.state.max==1400,'aura refresh restores capacity and replays original entrance')
cfg.hideText=true;R.ApplySettings();assert(not state.text:IsShown(),'readout setting')
cfg.weakenedSoulVisual=false;cfg.shieldDurationVisual=false;R.ApplySettings()
assert(not state.soulGate:IsShown()and not state.shieldGate:IsShown(),'duration toggles')
local visual=ns.ApplyVisual;ns.ApplyVisual=function()error('synthetic failure')end
R.ApplySettings();assert(ns.suspended and S.error and not S.IsActive(),'failure safely stops shield without breaking other resources')
ns.ApplyVisual=visual;R.ApplySettings();assert(not S.error and not ns.suspended,'recovery resumes integration')
-- The unchanged legacy backend restores its saved estimate on reload.
lib.Enabled=false
cfg.epochTracking={guid='GUID-player',id=17,expires=expires,remaining=750,capacity=1000}
ns.ResetTracking();ns.Sync()
assert(ns.GetAbsorb()==750 and ns.capacity==1000,'saved same-aura remaining/capacity restored')
R.Preview(true);R.Preview(false);advance(.5)
assert(state.state.max==1000 and state.segments[16].epochFraction==0,'reload/preview exit preserves full capacity rather than filling a damaged shield')
ns.CombatLog(now,'SWING_DAMAGE','enemy','enemy',0,'GUID-player','Player',0,10,1,0,0,0,25)
assert(ns.GetAbsorb()==725 and cfg.epochTracking.remaining==725,'legacy absorbed damage subtraction and persistence retained')
cfg.epochTracking=nil;ns.ResetTracking();ns.Sync()
assert(ns.GetAbsorb()==nil,'unknown remaining absorb stays unknown')
lib.Enabled=true;ns.Sync();ns.OnChanged()
assert(not C_Timer and not PixelUtil and not texture.SetShown,'ClassicAPI shims are absent')
local compat=EpochModsStormscion.ClientCompat
GetCurrentResolution=function()return 2 end
GetScreenResolutions=function()return '1920x1080','2560 x 1440' end
near(compat.PixelToUIUnitFactor(),768/1440,'native resolution drives pixel sizing')
GetCurrentResolution,GetScreenResolutions=nil,nil
ns.ResetVisual()
shieldPresent=true;expires=now+30;effect[3]=800
ns.OnChanged()
advance(29.95)
assert(state.state.active and not state.state.expiring,'shield remains active before its deadline')
expires=now+30;ns.OnChanged();advance(.1)
assert(state.state.active and not state.state.expiring,'a recast replaces the prior expiry deadline')
advance(29.85)
assert(state.state.active and not state.state.expiring,'the refreshed shield keeps its full duration')
advance(.1)
assert(state.state.expiring and not state.text:IsShown(),'natural expiry starts the outro and clears the readout')
advance(.5)
assert(not state.state.active and not state.state.expiring,'the owned timer completes the outro')
assert(not ns.ownerFrames[1]:GetScript('OnUpdate'),'shield animation and timer driver sleeps after expiry')
assert(#nativeAnimations==2,'shield refreshes reuse the native expiry and outro animations')
settings.enabled=false;R.ApplySettings();assert(ns.suspended and not S.IsActive(),'Resources master disable stops shield')
assert(settings.parallelX==initialX and settings.parallelY==initialY and settings.parallelScale==initialScale,'group anchor/scale preserved')
assert(not SLASH_PRIESTSHIELDVISUAL1,'retired standalone commands are not registered')
print('Shield integration passes: real tracker/animations,20pills/fraction,color,geometry,swap,orientation,timers,refresh,break,exclusiveownership/fallback and settings')
]=]
assert(loadstring(prefix..body,'PSV Resources integration'))()
