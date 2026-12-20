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
