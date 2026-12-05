-- Hide only original-3.3.5 achievement toasts. Native events, achievement UI,
-- chat messages and dungeon-completion alerts keep their normal behaviour.
do
local E=EpochModsStormscion;local I,C=E.Interface,E.CPA
if not I or not C or not C.schemas.interface then return end
local A={enabled=false};E.AchievementToasts=A
if E.Profiles then E.Profiles.RegisterDefaults('interface',{hideAchievementToasts=false})end
local frames=setmetatable({},{__mode='k'})
local hooked
local function stop(group)if group and group.Stop then group:Stop()end end
local function hide(frame)
 if not A.enabled then return end
 stop(frame.animIn);stop(frame.waitAndAnimOut)
 stop(frame.glow and frame.glow.animIn);stop(frame.shine and frame.shine.animIn)
 frame:Hide()
end
local function refresh()
 for i=1,MAX_ACHIEVEMENT_ALERTS or 2 do
  local frame=_G['AchievementAlertFrame'..i]
  if frame then
   if not frames[frame]then frames[frame]=true;frame:HookScript('OnShow',hide)end
   hide(frame)
  end
 end
end
function A.ApplySettings()
 A.enabled=E.ModuleEnabled('interface')and E.Settings('interface').hideAchievementToasts==true
 if not A.enabled then return end
 -- Native toasts are allocated lazily. A secure post-hook catches the very
 -- first creation and stops animations started after the frame's Show call.
 if type(AchievementAlertFrame_ShowAlert)=='function'and hooked~=AchievementAlertFrame_ShowAlert then
  hooksecurefunc('AchievementAlertFrame_ShowAlert',refresh);hooked=AchievementAlertFrame_ShowAlert
 end
 refresh()
end
local prior=I.ApplySettings
I.ApplySettings=function(...)prior(...);A.ApplySettings()end
C.schemas.interface.sections[#C.schemas.interface.sections+1]={id='notifications',title='Notifications',fields={
 {key='hideAchievementToasts',label='Hide achievement toasts',type='toggle',default=false,
  tooltip='Hide achievement-earned popup banners immediately. Achievement progress, achievement chat messages and dungeon-completion rewards are unaffected. Uncheck to allow future toasts again; frames hidden by another addon stay hidden.'},
}}
local driver=CreateFrame('Frame');A.driver=driver
driver:RegisterEvent('PLAYER_LOGIN');driver:RegisterEvent('ADDON_LOADED')
driver:SetScript('OnEvent',A.ApplySettings)
end
