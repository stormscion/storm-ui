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
function CreateFrame(kind,_,parent) return methods:New(kind,parent) end
function time() return 10000 end
function GetTime() return 5 end
function GameTooltip_Hide()end
function GetItemInfo(id) if id==2589 or id=='item:2589' then return 'Linen Cloth','item:2589' end end
local stock=0
function GetItemCount(_,includeBank) assert(not includeBank);return stock end
function GetNumAuctionItems() return 1,1 end
function GetOwnerAuctionItems() end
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
local opened,checked,watchCallback
local config={shopping={'Linen Cloth'},lists={}}
local A={
 Inset=function(parent) return CreateFrame('Frame',nil,parent) end,
 Show=function() return true end,
 QueuePriceRefresh=function(items,label,callback)
  checked={items=items,label=label,complete=callback}
  return true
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
local P={
 Key=function(item)
  if type(item)=='table' then item=item.link or item.id end
  if item==2589 or item=='item:2589' then return '2589',2589 end
  return item
 end,
 Get=function() return {unitPrice=20,coverage='partial'} end,
 Subscribe=nop,Unsubscribe=nop,Find=function() return {} end,
}
EpochModsStormscion={
 AuctionHouse=A,MarketPrices=P,CPA={schemas={auctions={sections={}}}},
 ResourceConfigUI=U,UISearch={Attach=function(box,options)box.search=options end},Settings=function() return config end,
 ResourceChoiceMenu=function(_,_,__,choose)choose(false)end,
 ModuleEnabled=function()return true end,
}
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
  if frame.search and frame.search.placeholder==placeholder and frame:IsVisible() then return frame end
 end
end
assert(A.OpenShoppingItems({{id=2589,quantity=3}},'First Aid'))
widget('Find stacks'):Click()
assert(opened[1].id==2589 and opened[1].quantity==3 and opened[4]=='Linen Cloth')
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
stock=7
A.SetMode('prices')
A.extraModes.shopping:Click()
widget('Find stacks'):Click()
assert(opened[1].quantity==8 and opened[1].targetStock==10 and widget('3 needed'))
stock=10
local shoppingPanel=A.extraPanels.shopping
shoppingPanel.scripts.OnEvent(shoppingPanel,'BAG_UPDATE')
shoppingPanel.scripts.OnUpdate(shoppingPanel)
assert(widget('Ready') and widget('Find stacks').enabled==false)
widget('Refresh prices'):Click()
assert(shoppingPanel.status:GetText()=='All targets are in your bags.')
local filter=field('Filter this list')
filter:SetText('leather');filter.search.onChange()
assert(not visibleWidget('Linen Cloth'))
filter:SetText('');filter.search.onChange()
widget('Saved lists'):Click()
local target=field('Target in bags')
target:SetText('14');widget('Set target'):Click()
assert(widget('4 needed') and config.shoppingTargets['']['search:linen cloth']==14)
A.SetMode('prices');A.extraModes.shopping:Click()
assert(widget('4 needed'))
widget('Remove item'):Click()
assert(#config.shopping==0 and widget('Find stacks').enabled==false)
SlashCmdList.STORMUIMARKET()
assert(A.priceWindow:IsShown())
assert(not visibleWidget('Auto refresh: On') and not visibleWidget('Refresh watched'))
SlashCmdList.STORMUIMARKET()
assert(not A.priceWindow:IsShown())
print('PASS: Market shopping handoff, recipe watch controls, exact refresh, stale cancellation protection and offline history')
