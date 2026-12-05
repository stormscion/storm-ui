-- Native frame presentation is independent of Resources/Grid2 consumers.
do
local E=EpochModsStormscion;local C,P=E and E.CPA,E and E.PlayerFrame
if not C or not P then return end
local N={ready=false};E.NativeHealPrediction=N
N.driver=CreateFrame('Frame')
local defaults={enabled=true,player=true,target=true,targettarget=true,focus=true,direct=true,hots=true,
 opacity=30,directColor={.1,1,.2},hotColor={.1,1,.2},matchResources=false}
if E.Profiles then E.Profiles.RegisterDefaults('playerframe',{nativeHealPrediction=defaults})end
local seeded
local function settings()
 local s=E.Settings('playerframe')
 if type(s.nativeHealPrediction)~='table'then s.nativeHealPrediction={}end
 local db=s.nativeHealPrediction
 if seeded==db then return db end
 for key,value in pairs(defaults)do
  if db[key]==nil then
   if type(value)=='table'then db[key]={value[1],value[2],value[3]}else db[key]=value end
  end
 end
 seeded=db
 return db
end
N.GetSettings=settings
local frames={
 {'player','PlayerFrameHealthBar','PlayerFrame'},
 {'target','TargetFrameHealthBar','TargetFrame'},
 {'targettarget','TargetFrameToTHealthBar','TargetFrameToT'},
 {'focus','FocusFrameHealthBar','FocusFrame'},
}
local function nativeBar(spec)
 local frame=_G[spec[3]]
 return (frame and frame.healthbar)or _G[spec[2]],frame
end
local function visibleBar(bar)
 return bar and bar:IsVisible()and(not bar.GetEffectiveAlpha or bar:GetEffectiveAlpha()>0)
end
function N.HotFillTexture()
 return P.BarTexture and P.BarTexture('health')or [[Interface\TargetingFrame\UI-StatusBar]]
end
local function healthTexture(texture)
 local path=N.HotFillTexture()
 if texture.epochHealthPath~=path then texture:SetTexture(path);texture.epochHealthPath=path end
end
function N.Palette(kind)
 local db=settings()
 if E.HealingStyle then
  if db.sharedStyle then return E.HealingStyle.SharedColor(kind)end
  if db.matchResources then return E.HealingStyle.ResourceColor(kind)end
 end
 return kind=='hot'and db.hotColor or db.directColor,math.max(0,math.min(100,tonumber(db.opacity)or 30))/100
end
-- These are exclusively owned textures. Defer hide/show until the paint ends,
-- and submit geometry/colour only when changed. No global API replacement.
local textures={}
local function hide(t)t.epochWanted=false end
local function show(t)t.epochWanted=true end
local function width(t,n)if t:GetWidth()~=n then t.epochWidth(t,n)end end
local function height(t,n)if t:GetHeight()~=n then t.epochHeight(t,n)end end
local function clear(t)t.epochClear=true end
local function point(t,p,relative,rp,x,y)
 if t.epochPoint~=p or t.epochRelative~=relative or t.epochRelativePoint~=rp or t.epochX~=x or t.epochY~=y then
  if t.epochClear then t.epochClearPoints(t)end
  t.epochSetPoint(t,p,relative,rp,x,y)
  t.epochPoint,t.epochRelative,t.epochRelativePoint,t.epochX,t.epochY=p,relative,rp,x,y
 end
 t.epochClear=false
end
local function color(t,r,g,b,a)
 if t.epochR~=r or t.epochG~=g or t.epochB~=b or t.epochA~=a then
  t.epochColor(t,r,g,b,a);t.epochR,t.epochG,t.epochB,t.epochA=r,g,b,a
 end
end
local function alpha(t,a)if t:GetAlpha()~=a then t.epochAlpha(t,a)end end
function N.Texture(parent,...)
 local t=parent:CreateTexture(...)
 t.epochHide,t.epochShow,t.epochWidth,t.epochHeight=t.Hide,t.Show,t.SetWidth,t.SetHeight
 t.epochClearPoints,t.epochSetPoint,t.epochColor,t.epochAlpha=t.ClearAllPoints,t.SetPoint,t.SetVertexColor,t.SetAlpha
 t.Hide,t.Show,t.SetWidth,t.SetHeight=hide,show,width,height
 t.ClearAllPoints,t.SetPoint,t.SetVertexColor,t.SetAlpha=clear,point,color,alpha
 textures[#textures+1]=t;return t
end
local function commit()
 for _,t in ipairs(textures)do
  if t.epochWanted~=nil and(t.epochApplied~=t.epochWanted or t:IsShown()~=t.epochWanted)then
   if t.epochWanted then t.epochShow(t)else t.epochHide(t)end
   t.epochApplied=t.epochWanted
  end
 end
end
local function tint(t,value,a)
 t:SetVertexColor(value.r or value[1]or .1,value.g or value[2]or 1,value.b or value[3]or .2,1);t:SetAlpha(a)
end
local schools={
 [17]=2,[47753]=2,[58597]=2,[11426]=16,[1463]=64,[543]=4,[6143]=16,
 [6229]=32,[7812]=32,[48707]=32,[43039]=16,[43020]=64,[43010]=4,
}
local schoolColors={
 [0]={.8,.8,.8},[1]={.8,.65,.4},[2]={1,.85,.25},[4]={1,.35,.1},
 [8]={.3,1,.3},[16]={.3,.8,1},[32]={.65,.35,1},[64]={1,.5,.9},
}
local schoolOrder={2,16,64,32,4,8,1,0}
local function library(name)return LibStub and LibStub:GetLibrary(name,true)end
local function shieldMap(lib,guid)
 local query=lib and lib.Enabled and (lib.Unit_EffectsMap or lib.UnitEffectsMap)
 if query then return query(guid)end
end
local function size(t,w,h)t:SetWidth(w);t:SetHeight(h)end
local function anchor(t,point,bar,x,y)
 t:ClearAllPoints();t:SetPoint(point,bar,point,x,y)
end
local function layer(frame,bar,offset)
 local strata,level=bar:GetFrameStrata(),bar:GetFrameLevel()+offset
 if frame:GetFrameStrata()~=strata then frame:SetFrameStrata(strata)end
 if frame:GetFrameLevel()~=level then frame:SetFrameLevel(level)end
end
local function makeEngine()
 local entries,attached,schoolNames={},{},{}
 local previewUntil=0
 for id,school in pairs(schools)do
  local name=GetSpellInfo(id)
  if name then schoolNames[name]=school end
 end
 local function HealthInset(unit,height)
  if P.HealthInset then return math.min(P.HealthInset(unit),(height-1)/2)end
  return math.min(2,(height-1)/2)
 end
 local function PaintFullHeal(entry,hasDirect,width,height)
  local texture=hasDirect and entry.texture or entry.hotBackground
  healthTexture(texture)
  local inset=HealthInset(entry.unit,height)
  texture:ClearAllPoints()
  texture:SetPoint("TOPRIGHT",entry.bar,"TOPRIGHT",0,-inset)
  texture:SetWidth(math.min(2,width))
  texture:SetHeight(height-inset*2)
  texture:Show()
 end
 local function attach(unit,bar)
  local overlay=CreateFrame('Frame',nil,bar)
  overlay:SetAllPoints(bar);overlay:EnableMouse(false)
  local shieldOverlay=CreateFrame('Frame',nil,bar)
  shieldOverlay:SetAllPoints(bar);shieldOverlay:EnableMouse(false)
  local entry={unit=unit,bar=bar,overlay=overlay,shieldOverlay=shieldOverlay,
   texture=N.Texture(overlay,nil,'ARTWORK'),hotBackground=N.Texture(overlay,nil,'ARTWORK'),
   shields={},amounts={},capacities={},shieldAmount=0,shieldCapacity=0}
  attached[bar]=entry
  entries[#entries+1]=entry
  return entry
 end
 local function updateShields(entry,maximum,preview,primary,secondary)
  local unit,bar=entry.unit,entry.bar
  if not preview and P.OwnsAbsorb and P.OwnsAbsorb(unit)then return false end
  local amounts,capacities=entry.amounts,entry.capacities
  for key in pairs(amounts)do amounts[key],capacities[key]=nil,nil end
  if preview then
   amounts[2],capacities[2]=maximum*.25,maximum*.25
  elseif UnitGetTotalAbsorbs then
   local total=UnitGetTotalAbsorbs(unit)
   if type(total)=='number'and total>0 then amounts[0],capacities[0]=total,total end
  elseif primary or secondary then
   local guid=UnitGUID(unit)
   if not guid then return false end
   local first,second=shieldMap(primary,guid),shieldMap(secondary,guid)
   if (first or second)and UnitBuff then
    for index=1,40 do
     local name,_,_,_,_,_,_,_,_,_,id=UnitBuff(unit,index)
     if not name then break end
     if id and id~=53601 then
      local effect=first and first[id]
      if type(effect)~='table'or (tonumber(effect[4])or 0)<=0 then
       local alternative=second and second[id]
       if type(alternative)=='table'and(tonumber(alternative[4])or 0)>0 then effect=alternative end
      end
      if type(effect)=='table'then
       local remaining=tonumber(effect[3])or 0
       if remaining>0 then
        local school=schools[id]or schoolNames[name]or 0
        amounts[school]=(amounts[school]or 0)+remaining
        capacities[school]=(capacities[school]or 0)+math.max(remaining,tonumber(effect[4])or 0)
       end
      end
     end
    end
   end
  end
  local width,height=bar:GetWidth(),bar:GetHeight()
  local right=0
  for _,school in ipairs(schoolOrder)do
   local amount,capacity=amounts[school],capacities[school]
   if amount then
    entry.shieldAmount=entry.shieldAmount+amount
    entry.shieldCapacity=entry.shieldCapacity+capacity
    local groupWidth=math.min(22,width*capacity/maximum)
    local visible=math.min(width-right,groupWidth*amount/capacity)
    if visible>0 then
     local texture=entry.shields[school]
     if not texture then
      texture=N.Texture(entry.shieldOverlay,nil,'OVERLAY')
      local color=schoolColors[school]
      texture:SetVertexColor(color[1],color[2],color[3],1);entry.shields[school]=texture
     end
     healthTexture(texture)
     anchor(texture,'BOTTOMRIGHT',bar,-right,0)
     size(texture,visible,math.max(1,height/3));texture:Show()
     right=right+groupWidth+1
    end
   end
  end
  -- Absorbs can change on fully prevented damage, which emits no UNIT_HEALTH.
  return entry.shieldAmount>0
 end
 local function paintBand(texture,bar,x,w,h,inset)
  if w<=0 then return end
  anchor(texture,'TOPLEFT',bar,x,-inset)
  size(texture,w,h);texture:Show()
 end
 local function Update()
  local cfg=settings()
  local now=GetTime()
  local preview=now<previewUntil
  local needsClock=preview
  local lib=E.HealPredictionBackend.GetLibrary()
  local primary,secondary=library('AbsorbsMonitor-1.0'),library('SpecializedAbsorbs-1.0')
  for _,entry in ipairs(entries)do
   entry.reason=visibleBar(entry.bar)and 'unit absent' or 'frame hidden'
   entry.texture:Hide();entry.hotBackground:Hide()
   entry.shieldAmount,entry.shieldCapacity=0,0
   for _,texture in pairs(entry.shields)do texture:Hide()end
  end
  for _,spec in ipairs(frames)do
   local unit=spec[1]
   local bar=nativeBar(spec)
   if cfg[unit]~=false and visibleBar(bar)and UnitExists(unit)then
    local entry=attached[bar]or attach(unit,bar)
    entry.unit=unit
    layer(entry.overlay,bar,5);layer(entry.shieldOverlay,bar,15)
    local width,height=bar:GetWidth(),bar:GetHeight()
    local maximum=UnitHealthMax(unit)
    entry.reason='no incoming healing'
    local dead=UnitIsDeadOrGhost(unit)
    if (dead==true or dead==1)and not preview then entry.reason='dead unit'
    elseif maximum<=0 then entry.reason='health maximum unavailable'
    elseif width<=0 or height<=0 then entry.reason='zero-sized bar'
    else
     local hp=preview and maximum*.5 or math.max(0,math.min(maximum,UnitHealth(unit)))
     local direct,hot=0,0
     local filter=cfg.direct==false and cfg.hots~=false and lib and lib.HOT_HEALS
      or cfg.hots==false and cfg.direct~=false and lib and lib.ALL_HEALS-lib.HOT_HEALS
      or lib and lib.ALL_HEALS
     if preview then direct,hot=maximum*.15,maximum*.15
     elseif lib and (cfg.direct~=false or cfg.hots~=false)then
      local guid=UnitGUID(unit)
      if guid then
       local mod=lib:GetHealModifier(guid)or 1
       local total=math.max(0,(lib:GetHealAmount(guid,lib.ALL_HEALS,now+5)or 0)*mod)
       hot=math.max(0,math.min(total,(lib:GetHealAmount(guid,lib.HOT_HEALS,now+5)or 0)*mod))
       direct=total-hot
       if not needsClock and lib.GetNextHealAmount then
        local ending=lib:GetNextHealAmount(guid,filter)
        needsClock=ending and ending>now
       end
      end
     end
     if cfg.direct==false then direct=0 end
     if cfg.hots==false then hot=0 end
     if direct+hot>0 then
      needsClock=true
      if hp==maximum then
       if unit=='player'then PaintFullHeal(entry,direct>0,width,height);entry.reason='incoming heal displayed'end
      else
       local inset=HealthInset(unit,height)
       local missing=maximum-hp
       direct=math.min(direct,missing)
       hot=math.min(hot,missing-direct)
       local ratio=width/maximum
       paintBand(entry.texture,bar,hp*ratio,direct*ratio,height-inset*2,inset)
       paintBand(entry.hotBackground,bar,(hp+direct)*ratio,hot*ratio,height-inset*2,inset)
       entry.reason=preview and 'PREVIEW'or 'incoming heal displayed'
      end
     end
     if updateShields(entry,maximum,preview,primary,secondary)then needsClock=true end
    end
   end
  end
  return needsClock
 end
 local function Command(message)
  if (message or ''):lower()=='test'then
   previewUntil=GetTime()+10
   if E.Print then E.Print('Healing and absorb preview for 10 seconds.')end
  elseif E.Print then
   E.Print('Storm UI healing prediction. Use /stormheal test for a preview.')
  end
 end
 local function Hide()
  for _,entry in ipairs(entries)do
   entry.texture:Hide();entry.hotBackground:Hide()
   for _,t in pairs(entry.shields)do t:Hide()end
  end
  commit()
 end
 local function Paint()
  local needsClock=Update()
  local direct,a=N.Palette('direct');local hot,ha=N.Palette('hot')
  for _,entry in ipairs(entries)do
   if entry.texture.epochWanted then healthTexture(entry.texture);tint(entry.texture,direct,a)end
   if entry.hotBackground.epochWanted then healthTexture(entry.hotBackground);tint(entry.hotBackground,hot,ha)end
  end
  commit()
  return needsClock
 end
 return{entries=entries,Update=Paint,Hide=Hide,Command=function(message)Command(message);return Paint()end,StopPreview=function()previewUntil=0 end}
end
local function active()return E.ModuleEnabled('playerframe')and settings().enabled~=false end
function N.OwnsNative()return N.ready end
local function hideLegacy(record)
 for _,entry in ipairs(record.entries)do
  entry.texture:Hide();entry.hotBackground:Hide()
  for _,t in pairs(entry.shields)do t:Hide()end
 end
end
function N.SyncLegacy()
 local record=N.legacy;if not record then return end
 if N.ready then
  if not record.paused then
   record.paused=true;record.controller:SetScript('OnUpdate',nil)
   record.controller:UnregisterAllEvents()
   -- Keep the original school catalogue current for a later error fallback.
   record.controller:RegisterEvent('COMBAT_LOG_EVENT_UNFILTERED')
   hideLegacy(record)
  end
 elseif record.paused then
  record.paused=false
  record.controller:RegisterEvent('COMBAT_LOG_EVENT_UNFILTERED')
  record.controller:SetScript('OnUpdate',record.onUpdate)
  record.onEvent(record.controller,'PLAYER_LOGIN')
 end
end
function N.RegisterLegacy(controller,update,entries)
 if not N.legacy or N.legacy.controller~=controller then
  N.legacy={controller=controller,update=update,entries=entries,
   onUpdate=controller:GetScript('OnUpdate'),onEvent=controller:GetScript('OnEvent')}
 end
 N.SyncLegacy()
end
local elapsed=0
local tick,syncVisibility
local units,guids,hooked,registered={},{},{},{}
local callbackEvents={'HealComm_HealStarted','HealComm_HealStopped','HealComm_HealDelayed','HealComm_HealUpdated','HealComm_ModifierChanged','HealComm_GUIDDisappeared'}
local paintEvents={'UNIT_HEALTH','UNIT_MAXHEALTH','UNIT_AURA'}
local function listen(event,wanted)
 wanted=not not wanted
 if wanted==not not registered[event]then return end
 registered[event]=wanted or nil
 if wanted then N.driver:RegisterEvent(event)else N.driver:UnregisterEvent(event)end
end
local function clock(wanted)
 wanted=not not wanted
 if wanted==not not N.ticking then return end
 N.ticking=wanted;elapsed=0
 N.driver:SetScript('OnUpdate',wanted and tick or nil)
end
local function clearPaint()
 clock(false)
 if N.painting then N.painting=nil;N.engine.Hide()end
end
local function stopCallbacks()
 local lib=N.callbackLibrary
 if lib and lib.UnregisterAllCallbacks then
  lib.UnregisterAllCallbacks(N);N.callbackLibrary=nil
 end
end
local function syncPaintEvents(wanted)
 for _,event in ipairs(paintEvents)do listen(event,wanted)end
 if not wanted then stopCallbacks();clearPaint()end
end
local function fail(err)
 N.error=tostring(err);N.ready=false;syncPaintEvents(false);N.SyncLegacy()
 if E.Print then E.Print('Native heal prediction: '..N.error..'. Original renderer retained when available.')end
 return false
end
local function refresh()
 if not N.ready or not active()or not next(units)then return false end
 N.painting=true
 local ok,needsClock=pcall(N.engine.Update)
 if not ok then return fail(needsClock)end
 clock(needsClock)
 return true
end
tick=function(_,dt)
 elapsed=elapsed+dt;if elapsed<.1 then return end;elapsed=0
 refresh()
end
local function callback(_,event,...)
 if not next(units)then return end
 if event=='HealComm_ModifierChanged'or event=='HealComm_GUIDDisappeared'then
  if guids[(...)]then refresh()end
 else
  for i=5,select('#',...)do if guids[select(i,...)]then refresh();return end end
 end
end
local function watchFrame(frame)
 if not frame or not frame.HookScript or hooked[frame]then return end
 hooked[frame]=true
 local function changed()if N.ready and active()then syncVisibility()end end
 frame:HookScript('OnShow',changed);frame:HookScript('OnHide',changed)
 if hooksecurefunc and frame.SetAlpha and frame.GetAlpha then
  local visible=frame:GetAlpha()>0
  hooksecurefunc(frame,'SetAlpha',function()
   local nextVisible=frame:GetAlpha()>0
   if nextVisible~=visible then visible=nextVisible;changed()end
  end)
 end
end
syncVisibility=function()
 for key in pairs(units)do units[key]=nil end
 for key in pairs(guids)do guids[key]=nil end
 if N.ready and active()then
  local cfg=settings()
  for _,spec in ipairs(frames)do
   local unit=spec[1]
   if cfg[unit]~=false then
    local bar,frame=nativeBar(spec)
    watchFrame(frame);watchFrame(bar)
    if visibleBar(bar)and UnitExists(unit)then
     units[unit]=true
     local guid=UnitGUID(unit);if guid then guids[guid]=true end
    end
   end
  end
 end
 local wanted=next(units)~=nil
 syncPaintEvents(wanted)
 if not wanted then return end
 local lib=E.HealPredictionBackend.GetLibrary()
 if N.callbackLibrary~=lib then
  stopCallbacks()
  if lib and lib.RegisterCallback then
   N.callbackLibrary=lib
   for _,event in ipairs(callbackEvents)do lib.RegisterCallback(N,event,callback)end
  end
 end
 refresh()
end
function N.ApplySettings()
 if not N.loggedIn then return end
 if InCombatLockdown()then C.RequestApply('playerframe');return end
 if not N.engine then local ok,result=pcall(makeEngine);if not ok then return fail(result)end;N.engine=result end
 if not E.HealPredictionBackend.GetLibrary()then return fail('healing provider unavailable')end
 N.ready=true;N.error=nil;N.SyncLegacy()
 local cfg=settings()
 local enabled=active()
 local target=enabled and (cfg.target~=false or cfg.targettarget~=false)
 local any=target or enabled and (cfg.player~=false or cfg.focus~=false)
 listen('PLAYER_ENTERING_WORLD',any)
 listen('PLAYER_TARGET_CHANGED',target)
 listen('PLAYER_FOCUS_CHANGED',enabled and cfg.focus~=false)
 listen('UNIT_TARGET',enabled and cfg.targettarget~=false)
 listen('ADDON_LOADED',any)
 syncVisibility()
end
function N.Command(message)
 if not N.loggedIn then return end
 if not N.ready then N.ApplySettings()end
 if not N.ready then return false end
 if not active()then if E.Print then E.Print('Enable native healing in Healing / Absorbs and enable Unit Frames to use its preview.')end;return false end
 N.painting=next(units)~=nil
 local ok,needsClock=pcall(N.engine.Command,message)
 if not ok then return fail(needsClock)end
 clock(N.painting and needsClock)
 return true
end
function P.PreviewNativeHealPrediction()return N.Command('test')end
N.Preview=function(value)if value==false then if N.engine then N.engine.StopPreview();refresh()end;return false end;return N.Command('test')end
function N.ResetNativeSettings()
 E.Settings('playerframe').nativeHealPrediction=nil;settings();C.RequestApply('playerframe')
end
local previous=P.ApplySettings
P.ApplySettings=function(...)previous(...);N.ApplySettings()end
 listen('PLAYER_LOGIN',true)
 listen('ADDON_LOADED',true)
N.driver:SetScript('OnEvent',function(_,event,unit)
  if event=='PLAYER_LOGIN'then listen(event,false);N.loggedIn=true;N.ApplySettings();return end
 if not N.loggedIn then return end
  if event=='ADDON_LOADED'and not N.ready then N.ApplySettings();return end
  if not N.ready or not active()then return end
  if event=='UNIT_HEALTH'or event=='UNIT_MAXHEALTH'or event=='UNIT_AURA'then
   if units[unit]or unit and guids[UnitGUID(unit)]then refresh()end
  elseif event~='UNIT_TARGET'or unit=='target'then syncVisibility()end
end)
SLASH_BLIZZARDHEALPREDICTION1='/stormheal';SLASH_BLIZZARDHEALPREDICTION2='/bhp';SLASH_BLIZZARDHEALPREDICTION3='/twhp'
SlashCmdList.BLIZZARDHEALPREDICTION=N.Command
local pending=_G.EpochModsHealPredictionLegacy
if pending then _G.EpochModsHealPredictionLegacy=nil;N.RegisterLegacy(pending.controller,pending.update,pending.entries)end
end
