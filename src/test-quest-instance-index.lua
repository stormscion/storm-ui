EpochModsStormscion={}
dofile('epoch-mods-quest-data.lua')
local D=EpochModsStormscion.QuestData
local base='quest-data-local/StormUIQuestDataEpoch'
dofile(base..'/Directory.lua')
D.selected=D.directories.Epoch
D.provider='Epoch'
dofile(base..'Eastern/Data.lua')
dofile(base..'Kalimdor/Data.lua')
local function ids(name)
 local found={}
 for _,id in ipairs(D.InstanceQuestIDs(name,function()end))do
  assert(not found[id]);found[id]=true
 end
 return found
end
local mines=ids('Glittermurk Mines')
for _,side in ipairs({'Alliance','Horde'})do
 local count=0
 for id in pairs(mines)do
  local q=D.Quest(id)
  for _,ref in ipairs(q.refs)do
   if ref.role=='S'and D.GiverAllowed(ref.kind,ref.id,side)then count=count+1;break end
  end
 end
 assert(count==8,side..' '..count)
end
assert(mines[26284]and D.Quest(26284).prior=='+26283'and not mines[26283])
assert(mines[26291]and D.Quest(26291).prior=='+26290'and not mines[26290])
assert(mines[26285]and mines[26287]and mines[26288])
assert(ids('Tol Barad')[9015]and ids('Blackrock Depths')[9015])
assert(not ids('Scarlet Monastery')[26310]and not ids('Stratholme')[13149])
assert(not ids('Wailing Caverns')[28034]and not ids('Blackrock Spire')[6601])
print('PASS: Epoch dungeon membership, split objectives and faction starters')

-- Use the live catalogue builder, including the character and history rules.
local E=EpochModsStormscion
local function noop()end
local side,race,class,level='Alliance','Human','WARRIOR',60
function UnitFactionGroup()return side end
function UnitRace()return race,race end
function UnitClass()return class,class end
function UnitLevel()return level end
function GetTime()return 10 end
function InCombatLockdown()return false end
function IsAddOnLoaded(addon)return D.shards[addon]~=nil end
function LoadAddOn(addon)dofile('quest-data-local/'..addon..'/Data.lua')end
function CreateFrame()return {SetScript=noop,HookScript=noop,RegisterEvent=noop,UnregisterEvent=noop}end
WorldMapFrame=CreateFrame();WorldMapFrame.IsVisible=function()return true end
local selected,notice
function SetMapByID(id)selected=id end
local settings={completionNotice=false,nameplateIcons=false}
function E.Settings()return settings end
E.QuestingLoader={TrackingEnabled=noop,IsIgnored=function(id)return id==26285 end,SuppressesCommission=noop}
E.QuestTracking={ClearSearch=noop,ClearCoins=noop}
E.QuestViews={Release=noop,ClearWorldCache=noop,Hide=noop,DungeonStarterNotice=function(title)notice=title end}
E.ProgressBanners={Clear=noop}
dofile('epoch-mods-quest-model.lua')
dofile('epoch-mods-quest-runtime.lua')
local R,M=E.Questing,E.QuestModel
R.ApplySettings(true,'Epoch')
do
 local area,token,inside=9000,'GlittermurkMines',nil
 function GetCurrentMapAreaID()return area end
 function GetMapInfo()return token end
 function GetInstanceInfo()return inside,inside and 'party'or 'none',2,nil,5 end
 -- The client can already show the dungeon before our dropdown gets a click.
 assert(R.DungeonContext()=='Glittermurk Mines')
 area=0
 assert(R.DungeonContext()=='Glittermurk Mines')
 area,token=9000,nil
 assert(R.DungeonContext()=='Glittermurk Mines')
 inside='Uldaman'
 assert(R.DungeonContext()=='Glittermurk Mines'and not select(2,R.DungeonContext()))
 area,token=692,'Uldaman'
 assert(R.DungeonContext()=='Uldaman'and select(3,R.DungeonContext())==2)
 inside=nil;area,token=17,'Badlands'
 assert(not R.DungeonContext())
 dofile('epoch-mods-dungeon-loot-index.lua')
 token='GlittermurkMines'
 assert(R.DungeonContext()=='Glittermurk Mines','the native map token overrides a stale outdoor area')
 token='BaradinHold'
 assert(R.DungeonContext()=='Tol Barad','the native chart can use an alias from the loot index')
 area,token=749,nil
 assert(R.DungeonContext()=='Wailing Caverns','older chart IDs should agree with Loot')
 area=17
 token='Badlands'
 assert(not R.DungeonContext())
 GetCurrentMapAreaID,GetMapInfo,GetInstanceInfo=nil,nil,nil
end
local function catalogue(name)
 local offers,info=R.DungeonQuests(name,nil,nil,nil,noop)
 local byID,counts={},{}
 for _,offer in ipairs(offers)do
  local id=offer.quest.id
  assert(not byID[id]);byID[id]=offer
  counts[offer.preparation]=(counts[offer.preparation]or 0)+1
 end
 return byID,counts,info,#offers
end
M.complete={}
local sm=catalogue('Scarlet Monastery')
assert(sm[1053].preparation=='missing'and sm[1050]and not sm[1951]and not sm[1048])
local _,_,smInfo=catalogue('Scarlet Monastery')
local restricted={}
for _,offer in ipairs(smInfo.partyOffers)do restricted[offer.quest.id]=offer end
assert(restricted[1951].partyOnly and restricted[1951].mapHidden)
for floor,wing in ipairs({'Graveyard','Library','Armory','Cathedral'})do
 assert(D.DungeonLevelName('ScarletMonastery',floor,false,4)==wing)
 local wingQuests=catalogue('Scarlet Monastery: '..wing)
 assert(wingQuests[1053]and wingQuests[1050])
end
class='MAGE';assert(catalogue('Scarlet Monastery')[1951])
M.active={[26282]={done=true},[26286]={done=false}}
local q,c,info,total=catalogue('Glittermurk Mines')
assert(total==8 and not info.partial and c.active==1 and c.ready==1 and c.missing==2 and c.available==4)
assert(q[26285].mapHidden and q[26285].preparation=='available')
assert(q[26284].prerequisiteStarter.quest.id==26283 and not q[26291])
assert(R.ToggleDungeonMarker(q[26284])and R.IsDungeonStartTracked(26283))
assert(selected==D.Map('Stranglethorn')[4]and notice=='Azothan Relic')
M.complete[26283]=true
assert(catalogue('Glittermurk Mines')[26284].preparation=='available')
M.complete=nil
q,c,info,total=catalogue('Glittermurk Mines')
assert(info.history and total==8 and c.ready==1 and c.active==1 and not c.available and not c.missing)
assert(q[26284].status=='unknown'and q[26284].needsPrior=='unknown'and not q[26284].prerequisiteStarter)
M.complete={};M.active={};level=1
q,c,info,total=catalogue('Glittermurk Mines')
assert(total==8 and not c.available and q[26284].prerequisiteStarter.quest.id==26283)
assert(catalogue('Tol Barad')[9015]and catalogue('Blackrock Depths')[9015])
level=60
local u=catalogue('Uldaman')
assert(not u[720]and u[721].prerequisiteStarter.quest.id==720 and u[722]and u[2201]and u[2240])
assert(u[721].prerequisiteStarter.point.token=='Badlands'and u[2201].event.instance=='Uldaman')
assert(u[2848]and u[2848].reason:find('Profession'))
-- Follow a long lead-in outside the dungeon. Corrupt branches must terminate
-- without hiding the dungeon quest or fabricating a starter.
local lookup=D.Quest
local chain={}
for id=50001,50016 do
 chain[id]={id=id,title='Step '..id,level=30,maximum=0,races=0,classes=0,skill=0,
  prior='+'..(id+1),exclusive='',refs={}}
end
chain[50016].prior='+26283'
local directory=D.selected
D.selected={index=directory.index,categories={[50001]='Dungeon|Uldaman'},maps=directory.maps,npcSides=directory.npcSides}
D.Quest=function(id,...)return chain[id]or lookup(id,...)end
assert(catalogue('Uldaman')[50001].prerequisiteStarter.quest.id==26283)
chain[50016].prior='+50001'
assert(not catalogue('Uldaman')[50001].prerequisiteStarter)
chain[50016].prior='+999999'
assert(catalogue('Uldaman')[50001].missingStep)
chain[50001].races=2
assert(select(4,catalogue('Uldaman'))==0)
D.selected,D.Quest=directory,lookup
side,race,class='Horde','Orc','WARRIOR'
q,c,info,total=catalogue('Glittermurk Mines')
assert(total==8 and q[26291]and not q[26284])
u=catalogue('Uldaman')
assert(u[26593]and not u[26592]and not u[721]and not u[1956])
-- Lost index, missing shards and an indexed but ineligible catalogue differ.
local old=D.selected
D.selected={index={}};D.Clear()
assert(select(3,catalogue('Uldaman')).unavailable=='Quest index unavailable')
D.selected={index={},categories={[123]='Dungeon|Uldaman'}}
assert(select(3,catalogue('Uldaman')).unavailable=='Quest records unavailable')
M.active[123]={title='Known from log',done=true,logLevel=40}
q,c,info,total=catalogue('Uldaman')
assert(info.partial and not info.unavailable and total==1 and c.ready==1 and q[123].quest.title=='Known from log')
M.active={}
D.selected={index=old.index,categories={[721]='Dungeon|Uldaman'},npcSides=old.npcSides,maps=old.maps}
q,c,info,total=catalogue('Uldaman')
assert(total==0 and not info.unavailable and not info.partial)
D.selected=old
print('PASS: dungeon preparation, wing aliases, prerequisite navigation, exterior lead-ins, unknown history and missing data')
