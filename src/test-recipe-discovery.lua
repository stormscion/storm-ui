-- Run from src with run-lua51.py.
local frames,Frame={},{}
Frame.__index=Frame
local function noop()end
for _,method in ipairs({
 'SetPoint','SetClampedToScreen','EnableMouse','EnableMouseWheel','SetAllPoints','SetTexture',
 'SetOrientation','SetValueStep','SetBackdrop','SetBackdropColor','SetNormalTexture','SetPushedTexture',
 'SetDisabledTexture','SetHighlightTexture','SetJustifyH','SetJustifyV','SetWordWrap','SetAutoFocus',
 'SetMaxLetters','SetFontObject','SetTextInsets','SetHitRectInsets','ClearFocus','LockHighlight',
 'UnlockHighlight','SetFrameLevel','Enable','Disable','SetTextColor',
})do Frame[method]=noop end
function Frame:SetPoint(...)self.point={...}end
function Frame:SetSize(w,h)self.width,self.height=w,h end
function Frame:SetWidth(w)self.width=w end
function Frame:SetHeight(h)self.height=h end
function Frame:GetHeight()return self.height end
function Frame:GetFrameLevel()return 1 end
function Frame:GetName()return self.name end
function Frame:GetParent()return self.parent end
function Frame:GetStringWidth()return #self.text*5 end
function Frame:GetText()return self.text end
function Frame:SetText(text)self.text=text;if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self)end end
Frame.SetVertexColor=noop
function Frame:IsShown()return self.shown end
function Frame:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function Frame:Show()
 if self.shown then return end
 self.shown=true
 if self.scripts.OnShow then self.scripts.OnShow(self)end
end
function Frame:Hide()
 if not self.shown then return end
 self.shown=false
 if self.scripts.OnHide then self.scripts.OnHide(self)end
end
function Frame:SetScript(event,callback)self.scripts[event]=callback end
function Frame:HookScript(event,callback)
 local previous=self.scripts[event]
 self.scripts[event]=function(...)
  if previous then previous(...)end
  callback(...)
 end
end
function Frame:RegisterEvent(event)self.events[event]=true end
function Frame:UnregisterEvent(event)self.events[event]=nil end
function Frame:SetMinMaxValues(lo,hi)self.lo,self.hi=lo,hi end
function Frame:SetValue(value)
 self.value=math.max(self.lo or 0,math.min(self.hi or 0,value))
 if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,self.value)end
end
function Frame:GetValue()return self.value or 0 end
function Frame:GetChecked()return self.checked end
function Frame:SetThumbTexture()self.thumb=CreateFrame('Texture',nil,self)end
function Frame:GetThumbTexture()return self.thumb end
function Frame:CreateTexture()return CreateFrame('Texture',nil,self)end
function Frame:CreateFontString()return CreateFrame('FontString',nil,self)end
function Frame:SetOwner(owner)self.owner=owner end
function Frame:GetOwner()return self.owner end
function Frame:ClearLines()
 self.lines={}
 if self.scripts.OnTooltipCleared then self.scripts.OnTooltipCleared(self)end
end
function Frame:AddLine(line)self.lines[#self.lines+1]=line end
function Frame:NumLines()return #self.lines end
function Frame:GetItem()return nil,self.link end
function CreateFrame(kind,name,parent,template)
 local frame=setmetatable({kind=kind,name=name,parent=parent,shown=true,scripts={},events={},lines={}},Frame)
 frame.template=template
 frames[#frames+1]=frame
 if name then _G[name]=frame end
 return frame
end
function hooksecurefunc(target,method,callback)
 if type(target)=='string'then target,method,callback=_G,target,method end
 local original=assert(target[method])
 target[method]=function(...)original(...);callback(...)end
end

local function send(event,...)
 for _,frame in ipairs(frames)do
  if frame.events[event]then frame.scripts.OnEvent(frame,event,...)end
 end
end
local function tick()
 for _,frame in ipairs(frames)do
  if frame:IsVisible()and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame)end
 end
end
local function fire(event,...)send(event,...);tick()end
local function visibleControl(kind,text)
 for _,frame in ipairs(frames)do
  if frame.kind==kind and frame:IsVisible()and (not text or frame.text==text)then return frame end
 end
end
local function control(kind,text)return assert(visibleControl(kind,text),'Missing '..kind..' '..(text or ''))end
local function click(frame)frame.scripts.OnClick(frame)end

local names={[401]='Learned Plans',[402]='Owned Plans',[403]='Missing Plans',[404]='Advanced Plans',
 [405]='Cloth Pattern',[406]='Unknown Rank Plans',[407]='Unmapped Plans',[408]='Uncached Pattern',
 [409]='Out of Stock Plans',[410]='Ordinary Sword',[411]='Ambiguous Plans',[412]='Water',[413]='Spring Water',
 [500]='Crafted Output',[7288]='Reference Recipe'}
local stock={401,402,403,404,405,406,407,408,409,410,411,500}
local uncached,unlinked={[408]=true},{}
local known={[101]=true}
local owned={[402]=1}
local bagSlot=402
local realm,player='Epoch','Alice'
local bankAccessible,bankReads=false,0
local containers={[-1]={},[5]={},[1]={}}
local skills={{'Professions',1,1},{'Blacksmithing',nil,nil,100}}
local function link(id)return id and ('|Hitem:%d:0|h[%s]|h'):format(id,names[id])end
local function itemID(value)return type(value)=='number'and value or tonumber(value:match('item:(%d+)'))end
local ordinaryClasses={[410]='Weapon',[412]='Consumable',[413]='Consumable',[500]='Trade Goods'}
function GetItemInfo(value)
 local id=itemID(value)
 if names[id]and not uncached[id]then
  return names[id],link(id),nil,nil,nil,ordinaryClasses[id]or 'Recette'
 end
end
function GetItemCount(id,includeBank)assert(includeBank);return owned[id]or 0 end
function GetMerchantNumItems()return #stock end
local reads=0
function GetMerchantItemLink(index)
 reads=reads+1
 local id=stock[index]
 if not unlinked[id]then return link(id)end
end
function GetMerchantItemInfo(index)
 local id=stock[index]
 return id and names[id],nil,25,1,id==409 and 0 or -1
end
local function containerSlot(bag,slot)
 if bag==0 and slot==1 and bagSlot then return {id=bagSlot,count=1}end
 return containers[bag]and containers[bag][slot]
end
function GetRealmName()return realm end
function UnitName(unit)assert(unit=='player');return player end
function GetContainerNumSlots(bag)
 if bag<0 or bag>4 then
  bankReads=bankReads+1
  if not bankAccessible then return 0 end
 end
 return (bag==0 or containers[bag])and 4 or 0
end
function GetContainerItemInfo(bag,slot)
 local item=containerSlot(bag,slot)
 if item then return 'texture',item.count,item.locked end
end
function GetContainerItemLink(bag,slot)
 local item=containerSlot(bag,slot)
 return item and not item.pending and link(item.id)or nil
end
function GetAuctionItemLink(kind,index)
 assert(kind=='list'or kind=='bidder'or kind=='owner')
 return link(stock[index])
end
function GetNumSkillLines()return #skills end
function GetSkillLineInfo(index)return unpack(skills[index],1,4)end
function GetSpellInfo(id)
 if id==2018 then return 'Blacksmithing' end
 if id==3908 then return 'Tailoring' end
 if id and id>=101 and id<=111 then return 'Recipe spell '..id end
end
function IsSpellKnown(id)return known[id]or false end
function InCombatLockdown()return false end
ITEM_CLASS_RECIPE='Recette'
ITEM_SPELL_KNOWN='Already known'
UIParent=CreateFrame('Frame')
MerchantFrame=CreateFrame('Frame',nil,UIParent);MerchantFrame:Hide()
MerchantFrameCloseButton=CreateFrame('Button',nil,MerchantFrame)
MerchantFrame.selectedTab=1
function MerchantFrame_Update()end
GameTooltip=CreateFrame('GameTooltip','GameTooltip')
local alt=false
function IsAltKeyDown()return alt end
local nativeKnows
function Frame:SetHyperlink(item)
 self:ClearLines();self.link=item
 if not item then return end
 self:AddLine(names[itemID(item)])
 if nativeKnows then
  self:AddLine(ITEM_SPELL_KNOWN)
  local line=CreateFrame('FontString',self.name..'TextLeft2',self);line:SetText(ITEM_SPELL_KNOWN)
 end
 if self.scripts.OnTooltipSetItem then self.scripts.OnTooltipSetItem(self)end
end
function Frame:SetBagItem(bag,slot)self:SetHyperlink(GetContainerItemLink(bag,slot))end
function Frame:SetMerchantItem(index)self:SetHyperlink(GetMerchantItemLink(index))end
function Frame:SetAuctionItem(kind,index)self:SetHyperlink(GetAuctionItemLink(kind,index))end
function Frame:SetAuctionSellItem()self:SetHyperlink(link(403))end
function BankButtonIDToInvSlotID(index)return 39+index end
function Frame:SetInventoryItem(_,slot)self:SetHyperlink(GetContainerItemLink(-1,slot-39))end

local function plan(spell,skill,rank,item)
 return {spell,skill,rank,500,5,0,item,0,0}
end
local recipes={
 [164]={plan(101,164,50,401),plan(102,164,50,402),plan(103,164,100,403),plan(104,164,140,404),
  plan(106,164,0,406),plan(109,164,50,409),plan(110,164,50,411)},
 [197]={plan(105,197,75,405),plan(111,197,75,411)},
}
local settings={professionPricing=false,inventoryHistory=false}
local loadable,loads,now=false,0,1
function GetTime()return now end
function time()return now end
function date(format,seen)
 assert(format=='%Y-%m-%d %H:%M')
 return ('T%d'):format(seen)
end
function LoadAddOn(name)
 assert(name=='StormUIProfessionData');loads=loads+1
 if loadable then EpochModsStormscion.ProfessionRecipes=recipes;return true end
 return nil,'DISABLED'
end
EpochModsStormscion={
 Interface={Professions={states={trainers={}},ApplySettings=noop}},
 Settings=function()return settings end,ModuleEnabled=function()return true end,
 CPA={SetPanelAppearance=noop,RegisterEscapeWindow=noop},
}
EpochModsStormscionDB={}
assert(loadfile('epoch-mods-client.lua'))(nil,EpochModsStormscion)
dofile('epoch-mods-ui-search.lua')
dofile('epoch-mods-toolbar.lua')
dofile('epoch-mods-profession-browser.lua')
local B=EpochModsStormscion.Interface.Professions.Browser

local function merchantStatus(index,expected)
 GameTooltip:SetMerchantItem(index)
 local line=GameTooltip.lines[#GameTooltip.lines]
 assert(line and line:find(expected,1,true),tostring(line)..' did not contain '..expected)
end
local function merchantRow(label,mark)
 for _,frame in ipairs(frames)do
  if frame.entry and frame:IsVisible()and frame.entry.label==label then
   assert(mark and frame.right.text==mark,'Unexpected mark for '..label)
   return frame
  end
 end
 assert(not mark,'Missing row for '..label)
end

GameTooltip:SetMerchantItem(3)
assert(#GameTooltip.lines==1 and loads==0)
alt=true;fire('MODIFIER_STATE_CHANGED','LALT')
assert(#GameTooltip.lines==2)
alt=false;fire('MODIFIER_STATE_CHANGED','LALT')
assert(#GameTooltip.lines==1)
alt=true
merchantStatus(3,'[?] Status unknown')
merchantStatus(3,'[?] Status unknown')
assert(loads==1,'Optional pack failure is throttled')
now=now+16
loadable=true
fire('PLAYER_ENTERING_WORLD')
merchantStatus(3,'[?] Status unknown')
assert(bankReads==0,'Login should never scan a closed bank')
bankAccessible=true;fire('BANKFRAME_OPENED')
bankAccessible=false;fire('BANKFRAME_CLOSED')
merchantStatus(3,'[M] Missing · Blacksmithing (100)')
merchantStatus(1,'[L] Learned')
merchantStatus(2,'[O] Already owned')
merchantStatus(4,'[S] Insufficient skill')
merchantStatus(6,'[?] Status unknown')
merchantStatus(7,'[?] Status unknown')
merchantStatus(11,'[?] Status unknown')
local spellKnown=IsSpellKnown;IsSpellKnown=nil
merchantStatus(3,'[?] Status unknown')
IsSpellKnown=spellKnown
nativeKnows=true
merchantStatus(3,'[L] Learned')
nativeKnows=false
fire('SPELLS_CHANGED')
bagSlot=403
GameTooltip:SetBagItem(0,1)
assert(#GameTooltip.lines==2 and GameTooltip.lines[2]:find('[O] Already owned',1,true))
GameTooltip:SetBagItem(0,1)
assert(#GameTooltip.lines==2,'Repeated tooltip population should not duplicate the status')
bagSlot=401;GameTooltip:SetBagItem(0,1)
assert(GameTooltip.lines[2]:find('[L] Learned',1,true))
bagSlot=407;GameTooltip:SetBagItem(0,1)
assert(GameTooltip.lines[2]=='[?] Status unknown')
bagSlot=500;GameTooltip:SetBagItem(0,1)
assert(#GameTooltip.lines==1,'Crafted output is not a plan')
GameTooltip:SetHyperlink(link(403))
assert(#GameTooltip.lines==1,'Discovery is scoped to bag and merchant tooltips')

local recipeStock=stock
stock={412,413};reads=0
MerchantFrame:Show();send('MERCHANT_SHOW');send('MERCHANT_UPDATE');tick()
assert(reads==2,'Merchant show and update should coalesce into one inventory scan')
assert(not visibleControl('Button','Vendor recipes'),'A vendor selling two waters should have no recipe button')
fire('GET_ITEM_INFO_RECEIVED',408,true)
assert(reads==2,'Fully classified stock should ignore item cache events')

stock=recipeStock;fire('MERCHANT_UPDATE')
local open=control('Button','Vendor recipes')
assert(open:GetParent()==MerchantFrame and open.point[1]=='TOPRIGHT'and open.point[2]==MerchantFrameCloseButton
 and open.point[3]=='BOTTOMRIGHT'and open.point[4]<=-122 and open.point[5]==-5,'Recipes must sit inside the merchant header beside Review junk')
reads=0;click(open)
assert(reads==0,'Opening the pane should reuse the stock scan that revealed the button')
merchantRow('Learned Plans','[L]');merchantRow('Owned Plans','[O]')
merchantRow('Missing Plans','[M]');merchantRow('Advanced Plans','[S]')
merchantRow('Cloth Pattern','[?]');merchantRow('Uncached Pattern')
merchantRow('Unmapped Plans','[?]');merchantRow('Out of Stock Plans (sold out)','[M]')
merchantRow('Ordinary Sword');merchantRow('Crafted Output')
local row=merchantRow('Missing Plans','[M]');row.scripts.OnEnter(row)
assert(#GameTooltip.lines==2 and GameTooltip.lines[2]:find('[M] Missing',1,true))
row.scripts.OnLeave(row)

local filter=control('CheckButton');filter.checked=true;click(filter);reads=0
merchantRow('Cloth Pattern');merchantRow('Unmapped Plans');merchantRow('Missing Plans','[M]')
skills[2]=nil;fire('SKILL_LINES_CHANGED');merchantRow('Missing Plans')
filter.checked=false;click(filter);merchantRow('Missing Plans','[?]')
skills[2]={'Blacksmithing',nil,nil,140};fire('SKILL_LINES_CHANGED');merchantRow('Advanced Plans','[M]')
owned[403]=1;fire('BAG_UPDATE',0);merchantRow('Missing Plans','[O]')
known[103]=true;fire('SPELLS_CHANGED');merchantRow('Missing Plans','[L]')
assert(reads==0,'Status changes should reuse the merchant stock snapshot')
uncached[408]=nil;fire('GET_ITEM_INFO_RECEIVED',408,true);merchantRow('Uncached Pattern','[?]')

local search=control('EditBox');reads=0;search:SetText('tailoring')
assert(search.template=='InputBoxTemplate'and search.searchIcon and search.clearButton:IsShown())
merchantRow('Cloth Pattern','[?]');merchantRow('Learned Plans')
search:SetText('')
assert(reads==0,'Filtering should reuse the visible stock snapshot')
nativeKnows=true;merchantStatus(4,'[L] Learned');fire('UPDATE_FOR_TEST')
merchantRow('Advanced Plans','[L]')
nativeKnows=false
stock={406};fire('MERCHANT_UPDATE');merchantRow('Unknown Rank Plans','[?]');merchantRow('Missing Plans')
stock={412,413};fire('MERCHANT_UPDATE')
assert(not open:IsShown()and not visibleControl('EditBox'),'Losing the last recipe should hide the button and close the pane')

uncached[413]=true;fire('MERCHANT_UPDATE')
uncached[413]=nil;fire('GET_ITEM_INFO_RECEIVED',413,true)
assert(not open:IsShown(),'A late non-recipe should leave the button hidden')

stock={408,413};uncached[408]=true;fire('MERCHANT_UPDATE')
reads=0
fire('GET_ITEM_INFO_RECEIVED',413,true);fire('GET_ITEM_INFO_RECEIVED',408,false)
assert(reads==0 and not open:IsShown(),'Unknown stock should stay hidden and ignore unrelated or failed item lookups')
uncached[408]=nil;fire('GET_ITEM_INFO_RECEIVED',408,true)
assert(reads==2 and open:IsShown()and not visibleControl('EditBox'),'A newly identified recipe should reveal the button without opening the pane')
click(open);merchantRow('Uncached Pattern','[?]')

stock={407};unlinked[407]=true;send('MERCHANT_SHOW')
assert(not open:IsShown()and not visibleControl('EditBox'),'A new merchant should clear the preceding merchant controls immediately')
tick();assert(not open:IsShown())
unlinked[407]=nil;fire('GET_ITEM_INFO_RECEIVED',407,true)
assert(open:IsShown(),'A late merchant link should reveal a recipe without needing MERCHANT_UPDATE')
click(open);merchantRow('Unmapped Plans','[?]');merchantRow('Uncached Pattern')

stock={408};uncached[408]=true;fire('MERCHANT_UPDATE')
reads=0
uncached[408]=nil;send('GET_ITEM_INFO_RECEIVED',408,true);fire('MERCHANT_CLOSED')
fire('MERCHANT_UPDATE');fire('GET_ITEM_INFO_RECEIVED',408,true)
assert(reads==0 and not open:IsShown(),'Closing the merchant should cancel queued scans and stop listening for stock changes')
MerchantFrame:Hide()
stock={406};MerchantFrame:Show();tick()
assert(not open:IsShown(),'A frame show without MERCHANT_SHOW must not restore old stock')
fire('MERCHANT_SHOW');click(open)
send('MERCHANT_UPDATE')
MerchantFrame.selectedTab=2;MerchantFrame_Update();tick()
assert(not open:IsShown()and not visibleControl('EditBox'),'Buyback must cancel pending recipe scans and close the catalogue')
MerchantFrame.selectedTab=1;MerchantFrame_Update();tick()
assert(open:IsShown()and not visibleControl('EditBox'),'Return to merchant stock without reopening the catalogue')
uncached[406]=true;fire('MERCHANT_UPDATE')
assert(not open:IsShown(),'A catalogue ID alone must not reveal the button while live stock is unknown')
ordinaryClasses[406]='Consumable';uncached[406]=nil;fire('GET_ITEM_INFO_RECEIVED',406,true)
assert(not open:IsShown(),'An unrelated live item must override a stale recipe ID')
ordinaryClasses[406]=nil;fire('MERCHANT_UPDATE');click(open)
merchantRow('Unknown Rank Plans','[?]')
settings.professionRecipes=false;B.Apply()
assert(not visibleControl('EditBox'),'Disabling recipe discovery should close the pane')
GameTooltip:SetMerchantItem(1);assert(#GameTooltip.lines==1)
assert(not open:IsShown())
MerchantFrame:Hide()

local function tooltipHas(expected)
 for _,line in ipairs(GameTooltip.lines)do
  if line:find(expected,1,true)then return true end
 end
end

stock={403,404,401,410,407}
known[103]=nil;owned[403]=nil
bagSlot=410;containers[1][1]={id=410,count=3}
settings.professionRecipes=true;settings.inventoryHistory=true;B.Apply();fire('SPELLS_CHANGED')
local records=EpochModsStormscionDB.inventoryHistory.Epoch
local alice=records.Alice
assert(alice.bags.items[410]==4 and alice.bags.seen==now and not alice.bank)
GameTooltip:SetAuctionItem('list',4)
assert(tooltipHas('Alice · Bags 4 · Bank unknown')and not tooltipHas('(T17)'))
alt=false;fire('MODIFIER_STATE_CHANGED','RALT')
assert(#GameTooltip.lines==1)
alt=true;fire('MODIFIER_STATE_CHANGED','RALT')
assert(tooltipHas('Alice · Bags 4 · Bank unknown'))
assert(not tooltipHas('Status unknown'),'Ordinary auction items should only show inventory')

now=now+1
containers[-1]={{id=410,count=4},{id=403,count=1}}
containers[5]={{id=410,count=2},{id=404,count=1}}
bankAccessible=true;fire('BANKFRAME_OPENED')
assert(alice.bank.items[410]==6 and alice.bank.seen==18)
GameTooltip:SetAuctionItem('list',1)
assert(tooltipHas('[O] Already owned')and tooltipHas('Alice · Bags 0 · Bank 1'))
GameTooltip:SetAuctionItem('bidder',3);assert(tooltipHas('[L] Learned'))
GameTooltip:SetAuctionItem('owner',5);assert(tooltipHas('[?] Status unknown'))
GameTooltip:SetAuctionSellItem();assert(tooltipHas('[O] Already owned'))

local bankButton=CreateFrame('Button','BankFrameItem2',UIParent)
GameTooltip:SetOwner(bankButton);GameTooltip:SetInventoryItem('player',BankButtonIDToInvSlotID(2))
assert(tooltipHas('[O] Already owned')and tooltipHas('Bank 1'))
GameTooltip:SetOwner(UIParent);GameTooltip:SetInventoryItem('player',BankButtonIDToInvSlotID(2))
assert(#GameTooltip.lines==1,'An equipment tooltip must not be treated as a bank tooltip')
GameTooltip:SetBagItem(5,2)
assert(tooltipHas('[O] Already owned')and tooltipHas('Bank 1'))
GameTooltip:SetBagItem(5,2);assert(#GameTooltip.lines==4,'Status and history each appear once')

local market=CreateFrame('Frame',nil,UIParent)
local lot=CreateFrame('Button',nil,market);lot.lot={link=link(403)}
EpochModsStormscion.AuctionHouse={market=market}
GameTooltip:SetOwner(lot);GameTooltip:SetHyperlink(lot.lot.link)
assert(tooltipHas('[O] Already owned')and tooltipHas('Bank 1'))
GameTooltip:SetOwner(UIParent);GameTooltip:SetHyperlink(lot.lot.link)
assert(#GameTooltip.lines==1,'Ordinary hyperlinks remain outside recipe discovery')

now=now+1
local before=bankReads
local lastBank=alice.bank
containers[-1][1]=nil
containers[5][1].pending=true
send('BAG_UPDATE',5);send('PLAYERBANKSLOTS_CHANGED',1);tick()
assert(bankReads-before==2,'Bank events in a frame should coalesce into one scan')
assert(alice.bank==lastBank,'An unresolved stack must preserve the preceding snapshot')
GameTooltip:SetAuctionItem('list',1)
assert(tooltipHas('[?] Status unknown')and tooltipHas('Bank 1'))
containers[5][1]=nil
fire('GET_ITEM_INFO_RECEIVED',410,true)
assert(alice.bank.items[410]==nil and alice.bank.seen==19)
GameTooltip:SetAuctionItem('list',4)
assert(tooltipHas('Alice · Bags 4 · Bank 0'))

-- A bank that closes before a queued update keeps its last completed observation.
lastBank=alice.bank;before=bankReads
send('PLAYERBANKBAGSLOTS_CHANGED');bankAccessible=false;fire('BANKFRAME_CLOSED')
fire('BAG_UPDATE',-1);tick()
assert(bankReads==before and alice.bank==lastBank)
settings.inventoryHistory=false;B.Apply()
local lastBags=alice.bags
now=now+1;bagSlot=402;fire('BAG_UPDATE',0)
GameTooltip:SetAuctionItem('list',4)
assert(#GameTooltip.lines==1 and alice.bags==lastBags,'Disabling history stops recording and hides old observations')

-- Reload the module around the same account-level SavedVariables.
settings.inventoryHistory=true
frames={};GameTooltip=CreateFrame('GameTooltip','GameTooltip')
EpochModsStormscion.Interface.Professions.ApplySettings=noop
dofile('epoch-mods-profession-browser.lua')
fire('PLAYER_ENTERING_WORLD')
GameTooltip:SetAuctionItem('list',1)
assert(tooltipHas('[?] Status unknown')and tooltipHas('Bank 1'),'Old bank data is dated evidence only')
assert(bankReads==before,'Reload never attempts to populate the closed bank')

player='Bob';now=now+1;bagSlot=410;containers[1][1]=nil
fire('PLAYER_ENTERING_WORLD')
GameTooltip:SetAuctionItem('list',4)
assert(tooltipHas('Bob · Bags 1 · Bank unknown'))
assert(tooltipHas('Alice · Bags 3 · Bank 0'))

realm='Other Epoch';player='Alice';bagSlot=nil;now=now+1
fire('PLAYER_ENTERING_WORLD')
GameTooltip:SetAuctionItem('list',4)
assert(tooltipHas('Alice · Bags 0 · Bank unknown')and #GameTooltip.lines==3)
assert(records.Alice~=EpochModsStormscionDB.inventoryHistory[realm].Alice,'Same names on different realms are independent')

player='Carol';now=now+1;containers[1]=nil
function ContainerIDToInventoryID(bag)return 19+bag end
function GetInventoryItemTexture(_,slot)return slot==20 and 'equipped bag'or nil end
fire('PLAYER_ENTERING_WORLD')
GameTooltip:SetAuctionItem('list',4)
assert(tooltipHas('Carol · Bags unknown · Bank unknown'),'An equipped bag reporting zero slots is unavailable')
containers[1]={{id=410,count=2,locked=true}}
fire('BAG_UPDATE',1)
assert(not EpochModsStormscionDB.inventoryHistory[realm].Carol)
containers[1][1].locked=nil;fire('ITEM_LOCK_CHANGED',1,1)
GameTooltip:SetAuctionItem('list',4)
assert(tooltipHas('Carol · Bags 2 · Bank unknown'))

realm=nil;fire('PLAYER_ENTERING_WORLD')
GameTooltip:SetAuctionItem('list',4)
assert(#GameTooltip.lines==1 and not EpochModsStormscionDB.inventoryHistory[''])


-- Run the same inventory code with namespaced containers and no item link yet.
realm='Modern';player='Dana';frames={};GameTooltip=CreateFrame('GameTooltip','GameTooltip')
GetContainerItemInfo,GetContainerItemLink,GetContainerNumSlots=nil,nil,nil
ContainerIDToInventoryID=nil
C_Container={GetContainerNumSlots=function(bag)return bag==0 and 1 or 0 end,
 GetContainerItemInfo=function()return {itemID=410,stackCount=7}end}
assert(loadfile('epoch-mods-client.lua'))(nil,EpochModsStormscion)
EpochModsStormscion.Interface.Professions.ApplySettings=noop
dofile('epoch-mods-profession-browser.lua')
fire('PLAYER_ENTERING_WORLD')
assert(EpochModsStormscionDB.inventoryHistory.Modern.Dana.bags.items[410]==7)

local modern=EpochModsStormscionDB.inventoryHistory.Modern
for i=1,5 do modern['Alt'..i]={bags={items={},seen=1}}end
modern.Zoe={bank={items={[410]=1},seen=2}}
function IsShiftKeyDown()return nil end
GameTooltip:SetAuctionItem('list',4)
assert(tooltipHas('Zoe')and tooltipHas('Alt+Shift for 3 more characters')and not tooltipHas('Alt5'))
function IsShiftKeyDown()return 1 end
GameTooltip:SetAuctionItem('list',4)
assert(tooltipHas('Alt5')and not tooltipHas('Shift-hover'))
print('Recipe discovery, bank and auction tooltips, and inventory history regressions passed')
