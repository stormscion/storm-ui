-- Cold loader. The module registers no quest events while disabled.
do
local E=EpochModsStormscion
local C=E.CPA
if not C or not C.RegisterModule then return end
local addon='StormUIQuesting'
local L={art={
 start=[[Interface\AddOns\StormUIQuesting\Media\available]],
 kill=[[Interface\AddOns\StormUIQuesting\Media\cluster_mob]],
 observe=[[Interface\Icons\INV_Misc_Spyglass_03]],
 talk=[[Interface\GossipFrame\GossipGossipIcon]],
 collect=[[Interface\AddOns\StormUIQuesting\Media\cluster_item]],
 interact=[[Interface\AddOns\StormUIQuesting\Media\cluster_misc]],
 explore=[[Interface\AddOns\StormUIQuesting\Media\track]],
 turnin=[[Interface\AddOns\StormUIQuesting\Media\complete_c]],
 pending=[[Interface\AddOns\StormUIQuesting\Media\complete]],
}}
E.QuestingLoader=L
L.tracking={
 {'rares','Rares'}, {'chests','Chests and treasures'}, {'coins','Hidden coins'}, {'herbs','Herbs',2366}, {'mines','Ore',2575},
 {'fish','Fishing pools',7620}, {'flight','Flight masters'}, {'innkeeper','Inns'}, {'repair','Repair vendors'},
 {'banker','Banks'}, {'auctioneer','Auction houses'}, {'mailbox','Mailboxes'}, {'vendor','Vendors'},
 {'stablemaster','Stable masters'}, {'spirithealer','Spirit healers'}, {'battlemaster','Battlemasters'},
 {'meetingstone','Meeting stones'}, {'search','Find an NPC or object'},
}
L.trackByKey={}
for _,option in ipairs(L.tracking)do
 local key=option[1]
 L.trackByKey[key]=option
 L.art[key]=[[Interface\AddOns\StormUIQuesting\Media\Tracking\]]..(key=='search'and 'database'or key)
end
L.art.coins=[[Interface\MoneyFrame\UI-GoldIcon]]
local clusteringDefaults={zone=3,minimap=1}
function L.Clustering(value,map)
 if value==1 or value==2 or value==3 then return value end
 return clusteringDefaults[map]or clusteringDefaults.zone
end
function L.ClusteringPreference(settings)
 local choice=settings.mapClustering
 if choice==1 or choice==2 or choice==3 or choice==4 or choice==5 then return choice end
 local zone=L.Clustering(settings.zoneClustering)
 local mini=L.Clustering(settings.miniClustering,'minimap')
 if zone==clusteringDefaults.zone and mini==clusteringDefaults.minimap then return 1 end
 return zone==mini and zone+1 or 5
end
function L.MapClustering(settings,map)
 local choice=L.ClusteringPreference(settings)
 if choice==1 then return L.Clustering(nil,map)end
 if choice~=5 then return choice-1 end
 if map=='minimap'then return L.Clustering(settings.miniClustering,map)end
 return L.Clustering(settings.zoneClustering,map)
end
function L.OfferPreference(settings)
 local choice=settings.mapOffers
 if choice==1 or choice==2 or choice==3 or choice==4 then return choice end
 if settings.starters~=false then return settings.miniOffers~=false and 1 or 2 end
 return settings.miniOffers~=false and 3 or 4
end
function L.MapOffers(settings,map)
 local choice=L.OfferPreference(settings)
 return choice==1 or choice==(map=='minimap'and 3 or 2)
end
function L.MapScaleOverride(settings)
 if settings.mapScaleOverride~=nil then return settings.mapScaleOverride==true end
 return (tonumber(settings.worldPinScale)or 100)~=100 or (tonumber(settings.miniPinScale)or 100)~=100
end
function L.MapPinScale(settings,map)
 if not L.MapScaleOverride(settings)then return end
 if map=='minimap'then return settings.miniPinScale end
 return settings.worldPinScale
end
function L.PinSize(base,percent,global)
 if global==nil then global=E.Settings('questing').iconScale end
 return base*math.max(60,math.min(160,tonumber(percent)or 100))
  *math.max(60,math.min(160,tonumber(global)or 100))/10000
end
local event=CreateFrame('Frame')
local installed,active,pending
local function shown(frame)return frame and frame:IsVisible()end
local function cfg()return E.Settings('questing')end
local changingNativeTracking
local function syncNativeLowLevelOffers()
 if changingNativeTracking or not(MINIMAP_TRACKING_TRIVIAL_QUESTS and GetNumTrackingTypes and GetTrackingInfo and SetTracking)then return end
 local db=EpochModsStormscionDB
 local name,realm=UnitName('player'),GetRealmName()
 if not db or not name or not realm then return end
 local key=name..' - '..realm
 local restore=db.nativeQuestTracking
 local previous=restore and restore[key]
 local hide=not not (active and cfg().hideLowLevelOffers)
 if not hide and not previous then event:UnregisterEvent('MINIMAP_UPDATE_TRACKING');return end
 event:RegisterEvent('MINIMAP_UPDATE_TRACKING')
 if InCombatLockdown()then event:RegisterEvent('PLAYER_REGEN_ENABLED');return end
 for index=1,GetNumTrackingTypes()do
  local label,_,checked=GetTrackingInfo(index)
  if label==MINIMAP_TRACKING_TRIVIAL_QUESTS then
   local on=checked==true or checked==1
   if on==hide then
    changingNativeTracking=true
    local ok=pcall(SetTracking,index)
    changingNativeTracking=nil
    if not ok then return end
    if hide then
     restore=restore or {};db.nativeQuestTracking=restore
     restore[key]=true
    end
   end
   if not hide then
    restore[key]=nil
    if not next(restore)then db.nativeQuestTracking=nil end
    event:UnregisterEvent('MINIMAP_UPDATE_TRACKING')
   end
   return
  end
 end
end
local function epochCoins()
 return L.Provider()=='Epoch'
end
function L.TrackingEnabled(settings,key)
 local enabled=settings['track_'..key]
 if key=='coins'then return enabled==true and epochCoins()end
 if enabled==nil then return key=='rares' end
 return enabled==true
end
function L.HasTracking(settings)
 if L.TrackingEnabled(settings,'coins')then return true end
 if type(settings.trackingSelected)~='table'then return false end
 for key,selected in pairs(settings.trackingSelected)do
  if selected and key~='search'and L.trackByKey[key]and L.TrackingEnabled(settings,key)then return true end
 end
 return false
end
local function metadata(name)
 local getMetadata=(E.Client and E.Client.GetAddOnMetadata)or GetAddOnMetadata
 return getMetadata and getMetadata(name,'Version')
end
local function pack(id)return metadata('StormUIQuestData'..id)=='1'end
function L.Provider(choice)
 choice=choice or cfg().provider
 if choice==2 then return 'Standard' end
 if choice==3 or pack('Epoch')then return 'Epoch' end
 return 'Standard'
end
function L.IsCommission(title,provider)
 return type(title)=='string'and title:find('^Commission for ')~=nil and (provider or L.Provider())=='Epoch'
end
function L.SuppressesCommission(title,settings,provider)
 return (settings or cfg()).hideCommissions and L.IsCommission(title,provider)
end
local function ignoreList(settings,provider)
 local lists=settings.ignoredQuests
 local list=type(lists)=='table'and lists[provider]
 return type(list)=='table'and list or nil
end
function L.IsIgnored(id,settings,provider)
 local list=ignoreList(settings,provider)
 return id and list and list[id]~=nil
end
local function refreshIgnoredQuests()
 if E.Questing and E.Questing.RefreshIgnoreList then E.Questing.RefreshIgnoreList()end
end
function L.IgnoreQuest(quest)
 if not quest or not quest.id then return end
 local settings=cfg()
 local provider=(E.QuestData and E.QuestData.provider)or L.Provider()
 if L.IsIgnored(quest.id,settings,provider)then return end
 local lists=settings.ignoredQuests
 if type(lists)~='table'then lists={};settings.ignoredQuests=lists end
 local list=ignoreList(settings,provider)
 if not list then list={};lists[provider]=list end
 list[quest.id]=quest.title or ('Quest %d'):format(quest.id)
 refreshIgnoredQuests()
 return true
end
local function ignoredOptions()
 local options={}
 for id,title in pairs(ignoreList(cfg(),L.Provider())or{})do
  options[#options+1]={value=id,label=title}
 end
 table.sort(options,function(a,b)
  if a.label==b.label then return a.value<b.value end
  return a.label<b.label
 end)
 if #options==0 then options[1]={label='No ignored quests',heading=true}end
 return options
end
local function restoreIgnoredQuest(id)
 local list=ignoreList(cfg(),L.Provider())
 if list and list[id]then list[id]=nil;refreshIgnoredQuests()end
end
local function clearIgnoredQuests()
 local settings,provider=cfg(),L.Provider()
 local list=ignoreList(settings,provider)
 if list and next(list)then settings.ignoredQuests[provider]=nil;refreshIgnoredQuests()end
end
function L.ChainsEnabled()
 return active and cfg().chainMarkers~=false
end
local function runtimeAvailable()
 return metadata(addon)~=nil
end
function L.Available(choice)
 return not not (runtimeAvailable() and pack(L.Provider(choice)))
end
function L.Conflict()
 return IsAddOnLoaded and (IsAddOnLoaded('pfQuest-wotlk')or IsAddOnLoaded('pfQuest')or IsAddOnLoaded('Questie')
  or IsAddOnLoaded('Questie-335')or IsAddOnLoaded('Questie-335-Epoch'))
end
function L.Status(choice)
 local provider=L.Provider(choice)
 if not runtimeAvailable()then return 'Install the Questing runtime, then restart WoW.' end
 if not pack(provider)then
  local label=provider=='Epoch'and 'Project Epoch'or 'Standard Wrath'
  return 'Install the '..label..' data pack, then restart WoW.'
 end
 if L.Conflict()then return 'Another quest addon is active. Disable pfQuest or Questie and reload to use Storm UI quest overlays and tooltips.' end
 return provider=='Epoch' and 'Using Project Epoch quest data.'or 'Using Standard Wrath quest data.'
end
local function loadRuntime()
 if E.Questing then return true end
 if L.failed or InCombatLockdown()then return end
 local ok=LoadAddOn(addon)
 if not ok or not E.Questing then L.failed=true;return end
 if active then
  event:UnregisterEvent('QUEST_LOG_UPDATE')
  E.Questing.ApplySettings(true,L.Provider())
 end
 return true
end
local function offerData()
 local provider=L.Provider()
 if not L.Available()or not loadRuntime()then return end
 local data,model=E.QuestData,E.QuestModel
 if not data or not model or (not data.selected or data.provider~=provider)and not data.Use(provider)then return end
 return data,model
end
function L.ItemOfferQuestID(title,questID,starterID,itemID)
 if starterID and questID then return starterID==questID and questID or nil end
 if not (starterID or itemID)then return end
 local locale=GetLocale and GetLocale()
 if not questID and locale and locale~='enUS'and locale~='enGB'then return end
 local data=offerData()
 if not data then return end
 if not starterID then
  local starts=data.ItemStarters(itemID)
  starterID=starts and tonumber(starts:match('^(%d+)|'))
 end
 if questID then return starterID==questID and questID or nil end
 local quest=starterID and data.Quest(starterID,true)
 if quest and quest.title==title then return starterID end
end
function L.OfferIsLowLevel(title,questID)
 if type(title)~='string'or not GetQuestDifficultyColor or not QuestDifficultyColors or not QuestDifficultyColors.trivial then return end
 local id=tonumber(questID)
 local locale=GetLocale and GetLocale()
 if not (id and id>0)and locale and locale~='enUS'and locale~='enGB'then return end
 local guid=UnitGUID('npc')
 if not (id and id>0 or guid)then return end
 local data,model=offerData()
 if not data then return end
 local function classify(quest)
  local level=model.QuestLevel(quest)
  local color=level and GetQuestDifficultyColor(level)
  if color then return color==QuestDifficultyColors.trivial end
 end
 if id and id>0 then
  local quest=data.Quest(id,true)
  if quest then return classify(quest)end
 end
 local ids=data.NPCOffers(model.NPCId(guid))
 if not ids then return end
 local match
 for value in ids:gmatch('%d+')do
  local quest=data.Quest(tonumber(value),true)
  if quest and quest.title==title then
   local low=classify(quest)
   if low==nil or (match~=nil and match~=low)then return end
   match=low
  end
 end
 return match
end
function L.Wake(surface,tooltip)
 if not active or L.Conflict()then return end
 if InCombatLockdown()and (not E.Questing or surface=='log' and L.ChainsEnabled())then
  pending=true;event:RegisterEvent('PLAYER_REGEN_ENABLED')
  if not E.Questing then return end
 end
 if not loadRuntime()then return end
 E.Questing.Wake(surface,tooltip)
end
local function hasQuests()
 local entries,quests=GetNumQuestLogEntries()
 return (quests or entries or 0)>0
end
local function needsQuests(settings)
 return settings.completionNotice~=false or (settings.minimap~=false and shown(Minimap))
  or (settings.nameplateIcons~=false and E.ModuleEnabled('nameplates'))
end
local function currentSurface()
 local s=cfg()
 if shown(WorldMapFrame)and s.worldMap~=false then return 'map' end
 if shown(QuestLogFrame)and (s.logAction~=false or s.chainMarkers~=false)then return 'log' end
 if L.searchPending or L.HasTracking(s)then return 'tracking' end
 if s.minimap~=false and L.MapOffers(s,'minimap')and shown(Minimap)and (not IsInInstance or not IsInInstance())then return 'mini' end
 if needsQuests(s)and hasQuests()then return 'objectives' end
end
function L.RequestSearch()
 if not active or not L.TrackingEnabled(cfg(),'search')then return end
 L.searchPending=true;L.Wake('tracking')
end
local function selectTracking(_,key)
 if key=='coins'then
  if active and epochCoins()then
   local settings=cfg();settings.track_coins=settings.track_coins~=true
   L.Wake('tracking')
  end
  return
 end
 if not active or not L.TrackingEnabled(cfg(),key)then return end
 if key=='search'then L.RequestSearch();return end
 local settings=cfg()
 if type(settings.trackingSelected)~='table'then settings.trackingSelected={}end
 local selected=settings.trackingSelected
 selected[key]=not selected[key]or nil
 L.Wake('tracking')
end
local function trackingMenuOption(settings,key)
 if key=='coins'then return epochCoins()end
 return L.TrackingEnabled(settings,key)
end
local function installTrackingMenu()
 local dropdown=MiniMapTrackingDropDown
 local initialize=dropdown and (dropdown.initialize or MiniMapTrackingDropDown_Initialize)
 if not initialize then return end
 local menu='StormUIQuestTracking'
 dropdown.initialize=function(self,level,menuList)
  if menuList==menu or (level==2 and UIDROPDOWNMENU_MENU_VALUE==menu)then
   if not active then return end
   local settings=cfg()
   local selected=settings.trackingSelected
   for _,option in ipairs(L.tracking)do
    local key=option[1]
    if trackingMenuOption(settings,key)then
     local info=UIDropDownMenu_CreateInfo()
     info.text,info.func,info.arg1,info.icon=option[2],selectTracking,key,L.art[key]
     info.isNotRadio=true
     info.notCheckable=key=='search'
     if key=='coins'then info.checked=L.TrackingEnabled(settings,key)
     else info.checked=type(selected)=='table'and selected[key]or false end
     UIDropDownMenu_AddButton(info,level or 2)
    end
   end
   if E.QuestTracking and E.QuestTracking.SearchVisible(settings)then
    local info=UIDropDownMenu_CreateInfo()
    info.text,info.notCheckable='Clear location search',true
    info.func=function()E.QuestTracking.ClearSearch();L.Wake('tracking')end
    UIDropDownMenu_AddButton(info,level or 2)
   end
   return
  end
  initialize(self,level,menuList)
  if not active or (level and level~=1)then return end
  local settings=cfg()
  for _,option in ipairs(L.tracking)do
   if trackingMenuOption(settings,option[1])then
    local info=UIDropDownMenu_CreateInfo()
    info.text,info.value,info.menuList='Storm UI tracking',menu,menu
    info.hasArrow,info.notCheckable=true,true
    UIDropDownMenu_AddButton(info,1)
    return
   end
  end
 end
end
function L.RefreshNameplates()
 if active and E.ModuleEnabled('nameplates')and cfg().nameplateIcons~=false and hasQuests()then L.Wake('plates')end
end
local function refreshLogChains()
 local search=E.QuestSearch
 if not search then return end
 if L.ChainsEnabled()and not search.hooked then search.ApplySettings()
 elseif shown(QuestLogFrame)then search.Render()end
end
local function install()
 if installed then return end
 installed=true
 installTrackingMenu()
 if WorldMapFrame then WorldMapFrame:HookScript('OnShow',function()if active and (cfg().worldMap~=false or L.HasTracking(cfg()))then L.Wake('map')end end)end
 if QuestLogFrame then QuestLogFrame:HookScript('OnShow',function()
  if active and (cfg().logAction~=false or cfg().chainMarkers~=false)then
   L.Wake('log');refreshLogChains()
  end
 end)end
 if Minimap then Minimap:HookScript('OnShow',function()
  if not active then return end
  local settings=cfg()
  if settings.minimap~=false and (L.MapOffers(settings,'minimap')or hasQuests())or L.HasTracking(settings)then L.Wake('mini')end
 end)end
 if GameTooltip then
  GameTooltip:HookScript('OnShow',function(tooltip)
   if not active or E.Questing or not WorldFrame then return end
   local settings=cfg()
   if settings.npcOffers==false and (settings.npcTooltips==false or not hasQuests())then return end
   local owner=tooltip:GetOwner()
   local focus=GetMouseFocus and GetMouseFocus()
   if (owner==WorldFrame or (owner==UIParent or not owner)and focus==WorldFrame)
      and (not focus or focus==WorldFrame)and not tooltip:GetUnit()and not tooltip:GetItem()then L.Wake('object',tooltip)end
  end)
  GameTooltip:HookScript('OnTooltipSetUnit',function(tooltip)
   if not active then return end
   local settings=cfg()
   if settings.npcTooltips~=false and hasQuests()then L.Wake('unit',tooltip);return end
   if settings.npcOffers~=false then
    local _,unit=tooltip:GetUnit()
    if unit and (not UnitIsPlayer or not UnitIsPlayer(unit))and (not UnitCanAttack or not UnitCanAttack('player',unit))then L.Wake('unit',tooltip)end
   end
  end)
  GameTooltip:HookScript('OnTooltipSetItem',function(tooltip)
   if active and cfg().itemTooltips~=false then L.Wake('item',tooltip)end
  end)
 end
 if ItemRefTooltip then
  ItemRefTooltip:HookScript('OnTooltipSetItem',function(tooltip)
   if active and cfg().itemTooltips~=false then L.Wake('item',tooltip)end
  end)
 end
end
function L.ApplyVisualSetting(key)
 if key~='dungeonPanelOpacity'then return false end
 if E.QuestViews then E.QuestViews.RefreshDungeonOpacity()end
 return true
end
function L.ApplySettings()
 local nextState=E.ModuleEnabled('questing')and L.Available()and not L.Conflict()
 if active~=nextState then L.failed=nil end
 active=nextState
 if not active then
  L.searchPending=nil
  pending=nil;event:UnregisterEvent('PLAYER_REGEN_ENABLED');event:UnregisterEvent('QUEST_LOG_UPDATE')
  event:UnregisterEvent('ADDON_LOADED')
  syncNativeLowLevelOffers()
  if E.Questing then E.Questing.ApplySettings(false)end
  refreshLogChains()
  return
 end
 syncNativeLowLevelOffers()
 install()
 event:RegisterEvent('ADDON_LOADED')
 if E.Questing then E.Questing.ApplySettings(true,L.Provider())
 elseif cfg().completionNotice~=false or cfg().minimap~=false or cfg().nameplateIcons~=false then event:RegisterEvent('QUEST_LOG_UPDATE')
 else event:UnregisterEvent('QUEST_LOG_UPDATE')end
 local surface=currentSurface()
 if surface then L.Wake(surface)end
 refreshLogChains()
end
local function badgeFields()
 return {
  {module='questing',key='nameplateIcons',label='Show quest objective icons',type='toggle',default=true,
   tooltip='Shows quest objectives and tracked rares beside the health bar on Storm UI nameplates.'},
  {module='questing',key='nameplateScale',label='Quest icon size (%)',type='range',min=60,max=160,step=5,default=100,
   visibleWhen={key='nameplateIcons',equals=true}},
 }
end
local schema={title='Questing',description='Find objectives, quest givers and turn-ins on Blizzard maps. Data loads as you use it.',sections={
 {id='quest_pins',title='Map pins',fields={
  {key='mapClustering',label='Clustering',type='select',options={'Recommended','Off','Minimal','Medium','Per map'},
   getDefault=function()return L.ClusteringPreference(cfg())end,
   tooltip='Recommended uses Medium on the zone map and Off on the minimap. Off keeps exact locations. Continent and world maps keep their summaries.'},
  {key='zoneClustering',label='Zone-map clustering',type='select',options={'Off','Minimal','Medium'},default=clusteringDefaults.zone,
   visible=function()return L.ClusteringPreference(cfg())==5 end},
  {key='miniClustering',label='Minimap clustering',type='select',options={'Off','Minimal','Medium'},default=clusteringDefaults.minimap,
   visible=function()return L.ClusteringPreference(cfg())==5 end},
  {key='miniExpandSpawns',label='Reveal grouped spawns on hover',type='toggle',default=true,
   visible=function()
    local s=cfg()
    return L.MapClustering(s)==3 or L.MapClustering(s,'minimap')==3
   end,
   tooltip='Medium groups recorded spawns. Hover a grouped marker to reveal the quest’s exact locations as colored circles.'},
  {key='iconScale',label='Questing icon size (%)',type='range',min=60,max=160,step=5,default=100,
   tooltip='Scales quest and tracking icons, counts and quest nameplate badges.'},
  {key='mapScaleOverride',label='Adjust size separately by map',type='toggle',
   getDefault=function()return L.MapScaleOverride(cfg())end,
   override={key='iconScale',label='Shared questing scale',default=100,unit='%'},
   tooltip='Fine-tune how the shared icon size applies on each map.'},
  {key='worldPinScale',label='World-map size (%)',type='range',min=60,max=160,step=5,default=100,
   override={key='iconScale',label='Shared questing scale',default=100,unit='%'},
   tooltip='Multiplies the shared questing scale. 100% uses the shared size.',
   visible=function()return L.MapScaleOverride(cfg())end},
  {key='miniPinScale',label='Minimap size (%)',type='range',min=60,max=160,step=5,default=100,
   override={key='iconScale',label='Shared questing scale',default=100,unit='%'},
   tooltip='Multiplies the shared questing scale. 100% uses the shared size.',
   visible=function()return L.MapScaleOverride(cfg())end},
  {key='mapOffers',label='Quest offer overlay',type='select',options={'Both maps','World map only','Minimap only','Neither map'},
   getDefault=function()return L.OfferPreference(cfg())end,
   tooltip='Adds eligible offers and quests that unlock within two levels.'},
  {key='overviewOfferClusters',label='Cluster quest offers on overview maps',type='toggle',default=false,
   visible=function()local s=cfg();return s.worldMap~=false and L.MapOffers(s)end,
   tooltip='Shows one quest-offer marker per zone on continent and world maps. Click a cluster to see the quests.'},
  {key='hideLowLevelOffers',label='Hide low-level quest offers',type='toggle',default=false,
   tooltip='Hides gray quest offers on maps and NPC tooltips, including native Low Level Quests tracking on the minimap. Active quests stay visible.'},
  {key='hidePvPQuests',label='Hide PvP quests',type='toggle',default=false,
   tooltip='Hides PvP quests, including Call to Skirmish, from Storm UI quest pins and tooltips.'},
  {key='hideClothTurnIns',label='Hide cloth reputation quests',type='toggle',default=false,
   tooltip='Hides cloth donations and repeat turn-ins from Storm UI quest markers and tooltips.'},
  {key='hideCommissions',label='Hide Project Epoch commissions',type='toggle',default=false,
   tooltip='Hides Project Epoch profession commissions from quest markers and tooltips, and skips them when automatically accepting quests.'},
  {key='trackedOnly',label='Show watched objectives only',type='toggle',default=false,
   tooltip='Limits pins to watched quests and completed gray turn-ins. Focusing a specific quest takes priority.'},
 }},
 {id='quest_map',title='World map',fields={
  {key='worldMap',label='Show quest pins on the world map',type='toggle',default=true,
   tooltip='Adds active quests to zone, continent and Azeroth maps. Use Hide quest pins on the map to save visibility for that view.'},
  {key='dungeonPanelOpacity',label='Dungeon quest background opacity (%)',type='range',min=0,max=100,step=5,default=80,stableDrag=true,
   visibleWhen={key='worldMap',equals=true},tooltip='Adjust the background behind the dungeon quest list.'},
 }},
 {id='quest_minimap',title='Minimap',fields={
  {key='minimap',label='Show nearby objectives and turn-ins',type='toggle',default=true,
   tooltip='Shows local active quests on the minimap. Uses the current minimap shape, zoom and rotation.'},
  {key='nativeMinimapEndpoints',label='Use native quest endpoints',type='toggle',default=true,
   visible=function()return L.Provider()=='Epoch'end,
   tooltip='Uses Blizzard markers for quest givers on Epoch. Ready hand-ins stay visible until Storm UI detects the matching native marker.'},
 }},
 {id='quest_badges',title='Nameplates',fields=badgeFields()},
 {id='quest_context',title='Quest log and tooltips',fields={
  {key='completionNotice',label='Quest completion banner',type='toggle',default=true,
   tooltip='Fades in a centered gold notification when a quest becomes ready to turn in.'},
  {key='logAction',label='Show on map in the quest log',type='toggle',default=true},
  {key='chainMarkers',label='Notable and major quest chains',type='toggle',default=true,
   tooltip='Marks chains with four or more steps in the quest log and in map tooltips. Hover the log icon or hold Shift on a map pin for details.'},
  {key='npcTooltips',label='Active quests on world tooltips',type='toggle',default=true},
  {key='npcOffers',label='Quest offers on giver tooltips',type='toggle',default=true},
  {key='itemTooltips',label='Quest details on item tooltips',type='toggle',default=true,
   tooltip='Shows quest names and objective progress on bag items, including collected items that are ready to turn in.'},
 }},
 {id='quest_ignored',title='Ignored Quests',fields={
  {type='action',label='Restore an ignored quest',menu=ignoredOptions,choose=restoreIgnoredQuest,
   tooltip='View ignored quests for this data pack and select one to show it again. Shift-click a quest pin or dungeon quest to ignore it.'},
  {type='action',label='Clear ignore list',action=clearIgnoredQuests,
   tooltip='Show every ignored quest for the current data pack again.'},
 }},
 {id='quest_data',title='Quest data',fields={
  {key='provider',label='Data pack',type='select',default=1,options={'Automatic','Standard Wrath','Project Epoch'},
   tooltip='Automatic uses Project Epoch when that pack is installed. Choose Standard Wrath for other realms.'},
  {type='action',label='Check installed data',action=function()E.Print(L.Status())end},
 }},
}}
local trackingFields={}
for _,option in ipairs(L.tracking)do
 local key=option[1]
 local field={key='track_'..key,label=option[2],type='toggle',default=key=='rares',
  tooltip='Adds this option to the Blizzard minimap tracking menu. Select it there to load its data.'}
 if key=='coins'then
  field.visible=epochCoins
  field.aliases={'Epoch coins','Numismatist','coin locations'}
  field.tooltip='Show collectible Epoch coins on the zone map and minimap. This also controls Hidden coins in the minimap tracking menu.'
 end
 trackingFields[#trackingFields+1]=field
end
schema.sections[#schema.sections+1]={id='quest_tracking',title='Tracking',fields=trackingFields}
local defaults={enabled=false}
for _,section in ipairs(schema.sections)do
 for _,field in ipairs(section.fields)do if field.key then defaults[field.key]=field.default end end
end
if E.Profiles then E.Profiles.RegisterDefaults('questing',defaults)end
C.RegisterModule('questing',L,schema)
local function openSection(section)
 if not E.OpenConfig then return end
 E.OpenConfig()
 if not(E.SelectConfigSection and E.SelectConfigSection('questing',section))and E.SelectConfigPage then E.SelectConfigPage('questing')end
end
local tooltips=C.schemas and C.schemas.tooltips
for _,section in ipairs(tooltips and tooltips.sections or{})do
 if section.id=='tooltipStyle'then
  section.fields[#section.fields+1]={type='action',label='Quest tooltip details',
   action=function()openSection('quest_context')end}
  break
 end
end
local plates=C.schemas and C.schemas.nameplates
if plates then
 plates.sections[#plates.sections+1]={id='quest_badges',title='Quest objectives',fields={
  {type='action',label='Quest objective icons',action=function()openSection('quest_badges')end},
 },visible=function()return E.ModuleEnabled('questing')end}
end
event:RegisterEvent('PLAYER_LOGIN')
event:SetScript('OnEvent',function(_,name)
 if name=='PLAYER_LOGIN'then event:UnregisterEvent(name);L.ApplySettings()
 elseif name=='PLAYER_REGEN_ENABLED'then
  event:UnregisterEvent(name)
  syncNativeLowLevelOffers()
  if pending then pending=nil;local surface=currentSurface();if surface then L.Wake(surface)end;refreshLogChains()end
 elseif name=='MINIMAP_UPDATE_TRACKING'then syncNativeLowLevelOffers()
 elseif name=='ADDON_LOADED'then if active and L.Conflict()then L.ApplySettings()end
 elseif active and needsQuests(cfg())and hasQuests()then L.Wake('objectives')end
end)
end
