local Frame={}
function Frame:SetScript(event,handler)self[event]=handler end
function Frame:RegisterEvent(event)self.events[event]=true end
function Frame:UnregisterEvent(event)self.events[event]=nil end
function Frame:UnregisterAllEvents()self.events={}end
function Frame:HookScript()end
function Frame:RegisterForClicks()end
function Frame:Show()self.shown=true end
function Frame:Hide()self.shown=false end
function Frame:IsShown()return self.shown end
function CreateFrame()return setmetatable({events={}},{__index=Frame})end

local now,messages=0,{}
local bagsEnabled,owns,shift,alt=true,true,0,0
local size=8
NUM_BAG_SLOTS=4
SlashCmdList={}
function GetTime()return now end
function GetContainerNumSlots(bag)return bag==0 and size or 0 end
function InCombatLockdown()return false end
function GetCursorInfo()end
function IsShiftKeyDown()return shift end
function IsAltKeyDown()return alt end
function IsControlKeyDown()return 0 end
function ContainerFrameItemButton_OnModifiedClick()end
function hooksecurefunc(name,callback)
 local original=_G[name]
 _G[name]=function(...)original(...);callback(...)end
end
EpochModsStormscion={ModuleEnabled=function()return bagsEnabled end,Print=function(message)messages[#messages+1]=message end}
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
local itemData={}
function GetContainerItemLink(_,index)
 linkReads[index]=(linkReads[index]or 0)+1
 local entry=stocks[index];return entry and not entry.linkPending and 'item:'..entry.id or nil
end
function GetContainerItemInfo(_,index)
 infoReads[index]=(infoReads[index]or 0)+1
 local entry=stocks[index]
 if entry then return 'icon',entry.count,entry.locked,entry.quality,entry.readable,entry.lootable end
end
function GetItemInfo(link)
 if link==2794 then return 'Quest',nil,1,nil,nil,'Quest'end
 if link==2589 then return 'Linen Cloth',nil,1,nil,nil,'Trade Goods'end
 local id=tonumber(tostring(link):match('%d+'))
 local entry=itemData[id]or stocks[id]
 if not entry or entry.uncached then return end
 return entry.name or 'Item '..id,nil,entry.quality,nil,nil,entry.class or 'Trade Goods',nil,nil,entry.equip or '',nil,entry.price
end
function UseContainerItem(_,index)uses[#uses+1]=index end
local saleConfig={enabled=true,chatSummary=true,exclude='4 5 6'}
local repairConfig={}
local destroy={cap=0,markedJunk={[7]=true,[8]=true}}
local profile={vendorSell=saleConfig,destroy=destroy}
E.Settings=function()return profile end
function GetContainerItemQuestInfo(_,slot)
 local entry=stocks[slot]
 if entry then return entry.quest or 0,entry.questID or 0,entry.active or 0 end
end
stocks[8].quest=1
function GetItemSpell()end
function GetItemFamily()return 0 end
E.FeatureSettings={Initialize=function()end,CanOwn=function()return owns end,Group=function(_,key)
 return key=='vendorSell'and saleConfig or repairConfig
end}
B.QoL={Active=function(key)return key=='vendorSell'and bagsEnabled and owns and saleConfig.enabled end}
local saleFinished,idle=0,0
B.AutoSort={VendorSaleFinished=function()saleFinished=saleFinished+1 end,
 VendorActionsFinished=function()idle=idle+1 end}
MerchantFrame=CreateFrame();MerchantFrame:Show()
dofile('epoch-mods-bag-junk.lua')
dofile('epoch-mods-vendor-supplies.lua')
dofile('epoch-mods-bag-runtime.lua')
dofile('epoch-mods-bag-destroy.lua')
local Q=B.QoL
saleConfig.markedJunk={[90001]=true}
destroy.markedJunk[90002]='destroyOnly'
local migrated=B.JunkMarks()
assert(migrated[90001]=='vendor'and migrated[90002]=='destroyOnly'and migrated[7]==true)
assert(not saleConfig.markedJunk and not destroy.markedJunk and B.JunkMarks()==migrated)
migrated[90001],migrated[90002]=nil,nil
local function tick()now=now+.25;if Q.driver.OnUpdate then Q.driver:OnUpdate()end end
Q.ApplySettings()
Q.repairFrame:OnEvent('MERCHANT_SHOW')
tick()
assert(table.concat(uses,',')=='7','destroy marks sell first, even over the destruction cap, except protected stacks')
stocks[7]=nil
tick()
assert(table.concat(uses,',')=='7,2,4','gray items and white sale exceptions sell after the priority batch settles')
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
saleConfig.chatSummary=nil;saleConfig.summary=true
stocks[7]={id=7,count=2,quality=1,price=30,locked=1}
MerchantFrame:Show();Q.repairFrame:OnEvent('MERCHANT_SHOW');tick()
assert(#uses==4 and Q.IsSelling(),'locked marked stack waits')
stocks[7].locked=nil;tick()
assert(#uses==5 and uses[5]==7,'only explicitly destroy-marked items sell with general sales off')
stocks[7]=nil;tick()
assert(#messages==1 and not Q.IsMerchantBusy()and #uses==5,'old default summary stays quiet')
saleConfig.chatSummary=true
MerchantFrame:Hide();Q.repairFrame:OnEvent('MERCHANT_CLOSED');tick()
stocks[7]={id=7,count=1,quality=1,price=30}
shift=1
MerchantFrame:Show();Q.repairFrame:OnEvent('MERCHANT_SHOW')
assert(not Q.IsMerchantBusy()and #uses==5,'Shift bypass also skips destruction marks')
print('Storm UI bag sorting and merchant sale tests passed')

do
 local function closeMerchant()
  MerchantFrame:Hide();Q.repairFrame:OnEvent('MERCHANT_CLOSED');tick()
 end
 local function openMerchant()
  MerchantFrame:Show();Q.repairFrame:OnEvent('MERCHANT_SHOW')
 end
 local function rightClickMark(slot)
  local parent={GetID=function()return 0 end}
  local button={GetParent=function()return parent end,GetID=function()return slot end}
  alt=1;ContainerFrameItemButton_OnModifiedClick(button,'RightButton');alt=0
 end
 closeMerchant()
 shift=0;size=12;uses={};messages={};profile.junkMarks={}
 saleConfig.enabled=true;saleConfig.exclude='14000';saleConfig.verifiedWhite=false;saleConfig.smartMaterials=true
 dofile('epoch-mods-profession-data.lua')
 function GetNumSkillLines()return 2 end
 function GetSkillLineInfo(row)
  if row==1 then return 'Secondary Skills',1,1 end
  return 'Cooking',0,0,225
 end
 function GetSpellInfo(id)if id==2550 then return 'Cooking'end end
 itemData={
  [12208]={name='Tender Wolf Meat',quality=1,price=60},
  [14000]={quality=1,price=10},[14001]={quality=0,price=10},[14002]={quality=1,price=10},
  [14003]={quality=0,price=10,class='Quest'},[14004]={quality=0,price=10},
 }
 stocks={[2]={id=12208,count=3,quality=1}}
 local plan=Q.PlanSmartSales(saleConfig,{})
 assert(plan and not Q.CanSellSupply(plan,0,2,3,false),'unmarked Tender Wolf Meat has a Cooking recipe that is still useful')
 rightClickMark(2)
 assert(profile.junkMarks[12208]=='vendor' and not destroy.markedJunk,'Alt saves a vendor-only mark')
 saleConfig.smartKeep='12208'
 stocks[1]={id=14001,count=1,quality=0}
 stocks[3]={id=12208,count=2,quality=1,locked=1}
 stocks[4]={id=12208,count=1,quality=1,active=1}
 stocks[5]={id=12208,count=1,quality=1,questID=42}
 stocks[6]={id=14000,count=1,quality=1,active=1}
 stocks[7]={id=14002,count=1,quality=1}
 stocks[8]={id=14003,count=1,quality=0}
 E.QuestModel={itemGoals={[14002]={}}};profile.junkMarks[14002]='vendor'
 stocks[2].linkPending=true;itemData[12208].uncached=true
 local quote,repairs,restockReady=20,0,0
 function CanMerchantRepair()return 1 end
 function GetRepairAllCost()return quote,1 end
 function GetMoney()return 100 end
 function RepairAllItems()repairs=repairs+1;quote=0 end
 E.Automation={RestockEnabled=function()return true end,IsRestocking=function()return true end,
  MerchantOpened=function()assert(Q.IsMerchantBusy())end,MerchantClosed=function()end,
  MerchantReady=function()assert(Q.CanRestock());restockReady=restockReady+1 end}
 repairConfig.enabled=true;Q.ApplySettings();openMerchant()
 assert(repairs==1 and #uses==0 and not Q.CanRestock(),'repair goes first on merchant opening')
 tick()
 assert(#uses==0 and Q.IsSelling(),'missing bag link keeps the priority batch pending')
 stocks[2].linkPending=nil;tick()
 assert(#uses==0 and Q.IsSelling(),'missing item information keeps the priority batch pending')
 itemData[12208].uncached=nil
 assert(Q.seller.events.GET_ITEM_INFO_RECEIVED)
 Q.seller:OnEvent('GET_ITEM_INFO_RECEIVED',12208);tick()
 assert(table.concat(uses,',')=='2','explicitly marked meat sells before gray junk despite Cooking and the optional keep list')
 stocks[2]=nil;tick()
 assert(#uses==1 and not Q.CanRestock(),'locked marked stack delays ordinary sales and restock')
 stocks[3].locked=0;Q.seller:OnEvent('ITEM_LOCK_CHANGED');tick()
 assert(table.concat(uses,',')=='2,3','priority stack sells when unlocked')
 stocks[3]=nil;tick()
 assert(table.concat(uses,',')=='2,3,1','native quest flags, active quest objectives and quest-class items are protected')
 stocks[1]=nil;tick()
 assert(restockReady==1 and messages[#messages]=='Sold junk for 310c.' and not Q.IsMerchantBusy())
 closeMerchant();E.Automation=nil;repairConfig.enabled=false;Q.ApplySettings()

 stocks={[1]={id=14001,count=1,quality=0},[2]={id=12208,count=1,quality=1}}
 for _,setting in ipairs({'disabled','bags','owner','shift'})do
  saleConfig.enabled=setting~='disabled';bagsEnabled=setting~='bags';owns=setting~='owner'
  shift=setting=='shift'and 1 or 0
  openMerchant()
  assert(not Q.IsMerchantBusy()and #uses==3,setting..' prevents vendor marks from starting a sale')
  closeMerchant()
 end
 shift=0;saleConfig.enabled=true
 itemData[12208].uncached=true
 openMerchant();tick()
 for _=1,21 do tick()end
 assert(uses[4]==1 and #uses==4,'ordinary junk can sell after the bounded item-data wait')
 stocks[1]=nil;tick()
 assert(not Q.IsMerchantBusy()and not Q.seller.events.GET_ITEM_INFO_RECEIVED,'seller releases its cache listener at timeout')
 closeMerchant();itemData[12208].uncached=nil

 rightClickMark(2)
 assert(not B.IsMarkedVendorJunk(12208),'Alt-right-click removes the persistent vendor mark')
 saleConfig.smartKeep=''
 openMerchant();tick()
 assert(#uses==4,'unmarked Tender Wolf Meat is kept by the profession rules')
 closeMerchant();rightClickMark(2)
 stocks[1]={id=14001,count=1,quality=0};rightClickMark(1)
 saleConfig.exclude='14000 14001'
 openMerchant();tick()
 assert(uses[5]==1 and uses[6]==2,'explicit marks take priority over sale exceptions for both gray and white items')
 closeMerchant()
 itemData[12208].uncached=true;stocks[1]=nil
 openMerchant();tick()
 assert(Q.IsMerchantBusy(),'a marked stack can still be waiting when the merchant closes')
 closeMerchant();itemData[12208].uncached=nil;tick()
 assert(#uses==6 and not Q.IsMerchantBusy(),'closing before item data arrives cancels the sale')
 stocks[1]={id=14001,count=1,quality=0};saleConfig.exclude=''
 stocks[3]={id=14004,count=1,quality=0}
 destroy.cap=10
 local held
 function UnitIsDeadOrGhost()return false end
 function GetCursorInfo()if held then return 'item',held.id,'item:'..held.id end end
 function PickupContainerItem(_,slot)held=stocks[slot];stocks[slot]=nil end
 function DeleteCursorItem()held=nil end
 B.AutoSort.ManualInput=function()end
 GameTooltip={Hide=function()end,SetOwner=function()end,SetText=function(_,title)
  assert(title=='Destroy / Sell Junk')end,AddLine=function()end,Show=function()end}
 local button=CreateFrame();B.DestroyItems.SetButtonActions(button,button)
 local reviewed=B.DestroyItems.ReviewStacks(destroy,10)
 assert(#reviewed==3,'review includes marked and automatic stacks together')
 assert(reviewed[3].id==12208 and reviewed[3].marked=='vendor')
 button:OnEnter();button:OnClick('RightButton')
 assert(not stocks[1]and not stocks[2]and not stocks[3],'explicit right-click destruction includes marked gray and white items')
 E.QuestModel=nil
end
print('PASS: priority vendor marks, Cooking reagents, merchant ordering, cache retries and destruction safety')

do
 local oldCreateFrame,oldConjured=CreateFrame,ITEM_CONJURED
 local oldControl,oldSpell,oldFamily=IsControlKeyDown,GetItemSpell,GetItemFamily
 local oldTooltipOwner=GameTooltip.GetOwner
 local C=E.CPA
 local oldFont,oldPanel,oldEscape,oldSet=C.Font,C.SetBagPanelAppearance,C.RegisterEscapeWindow,C.Set
 local noop=function()end
 local reviewFrame=setmetatable({},{__index=Frame})
 for _,method in ipairs({'SetSize','SetPoint','SetFrameStrata','EnableMouse','SetClampedToScreen','SetNumeric',
  'SetMaxLetters','SetAutoFocus','SetScrollChild','ClearFocus','SetTextColor','SetChecked','SetHeight',
  'SetHighlightTexture','SetVertexColor','SetTexCoord','SetJustifyH','SetTexture','SetVerticalScroll',
  'Enable','Disable'})do reviewFrame[method]=noop end
 function reviewFrame:GetParent()return self.parent end
 function reviewFrame:SetText(text)self.text=text end
 function reviewFrame:GetText()return self.text end
 function reviewFrame:Hide()self.shown=false;if self.OnHide then self:OnHide()end end
 function reviewFrame:GetHighlightTexture()return self end
 function reviewFrame:CreateTexture()return CreateFrame('Texture',nil,self)end
 reviewFrame.CreateFontString=reviewFrame.CreateTexture
 C.Font,C.SetBagPanelAppearance,C.RegisterEscapeWindow=noop,noop,noop
 C.Set=function(_,key,value)assert(key=='destroy.cap');destroy.cap=tonumber(value)end
 GameTooltip.GetOwner=noop
 ITEM_CONJURED='Objet invoqué'
 local scannerLine
 function CreateFrame(kind,name,parent)
  local frame=setmetatable({events={},parent=parent},{__index=reviewFrame})
  if name then _G[name]=frame end
  if kind=='GameTooltip'then
   frame.SetOwner=noop
   function frame:ClearLines()scannerLine=nil end
   function frame:SetBagItem(_,slot)if stocks[slot].conjured then scannerLine=ITEM_CONJURED end end
   function frame:NumLines()return scannerLine and 2 or 1 end
   _G[name..'TextLeft2']={GetText=function()return scannerLine end}
  end
  return frame
 end
 itemData={
  [117]={class='Consommable'},
  [8077]={name='Conjured Mineral Water',quality=1,price=0,class='Consommable',spell='Drink'},
  [8078]={quality=1,price=0,class='Consumable',spell='Drink'},
  [14010]={quality=0,price=0},[14011]={quality=0,price=0},[14012]={quality=1,price=nil},
  [14013]={quality=1,price=0,class='Consumable',spell='Use'},
  [14014]={quality=1,price=0,equip='INVTYPE_TRINKET'},[14015]={quality=2,price=0},[14016]={quality=0,price=10},
 }
 stocks={
  [1]={id=8077,count=20,quality=1,conjured=true},[2]={id=8078,count=20,quality=1,conjured=true},
  [3]={id=14010,count=2,quality=0},[4]={id=14011,count=1,quality=0},[5]={id=14012,count=1,quality=1},
  [6]={id=14013,count=1,quality=1},[7]={id=14014,count=1,quality=1},
  [8]={id=14015,count=1,quality=2},[9]={id=14010,count=1,quality=0,quest=1},
 }
 local function mark(slot,modifier)
  local parent={GetID=function()return 0 end}
  local button={GetParent=function()return parent end,GetID=function()return slot end}
  alt=modifier=='ctrl'and 0 or 1
  ContainerFrameItemButton_OnModifiedClick(button,'RightButton')
  alt=0
 end
 function IsControlKeyDown()return alt==0 and 1 or 0 end
 local function data(link)return itemData[tonumber(link:match('%d+'))]end
 function GetItemSpell(link)return data(link).spell end
 function GetItemFamily(link)return data(link)and data(link).family or 0 end
 profile.junkMarks={};destroy.cap=0;saleConfig.markedJunk={};uses={}
 local D=B.DestroyItems
 mark(1,'ctrl')
 assert(not B.IsMarkedDestroyJunk(8077),'Ctrl is no longer a second junk toggle')
 assert(not B.IsMarkedVendorJunk(8077),'zero-price water cannot receive a vendor mark')
 mark(9);assert(not B.IsMarkedDestroyJunk(14010),'a quest-flagged stack cannot be marked')
 mark(1);mark(3)
 assert(B.IsMarkedDestroyJunk(8077)and B.IsMarkedDestroyJunk(14010),'explicitly mark the conjured water and non-usable worthless junk')
 for slot=5,8 do mark(slot);assert(not B.IsMarkedDestroyJunk(stocks[slot].id),'unknown price, usable, equipment and rarity gates still apply')end
 for _,flag in ipairs({'locked','lootable','readable'})do
  stocks[4][flag]=1;mark(4);stocks[4][flag]=nil
  assert(not B.IsMarkedDestroyJunk(14011),flag..' stacks are still protected')
 end
 itemData[14011].family=1;mark(4);itemData[14011].family=nil
 assert(not B.IsMarkedDestroyJunk(14011),'special bag-family items are still protected')
 saleConfig.exclude='14011';mark(4);saleConfig.exclude=''
 assert(not B.IsMarkedDestroyJunk(14011),'the keep list also protects zero-price items')
 mark(3)
 assert(not B.IsMarkedDestroyJunk(14010),'Alt-right-click also removes a destroy-only mark')
 mark(3)
 local reviewed,total=D.ReviewStacks(destroy,0)
 assert(#reviewed==2 and reviewed[1].id==8077 and reviewed[2].id==14010 and total==0,
  'only explicitly marked non-sellable stacks enter review at a zero-silver cap')
 assert(not D.AutomaticCategory(D.AutomaticRules(),0,4,14011,0),'unmarked zero-price junk stays protected')
 for _,enabled in ipairs({true,false})do
  saleConfig.enabled=enabled
  MerchantFrame:Show();Q.repairFrame:OnEvent('MERCHANT_SHOW');tick()
  assert(#uses==0 and not Q.IsMerchantBusy(),'zero-price marks neither sell nor start waiting at the merchant')
  MerchantFrame:Hide();Q.repairFrame:OnEvent('MERCHANT_CLOSED');tick()
 end
 itemData[14010].price=10
 stocks[10]={id=14016,count=1,quality=0};mark(10)
 saleConfig.enabled=true
 MerchantFrame:Show();Q.repairFrame:OnEvent('MERCHANT_SHOW');tick()
 assert(#uses==1 and uses[1]==10,'sellable marks still sell while destroy-only marks stay protected after a value change')
 stocks[10]=nil;tick()
 MerchantFrame:Hide();Q.repairFrame:OnEvent('MERCHANT_CLOSED');tick()
 itemData[14010].price=0
 local owner=CreateFrame()
 D.Open(owner)
 local dialog=StormUIDestroyItems
 assert(dialog.confirm:GetText()=='Destroy (2)')
 local row=dialog.rows[1]
 row:OnMouseDown('RightButton');stocks[1].count=19;row:OnClick('RightButton')
 assert(stocks[1],'review rejects a stale stack count')
 row:OnMouseDown('RightButton');row:OnClick('RightButton')
 assert(not stocks[1]and stocks[2],'reviewed individual destruction removes only the marked water stack')
 dialog.confirm:OnClick()
 assert(not stocks[3]and stocks[4]and stocks[9],'reviewed bulk destruction keeps unmarked and quest-flagged copies')
 itemData[7974]={name='Zesty Clam Meat',quality=1,price=50}
 itemData[12206]={name='Tender Crab Meat',quality=1,price=112}
 stocks={[1]={id=7974,count=3,quality=1},[2]={id=12206,count=3,quality=1}}
 mark(1);mark(2)
 destroy.cap=111
 D.Open(owner)
 assert(dialog.confirm:GetText()=='Destroy (2)'and select(2,D.ReviewStacks(destroy,111))==486)
 dialog.confirm:OnClick()
 assert(not stocks[1]and not stocks[2],'the two displayed sellable stacks are destroyed')
 stocks={[1]={id=7974,count=3,quality=1},[2]={id=12206,count=3,quality=1}}
 destroy.cap=2
 D.Run()
 assert(not stocks[1]and stocks[2],'the stack limit also protects marked meat during quick destruction')
 CreateFrame,ITEM_CONJURED=oldCreateFrame,oldConjured
 IsControlKeyDown,GetItemSpell,GetItemFamily=oldControl,oldSpell,oldFamily
 GameTooltip.GetOwner=oldTooltipOwner
 C.Font,C.SetBagPanelAppearance,C.RegisterEscapeWindow,C.Set=oldFont,oldPanel,oldEscape,oldSet
end
print('PASS: explicit non-sellable destruction marks, review revalidation and merchant isolation')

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
