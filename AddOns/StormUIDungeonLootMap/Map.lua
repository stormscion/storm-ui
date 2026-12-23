-- Dungeon map controller, loaded on the first map opening with Dungeon Loot enabled.
do
local E=EpochModsStormscion
local index=E.DungeonLootIndex
if not index then return end
local L={}
E.DungeonLootMap=L
local driver=CreateFrame('Frame')
local hooked,enabled,button,canvas,questView,questAnchor
local context
local addon='StormUIDungeonLoot'
local function mapKey(value)return (value or ''):lower():gsub('[^a-z0-9]','')end
local function visible(frame)return frame and frame:IsVisible()end
local function provider(area,instanceKey)
 local choice=E.Settings('dungeonLoot').provider
 if choice==2 then return 'Wrath' end
 if choice==3 then return 'Epoch' end
 if type(area)=='number'and area>=9000 and area<=9003 then return 'Epoch' end
 if instanceKey then
  if index.Epoch.names[instanceKey]and not index.Wrath.names[instanceKey]then return 'Epoch' end
 end
 if E.SpellRules and E.SpellRules.Active and E.SpellRules.Active()=='Epoch'then return 'Epoch'end
 local realm=GetRealmName and mapKey(GetRealmName())
 return realm and (realm=='glittermurk'or realm:find('epoch',1,true))and 'Epoch'or 'Wrath'
end
local function nativeMap()
 return GetCurrentMapAreaID and GetCurrentMapAreaID(),GetMapInfo and GetMapInfo()
end
local function mapContext()
 local area,token=nativeMap()
 local actual,kind,difficulty,_,players
 if GetInstanceInfo then actual,kind,difficulty,_,players=GetInstanceInfo()end
 local actualKey
 if kind=='party'or kind=='raid'then
  if not actual or actual==''then return end
  actualKey=mapKey(actual)
  if actualKey:find('^scarletmonastery')then actualKey='scarletmonastery'end
  actualKey=index.aliases[actualKey]or actualKey
 end
 local dataProvider=provider(area,actualKey)
 local dataset=index[dataProvider]
 local browsedKey=dataset.tokens[mapKey(token)]or dataset.areas[area]
 -- A player can browse the next dungeon from inside another one. Never
 -- carry the current instance's difficulty or group size into that preview.
 local key=browsedKey or actualKey
 if actualKey~=key then actualKey=nil end
 local label=key and (dataset.names[key]or actualKey and actual)
 if not label then return end
 -- Floor numbers belong to the map currently displayed.
 local floor=key==browsedKey and GetCurrentMapDungeonLevel and GetCurrentMapDungeonLevel()or 0
 local terrain=DungeonUsesTerrainMap and DungeonUsesTerrainMap()
 if terrain and floor>0 then floor=floor-1 end
 return dataProvider,key,label,floor,actualKey and difficulty,actualKey and players,actualKey and kind
end

local function close()
 if E.DungeonLoot then E.DungeonLoot.Close()end
end
local function reanchor()
 if not button then return end
 local anchor=questView and questView.canvas==canvas and visible(questAnchor)and questAnchor or nil
 local level=anchor and math.max(canvas:GetFrameLevel()+4,anchor:GetFrameLevel()+1)or canvas:GetFrameLevel()+4
 if button:GetFrameLevel()~=level then button:SetFrameLevel(level)end
 if button.anchor==anchor and button.positioned then return end
 button.anchor,button.positioned=anchor,true
 button:ClearAllPoints()
 if anchor then button:SetPoint('LEFT',anchor,'RIGHT',6,0)
 else button:SetPoint('TOPLEFT',canvas,'TOPLEFT',9,-9)end
end
local function inset(loot)
 local view=questView and questView.canvas==canvas and questView
 local list,details=view and view.dungeonPanel,view and view.dungeonDetails
 loot.SetQuestInsets(visible(list)and list:GetWidth()+23 or 12,
  visible(list)and list:GetHeight()or 0,visible(details)and details:GetWidth()+7 or 0,
  visible(details)and details:GetHeight()or 0,view and view.lootTop,visible(details)and details.below)
end
function L.QuestControls(view,anchor)
 questView,questAnchor=view,anchor
 reanchor()
 if E.DungeonLoot then inset(E.DungeonLoot)end
end

local click
local function refresh()
 if not enabled or not visible(WorldMapFrame)then return end
 local provider,key,label,floor,difficulty,players,kind=mapContext()
 local map=WorldMapButton or WorldMapDetailFrame
 if not key or not map or not E.DungeonLootLoader.HasData(provider)then
  close()
  if button then button:Hide()end
  context=nil
  return
 end
 if canvas~=map then
  close()
  if button then button:Hide();button=nil end
  canvas=map
 end
 if not button then
  if InCombatLockdown()then driver:RegisterEvent('PLAYER_REGEN_ENABLED');return end
  button=CreateFrame('Button',nil,canvas,'UIPanelButtonTemplate')
  button:SetSize(70,22);button:SetText('Loot');button:SetScript('OnClick',click)
 end
 reanchor()
 button:Show()
 if context and context.provider==provider and context.key==key and context.floor==floor
    and context.difficulty==difficulty and context.players==players and context.kind==kind then return end
 local sameInstance=context and context.provider==provider and context.key==key
 context={provider=provider,key=key,title=label,floor=floor,difficulty=difficulty,players=players,kind=kind}
 if E.DungeonLoot and E.DungeonLoot.IsOpen()then
  if sameInstance then E.DungeonLoot.Update(context)else close()end
 end
end

click=function()
 if InCombatLockdown()then
  if E.DungeonLoot and E.DungeonLoot.IsOpen()then close()
  else E.Print('Dungeon loot opens outside combat.')end
  return
 end
 refresh()
 if not context then return end
 local loot=E.DungeonLoot
 if loot and loot.IsOpen()then close();return end
 local data=''
 if index[context.provider].names[context.key]then
  local pack=E.DungeonLootLoader.LoadPack(context.provider)
  data=pack and pack[context.key]
  if not data then E.Print('Dungeon loot data is unavailable.');return end
 end
 if not loot and LoadAddOn then LoadAddOn(addon);loot=E.DungeonLoot end
 if not loot then E.Print('Dungeon loot could not load.');return end
 inset(loot)
 loot.Open(canvas,context,data)
end

-- Consult the small map index only. The normal Loot click owns loading
-- the optional pack and opening the shared boss and item browser.
function L.Preparation(name,open)
 if not enabled or not visible(WorldMapFrame)then return end
 local provider,key,label=mapContext()
 if not key or not index[provider].names[key]or not E.QuestData.SameInstance(name,label)
    or not E.DungeonLootLoader.HasData(provider)then return end
 if open and not InCombatLockdown()then click()end
 return provider
end

local function opened()
 if not enabled then return end
 driver:RegisterEvent('WORLD_MAP_UPDATE')
 driver:RegisterEvent('PLAYER_DIFFICULTY_CHANGED')
 refresh()
end
local function hidden()
 driver:UnregisterEvent('WORLD_MAP_UPDATE')
 driver:UnregisterEvent('PLAYER_DIFFICULTY_CHANGED')
 driver:UnregisterEvent('PLAYER_REGEN_ENABLED')
 if button then button:Hide()end
 context=nil
 close()
end

function L.ApplySettings(wanted)
 if not wanted or not WorldMapFrame then
  if enabled then enabled=nil;hidden()end
  return
 end
 if not hooked then
  WorldMapFrame:HookScript('OnHide',hidden)
  hooked=true
 end
 enabled=true
 if visible(WorldMapFrame)then opened()end
end
driver:SetScript('OnEvent',function(self,event)
 if event=='PLAYER_REGEN_ENABLED'then self:UnregisterEvent(event)end
 refresh()
end)
end

