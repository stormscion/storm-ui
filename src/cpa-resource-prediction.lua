-- Use the same forecast horizon and modifier as the unit frames.
do
local predictionLibrary
local function clearPrediction(m)
 if m and m.continuousPrediction then
  HUD.HideMeterRibbon(m,'prediction')
  local state=m.continuousPrediction.resourceHealPrediction
  if state then state.actual=nil;state.forecastAt=nil;state.forecastActive=nil;state.handoffFrom=nil;state.handoffTo=nil end
 end
 if not m then return end
 m.predictionHealth,m.predictionMaximum=nil,nil
 m.predictionActual,m.predictionTarget,m.predictionHandoff=nil,nil,nil
 if not(m.predictionVisible or m.predictionHistory)then return end
 for _,seg in ipairs(m.segments)do
  local bar=seg.bar;local t=bar.resourcePredictionTexture
  bar.resourcePredictionFrom=nil;bar.resourcePredictionTo=nil
  local state=bar.resourceHealPrediction
  if state then state.actual=nil;state.forecastAt=nil;state.forecastActive=nil;state.handoffFrom=nil;state.handoffTo=nil end
  if t then t:Hide();t.resourceSliceSignature=nil end
 end
 m.predictionVisible=nil;m.predictionHistory=nil
end
function HUD.ClearHealPrediction(keepVisual)
 if predictionLibrary and predictionLibrary.UnregisterAllCallbacks then
  predictionLibrary.UnregisterAllCallbacks(HUD)
 end
 predictionLibrary=nil
 if keepVisual~=true then clearPrediction(meters.health)end
end
-- Prediction jumps to authoritative HP while pills take 200ms to catch up.
-- Keep only the previously predicted, now-healed portion until its solid
-- artwork arrives. This also handles HealStopped arriving just before HP.
-- Records/textures are pooled; there is no additional timer or aura scan.
local function handoff(bar,from,to,now,refresh)
 local state=bar.resourceHealPrediction;local future=to>from
 if not state and future then state={};bar.resourceHealPrediction=state end
 if not state then return from,to end
 if refresh and state.actual then
  if from<state.actual then
   state.handoffFrom=nil;state.handoffTo=nil
  elseif from>state.actual and (state.forecastActive or state.forecastAt and now-state.forecastAt<=.25)then
   local low=math.max(state.actual,state.forecastFrom)
   local high=math.min(from,state.forecastTo)
   if high>low then
    state.handoffFrom=math.min(state.handoffFrom or low,low)
    state.handoffTo=math.max(state.handoffTo or high,high)
    state.handoffUntil=now+.25
   end
  end
 end
 if refresh then
  state.actual=from
  if future then state.forecastFrom=from;state.forecastTo=to;state.forecastAt=now
  elseif state.forecastActive then state.forecastAt=now end
  state.forecastActive=future
 end
 if state.handoffFrom then
  local visual=bar.resourceVisualFraction or from
  local alpha=bar.resourceFadeAlpha or 1
  if now>state.handoffUntil or(visual>=state.handoffTo-.0000001 and alpha>=.9999999)then
   state.handoffFrom=nil;state.handoffTo=nil
  else
   -- Whole-pill gains use alpha instead of expanding their crop. Prediction
   -- stays BELOW that fading solid fill; partial pills have adjacent slices.
   local boundary=alpha>=.9999999 and visual or 0
   from=math.min(from,math.max(state.handoffFrom,boundary))
   to=math.max(future and to or 0,state.handoffTo)
  end
 end
 return from,to,state.handoffFrom~=nil or(state.forecastAt~=nil and now-state.forecastAt<=.25),state.handoffFrom~=nil
end
local function predictionChanged(_,event,...)
 local count=select('#',...)
 if event and count>0 and UnitGUID then
  local first=(event=='HealComm_ModifierChanged'or event=='HealComm_GUIDDisappeared')and 1 or 5
  local guid=UnitGUID('player')
  if guid and count>=first then
   for i=first,count do if select(i,...)==guid then HUD.UpdateHealPrediction();return end end
   return
  end
 end
 HUD.UpdateHealPrediction()
end
local function healLibrary()
 if predictionLibrary then return predictionLibrary end
 local lib=E.HealPredictionBackend and E.HealPredictionBackend.GetLibrary()
 if not lib and LibStub then lib=LibStub:GetLibrary('LibHealComm-4.0',true)end
 if lib and lib~=predictionLibrary then
  predictionLibrary=lib
  if lib.RegisterCallback then for _,event in ipairs({'HealComm_HealStarted','HealComm_HealStopped','HealComm_HealDelayed','HealComm_HealUpdated','HealComm_ModifierChanged','HealComm_GUIDDisappeared'})do
   lib.RegisterCallback(HUD,event,predictionChanged)
  end end
 end
 return lib
end
function HUD.SharedHealColor()
 local style=E.HealingStyle
 if not(db.healPredictionSharedStyle and style)then return end
 local color,alpha=style.SharedColor('direct')
 return color,alpha
end
local function paintPrediction(m,now,refresh)
 local actual,predicted=m.predictionActual,m.predictionTarget
 if m.continuous then
  local view=m.continuousPrediction or {};m.continuousPrediction=view
  view.resourceVisualFraction=m.continuousValue
  local from,to,history,pending=handoff(view,actual/100,predicted/100,now,refresh)
  HUD.ContinuousPrediction(m,from,to)
  m.predictionVisible=to>from or nil;m.predictionHistory=history or nil;m.predictionHandoff=pending or nil
  return
 end
 local sharedColor,sharedAlpha=HUD.SharedHealColor()
 local visible,history,pending=false,false,false
 for i=1,COUNT do
  local seg=m.segments[i]
  local bar=seg.bar;local t=bar.resourcePredictionTexture
  local low,high=bar:GetMinMaxValues();local span=math.max(.00001,high-low)
  local from=math.max(0,math.min(1,(actual-low)/span))
  local to=math.max(0,math.min(1,(predicted-low)/span))
  local retained,moving
  from,to,retained,moving=handoff(bar,from,to,now,refresh);history=retained or history;pending=moving or pending
  if to>from then
   bar.resourcePredictionFrom=from;bar.resourcePredictionTo=to
   if not t then t=bar:CreateTexture(nil,'BACKGROUND');bar.resourcePredictionTexture=t end
   local path=bar.resourceTexture:GetTexture()
   if t.resourcePath~=path then t:SetTexture(path);t.resourcePath=path;t.resourceSliceSignature=nil end
   local r,g,b,a=bar:GetStatusBarColor()
   if sharedColor then r,g,b,a=sharedColor[1],sharedColor[2],sharedColor[3],sharedAlpha
   else a=(a or 1)*math.max(0,math.min(1,(db.healPredictionOpacity or 35)/100))end
   if t.predictionR~=r or t.predictionG~=g or t.predictionB~=b or t.predictionA~=a then
    t.predictionR,t.predictionG,t.predictionB,t.predictionA=r,g,b,a;t:SetVertexColor(r,g,b,a)
   end
   drawSegmentSlice(bar,t,from,to);visible=true
  else
   bar.resourcePredictionFrom=nil;bar.resourcePredictionTo=nil
   if t and t:IsShown()then t:Hide();t.resourceSliceSignature=nil end
  end
 end
 m.predictionVisible=visible or nil;m.predictionHistory=history or nil
 m.predictionHandoff=pending or nil
end
function HUD.UpdateHealPrediction(healthOnly)
 local m=meters.health
 if not m then return false end
 if HUD.IsLayoutSuspended()then HUD.ClearHealPrediction(true);return false end
 if not db.enabled or not db.health.enabled or db.healPrediction==false or preview or unlocked
  or(UnitIsDeadOrGhost and UnitIsDeadOrGhost('player'))then HUD.ClearHealPrediction();return false end
 local maximum,current=UnitHealthMax('player'),UnitHealth('player')
 if healthOnly and m.predictionHealth==current and m.predictionMaximum==maximum then return not not m.predictionVisible end
 if maximum<=0 then clearPrediction(m);return false end
 m.predictionHealth,m.predictionMaximum=current,maximum
 local lib=healLibrary();local guid=UnitGUID and UnitGUID('player')
 local now,amount=GetTime(),0
 if lib and guid and current<maximum then
  if E.CountSample then E.CountSample('resourcePrediction')end
  amount=math.max(0,(lib:GetHealAmount(guid,lib.ALL_HEALS,now+5)or 0)*(lib:GetHealModifier(guid)or 1))
 end
 if amount<=0 and not(m.predictionVisible or m.predictionHistory)then return false end
 m.predictionActual=math.max(0,current)/maximum*100
 m.predictionTarget=math.max(m.predictionActual,math.min(maximum,current+amount)/maximum*100)
 paintPrediction(m,now,true)
 if m.predictionHandoff and wakeRuntime then wakeRuntime()end
 return not not m.predictionVisible
end
function HUD.TickHealPrediction(now)
 local m=meters.health
 if not m or not m.predictionHandoff then return false end
 paintPrediction(m,now,false)
 return not not m.predictionHandoff
end
end
