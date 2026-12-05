-- Give stock player buff and debuff buttons the same swipe option as custom rows.
do
local E=EpochModsStormscion
local I,C=E.Interface,E.CPA
if not I or not C.schemas.interface then return end
local swipes={}
local filters={BuffButton='HELPFUL',DebuffButton='HARMFUL'}
local active,hooked
local function update(prefix,index)
 local filter=filters[prefix]
 if not filter or type(index)~='number'then return end
 local button=_G[prefix..index]
 if not button then return end
 local swipe=swipes[button]
 local D=E.Cooldowns
 local policy=D and D.Policy and D.Policy('nativeAuras')
 local alpha=policy and policy.alpha or D and D.SwipeOpacity and D.SwipeOpacity()or 1
 local duration,expires
 if active and alpha>0 and button:IsShown()then
  local _,_,_,_,_,d,e=UnitAura(button.unit or 'player',button:GetID(),filter)
  duration,expires=d,e
 end
 if not duration or duration<=0 or not expires or expires<=GetTime()then
  if swipe then swipe:Hide();swipe.expires=nil end
  return
 end
 if not swipe then
  swipe=CreateFrame('Cooldown',nil,button,'CooldownFrameTemplate')
  swipe:SetAllPoints(_G[prefix..index..'Icon']or button);swipe:EnableMouse(false)
  swipe.noCooldownCount=true
  if swipe.SetDrawEdge then swipe:SetDrawEdge(false)end
  if swipe.SetHideCountdownNumbers then swipe:SetHideCountdownNumbers(true)end
  swipes[button]=swipe
 end
 if swipe.expires~=expires or swipe.duration~=duration then
  swipe.expires,swipe.duration=expires,duration
  CooldownFrame_SetTimer(swipe,expires-duration,duration,1)
 end
 if swipe:GetAlpha()~=alpha then swipe:SetAlpha(alpha)end
 swipe:Show()
end
local function apply()
 local D=E.Cooldowns
 local policy=D and D.Policy and D.Policy('nativeAuras')
 local wanted=policy and policy.alpha>0 or not policy and E.Settings('interface').stockAuraSwipes==true
 active=E.ModuleEnabled('interface')and wanted
 if not active then for _,swipe in pairs(swipes)do swipe:Hide();swipe.expires=nil end;return end
 if not hooked and AuraButton_Update then hooksecurefunc('AuraButton_Update',update);hooked=true end
 for prefix in pairs(filters)do for index=1,64 do
  if not _G[prefix..index]then break end
  update(prefix,index)
 end end
end
I.RefreshStockAuraSwipes=apply
local previous=I.ApplySettings
I.ApplySettings=function(...)previous(...);apply()end
if C.LinkTimerPolicy then C.LinkTimerPolicy(C.schemas.interface,'nativeAuras')end
end
