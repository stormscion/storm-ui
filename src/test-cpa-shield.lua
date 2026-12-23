-- Actual ported PSV backend/compat/renderer under native-shaped mocks.
local f=assert(io.open('test-cpa-resource.lua'));local prefix=f:read('*a');f:close()
prefix=prefix:sub(1,assert(prefix:find('dofile(modulePath)',1,true))-1)
arg={arg[1]or'cpa-resource.lua',arg[2],arg[3],arg[4]}
local body=[=[
local function method(name,fn)frame[name]=fn;status[name]=fn end
method('SetParent',function(self,p)self.parent=p end)
method('GetScript',function(self,k)return self.scripts[k]end)
method('GetEffectiveScale',function(self)return self.scale*(self.parent and self.parent:GetEffectiveScale()or 1)end)
method('SetOrientation',function(self,v)self.orientation=v end)
method('GetPoint',function(self)return unpack(self.points)end)
font.SetFormattedText=function(self,format,...)self:SetText(string.format(format,...))end
font.SetJustifyV=noop
function font:GetText()return self.text end
EpochModsStormscion.CPA.Font=function(text,size,flags)text:SetFont('Fonts\\FRIZQT__.TTF',size,flags)end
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
if arg[4]then assert(loadfile(arg[4]))()end
local S=R.Shield;S.Apply()
if arg[3]=='--motion95-route'then
 local E,L,H=EpochModsStormscion,R.TimerLanes,R.HorizontalTimers
 local c=L.GetSettings()
 c.enabled=true;c.timerDisplayMode='essential';c.priorityBuffsV1=true
 for _,key in ipairs(L.keys)do c[key..'Source']=1 end
 c.otherOutsideSource=8
 c.otherOutsideItems={{type='spell',id=100,flash=false},{type='spell',id=101,flash=true}}
 local normalAura=UnitAura
 UnitAura=function(unit,index,filter)
  if filter=='HELPFUL'and index<=2 then
   local id=99+index
   return tostring(id),nil,'buff-icon',1,nil,10,now+10,'player',false,false,id
  end
  return normalAura(unit,index-(filter=='HELPFUL'and 2 or 0),filter)
 end
 R.ApplySettings()
 local slot=L.slots.otherOutside
 assert(slot.candidates[1] and slot.candidates[2],'both buffs are active')
 assert(slot.currentItem.id==101 and slot.fill.gate:IsVisible(),'Essential renders the first eligible active buff')
 c.timerDisplayMode='off'
 local wasReadout=L.IsReadout
 L.IsReadout=function(key)return key=='testReadout'or wasReadout and wasReadout(key)end
 c.testReadoutSource=8
 c.testReadoutItems={{type='timer',source=5},{type='timer',source=6}}
 local items=assert(L.GetItems('testReadout'))
 L.IsReadout=wasReadout
 local independent={bottom=true,key='testReadout',items=items,candidates={}}
 settings.shield.enabled=false
 settings.shield.shieldDurationVisual=false;settings.shield.weakenedSoulVisual=false
 R.ApplySettings()
 assert(not L.SelectListItem(independent,now,false),'independent readout waits for an actual aura')
 local function classify(id,harmful)
  L.ScanListAura(independent,{name=tostring(id),icon='buff-icon',duration=10,expires=now+10,own=true},id,harmful)
 end
 classify(6788,true)
 local selected,aura=L.SelectListItem(independent,now,false)
 assert(selected.source==6 and aura.id==6788,'active Weakened Soul readout ignores timer and shield switches')
 classify(17,false)
 selected,aura=L.SelectListItem(independent,now,false)
 assert(selected.source==5 and aura.id==17,'active shield readout retains its higher priority with the shield meter off')
 independent.bottom=nil
 assert(not L.SelectListItem(independent,now,false),'timer lane still honors global and shield visibility')

 R.Set('segmentCount',0)
 hp=maxhp*.5;R.HandleEvent('UNIT_HEALTH','player');advance(.3)
 local activity={}
 E.CountSample=function(key)activity[key]=(activity[key]or 0)+1 end
 hp=maxhp*.6;R.HandleEvent('UNIT_HEALTH','player')
 for _=1,29 do advance(1/144)end
 assert((activity.resourceLayouts or 0)<=1 and not activity.resourceAuraScans and not activity.resourceGeometry,
  'stationary timer lanes do not repeat their work while a meter moves')
 E.CountSample=nil

 method('SetShown',function(self,v)if v then self:Show()else self:Hide()end end)
 E.CPA.Color=function(color)return color[1],color[2],color[3],color[4]or 1 end
 CastingBarFrame=CreateFrame('StatusBar',nil,UIParent);CastingBarFrame:SetSize(195,13)
 UnitAttackSpeed=function()return 2 end
 UnitExists=function()return true end
 UnitCanAttack=function()return true end
 c.timerDisplayMode='all'
 c.otherOutsideSource=1;c.otherOutsideItems=nil
 c.sharedSource=8;c.sharedItems={{type='timer',source=2}}
 c.shieldFreeSource=8;c.shieldFreeItems={{type='timer',source=9}}
 c.otherInsideSource=8;c.otherInsideItems={{type='timer',source=10}}
 settings.horizontalTimers={castPlacement=3,playerSwingPlacement=3,targetSwingPlacement=3}
 R.ApplySettings()
 assert(L.RemoveSegment('health') and L.RemoveSegment('mana') and L.RemoveSegment('shield'))
 local function resourcesCast()
  local shown=0
  for _,m in pairs(R.meters)do if m.cast.gate:IsVisible()then shown=shown+1 end end
  return shown
 end
 local function swings()
  for _,unit in ipairs({'player','target'})do
   local other=unit=='player'and'target'or'player'
   R.Swings.HandleEvent(nil,'COMBAT_LOG_EVENT_UNFILTERED',now,'SWING_DAMAGE',UnitGUID(unit),unit,0,UnitGUID(other),other,0,25)
  end
 end
 cast={now,now+10};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal','Rank1',1)
 swings();advance(.1)
 assert(resourcesCast()==1 and CastingBarFrame:GetAlpha()==0,'Resources owns cast with all segments removed')
 assert(L.slots.shieldFree.fill.gate:IsVisible()and L.slots.otherInside.fill.gate:IsVisible(),'standalone player and target swings are visible')
 local cfg=settings.horizontalTimers
 cfg.castPlacement,cfg.playerSwingPlacement,cfg.targetSwingPlacement=2,2,2
 R.ApplySettings();swings();advance(.1)
 assert(resourcesCast()==0 and H.bars.cast:IsVisible()and CastingBarFrame:GetAlpha()==0,'Horizontal exclusively owns cast')
 assert(H.bars.playerSwing:IsVisible()and H.bars.targetSwing:IsVisible(),'Horizontal owns both swings')
 assert(not L.slots.shieldFree.host:IsVisible()and not L.slots.otherInside.host:IsVisible(),'Resources swing lanes are suppressed')
 cfg.castPlacement,cfg.playerSwingPlacement,cfg.targetSwingPlacement=1,1,1
 R.ApplySettings();advance(.1)
 assert(resourcesCast()==0 and not H.bars.cast:IsVisible()and CastingBarFrame:GetAlpha()==1,'Blizzard regains cast ownership')
 assert(not H.bars.playerSwing:IsVisible()and not H.bars.targetSwing:IsVisible()and not R.Swings.enabled,'off unsubscribes both swings')
 cfg.castPlacement=4
 R.ApplySettings();advance(.1)
 assert(resourcesCast()==0 and not H.bars.cast:IsVisible()and CastingBarFrame:GetAlpha()==0,'Hidden suppresses all cast owners')
 for _,f in ipairs(frames)do assert(not f.resourceTickInstalled,'hidden casting does not keep the Resources clock alive')end

 local old=settings
 local profile={};for key,value in pairs(settings)do profile[key]=value end
 profile.horizontalTimers={castPlacement=3,playerSwingPlacement=3,targetSwingPlacement=3}
 settings=profile;R.RebindProfile();R.ApplySettings();swings();advance(.1)
 assert(resourcesCast()==1 and CastingBarFrame:GetAlpha()==0 and not H.bars.cast:IsVisible(),'profile switch restores Resources ownership mid-cast')
 local form=1
 UnitClass=function()return'Druid','DRUID'end
 GetShapeshiftFormID=function()return form end
 GetShapeshiftForm=function()return form end
 c.hideCatSwing=true
 R.Swings.HandleEvent(nil,'UPDATE_SHAPESHIFT_FORM');R.HandleEvent('UPDATE_SHAPESHIFT_FORM');swings();advance(.05)
 assert(not L.slots.shieldFree.host:IsVisible()and L.slots.otherInside.fill.gate:IsVisible(),'Cat Form only suppresses player swing')
 form=3
 R.Swings.HandleEvent(nil,'UPDATE_SHAPESHIFT_FORM');R.HandleEvent('UPDATE_SHAPESHIFT_FORM');swings();advance(.05)
 assert(L.slots.shieldFree.fill.gate:IsVisible(),'leaving Cat Form restores player swing')

 settings=old;R.RebindProfile()
 UnitClass=function()return'Priest','PRIEST'end
 settings.shield.enabled=true;settings.shield.attach=2;settings.shield.outside=true
 settings.shield.displayMode=1
 R.ApplySettings();advance(.5)
 local visual=S.engine.TestState()
 assert(visual.root:IsVisible()and visual.root.points[2]==R.meters.mana.root,'separate shield renders alone and follows the new anchor')
 print('PASS: Essential priority, independent readouts, standalone timers, route ownership, form, profile and shield placement')
 return
end
if arg[3]=='--standalone-timers'then
 local L=R.TimerLanes
 local c=settings.lanes
 settings.shield.enabled=false
 settings.health.enabled=false;settings.health.previewRemoved=true
 settings.mana.enabled=false;settings.mana.previewRemoved=true
 settings.shield.previewRemoved=true
 settings.parallelX,settings.parallelY,settings.parallelScale=37,-48,.8
 c.enabled=true;c.priorityBuffsV1=true
 for _,key in ipairs(L.keys)do c[key..'Source']=1 end
 settings.horizontalTimers={castPlacement=3,playerSwingPlacement=3}
 UnitAttackSpeed=function()return 2 end
 local function previewItem(key)
  local model=L.GetLayout(true)
  for _,side in ipairs({'left','right'})do
   for _,item in ipairs(model[side].items)do if item.key==key then return item end end
  end
 end
 for _,count in ipairs({20,0})do
  settings.segmentCount=count
  local castKey=count==20 and'shieldFree'or'shared'
  local swingKey=count==20 and'shared'or'shieldFree'
  c[castKey..'Source']=2;c[castKey..'Items']=nil
  local swingItems={{type='timer',source=9}}
  c[swingKey..'Source']=8;c[swingKey..'Items']=swingItems
  c[castKey..'Custom']=true;c[castKey..'Color']={.2,.4,.8};c.castWidth=11;c.swingWidth=7
  assert(R.ApplySettings())
  assert(R.Preview(true))
  local castSlot,swingSlot=L.slots[castKey],L.slots[swingKey]
  local meter=castSlot.meter
  assert(castSlot.available and meter.cast.gate:IsVisible(),'cast preview survives removal of the segment meters')
  assert(swingSlot.fill.gate:IsVisible(),'swing preview appears without an observed swing or a segment')
  near(meter.cast.gate:GetValue(),.6,'cast preview fill')
  near(swingSlot.fill.gate:GetValue(),.65,'swing preview fill')
  assert(previewItem('shieldFree').previewVisible and previewItem('shared').previewVisible,'editor preview includes both independent timers')
  assert(not previewItem('health')and not previewItem('mana')and not previewItem('shield'),'removed meters stay out of the editor preview')
  assert(not R.Preview(false))
  assert(not meter.cast.gate:IsVisible()and not swingSlot.host:IsVisible(),'closing preview clears sample timers')

  cast={now,now+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal','Rank1',1)
  R.Swings.HandleEvent(nil,'COMBAT_LOG_EVENT_UNFILTERED',now,'SWING_DAMAGE','GUID-player','Player',0,'GUID-target','Target',0,25)
  now=now+.5;R.Tick(.5)
  assert(meter.cast.gate:IsVisible()and swingSlot.fill.gate:IsVisible(),'live cast and swing render with all meters disabled')
  near(meter.cast.gate:GetValue(),.25,'live cast progress')
  near(swingSlot.fill.gate:GetValue(),.25,'live swing progress')
  assert(meter.cast.width==11 and swingSlot.fill.width==7 and meter.cast.textures[1].color[3]==.8,'timer styling survives independent placement')
  cast=nil;R.HandleEvent('UNIT_SPELLCAST_INTERRUPTED','player','Heal','Rank1',1)
  R.Swings.HandleEvent(nil,'PLAYER_REGEN_ENABLED');now=now+1;R.Tick(1)
  assert(settings.parallelX==37 and settings.parallelY==-48 and settings.parallelScale==.8 and settings.segmentCount==count,'saved geometry survives preview and live routing')
  assert(c[castKey..'Source']==2 and c[swingKey..'Source']==8 and c[swingKey..'Items']==swingItems,'saved timer assignments survive preview and live routing')
 end
 settings.health.enabled=true
 c.sharedSource=1;c.shieldFreeSource=1
 c.placements={shared={segment='shield',edge=-1}}
 c.sharedSource=9
 assert(R.ApplySettings())
 local item=assert(previewItem('shared'))
 local slot=L.slots.shared
 near(item.position,slot.meter.geometry.offset+slot.offset,'editor and live layout use the same meter when a saved Shield binding has no shield')
 assert(slot.physicalOwner=='health'and c.placements.shared.segment=='shield','temporary placement keeps the saved Shield binding')
 local playerBarHidden=R.Swings.PlayerBarHidden
 R.Swings.PlayerBarHidden=function()return true end
 assert(not L.BarAllowed(9,nil,nil,'shared')and previewItem('shared').previewVisible,'editor samples ignore live swing suppression')
 R.Swings.PlayerBarHidden=playerBarHidden
 print('Resources standalone cast and swing passed in live mode and previews')
 return
end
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
