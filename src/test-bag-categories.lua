local function noop()end
bit={band=function(family,flag)return math.floor(family/flag)%2*flag end}
function wipe(t)for k in pairs(t)do t[k]=nil end end
function CreateFrame()return {SetScript=function(self,key,fn)self[key]=fn end,RegisterEvent=noop,UnregisterEvent=noop,Hide=noop,Show=noop}end
SlashCmdList={}
local cfg={unified={enabled=true,categories=true}}
EpochModsStormscion={Settings=function()return cfg end,ModuleEnabled=function()return true end}
dofile('cpa-common.lua')
dofile('epoch-mods-bags.lua')
dofile('epoch-mods-unified-bags.lua')
dofile('epoch-mods-bag-junk.lua')
dofile('epoch-mods-bag-destroy.lua')
function GetContainerItemQuestInfo()return false end
function GetItemSpell()end
function GetItemFamily()return 0 end
local E=EpochModsStormscion
local U=E.Bags.Unified
for columns=4,18 do
 for _,buttons in ipairs({87,112})do
  local width=math.max(285,columns*40+22)
  local top,center,right,titleX,titleWidth=U.HeaderLayout(width,buttons,120)
  assert(center+12<top-6 and width-right-120>=12+4*27+24+8)
  if center==20 then
   assert(right>=buttons+8 and titleX+titleWidth<width-right-120)
  else assert(titleX+titleWidth<width-buttons)end
  assert(top==(columns>=10 and 43 or 69)or columns==9)
 end
end
local saved={['item:3']='Tank',['item:4']='Healing'}
E.GearRack={BagSetName=function(link)return saved[link]end}
local data={
 {'Boots',2,'Armor','Leather','INVTYPE_FEET'},{'Hat',2,'Armor','Leather','INVTYPE_HEAD'},
 {'Axe',3,'Weapon'},{'Ring',2,'Armor'},{'Ore',1,'Trade Goods','Metal'},
 {'Cloth',1,'Trade Goods','Cloth'},{'Scale',1,'Quest'},{'Fang',0,'Misc'},
 {'Potion',1,'Consumable'},{'Potion',1,'Consumable'}}
function GetContainerItemLink(bag,slot)if data[slot]then return 'item:'..slot end end
function GetContainerItemInfo(bag,slot)if data[slot]then return 'icon',1 end end
function GetItemInfo(link)
 if type(link)=='number'then return end
 local row=data[tonumber(link:match('%d+'))]
 return row[1],link,row[2],1,1,row[3],row[4],1,row[5]or '',nil,50
end
U.sizes[0]=12
do
 local original=UnitClass
 UnitClass=function()return 'Druid','DRUID'end
 dofile('epoch-mods-reagent-catalogue.lua')
 UnitClass=original
 local classify=E.Bags.Classify
 assert(classify(17021,'Reagent',false,cfg,'',1)=='consumables')
 assert(classify(17037,'Trade Goods',false,cfg,'',1)=='consumables')
 assert(classify(17026,nil,false,cfg)=='consumables','uncached class reagents use the item ID')
 assert(classify(17031,'Reagent',false,cfg,'',1)=='profession','another class’s reagent keeps its usual category')
 assert(classify(17021,'Reagent',true,cfg,'',1)=='quest')
 assert(classify(17021,'Reagent',false,{overrides={['17021']='misc'}},'',1)=='misc')
 local readLink,readInfo,readSlot=GetContainerItemLink,GetItemInfo,GetContainerItemInfo
 function GetContainerItemLink(_,slot)return slot==1 and 'item:17037'or 'item:2770'end
 function GetContainerItemInfo()return 'icon',1 end
 function GetItemInfo(link)
  if type(link)=='string'then return 'Supply',link,1,1,1,'Trade Goods','Other',20,'',nil,10 end
 end
 for _,bag in ipairs({0,-1})do
  U.sizes[bag]=2
  local _,groups=U.CategoryLayout(cfg.unified,10,{bag})
  assert(#groups==2 and groups[1].label=='Consumables'and groups[1][1].id==17037)
  assert(groups[2].label=='Professions'and groups[2][1].id==2770)
 end
 U.sizes[0],U.sizes[-1]=12,nil
 GetContainerItemLink,GetItemInfo,GetContainerItemInfo=readLink,readInfo,readSlot
end
for columns=4,18 do
 for _,split in ipairs({false,true})do
  cfg.unified.splitSets=split;cfg.unified.splitMaterials=split
  local slots,groups,height=U.CategoryLayout(cfg.unified,columns,{0})
  assert(#slots==12 and #groups==(split and 9 or 7))
  assert(groups[1].label=='Quests'and groups[#groups].label=='Free slots')
  assert(groups[2].label==(split and 'Healing'or'Sets'))
  assert(groups[#groups-1].label=='Junk for sale')
  assert(slots[2].y<slots[1].y or slots[2].y==slots[1].y and slots[2].x<slots[1].x)
  local positions,frames,_,width=U.DisplayCategories(cfg.unified,columns,{0})
  for k,group in ipairs(groups)do
   local box=frames[k]
   assert(box.x+box.width<=width and box.y+box.height<=height)
   assert(box.width==(group.span-1)*40+52)
   for j,item in ipairs(group)do
    local p=positions[item.position]
    assert(p.x==box.x+8+(j-1)%group.span*40,'all categories use the same slot spacing')
    assert(p.x>=box.x+8 and p.x+36<=box.x+box.width-8,'side padding')
    assert(p.y>=box.y+8 and p.y+36<=box.y+box.height-8,'vertical padding')
   end
  end
  for i,item in ipairs(slots)do
   assert(item.position==i and item.x+40<=columns*40 and item.y+40<=height)
   for j=1,i-1 do
    assert(math.abs(item.x-slots[j].x)>=40 or math.abs(item.y-slots[j].y)>=40)
   end
  end
 end
end
local function fangCategory(options)
 cfg.destroy=options
 local _,groups=U.CategoryLayout(cfg.unified,11,{0})
 for _,g in ipairs(groups)do for _,item in ipairs(g)do if item.id==8 then return g.label end end end
end
assert(fangCategory({cap=0})=='Vendor')
assert(fangCategory({grayJunk=false})=='Vendor')
assert(fangCategory({cap=0,markedJunk={[8]=true}})=='Junk for sale')
cfg.junkMarks=nil
assert(fangCategory({cap=1})=='Junk for sale')
do
 cfg.vendorSell={markedJunk={[5]=true,[7]=true}}
 cfg.unified.combineGear=true
 local _,groups=U.CategoryLayout(cfg.unified,10,{0})
 local labels={}
 for _,group in ipairs(groups)do
  for _,item in ipairs(group)do assert(not labels[item.id]or item.id==0);labels[item.id]=group.label end
 end
 assert(labels[3]=='Equipment'and labels[4]=='Equipment')
 assert(labels[5]=='Junk for sale'and labels[7]=='Quests')
 cfg.junkMarks=nil;cfg.vendorSell=nil;cfg.unified.combineGear=nil
end
do
 local spell,family=GetItemSpell,GetItemFamily
 GetItemSpell=function(link)if link=='item:9'then return 'Drink'end end
 GetItemFamily=function(link)return link=='item:5'and 32 or 0 end
 local function categories()
  local _,groups=U.CategoryLayout(cfg.unified,10,{0})
  local names={}
  for _,group in ipairs(groups)do for _,item in ipairs(group)do names[item.id]=group.label end end
  return names
 end
 local original=categories()
 cfg.junkMarks={[5]='saleOnly',[9]='saleOnly'}
 local marked=categories()
 assert(marked[5]=='Junk for sale'and marked[9]=='Junk for sale'and marked[10]==original[10])
 cfg.junkMarks=nil
 local restored=categories()
 assert(restored[5]==original[5]and restored[9]==original[9]and restored[9]~='Junk for sale')
 GetItemSpell,GetItemFamily=spell,family
end
do
 local info,quest,spell,family,slotInfo=GetItemInfo,GetContainerItemQuestInfo,GetItemSpell,GetItemFamily,GetContainerItemInfo
 local function check(mark,expected)
  cfg.junkMarks={[8]=mark}
  assert(fangCategory({cap=0})==expected)
 end
 for _,mark in ipairs({'vendor',true})do
  check(mark,'Junk for sale')
  GetContainerItemQuestInfo=function(_,slot)if slot==8 then return false,nil,1 end end
  check(mark,'Other');GetContainerItemQuestInfo=quest
  E.QuestModel={itemGoals={[8]={}}}
  check(mark,'Other');E.QuestModel=nil
  GetItemSpell=function(link)if link=='item:8' then return 'Use' end end
  check(mark,'Other');GetItemSpell=spell
  GetItemFamily=function(link)return link=='item:8' and 1 or 0 end
  check(mark,'Other');GetItemFamily=family
  GetContainerItemInfo=function(bag,slot)
   if slot==8 then return 'icon',1,nil,0,1 end
   return slotInfo(bag,slot)
  end
  check(mark,'Other');GetContainerItemInfo=slotInfo
 end
 cfg.vendorSell={smartKeep='8'}
 check(true,'Other');check('vendor','Junk for sale')
 cfg.vendorSell=nil
 GetItemInfo=function(link)
  if link=='item:8' then return 'Fang',link,0,1,1,'Misc','',1,'',nil,0 end
  return info(link)
 end
 check('vendor','Other');check('destroyOnly','Destroy only')
 GetItemInfo=info;cfg.junkMarks=nil
end
do
 local settings=cfg.unified
 settings.itemCategories={['3']='consumables',['5']='equipment',['6']='equipment',['7']='misc',['8']='equipment'}
 cfg.junkMarks={[6]='vendor'}
 cfg.destroy={cap=0}
 local _,groups=U.CategoryLayout(settings,10,{0})
 local names={}
 for _,group in ipairs(groups)do
  for _,item in ipairs(group)do names[item.id]=group.label end
 end
 assert(names[3]=='Tank'and names[5]=='Equipment'and names[6]=='Junk for sale'
  and names[7]=='Quests'and names[8]=='Equipment')
 assert(cfg.junkMarks[6]=='vendor' and not cfg.junkMarks[8])
 assert(E.Bags.Classify(5,'Trade Goods',false,cfg,nil,1)=='profession',
  'Visual assignments do not change the physical organizer')
 assert(U.AssignedCategory(settings,0,5,5,'item:5','Ore','Trade Goods',false,1)=='equipment')
 assert(not U.AssignedCategory(settings,0,6,6,'item:6','Cloth','Trade Goods',false,1))
 assert(not U.AssignedCategory(settings,0,7,7,'item:7','Scale','Quest',false,1))
 cfg.junkMarks=nil;cfg.destroy=nil;settings.itemCategories=nil
end
-- Native slot coordinates survive sales, loot and incidental layout requests.
do
 U.open=true
 local settings=cfg.unified
 local slots,groups,height=U.DisplayCategories(settings,10,{0})
 local old=data[7]
 data[7]=nil
 local read=GetContainerItemInfo
 GetContainerItemInfo=function()error('stable layouts must not rescan the inventory')end
 cfg.junkMarks={[5]='vendor'}
 local after,headings,h=U.DisplayCategories(settings,10,{0})
 assert(after==slots and headings==groups and h==height)
 data[11]=old
 assert(U.DisplayCategories(settings,10,{0})==slots)
 GetContainerItemInfo=read
 cfg.junkMarks=nil
 U.RefreshCategories()
 local rebuilt=U.DisplayCategories(settings,10,{0})
 assert(rebuilt~=slots and rebuilt[11].x==slots[7].x and rebuilt[11].y==slots[7].y)
 settings.alignedRows=true
 local aligned=U.DisplayCategories(settings,10,{0})
 assert(aligned~=rebuilt)
 local resized=U.DisplayCategories(settings,8,{0})
 assert(resized~=aligned)
 U.sizes[0]=13
 local larger=U.DisplayCategories(settings,8,{0})
 assert(larger~=resized and #larger==13)
 data[7],data[11]=old,nil
 function IsBagOpen()return nil end
 U.Close()
 U.sizes[0]=13
 assert(U.DisplayCategories(settings,8,{0})~=larger)
 U.sizes[0]=12;settings.alignedRows=nil
end
-- A modifier change must never rebuild the frozen layout or borrow a native
-- click handler. This client also returns numeric zero for released keys.
do
 local function unexpected()error('ordinary modifiers must leave native slots alone')end
 local button={stormCategoryBag=0,GetScript=unexpected,SetScript=unexpected,GetID=unexpected}
 local oldHook=hooksecurefunc
 hooksecurefunc=noop
 U.Apply();U.open=true
 hooksecurefunc=oldHook
 U.driver:SetScript('OnUpdate',nil)
 local oldFocus,oldCtrl,oldAlt,oldShift=GetMouseFocus,IsControlKeyDown,IsAltKeyDown,IsShiftKeyDown
 local ctrl,alt,shift
 function GetMouseFocus()return button end
 function IsControlKeyDown()return ctrl end
 function IsAltKeyDown()return alt end
 function IsShiftKeyDown()return shift end
 for _,keys in ipairs({{0,0,0},{0,1,0},{0,0,1},{1,1,0},{1,0,1}})do
  ctrl,alt,shift=unpack(keys)
  U.driver:OnEvent('MODIFIER_STATE_CHANGED')
  assert(not U.driver.OnUpdate,'modifier changes must not schedule a bag layout')
 end
 GetMouseFocus,IsControlKeyDown,IsAltKeyDown,IsShiftKeyDown=oldFocus,oldCtrl,oldAlt,oldShift
 U.open=false
end
-- The 66-slot backpack from the live screenshot. Every section must have
-- its own header, and widening the window must never add rows.
local groups={}
for i,n in ipairs({4,17,2,14,24,1,4})do
 groups[i]={}
 for j=1,n do groups[i][j]={}end
end
local previous=math.huge
for columns=4,18 do
 local height=U.PackSections(groups,columns)
 assert(height<=previous);previous=height
 for i,g in ipairs(groups)do
  assert(g.x+g.width<=columns*40 and g[#g].y+40<=height)
  for j=1,i-1 do
   local other=groups[j]
   assert(g.x>=other.x+other.width or g.y>=other[#other].y+40)
  end
  for _,item in ipairs(g)do
   assert(item.x>=g.x and item.x+36<=g.x+g.width and item.y>=g.y+19)
  end
 end
 if columns==11 or columns==18 then print(columns,'columns',height,'grid height')end
end
assert(previous<400)
-- Ten columns, one free slot. A fixed-height row per band needed 436 units.
local labels={'Quests','Sets','Equipment','Consumables','Professions','Other','Junk for sale','Free slots'}
local function checkLayout(counts,columns,headings,alignedRows)
 local groups={}
 for i,count in ipairs(counts)do
  local g={label=(headings or labels)[i]or 'Profession material '..i}
  for j=1,count do g[j]={}end
  groups[i]=g
 end
 local height=U.PackSections(groups,columns,alignedRows)
 local area=0
 for i,g in ipairs(groups)do
  area=area+(g.width+4)*g.height
  assert(g.y+g.height-4-(g[#g].y+36)==8,'last row must have the same eight-unit padding as the sides')
  assert(g.y+g.height<=height and g[#g].y+40<=g.y+g.height)
  assert(g.width>=(#g==1 and #g.label<=6 and 36 or #g.label<=10 and 76 or 116))
  assert(g.x>=0 and g.y>=0 and g.x+g.width<=columns*40 and g[#g].y+40<=height)
  for j=1,i-1 do
   local other=groups[j]
   if alignedRows then assert(g.y==other.y or g.y>=other[#other].y+40,'all columns must finish before a new band')end
   assert(g.x>=other.x+other.width+4 or g.y>=other.y+other.height,'section outlines cannot overlap')
  end
 end
 assert(area<=columns*40*height,'category boundaries must stay within the grid')
 return height,groups
end
-- Full backpack with a short Travel column and uneven bottom row.
checkLayout({1,5,17,2,13,26,2},10,{'Travel','Quests','Sets','Equipment','Consumables','Professions','Other'})
local full={3,17,3,14,26,1,1,1}
local compactHeight=8*40+2*34 -- two header bands including the rounded edges and gutters
assert(checkLayout(full,10)<=compactHeight)
assert(checkLayout(full,10)<=compactHeight,'reuse coordinates with new native slots')
local height,aligned=checkLayout({1,4,17,2,14,26,1,1},10,
 {'Travel','Quests','Sets','Equipment','Consumables','Professions','Other','Free slots'})
local travel,quests,sets,equipment,consumables,professions,other,free=unpack(aligned)
assert(travel.span==1 and other.span==1,'short single-item categories should fit one column')
assert(height<=compactHeight,'aligned categories fit in the compact ten-column layout')
assert(travel.y==0 and travel.y==quests.y and travel.y==professions.y)
assert(sets.y==equipment.y and other.y==free.y)
assert(travel[1].y==quests[1].y and quests[1].y==professions[1].y)
assert(equipment.x==consumables.x and equipment.span==2 and consumables.span==3)
assert(professions.x==other.x and other.x+40==free.x and free.x+free.width<=professions.x+professions.width)
local levelHeight,level=checkLayout({6,3},6)
assert(levelHeight==114 and level[1].y==level[2].y and level[1][6].y==level[2][3].y,
 'adjacent categories share both item rows when the height ties')
for _,counts in ipairs({full,{3,17,3,14,26,1,2},{1,2,1,4,3,1,8,2,6,1,12,2,3,7}})do
 local last=math.huge
 for columns=4,18 do
  local height=checkLayout(counts,columns)
  assert(checkLayout(counts,columns,nil,true)>=height)
  assert(height<=last);last=height
 end
end
dofile('epoch-mods-bag-autosort.lua')
local A=E.Bags.AutoSort
local now=5
function GetTime()return now end
function InCombatLockdown()return false end
function UnitIsDeadOrGhost()return false end
function GetCursorInfo()end
cfg.autoSort=false
U.open=true
BankFrame={IsShown=function()return true end}
A.ApplySettings()
assert(A.CanRun(false)and A.CanRun(true),'stacking is independent of physical sorting')
StackSplitFrame={IsShown=function()return true end}
assert(not A.CanRun(false)and not A.CanRun(true))
StackSplitFrame=nil
A.ManualInput(false)
A.driver:OnEvent('BAG_UPDATE',0)
assert(not A.CanRun(false),'intentional splits cancel automatic stacking')
A.CategoryOpened(false)
assert(A.CanRun(false))
do
 local organize=E.Bags.Organize
 local calls=0
 E.Bags.Organize=function(bank,automatic)
  assert(automatic and not bank);calls=calls+1
  A.Started(false,true);A.Finished(false,true);return true
 end
 A.ManualInput(true)
 now=6;A.driver:OnUpdate(.2)
 assert(calls==1)
 A.driver:OnEvent('BAG_UPDATE',0)
 now=7;A.driver:OnUpdate(.2)
 assert(calls==2,'new loot in an open category view can stack within 30 seconds')
 E.Bags.Organize=organize
end
do
 local function slot(bag,index,id,count)
  local item=id and {id=id,link='item:'..id,count=count,maxStack=id==9 and 5 or 1,family=0}
  return {bag=bag,slot=index,family=0,item=item}
 end
 for _,bank in ipairs({false,true})do
  local plan=bank and E.Bags.PlanBank or E.Bags.PlanUnified
  local first,last=bank and -1 or 0,bank and 5 or 1
  local before={slot(first,1),slot(first,2,9,1),slot(first,3,6948,1),slot(last,1,9,5),slot(last,2,9,1),slot(last,3,3,1)}
  local after={slot(first,1),slot(first,2,9,2),slot(first,3,6948,1),slot(last,1,9,5),slot(last,2),slot(last,3,3,1)}
  local result=plan(before,cfg)
  assert(#result.actions==1 and result.target==E.Bags.InventoryKey(after),'only two matching single potions should merge')
  assert(#plan(after,cfg).actions==0,'full stacks, empty slots and unrelated items stay put')
  before[2].item.count=4;before[5].item.count=3
  after[2].item.count=5;after[5]=slot(last,2,9,2)
  assert(plan(before,cfg).target==E.Bags.InventoryKey(after),'partial overflow must return to the source slot')
 end
end
cfg.unified.autoStack=false;A.ApplySettings()
assert(not A.CanRun(true)and not A.CanRun(false))
cfg.unified.categories=false
cfg.autoSort=true;A.ApplySettings()
A.states.bank.request=true
A.states.bags.vendorRequest=true
assert(A.CanRun(true),'ordinary bank auto-sort remains available')
assert(A.CanRun(false))
print('PASS: grouped inventory layout, native slot identities and stack-only merges in bags and bank')
