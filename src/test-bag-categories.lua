local function noop()end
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
dofile('epoch-mods-bag-autosort.lua')
local A=E.Bags.AutoSort
function GetTime()return 5 end
function InCombatLockdown()return false end
function UnitIsDeadOrGhost()return false end
function GetCursorInfo()end
A.enabled=true;A.states.bags.vendorRequest=true
assert(not A.CanRun(false))
cfg.unified.categories=false
assert(A.CanRun(false))
print('PASS: grouped inventory layout, native slot identities, set/material splits and auto-sort suppression')
