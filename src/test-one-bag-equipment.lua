local function noop()end
local driver
SlashCmdList={}
function CreateFrame()
 local f={SetScript=function(self,k,v)self[k]=v end,RegisterEvent=noop,Hide=noop,Show=noop}
 if not driver then driver=f end
 return f
end
local cfg={unified={enabled=true,categories=true}}
local message
EpochModsStormscion={Settings=function()return cfg end,ModuleEnabled=function()return true end,Print=function(s)message=s end}
local E=EpochModsStormscion
dofile('cpa-common.lua')
driver=nil
dofile('epoch-mods-bags.lua')
LootFrame={strata='HIGH',HookScript=function(self,k,v)self[k]=v end,
 IsShown=function()return true end,GetFrameStrata=function(self)return self.strata end,
 SetFrameStrata=function(self,v)self.strata=v end}
dofile('epoch-mods-unified-bags.lua')
local U=E.Bags.Unified
LootFrame:OnShow();assert(LootFrame.strata=='HIGH')
U.open=true
LootFrame:OnShow();assert(LootFrame.strata=='FULLSCREEN')
LootFrame:OnHide();assert(LootFrame.strata=='HIGH')
LootFrame=nil
local items={[0]={1,6948,30},[1]={2,3}}
local sizes={[0]=3,[1]=2}
local equipped,cursor,menu=20
function InCombatLockdown()return false end
function UnitIsDeadOrGhost()return false end
function ContainerIDToInventoryID(id)return 19+id end
function GetInventoryItemLink(_,id)if id==20 and equipped then return 'item:'..equipped end end
function GetContainerNumSlots(id)return sizes[id]or 0 end
function GetContainerNumFreeSlots(id)
 local n=0
 for i=1,GetContainerNumSlots(id)do if not items[id][i]then n=n+1 end end
 return n,0
end
function GetContainerItemLink(id,i)if items[id][i]then return 'item:'..items[id][i]end end
function GetContainerItemInfo(id,i)if items[id][i]then return 'icon',1 end end
function GetItemFamily()return 0 end
function GetItemInfo(link)
 local bag=link=='item:30'
 return bag and 'New bag'or link,link,1,1,1,'Miscellaneous','',1,bag and 'INVTYPE_BAG'or '','icon',50
end
function PickupContainerItem(b,i)items[b][i],cursor=cursor,items[b][i]end
function PickupInventoryItem(id)
 assert(id==20 and cursor==30)
 items[0][3],equipped,cursor=equipped,cursor,nil
end
function PickupBagFromSlot(id)
 assert(id==20 and GetContainerNumFreeSlots(1)==2)
 cursor,equipped=equipped,nil
end
function GetCursorInfo()if cursor then return 'item',cursor,'item:'..cursor end end
function UIDropDownMenu_CreateInfo()return {}end
function UIDropDownMenu_AddButton(info)menu[info.text]=info.func end
function UIDropDownMenu_Initialize(_,fn)menu={};fn(nil,1)end
function ToggleDropDownMenu()end
U.sizes[0]=3
local slots,groups=U.CategoryLayout(cfg.unified,10,{0})
assert(groups[1].label=='Travel'and slots[2].x==0 and slots[2].y==18+8)
cfg.unified.hearthstoneFirst=false
assert(select(2,U.CategoryLayout(cfg.unified,10,{0}))[1].label~='Travel')
local function open()U.OpenBagMenu({bag=1})end
open()
items[0][3]=4;menu['New bag']()
assert(equipped==20 and not cursor,'reject stale replacement')
items[0][3]=nil;items[1][2]=30;open();menu['New bag (move out first)']()
assert(items[0][3]==30 and not items[1][2]and equipped==20 and not cursor)
items[1][2]=3;open();menu['New bag']()
assert(equipped==30 and items[0][3]==20 and items[1][1]==2 and not cursor)
local function remove()
 open();menu['Remove bag']()
 for i=1,20 do driver:OnUpdate(.1)end
 assert(not E.Bags.IsOrganizing()and not cursor)
end
sizes[0]=5;remove()
assert(equipped==30 and items[1][1]==2 and message:find('Make room'),'reserve a slot for the bag before moving anything')
sizes[0]=6;remove()
assert(not equipped and items[0][4]==2 and items[0][5]==3 and items[0][6]==30)
print('PASS: Hearthstone first, filled bag replacement, stale selection, space checks and removal')
