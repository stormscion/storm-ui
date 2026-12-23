do
local E=EpochModsStormscion
local D={directories={},shards={},spawns={},offers={},dungeonDetails={}}
E.QuestData=D
local prefix='StormUIQuestData'
local cache,order,cursor={}, {}, 0
local maxDecoded=512

function D.Register(provider,version,routes,starters,items,maps,spawns,levels,npcStarters,npcSides,categories,dungeonStarters,outdoorZones)
 if version~=1 then return end
 local index={}
 for addon,ids in pairs(routes)do
  for id in ids:gmatch('%d+')do index[tonumber(id)]=addon end
 end
 D.directories[provider]={index=index,starters=starters,items=items,maps=maps,spawns=spawns,levels=levels,
  npcStarters=npcStarters,npcSides=npcSides,categories=categories,dungeonStarters=dungeonStarters,outdoorZones=outdoorZones}
end
function D.GiverAllowed(kind,id,faction)
 local sides=kind=='U'and faction and D.selected and D.selected.npcSides
 local side=sides and sides[id]
 return not side or side==faction
end
function D.NPCOffers(id)
 local index=D.selected and D.selected.npcStarters
 return index and index[id]
end
function D.NPCStats(id)
 local levels=D.selected and D.selected.levels
 local data=levels and levels[id]
 if data then return math.floor(data/1048576),math.floor(data/1024)%1024,data%1024 end
end
function D.RegisterShard(name,records)D.shards[name]=records end
function D.RegisterOffers(provider,offers)D.offers[provider]=offers end
local askedOffers={}
function D.OfferText(id)
 local provider=D.provider
 if not provider then return end
 local data=D.offers[provider]
 if not data and not askedOffers[provider]and not InCombatLockdown()then
  askedOffers[provider]=true
  local addon=prefix..provider..'Offers'
  if not IsAddOnLoaded(addon)then LoadAddOn(addon)end
  data=D.offers[provider]
 end
 return data and data[id]
end
function D.RegisterDungeonDetails(provider,details)D.dungeonDetails[provider]=details end
function D.DungeonDetails(id)
 D.OfferText(id)
 local details=D.dungeonDetails[D.provider]
 return details and details[id]
end
function D.RegisterSpawns(provider,zones)
 local known=D.spawns[provider]or{};D.spawns[provider]=known
 for token,rows in pairs(zones)do known[token]=rows end
end
function D.Spawns(token)
 local index=D.selected and D.selected.spawns
 local addon=index and index[token]
 if not addon then return end
 local known=D.spawns[D.provider]
 if known and known[token]then return known[token]end
 if not InCombatLockdown()and not IsAddOnLoaded(addon)then
  LoadAddOn(addon)
  known=D.spawns[D.provider]
  return known and known[token]
 end
end
function D.Clear()
 cache,order,cursor={}, {},0
end
local function directory(provider)
 local data=D.directories[provider]
 if not data and not InCombatLockdown() then
  local addon=prefix..provider
  if not IsAddOnLoaded(addon)then LoadAddOn(addon)end
  data=D.directories[provider]
 end
 return data
end
function D.Use(provider)
 if D.provider~=provider then D.provider=provider;D.Clear()end
 D.selected=directory(provider)
 return D.selected~=nil
end
local function fields(line)
 local values={}
 for field in (line..'|'):gmatch('(.-)|')do values[#values+1]=field end
 return values
end
local function decode(id,raw)
 local header=raw:match('^[^\n]+')
 local title,level,races,classes,prior,blocked,skill,rank,maximum,exclusive,recommended=unpack(fields(header))
 local category,dungeon
 local classifications=D.selected.categories
 local data=classifications and classifications[id]
 if data then category,dungeon=data:match('^([^|]+)|?([^|]*)')end
 return {id=id,title=title,level=tonumber(level),races=tonumber(races),classes=tonumber(classes),
  prior=prior,blocked=blocked=='1',skill=tonumber(skill),rank=tonumber(rank),maximum=tonumber(maximum),
  exclusive=exclusive,recommended=tonumber(recommended)or 0,category=category,
  dungeon=dungeon~=''and dungeon or nil,raw=raw}
end
local function readRefs(quest)
 quest.refs={}
 for line in quest.raw:gmatch('\n([^\n]+)')do
  local role,kind,ident,count,name,units,points,packedSources,packedRates,objectiveText,objectIds=unpack(fields(line))
  local requiredObjects
  if objectIds and objectIds~=''then
   requiredObjects={}
   for id in objectIds:gmatch('%d+')do requiredObjects[#requiredObjects+1]=tonumber(id)end
  end
  quest.refs[#quest.refs+1]={role=role,kind=kind,id=tonumber(ident),count=tonumber(count),name=name,units=units,points=points,
   alternateTurnIn=role=='F'and points:find(',%d+,%d+.-,%d+,%d+')~=nil or nil,
   packedSources=packedSources~=''and packedSources or nil,packedRates=packedRates,
   objectiveText=objectiveText~=''and objectiveText or nil,requiredObjects=requiredObjects}
 end
 quest.raw=nil
end
function D.Sources(ref)
 if not ref.packedSources then return end
 local sources=ref.sources
 if not sources then
  sources={};ref.sources=sources
  for kind,id,rate,name in ref.packedSources:gmatch('([UOV]),(%d+),([^,]*),([^;]*)')do
   sources[#sources+1]={kind=kind,id=tonumber(id),rate=tonumber(rate),name=name}
  end
 end
 return sources
end
function D.Source(ref,index)
 local sources=index and D.Sources(ref)
 return sources and sources[index]
end
function D.SourceRate(ref,kind,id)
 if ref.kind~='I'or (kind~='U'and kind~='O')then return end
 local rate,found,conflict
 local function add(value)
  if found and rate~=value then conflict=true end
  rate,found=value,true
 end
 for _,source in ipairs(D.Sources(ref)or {})do
  if source.kind==kind and source.id==id then add(source.rate)end
 end
 if kind=='U'and ref.packedRates then
  for npc,value in ref.packedRates:gmatch('(%d+),([^;]*)')do
   if tonumber(npc)==id then add(tonumber(value))end
  end
 end
 if conflict then return nil,true,true end
 return rate,found,false
end
function D.DropRate(ref,npc)
 return D.SourceRate(ref,'U',npc)
end
function D.Quest(id,headerOnly)
 local cached=cache[id]
 if cached then
  if not headerOnly and not cached.refs then readRefs(cached)end
  return cached
 end
 local directory=D.selected
 if not directory then return end
 local addon=directory.index[id]
 if not addon then return end
 local rows=D.shards[addon]
 if not rows and not InCombatLockdown()then
  if not IsAddOnLoaded(addon)then LoadAddOn(addon)end
  rows=D.shards[addon]
 end
 if not rows or not rows[id]then return end
 local record=decode(id,rows[id])
 if not headerOnly then readRefs(record)end
 cursor=cursor%maxDecoded+1
 if order[cursor]then cache[order[cursor]]=nil end
 order[cursor]=id;cache[id]=record
 return record
end
function D.Starters(token)return D.selected and D.selected.starters[token]end
-- Native WorldMapArea IDs from the supported 3.3.5 and Epoch client DBCs.
-- Dungeon floor maps can have zero outdoor bounds and be absent from D.Map.
local northernDungeons={'Northrend',{
 {522,"Ahn'kahet: The Old Kingdom"},{533,'Azjol-Nerub'},{534,"Drak'Tharon Keep"},{530,'Gundrak'},
 {603,'Halls of Reflection'},{525,'Halls of Lightning'},{526,'Halls of Stone'},{602,'Pit of Saron'},
 {521,'The Culling of Stratholme'},{601,'The Forge of Souls'},{520,'The Nexus'},{528,'The Oculus'},
 {542,'Trial of the Champion'},{523,'Utgarde Keep'},{524,'Utgarde Pinnacle'},{536,'Violet Hold'},
}}
local northernRaids={'Northrend raids',{
 {604,'Icecrown Citadel'},{535,'Naxxramas'},{527,'The Eye of Eternity'},{531,'The Obsidian Sanctum'},
 {609,'The Ruby Sanctum'},{543,'Trial of the Crusader'},{529,'Ulduar'},{532,'Vault of Archavon'},
}}
local standardDungeonGroups={northernDungeons,northernRaids}
local epochDungeonGroups={
 {'Eastern Kingdoms',{
  {704,'Blackrock Depths'},{721,'Blackrock Spire'},{691,'Gnomeregan'},{762,'Scarlet Monastery'},
  {763,'Scholomance'},{764,'Shadowfang Keep'},{690,'Stormwind Stockade'},{765,'Stratholme'},
  {9003,'The Deadmines'},{692,'Uldaman'},
 }},
 {'Kalimdor',{
  {688,'Blackfathom Deeps'},{699,'Dire Maul'},{750,'Maraudon'},{680,'Ragefire Chasm'},
  {760,'Razorfen Downs'},{761,'Razorfen Kraul'},{687,'Sunken Temple'},{9002,'Wailing Caverns'},{686,"Zul'Farrak"},
 }},
 {'Classic raids',{
  {766,"Ahn'Qiraj Temple"},{755,'Blackwing Lair'},{696,'Molten Core'},{718,"Onyxia's Lair"},
  {717,"Ruins of Ahn'Qiraj"},{697,"Zul'Gurub"},
 }},
 {'Epoch',{{9000,'Glittermurk Mines'},{9001,'Tol Barad'}}},
 northernDungeons,northernRaids,
}
function D.DungeonMapGroups()
 return D.provider=='Epoch'and epochDungeonGroups or standardDungeonGroups
end
-- Map selection can come from Blizzard, another addon, or a floor change.
-- Resolve the displayed chart without requiring a click in our own picker.
local dungeonLookups={}
function D.BrowsedDungeon(area,token)
 local groups=D.DungeonMapGroups()
 local lookup=dungeonLookups[groups]
 if not lookup then
  lookup={}
  for _,group in ipairs(groups)do
   for _,map in ipairs(group[2])do
    lookup[map[1]]=map[2]
    lookup[map[2]:lower():gsub('[^a-z0-9]','')]=map[2]
   end
  end
  dungeonLookups[groups]=lookup
 end
 local normalized=token and token:lower():gsub('[^a-z0-9]','')
 -- Share the optional loot index's map aliases without loading any loot pack.
 local index=E.DungeonLootIndex
 local dataset=index and index[D.provider]
 local key=dataset and dataset.tokens[normalized]
 if key then return dataset.names[key]end
 if lookup[normalized]then return lookup[normalized]end
 key=dataset and dataset.areas[area]
 return key and dataset.names[key]or lookup[area]
end
-- Maps with named wings whose English labels are missing from the 3.3.5 strings.
local dungeonWingNames={
 SCARLETMONASTERY={'Graveyard','Library','Armory','Cathedral'},
 DIREMAUL={'Gordok Commons','Capital Gardens 1','Capital Gardens 2','Capital Gardens 3','Warpwood Quarter 1','Warpwood Quarter 2'},
 BLACKROCKDEPTHS={'Detention Block','Shadowforge City'},
 STRATHOLME={'Main Gate','Service Entrance'},
}
function D.DungeonLevelName(token,level,terrain,count)
 local key=(token or ''):upper()
 local names=dungeonWingNames[key]
 local offset=terrain and 1 or 0
 local index=level-offset
 local native=_G['DUNGEON_FLOOR_'..key..index]
 return native or names and count==#names+offset and names[index] or ('Floor %d'):format(level)
end
local instanceAliases={
 ['stormwind stockades']='stormwind stockade',stockades='stormwind stockade',stockade='stormwind stockade',
 ['temple of atal\'hakkar']='sunken temple', ['temple of atalhakkar']='sunken temple',
 ['baradin hold']='tol barad',
 ['black morass']='opening of the dark portal',['old hillsbrad foothills']='escape from durnholde',
}
local function instanceKey(name)
 local key=name:lower()
 if key:find('^scarlet monastery:')then return 'scarlet monastery'end
 key=(key:match('^[^:]+:%s*(.+)$')or key):gsub('^the%s+','')
 if key:find('^scarlet monastery ')then return 'scarlet monastery'end
 return instanceAliases[key]or key
end
function D.SameInstance(a,b)return a and b and instanceKey(a)==instanceKey(b)end
function D.InstanceKey(name)return type(name)=='string'and instanceKey(name)or nil end
local function scarletWing(name)
 for floor,wing in ipairs(dungeonWingNames.SCARLETMONASTERY)do
  if name:lower():find(wing:lower(),1,true)then return floor end
 end
end
-- Read the client's saved-instance list only while the preparation card
-- is open. An empty list says nothing about unsaved resets or entry limits.
function D.DungeonLockout(name,difficulty)
 local count=GetNumSavedInstances and GetNumSavedInstances()
 if type(count)~='number'or not GetSavedInstanceInfo then return 'Lockout unavailable' end
 -- The quest index combines Scarlet wings, but some realms save each separately.
 local wing
 if D.SameInstance(name,'Scarlet Monastery')then
  if GetMapInfo and GetMapInfo()=='ScarletMonastery'and GetCurrentMapDungeonLevel then
   local floor=(GetCurrentMapDungeonLevel()or 0)-(DungeonUsesTerrainMap and DungeonUsesTerrainMap()and 1 or 0)
   if dungeonWingNames.SCARLETMONASTERY[floor]then wing=floor end
  end
  wing=wing or scarletWing(name)
 end
 local shortest,matches,unknown=nil,0,false
 for i=1,count do
  local title,_,seconds,mode,locked,extended=GetSavedInstanceInfo(i)
  if not title then unknown=true
  elseif D.SameInstance(title,name)and (not difficulty or not mode or difficulty==mode)then
   local savedWing=wing and scarletWing(title)
   if not savedWing or savedWing==wing then
    if type(seconds)~='number'or locked==nil or difficulty and not mode then unknown=true
    elseif seconds>0 and (locked==true or locked==1 or extended==true or extended==1)then
     matches=matches+1
     shortest=math.min(shortest or seconds,seconds)
    end
   end
  end
 end
 if not shortest then return unknown and 'Lockout unavailable'or 'No saved lockout listed'end
 local minutes=math.ceil(shortest/60)
 local duration=minutes>=60 and ('%dh %02dm'):format(math.floor(minutes/60),minutes%60)or minutes..'m'
 return (matches>1 and matches..' saves · Next reset 'or 'Saved · Reset in ')..duration
end
-- The Naralex event starts through dungeon dialogue and has no quest-giver row.
local naralexEvent={instance='Wailing Caverns',
 instructions='Defeat the four Fanglords, then speak with the Disciple of Naralex.'}
local gnomeregan='Gnomeregan'
local sparklematic={instance=gnomeregan,instructions='Use the Sparklematic 5200 in the Clean Zone.'}
local dungeonEvents={
 [999]=naralexEvent,[1500]=naralexEvent,
 [2904]={instance=gnomeregan,instructions='Speak with Kernobee in the Dormitory near the Clean Zone.'},
 [2945]={instance=gnomeregan,instructions='Loot the Grime-Encrusted Ring from a Dark Iron Agent and use it to start the quest.'},
 [2947]=sparklematic,[2949]=sparklematic,[2951]=sparklematic,[2952]=sparklematic,[2953]=sparklematic,
}
function D.DungeonEvent(quest,source)
 local event=dungeonEvents[quest.id]
 if event and D.SameInstance(quest.dungeon,event.instance)then return event end
 local starters=D.selected and D.selected.dungeonStarters
 local instance=source and starters and starters[quest.id]
 if instance then return {instance=instance}end
end
function D.InstanceQuestIDs(name,yield)
 local directory=D.selected
 if not directory or not directory.categories then return end
 local index=directory.instanceQuests
 if not index then
  index={}
  local seen={}
  local count=0
  for id,value in pairs(directory.categories)do
   local dungeons=value:match('^[^|]+|(.+)$')
   if dungeons then
    for dungeon in dungeons:gmatch('[^|]+')do
     local key=instanceKey(dungeon)
     if seen[key]~=id then
      local ids=index[key]
      if not ids then ids={};index[key]=ids end
      ids[#ids+1]=id
      seen[key]=id
     end
    end
   end
   count=count+1
   if count%128==0 then yield()end
  end
  directory.instanceQuests=index
 end
 return index[instanceKey(name)]
end
function D.ItemStarters(id)return D.selected and D.selected.items[id]end
-- Generated by export-quest-components.py. Components are tooltip hints only.
local assembledItems={
 [9251]=9254,[9252]=9254,[9253]=9254,
 [18779]=18769,[18780]=18769,
 [18781]=18770,[18782]=18770,
 [18783]=18771,[18784]=18771,
 [22726]=22727,
 [37140]=37163,[37143]=37163,[37156]=37163,[37157]=37163,[37158]=37163,
 [37145]=37164,[37147]=37164,[37159]=37164,[37160]=37164,
 [44144]=44148,[44145]=44148,[44146]=44148,[44147]=44148,[44165]=44148,
 [44143]=44158,[44154]=44158,[44155]=44158,[44156]=44158,[44157]=44158,
 [44260]=44259,[44261]=44259,[44262]=44259,[44263]=44259,[44264]=44259,[44265]=44259,[44266]=44259,[44267]=44259,
 [44277]=44276,[44278]=44276,[44279]=44276,[44280]=44276,[44281]=44276,[44282]=44276,[44284]=44276,[44285]=44276,
 [44286]=44294,[44287]=44294,[44288]=44294,[44289]=44294,[44290]=44294,[44291]=44294,[44292]=44294,[44293]=44294,
 [44268]=44326,[44269]=44326,[44270]=44326,[44271]=44326,[44272]=44326,[44273]=44326,[44274]=44326,[44275]=44326,
 [45038]=45039,
}
function D.ComponentStarter(id)
 local product=assembledItems[id]
 if product then return D.ItemStarters(product),product end
end
function D.Map(token)return D.selected and D.selected.maps[token]end
function D.OutdoorZones(key)
 local index=D.selected and D.selected.outdoorZones
 if index then return index[type(key)=='string'and key:lower()or key]end
end
function D.MapToken(id)
 local directory=D.selected
 if not id or not directory then return end
 if not directory.mapTokens then
  local tokens={}
  for token,map in pairs(directory.maps)do tokens[map[4]]=token end
  directory.mapTokens=tokens
 end
 return directory.mapTokens[id]
end
function D.CanonicalLocations(ref)
 if ref.canonicalLocations then return ref.canonicalLocations end
 local locations={}
 for token,index,coords in ref.points:gmatch('([^,@;]+)@?(%d*),([%d,]+)')do
  local map=D.Map(token)
  local source=tonumber(index)
  for x,y in coords:gmatch('(%d+),(%d+)')do
   local point={token=token,map=map,source=source,x=tonumber(x),y=tonumber(y)}
   local match
   if map and map[5]then
    point.cx,point.cy=map[6]*10000+point.x*map[8],map[7]*10000+point.y*map[9]
    for i,old in ipairs(locations)do
     local previous=old.map
     -- Source coordinates on different maps can describe the same spawn.
     -- Each map's tenths-of-a-percent rounding contributes half a step.
     if old.token~=token and old.source==source and previous and previous[5]==map[5]
        and math.abs(point.cx-old.cx)<=5*(map[8]+previous[8])+.001
        and math.abs(point.cy-old.cy)<=5*(map[9]+previous[9])+.001 then
      match=i
      if map[8]*map[9]<previous[8]*previous[9]then locations[i]=point end
      break
     end
    end
   end
   if not match then locations[#locations+1]=point end
  end
 end
 ref.canonicalLocations=locations
 return locations
end
function D.AlternateTurnIn(ref)
 return ref.alternateTurnIn and #D.CanonicalLocations(ref)>1
end
local zoneCities={Elwynn='Stormwind',DunMorogh='Ironforge',Durotar='Ogrimmar',Mulgore='ThunderBluff',
 Teldrassil='Darnassis',Tirisfal='Undercity',EversongWoods='SilvermoonCity',AzuremystIsle='TheExodar',TerokkarForest='ShattrathCity'}
local cityZones={}
for zone,city in pairs(zoneCities)do cityZones[city]=zone end
local function cityProjection(token,cityToken)
 if not cityToken then return end
 local zone,city=D.Map(token),D.Map(cityToken)
 if not zone or not city or not zone[5]or zone[5]~=city[5]or not zone[8]or not city[8]then return end
 -- Both rectangles are in the same continent's coordinate space.
 return {token=cityToken,offsetX=(city[6]-zone[6])*10000/zone[8],offsetY=(city[7]-zone[7])*10000/zone[9],
  scaleX=city[8]/zone[8],scaleY=city[9]/zone[9]}
end
function D.CityProjection(token)
 if token=='Elwynn'then return cityProjection(token,'Stormwind')end
 -- City NPCs can be recorded on the surrounding zone. Outdoor item and
 -- object locations can share the city's footprint without being inside it.
 local projection=cityProjection(token,cityZones[token])
 if projection then projection.npcsOnly=true end
 return projection
end
function D.TrackedEndpointLocation(point)
 local city=cityProjection(point.token,zoneCities[point.token])
 if not city then return point end
 local x=(point.x-city.offsetX)/city.scaleX
 local y=(point.y-city.offsetY)/city.scaleY
 if x<0 or x>10000 or y<0 or y>10000 then return point end
 return {token=city.token,map=D.Map(city.token),x=math.floor(x+.5),y=math.floor(y+.5),
  cx=point.cx,cy=point.cy,source=point.source,zonePoint=point}
end
function D.HasMap(token)
 local map=D.Map(token)
 return map and map[1]>0 and map[2]>0 and map[3]~=''
end
end
