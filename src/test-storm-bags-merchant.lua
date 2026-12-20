local Frame={}
function Frame:SetScript(event,handler)self[event]=handler end
function Frame:RegisterEvent(event)self.events[event]=true end
function Frame:UnregisterEvent(event)self.events[event]=nil end
function Frame:UnregisterAllEvents()self.events={}end
function Frame:HookScript()end
function Frame:Show()self.shown=true end
function Frame:Hide()self.shown=false end
function Frame:IsShown()return self.shown end
function CreateFrame()return setmetatable({events={}},{__index=Frame})end

local now,messages=0,{}
local size=8
NUM_BAG_SLOTS=4
SlashCmdList={}
function GetTime()return now end
function GetContainerNumSlots(bag)return bag==0 and size or 0 end
function InCombatLockdown()return false end
function GetCursorInfo()end
function IsShiftKeyDown()return false end
EpochModsStormscion={ModuleEnabled=function()return true end,Print=function(message)messages[#messages+1]=message end}
dofile('cpa-common.lua')
local flag=EpochModsStormscion.CPA.IsClientFlag
assert(flag(true) and flag(1) and not flag(0) and not flag(false) and not flag(nil))
dofile('epoch-mods-bags.lua')
local E=EpochModsStormscion
local B=E.Bags
local settings={affinities={['0']={misc=true}},overflow={},hearthstoneCorner='off'}

local function item(id,quality,value)
 return {id=id,link='item:'..id,count=1,maxStack=1,category='misc',name='Item '..id,
  family=0,quality=quality,sellPrice=value}
end
local function slot(index,stack)return {bag=0,slot=index,family=0,item=stack}end
local empty,first,second=slot(1),slot(2,item(1,0,1)),slot(3,item(1,0,1))
local action=B.LayoutStep({empty,second,first},settings)
assert(action.source==first and action.target==empty,'separate bags break ties by native slot order')
assert(not B.ItemLess(first.item,second.item,settings),'identical stacks compare equal')
local plan=B.PlanUnified({empty,first,second},settings)
assert(#plan.actions==1 and plan.actions[1].source.slot==3 and plan.actions[1].target.slot==1,
 'unified bags keep an interchangeable stack already in the correct slot')
assert(not empty.item and first.item.count==1 and second.item.count==1,'planning preserves its input stacks')
local gray,white,higherValue=item(2,0,99),item(3,1,1),item(4,1,5)
assert(B.ItemLess(white,gray,settings)and B.ItemLess(higherValue,white,settings),'quality and value sort order')
assert(B.ItemLess(gray,white,{qualityFirst=false}),'legacy vendor-junk sort order')
assert(B.ItemLess(white,higherValue,{sortByValue=false}),'name order when value sorting is off')

local stocks={
 [2]={id=2,count=3,quality=0,price=10},[3]={id=3,count=4,quality=0,price=5,locked=1},
 [4]={id=4,count=1,quality=1,price=15},[5]={id=5,count=1,quality=0,price=20},
 [6]={id=6,count=1,quality=0,price=25},[7]={id=7,count=1,quality=0,price=30},
 [8]={id=8,count=1,quality=1,price=35},
}
local uses,linkReads,infoReads={},{},{}
function GetContainerItemLink(_,index)
 linkReads[index]=(linkReads[index]or 0)+1
 local entry=stocks[index];return entry and 'item:'..entry.id
end
function GetContainerItemInfo(_,index)
 infoReads[index]=(infoReads[index]or 0)+1
 local entry=stocks[index];return entry and 'icon',entry and entry.count,entry and entry.locked,entry and entry.quality
end
function GetItemInfo(link)
 if link==2794 then return 'Quest',nil,1,nil,nil,'Quest'end
 local id=tonumber(link:match('%d+'))
 local entry=stocks[id]
 return 'Item '..id,nil,entry.quality,nil,nil,'Trade Goods',nil,nil,'',nil,entry.price
end
function UseContainerItem(_,index)uses[#uses+1]=index end
local saleConfig={enabled=true,summary=true,exclude='4 5',markedJunk={[6]=true}}
local destroy={cap=0,markedJunk={[7]=true,[8]=true}}
local profile={vendorSell=saleConfig,destroy=destroy}
E.Settings=function()return profile end
function GetContainerItemQuestInfo(_,slot)return slot==8 end
function GetItemSpell()end
function GetItemFamily()return 0 end
dofile('epoch-mods-bag-destroy.lua')
B.QoL={Active=function(key)return key=='vendorSell'and saleConfig.enabled end}
E.FeatureSettings={Initialize=function()end,CanOwn=function()return true end,Group=function(_,key)
 return key=='vendorSell'and saleConfig or {}
end}
local saleFinished,idle=0,0
B.AutoSort={VendorSaleFinished=function()saleFinished=saleFinished+1 end,
 VendorActionsFinished=function()idle=idle+1 end}
MerchantFrame=CreateFrame();MerchantFrame:Show()
dofile('epoch-mods-bag-runtime.lua')
local Q=B.QoL
local function tick()now=now+.25;Q.driver:OnUpdate()end
Q.ApplySettings()
Q.repairFrame:OnEvent('MERCHANT_SHOW')
tick()
assert(table.concat(uses,',')=='7,2,4','destroy marks sell first, even over the destruction cap, except protected stacks')
stocks[7]=nil
assert(not linkReads[1],'merchant scan skips empty slot link reads')
stocks[2].count=1
stocks[4]=nil
stocks[3].locked=nil
local removedStackReads=infoReads[4]
Q.seller:OnEvent('ITEM_LOCK_CHANGED')
tick()
assert(table.concat(uses,',')=='7,2,4,3','unlocked stack is attempted once after earlier sales settle')
assert(infoReads[4]==removedStackReads,'confirmation skips count reads after the original link disappears')
stocks[3]=nil
tick()
assert(messages[1]=='Sold junk for 85c.'and #messages==1,'summary counts partial and complete sales')
assert(saleFinished==1 and idle==1 and not Q.IsMerchantBusy()and not Q.driver.OnUpdate,'sale finishes and scheduler sleeps')
MerchantFrame:Hide();Q.repairFrame:OnEvent('MERCHANT_CLOSED');tick()
saleConfig.enabled=false
stocks[7]={id=7,count=2,quality=1,price=30,locked=1}
MerchantFrame:Show();Q.repairFrame:OnEvent('MERCHANT_SHOW');tick()
assert(#uses==4 and Q.IsSelling(),'locked marked stack waits')
stocks[7].locked=nil;tick()
assert(#uses==5 and uses[5]==7,'only explicitly destroy-marked items sell with general sales off')
stocks[7]=nil;tick()
assert(messages[2]=='Sold junk for 60c.'and not Q.IsMerchantBusy()and #uses==5)
MerchantFrame:Hide();Q.repairFrame:OnEvent('MERCHANT_CLOSED');tick()
stocks[7]={id=7,count=1,quality=1,price=30}
function IsShiftKeyDown()return true end
MerchantFrame:Show();Q.repairFrame:OnEvent('MERCHANT_SHOW')
assert(not Q.IsMerchantBusy()and #uses==5,'Shift bypass also skips destruction marks')
print('Storm UI bag sorting and merchant sale tests passed')

-- Failed fast loot can arrive immediately or after the cursor has moved.
UIParent=CreateFrame();LootFrame=CreateFrame();UISpecialFrames={}
local cursorX,cursorY,underMouse=900,80,'0'
function GetCursorPosition()return cursorX,cursorY end
function GetCVar()return underMouse end
function GetNumLootItems()return 2 end
function GetLootSlotInfo()return 1,'Skull',1,0,false end
function IsModifiedClick()return false end
function LootSlot()end
function Frame:GetEffectiveScale()return 1 end
function Frame:GetWidth()return self==UIParent and 960 or 256 end
function Frame:GetHeight()return self==UIParent and 600 or self==LootFrame and 256 or 36 end
function Frame:GetNumPoints()return 0 end
function Frame:GetAttribute(key)return self[key]end
function Frame:SetAttribute(key,value)self[key]=value end
function Frame:HookScript(key,fn)self[key]=fn end
function Frame:GetParent()return LootFrame end
function Frame:GetLeft()return self.x end
function Frame:GetTop()return self.y end
function Frame:GetCenter()return self.x,self.y end
function Frame:ClearAllPoints()self.x,self.y=nil,nil end
function Frame:Raise()end
function Frame:SetPoint(_,parent,point,x,y)
 self.x,self.y=(parent.x or 0)+x,(parent.y or 0)+y
 if point=='BOTTOM'then self.y=self.y-parent:GetHeight()end
end
LootButton1,LootButton2=CreateFrame(),CreateFrame()
function LootFrame_Show(frame)
 assert(frame.x==704 and frame.y==256,'position must settle before showing loot')
 frame:Show()
 if underMouse=='1'then frame.x,frame.y=100,500 end
 LootButton1.x,LootButton1.y=810,120
 LootButton2.x,LootButton2.y=810,80
 LootButton2:Show()
end
ERR_INV_FULL='Full'
for _,mode in ipairs({'0','1'})do
 underMouse=mode;cursorX,cursorY=900,80
 local driver=Q.autoLoot
 driver:OnEvent('LOOT_OPENED',1)
 cursorX,cursorY=140,405
 if mode=='0'then driver:OnEvent('UI_ERROR_MESSAGE',ERR_INV_FULL)
 else now=now+1;driver:OnUpdate()end
 assert(LootFrame:IsShown()and LootFrame.x==704 and LootFrame.y==256)
 driver:OnUpdate()
 assert(not driver.OnUpdate and LootButton1.x==728 and LootButton1.y==176)
 assert(LootButton2.x==728 and LootButton2.y==136)
 driver:OnEvent('LOOT_CLOSED');LootFrame:Hide();LootFrame:OnHide()
 assert(#UISpecialFrames==0 and not LootFrame['UIPanelLayout-defined'])
end
print('PASS: full bags and delayed loot restore native row anchors and cursor placement')
do
 local sets={[1]='Feral'}
 E.GearRack={BagSetIndex=function()return sets,function(link)return tonumber(link:match('item:(%d+)'))end end}
 function GetContainerItemLink(_,slot)
  if slot<=3 then return '|cff0070dd|Hitem:'..slot..':0|h[Azure Blade]|h|r'end
 end
 function GetContainerItemInfo(_,slot)if slot==4 then return 'loading'end end
 function GetContainerItemQuestInfo(_,slot)return nil,slot==3 and 12 end
 function GetItemInfo(link)
  if type(link)=='string'then return 'Azure Blade',link,3,40,30,'Weapon','Sword',1,'INVTYPE_WEAPON'end
 end
 B.IsMarkedDestroyJunk=function(id)return id==2 end
 B.IsMarkedVendorJunk=function(id)return id==1 end
 assert(Q.StorageFilter('blade #bank azUre #set #blue')(-1,1))
 assert(not Q.StorageFilter('#bags')(5,1)and not Q.StorageFilter('#bank')(0,1))
 assert(Q.StorageFilter('#bags #spare #rare 2')(0,2)and not Q.StorageFilter('#spare')(0,1))
 assert(Q.StorageFilter('#quest')(0,3)and not Q.StorageFilter('#gear')(0,3))
 assert(Q.StorageFilter('#marked')(0,1)and Q.StorageFilter('#marked')(0,2)and not Q.StorageFilter('#marked')(0,3))
 assert(not Q.StorageFilter('#free')(0,4)and Q.StorageFilter('#free')(0,5))
 sets={}
 assert(not Q.StorageFilter('#spare')(0,2))
 local function makeButton(id)
  local b=CreateFrame()
  b.id,b.alpha,b.mouse=id,.8,true
  function b:GetID()return self.id end
  function b:GetAlpha()return self.alpha end
  function b:SetAlpha(a)self.alpha=a end
  function b:IsMouseEnabled()return self.mouse end
  function b:EnableMouse(v)self.mouse=v end
  return b
 end
 ContainerFrame1=makeButton(0);ContainerFrame1.size=1;ContainerFrame1:Show()
 function ContainerFrame1:GetName()return 'ContainerFrame1'end
 ContainerFrame1Item1=makeButton(1)
 BankFrame=CreateFrame();BankFrame:Show();BankFrameItem1=makeButton(2)
 local carried,bank
 B.Unified={UpdateSearchResults=function(a,b)carried,bank=a,b end}
 Q.Active=function(key)return key=='search'end
 Q.searchBox={Show=function()end,GetText=function(self)return self.query end,query='#bank'}
 Q.ApplySettings()
 assert(carried==0 and bank==1 and not ContainerFrame1Item1.mouse and ContainerFrame1Item1.alpha==0)
 Q.searchBox.query='#bags'
 Q.driver:OnEvent('BAG_UPDATE');now=now+.08;Q.driver:OnEvent('BAG_UPDATE');now=now+.03;Q.driver:OnUpdate()
 assert(carried==1 and bank==0 and ContainerFrame1Item1.mouse and not BankFrameItem1.mouse)
 Q.searchBox.query='';Q.ApplySettings()
 assert(BankFrameItem1.mouse and BankFrameItem1.alpha==.8 and not Q.driver.events.BAG_UPDATE)
end
print('PASS: carried and bank filters, set membership, marks and uncached slots')
