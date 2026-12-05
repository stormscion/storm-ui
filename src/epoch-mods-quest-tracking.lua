do
local E=EpochModsStormscion
local L,D,V,M=E.QuestingLoader,E.QuestData,E.QuestViews,E.QuestModel
local T={}
E.QuestTracking=T
local data,attempted={},{}
local regions={Azeroth='Eastern',Kalimdor='Kalimdor',Expansion01='Outland',Northrend='Northrend'}
local searchSelection
local rareCache={}
local coinMaps

function T.Register(provider,category,zones)
 data[provider]=data[provider]or {}
 data[provider][category]=zones
end
local function rows(category,token)
 local provider=D.provider
 if not provider or not token then return end
 local zones=data[provider]and data[provider][category]
 local key=provider..':'..category
 if not zones and not attempted[key]and not InCombatLockdown()then
  attempted[key]=true
  local addon='StormUIQuestData'..provider..'Track'..category:sub(1,1):upper()..category:sub(2)
  if not IsAddOnLoaded(addon)then LoadAddOn(addon)end
  zones=data[provider]and data[provider][category]
 end
 return zones and zones[token]
end
local function fields(line)
 return line:match('^(-?%d+)|([^|]*)|([^|]*)|(%d+)|(%d+)|(%d+)|([%da-f]+)$')
end
local function record(id,name,condition,low,high,rank,points)
 return {id=tonumber(id),name=name,condition=condition,low=tonumber(low),high=tonumber(high),rank=tonumber(rank),points=points}
end
function T.SearchVisible(settings)
 return searchSelection~=nil and L.TrackingEnabled(settings,'search')
end
function T.ClearSearch()
 searchSelection=nil
end
function T.ClearCoins()
 coinMaps=nil
end
local function indexCoins(yield)
 local maps={}
 -- Epoch's Numismatist chain uses these 40 item-started quests.
 for id=26127,26166 do
  local quest=D.Quest(id)
  for _,ref in ipairs(quest and quest.refs or {})do
   if ref.role=='S'and ref.kind=='I'and ref.id==60041+id-26127 then
    local coin={id=id,item=ref.id,name=quest.title,ref=ref}
    local seen={}
    for token in ref.points:gmatch('([^;,@]+)@?%d*,[%d,]+')do
     if not seen[token]then
      local list=maps[token]or {};maps[token]=list
      list[#list+1]=coin;seen[token]=true
     end
    end
   end
  end
  yield()
 end
 return maps
end
function T.CollectCoins(buckets,token,settings,clustering,yield)
 if not token or D.provider~='Epoch'or not L.TrackingEnabled(settings,'coins')then return end
 if not coinMaps then
  if InCombatLockdown()then return end
  coinMaps=indexCoins(yield)
 end
 local coins=coinMaps[token]
 if not coins then return end
 local function collect(x,y,coin)
  V.CollectTracking(buckets,x,y,coin,'coins',clustering)
 end
 for _,coin in ipairs(coins)do
  if not M.active[coin.id]and not(M.complete and M.complete[coin.id])
     and not(GetItemCount and (GetItemCount(coin.item,true)or 0)>0)then
   V.Points(coin,token,collect)
  end
 end
end
function T.RareContext(token,settings)
 local selected=settings.trackingSelected
 if not token or type(selected)~='table'or not selected.rares or not L.TrackingEnabled(settings,'rares')then return end
 local pack=data[D.provider]and data[D.provider].rares
 local packed=pack and pack[token]
 if not packed then return end
 if rareCache.token~=token or rareCache.pack~=pack then
  local ids,names={},{}
  for line in packed:gmatch('[^\n]+')do
   local rawID,name=fields(line)
   local id=tonumber(rawID)
   if id and id>0 then
    ids[id]='rares'
    if names[name]==nil then names[name]={symbol='rares',id=id}
    else names[name]=false end
   end
  end
  rareCache={token=token,pack=pack,ids=ids,names=names}
 end
 return rareCache.ids,rareCache.names
end
local function plot(record,category,buckets,clustering,yield)
 V.DecodePoints(record.points,function(x,y)
  V.CollectTracking(buckets,x,y,record,category,clustering)
 end,yield)
end
function T.Collect(buckets,token,settings,clustering,yield)
 local selected=settings.trackingSelected
 if type(selected)=='table'then
  local faction=UnitFactionGroup and UnitFactionGroup('player')
  local side=faction=='Alliance'and 'A'or faction=='Horde'and 'H'
  local ranks
  for _,option in ipairs(L.tracking)do
   local category,_,skill=unpack(option)
   if category~='search'and category~='coins'and selected[category]and L.TrackingEnabled(settings,category)then
    local learned
    if skill then
     ranks=ranks or M.SkillRanks()
     local name=GetSpellInfo and GetSpellInfo(skill)
     learned=name and ranks[name]
    end
    local packed=(not skill or learned)and rows(category,token)
    if packed then
     local scanned=0
     for line in packed:gmatch('[^\n]+')do
      local id,name,condition,low,high,rank,points=fields(line)
      if id then
       local required=tonumber(condition)
       local factionOK=not condition:find('[AH]')or not side or condition:find(side,1,true)
       if factionOK and (not skill or learned>=(required or 0))then
        plot(record(id,name,condition,low,high,rank,points),category,buckets,clustering,yield)
       end
      end
      scanned=scanned+1
      if scanned%64==0 then yield()end
     end
    end
    yield()
   end
  end
 end
 T.CollectCoins(buckets,token,settings,clustering,yield)
 if T.SearchVisible(settings)and searchSelection.token==token then
  plot(searchSelection.record,'search',buckets,1,yield)
 end
end
function T.OpenSearch(token)
 local map=token and D.Map(token)
 if not map or not map[5]then E.Print('Open a zone map to search for NPCs and objects.');return end
 local packed=rows('search'..(regions[map[5]]or 'Other'),token)
 if not packed or not E.ShowSpellSearch then E.Print('Location search data is unavailable for this zone.');return end
 local anchor=MiniMapTrackingButton or MiniMapTracking or Minimap
 local function filter(query)
  local results={}
  for line in packed:gmatch('[^\n]+')do
   local id,name,condition,low,high,rank,points=fields(line)
   if name and name:lower():find(query,1,true)then
    local result=record(id,name,condition,low,high,rank,points)
    results[#results+1]={name=name,detail=result.id>0 and 'NPC'or 'Object',icon=L.art.search,value=result}
   end
   if #results>=96 then break end
  end
  return results
 end
 E.ShowSpellSearch(anchor,function(result)
  searchSelection={token=token,record=result}
  if WorldMapFrame and not WorldMapFrame:IsVisible()and ToggleWorldMap and not InCombatLockdown()then ToggleWorldMap()end
  L.Wake('tracking')
 end,{title='Find an NPC or object · '..map[3],prompt='Type a name to search this zone',empty='No matching NPCs or objects',find=filter})
end
end
