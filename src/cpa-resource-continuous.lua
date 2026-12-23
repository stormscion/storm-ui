-- Continuous meter artwork uses the same joined mesh as the curved cast bar.
do
local motion={}
local DURATION=.20
function HUD.NormalizeSegmentCount(value)
 value=tonumber(value)or 20
 return value==0 and 0 or math.max(10,math.min(32,math.floor(value)))
end
function HUD.SegmentCount(value)
 local count=HUD.NormalizeSegmentCount(value)
 return count==0 and 20 or count
end
function HUD.HideMeterRibbon(m,key)
 local stroke=m and m.ribbons and m.ribbons[key]
 if stroke and stroke.gate:IsShown()then stroke.gate:Hide()end
end
function HUD.DrawMeterRibbon(m,key,width,color,from,to,offset,layer,opacity,reverse)
 if to<=from then HUD.HideMeterRibbon(m,key);return end
 if not m.ribbons then m.ribbons={}end
 if not m.continuousLayer then
  local parent=CreateFrame('Frame',nil,m.visual);parent:SetAllPoints(m.visual)
  parent:SetFrameLevel(m.visual:GetFrameLevel()+1);m.continuousLayer=parent
 end
 local stroke=m.ribbons[key]
 if not stroke then
  stroke=RibbonGate(m,m.continuousLayer,color,40,'MeterLine.tga')
  stroke.clip:SetFrameLevel(m.continuousLayer:GetFrameLevel()+(layer or 0))
  stroke.continuous=true;stroke.seamGuard=true;m.ribbons[key]=stroke
 end
 offset=offset or 0;reverse=not not reverse
 local padding=m.continuousPadding or 0
 if stroke.geometry~=m.geometry or stroke.width~=width or stroke.meterOffset~=offset or stroke.meterReverse~=reverse
  or stroke.meterPadding~=padding then
  stroke.geometry,stroke.width,stroke.meterOffset,stroke.meterReverse=m.geometry,width,offset,reverse
  stroke.meterPadding=padding
  local span=(COUNT-1)*m.geometry.spacing
  stroke.meterHalfSpan=span/2
  stroke.meterTangent=span>0 and 16*m.geometry.curvature*m.geometry.mirror*math.pi/span or 0
  LayoutRibbon(m,stroke,0)
 end
 local r,g,b,a=color[1],color[2],color[3],opacity or color[4]or 1
 if stroke.r~=r or stroke.g~=g or stroke.b~=b or stroke.a~=a then
  stroke.r,stroke.g,stroke.b,stroke.a=r,g,b,a
  for _,texture in ipairs(stroke.textures)do texture:SetVertexColor(r,g,b,a)end
 end
 if stroke.lowerFraction~=from or stroke.meterTo~=to then
  stroke.lowerFraction,stroke.meterTo=from,to
  stroke.gate:SetValue(to)
 end
 if not stroke.gate:IsShown()then stroke.gate:Show()end
end
local function width(s)return s.width*.91 end
local function paint(m)
 local s=db[m.kind]
 HUD.DrawMeterRibbon(m,'fill',width(s),HUD.ResourceColor(m.kind,s),0,m.continuousValue or 0,0,2,nil,s.reverse)
end
function HUD.LayoutContinuousMeter(m,s)
 local wasContinuous=m.continuous
 m.continuous=db.segmentCount==0
 if not m.continuous then
  motion[m]=nil;m.continuousValue=nil;m.continuousTarget=nil
  if m.continuousLayer then m.continuousLayer:Hide()end
  if wasContinuous then HUD.SyncSegmentWarning(m)end
  return
 end
 m.continuousPadding=m.segmentEndPadding or s.height*.375
 for _,seg in ipairs(m.segments)do seg.bar:Hide();seg.back:Hide()end
 HUD.DrawMeterRibbon(m,'back',width(s),s.background,0,1,0,1,nil,s.reverse)
 m.continuousLayer:Show()
 if not wasContinuous then HUD.SyncSegmentWarning(m)end
 if m.endGlimmer then m.endGlimmer:Hide()end
end
function HUD.UpdateContinuousSegments(m,pct,editing)
 local target=math.max(0,math.min(1,(editing and pct or pct-1e-9)/100))
 if editing or not HUD.AnimateResources() or m.continuousValue==nil or not HUD.VisibleResourceMeter(m) then
  m.continuousTarget=target;m.continuousValue=target;motion[m]=nil
 elseif m.continuousTarget~=target then
  m.continuousTarget=target;m.continuousFrom=m.continuousValue
  motion[m]=target~=m.continuousValue and GetTime()or nil
  if motion[m] and wakeRuntime then wakeRuntime(true)end
 end
 paint(m)
end
function HUD.TickContinuousSegments(now)
 local active=false
 for m,start in pairs(motion)do
  local t=math.max(0,(now-start)/DURATION)
  local target=m.continuousTarget
  if t>=1-1e-9 or not HUD.AnimateResources() or not HUD.VisibleResourceMeter(m)then
   motion[m]=nil;m.continuousValue=target
  else
   m.continuousValue=m.continuousFrom+(target-m.continuousFrom)*t*t*(3-2*t)
   active=true
  end
  local stroke=m.ribbons and m.ribbons.fill
  local value=m.continuousValue
  if stroke and stroke.gate:IsShown()then
   if stroke.meterTo~=value then stroke.meterTo=value;stroke.gate:SetValue(value)end
   if value==0 then stroke.gate:Hide()end
  elseif value>0 then paint(m)end
 end
 return active
end
function HUD.ContinuousSegmentsMoving()return next(motion)~=nil end
function HUD.ClearContinuousSegments(m)
 motion[m]=nil;m.continuousTarget=nil;m.continuousValue=nil
end
function HUD.ContinuousPrediction(m,actual,predicted)
 local s=db.health
 local color,alpha
 if HUD.SharedHealColor then color,alpha=HUD.SharedHealColor()end
 HUD.DrawMeterRibbon(m,'prediction',width(s),color or HUD.ResourceColor('health',s),actual,predicted,0,3,
  alpha or (s.color[4]or 1)*(db.healPredictionOpacity or 35)/100,s.reverse)
end
HUD.DrawContinuousMeter=HUD.DrawMeterRibbon
HUD.ClearContinuousMeter=HUD.HideMeterRibbon
end
