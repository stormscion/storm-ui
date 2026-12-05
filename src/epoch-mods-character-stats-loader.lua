local E=EpochModsStormscion
local C,I=E.CPA,E.Interface
if not C or not I then return end
local path='characterSheet.extendedStats'
local function apply()
 local enabled=E.ModuleEnabled('interface')and C.Get('interface',path,false)==true
 if enabled and not I.ExtendedStats and not InCombatLockdown()then LoadAddOn('StormUICharacterStats')end
 if I.ExtendedStats then I.ExtendedStats.ApplySettings()end
end
local original=I.ApplySettings
I.ApplySettings=function(...)original(...);apply()end
local driver=CreateFrame('Frame')
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self,event)self:UnregisterEvent(event);apply()end)
for _,section in ipairs(C.schemas.interface.sections)do
 if section.id=='characterSheet'then
  table.insert(section.fields,#section.fields,{key=path,type='toggle',label='Extended character stats',default=false,
   tooltip='Adds a button to the character sheet for combat ratings, defenses, school spell damage and movement speed.'})
  break
 end
end
