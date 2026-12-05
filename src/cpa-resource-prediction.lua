-- Use the same forecast horizon and modifier as the unit frames.
local predictionLibrary
local function clearPrediction(m)
 if m and m.continuousPrediction then
  HUD.HideMeterRibbon(m,'prediction')
  local state=m.continuousPrediction.resourceHealPrediction
  if state then state.actual=nil;state.forecastAt=nil;state.handoffFrom=nil;state.handoffTo=nil end
 end
 if not m or not(m.predictionVisible or m.predictionHistory)then return end
 for _,seg in ipairs(m.segments)do
  local bar=seg.bar;local t=bar.resourcePredictionTexture
  bar.resourcePredictionFrom=nil;bar.resourcePredictionTo=nil
  local state=bar.resourceHealPrediction
  if state then state.actual=nil;state.forecastAt=nil;state.handoffFrom=nil;state.handoffTo=nil end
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
local function handoff(bar,from,to,now)
 local state=bar.resourceHealPrediction;local future=to>from
 if not state and future then state={};bar.resourceHealPrediction=state end
 if not state then return from,to,false end
 if state.actual then
  if from<state.actual then
   state.handoffFrom=nil;state.handoffTo=nil
  elseif from>state.actual and state.forecastAt and now-state.forecastAt<=.25 then
   local low=math.max(state.actual,state.forecastFrom)
   local high=math.min(from,state.forecastTo)
   if high>low then
    state.handoffFrom=math.min(state.handoffFrom or low,low)
    state.handoffTo=math.max(state.handoffTo or high,high)
    state.handoffUntil=now+.25
   end
  end
 end
 state.actual=from
 if future then state.forecastFrom=from;state.forecastTo=to;state.forecastAt=now end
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
 return from,to,state.handoffFrom~=nil or(state.forecastAt~=nil and now-state.forecastAt<=.25)
end
local function predictionChanged()
 HUD.UpdateHealPrediction()
 if wakeRuntime then wakeRuntime()end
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
function HUD.UpdateHealPrediction()
 local m=meters.health
 if not m then return false end
 if HUD.IsLayoutSuspended()then HUD.ClearHealPrediction(true);return false end
 if not db.enabled or not db.health.enabled or db.healPrediction==false or preview or unlocked
  or(UnitIsDeadOrGhost and UnitIsDeadOrGhost('player'))then HUD.ClearHealPrediction();return false end
 local lib=healLibrary();local guid=UnitGUID and UnitGUID('player')
 local maximum=UnitHealthMax('player');local current=UnitHealth('player')
 local amount=0
 if lib and guid and maximum>0 then
  amount=math.max(0,(lib:GetHealAmount(guid,lib.ALL_HEALS,GetTime()+5)or 0)*(lib:GetHealModifier(guid)or 1))
 end
 if maximum<=0 then clearPrediction(m);return false end
 if current>=maximum then amount=0 end
 if amount<=0 and not(m.predictionVisible or m.predictionHistory)then return false end
 local actual=math.max(0,current)/maximum*100
 local predicted=math.min(maximum,current+amount)/maximum*100
 if m.continuous then
  local view=m.continuousPrediction or {};m.continuousPrediction=view
  view.resourceVisualFraction=m.continuousValue
  local from,to,history=handoff(view,actual/100,predicted/100,GetTime())
  HUD.ContinuousPrediction(m,from,to)
  m.predictionVisible=to>from or nil;m.predictionHistory=history or nil
  return not not m.predictionVisible
 end
 local sharedColor,sharedAlpha=HUD.SharedHealColor()
 local now=GetTime();local visible,history=false,false
 for i,seg in ipairs(m.segments)do
  local bar=seg.bar;local t=bar.resourcePredictionTexture
  local low,high=bar:GetMinMaxValues();local span=math.max(.00001,high-low)
  local from=math.max(0,math.min(1,(actual-low)/span))
  local to=math.max(0,math.min(1,(predicted-low)/span))
  local retained
  from,to,retained=handoff(bar,from,to,now);history=retained or history
  if i<=COUNT and to>from then
   bar.resourcePredictionFrom=from;bar.resourcePredictionTo=to
   if not t then t=bar:CreateTexture(nil,'BACKGROUND');bar.resourcePredictionTexture=t end
   local path=bar.resourceTexture:GetTexture()
   if t.resourcePath~=path then t:SetTexture(path);t.resourcePath=path;t.resourceSliceSignature=nil end
   local r,g,b,a=bar:GetStatusBarColor()
   if sharedColor then t:SetVertexColor(sharedColor[1],sharedColor[2],sharedColor[3],sharedAlpha)
   else t:SetVertexColor(r,g,b,(a or 1)*math.max(0,math.min(1,(db.healPredictionOpacity or 35)/100)))end
   drawSegmentSlice(bar,t,from,to);visible=true
  else
   bar.resourcePredictionFrom=nil;bar.resourcePredictionTo=nil
   if t then t:Hide();t.resourceSliceSignature=nil end
  end
 end
 m.predictionVisible=visible or nil;m.predictionHistory=history or nil
 return visible
end
