local pillAnimations={}
HUD.segmentAnimations=pillAnimations
local PILL_FADE=.20
local WARNING_PERIOD=.585
local WARNING_PULSES=3
local lowWarnings={}
function HUD.AnimateResources()
 return db.segmentAnimation~=false and not (E.ReducedMotion and E.ReducedMotion())
end
local function syncPillOpacity(bar)
 local fill=bar.resourceTexture
 if not fill then return end
 local flash=bar.resourceWarningAlpha or 1
 -- The inherited flash caps the fade. Compensate the child alpha so a
 -- spent pill and its tinted slice share one envelope at the same time.
 local alpha=flash>0 and math.min(1,(bar.resourceFadeAlpha or 1)/flash)or 1
 if fill:GetAlpha()~=alpha then fill:SetAlpha(alpha)end
 local trail=bar.resourceTransitionTexture
 if trail and trail:GetAlpha()~=alpha then trail:SetAlpha(alpha)end
end
local function warningOpacity(m,alpha,restore)
 if m.lowWarningOpacity==alpha and not restore then return end
 m.lowWarningOpacity=alpha
 if m.continuous and m.continuousLayer then m.continuousLayer:SetAlpha(alpha);return end
 for _,segment in ipairs(m.segments)do
  local bar=segment.bar
  bar.resourceWarningAlpha=alpha<1 and alpha or nil
  bar:SetAlpha(alpha);syncPillOpacity(bar)
  segment.back:SetAlpha(alpha)
 end
end
function HUD.SyncSegmentWarning(m)warningOpacity(m,m.lowWarningOpacity or 1,true)end
function HUD.SetLowSegmentWarning(m,low)
 low=not not low
 if low==not not m.lowWarning then return end
 m.lowWarning=low
 if low and not (E.ReducedMotion and E.ReducedMotion())then
  lowWarnings[m]=GetTime()
  if wakeRuntime then wakeRuntime()end
 else
  lowWarnings[m]=nil;warningOpacity(m,1)
 end
end
function HUD.TickLowSegmentWarnings(now)
 local active=false
 for m,start in pairs(lowWarnings)do
  local progress=(now-start)/WARNING_PERIOD
  if progress>=WARNING_PULSES or E.ReducedMotion and E.ReducedMotion()then lowWarnings[m]=nil;warningOpacity(m,1)
  else warningOpacity(m,1-.92*math.sin(math.pi*math.max(0,progress))^2);active=true end
 end
 return active
end
local pillTints={health={loss={.86,.28,.25},gain={.65,.95,.76}},mana={loss={.78,.88,1},gain={.58,.66,1}}}
function HUD.TransitionTint(kind,direction)return pillTints[kind]and pillTints[kind][direction]end
local function fraction(v)
 if v<.0000001 then return 0 elseif v>1-.0000001 then return 1 end
 return v
end
local function renderPill(bar,value,alpha)
 bar.resourceVisualFraction=fraction(value);bar.resourceFadeAlpha=alpha;syncPillOpacity(bar);drawSegment(bar)
end
local function advancePill(bar,a,now)
 local t=fraction((now-a.started)/PILL_FADE);local ease=t*t*(3-2*t)
 local value=a.from+(a.to-a.from)*ease
 local alpha=a.alphaFrom+(a.alphaTo-a.alphaFrom)*ease
 if t==1 and a.target==0 then value=0 end
 a.tintMix=math.max(0,math.min(.5,(db.segmentTintStrength or 28)/100))*(1-ease)
 bar.resourceTransition=t<1 and a.tint and a or nil
 renderPill(bar,value,alpha)
 if t==1 then pillAnimations[bar]=nil end
 return t<1
end
function HUD.ClearSegmentAnimations()
 if HUD.ClearHealPrediction then HUD.ClearHealPrediction()end
 for _,m in pairs(meters)do
  HUD.ClearContinuousSegments(m)
  for _,seg in ipairs(m.segments)do
   local bar=seg.bar;pillAnimations[bar]=nil
   bar.resourceVisualFraction=nil;bar.resourceTargetFraction=nil
   bar.resourceTransition=nil
   if bar.resourceTransitionTexture then bar.resourceTransitionTexture:Hide();bar.resourceTransitionTexture.resourceSliceSignature=nil end
   bar.resourceFadeAlpha=nil;syncPillOpacity(bar)
  end
 end
end
function HUD.UpdateSegments(m,pct,editing)
 if m.continuous then return HUD.UpdateContinuousSegments(m,pct,editing)end
 local now=GetTime()
 local animate=not editing and HUD.AnimateResources() and HUD.VisibleResourceMeter(m)
 for i=1,COUNT do
  local bar=m.segments[i].bar;local low,high=bar:GetMinMaxValues()
  local target=fraction((pct-low)/math.max(.00001,high-low))
  local oldTarget=bar.resourceTargetFraction
  if animate and pillAnimations[bar] and target~=oldTarget then advancePill(bar,pillAnimations[bar],now)end
  local current=bar.resourceVisualFraction
  local alpha=bar.resourceFadeAlpha or 1
  if bar.resourceValue~=pct or bar.resourceNativeValueDirty then bar:SetValue(pct)end -- authoritative value remains immediate
  if not animate or oldTarget==nil then
   pillAnimations[bar]=nil;bar.resourceTargetFraction=target
   if current~=target or alpha~=1 or bar.resourceTransition then
    bar.resourceTransition=nil;renderPill(bar,target,1)
   end
  elseif target~=oldTarget then
   bar.resourceTargetFraction=target
   local a=bar.resourceAnimation or {};bar.resourceAnimation=a
   a.meter=m;a.started=now;a.target=target;a.from=current or oldTarget;a.to=target;a.alphaFrom=alpha;a.alphaTo=1
   a.tint=nil;a.tintMix=nil;a.baseBoundary=nil;a.tintDirection=nil
   if db.segmentTint~=false and pillTints[m.kind] then
    a.baseBoundary=math.min(current or oldTarget,target)
    a.tintDirection=target<oldTarget and'loss'or'gain'
    a.tint=HUD.TransitionTint(m.kind,a.tintDirection)
    a.tintMix=math.max(0,math.min(.5,(db.segmentTintStrength or 28)/100))
   end
   if target==0 then a.to=a.from;a.alphaTo=0 -- preserve current crop until fade completes
   elseif (current or 0)==0 then a.from=target;a.alphaFrom=0 end
   bar.resourceTransition=a.tint and a or nil
   pillAnimations[bar]=a;renderPill(bar,a.from,a.alphaFrom)
  end
 end
 if next(pillAnimations)then if wakeRuntime then wakeRuntime()end end
end
function HUD.TickSegments(now)
 local alive=false
 local animate=HUD.AnimateResources()
 for bar,a in pairs(pillAnimations)do
  if not animate or not HUD.VisibleResourceMeter(a.meter)then
   bar.resourceTransition=nil;pillAnimations[bar]=nil;renderPill(bar,a.target,1)
  else alive=advancePill(bar,a,now)or alive end
 end

 return alive
end

