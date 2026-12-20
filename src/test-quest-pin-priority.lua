EpochModsStormscion={QuestingLoader={art={}},QuestModel={Symbol=function(d)return d.style end}}
dofile('epoch-mods-quest-views.lua')
local V=EpochModsStormscion.QuestViews
local npc={id=123,kind='U',name='Giver'}
assert(not V.CoveredEndpoint(npc,{style='turnin'},nil,true))
assert(not V.CoveredEndpoint(npc,{style='turnin'},{[123]={name='Other'}},true))
assert(V.CoveredEndpoint(npc,{style='turnin'},{[123]={name='Giver'}},true))
assert(V.CoveredEndpoint(npc,{style='start'},nil,true))
assert(not V.CoveredEndpoint(npc,{style='handoff'},nil,true))
assert(not V.CoveredEndpoint(npc,{style='start'},nil,false))
local function add(buckets,id,style,x,zone)
 V.Collect(buckets,x,2500,{quest={id=id,title=style},style=style,ref={kind='U',id=123}},nil,nil,nil,2,zone)
end
for _,zone in ipairs({true,false})do
 local buckets={}
 add(buckets,1,'trackedStart',4000,zone)
 add(buckets,2,'start',4000,zone)
 add(buckets,3,'turnin',4000,zone)
 add(buckets,4,'trackedTurnIn',4001,zone)
 local pins=V.Sorted(buckets)
 assert(pins[1].style=='turnin'and pins[1].symbol=='turnin'and pins[1].questCount==3)
 assert(pins[1].details[1].quest.id==3 and pins[1].trackedDetails[1].style=='trackedStart')
 assert(pins[2].style=='trackedTurnIn')
 local regular={}
 add(regular,1,'turnin',3000,zone)
 add(regular,2,'start',3000,zone)
 add(regular,3,'pending',3000,zone)
 local pin=V.Sorted(regular)[1]
 assert(pin.style=='turnin'and pin.questCount==3 and pin.details[1].style=='turnin')
end
print('PASS: ready hand-ins outrank clustered offers, pending quests and tracked starters')
