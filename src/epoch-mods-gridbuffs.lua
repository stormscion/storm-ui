-- Configure Grid2's existing preparation-buff status; retain its native UI.
do
local E=EpochModsStormscion
local M={};E.GridBuffs=M
function M.Apply()
 local G=Grid2;local profile=G and G.db and G.db.profile
 if not profile or not profile.__stormscionPriestCompact then return end
 if InCombatLockdown()then return end
 if profile.__stormscionActualPrepBuffsV1 then return true end
 local config=profile.statuses and profile.statuses['priest-preparation-buffs']
 if not config then return end
 config.missingWarnings=false
 profile.__stormscionActualPrepBuffsV1=true
 local status=G.statuses and G.statuses['priest-preparation-buffs']
 if status and status.dbx==config and status.Refresh then status:Refresh()end
 return true
end
local driver=CreateFrame('Frame')
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function()
 if M.Apply()then
  driver:UnregisterEvent('PLAYER_LOGIN');driver:UnregisterEvent('PLAYER_ENTERING_WORLD');driver:UnregisterEvent('PLAYER_REGEN_ENABLED')
 end
end)
end
