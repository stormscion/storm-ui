-- Whole-meter visibility shares the existing render driver; casts stay separate.
function HUD.OocAlpha(kind)
 local s=db[kind];local fade=s.oocFade;if fade==nil then fade=db.oocFade end
 local opacity=s.oocOpacity;if opacity==nil then opacity=db.oocOpacity end
 return(InCombatLockdown()or not fade)and 1 or(opacity or 50)/100
end
local function advanceVisibility(m,now)
 local a=m.visibilityFade
 if not a then return false end
 local t=math.max(0,math.min(1,(now-a.started)/a.duration))
 local ease=t*t*(3-2*t)
 m.visual:SetAlpha(a.from+(a.target-a.from)*ease)
 if t>=1 then
  m.visibilityFade=nil
  if m.visibilityPolicyRoot==0 then m.root:SetAlpha(0)end
  return false
 end
 return true
end
function HUD.SetMeterVisibility(m,value)
 m.visibilityPolicyVisual=value
 if m.kind=='health'and HUD.MergedShield and HUD.MergedShield.KeepVisible()then value=1 end
 local target=m.visibilityPolicyRoot==0 and 0 or value
 local now=GetTime()
 if m.visibilityFade then advanceVisibility(m,now)end
 if not m.visibilityInitialized or not db.enabled or preview or unlocked then
  m.visibilityInitialized=true;m.visibilityFade=nil;m.visual:SetAlpha(target)
  if m.visibilityPolicyRoot==0 then m.root:SetAlpha(0)end
  return
 end
 if m.visibilityFade and m.visibilityFade.target==target then return end
 local current=m.visual:GetAlpha()
 if math.abs(current-target)<.00001 then m.visibilityFade=nil;return end
 local a=m.visibilityRecord or {};m.visibilityRecord=a
 a.from=current;a.target=target;a.started=now;a.duration=target>current and .20 or .28
 m.visibilityFade=a
 if wakeRuntime then wakeRuntime()end
end
function HUD.SetRootOpacity(m,value)
 m.visibilityPolicyRoot=value
 if value>0 or not m.visibilityInitialized then m.root:SetAlpha(value)end
 if m.visibilityPolicyVisual~=nil then HUD.SetMeterVisibility(m,m.visibilityPolicyVisual)end
end
function HUD.TickVisibility(now)
 local alive=false
 for _,m in pairs(meters)do
  if not db.enabled or not m.root:IsShown()then m.visibilityFade=nil
  elseif advanceVisibility(m,now)then alive=true end
 end
 return alive
end
