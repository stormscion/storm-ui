-- Reversible presentation ownership for the native player and target cast bars.
do
local E=EpochModsStormscion;local R=E.Resources;local L=R.TimerLanes
local owner={};R.NativeCastVisibility=owner
local owned, hooked = {}, {}
local timingZones,nativeGuides={},{}
local timingEnabled,finishHooked
local function paintTimingZone(bar)
 local zone=timingZones[bar]
 local duration=bar.maxValue
 local visible=timingEnabled and not owned[bar] and (bar.casting or bar.channeling)
  and type(duration)=='number'and duration>0 and bar:IsShown()
 if not visible then
  if zone and zone:IsShown()then zone:Hide()end
  return
 end
 if not zone then
  zone=bar:CreateTexture(nil,'ARTWORK',nil,1)
  zone:SetTexture([[Interface\Buttons\WHITE8X8]])
  zone:SetVertexColor(1,.94,.76,.16)
  timingZones[bar]=zone
 end
 local edge=bar.channeling and 'LEFT'or'RIGHT'
 local width=bar:GetWidth()*math.min(1,.3/duration)
 if zone.edge~=edge then
  zone:ClearAllPoints()
  zone:SetPoint('TOP'..edge,bar,'TOP'..edge)
  zone:SetPoint('BOTTOM'..edge,bar,'BOTTOM'..edge)
  zone.edge=edge
 end
 if zone:GetWidth()~=width then zone:SetWidth(width)end
 if not zone:IsShown()then zone:Show()end
end
local function watchTiming(bar)
 if not bar or not bar.HookScript or nativeGuides[bar]then return end
 nativeGuides[bar]=true
 for _,script in ipairs({'OnEvent','OnShow','OnHide','OnSizeChanged'})do
  bar:HookScript(script,paintTimingZone)
 end
end
local function applyTimingGuides(enabled,player,alternate,target)
 timingEnabled=enabled
 if enabled then
  watchTiming(player);watchTiming(alternate);watchTiming(target)
  if not finishHooked and hooksecurefunc and CastingBarFrame_FinishSpell then
   hooksecurefunc('CastingBarFrame_FinishSpell',function(bar)
    if nativeGuides[bar]then paintTimingZone(bar)end
   end)
   finishHooked=true
  end
 end
 for bar in pairs(nativeGuides)do paintTimingZone(bar)end
end
local function suppress(bar,alpha)
 local state=owned[bar]
 if not state or state.suppressing then return end
 if alpha==nil then
  alpha=bar:GetAlpha()
  if alpha==0 then return end
 end
 state.restoreAlpha=alpha
 if alpha~=0 then
  state.suppressing=true;bar:SetAlpha(0);state.suppressing=nil
 end
end
function owner.IsHiding(bar)return owned[bar]~=nil end
local function take(bar)
 if not bar or owned[bar]then return end
 owned[bar]={restoreAlpha=bar:GetAlpha()}
 if not hooked[bar]then
  hooked[bar]=true
  if bar.HookScript then bar:HookScript('OnShow',suppress)end
  if hooksecurefunc then hooksecurefunc(bar,'SetAlpha',suppress)end
 end
 suppress(bar)
end
function owner.Apply()
 local horizontal=R.HorizontalTimers
 local settings=horizontal and horizontal.config
 local mode=settings and settings.castPlacement
 local c=L.config
 local hasCast=horizontal and horizontal.Replaces(2)or false
 local suppressNative=mode==4
 if not hasCast and L.enabled and L.db.enabled and c and (mode==3 or c.hideNativeCast)then
  for _,key in ipairs(L.keys)do local source=c[key..'Source']
   if L.BarAllowed(2,nil,nil,key)and(source==2 or(source==8 and L.HasListCast(c[key..'Items'])))then hasCast=true;break end
  end
 end
 if mode==3 and L.db.enabled and c and c.enabled==false and L.db.castEnabled then hasCast=true end
 if hasCast then
  if settings and settings.showNativeCast~=nil then suppressNative=settings.showNativeCast~=true
  else suppressNative=true end
 end
 local primary,alternate,target=CastingBarFrame,PlayerCastingBarFrame,TargetFrameSpellBar
 local hideTarget=settings and settings.hideTargetCast==true
 for bar,state in pairs(owned)do
  if not(suppressNative and(bar==primary or bar==alternate)or hideTarget and bar==target)then
   owned[bar]=nil
   if bar:GetAlpha()==0 then bar:SetAlpha(state.restoreAlpha)end
  end
 end
 if suppressNative then take(primary);take(alternate)end
 if hideTarget then take(target)end
 owner.bar=suppressNative and(primary or alternate)or nil
 applyTimingGuides(c and c.timingGuides==true,primary,alternate,target)
end
local apply=L.Apply
L.Apply=function(...)
 if R.HorizontalTimers then R.HorizontalTimers.LoadSettings()end
 local a,b=apply(...)
 local c=L.config;local active={};for _,key in ipairs(L.keys)do active[key]=not c[key..'Deleted']end
 if c.readouts then for _,row in ipairs(c.readouts)do if row.key then active[row.key]=true end end end
 local schema=E.CPA.schemas.resources
 if E.RemoveResourceSearchSection then for _,s in ipairs(schema.sections)do local key=s.id and s.id:match('^lane_(.+)$')
  if key and not active[key]then E.RemoveResourceSearchSection(s.id)end
 end end
 for _,key in ipairs(L.keys)do if active[key]and L.EnsureEditorSection then L.EnsureEditorSection(key)end end
 if c.readouts and L.EnsureEditorSection then for _,row in ipairs(c.readouts)do if row.key then L.EnsureEditorSection(row.key)end end end
 L.styleActive=true;L.TickStyle();owner.Apply()
 if R.HorizontalTimers then R.HorizontalTimers.Apply()end
 return a,b
end
local tick=L.Tick
L.Tick=function(now)L.TickStyle();return tick(now)end
end
