local function noop()end
function wipe(t)for k in pairs(t)do t[k]=nil end end
function CreateFrame()return {SetScript=noop,RegisterEvent=noop,Hide=noop,Show=noop}end
SlashCmdList={}
local cfg={unified={enabled=true,categories=true}}
EpochModsStormscion={Settings=function()return cfg end,ModuleEnabled=function()return true end}
dofile('cpa-common.lua')
dofile('epoch-mods-bags.lua')
dofile('epoch-mods-unified-bags.lua')
dofile('epoch-mods-bag-destroy.lua')
function GetContainerItemQuestInfo()return false end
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
E.GearRack={BagSetIndex=function()return {['item:3']='Tank',['item:4']='Healing'},function(link)return link end end}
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
for columns=4,18 do
 for _,split in ipairs({false,true})do
  cfg.unified.splitSets=split;cfg.unified.splitMaterials=split
  local slots,groups,height=U.CategoryLayout(cfg.unified,columns,{0})
  assert(#slots==12 and #groups==(split and 9 or 7))
  assert(groups[1].label=='Quests'and groups[#groups].label=='Free slots')
  assert(groups[2].label==(split and 'Healing'or'Sets'))
  assert(groups[#groups-1].label=='Junk')
  assert(slots[2].y<slots[1].y or slots[2].y==slots[1].y and slots[2].x<slots[1].x)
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
assert(fangCategory({markedJunk={[8]=true}})=='Review')
assert(fangCategory({cap=1})=='Junk')
-- Native slot coordinates survive sales, loot and incidental layout requests.
do
 U.open=true
 local settings=cfg.unified
 local slots,groups,height=U.DisplayCategories(settings,10,{0})
 local old=data[7]
 data[7]=nil
 local read=GetContainerItemInfo
 GetContainerItemInfo=function()error('stable layouts must not rescan the inventory')end
 local after,headings,h=U.DisplayCategories(settings,10,{0})
 assert(after==slots and headings==groups and h==height)
 data[11]=old
 assert(U.DisplayCategories(settings,10,{0})==slots)
 GetContainerItemInfo=read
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
local labels={'Quests','Sets','Equipment','Consumables','Professions','Other','Junk','Free slots'}
local function checkLayout(counts,columns,headings,alignedRows)
 local groups={}
 for i,count in ipairs(counts)do
  local g={label=(headings or labels)[i]or 'Profession material '..i}
  for j=1,count do g[j]={}end
  groups[i]=g
 end
 local height=U.PackSections(groups,columns,alignedRows)
 for i,g in ipairs(groups)do
  assert(g.width>=(#g.label<=10 and 76 or 116))
  assert(g.x>=0 and g.y>=0 and g.x+g.width<=columns*40 and g[#g].y+40<=height)
  for j=1,i-1 do
   local other=groups[j]
   if alignedRows then assert(g.y==other.y or g.y>=other[#other].y+40,'all columns must finish before a new band')end
   assert(g.x>=other.x+other.width or g.y>=other[#other].y+40,'headers and item blocks cannot overlap')
  end
 end
 return height,groups
end
local full={3,17,3,14,26,1,1,1}
assert(checkLayout(full,10)<=358)
assert(checkLayout(full,10)<=358,'reuse coordinates with new native slots')
local height,aligned=checkLayout({1,4,17,2,14,26,1,1},10,
 {'Travel','Quests','Sets','Equipment','Consumables','Professions','Other','Free slots'})
local travel,quests,sets,equipment,consumables,professions,other,free=unpack(aligned)
assert(height<=358,'aligned categories fit in the compact ten-column layout')
assert(travel.y==0 and travel.y==quests.y and travel.y==professions.y)
assert(sets.y==equipment.y and other.y==free.y)
assert(travel[1].y==quests[1].y and quests[1].y==professions[1].y)
assert(equipment.x==consumables.x and equipment.width==consumables.width)
assert(professions.x==other.x and professions.x+professions.width==free.x+free.width)
local levelHeight,level=checkLayout({6,3},6)
assert(levelHeight==99 and level[1].y==level[2].y and level[1][6].y==level[2][3].y,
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
function GetTime()return 5 end
function InCombatLockdown()return false end
function UnitIsDeadOrGhost()return false end
function GetCursorInfo()end
A.enabled=true;A.states.bags.vendorRequest=true
assert(not A.CanRun(false))
BankFrame={IsShown=function()return true end}
A.ApplySettings()
A.states.bank.request=true
assert(not A.CanRun(true),'categorized bank must not trigger physical sorting')
cfg.unified.categories=false
A.states.bags.vendorRequest=true
assert(A.CanRun(true),'ordinary bank auto-sort remains available')
assert(A.CanRun(false))
print('PASS: grouped inventory layout, native slot identities, set/material splits and auto-sort suppression')
