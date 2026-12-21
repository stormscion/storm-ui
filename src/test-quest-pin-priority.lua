EpochModsStormscion={QuestingLoader={art={}},QuestModel={Symbol=function(d)return d.style end},
 QuestData={Map=function()return {1000,1000,'Test zone'}end}}
dofile('epoch-mods-quest-views.lua')
local V=EpochModsStormscion.QuestViews
do
 local old=CreateFrame
 local w={}
 function w:GetFrameLevel()return 10 end
 function w:SetFrameLevel(n)self.level=n end
 function w:EnableMouse(value)self.mouse=value end
 function w:SetPoint(_,source)self.anchor=source end
 function w:SetSize(width)self.width=width end
 function w:Show()self.visible=true end
 function w:Hide()self.visible=false end
 function w:GetTexture()return 'art'end
 function w:GetTexCoord()return self.rotation or 0,1,0,1 end
 function w:SetTexCoord(x)self.rotation=x end
 function w:SetVertexColor(r)self.red=r end
 function w:SetBlendMode()end
 function w:SetTexture()end
 function w:ClearAllPoints()end
 function w:CreateTexture()return setmetatable({},{__index=w})end
 CreateFrame=function()return w:CreateTexture()end
 local view=w:CreateTexture()
 local f=V.CreateMiniFocus(view,view)
 view.focusRing=f
 local pin={icon=w:CreateTexture(),entry={},questPinSize=14,r=.7}
 V.FocusMini(view,pin)
 assert(f.visible and f.mouse==false and f.width>=24 and f.icon.red==.7 and pin.questPinSize==14)
 local dot=w:CreateTexture();dot.spawnColor={.3,.5,1}
 V.FocusMini(view,pin,dot)
 assert(f.anchor==dot and f.icon.red==.3 and f.icon.width==7)
 view.guide={icon=w:CreateTexture(),u=0,v=1}
 V.FocusMini(view,view.guide)
 view.guide.u=1;view.guide.icon.rotation=.8
 V.FocusMini(view,view.guide)
 assert(f.icon.rotation==.8 and f.anchor==view.guide.icon)
 V.FocusMini(view,nil)
 assert(not f.visible and not f.source)
 CreateFrame=old
end
do
 local turn=2*math.pi
 for _,bearing in ipairs({0,turn/4,turn/2,turn*.75,turn*.999})do
  local east,north=-math.sin(bearing),math.cos(bearing)
  for _,sign in ipairs({-1,1})do
   assert(V.GuideOnCourse(east,north,(bearing+sign*.01*turn)%turn))
   assert(not V.GuideOnCourse(east,north,(bearing+sign*.0101*turn)%turn))
  end
  assert(not V.GuideOnCourse(east,north,nil))
 end
end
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

local function collect(buckets,id,style,x,y,offer,exact,overview)
 V.Collect(buckets,x,y,{quest={id=id,title='Quest '..id},style=style,offer=offer,ref={kind='U',id=id}},
  nil,overview,'test',3,true,nil,exact)
end
local function noop()end
local function cluster(entries,mode,width,height,size,readySize)
 return V.ClusterWorldOffers(entries,mode,width or 1000,height or 600,size or 17,readySize or 20,1,0,0,noop)
end

local offers={}
collect(offers,1,'start',4000,2500,'trivial')
collect(offers,2,'start',4080,2500,'available')
collect(offers,3,'start',4120,2500,'available')
collect(offers,4,'start',4000,2800,'available')
collect(offers,5,'start',4000,2510,'upcoming')
local exact=V.Sorted(offers)
assert(#exact==5 and cluster(exact,1)==exact,'off keeps the original pins')
for _,mode in ipairs({2,3})do
 local pins=cluster(exact,mode)
 assert(#pins==4,'cluster only offers that overlap the visible anchor')
 assert(pins[1].x==4000 and pins[1].y==2500 and pins[1].questCount==2)
 assert(pins[1].members[1]and pins[1].members[2]and pins[1].offer.offer=='available')
 assert(pins[2]==exact[2]and pins[3]==exact[3]and pins[4]==exact[5])
end
assert(exact[1].questCount==1 and not exact[1].members,'keep exact entries reusable across map layouts')
assert(cluster(exact,3,3000)==exact,'more map space keeps the glyphs separate')
local smaller=cluster(exact,3,1000,600,10,12)
assert(smaller[1]==exact[1]and smaller[4].members[2]and smaller[4].members[3],
 'smaller glyphs cluster only the closest offers')
assert(#cluster(exact,3,1000,300)==3,'map height controls vertical overlap')

local mixed={}
collect(mixed,1,'start',4000,2500,'available')
collect(mixed,2,'turnin',4080,2500)
collect(mixed,3,'turnin',4190,2500)
collect(mixed,4,'start',4010,2500,'available')
collect(mixed,4,'start',4030,2500,'available')
collect(mixed,5,'objective',4070,2500,nil,true)
collect(mixed,5,'objective',4090,2500,nil,true)
local spawns=V.FixedSpawnPins(V.Sorted(mixed),'test',noop,true)
local pins=cluster(spawns,3)
local handin,other,objective=pins[1],pins[2],pins[3]
assert(#pins==3 and handin.style=='turnin'and handin.symbol=='turnin'and handin.x==4080)
assert(handin.questCount==3 and handin.details[1].quest.id==2 and handin.members[2].style=='turnin')
assert(handin.members[1]and handin.members[4]and other==spawns[2],'hand-ins stay separate and offer IDs are unique')
assert(objective==spawns[3]and objective.exactSpawn and #spawns.spawnLocations[5]==2,'retain the exact spawn pins used by hover expansion')

local overview={}
collect(overview,1,'start',4000,2500,'available',nil,'continent')
collect(overview,2,'start',4205,2500,'available',nil,'continent')
local overviewPins=V.Sorted(overview)
assert(cluster(overviewPins,3,300)==overviewPins,'leave overview clustering in place')
print('PASS: zone offer overlap follows map and glyph size, with ready hand-ins and exact spawns preserved')
