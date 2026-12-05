-- Register the standalone module without loading its map index, panel or data.
do
local E=EpochModsStormscion
local C=E.CPA
if not C then return end
local L={}
E.DungeonLootLoader=L
local driver=CreateFrame('Frame')
local hooked,questView,questAnchor
local packs={}
local function addonMetadata(name,key)
 local read=E.Client and E.Client.GetAddOnMetadata or GetAddOnMetadata
 if read then return read(name,key)end
end
function L.HasData(provider)
 return (provider=='Wrath'or provider=='Epoch')
  and addonMetadata('StormUIDungeonLootData'..provider,'Version')~=nil
end
function L.Available(choice)
 if not addonMetadata('StormUIDungeonLootMap','Version')
  or not addonMetadata('StormUIDungeonLoot','Version')then return false end
 choice=choice or E.Settings('dungeonLoot').provider
 if choice==2 then return L.HasData('Wrath')end
 if choice==3 then return L.HasData('Epoch')end
 return L.HasData('Wrath')or L.HasData('Epoch')
end
function L.Register(provider,rows)
 if (provider=='Wrath'or provider=='Epoch')and type(rows)=='table'then packs[provider]=rows end
end
function L.LoadPack(provider)
 if not packs[provider]and LoadAddOn then LoadAddOn('StormUIDungeonLootData'..provider)end
 return packs[provider]
end
function L.QuestControls(view,anchor)
 questView,questAnchor=view,anchor
 if E.DungeonLootMap and E.ModuleEnabled('dungeonLoot')then E.DungeonLootMap.QuestControls(view,anchor)end
end
local function openMap()
 if not E.ModuleEnabled('dungeonLoot')or not L.Available()or not WorldMapFrame:IsVisible()then return end
 if not E.DungeonLootMap then
  if InCombatLockdown()then driver:RegisterEvent('PLAYER_REGEN_ENABLED');return end
  if LoadAddOn then LoadAddOn('StormUIDungeonLootMap')end
 end
 local map=E.DungeonLootMap
 if map then map.QuestControls(questView,questAnchor);map.ApplySettings(true)end
end
function L.ApplySettings()
 if not E.ModuleEnabled('dungeonLoot')or not L.Available()then
  driver:UnregisterEvent('PLAYER_REGEN_ENABLED')
  if E.DungeonLootMap then E.DungeonLootMap.ApplySettings(false)end
  return
 end
 if not WorldMapFrame then return end
 if not hooked then WorldMapFrame:HookScript('OnShow',openMap);hooked=true end
 openMap()
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self,event)
 self:UnregisterEvent(event)
 if event=='PLAYER_LOGIN'then L.ApplySettings()else openMap()end
end)
C.modules.dungeonLoot=L
C.schemas.dungeonLoot={title='Dungeon Loot',
 description='Browse boss drops inside dungeon maps. The loot panel and data load when you open Loot.',
 sections={{id='dungeon_loot_data',title='Loot data',fields={
  {key='provider',label='Data pack',type='select',default=1,options={'Automatic','Standard Wrath','Project Epoch'}},
 }}}}
end

