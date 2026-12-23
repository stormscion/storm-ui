-- Host controls and original-3.3.5 lifecycle.
function HUD.ReadoutMode(settings,kind)
 local mode=db.readoutFormat
 if mode~=2 and mode~=3 and mode~=5 then
  if settings.textMode==1 then return 1 end
  mode=settings.abbreviatedOnly~=false and 2 or settings.textMode
 end
 if kind=='mana' and selectedPowerType~=0 then return 2 end
 return mode
end
function HUD.FormatMeterValue(settings,current,percent,kind)
 local mode=HUD.ReadoutMode(settings,kind)
 local short=settings.abbreviatedOnly~=false or (not db.readoutFormat and mode==5)
 local m=meters[kind]
 local count=mode~=3 and current or nil
 local pct=(mode==3 or mode==4 or mode==5)and math.floor(percent)or nil
 if m and m.formatMode==mode and m.formatShort==short and m.formatCurrent==count and m.formatPercent==pct then return m.formattedValue end
 local value
 if mode==3 then value=string.format('%d%%',pct)
 else
  value=short and AbbreviateNumbers(current)or string.format('%d',current)
  if pct then value=string.format('%s\n%d%%',value,pct)end
 end
 if m then
  m.formatMode,m.formatShort,m.formatCurrent,m.formatPercent=mode,short,count,pct
  m.formattedValue=value
 end
 return value
end
do
 local function cacheReadout(text)
  local setText=text.SetText
  text.SetText=function(self,value)
   if self.resourceTextValue==value then return end
   self.resourceTextValue=value
   if E.CountSample then E.CountSample('resourceTextWrites')end
   setText(self,value)
  end
 end
 local createMeter=CreateMeter
 CreateMeter=function(kind)
  createMeter(kind)
  local m=meters[kind]
  cacheReadout(m.text);cacheReadout(m.alertText)
 end
 local layoutRibbon=LayoutRibbon
 LayoutRibbon=function(m,...)
  if m.geometry and E.CountSample then E.CountSample('resourceGeometry')end
  return layoutRibbon(m,...)
 end
end
local function scanSpiritText()
 local s=db.mana
 if not db.enabled or not s.enabled or not s.textEnabled or s.spiritTapText==false or HUD.ReadoutMode(s,'mana')==1 then return end
 if E.CountSample then E.CountSample('resourceAuraScans')end
 HUD.ScanSpiritText()
end
local sourceInit=Init
local function compactLayout()
 db.parallelX=0;db.parallelY=0;db.parallelDistance=320;db.parallelDirection=2
 db.parallelScale=.55;db.parallelSpacing=9;db.parallelCurvature=1.4
 db.parallelHorizontal=false;db.parallelSwapped=true
 for _,kind in ipairs({'health','mana'})do db[kind].height=11.25;db[kind].width=28 end
end
Init=function()
 sourceInit()
 if db.statusIcons==nil then db.statusIcons=true end
 if db.statusIconSquares==nil then db.statusIconSquares=false end
 if db.mana.spiritTapText==nil then db.mana.spiritTapText=true end
 if db.mana.showOnEnemyTarget==nil then db.mana.showOnEnemyTarget=true end
 if db.manaSpiritWidth==nil then db.manaSpiritWidth=4 end
 if db.manaRuleWidth==nil then db.manaRuleWidth=2 end
 if db.manaSpiritColor==nil then db.manaSpiritColor={.65,.45,1} end
 if db.manaRuleColor==nil then db.manaRuleColor={1,.35,.75} end
 if db.healPrediction==nil then db.healPrediction=true end
 if db.healPredictionOpacity==nil then db.healPredictionOpacity=35 end
 if db.castTrailLength==nil then db.castTrailLength=18 end
 if db.segmentAnimation==nil then db.segmentAnimation=true end
 if db.segmentTint==nil then db.segmentTint=true end
 if db.segmentTintStrength==nil then db.segmentTintStrength=28 end
 if not db.cpaGrayTrackV1 then
  db.castBackgroundOpacity=35;db.castEndMarker=false;db.cpaGrayTrackV1=true
 end
 if db.segmentGapPixels==nil then db.segmentGapPixels=2 end
 if db.segmentEndGlimmer==nil then db.segmentEndGlimmer=false end
 if db.segmentThicknessPixels==nil then db.segmentThicknessPixels=1 end
 for _,kind in ipairs({'health','mana'})do if db[kind].abbreviatedOnly==nil then db[kind].abbreviatedOnly=true end end
 if not db.cpaPsvCountV1 then
  db.segmentCount=20;db.parallelSpacing=9;db.health.spacing=9;db.mana.spacing=9
  db.cpaPsvCountV1=true
 end
 if not db.cpaPillGapBalanceV1 then
  if db.segmentGapPixels==3 then db.segmentGapPixels=2 end
  db.cpaPillGapBalanceV1=true
 end
 if not db.cpaBlizzardCastColorsV1 then
  db.castColor={1,.7,0,1};db.castBackgroundOpacity=50;db.cpaBlizzardCastColorsV1=true
 end
 if not db.cpaShieldPolishV1 then
  if db.parallelCurvature==1 then db.parallelCurvature=1.4 end
  for _,kind in ipairs({'health','mana'})do
   local s=db[kind]
   if s.width==24 and s.height==6 then s.width=28;s.height=11.25 end
   if s.textScale==80 and s.fontSize==14 then s.textScale=100 end
   s.outline=3
   if s.textColorMode==1 then
    s.textColorMode=2;s.textInherit=false
    s.textColor=kind=='health'and{.55,1,.65,1}or{.55,.8,1,1}
   end
  end
  db.cpaShieldPolishV1=true
 end
 -- One shared mode; retain every custom picker value for later use.
 if db.statusTextInherit==nil then db.statusTextInherit=true end
 if db.statusTextAuraTint==nil then db.statusTextAuraTint=false end
 for _,kind in ipairs({'health','mana'})do
  db[kind].textColorMode=db.statusTextInherit and 1 or 2
  db[kind].textInherit=not not db.statusTextInherit
 end
end
local retiredLayoutKeys={layoutStyle=true,parallel=true,parallelOpposite=true,moveTogether=true,sharedScale=true,cpaCompactDefaultsV1=true,cpaManaLeftV1=true}
local retiredMeterKeys={x=true,y=true,scale=true,spacing=true,curvature=true,horizontal=true,mirror=true}
local function cleanLayout(s)
 if type(s)~='table'then return end
 for key in pairs(retiredLayoutKeys)do s[key]=nil end
 for _,kind in ipairs({'health','mana'})do if type(s[kind])=='table'then for key in pairs(retiredMeterKeys)do s[kind][key]=nil end end end
end
local selectedInit=Init
Init=function()
 selectedInit();cleanLayout(db)
 local profile=EpochModsStormscionDB and EpochModsStormscionDB.defaultProfile
 if profile then cleanLayout(profile.resources)end
end
HUD.meters=meters
HUD.source='Recovered ResourceHUD.lua (2026-11-17 stage); latest HUD SavedVariables unavailable'
-- Profiles replace settings in place. Rehydrate omitted defaults before the
-- next layout without rebuilding the existing meters or event driver.
function HUD.RebindProfile()db=nil end
HUD.GetSettings=function()Init();return db end
HUD.Get=function(path)
 Init();local p,k=path:match('^([^.]+)%.(.+)$')
 if path=='readoutFormat'then
  local mode=HUD.ReadoutMode(db.health)
  if mode==4 then return 5 end
  if mode==3 or mode==5 then return mode end
  return 2
 end
 if p then return db[p]and db[p][k]end;return SharedValue(path)
end
local pendingApply=false
local applySource=HUD.Apply
local displayRoot,displaySuspended,layoutSuspended
local syncDeathVisibility
local deathRefresh={}
local castEvents={generation=0}
local lastMana,lastSuccess=casterMana()or 0,-100
local function blocksResourceCast()
 local h=HUD.HorizontalTimers
 return h and (h.BlocksResources and h.BlocksResources(2)or h.Replaces(2))
end
local function cancelCastCompletion()
 local task=castEvents.completion
 if not task then return end
 castEvents.completion=nil
 for i=#queue,1,-1 do
  if queue[i]==task then table.remove(queue,i);return end
 end
end
do
 local refreshCast=RefreshCast
 local scheduleCastCompletion=ScheduleCastCompletion
 ScheduleCastCompletion=function()
  cancelCastCompletion()
  -- The source scheduler appends one completion to the shared queue.
  local index=#queue+1
  scheduleCastCompletion()
  castEvents.completion=queue[index]
 end
 RefreshCast=function(forceStop)
  if blocksResourceCast() and (castPending or HUD.CastFX.result)then
   castPending=false;castScheduleSerial=castScheduleSerial+1;HUD.CastFX.expectedEnd=nil
   castEvents.active=nil;castEvents.generation=castEvents.generation+1
   cancelCastCompletion()
   ClearCastFlash()
  end
  refreshCast(forceStop)
 end
end
local function stopRuntime()
 if not runtime.resourceTickInstalled then return end
 runtime.resourceTickInstalled=nil
 runtime.resourceServicePending,runtime.resourceServiceActive=nil,nil
 runtime:SetScript('OnUpdate',nil)
end
local function resetDisplayWork()
 castEvents.active=nil;castEvents.deferred=nil;castEvents.generation=castEvents.generation+1
 castEvents.completion=nil
 castPending=false;castScheduleSerial=castScheduleSerial+1;HUD.CastFX.expectedEnd=nil
 ClearCastFlash();StopTimers();HUD.ClearSegmentAnimations()
 for i=#queue,1,-1 do queue[i]=nil end
 for gate in pairs(activeGates)do activeGates[gate]=nil end
 for _,m in pairs(meters)do
  m.visibilityFade=nil;m.visibilityInitialized=nil;m.spiritTextPulseStarted=nil
  HUD.SetLowSegmentWarning(m,false);HUD.SyncSegmentWarning(m);m.alertAnimation:Stop();m.handle:Hide()
 end
 stopRuntime()
end
function HUD.VisualParent()
 if not displayRoot then displayRoot=CreateFrame('Frame',nil,UIParent);shown(displayRoot,not displaySuspended)end
 return displayRoot
end
function HUD.IsLayoutSuspended()return not not layoutSuspended end
function HUD.IsDisplaySuspended()return not not(displaySuspended or layoutSuspended)end
do
local lifecycle={PLAYER_ENTERING_WORLD=true,PLAYER_DEAD=true,PLAYER_ALIVE=true,PLAYER_UNGHOST=true,
 UNIT_FLAGS=true,UNIT_HEALTH=true}
local targetEvents={UNIT_FACTION=true,UNIT_FLAGS=true,UNIT_HEALTH=true}
local targetRegistered
local function syncResourceEvents()
 local mode=db.enabled and(layoutSuspended and'lifecycle'or'active')or'off'
 local watchTarget=mode=='active' and db.mana.showOnEnemyTarget~=false
 if eventsEnabled==mode and targetRegistered==watchTarget then return end
 local old,oldWatchTarget=eventsEnabled,targetRegistered
 eventsEnabled,targetRegistered=mode,watchTarget
 for _,event in ipairs(resourceEvents)do
  local wanted=mode=='active'or(mode=='lifecycle'and lifecycle[event])
  local registered=old=='active'or(old=='lifecycle'and lifecycle[event])
  local targetChanged=targetEvents[event] and oldWatchTarget~=watchTarget
  if registered and (not wanted or targetChanged)then events:UnregisterEvent(event)end
  if wanted and (not registered or targetChanged)then
   if watchTarget and targetEvents[event]then events:RegisterUnitEvent(event,'player','target')
   elseif event:sub(1,5)=='UNIT_'then events:RegisterUnitEvent(event,'player')
   else events:RegisterEvent(event)end
  end
 end
end
function HUD.ApplySettings(reason)
 syncDeathVisibility()
 if InCombatLockdown()and reason~=deathRefresh then pendingApply=true;runtime:RegisterEvent('PLAYER_REGEN_ENABLED');HUD.status='pending after combat';return false,'Settings will apply after combat.'end
 Init()
 local wasLayoutSuspended=layoutSuspended
 layoutSuspended=db.enabled and db.layoutHidden and not preview and not unlocked
 syncResourceEvents()
 if displayRoot or db.layoutHidden then HUD.VisualParent():SetAlpha(db.layoutHidden and 0 or 1)end
 if layoutSuspended then
  HUD.AuraColors.Configure()
  if not wasLayoutSuspended then
   resetDisplayWork();HUD.ClearHealPrediction()
   if HUD.Shield then HUD.Shield.Suspend()end
   if HUD.Swings then HUD.Swings.Configure()end
   if HUD.ComboPoints then HUD.ComboPoints.Configure()end
  end
  if reason~=deathRefresh then pendingApply=false;runtime:UnregisterEvent('PLAYER_REGEN_ENABLED')end
  HUD.status=displaySuspended and'hidden while dead'or'hidden by layout'
  return true
 end
 HUD.SyncPowerType();HUD.RefreshEnemyTarget();for _,kind in ipairs({'health','mana'})do db[kind].textInherit=db[kind].textColorMode==1 end
 if displaySuspended or not db.enabled then
  HUD.AuraColors.Configure()
  applySource()
  if not db.enabled then
   HUD.TickSpiritText(GetTime())
   resetDisplayWork();HUD.UpdateStatusIcons(true);HUD.UpdateHealPrediction()
  end
  stopRuntime()
  if reason~=deathRefresh then pendingApply=false;runtime:UnregisterEvent('PLAYER_REGEN_ENABLED')end
  HUD.status=db.enabled and'hidden while dead'or'disabled'
  return true
 end
 HUD.ClearSegmentAnimations()
 scanSpiritText()
 HUD.AuraColors.Configure()
 if E.CountSample then E.CountSample('resourceLayouts')end
 applySource()
 if wasLayoutSuspended then
  lastMana,lastSuccess=casterMana()or 0,-100
  local name,_,_,channel=HUD.ReadActiveCast()
  if name then
   castEvents.Begin(channel and'UNIT_SPELLCAST_CHANNEL_START'or'UNIT_SPELLCAST_START',name)
   castPending=true;RefreshCast();ScheduleCastCompletion()
  end
 end
 HUD.AuraColors.Paint(true)
 HUD.UpdateStatusIcons(true)
 HUD.UpdateHealPrediction()
 HUD.TickSpiritText(GetTime())
 for container in pairs(containers)do scanContainer(container)end
 for stroke in pairs(strokes)do DrawRibbonStroke(stroke)end
 if db.enabled then HUD.CastFX.Tick(GetTime())end
 if wakeRuntime then wakeRuntime()end
 if reason~=deathRefresh then pendingApply=false;runtime:UnregisterEvent('PLAYER_REGEN_ENABLED')end
 HUD.status=db.enabled and'active'or'disabled'
 return true
end
end
HUD.Apply=HUD.ApplySettings
HUD.Set=function(path,value,defer)
 Init();local p,k=path:match('^([^.]+)%.(.+)$')
 if retiredLayoutKeys[path]or((p=='health'or p=='mana')and retiredMeterKeys[k])then return false,'Only linked opposite-facing meters are supported.'end
 if p and type(db[p])=='table'then db[p][k]=value else SetShared(path,value)end
 if defer then return true end
 return HUD.ApplySettings()
end
function HUD.Preview(value)
 Init();if InCombatLockdown()and value~=false then return false end
 preview=value==nil and not preview or not not value
 HUD.ApplySettings();return preview
end
function HUD.SetUnlocked(value)
 Init();if InCombatLockdown()and value then return false end
 unlocked=not not value;HUD.ApplySettings()
 if unlocked and E.PaintMover then
  for _,meter in pairs(meters)do if meter.handle then E.PaintMover(meter.handle,nil,'resources')end end
 end
 return unlocked
end
function HUD.IsUnlocked()return not not unlocked end
function HUD.ResetPositions()
 Init();compactLayout()
 for _,kind in ipairs({'health','mana'})do for _,key in ipairs({'reverse','textX','textY'})do db[kind][key]=defaults[key]end end
 return HUD.ApplySettings()
end
local schema={version=3,collapsibleSections=true,sections={}}
local function section(title,id)local v={title=title,id=id,fields={}};schema.sections[#schema.sections+1]=v;return v.fields end
local function field(list,key,label,kind,min,max,step,options)
 local f={key=key,label=label,type=kind,min=min,max=max,step=step,options=options};list[#list+1]=f;return f
end
local list=section('Healing prediction','prediction')
field(list,'healPrediction','Incoming healing on health pills','toggle')
field(list,'healPredictionOpacity','Incoming-heal opacity (%)','range',5,80,5)
list=section('Status text colors','status_text')
field(list,'statusTextInherit','Inherit each segment color','toggle')
local auraTint=field(list,'statusTextAuraTint','Apply spell tints to meter values','toggle')
auraTint.default=false
auraTint.tooltip='Health, power and shield values use their meter color while a configured buff or debuff tint is active. Your normal text colors return when the tint ends.'
for _,kind in ipairs({'health','mana','shield'})do
 local f=field(list,kind..'.textColor',kind:gsub('^%l',string.upper)..' custom text color','color')
 f.visibleWhen={key='statusTextInherit',equals=false}
end
list=section('Layout','layout')
for _,v in ipairs({{'parallelHorizontal','Horizontal pair'},{'segmentAnimation','Smooth resource gains / losses'},{'segmentTint','Tint resource gains / losses'}})do field(list,v[1],v[2],'toggle')end
field(list,'segmentTintStrength','Transition tint strength (%)','range',0,50,2)
field(list,'parallelDirection','Primary curve direction','select',nil,nil,nil,{'Left / above','Right / below'})
for _,v in ipairs({{'parallelCurvature','Both meters curvature',0,4,.05},{'parallelDistance','Distance between meters',4,600,1},
 {'parallelSpacing','Both meters segment spacing',4,24,.5},{'parallelScale','Group scale',.4,2.5,.05},
 {'parallelX','Group X',-2000,2000,1},{'parallelY','Group Y',-1200,1200,1},
 {'segmentCount','Segments per meter',0,32,1},{'segmentGapPixels','Pill gap (screen px)',0,6,1},{'segmentThicknessPixels','Extra pill thickness (px)',0,3,.5}})do field(list,v[1],v[2],'range',v[3],v[4],v[5])end
list=section('Opacity and timer lines','visibility')
for _,v in ipairs({{'oocFade','Fade outside combat'},{'timerLines','Enable timer lines'},
 {'health.renewLine','Renew line'},
 {'health.shieldFade','Dim health while shielded'},{'health.lowHealthOpacity','Full opacity at or below 25% health'}})do field(list,v[1],v[2],'toggle')end
field(list,'oocOpacity','Out-of-combat opacity','range',0,100,5)
list=section('Curved cast line','cast')
for _,v in ipairs({{'castEnabled','Show cast line'},{'castResultFlash','Flash cast result'},{'castSpark','Show moving spark'}})do field(list,v[1],v[2],'toggle')end
field(list,'castLocation','Attach to','select',nil,nil,nil,{'Health','Mana'})
field(list,'castSide','Cast line side','select',nil,nil,nil,{'Inside','Outside'})
field(list,'castColor','Cast color / opacity','color')
for _,v in ipairs({{'castWidth','Cast width',3,20,.5},
 {'castBackgroundOpacity','Gray backdrop opacity',0,100,5}})do field(list,v[1],v[2],'range',v[3],v[4],v[5])end
for _,kind in ipairs({'health','mana'})do
 local prefix=kind..'.';list=section(kind=='health'and'Health meter'or'Mana meter',kind)
 if kind=='mana'then field(list,'manaTimerSide','Timer lines side','select',nil,nil,nil,{'Inside','Outside'})end
 for _,v in ipairs({{'enabled','Enable meter'},{'reverse','Reverse fill direction'},
  {'textEnabled','Show readout'},{'abbreviatedOnly','Abbreviated value only'},{'lowAlert','Low-resource warning'},{'lowFlash','Flash warning text and segments'}})do field(list,prefix..v[1],v[2],'toggle')end
 local visibility=field(list,prefix..'visibility','Visibility','select',nil,nil,nil,kind=='health'and{'Always','In combat','In combat or below full'}or{'Always','In combat','In combat or below full','Hide full / fade idle'})
 if kind=='mana'then visibility.tooltip='Hide full / fade idle hides the bar at full power and fades it outside combat while below full.'end
 field(list,prefix..'style','Segment style','select',nil,nil,nil,styles)
 for _,v in ipairs({{'color','Fill color / opacity'},{'background','Empty color / opacity'},{'lowColor','Warning color / opacity'}})do field(list,prefix..v[1],v[2],'color')end
 for _,v in ipairs({{'width','Segment width',8,60,1},
  {'height','Segment height',3,24,.25},
  {'fontSize','Font size',8,40,1},{'textScale','Text scale percent',40,200,5},{'textX','Text X',-300,300,1},
  {'textY','Text Y',-300,300,1},{'flashMinimum','Flash minimum opacity',40,95,5}})do field(list,prefix..v[1],v[2],'range',v[3],v[4],v[5])end
 field(list,prefix..'textMode','Readout','select',nil,nil,nil,{'Hidden','Current value','Percentage','Value + percentage','Abbreviated value above percent'})
 field(list,prefix..'outline','Outline','select',nil,nil,nil,{'None','Outline','Thick outline'})
end
list=section('Mana: Five-second rule','five_second_rule')
field(list,'mana.fiveSecondLine','Show five-second-rule line','toggle')
field(list,'manaRuleWidth','Line width','range',1,20,.5)
field(list,'manaRuleColor','Line color','color')
field(list,'manaRuleOpacity','Line opacity (%)','range',0,100,5)
list=section('Mana: Spirit Tap','spirit_tap')
field(list,'mana.spiritTapLine','Show Spirit Tap line','toggle')
field(list,'manaSpiritWidth','Line width','range',1,20,.5)
field(list,'manaSpiritColor','Line color','color')
field(list,'manaSpiritOpacity','Line opacity (%)','range',0,100,5)
field(list,'mana.spiritTapText','Pink-magenta readout / mana-tick pulse','toggle')
-- Keep only active controls for the linked opposite-facing pair.
for _,s in ipairs(schema.sections)do for _,f in ipairs(s.fields)do
 local kind,key=f.key:match('^(health)%.(.+)$')
 if not kind then kind,key=f.key:match('^(mana)%.(.+)$')end
 if key=='textMode'then f.visibleWhen={key=kind..'.abbreviatedOnly',equals=false}end
end end
schema.actions={{label='Preview',method='Preview'},{label='Unlock meters',method='SetUnlocked'},
 {label='Swap health / mana',method='SwapSides'},{label='Reset layout',method='ResetPositions'}}
-- Layout is the first expandable section, after the always-visible actions.
for i,v in ipairs(schema.sections)do if v.id=='layout'then table.remove(schema.sections,i);table.insert(schema.sections,1,v);break end end
schema.note='Linked opposite-facing meters. Shared controls move, scale and curve both meters; appearance and timers remain individually configurable.'
E.CPA.schemas.resources=schema;HUD.schema=schema
local elapsed=0
local function tick(_,dt,manual)
 if HUD.IsDisplaySuspended()or not db or not db.enabled then stopRuntime();return end
 local now
 local continuous,predictionTicked=false,false
 if HUD.ContinuousSegmentsMoving()then
  now=GetTime()
  continuous=HUD.TickContinuousSegments(now)
  if meters.health.continuous then
   predictionTicked=true
   continuous=HUD.TickHealPrediction(now)or continuous
  end
 end
 if not (manual or runtime.resourceServicePending or runtime.resourceServiceActive)then
  if not continuous then stopRuntime()end
  return
 end
 -- Cast motion/result effects follow every rendered frame; idle work sleeps.
 local casting=castPending or HUD.CastFX.result or(HUD.TimerLanes and HUD.TimerLanes.swingAnimating)
 for _,m in pairs(meters)do if m.cast.active then casting=true;break end end
 local cadence=casting and 0 or((next(HUD.segmentAnimations)or HUD.AuraColors.Animating()or(HUD.MergedShield and HUD.MergedShield.animating)or(meters.health and meters.health.visibilityFade)or(meters.mana and meters.mana.visibilityFade)or(meters.mana and meters.mana.spiritTextPulseStarted))and .016 or .03)
 elapsed=elapsed+dt;if elapsed<cadence then return end;elapsed=0
 now=now or GetTime()
 runtime.resourceServicePending=nil
 for n=#queue,1,-1 do local task=queue[n];if task and task[1]<=now then table.remove(queue,n);task[2]()end end
 if not castPending then cancelCastCompletion()end
 local alive=#queue>0
 if db and db.enabled then
  for gate in pairs(activeGates)do
   local d=gate.resourceDuration
   if d and gate:IsShown()then
    local progress=math.max(0,math.min(1,(now-d.start)/math.max(.00001,d.length)))
    gate:SetValue(gate.resourceDirection==1 and 1-progress or progress)
    if progress>=1 then activeGates[gate]=nil else alive=true end
   else activeGates[gate]=nil end
  end
  for frame,pulse in pairs(pulses)do
   if E.ReducedMotion and E.ReducedMotion()then pulse:Stop();frame:SetAlpha(1)
   elseif frame:IsVisible()and frame:GetParent():GetAlpha()>0 then
    local t=((now-pulse.started)/1.05)%2;if t>1 then t=2-t end
    t=t*t*(3-2*t);frame:SetAlpha(1-(1-pulse.minimum)*t);alive=true
   end
  end
  -- SetValue crops its ribbons synchronously; layout changes redraw in Layout.
 end
 if db and HUD.CastFX.Tick(now)then alive=true end
 if db and HUD.TickVisibility(now)then alive=true end
 if db and HUD.AuraColors.Tick(now)then alive=true end
 if db and HUD.TickSegments(now)then alive=true end
 if db and HUD.TickLowSegmentWarnings(now)then alive=true end
 if db and not predictionTicked and HUD.TickHealPrediction(now)then alive=true end
 if HUD.MergedShield and HUD.MergedShield.Tick(now)then alive=true end
 if db and HUD.TickSpiritText(now)then alive=true end
 if HUD.TimerLanes and HUD.TimerLanes.Tick(now)then alive=true end
 if HUD.Shield and HUD.Shield.TickWarning and HUD.Shield.TickWarning(now)then alive=true end
 runtime.resourceServiceActive=alive
 if not (alive or continuous or runtime.resourceServicePending)then stopRuntime()end
end
wakeRuntime=function(continuousOnly)
 if HUD.IsDisplaySuspended()or not db or not db.enabled then return end
 if not continuousOnly then runtime.resourceServicePending=true end
 if runtime.resourceTickInstalled then return end
 elapsed=0
 runtime.resourceTickInstalled=true
 runtime:SetScript('OnUpdate',tick)
end
HUD.Tick=function(dt)tick(runtime,dt or .03,true)end
runtime:SetScript('OnEvent',function()if pendingApply then HUD.ApplySettings()end end)
events=CreateFrame('Frame');HUD.events=events
events:RegisterEvent('PLAYER_LOGIN')
function castEvents.Running()
 for index=1,2 do
  local api=index==1 and nativeUnitCastingInfo or nativeUnitChannelInfo
  if api then
   local name,_,_,_,_,ending=api('player')
   if name and (not ending or ending/1000>GetTime())then return true end
  end
 end
 return false
end
function castEvents.Begin(event,spellName,lineID)
 castEvents.generation=castEvents.generation+1
 local nativeName,_,_,_,_,_,_,nativeID
 if event=='UNIT_SPELLCAST_START'and nativeUnitCastingInfo then
  nativeName,_,_,_,_,_,_,nativeID=nativeUnitCastingInfo('player')
 end
 castEvents.active={name=spellName or nativeName,id=lineID and lineID~=0 and lineID or nativeID,
  channel=event=='UNIT_SPELLCAST_CHANNEL_START'}
end
function castEvents.Accept(event,unit,spellName,rank,lineID)
 local terminal=event=='UNIT_SPELLCAST_FAILED'or event=='UNIT_SPELLCAST_INTERRUPTED'
  or event=='UNIT_SPELLCAST_STOP'or event=='UNIT_SPELLCAST_CHANNEL_STOP'
 if not terminal then return true end
 local active=castEvents.active
 if active then
  if event=='UNIT_SPELLCAST_STOP'and active.channel then return false end
  if event=='UNIT_SPELLCAST_CHANNEL_STOP'and not active.channel then return false end
  if lineID and lineID~=0 and active.id and active.id~=0 then
   if lineID~=active.id then return false end
  elseif spellName and active.name and spellName~=active.name then return false end
 end
 if not castEvents.Running()then return true end
 -- A rejected cast attempt must not end the cast already on screen. Some
 -- clients clear casting info just after a genuine terminal event, so confirm
 -- that transition once on the next tick. A new cast invalidates this callback.
 local generation=castEvents.generation
 if castEvents.deferred~=generation then
  castEvents.deferred=generation
  after(.04,function()
   if castEvents.deferred==generation then castEvents.deferred=nil end
   if generation~=castEvents.generation or not castPending or castEvents.Running()then return end
   HUD.HandleEvent(event,unit,spellName,rank,lineID)
  end)
 end
 return false
end
syncDeathVisibility=function()
 local dead=UnitIsDeadOrGhost and UnitIsDeadOrGhost('player')
 local suppress=not preview and not not dead
 if suppress==not not displaySuspended then return false end
 displaySuspended=suppress
 if displayRoot then shown(displayRoot,not suppress)end
 lastMana,lastSuccess=casterMana()or 0,-100
 if suppress then
  unlocked=false
  resetDisplayWork()
  if HUD.Shield then HUD.Shield.Suspend()end
  if HUD.Swings then HUD.Swings.Configure()end
  if HUD.ComboPoints then HUD.ComboPoints.Configure()end
 end
 return true
end
local function eventHandler(_,event,unit,spellName,rank,lineID,spellID)
 if event=='PLAYER_LOGIN'then events:UnregisterEvent(event);lastMana=casterMana()or 0;HUD.ApplySettings();return end
 if not db or not db.enabled then return end
 if event=='PLAYER_DEAD'or event=='PLAYER_ALIVE'or event=='PLAYER_UNGHOST'or event=='PLAYER_ENTERING_WORLD'
  or(unit=='player'and(event=='UNIT_FLAGS'or event=='UNIT_HEALTH'))then
  if syncDeathVisibility()then
   if displaySuspended then HUD.status='hidden while dead'
   else HUD.ApplySettings(deathRefresh)end
   return
  end
 end
 if HUD.IsDisplaySuspended()then return end
 if event=='PLAYER_REGEN_ENABLED'and HUD.Shield and HUD.Shield.pendingLoad then HUD.Shield.Apply()end
 if (event=='PLAYER_REGEN_ENABLED'or event=='PLAYER_REGEN_DISABLED')and HUD.TimerLanes and HUD.TimerLanes.enabled and HUD.TimerLanes.SyncPowerTickers then
  HUD.TimerLanes.SyncPowerTickers(true)
 end
 if unit=='target'and(event=='UNIT_FACTION'or event=='UNIT_FLAGS'or event=='UNIT_HEALTH')then
  if event~='UNIT_HEALTH'or(HUD.enemyTarget and UnitIsDeadOrGhost and UnitIsDeadOrGhost('target'))then
   if HUD.RefreshEnemyTarget()then Update('mana');wakeRuntime()end
  end
  return
 end
 if event:sub(1,5)=='UNIT_'and unit~='player'then return end
 if event=='PLAYER_TARGET_CHANGED'or event=='PLAYER_ENTERING_WORLD'then HUD.RefreshEnemyTarget()end
 local powerEvent=event=='UNIT_DISPLAYPOWER'or event=='UPDATE_SHAPESHIFT_FORM'or event=='PLAYER_ENTERING_WORLD'
 local powerChanged
 if powerEvent or event=='UNIT_AURA'and HUD.AuraColors.WatchesPower()then powerChanged=HUD.SyncPowerType()end
 if powerEvent or powerChanged then
  if powerChanged and powerEvent then HUD.AuraColors.EndScan(true)end
  HUD.ApplyPowerColor()
  if E.RefreshResourceEditor and E.configWindow and E.configWindow:IsShown()then E.RefreshResourceEditor()end
 end
 if event:sub(1,15)=='UNIT_SPELLCAST_' and blocksResourceCast()then
  if event=='UNIT_SPELLCAST_SUCCEEDED'then lastSuccess=GetTime();StartFiveSecond(spellName,rank,spellID)end
  return
 end
 if event=='UNIT_SPELLCAST_START'or event=='UNIT_SPELLCAST_CHANNEL_START'then castEvents.Begin(event,spellName,lineID)end
 if not castEvents.Accept(event,unit,spellName,rank,lineID)then return end
 HUD.CastFX.HandleEvent(event)
 if event=='UNIT_SPELLCAST_SUCCEEDED'then
  lastSuccess=GetTime();StartFiveSecond(spellName,rank,spellID)
  if not(nativeUnitChannelInfo and nativeUnitChannelInfo('player'))then
   FlashCastResult(false)
   castPending=false;castScheduleSerial=castScheduleSerial+1
  end
  RefreshCast()
 elseif event=='UNIT_SPELLCAST_INTERRUPTED'then
  FlashCastResult(true);castPending=false;castScheduleSerial=castScheduleSerial+1;RefreshCast()
 elseif event=='UNIT_SPELLCAST_START'or event=='UNIT_SPELLCAST_CHANNEL_START'then
  castPending=true;ClearCastFlash();RefreshCast();ScheduleCastCompletion()
 elseif event=='UNIT_SPELLCAST_FAILED'then
  FlashCastResult(true)
  castPending=false;castScheduleSerial=castScheduleSerial+1;RefreshCast()
 elseif event=='UNIT_SPELLCAST_DELAYED'or event=='UNIT_SPELLCAST_CHANNEL_UPDATE'then RefreshCast();ScheduleCastCompletion()
 elseif event:sub(1,15)=='UNIT_SPELLCAST_'then RefreshCast()
 elseif event=='UNIT_AURA'then
  if not (HUD.TimerLanes and HUD.TimerLanes.RefreshAuras())then
   if E.CountSample and E.ConditionalColors.HasRules()then E.CountSample('resourceAuraScans')end
   HUD.AuraColors.Scan()
  end
  HUD.UpdateStatusIcons(true)
  scanSpiritText()
  for c in pairs(containers)do scanContainer(c)end
  Update('health');Update('mana')
 elseif event=='UNIT_HEALTH'or event=='UNIT_MAXHEALTH'then
  if not db.health.enabled then return end
  Update('health');HUD.UpdateHealPrediction(true)
 else
  if event=='UNIT_MANA'then
   local value=casterMana()or 0
   if value<lastMana and GetTime()-lastSuccess<.3 then StartFiveSecond(false)end
   if selectedPowerType==0 then HUD.SpiritManaTick(value,lastMana)end
   lastMana=value
  end
  if event=='PLAYER_REGEN_DISABLED'and unlocked then
   unlocked=false
   if db.layoutHidden then HUD.ApplySettings(deathRefresh)else applySource()end
  else Update('health');Update('mana');if event=='PLAYER_ENTERING_WORLD'then
   HUD.UpdateHealPrediction();RefreshCast();if HUD.TimerLanes then HUD.TimerLanes.RefreshAuras()end
  end end
 end
 wakeRuntime()
end
events:SetScript('OnEvent',eventHandler)
HUD.HandleEvent=function(...)eventHandler(events,...)end
if E.CPA.RegisterModule then E.CPA.RegisterModule('resources',HUD,schema)end

-- Narrow rendering/timing bridge for configurable lanes; no global API hooks.
function HUD.ReadActiveCast()
 for i=1,2 do
  local api=nativeUnitCastingInfo
  if i==2 then api=nativeUnitChannelInfo end
  if api then
   local name,rank,_,icon,starts,ends=api('player')
   if name and type(starts)=='number'and type(ends)=='number'and ends>starts then
    return name,starts/1000,ends/1000,i==2,type(rank)=='string'and rank:match('%d+')or nil,icon
   end
  end
 end
end
HUD.LaneAPI={Create=RibbonGate,Layout=LayoutRibbon,Draw=DrawRibbonStroke,
 CastRunning=function()
  local fx=HUD.CastFX
  -- The native countdown can end a frame before the result event arrives.
  return fx.result~=nil or castEvents.Running()or(castPending and fx.expectedEnd and GetTime()<=fx.expectedEnd+.08)
 end,
 EdgePoint=ribbonEdgePoint,
 CrossSection=ribbonCrossSection,
 Band=drawRibbonBand,
 SparkPoint=ribbonSparkPoint,
 DrawSlice=drawSegmentSlice,UpdateHealth=function()Update('health')end,
 LayoutCast=function(m)LayoutCast(m)end,
 Wake=function()wakeRuntime()end,FiveSecondExpiry=function()return fiveSecondExpires end,
 RefreshCast=function()RefreshCast()end,Preview=function()return preview or unlocked end}
local legacyRefreshTimers=RefreshTimers
RefreshTimers=function(m)
 if not laneMode then return legacyRefreshTimers(m)end
 for _,timer in pairs(m.timers)do
  if timer.preview then timer.preview.gate:Hide()end
  if timer.live then timer.live.gate:Hide();activeGates[timer.live.gate]=nil end
  if timer.button then timer.button:Hide()end
 end
end
HUD.LaneAPI.Enable=function(wanted)
 laneMode=not not wanted
 if laneMode then events:SetScript('OnUpdate',nil)end
 for _,m in pairs(meters)do
  if not laneMode then for _,timer in pairs(m.timers)do timer.boundEnabled=nil end end
  RefreshTimers(m)
 end
end
