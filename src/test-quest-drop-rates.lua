local function noop()end
local E={QuestingLoader={art={},TrackingEnabled=noop,MapOffers=noop,IsIgnored=noop,SuppressesCommission=noop,IsCommission=noop},
 QuestTracking={ClearSearch=noop,ClearCoins=noop},
 ProgressBanners={Clear=noop},Settings=function()return {completionNotice=false,nameplateIcons=false}end}
EpochModsStormscion=E
dofile('epoch-mods-quest-data.lua')
dofile('epoch-mods-quest-model.lua')
dofile('epoch-mods-quest-views.lua')
local D,M,V=E.QuestData,E.QuestModel,E.QuestViews
assert(not M.DropChance(nil)and not M.DropChance('5')and not M.DropChance(0/0))
for _,rate in ipairs({-5,0,4.9999999,100,101,math.huge})do assert(not M.DropChance(rate),rate)end
for rate,display in pairs({[5]='5%',[12.5]='12.5%',[60]='60%',[99.587]='99.6%',[99.99]='>99.9%'})do
 assert(M.DropChance(rate)==display,rate)
end
local prefix='quest-data-local/StormUIQuestDataEpoch'
dofile(prefix..'/Directory.lua')
dofile(prefix..'Eastern/Data.lua')
dofile(prefix..'Offers/Data.lua')
local provider='Epoch'
assert(D.Use(provider))
local function item(quest,id)
 for _,ref in ipairs(D.Quest(quest).refs)do
  if ref.kind=='I'and ref.role=='A'and ref.id==id then return ref end
 end
 error('Item objective missing: '..id)
end
local bandana=item(18,752)
local head=item(166,3637)
local water=item(16,159)
assert(D.DropRate(bandana,38)==60 and not D.DropRate(bandana,39))
assert(D.DropRate(head,45166)==100 and head.points=='')
local rate,known=D.DropRate(water,38)
assert(known and not rate)

local pack='StormUIQuestDataEpochFixture'
local synthetic=999999
D.selected.index[synthetic]=pack
D.RegisterShard(pack,{[synthetic]=table.concat({
 'Mixed drops|1|0|0||0|0|0|0||1',
 'A|I|90001|2|Mixed tokens|38,39,40||U,38,12.5,Defias Thug;U,39,4.99999,Scout;U,40,99.99,Runner;O,38,90,Crate',
 'A|I|90002|1|Second token|38||U,38,99.587,Defias Thug',
 'A|I|90003|1|Conflicting token|38||U,38,8,Defias Thug;U,38,9,Defias Thug',
},'\n')})
local mixed=item(synthetic,90001)
assert(D.DropRate(mixed,38)==12.5 and D.SourceRate(mixed,'O',38)==90 and D.DropRate(mixed,40)==99.99)
local conflicting=item(synthetic,90003)
local unknown,present,conflict=D.DropRate(conflicting,38)
assert(not unknown and present and conflict)
local function exact(encoded,expected,count)
 local received=0
 assert(V.ExactPoints({ref=mixed},{I90001=encoded,U38='Defias Thug|0004002',U39='Scout|0004002'},
  function(x,y,_,source)
   assert(x==1 and y==2 and source.kind=='U'and source.exact)
   assert(M.DropChance(source.rate)==expected[source.id]);received=received+1
  end,noop))
 assert(received==count)
end
exact('U38,12.5;U39,4.99999',{[38]='12.5%'},2)
exact('U38,12.5;U38,13',{},1)

local quests,combat,npc={},false,38
function UnitGUID()return ('0xF130%06X000001'):format(npc)end
function UnitCanAttack()return true end
function UnitLevel()return 20 end
function GetQuestDifficultyColor()return {r=1,g=1,b=0}end
function InCombatLockdown()return combat end
function GetNumQuestLogEntries()return #quests,#quests end
function GetQuestLogTitle(i)return D.Quest(quests[i]).title,20,nil,nil,false,false,false,false,quests[i]end
function GetNumQuestLeaderBoards()return 0 end
function IsAddOnLoaded(addon)return D.shards[addon]~=nil end
function CreateFrame()return {SetScript=noop,RegisterEvent=noop,UnregisterEvent=noop}end
V.Release,V.ClearWorldCache,V.Hide=noop,noop,noop
dofile('epoch-mods-quest-runtime.lua')
local function tooltip(id,...)
 npc,quests,combat=id,{...},false
 E.Questing.ApplySettings(true,provider)
 combat=true
 local lines={}
 local tip={GetUnit=function()return 'Creature','mouseover'end,Show=noop,
  AddLine=function(_,line)lines[#lines+1]=line end}
 E.Questing.Wake('unit',tip)
 return table.concat(lines,'\n')
end
local function has(text,part)return text:find(part,1,true)end
local lines=tooltip(38,18,16)
assert(has(lines,'Red Burlap Bandana')and has(lines,'(60%)')and has(lines,'Refreshing Spring Water'))
assert(select(2,lines:gsub('%%',''))==1)
lines=tooltip(45166,166)
assert(has(lines,'Head of VanCleef')and not has(lines,'%'))
lines=tooltip(38,synthetic)
assert(has(lines,'Mixed tokens')and has(lines,'(12.5%)')and has(lines,'Second token')and has(lines,'(99.6%)'))
assert(has(lines,'Conflicting token')and select(2,lines:gsub('%%',''))==2)
lines=tooltip(39,synthetic)
assert(has(lines,'Mixed tokens')and not has(lines,'Second token')and not has(lines,'%'))
lines=tooltip(40,synthetic)
assert(has(lines,'Mixed tokens')and has(lines,'(>99.9%)'))
print('PASS: exact NPC and item drop rates, raw thresholds, conflicts and visible objectives without percentages')
