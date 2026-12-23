local frames={}
local nop=function()end
local methods={}
function methods:New(kind,parent)
 local widget=setmetatable({kind=kind,parent=parent,events={},scripts={},shown=true},
  {__index=function(_,key) return methods[key] or key:match('^[A-Z]') and nop end})
 frames[#frames+1]=widget
 return widget
end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:Show()
 self.shown=true
 if self:IsVisible() and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function methods:Hide()
 local shown=self:IsVisible()
 self.shown=false
 if shown and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:SetScript(kind,cb) self.scripts[kind]=cb end
function methods:SetText(text) self.text=text end
function methods:GetText() return self.text or '' end
function methods:GetHeight() return 390 end
function methods:Enable() self.enabled=true end
function methods:Disable() self.enabled=false end
function methods:CreateTexture() return self:New('Texture',self) end
function methods:RegisterEvent(event) self.events[event]=true end
function methods:UnregisterAllEvents() self.events={} end
function methods:Click() if self.enabled~=false and self.scripts.OnClick then self.scripts.OnClick(self) end end
function methods:CreateFontString()return self:New('FontString',self)end
function CreateFrame(kind,name,parent,template)
 if template=='InputBoxTemplate'then
  assert(name and name~=''and not _G[name],'each native field needs its own border anchors')
 end
 local frame=methods:New(kind,parent);frame.template=template
 if name then _G[name]=frame end
 if template=='UIDropDownMenuTemplate'then CreateFrame('Button',name..'Button',frame)end
 return frame
end
UIDropDownMenu_SetWidth=nop
UIDropDownMenu_SetText=methods.SetText
UIDropDownMenu_GetText=methods.GetText
function time() return 10000 end
function GetTime() return 5 end
function GameTooltip_Hide()end
function GetItemInfo(id) if id==2589 or id=='item:2589' then return 'Linen Cloth','item:2589' end end
local stock=0
function GetItemCount(_,includeBank) assert(not includeBank);return stock end
local ownerPage
function GetNumAuctionItems() return 1,51 end
function GetOwnerAuctionItems(page) ownerPage=page end
local buyout=1000
function GetAuctionItemInfo()
 return 'Linen Cloth',nil,5,1,true,1,500,0,buyout,0,nil,'Player',0
end
function GetAuctionItemLink() return 'item:2589' end

SlashCmdList={}
StaticPopupDialogs={}
local popup
function StaticPopup_Show(key,_,__,data) popup={key=key,data=data} end
function StaticPopup_Hide() popup=nil end
local cancellations=0
function CancelAuction(index) assert(index==1);cancellations=cancellations+1 end
local U={}
function U.Text(parent,label)
 local widget=CreateFrame('Text',nil,parent)
 widget:SetText(label)
 return widget
end
function U.Button(parent,label,_,cb)
 local button=CreateFrame('Button',nil,parent)
 button:SetText(label)
 button:SetScript('OnClick',cb)
 return button
end
U.Dropdown=U.Button
function U.EditBox(parent) return CreateFrame('EditBox',nil,parent) end
U.Tip,U.Divider=nop,nop
local opened,checked,watchCallback,auctionSearch,activeRefresh,queueReason,immediateResult
local config,mail={shopping={},lists={}},0
local A={
 ListingKey=function(link)return link end,
 Inset=function(parent) return CreateFrame('Frame',nil,parent) end,
 Show=function(term) auctionSearch=term;return true end,
 QueuePriceRefresh=function(items,label,callback)
  if queueReason then return false,queueReason end
  local batch={items=items,label=label}
  function batch.complete(result)
   if activeRefresh==batch then activeRefresh=nil end
   callback(result)
  end
  checked,activeRefresh=batch,batch
  if immediateResult then checked.complete(immediateResult) end
  return true
 end,
 CancelPriceRefresh=function()
  if activeRefresh then
   activeRefresh.complete({completed=0,total=#activeRefresh.items,reason='Price refresh cancelled'})
  end
 end,
 RecipePriceAutoRefresh=function(value)
  if value~=nil then config.autoRefreshRecipePrices=value end
  return config.autoRefreshRecipePrices~=false
 end,
 RefreshRecipePrices=function(callback)
  watchCallback=callback
  return true
 end,
 RequestSellQuote=function(_,__,callback)
  callback({priced=true,complete=true,lowestOffer={buyout=900,count=5}})
  return true
 end,
 CancelSellQuote=nop,
 ShowExact=function(item,minQty,maxCopper,term) opened={item,minQty,maxCopper,term};return true end,
}
function A.SetMode(mode)
 if A.mode==mode then return true end
 if A.extraPanels[A.mode] then A.extraPanels[A.mode]:Hide() end
 A.mode=mode
 if A.extraPanels[mode] then A.extraPanels[mode]:Show() end
 return true
end
local menuSelection=false
EpochModsStormscion={
 AuctionHouse=A,MarketJournal={MailCount=function()return mail end,Find=function()return {} end},
 CPA={schemas={auctions={sections={}}}},
 ResourceConfigUI=U,Settings=function() return config end,
 ResourceChoiceMenu=function(_,choices,_,choose)
  for _,choice in ipairs(choices) do
   if choice.value==menuSelection then choose(choice.value);return end
  end
  error('saved list missing')
 end,
 ModuleEnabled=function()return true end,
}
dofile('epoch-mods-market-prices.lua')
local P=EpochModsStormscion.MarketPrices
local quotes,notify={}
function P.Get(item) return quotes[P.Key(item)] end
function P.Subscribe(_,callback) notify=callback end
function P.Unsubscribe() notify=nil end
function P.Find() return {} end
dofile('epoch-mods-ui-search.lua')
dofile('epoch-mods-market-tools.lua')
A.BuildMarketExtras(CreateFrame('Frame'),CreateFrame('Frame'))
local function visibleWidget(label)
 for _,frame in ipairs(frames) do
  if frame:IsVisible() and frame:GetText()==label then return frame end
 end
end
local function widget(label) return assert(visibleWidget(label),'Missing widget '..label) end
local function field(placeholder)
 for _,frame in ipairs(frames) do
  if frame.placeholder and frame.placeholder:GetText()==placeholder and frame:IsVisible() then return frame end
 end
end
local shoppingPanel=A.extraPanels.shopping
A.extraModes.shopping:Click()
assert(widget('Favorites  ·  Empty'))
assert(shoppingPanel.status:GetText()=='Add an item above by name, ID or link.')
assert(not field('Filter this list') and widget('Refresh prices').enabled==false)
assert(widget('Find stacks').enabled==false and widget('Search by text').enabled==false)
local add=assert(field('Item name, ID or link'))
add:SetText('  Linen Cloth  ');add.scripts.OnEnterPressed(add)
assert(#config.shopping==1 and config.shopping[1]=='Linen Cloth' and widget('Linen Cloth'))
assert(field('Filter this list') and add:GetText()=='')
add:SetText('linen cloth');widget('Add item'):Click()
assert(#config.shopping==1 and shoppingPanel.status:GetText()=='Linen Cloth is already in Favorites.')
assert(A.OpenShoppingItems({{id=2589,quantity=3}},'First Aid'))
assert(A.listName=='First Aid' and config.lists['First Aid'][1]=='Linen Cloth')
assert(config.shoppingTargets['First Aid']['search:linen cloth']==3)
widget('Find stacks'):Click()
assert(opened[1].id==2589 and opened[1].quantity==3 and opened[4]==nil)
widget('Refresh prices'):Click()
assert(checked.label=='First Aid' and checked.items[1].id==2589)
checked.complete({completed=1,total=1})
assert(A.extraPanels.shopping.status:GetText()=='Checked 1 of 1 items.')

assert(A.SetMode('owned'))
local owned=A.extraPanels.owned
local row
for _,frame in ipairs(frames) do
 local entry=rawget(frame,'entry')
 if entry and entry.index==1 and frame:IsVisible() then row=frame end
end
assert(row and row.entry.link=='item:2589')
widget('Check active listings'):Click()
assert(#checked.items==1 and checked.items[1].link=='item:2589')
widget('Next'):Click()
assert(ownerPage==0 and widget('Next').enabled==false)
checked.complete({results={{item=checked.items[1],competitors={['item:2589']=190}}}})
assert(widget('Undercut')and owned.status:GetText():find('Checked 1 of 1'))
widget('Check active listings'):Click()
checked.complete({results={{item=checked.items[1],status='partial'}}})
assert(widget('Unchecked')and owned.status:GetText():find('Partial'))
row:Click()
widget('Cancel auction'):Click()
local old=popup
widget('Next'):Click()
assert(ownerPage==1 and not popup and widget('Cancel auction').enabled==false)
StaticPopupDialogs[old.key].OnAccept(nil,old.data)
assert(cancellations==0)
owned.scripts.OnEvent(owned,'AUCTION_OWNED_LIST_UPDATE')
row:Click()
widget('Cancel auction'):Click()
assert(popup and popup.data.index==1)
buyout=1200
StaticPopupDialogs[popup.key].OnAccept(nil,popup.data)
assert(cancellations==0)
row:Click()
widget('Cancel auction'):Click()
StaticPopupDialogs[popup.key].OnAccept(nil,popup.data)
assert(cancellations==1 and widget('Cancel auction').enabled==false)
assert(owned.status:GetText():find('Cancellation requested',1,true))
assert(A.SetMode('prices') and not owned:IsVisible() and popup==nil)
assert(not visibleWidget('Refresh watched'))
widget('Auto refresh: On'):Click()
assert(config.autoRefreshRecipePrices==false and widget('Auto refresh: Off'))
widget('Refresh watched'):Click()
assert(watchCallback and A.extraPanels.prices.status:GetText()=='Refreshing tracked recipe prices…')
watchCallback({completed=2,total=2})
assert(A.extraPanels.prices.status:GetText()=='Checked 2 of 2 items.')
widget('Auto refresh: Off'):Click()
assert(config.autoRefreshRecipePrices==true and not visibleWidget('Refresh watched'))
A.extraModes.shopping:Click()
widget('Find stacks'):Click()
assert(opened[1].id==2589 and opened[1].quantity==3)
A.Show=function() return false end
stock=2
local staged,message=A.OpenShoppingItems({{id=2589,quantity=3},{id=2589,quantity=5}},'Offline recipe')
assert(staged and message:find('next auction visit',1,true))
assert(A.listName=='Offline recipe'and #config.lists['Offline recipe']==1)
assert(config.shoppingTargets['Offline recipe']['search:linen cloth']==10)
stock=7
A.SetMode('prices')
A.extraModes.shopping:Click()
widget('Find stacks'):Click()
assert(opened[1].quantity==8 and opened[1].targetStock==10 and widget('3 needed'))
stock=10
shoppingPanel.scripts.OnEvent(shoppingPanel,'BAG_UPDATE')
shoppingPanel.scripts.OnUpdate(shoppingPanel)
assert(widget('Ready') and widget('Find stacks').enabled==false)
widget('Refresh prices'):Click()
assert(shoppingPanel.status:GetText()=='All shopping targets are met.')
local filter=field('Filter this list')
assert(filter.template=='InputBoxTemplate' and filter.searchIcon)
filter:SetText('leather');filter.scripts.OnTextChanged(filter)
assert(not visibleWidget('Linen Cloth'))
filter:SetText('');filter.scripts.OnTextChanged(filter)
assert(StormUIMarketLists.template=='UIDropDownMenuTemplate')
StormUIMarketListsButton:Click()
local target=field('Target qty')
target:SetText('14');widget('Set target'):Click()
assert(widget('4 needed') and config.shoppingTargets['']['search:linen cloth']==14)
A.SetMode('prices');A.extraModes.shopping:Click()
assert(widget('4 needed'))
widget('Remove item'):Click()
assert(#config.shopping==0 and widget('Find stacks').enabled==false)
-- Open a previously generated list from the picker with a cold item cache.
assert(not field('Filter this list'))
assert(shoppingPanel.status:GetText()=='Add an item above or choose a list from Saved lists.')
menuSelection='Offline recipe'
local info=GetItemInfo
GetItemInfo=function()end
stock=4;StormUIMarketListsButton:Click()
assert(widget('6 needed') and widget('Linen Cloth'))
widget('Find stacks'):Click()
assert(opened[1].id==2589 and opened[1].targetStock==10)
GetItemInfo=info
target:SetText('16');widget('Set target'):Click()
assert(config.shoppingTargets['Offline recipe']['search:linen cloth']==16)
local list=config.lists['Offline recipe']
list[#list+1]='Thread'
config.shoppingTargets['Offline recipe']['search:thread']=12
assert(A.OpenShoppingItems({{id=2589,quantity=5,targetStock=9}},'Offline recipe'))
assert(#config.lists['Offline recipe']==2 and config.lists['Offline recipe'][2]=='Thread')
assert(config.shoppingTargets['Offline recipe']['search:thread']==12)
assert(config.shoppingTargets['Offline recipe']['search:linen cloth']==9)
config.lists['My recipe']={'Personal item'}
assert(A.OpenShoppingItems({{id=2589,quantity=5}},'My recipe'))
assert(A.listName=='My recipe (recipe)' and config.lists['My recipe'][1]=='Personal item')
assert(A.OpenShoppingItems({{id=2589,quantity=2}},'My recipe'))
assert(A.listName=='My recipe (recipe)'and config.shoppingTargets[A.listName]['search:linen cloth']==6)

-- Plain saved text can be searched broadly without changing exact stack matching.
menuSelection=false;StormUIMarketListsButton:Click()
A.Show=function(term) auctionSearch=term;return true end
add:SetText('cloth');widget('Add item'):Click()
assert(widget('cloth') and config.shopping[1]=='cloth')
widget('Search by text'):Click()
assert(auctionSearch=='cloth')
local minimum,ceiling=field('Min stack qty'),field('Max copper / item')
minimum:SetText('3');ceiling:SetText('200');auctionSearch=nil
widget('Search by text'):Click()
assert(not auctionSearch and shoppingPanel.status:GetText():find('Clear the stack and price limits',1,true))
widget('Find stacks'):Click()
assert(opened[1].name=='cloth' and not opened[1].id and opened[2]==3 and opened[3]==200)
ceiling:SetText('0');local prior=opened
widget('Find stacks'):Click()
assert(opened==prior and shoppingPanel.status:GetText():find('positive',1,true))

-- An ID can be added and searched before the client knows its name.
GetItemInfo=function()end
add:SetText('2589');widget('Add item'):Click()
assert(config.shopping[1]=='2589' and widget('Item 2589'))
assert(widget('Search by text').enabled==false)
target:SetText('7');widget('Set target'):Click()
widget('Find stacks'):Click()
assert(opened[1].id==2589 and opened[1].targetStock==7 and opened[4]==nil)
GetItemInfo=info
shoppingPanel.scripts.OnEvent(shoppingPanel,'GET_ITEM_INFO_RECEIVED')
shoppingPanel.scripts.OnUpdate(shoppingPanel)
assert(widget('Linen Cloth') and widget('3 needed'))
add:SetText('Silk Cloth');widget('Add item'):Click()
target:SetText('2');widget('Set target'):Click()
assert(widget('Ready'))
quotes['2589']={unitPrice=20,coverage='complete'}
notify()
assert(widget('60') and widget('Favorites  ·  3 items · 1 still needed · Est. remaining 60'))
mail=1
assert(shoppingPanel.events.MAIL_INBOX_UPDATE)
shoppingPanel.scripts.OnEvent(shoppingPanel,'MAIL_INBOX_UPDATE')
shoppingPanel.scripts.OnUpdate(shoppingPanel)
assert(widget('2 needed') and widget('40'))
mail=0;notify()

-- The display filter leaves the price batch and full-list estimate intact.
filter:SetText('2589');filter.scripts.OnTextChanged(filter)
assert(widget('Linen Cloth') and not visibleWidget('cloth'))
assert(widget('Favorites  ·  1 of 3 items · 1 still needed · Est. remaining 60'))
queueReason='A price refresh is already queued'
widget('Refresh prices'):Click()
assert(shoppingPanel.status:GetText()==queueReason and not visibleWidget('Stop refresh'))
queueReason=nil
widget('Refresh prices'):Click()
assert(#checked.items==2 and checked.items[1].id==2589 and checked.items[2].name=='cloth')
assert(shoppingPanel.status:GetText():find('Refreshing prices for 2 items',1,true) and widget('In refresh'))
quotes['2589']={unitPrice=20,status='pending'}
notify();assert(widget('Checking…'))
quotes['2589']={unitPrice=25,coverage='partial'}
checked.complete({completed=1,total=2,results={
 {item={id=2589},status='partial',reason='No auction response'},
 {item={name='cloth'},status='empty'},
}})
assert(widget('75') and widget('Partial') and widget('Refresh prices'))
assert(shoppingPanel.status:GetText()=='Checked 1 of 2 items · 1 with no exact match · 1 partial. No auction response')
filter:SetText('');filter.scripts.OnTextChanged(filter)
assert(widget('No exact match'))

-- Check completion without buyouts, including an immediate callback.
quotes['name:cloth']={unitPrice=97,coverage='complete'}
immediateResult={completed=2,total=2,results={
 {item={id=2589},status='no_buyout'},
 {item={name='cloth'},status='empty'},
}}
widget('Refresh prices'):Click()
assert(widget('No buyouts') and not visibleWidget('75') and not visibleWidget('97') and not visibleWidget('Stop refresh'))
assert(widget('Favorites  ·  3 items · 1 still needed · 1 unpriced'))
assert(shoppingPanel.status:GetText():find('Try Search by text',1,true))
immediateResult=nil
widget('Refresh prices'):Click()
widget('Stop refresh'):Click()
assert(widget('Refresh prices') and shoppingPanel.status:GetText()=='Checked 0 of 2 items. Price refresh cancelled')
widget('Refresh prices'):Click()
local oldRefresh=checked
menuSelection='Offline recipe';StormUIMarketListsButton:Click()
assert(not activeRefresh and widget('Refresh prices') and widget('Linen Cloth'))
local listStatus=shoppingPanel.status:GetText()
oldRefresh.complete({completed=1,total=2,reason='Late result'})
assert(shoppingPanel.status:GetText()==listStatus)

-- Adding a hyperlink preserves its suffix and removal persists across reopen.
menuSelection=false;StormUIMarketListsButton:Click()
add:SetText('item:2589');widget('Add item'):Click()
assert(#config.shopping==3 and shoppingPanel.status:GetText()=='Linen Cloth is already in Favorites.')
local link='|cff1eff00|Hitem:2589:0:0:0:0:0:-12:0|h[Linen Cloth of Testing]|h|r'
add:SetText(link);widget('Add item'):Click()
assert(config.shopping[1]==link and widget('Linen Cloth of Testing'))
widget('Find stacks'):Click()
assert(opened[1].id==2589 and opened[1].suffix==-12 and opened[1].link==link)
widget('Remove item'):Click()
A.SetMode('prices');A.extraModes.shopping:Click()
assert(config.shopping[1]=='Silk Cloth' and not visibleWidget('Linen Cloth of Testing'))

-- Receipts are filterable, even in the offline Prices panel. A price
-- refresh must not add up all the mail again if the filter did not change.
do
 local reads=0
 function date()return 'Dec 23'end
 EpochModsStormscion.MarketJournal.Find=function(query)
  reads=reads+1
  if query=='Silk'then return {},{}end
  return {{kind='Bought',name='Linen Cloth',count=5,gross=200}},
   {bought=1,sold=1,spent=200,earned=120,expired=1,net=-80}
 end
 A.SetMode('prices')
 local function totals()
  local text=A.extraPanels.prices.status:GetText()
  assert(text:find('Bought (1)  200',1,true)and text:find('Sold (1)  120',1,true))
  assert(text:find('-80',1,true)and text:find('Expired  1',1,true))
 end
 totals()
 notify();assert(reads==1)
 menuSelection='My auction activity';StormUIMarketHistoryButton:Click()
 totals()
 local filter=field('Filter items')
 filter:SetText('Silk');filter.scripts.OnTextChanged(filter)
 assert(A.extraPanels.prices.status:GetText()=='Nothing recorded for this filter.')
 A.SetMode('shopping')
end
SlashCmdList.STORMUIMARKET()
assert(A.priceWindow:IsShown())
assert(not visibleWidget('Auto refresh: On') and not visibleWidget('Refresh watched'))
SlashCmdList.STORMUIMARKET()
assert(not A.priceWindow:IsShown())
print('PASS: Market Shopping entry, saved lists, exact and text searches, filters, costs, refresh outcomes, recipe watch, stale cancellation protection, and offline history')
