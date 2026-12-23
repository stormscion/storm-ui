local Frame={}
local organizer
function Frame:SetScript(event,handler)self[event]=handler end
function Frame:RegisterEvent(event)
 self.events[event]=true
 if event=='BANKFRAME_CLOSED' and not organizer then organizer=self end
end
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
 -- A use spell and a profession bag family are both common on white items.
 -- Only an explicit mark should allow these stacks into the merchant batch.
 local oldSpell,oldFamily=GetItemSpell,GetItemFamily
 local function foodSpell(link)if link=='item:4599' then return 'Food' end end
 local function materialFamily(link)return link=='item:17001'and 32 or 0 end
 GetItemSpell,GetItemFamily=foodSpell,materialFamily
 itemData[4599]={name='Cured Ham Steak',class='Consumable',quality=1,price=100}
 itemData[17001]={name='Reagent',class='Trade Goods',quality=1,price=12}
 itemData[17002]={name='Tool',class='Weapon',quality=1,price=40,equip='INVTYPE_WEAPON'}
 itemData[17003]={name='Quest food',class='Quest',quality=1,price=12}
 itemData[17004]={name='Uncommon',class='Consumable',quality=2,price=12}
 profile.junkMarks={};uses={};saleConfig.smartMaterials=false
 stocks={[1]={id=4599,count=2,quality=1},[2]={id=17001,count=4,quality=1},
  [3]={id=17002,count=1,quality=1},[4]={id=17003,count=1,quality=1},[5]={id=17004,count=1,quality=2}}
 openMerchant();tick();closeMerchant()
 assert(#uses==0,'unmarked food and materials are kept')
 for i=1,5 do rightClickMark(i)end
 assert(B.IsMarkedVendorJunk(4599)and B.IsMarkedVendorJunk(17001),'white food and specialty-bag reagents can be marked')
 for i=3,5 do assert(not profile.junkMarks[stocks[i].id])end
 assert(B.MarkedVendorPrice(0,1,'item:4599',2)==100 and not B.MarkedVendorPrice(0,1,'item:4599',1))
 assert(B.DestroyItems.AutomaticCategory(B.DestroyItems.AutomaticRules(),0,1,4599,1,'item:4599',2)=='junk')
 assert(B.DestroyItems.AutomaticCategory(B.DestroyItems.AutomaticRules(),0,2,17001,1,'item:17001',4)=='junk')
 GetItemSpell,GetItemFamily=oldSpell,oldFamily
 assert(#B.DestroyItems.ReviewStacks(destroy,100)==0,'missing spell or family data cannot turn a sale-only mark into deletion')
 button:OnClick('RightButton');assert(stocks[1]and stocks[2])
 rightClickMark(1);assert(not B.IsMarkedVendorJunk(4599))
 stocks[2].active=1
 openMerchant();tick();closeMerchant()
 assert(#uses==0,'unmarking food and a new quest flag both prevent sale')
 stocks[2].active=nil
 GetItemSpell,GetItemFamily=foodSpell,materialFamily
 rightClickMark(1)
 saleConfig.enabled=false;openMerchant();tick();closeMerchant()
 assert(#uses==0,'auto-sell off protects sale-only marks')
 saleConfig.enabled=true;openMerchant();tick()
 assert(table.concat(uses,',')=='1,2','marked food and reagents reach the merchant')
 stocks[1],stocks[2]=nil,nil;tick();closeMerchant()
 GetItemSpell,GetItemFamily=oldSpell,oldFamily
end
print('PASS: priority sales, white food and reagent sale-only marks, merchant ordering, cache retries and destruction safety')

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
  'Enable','Disable','SetAllPoints','SetWidth','SetWordWrap','EnableMouseWheel'})do reviewFrame[method]=noop end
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
 -- Marks belong to the profile, including items no longer in a bag,
 -- sale-only consumables, and entries awaiting the item cache.
 assert(dialog.manage:GetText()=='My marks (3)')
 profile.junkMarks[4599]='saleOnly'
 profile.junkMarks[29999]=true
 for id=30000,30006 do profile.junkMarks[id]='vendor' end
 D.RefreshMarks()
 dialog.manage:OnClick()
 assert(dialog.managing and dialog.marksPanel:IsShown()and not dialog.review:IsShown())
 assert(#dialog.entries==12 and dialog.markSummary:GetText():find('Page 1 / 2'))
 local function rowFor(id)
  for _,r in ipairs(dialog.markRows)do if r.entry and r.entry.id==id then return r end end
 end
 local unmark=rowFor(4599)
 assert(unmark.kind:GetText()=='Sell only'and unmark.name:GetText()=='Item #4599')
 unmark.remove:OnMouseDown('LeftButton')
 itemData[4599]={name='Cured Ham Steak',quality=1,price=2}
 dialog:OnEvent('GET_ITEM_INFO_RECEIVED',4599);now=now+1;dialog:OnUpdate()
 unmark.remove:OnClick()
 assert(profile.junkMarks[4599]and rowFor(4599).name:GetText()=='Cured Ham Steak','stale removal after resort is ignored')
 unmark=rowFor(4599)
 unmark.remove:OnMouseDown('LeftButton');unmark.remove:OnClick()
 assert(not profile.junkMarks[4599]and #dialog.entries==11)
 dialog.marksPanel:OnMouseWheel(-1)
 assert(dialog.page==2 and rowFor(30006))
 dialog.clear:OnClick()
 assert(dialog.clearing and profile.junkMarks[30006])
 dialog.manage:OnClick()
 assert(not dialog.clearing and dialog.review:IsShown()and not dialog.marksPanel:IsShown())
 dialog.manage:OnClick()
 dialog.clear:OnClick();dialog.clear:OnClick()
 assert(not next(profile.junkMarks)and #dialog.entries==0 and not dialog.markRows[1]:IsShown())
 assert(stocks[1] and stocks[3]and #uses==1 and destroy.cap==0,'removing marks never sells or destroys inventory')
 mark(1);mark(3)
 assert(#dialog.entries==2 and rowFor(8077).kind:GetText()=='Destroy only')
 dialog.manage:OnClick()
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
 MerchantFrame:Show();D.Open(owner)
 assert(dialog.managing and not dialog.review:IsShown()and rowFor(12206),'merchant opens the saved list even above the cap')
 local before=#uses
 local remove=rowFor(12206).remove
 remove:OnMouseDown('LeftButton');remove:OnClick()
 assert(not B.IsMarkedVendorJunk(12206)and stocks[2]and #uses==before)
 D.Close(owner);MerchantFrame:Hide()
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
 E.GearRack={}
 function E.GearRack.BagSetName(link)return sets[tonumber(link:match('item:(%d+)'))]end
 function E.GearRack.BagItemStatus(bag,slot,link)
  assert(link==GetContainerItemLink(bag,slot))
  if not next(sets)then return end
  if E.GearRack.BagSetName(link)then return 'possible'end
  if slot==3 then return 'quest'end
  return 'outside'
 end
 function GetContainerItemLink(_,slot)
  if slot<=3 then return '|cff0070dd|Hitem:'..slot..':0|h[Azure Blade]|h|r'end
  if slot==6 then return 'item:17037'end
 end
 function GetContainerItemInfo(_,slot)if slot==4 then return 'loading'end end
 function GetContainerItemQuestInfo(_,slot)return nil,slot==3 and 12 end
 function GetItemInfo(link)
  if link=='item:17037'then return 'Hornbeam Seed',link,1,1,1,'Reagent','Other',20,''end
  if type(link)=='string'then return 'Azure Blade',link,3,40,30,'Weapon','Sword',1,'INVTYPE_WEAPON'end
 end
 B.IsMarkedDestroyJunk=function(id)return id==2 end
 B.IsMarkedVendorJunk=function(id)return id==1 end
 local originalClass=UnitClass
 UnitClass=function()return 'Druid','DRUID'end
 dofile('epoch-mods-reagent-catalogue.lua')
 UnitClass=originalClass
 assert(Q.StorageFilter('#consumables')(0,6)and Q.StorageFilter('#bank #consumables')(-1,6))
 assert(not Q.StorageFilter('#mats')(0,6))
 assert(Q.StorageFilter('blade #bank azUre #set #blue')(-1,1))
 assert(not Q.StorageFilter('#bags')(5,1)and not Q.StorageFilter('#bank')(0,1))
 assert(Q.StorageFilter('#bags #spare #rare 2')(0,2)and not Q.StorageFilter('#spare')(0,1))
 assert(not Q.StorageFilter('#spare')(0,3),'protected quest gear cannot be spare')
 assert(Q.StorageFilter('#quest')(0,3)and not Q.StorageFilter('#gear')(0,3))
 assert(Q.StorageFilter('#marked')(0,1)and Q.StorageFilter('#marked')(0,2)and not Q.StorageFilter('#marked')(0,3))
 assert(not Q.StorageFilter('#free')(0,4)and Q.StorageFilter('#free')(0,5))
 sets={}
 assert(not Q.StorageFilter('#spare')(0,2))
 local function nativeClick(self,mouse)
  assert(mouse=='RightButton'and self.mouse)
  self.clicks=(self.clicks or 0)+1
 end
 local function makeButton(id)
  local b=CreateFrame()
  b.id,b.alpha,b.mouse=id,.8,true
  b.OnClick=nativeClick
  function b:SetScript(key,fn)
   assert(key~='OnClick','merchant search replaced a native item handler')
   Frame.SetScript(self,key,fn)
  end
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
 local carried,bank,hits
 B.Unified={UpdateSearchResults=function(a,b,slots)carried,bank,hits=a,b,slots end}
 Q.Active=function(key)return key=='search'end
 Q.searchBox={Show=function()end,GetText=function(self)return self.query end,query='#bank'}
 Q.ApplySettings()
 assert(carried==0 and bank==1 and not ContainerFrame1Item1.mouse and ContainerFrame1Item1.alpha==0)
 assert(hits[-1][2]and not hits[0])
 Q.searchBox.query='#bags'
 Q.driver:OnEvent('BAG_UPDATE');now=now+.08;Q.driver:OnEvent('BAG_UPDATE');now=now+.03;Q.driver:OnUpdate()
 assert(carried==1 and bank==0 and ContainerFrame1Item1.mouse and not BankFrameItem1.mouse)
 assert(hits[0][1]and not hits[-1])
 Q.searchBox.query='';Q.ApplySettings()
 assert(not hits and BankFrameItem1.mouse and BankFrameItem1.alpha==.8 and not Q.driver.events.BAG_UPDATE)
 -- Search can disable the native slot while Ctrl is held at a merchant.
 -- Its assignment button must disappear before the next item can be sold.
 dofile('epoch-mods-unified-bags.lua')
 local U,slot=B.Unified,ContainerFrame1Item1
 profile.unified={enabled=true,categories=true}
 U.Apply();U.open=true;MerchantFrame:Show()
 slot.stormCategoryBag=0;slot:Show()
 function slot:GetParent()return ContainerFrame1 end
 function slot:GetFrameLevel()return 2 end
 function GetMouseFocus()return slot end
 function IsControlKeyDown()return 1 end
 local create,overlay=CreateFrame
 function CreateFrame(kind,_,parent)
  assert(kind=='Button'and parent==slot)
  overlay=create()
  function overlay:GetParent()return parent end
  function overlay:SetAllPoints(button)assert(button==slot)end
  function overlay:SetFrameLevel(level)assert(level>slot:GetFrameLevel())end
  return overlay
 end
 local sales=#uses
 U.driver:OnEvent('MODIFIER_STATE_CHANGED')
 assert(overlay and overlay:IsShown()and slot.OnClick==nativeClick)
 Q.searchBox.query='#bank';Q.ApplySettings()
 assert(not overlay:IsShown()and not slot.mouse and not slot.clicks and #uses==sales)
 function IsControlKeyDown()return 0 end
 Q.searchBox.query='';Q.ApplySettings()
 assert(slot.mouse and slot.OnClick==nativeClick and BankFrameItem1.OnClick==nativeClick)
 slot:OnClick('RightButton');assert(slot.clicks==1 and #uses==sales)
 CreateFrame=create
end
print('PASS: carried and bank filters, set membership, marks and uncached slots')

do
 BankFrame,ContainerFrame1=nil,nil
 local merchantBusy=false
 B.QoL={IsMerchantBusy=function()return merchantBusy end}
 B.AutoSort={Started=function()end,Finished=function()end,CanRun=function()return true end}
 local config={enabled=true,categories=false,bankBagOrder={11,6,6,-1,0,4,12,'5',5.5}}
 profile.unified=config
 local purchased=3
 assert(table.concat(B.UnifiedBagOrder(config,true),',')=='-1,11,6,5,7,8,9,10')
 function GetNumBankSlots()return purchased,true end
 assert(table.concat(B.UnifiedBagOrder(config,true),',')=='-1,6,5,7')
 purchased=0
 assert(table.concat(B.UnifiedBagOrder(config,true),',')=='-1')
 purchased=7
 assert(table.concat(B.UnifiedBagOrder(config),',')=='0,1,2,3,4')
 function ContainerIDToInventoryID(bag)return bag>=5 and 63+bag or 19+bag end
 assert(B.BagInventoryID(11)==74)
 function BankButtonIDToInvSlotID(bag,isBag)
  assert(bag>=5 and bag<=11 and isBag==1)
  return 63+bag
 end
 function ContainerIDToInventoryID(bag)
  assert(bag>=1 and bag<=4,'use the native bank-button mapping when available')
  return 19+bag
 end
 assert(B.BagInventoryID(4)==23 and B.BagInventoryID(5)==68 and B.BagInventoryID(11)==74)

 local sizes,families,items,equipped,cursor,locked
 local moves,removals=0,0
 local uiOpen=true
 local function stack(id,count)return {id=id,count=count or 1}end
 local function reset()
  sizes={[-1]=3,[5]=2,[6]=1,[7]=1,[11]=3}
  families={[6]=32,[7]=64}
  items={[-1]={stack(501,6)},[5]={},[6]={},[7]={},[11]={stack(501,4),stack(502),stack(503)}}
  equipped={[68]='item:601',[69]='item:602',[70]='item:603',[74]='item:607'}
  cursor,locked=nil,nil
  moves,removals=0,0
 end
 bit={band=function(a,b)return a==b and a or 0 end}
 function UnitIsDeadOrGhost()return false end
 function GetCursorInfo()if cursor then return 'item',cursor.id end end
 function GetContainerNumSlots(bag)
  assert(bag==-1 or bag>=5 and bag<=11,'bank jobs read bank containers only')
  return sizes[bag] or 0
 end
 function GetContainerNumFreeSlots(bag)return 0,families[bag] or 0 end
 function GetInventoryItemLink(unit,id)
  assert(unit=='player' and id>=68 and id<=74)
  return equipped[id]
 end
 function GetContainerItemInfo(bag,slot)
  local entry=items[bag][slot]
  if entry then return 'icon',entry.count,locked and bag==11 and slot==1 end
 end
 function GetContainerItemLink(bag,slot)
  local entry=items[bag][slot]
  if entry then return 'item:'..entry.id end
 end
 function GetContainerItemQuestInfo()end
 function GetItemInfo(link)return tostring(link),nil,1,1,1,'Trade Goods',nil,10 end
 function GetItemFamily(link)return (link=='item:501' or link=='item:502') and 32 or 0 end
 function PickupContainerItem(bag,slot)
  assert(bag==-1 or bag>=5 and bag<=11,'bank jobs move items within the bank')
  local entry=items[bag][slot]
  if cursor then
   local family=families[bag]
   assert(not family or GetItemFamily('item:'..cursor.id)==family,'respect destination bag family')
   moves=moves+1
  end
  if cursor and entry and cursor.id==entry.id then
   entry.count=entry.count+cursor.count
   assert(entry.count<=10)
   cursor=nil
  else
   items[bag][slot],cursor=cursor,entry
  end
 end
 B.Unified={BankOpen=function()return uiOpen end,RemoveEmptyBag=function(bag,link,dest,slot)
  assert(not B.IsOrganizing() and bag==11 and link=='item:607' and not cursor)
  assert(not next(items[bag]) and dest==-1 and slot==3 and not items[dest][slot])
  removals=removals+1
 end}
 local function finish()
  for i=1,30 do if organizer:IsShown() then organizer:OnUpdate(.1)end end
  assert(not B.IsOrganizing() and not cursor)
 end
 reset()
 assert(not B.EmptyBag(11,true),'require a native bank session')
 organizer:OnEvent('BANKFRAME_OPENED')
 uiOpen=false;assert(not B.EmptyBag(11,true));uiOpen=true
 config.enabled=false;assert(not B.EmptyBag(11,true));config.enabled=true
 merchantBusy=true;assert(not B.EmptyBag(11,true));merchantBusy=false
 cursor=stack(504);assert(not B.EmptyBag(11,true));cursor=nil
 assert(not B.EmptyBag(-1) and not B.EmptyBag(0) and not B.EmptyBag(9) and not B.EmptyBag(11.5) and not B.EmptyBag(12))
 assert(B.EmptyBag(11,true));local running,bank=B.IsOrganizing();assert(running and bank)
 finish()
 assert(moves==3 and removals==1 and items[-1][1].count==10 and items[-1][2].id==503)
 assert(items[6][1].id==502 and not next(items[7]) and not next(items[5]))

 reset();sizes[-1],sizes[5]=2,0
 assert(B.EmptyBag(11,true));finish()
 assert(moves==0 and removals==0 and messages[#messages]:find('Make room in the bank',1,true))
 assert(B.EmptyBag(11));finish()
 assert(moves==3 and not next(items[11]) and removals==0)

 reset();assert(B.EmptyBag(11,true));organizer:OnUpdate(.1)
 assert(moves==1)
 organizer:OnEvent('BANKFRAME_CLOSED');finish()
 assert(moves==1 and removals==0 and not B.EmptyBag(11,true))
 organizer:OnEvent('BANKFRAME_OPENED')
 reset();assert(B.EmptyBag(11,true));uiOpen=false;finish();uiOpen=true
 assert(moves==0 and removals==0)
 reset();locked=true;assert(B.EmptyBag(11,true));equipped[74]='item:608';locked=false;finish()
 assert(moves==0 and removals==0,'reject a replacement while waiting for the initial inventory snapshot')

 sizes,families={[-1]=1,[5]=1,[6]=1},{}
 local function sortBank(manual,unified,expected)
  items={[-1]={stack(501)},[5]={stack(502)},[6]={stack(503)}}
  config.enabled=unified
  assert(B.Organize(true,not manual));finish()
  assert(items[-1][1].id==501 and items[6][1].id==expected)
 end
 sortBank(true,true,502)
 sortBank(false,true,503)
 sortBank(true,false,503)
end
print('PASS: bank-only bag emptying, safe removal, bank closure and manual unified order')
