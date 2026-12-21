local quests,byID={},{}
local selected,reads=1,0
local function quest(id,summary,refs,lines)
 local row={id=id,title='Quest '..id,level=40,summary=summary,refs=refs,lines=lines or {}}
 quests[#quests+1]=row
 byID[id]=row
end
local function creature(id,name,label,count,role)
 return {id=id,kind='U',role=role or 'A',name=name,objectiveText=label,count=count or 0,points='Test,5000,5000'}
end
local function object(id,name,label)
 local ref=creature(id,name,label)
 ref.kind='O'
 return ref
end
function GetNumQuestLogEntries()return #quests,#quests end
function GetQuestLogTitle(index)
 local row=quests[index]
 return row.title,row.level,nil,nil,false,false,false,false,row.id
end
function GetNumQuestLeaderBoards(index)return #quests[index].lines end
function GetQuestLogLeaderBoard(slot,index)return unpack(quests[index].lines[slot])end
function GetQuestLogSelection()return selected end
function SelectQuestLogEntry(index)selected=index end
function GetQuestLogQuestText()reads=reads+1;return 'Unrelated quest story.',quests[selected].summary end
function InCombatLockdown()return false end
function UnitLevel()return 41 end
function LoadAddOn()error('Objective classification must use data already available')end

local port='Have a stern talk with the occupants of Steamwheedle Port who have not paid their water bills. Return to Security Chief Bilgewhizzle at Steamwheedle Port in Tanaris when you have completed this task.'
local function area(id)
 return {id=id,role='A',kind='T',name='',count=0,points='Test,5000,5000'}
end
quest(12,nil,{area(201),area(202),creature(203,'Wolf')},
 {{'Mine explored','event',true},{'Wolf slain: 0/3','monster'}})
quest(13,nil,{object(204,'East Beacon'),object(205,'West Beacon')},
 {{'Signal received from West Beacon: 1/1','event'},{'Signal received from East Beacon: 0/1','event'}})
quest(14,'Ask the villagers about the robbery.',{creature(206,'Alice'),creature(207,'Bob')},
 {{'Alice: 0/1','monster'},{'Bob: 0/1','monster'}})
quest(15,'The medic wants you to use the bandage on the Scout near the gate.',{creature(208,'Scout')})
quest(27422,port,{creature(8137,'Gikkix'),creature(46195,'Inabit Wedgefeet'),creature(46199,'Miki Smallsprocket'),
 creature(46200,'Stelx'),creature(7882,'Security Chief Bilgewhizzle',nil,0,'F')},
 {{'Gikkix: 0/1','monster'},{'Miki Smallsprocket: 0/1','monster'}})
quest(2,'Kill the River Bandits. Use the medicine on the Injured Guards or Injured Scouts when they kneel.',
 {creature(20,'River Bandit'),creature(21,'Injured Guard'),creature(22,'Injured Scout')},
 {{'River Bandit slain: 1/4','monster'},{'Injured Guard: 0/3','monster'},{'Injured Scout: 0/3','monster'}})
quest(3,nil,{creature(30,'Lazy Peon','Peons Awoken',5),creature(31,'Watch Captain'),creature(32,'Scout')},
 {{'Peons Awoken: 2/5','monster'},{'Watch Captain spoken to: 0/1','event'},{'Scout rescued: 0/1','event'}})
quest(4,'Use the salve on the Guard Captain. Use the ritual blade on the Wolf\'s corpse. Talk to the keeper afterward.',
 {creature(40,'Guard'),creature(41,'Guard Captain'),creature(42,'Wolf'),creature(43,'Drake')},
 {{'Drake defeated: 0/1','monster'}})
quest(5,'Have a talk with the occupants.',{creature(50,'Worker'),creature(51,'Mine Boss')},
 {{'Mine Boss killed: 0/1','monster'}})
quest(6,nil,{creature(60,'Witness'),creature(61,'Ranger'),creature(62,'Guard')},
 {{'Witness listened to: 1/1','event',true},{'Use the flare on Ranger: 1/3','event'},{'Guard slain: 0/3','monster'}})
quest(7,'Use the talisman on the Bound Spirit.',{creature(70,'Bound Spirit'),creature(70,'Bound Spirit',nil,0,'F')})
quest(8,nil,{creature(80,'Harbor Worker')})
quest(9,nil,{creature(90,'Scout','Spot Scout')})
quest(10,nil,{object(100,'Intake Valve'),object(101,'Intake Valve Cap'),object(102,'Pressure Lever','Reset the pressure')},
 {{'Intake Valve Cap opened: 1/1','event',true},{'Intake Valve: 0/1','object'},{'Reset the pressure: 1/1','event',true}})
quest(11,nil,{creature(110,'Corrupted Guard','Corrupted Guard slain'),creature(110,'Corrupted Guard','Apply the serum to Corrupted Guard')},
 {{'Corrupted Guard slain: 1/1','monster',true},{'Apply the serum to Corrupted Guard: 0/1','event'}})

EpochModsStormscion={QuestData={provider='Epoch',offers={Epoch={[8]='Talk with the Harbor Worker.'}},
 Quest=function(id)return byID[id]end,Sources=function()end}}
dofile('epoch-mods-quest-model.lua')
local M=EpochModsStormscion.QuestModel
local function noop()end
M.Snapshot(noop)
local function expect(id,symbol)
 local detail=assert(M.units[id]and M.units[id][1],'missing creature '..id)
 assert(M.Symbol(detail)==symbol,('creature %d expected %s, got %s'):format(id,symbol,M.Symbol(detail)))
 assert(M.badges[id]==symbol,'nameplate and map classification should agree for '..id)
 return detail
end
for _,id in ipairs({8137,46195,46199,46200})do expect(id,'talk')end
assert(not M.units[7882],'return instruction must not classify the turn-in NPC as an objective')
expect(20,'kill')
assert(#M.active[12].draw==1 and M.active[12].draw[1].ref.id==203)
assert(#M.active[13].draw==1 and M.active[13].draw[1].ref.id==204)
expect(206,'talk')
expect(207,'talk')
expect(208,'interact')
expect(21,'interact')
expect(22,'interact')
assert(expect(30,'interact').line.current==2)
expect(31,'talk')
expect(32,'interact')
expect(40,'kill')
expect(41,'interact')
expect(42,'kill')
expect(43,'kill')
expect(50,'kill')
expect(51,'kill')
assert(not M.units[60],'completed dialogue should stop showing its icon')
assert(expect(61,'interact').line.current==1)
expect(62,'kill')
expect(70,'interact')
assert(#M.active[7].draw==1,'quest item use must stay an objective at the turn-in NPC')
expect(80,'talk')
expect(90,'observe')
expect(110,'interact')
assert(#M.active[11].draw==1 and M.active[11].draw[1].line.name=='Apply the serum to Corrupted Guard')
assert(#M.active[10].draw==1 and M.active[10].draw[1].ref.id==100,'completed object actions should remove only their own pins')
assert(selected==1 and reads>0,'native summary reading should restore selection')
local firstReads=reads
M.Snapshot(noop)
assert(reads==firstReads and selected==1,'repeat snapshots should reuse previously checked summaries')
byID[27422].lines={{'Gikkix persuaded: 1/1','event',true},{'Inabit Wedgefeet: 1/1','event'},
 {'Miki Smallsprocket: 0/1','event'},{'Stelx dealt with: 0/1','event'}}
M.Snapshot(noop)
assert(not M.units[8137]and not M.units[46195],'completed port dialogue must leave the NPC objective index')
expect(46199,'talk')
expect(46200,'talk')
local activeTalks={}
for _,detail in ipairs(M.active[27422].draw)do
 if detail.ref.role=='A'then activeTalks[detail.ref.id]=M.Symbol(detail)end
end
assert(activeTalks[46199]=='talk'and activeTalks[46200]=='talk'and not activeTalks[8137]and not activeTalks[46195],
 'world map and minimap should receive only the two unfinished talks')
print('PASS: objective icons, mixed targets, completion on both maps, combat guards and summary reuse')
