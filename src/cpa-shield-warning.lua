-- One fixed shield-only expiry warning. Text and timer lanes stay steady.
local E=EpochModsStormscion
local R=E and E.Resources
local S=R and R.Shield
if not S then return end
local function remaining(now)
 local ns=S.engine;local cfg=S.warningSettings;local db=S.warningDB
 if not cfg or not db.enabled or not cfg.enabled or not cfg.flashExpiringShield or not S.IsActive()then return 0 end
 local expires=ns.PreviewUntil or ns.shieldExpires
 return expires and expires-now or 0
end
function S.WarningOpacity(now)
 local left=remaining(now)
 if left<=0 or left>=5 then return 1 end
 local phase=((5-left)/.8)%1
 local alpha=.5+.5*math.cos(phase*math.pi*2)
 return alpha<.00000001 and 0 or alpha
end
function S.TickWarning(now)
 local ns=S.engine
 local merged=R.MergedShield and R.MergedShield.enabled
 local alpha=merged and 1 or S.WarningOpacity(now)
 if ns and ns.pillRoot and S.warningAlpha~=alpha then
  ns.pillRoot:SetAlpha(alpha);S.warningAlpha=alpha
 end
 return remaining(now)>0
end
local apply=S.Apply
S.Apply=function(...)
 apply(...)
 S.warningSettings,S.warningDB=S.GetSettings()
 local ns=S.engine
 if ns and S.warningHook~=ns then
  local changed=ns.OnChanged
  ns.OnChanged=function(...)
   if changed then changed(...)end
   local now=GetTime();S.TickWarning(now)
   if R.MergedShield and R.MergedShield.enabled then R.MergedShield.Tick(now)end
   if S.warningSettings.flashExpiringShield then R.LaneAPI.Wake()end
  end
  S.warningHook=ns
 end
 local now=GetTime();S.warningAlpha=nil;S.TickWarning(now)
 if R.MergedShield and R.MergedShield.enabled then R.MergedShield.Tick(now)end
 if S.IsActive()and S.warningSettings.flashExpiringShield then R.LaneAPI.Wake()end
end
