-- Run from the repository root or src with the Lua 5.1 fixture runner.
local source='epoch-mods-auction-house.lua'
local file=io.open(source)
if file then file:close()else source='src/'..source end

local function equal(actual,expected,message)
 assert(actual==expected,('%s (expected %s, got %s)'):format(message,tostring(expected),tostring(actual)))
end

local function fixture(auctionator,saved,withSell)
 local h={now=0,frames={},sent={},observed={},checked={},bids={},items={},names={},rows={},total=0,
  classes={},subclasses={},throttle=true,auctionator=auctionator}
 local noop=function()end
 local methods={}
 function methods:IsShown()return self.shown end
 function methods:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
 local function visibility(frame,shown)
  local was={}
  for _,child in ipairs(h.frames)do was[child]=child:IsVisible()end
  frame.shown=shown
  for _,child in ipairs(h.frames)do
   local visible=child:IsVisible()
   if visible~=was[child]then
    local callback=child.scripts[visible and 'OnShow' or 'OnHide']
    if callback then callback(child)end
   end
  end
 end
 function methods:Show()if not self.shown then visibility(self,true)end end
 function methods:Hide()if self.shown then visibility(self,false)end end
 function methods:SetScript(key,callback)self.scripts[key]=callback end
 function methods:GetScript(key)return self.scripts[key]end
 function methods:HookScript(key,callback)
  local prior=self.scripts[key]
  self.scripts[key]=function(...)
   if prior then prior(...)end
   callback(...)
  end
 end
 function methods:RegisterEvent(event)self.events[event]=true end
 function methods:UnregisterEvent(event)self.events[event]=nil end
 function methods:UnregisterAllEvents()self.events={}end
 function methods:SetText(value)self.text=value end
 function methods:GetText()return self.text or ''end
 function methods:SetID(value)self.id=value end
 function methods:GetID()return self.id end
 function methods:GetName()return self.name end
 function methods:SetBackdropColor(...)self.fill={...}end
 function methods:GetHeight()return 435 end
 function methods:GetFrameLevel()return 1 end
 function methods:Enable()self.enabled=true end
 function methods:Disable()self.enabled=false end
 function methods:Click()if self.scripts.OnClick then self.scripts.OnClick(self)end end
 local function frame(_,name,parent,template)
  local widget=setmetatable({name=name,parent=parent,shown=true,events={},scripts={},template=template},
   {__index=function(_,key)return methods[key]or key:match('^[A-Z]')and noop end})
  h.frames[#h.frames+1]=widget
  if name then _G[name]=widget end
  if template=='UIDropDownMenuTemplate'then frame('Button',name..'Button',widget)end
  return widget
 end
 methods.CreateFontString=function(self)return frame('FontString',nil,self)end
 methods.CreateTexture=function(self)return frame('Texture',nil,self)end
 CreateFrame=frame
 UIDropDownMenu_SetText=methods.SetText
 UIDropDownMenu_GetText=methods.GetText
 UIDropDownMenu_SetWidth=noop
 function h.fire(event,...)
  for _,widget in ipairs(h.frames)do
   if widget.events[event]and widget.scripts.OnEvent then widget.scripts.OnEvent(widget,event,...)end
  end
 end
 function h.advance(seconds)
  local stop=h.now+seconds
  while h.now<stop do
   h.now=math.min(stop,h.now+.05)
   for _,widget in ipairs(h.frames)do
    if widget.scripts.OnUpdate then widget.scripts.OnUpdate(widget,.05)end
   end
  end
 end
 function h.awaitRequest(count)
  local stop=h.now+4
  while #h.sent<count and h.now<stop do h.advance(.05)end
  equal(#h.sent,count,'number of requests')
  return h.sent[count]
 end
 function h.change(rows,total)h.rows,h.total=rows,total end
 function h.publish(rows,total)h.change(rows,total);h.fire('AUCTION_ITEM_LIST_UPDATE')end
 function h.reopen()
  h.fire('AUCTION_HOUSE_CLOSED')
  AuctionFrame:Hide()
  h.change({},0)
  AuctionFrame:Show();h.fire('AUCTION_HOUSE_SHOW')
 end
 function h.item(id,name,class,subclass)
  local item={id=id,name=name,class=class,subclass=subclass,link=('|Hitem:%d:0:0:0:0:0:0|h[%s]|h'):format(id,name)}
  h.items[id],h.names[name:lower()]=item,item
  return item
 end
 function h.lot(item,owner,count,buyout)
  return {name=item.name,link=item.link,owner=owner,count=count,buyout=buyout}
 end

 NUM_AUCTION_ITEMS_PER_PAGE=2
 AUCTION_QUERY_RESULT_LIMIT,MAX_AUCTION_RESULTS,MAX_AUCTION_ITEMS,MAX_AUCTION_PAGES=nil,nil,nil,nil
 GetTime=function()return h.now end
 time=function()return math.floor(100000+h.now)end
 IsAddOnLoaded=function(name)return name=='Auctionator'and h.auctionator end
 GetRealmName=function()return 'Reborn'end
 UnitFactionGroup=function()return 'Alliance'end
 UnitName=function()return 'Player'end
 GetMoney=function()return 100000 end
 GetNumAuctionItems=function(kind)assert(kind=='list');return #h.rows,h.total end
 GetAuctionItemInfo=function(kind,index)
  assert(kind=='list')
  local row=h.rows[index]
  if row then return row.name,'texture',row.count,1,nil,nil,row.minBid,nil,row.buyout,nil,nil,row.owner end
 end
 GetAuctionItemLink=function(kind,index)assert(kind=='list');return h.rows[index]and h.rows[index].link end
 GetAuctionItemClasses=function()return unpack(h.classes)end
 GetAuctionItemSubClasses=function(class)return unpack(h.subclasses[class]or {})end
 GetItemInfo=function(value)
  local id=tonumber(value)
  if not id and type(value)=='string'then id=tonumber(value:match('item:(%d+)'))end
  local item=id and h.items[id]or type(value)=='string'and h.names[value:lower()]
  if item then return item.name,item.link,1,nil,nil,item.class,item.subclass end
 end
 CanSendAuctionQuery=function()return h.throttle,true end
 QueryAuctionItems=function(...)
  local term,minimum,maximum,slot,class,subclass,page,usable,quality,getAll=...
  if not h.manual then
   equal(select('#',...),9,'standard Reborn query arguments')
   assert(minimum==''and maximum==''and slot==nil and usable==nil and quality==nil and getAll==nil)
   assert(h.throttle and h.throttle~=0,'query sent while throttled')
  end
  h.sent[#h.sent+1]={term=term,class=class,subclass=subclass,page=page,manual=h.manual,time=h.now}
 end
 PlaceAuctionBid=function(kind,index,copper)
  h.bids[#h.bids+1]={kind=kind,index=index,copper=copper}
 end
 hooksecurefunc=function(name,callback)
  local prior=_G[name]
  _G[name]=function(...)prior(...);callback(...)end
 end
 AuctionFrame=frame('Frame')
 AuctionFrame.selectedTab,AuctionFrame.numTabs=1,3
 AuctionFrameBrowse=frame('Frame',nil,AuctionFrame)
 AuctionFrameBrowse.page=0
 AuctionFrameTab4=nil
 for i=1,3 do
  local tab=frame('Button','AuctionFrameTab'..i,AuctionFrame)
  tab:SetID(i)
  tab:SetScript('OnClick',function(self)AuctionFrameTab_OnClick(self,i)end)
 end
 AuctionFrameTab_OnClick=function(_,index)
  AuctionFrame.selectedTab=index
  if index==1 then AuctionFrameBrowse:Show()else AuctionFrameBrowse:Hide()end
 end
 PanelTemplates_SetNumTabs=function(self,count)self.numTabs=count end
 PanelTemplates_SetTab=function(self,tab)self.selectedTab=tab end
 PanelTemplates_TabResize,PanelTemplates_UpdateTabs=noop,noop
 AuctionFrameMoneyFrame,AuctionFrameAuctions=nil,nil
 UISpecialFrames={}
 StaticPopup_Show=function()error('Market orders should use the anchored confirmation')end
 function h.native(term,page,minLevel,getAll)
  AuctionFrameBrowse.page=page
  h.manual=true
  QueryAuctionItems(term,minLevel or '','',nil,0,0,page,nil,nil,getAll)
  h.manual=nil
 end
 local ui={}
 ui.Button=function(parent,label,_,action)
  local widget=frame('Button',nil,parent)
  widget:SetText(label);widget:SetScript('OnClick',action)
  return widget
 end
 ui.Dropdown=ui.Button
 ui.Text=function(parent,label)
  local widget=frame('FontString',nil,parent);widget:SetText(label);return widget
 end
 ui.EditBox=function(parent)return frame('EditBox',nil,parent)end
 ui.Tip,ui.Divider=noop,noop
 h.settings=saved or {enabled=true,shopping={},lists={},recent={},scanScope=2,undercutCopper=1}
 EpochModsStormscionDB={}
 EpochModsStormscion={CPA={RegisterModule=noop},ResourceConfigUI=ui,Settings=function()return h.settings end,
  ModuleEnabled=function()return h.settings.enabled end,
  MarketPrices={
   Key=function(item)
    local id=tonumber(item)or type(item)=='string'and tonumber(item:match('item:(%d+)'))
    if id then
     local suffix=type(item)=='string'and tonumber(item:match('item:%d+:0:0:0:0:0:(%-?%d+)'))or 0
     return suffix~=0 and (id..':'..suffix)or tostring(id),id,suffix
    end
    if type(item)=='string'then return 'name:'..item:lower()end
   end,
   Get=function()return {unitPrice=105,sellers=3,source='native'}end,
   Observe=function(rows,context)
    assert(type(context.complete)=='boolean'and type(context.fullItems)=='boolean','coverage must be boolean')
    assert(not context.fullItems or context.complete,'partial exact coverage')
    for _,row in ipairs(rows)do
     assert(row.name and row.buyout>=0 and row.count>0 and not row.index and not row.price,'observation row shape')
    end
    h.observed[#h.observed+1]={rows=rows,context=context}
   end,
   MarkChecked=function(item,status,context)
    h.checked[#h.checked+1]={item=item,status=status,context=context}
   end,
  }}
 dofile((source:gsub('epoch%-mods%-auction%-house.lua','cpa-common.lua')))
 dofile((source:gsub('epoch%-mods%-auction%-house.lua','epoch-mods-ui-search.lua')))
 dofile(source)
 local A=EpochModsStormscion.AuctionHouse
 h.A=A
 if withSell then
  dofile((source:gsub('epoch%-mods%-auction%-house.lua','epoch-mods-auction-sell.lua')))
 else
  A.BuildSell=function(parent)
   local panel=frame('Frame',nil,parent);panel:Hide();return panel
  end
 end
 A.BuildMarketExtras=function(market,panel)
  assert(market==A.market and panel==A.panel and A.sell and A.buyMode and A.sellMode and A.buyHeader and A.open)
  A.extraPanels,A.extraModes={},{}
  for _,mode in ipairs({'shopping','owned','prices'})do
   A.extraPanels[mode]=frame('Frame',nil,market)
   A.extraModes[mode]=frame('Button',nil,market)
  end
  h.built=true
 end
 A.InstallMarketExtras=function()assert(h.built);h.installed=true end
 h.fire('PLAYER_LOGIN')
 h.fire('AUCTION_HOUSE_SHOW')
 return h,A
end

local function passiveBrowse()
 local h,A=fixture(true)
 local item=h.item(1,'Arcane Dust')
 local complete=h.lot(item,'Seller',3,99)
 h.native('Arcane Dust',0)
 h.publish({{name=item.name,count=3,buyout=99}},1)
 h.advance(.5)
 equal(#h.observed,0,'native enrichment window')
 h.change({complete},1)
 h.advance(.5)
 equal(#h.observed,1,'one native observation after silent enrichment')
 local observed=h.observed[1]
 equal(observed.rows[1].owner,'Seller','settled native seller')
 equal(observed.rows[1].itemID,1,'settled native link')
 equal(observed.context.source,'native','native source')
 assert(observed.context.complete and observed.context.fullItems)
 h.publish({complete},1);h.advance(.6)
 equal(#h.observed,1,'duplicate native event')
 h.native('Arcane Dust',1)
 h.publish({h.lot(item,nil,5,120)},3);h.advance(2)
 equal(h.observed[2].rows[1].owner,nil,'unknown seller still observed')
 assert(not h.observed[2].context.complete and not h.observed[2].context.fullItems)
 equal(#h.sent,2,'only the two native queries were sent')
 assert(not A.Show() and not A.QueuePriceRefresh({1}))
 equal(A.LastPrice(item.link),105,'compatibility price from shared store')
end

local function nativePageIdentity()
 local h=fixture(true)
 local item=h.item(4,'Arcane Dust')
 local first,second=h.lot(item,'First Seller',2,90),h.lot(item,'Second Seller',2,90)
 h.native(item.name,0)
 h.publish({first,second},2);h.advance(.8)
 equal(#h.observed,1,'same item, quantity and buyout can occur twice on a page')
 h.publish({second,first},2);h.advance(.8)
 equal(#h.observed,1,'reordering those rows preserves the page signature')
 local replaced=h.lot(item,'Third Seller',2,90)
 h.publish({second,replaced},2);h.advance(.8)
 equal(#h.observed,2,'seller changes distinguish an otherwise identical page')
 replaced.minBid=50
 h.publish({replaced,second},2);h.advance(.8)
 equal(#h.observed,3,'minimum bid changes distinguish an otherwise identical page')
end

local function exactBuyAndPurchase()
 local h,A=fixture()
 local item=h.item(2,'Copper Ore')
 local other=h.item(3,'Copper Ore Sample')
 local first={h.lot(item,'Best',5,50),h.lot(item,'Small stack',1,1)}
 local second={h.lot(other,'Other item',5,20),h.lot(item,'Above budget',4,400)}
 local third={h.lot(item,'Other seller',2,40),h.lot(item,'Player-Reborn',2,2)}
 h.throttle=0
 assert(A.ShowExact(item,2,50,item.name))
 assert(h.built and h.installed)
 h.advance(1)
 equal(#h.sent,0,'numeric throttle closed the query slot')
 h.throttle=true
 equal(h.awaitRequest(1).page,0,'exact search starts at page one')
 h.publish({},0);h.advance(.6)
 equal(A.total,0,'empty preliminary update')
 h.publish(first,6)
 equal(h.awaitRequest(2).page,1,'exact search auto-pages')
 equal(A.total,1,'minimum stack filter during progressive results')
 h.publish(first,6);h.advance(.85)
 equal(#h.sent,2,'duplicate page cannot advance the cursor')
 equal(A.total,1,'duplicate page cannot add a listing')
 h.publish(second,6)
 equal(h.awaitRequest(3).page,2,'validated second auction page')
 h.publish(third,6);h.advance(.8)
 equal(A.total,3,'search filters apply across all pages')
 equal(A.results[1].owner,'Player-Reborn','sort compares unit price across pages')
 equal(A.results[2].owner,'Best','cheapest stack from a competing seller')
 equal(A.results[3].owner,'Other seller','second competing listing')
 equal(h.observed[1].context.fullItems,false,'first page has partial item coverage')
 assert(h.observed[3].context.fullItems and #h.observed[3].rows==5)
 local lot=A.results[2]
 A.buyNext:Click()
 local prompt=A.orderPrompt
 assert(prompt:IsVisible()and prompt.order==lot and A.selected==lot and prompt.anchor==A.buyNext)
 assert(prompt.uiRole=='confirmation'and prompt.fill[4]==1 and prompt.stormTrim.radius==12)
 assert(prompt.prices[1].label:GetText()=='Total price'and prompt.prices[1].value:GetText()==tostring(lot.price))
 assert(not prompt.warning:IsShown())
 assert(UISpecialFrames[1]=='StormUIMarketOrder')
 prompt.no:Click();assert(not prompt:IsShown()and not prompt.order)
 prompt.yes:Click();assert(#h.bids==0,'a dismissed prompt cannot submit a stale order')
 A.buyNext:Click()
 equal(#h.bids,0,'Buy next stack only opens confirmation')
 prompt.yes:Click()
 equal(#h.bids,0,'off-page confirmation never buys automatically')
 equal(h.awaitRequest(4).page,0,'selected auction page is requested again')
 h.publish({first[2],first[1]},6);h.advance(.85)
 equal(#h.bids,0,'successful re-resolution waits for another click')
 A.buy:Click()
 assert(prompt.anchor==A.buy and prompt:IsVisible())
 prompt.yes:Click()
 equal(#h.bids,1,'second explicit confirmation submits one buyout')
 equal(h.bids[1].index,2,'buyout uses the current row index')
 equal(h.bids[1].copper,50,'buyout uses the confirmed stack total')
end

local function ownedQuoteAndRefresh()
 local h,A=fixture()
 local item=h.item(4,'Silver Bar')
 local empty=h.item(5,'Gold Bar')
 assert(A.Show() and A.SetMode('owned'))
 assert(A.extraPanels.owned:IsVisible()and not A.panel:IsVisible()and A.buyMode.enabled)
 assert(A.extraModes.owned.enabled==false)
 local quote,result
 assert(A.RequestSellQuote(item.name,item.link,function(value)quote=value end))
 assert(A.ListingKey('item:4')==A.ListingKey('item:4:0:0:0:0:0:0:999:44'))
 assert(A.ListingKey('item:4:3')~=A.ListingKey('item:4:0'))
 assert(A.ListingKey('item:4:0:0:0:0:0:-1')~=A.ListingKey('item:4:0:0:0:0:0:-2'))
 assert(not A.ListingKey('unknown'))
 assert(not A.ListingKey('item:4garbage')and not A.ListingKey('item:4:0:-x'))
 assert(A.ListingKey('|cff00ff00|Hitem:4:3|h[Ring]|h|r')==A.ListingKey('item:4:3'))
 assert(A.QueuePriceRefresh({item.id,empty.link,item.link},'Materials',function(value)result=value end,true))
 equal(h.awaitRequest(1).term,item.name,'owned quote uses coordinator priority')
 h.publish({h.lot(item,'Player-Reborn',1,1),h.lot(item,'Vendor A',1,10)},4)
 equal(h.awaitRequest(2).page,1,'owned quote follows every page')
 h.publish({h.lot(item,'Vendor B',2,40),h.lot(item,'Vendor C',2,60)},4)
 equal(h.awaitRequest(3).term,item.name,'exact refresh waits for the quote')
 assert(quote.complete and quote.priced and quote.read)
 equal(quote.units,6,'quote counts include own listings')
 equal(quote.lowest.buyout,40,'second of three independent sellers')
 equal(quote.lowestOffer.buyout,10,'raw cheapest independent seller')
 assert(h.observed[2].context.source=='sell'and h.observed[2].context.fullItems)
 h.publish({h.lot(empty,'Wrong result',1,1)},1);h.advance(.7)
 equal(#h.sent,3,'unrelated update cannot release the refresh flight')
 h.publish({h.lot(item,'Player-Reborn',1,1),h.lot(item,'Vendor B',2,40)},2)
 equal(h.awaitRequest(4).term,empty.name,'deduplicated refresh proceeds to the next item')
 h.publish({},0);h.advance(2)
 assert(result.complete and not result.cancelled)
 equal(result.results[1].competitors[A.ListingKey(item.link)],20,'listings exclude self and use competitor unit prices')
 equal(result.completed,2,'both exact items finished')
 equal(result.results[2].status,'empty','zero listings are marked only after a settled complete search')
 equal(h.checked[#h.checked].status,'empty','shared store receives empty status')
 assert(h.checked[#h.checked].context.fullItems)
 local cancelled=0
 assert(A.QueuePriceRefresh({item.id,empty.id},'Materials',function(value)
  assert(value.cancelled and not value.complete)
  cancelled=cancelled+1
 end))
 h.awaitRequest(5)
 assert(A.SetMode('prices'))
 equal(cancelled,1,'changing mode finishes the refresh callback')
 assert(A.extraPanels.prices:IsVisible()and not A.extraPanels.owned:IsShown())
 h.publish({h.lot(item,'Vendor A',1,10)},1)
 h.advance(.8)
 equal(#h.sent,5,'cancelled refresh never sends another item')
 local reason
 assert(A.QueuePriceRefresh({item.id},'Leaving',function(value)reason=value.reason end))
 AuctionFrameTab1:Click()
 equal(reason,'Market closed','native tab also finishes callback')
 assert(not A.market:IsShown()and not A.extraPanels.prices:IsShown())
end

local function persistentRecipeWatch()
 local h,A=fixture()
 local first=h.item(31,'Silver Thread')
 local second=h.item(32,'Fine Thread')
 local shopping=h.item(33,'Coarse Thread')
 assert(A.RecipePriceAutoRefresh())
 h.fire('AUCTION_HOUSE_CLOSED')
 AuctionFrame:Hide()
 local ref={id=31,name=first.name}
 assert(A.TrackRecipePrices({ref,{id=second.id,name=second.name,link=second.link}}))
 assert(A.TrackRecipePrices({{link=first.link},{id=tostring(first.id)}}))
 assert(not A.TrackRecipePrices({{},false}))
 ref.name='Edited by the caller'
 local watch=h.settings.recipePriceWatch
 assert(watch['31'].name==first.name and watch['31'].link==first.link and watch['32'].name==second.name)
 assert(#h.sent==0 and next(h.settings.shopping)==nil)

 -- Reload the module from saved settings. Interrupted visits advance even
 -- when the first request never gets an auction response.
 h,A=fixture(nil,h.settings)
 first=h.item(31,first.name)
 second=h.item(32,second.name)
 shopping=h.item(33,shopping.name)
 h.throttle=false
 h.advance(2)
 equal(#h.sent,0,'recipe refresh waits for the auction throttle')
 h.throttle=true
 equal(h.awaitRequest(1).term,first.name,'first saved recipe item')
 h.reopen()
 equal(h.awaitRequest(2).term,second.name,'interrupted visit starts at the next recipe item')
 h.reopen()
 equal(h.awaitRequest(3).term,first.name,'rotation wraps after all watched items were attempted')
 h.fire('AUCTION_HOUSE_SHOW')
 h.publish({h.lot(first,'First seller',1,100)},1)
 equal(h.awaitRequest(4).term,second.name,'duplicate registrations produce one exact query per item')
 local request={items={{id=shopping.id,quantity=3}},label='Shopping'}
 A.shoppingRequest=request
 local summary
 assert(A.QueuePriceRefresh(request.items,request.label,function(result)summary=result end))
 h.publish({h.lot(second,'Second seller',1,150)},1)
 equal(h.awaitRequest(5).term,shopping.name,'automatic completion preserves the pending shopping refresh')
 h.publish({h.lot(shopping,'Shopping seller',1,200)},1)
 h.advance(2)
 assert(summary and summary.complete and summary.total==1 and summary.label==request.label)
 assert(A.shoppingRequest==request and #h.bids==0)
 equal(#h.sent,5,'automatic refresh completes once per visit')
end

local function dailyRecipeWatch()
 local h,A=fixture()
 local item=h.item(39,'Daily Thread')
 assert(A.TrackRecipePrices({item}))
 local checked=time()
 EpochModsStormscion.MarketPrices.LastCompleteCheck=function(key)
  assert(key=='39')
  return checked
 end
 h.reopen();h.advance(2)
 equal(#h.sent,0,'reopening with fresh prices sends no requests')
 assert(A.RefreshRecipePrices())
 equal(h.awaitRequest(1).term,item.name,'manual check bypasses the daily limit')
 h.publish({},0);h.advance(2)
 checked=time()-86400
 h.reopen()
 equal(h.awaitRequest(2).term,item.name,'daily check expires after 24 hours')
end

local function recipeWatchYieldsToBrowse()
 local h,A=fixture()
 local watched=h.item(34,'Copper Bar')
 local manual=h.item(35,'Iron Bar')
 assert(A.TrackRecipePrices({watched}))
 h.reopen()
 equal(h.awaitRequest(1).term,watched.name,'automatic recipe query')
 h.native(manual.name,0)
 h.publish({h.lot(watched,'Late seller',1,90)},1);h.advance(.6)
 h.publish({h.lot(manual,'Browse seller',1,120)},1);h.advance(2)
 equal(#h.sent,2,'automatic watch leaves the manual browse page alone')
 equal(#h.observed,1,'only the native query supplied prices')
 equal(h.observed[1].context.source,'native','manual browse keeps passive price collection')
 assert(A.ShowExact(manual))
 equal(h.awaitRequest(3).term,manual.name,'explicit Market search has priority')
 h.publish({h.lot(manual,'New seller',1,130)},1);h.advance(2)
 equal(#h.sent,3,'automatic refresh preserves the finished Market buy search')
 assert(A.SetMode('prices'))
 equal(h.awaitRequest(4).term,watched.name,'watch resumes when the player leaves the buy search')
 h.publish({h.lot(watched,'Watch seller',1,110)},1);h.advance(2)
 assert(h.checked[#h.checked].context.fullItems and #h.bids==0)
end

local function manualRecipeWatch()
 local h,A=fixture()
 local first=h.item(36,'Wool Cloth')
 local second=h.item(37,'Silk Cloth')
 assert(A.TrackRecipePrices({first,second}))
 h.reopen()
 equal(h.awaitRequest(1).term,first.name,'watch starts enabled by default')
 assert(not A.RecipePriceAutoRefresh(false))
 h.publish({h.lot(first,'Late seller',1,50)},1);h.advance(2)
 equal(#h.sent,1,'disabling automatic refresh stops the remaining watched queries')
 assert(#h.observed==0)
 h.reopen()
 h.advance(2)
 equal(#h.sent,1,'automatic refresh remains off on later visits')
 local summary
 assert(A.RefreshRecipePrices(function(result)summary=result end))
 equal(h.awaitRequest(2).term,second.name,'manual watch refresh continues the saved rotation')
 h.publish({h.lot(second,'Silk seller',1,100)},1)
 equal(h.awaitRequest(3).term,first.name,'manual watch refresh wraps to the other tracked item')
 h.publish({},0)
 h.advance(2)
 assert(summary and summary.complete and summary.completed==2 and summary.label=='Tracked recipe prices')
 equal(summary.results[2].status,'empty','manual watch uses exact refresh coverage')
 equal(#h.bids,0,'recipe refresh never submits a bid')
end

local function watchedScan()
 local h,A=fixture()
 h.settings.scanScope=1
 for i=1,14 do h.settings.shopping[i]=('Watch %02d'):format(i)end
 assert(A.Show()and A.Query('',0,true))
 local item=h.item(10,'Watch 01')
 equal(h.awaitRequest(1).term,'watch 01','first watched term')
 h.publish({h.lot(item,'A',1,10),h.lot(item,'B',1,12)},3)
 equal(h.awaitRequest(2).page,1,'watched scan validates the next page')
 h.publish({h.lot(item,'C',1,14)},3)
 for i=2,14 do
  equal(h.awaitRequest(i+1).term,('watch %02d'):format(i),'all watched terms are visited')
  h.publish({},0)
 end
 h.advance(2)
 assert(A.ScanProgress.complete)
 equal(A.ScanProgress.completed,14,'watched term count')
 equal(A.ScanProgress.listings,3,'only validated listings count')
 equal(A.ScanProgress.pages,15,'both watched pages and all empty pages count')
end

local function lateCancelledPage()
 local h,A=fixture()
 local former=h.item(25,'Old Item')
 local current=h.item(26,'Current Item')
 assert(A.ShowExact(former))
 h.awaitRequest(1)
 assert(A.ShowExact(current))
 h.advance(14.2)
 equal(#h.sent,1,'replacing a query does not abandon its in-flight page')
 h.publish({h.lot(former,'Late seller',1,1)},1)
 h.advance(1)
 equal(#h.sent,1,'late response stays within the drain window')
 equal(#h.observed,0,'cancelled pages never become buy observations')
 equal(h.awaitRequest(2).term,current.name,'replacement sends after draining')
 h.publish({h.lot(former,'Late seller',1,1)},1)
 h.advance(1)
 equal(A.total,0,'late stale page cannot populate a different exact search')
 h.publish({h.lot(current,'Current seller',2,200)},1)
 h.advance(.8)
 equal(A.total,1,'replacement accepts its own settled page')
 equal(h.observed[1].rows[1].itemID,current.id,'only replacement data was stored')
end

local function extendedThrottle()
 local h,A=fixture()
 local item=h.item(27,'Throttled Item')
 h.throttle=false
 assert(A.ShowExact(item))
 h.advance(89)
 assert(A.busy,'query remains queued after prolonged Reborn throttling')
 equal(#h.sent,0,'no query sent while the gate is closed')
 h.throttle=true
 equal(h.awaitRequest(1).term,item.name,'query sends when the gate reopens')
end

local function resumedScanAndCap()
 local h,A=fixture()
 h.classes={'Armor','Weapons'}
 local armor=h.item(11,'Cap','Armor')
 local sword=h.item(12,'Sword','Weapons','Swords')
 local axe=h.item(13,'Axe','Weapons','Axes')
 assert(A.Show()and A.Query('',0,true))
 equal(h.awaitRequest(1).class,1,'Armor category')
 h.publish({h.lot(armor,'Armor vendor',1,75)},1)
 equal(h.awaitRequest(2).class,2,'Weapons category')
 h.publish({h.lot(sword,'Swordsman',1,100),h.lot(axe,'Axeman',1,200)},3)
 equal(h.awaitRequest(3).page,1,'interrupted category reached page two')
 h.fire('AUCTION_HOUSE_CLOSED')
 assert(not A.ScanProgress.complete)
 equal(A.ScanProgress.completed,1,'only Armor checkpointed')
 equal(A.ScanProgress.listings,3,'partial progress reflects validated pages')
 AuctionFrame:Hide()
 h.change({},0)
 AuctionFrame:Show();h.fire('AUCTION_HOUSE_SHOW')
 assert(A.Show()and A.Query('',0,true))
 local resumed=h.awaitRequest(4)
 equal(resumed.class,2,'resume skips the completed category')
 equal(resumed.page,0,'resume starts the interrupted category at page one')
 h.publish({h.lot(sword,'Swordsman',1,100),h.lot(axe,'Axeman',1,200)},3)
 equal(h.awaitRequest(5).page,1,'resumed category visits every page')
 h.publish({h.lot(axe,'Second axe',1,240)},3);h.advance(.8)
 assert(A.ScanProgress.complete)
 equal(A.ScanProgress.listings,4,'partial pages from the first run are not counted twice')

 MAX_AUCTION_RESULTS=4
 h.classes={'Weapons'}
 h.subclasses[1]={'Swords','Axes'}
 assert(A.Query('',0,true))
 h.awaitRequest(6)
 h.publish({h.lot(sword,'Swordsman',1,100),h.lot(axe,'Axeman',1,200)},4)
 equal(h.awaitRequest(7).subclass,1,'capped category is split by client subclass')
 h.publish({h.lot(sword,'Swordsman',1,100),h.lot(sword,'Second sword',1,120)},2)
 equal(h.awaitRequest(8).subclass,2,'all subclasses are visited')
 h.publish({h.lot(axe,'Axeman',1,200),h.lot(axe,'Second axe',1,240)},2);h.advance(1)
 assert(A.ScanProgress.complete)
 equal(A.ScanProgress.listings,4,'split excludes the capped discovery page from totals')
 h.subclasses[1]={}
 assert(A.Query('',0,true))
 h.awaitRequest(9)
 h.publish({h.lot(sword,'Swordsman',1,100),h.lot(axe,'Axeman',1,200)},4)
 equal(h.awaitRequest(10).page,1,'capped category still records accessible pages')
 h.publish({h.lot(sword,'Second sword',1,120),h.lot(axe,'Second axe',1,240)},4);h.advance(.8)
 assert(not A.ScanProgress.complete)
 equal(A.ScanProgress.completed,0,'capped scope cannot become complete')
 equal(A.ScanProgress.listings,4,'capped scope reports validated partial listings')
end

local function expiredScanCheckpoint()
 local h,A=fixture()
 h.classes={'Armor','Weapons','Trade Goods'}
 local material=h.item(27,'Test Material','Trade Goods')
 local armor=h.item(28,'Test Armor','Armor')
 local clock,elapsed=time,0
 time=function()return clock()+elapsed end
 assert(A.Show()and A.Query('',0,true))
 equal(h.awaitRequest(1).class,3,'trade goods are visited before equipment')
 h.publish({h.lot(material,'Material vendor',1,60)},1)
 equal(h.awaitRequest(2).class,1,'armor follows trade goods')
 elapsed=23*3600
 h.publish({h.lot(armor,'Armor vendor',1,75)},1)
 equal(h.awaitRequest(3).class,2,'both categories were checkpointed')
 h.fire('AUCTION_HOUSE_CLOSED')
 AuctionFrame:Hide()
 h.change({},0)
 elapsed=25*3600
 AuctionFrame:Show();h.fire('AUCTION_HOUSE_SHOW')
 assert(A.Show()and A.Query('',0,true))
 equal(A.ScanProgress.completed,1,'only the recent category survives checkpoint expiry')
 equal(h.awaitRequest(4).class,3,'expired category restarts on resume')
 h.publish({h.lot(material,'Material vendor',1,60)},1)
 equal(h.awaitRequest(5).class,2,'resume still skips the fresh checkpoint')
end

local function fullMarketPriorityAndCoverage()
 local h,A=fixture()
 local names={'Weapon','Armor','Container','Consumable','Glyph','Trade Goods','Recipe','Reagents'}
 -- A missing category label must leave the real client indices intact.
 GetAuctionItemClasses=function()return unpack(names,1,9)end
 names[3]=nil;names[9]='Miscellaneous'
 local order={6,8,4,5,7,9,1,2}
 h.throttle=false
 assert(A.Show()and A.Query('',0,true))
 h.advance(3)
 equal(#h.sent,0,'market scan waits for the legacy throttle gate')
 h.throttle=true
 for i,class in ipairs(order)do
  local label=names[class]
  local item=h.item(100+class,label..' Sample',class==8 and 'Reagent'or label)
  local request=h.awaitRequest(i)
  equal(request.class,class,'market priority preserves client category indices')
  equal(request.subclass,nil,'class query does not constrain the subclass')
  equal(request.page,0,'each category starts at page zero')
  local row=h.lot(item,'Seller',2,80)
  if class==2 then
   local unknown=h.lot(h.item(120,'Unlinked Armor','Armor'),'Armorer',1,94)
   unknown.link=nil
   h.publish({unknown,row},2)
  else h.publish({row},1)end
 end
 h.advance(2)
 assert(A.ScanProgress.complete)
 equal(A.ScanProgress.listings,9,'full market counts every returned listing')
 equal(A.ScanProgress.unresolved,1,'missing identity stays visible in scan progress')
 for i=1,#order do assert(h.observed[i].context.fullItems,'linked items retain complete price coverage')end
 local unknown=h.observed[9]
 assert(not unknown.context.complete and not unknown.context.fullItems)
 equal(unknown.rows[1].itemID,nil,'a fallback name cannot identify an equipment variant')
 equal(unknown.rows[1].name,'Unlinked Armor','unlinked rows still provide partial name prices')
end

local function stockMarketSweep()
 local h,A=fixture()
 h.classes={'Waffen','Rüstung','Behälter','Verbrauchbar','Glyphe','Handwerkswaren',
  'Geschoss','Köcher','Rezept','Edelstein','Verschiedenes','Quest'}
 local ore=h.lot(h.item(130,'Copper Ore','Handwerkswaren'),'Miner',10,100)
 local reagent=h.lot(h.item(131,'Wild Thornroot','Reagenz'),'Herbalist',1,10)
 local recipe=h.lot(h.item(132,'A Recipe','Rezept'),'Cook',1,200)
 local potion=h.lot(h.item(133,'A Potion','Verbrauchbar'),'Alchemist',3,60)
 local sword=h.lot(h.item(134,'A Sword','Waffen'),'Smith',1,250)
 assert(A.Show()and A.Query('',0,true))
 equal(h.awaitRequest(1).class,6,'localized stock Browse prioritizes trade goods')
 h.publish({ore},1)
 equal(h.awaitRequest(2).class,nil,'unfiltered sweep reaches classes with no Browse filter')
 h.publish({sword,reagent},5)
 equal(h.awaitRequest(3).page,1,'unfiltered sweep advances by page')
 h.reopen()
 assert(A.Show()and A.Query('',0,true))
 equal(A.ScanProgress.completed,1,'the priority category survives a paused sweep')
 local resumed=h.awaitRequest(4)
 equal(resumed.class,nil,'sweep resume skips the completed priority category')
 equal(resumed.page,0,'sweep resume revalidates from page zero')
 h.publish({sword,reagent},5)
 equal(h.awaitRequest(5).page,1,'resumed sweep advances by page')
 h.publish({recipe,potion},5)
 equal(h.awaitRequest(6).page,2,'unfiltered sweep visits its last page')
 h.publish({ore},5);h.advance(2)
 assert(A.ScanProgress.complete)
 equal(#h.sent,6,'a successful unfiltered sweep avoids additional category requests')
 equal(A.ScanProgress.listings,5,'the priority pass does not double-count listings')
 local final=h.observed[#h.observed]
 assert(final.context.fullItems and #final.rows==5)
 equal(final.rows[2].itemID,131,'hidden reagent is cached with full coverage')
end

local function cappedStockSweep()
 local h,A=fixture()
 h.classes={'Weapon','Armor','Container','Consumable','Glyph','Trade Goods',
  'Projectile','Quiver','Recipe','Gem','Miscellaneous','Quest'}
 MAX_AUCTION_RESULTS=3
 local ore=h.lot(h.item(140,'Copper Ore','Trade Goods'),'Miner',10,100)
 local recipe=h.lot(h.item(141,'A Recipe','Recipe'),'Cook',1,200)
 assert(A.Show()and A.Query('',0,true))
 equal(h.awaitRequest(1).class,6,'capped market still checks materials first')
 h.publish({ore},1)
 equal(h.awaitRequest(2).class,nil,'checks the unfiltered result cap')
 h.publish({recipe,ore},3)
 for i,class in ipairs({3,4,5,7,8,9,10,11,12,1,2})do
  local request=h.awaitRequest(i+2)
  equal(request.class,class,'a capped sweep falls back to each remaining client class')
  equal(request.page,0,'the capped sweep does not send another unfiltered page')
  if class==9 then h.publish({recipe},1)else h.publish({},0)end
 end
 h.advance(2)
 assert(not A.ScanProgress.complete)
 equal(A.ScanProgress.completed,12,'every selectable category was completed')
 equal(A.ScanProgress.listings,2,'capped discovery results are not double-counted')
 equal(A.ScanProgress.reason,'Unfiltered market reached the result cap','hidden coverage remains partial')
end

local function unansweredMarketCategory()
 local h,A=fixture()
 h.classes={'Trade Goods','Recipe'}
 local recipe=h.lot(h.item(150,'A Recipe','Recipe'),'Cook',1,200)
 assert(A.Show()and A.Query('',0,true))
 equal(h.awaitRequest(1).class,1,'first market category sent')
 h.advance(16.5)
 equal(h.awaitRequest(2).class,2,'unanswered market category is not sent blindly again')
 h.publish({recipe},1);h.advance(1)
 assert(not A.ScanProgress.complete)
 equal(A.ScanProgress.completed,1,'only the answered category is checkpointed')
 assert(A.Query('',0,true))
 equal(h.awaitRequest(3).class,1,'explicit resume retries only the unfinished category')
 h.publish({},0);h.advance(2)
 assert(A.ScanProgress.complete)
 equal(#h.sent,3,'resume skips the completed recipe category')
end

local function repeatedMarketPage()
 local h,A=fixture()
 h.classes={'Trade Goods','Recipe'}
 local ore=h.item(160,'Copper Ore','Trade Goods')
 local recipe=h.lot(h.item(161,'A Recipe','Recipe'),'Cook',1,200)
 local first={h.lot(ore,'Miner',10,100),h.lot(ore,'Second miner',5,60)}
 assert(A.Show()and A.Query('',0,true))
 h.awaitRequest(1);h.publish(first,4)
 equal(h.awaitRequest(2).page,1,'full first page advances the cursor')
 h.publish(first,4);h.advance(16.5)
 equal(h.awaitRequest(3).class,2,'a repeated cache page cannot trap the next category')
 h.publish({recipe},1);h.advance(1)
 assert(not A.ScanProgress.complete)
 equal(A.ScanProgress.listings,3,'a repeated page cannot inflate the result count')
 equal(A.ScanProgress.completed,1,'a repeated page cannot complete its category')
 equal(A.ScanProgress.reason,'Repeated auction page','the rejected page is reported')
end

local function cappedSubclassSharesFirstPage()
 local h,A=fixture()
 h.classes={'Weapons'}
 h.subclasses[1]={'Swords','Axes'}
 MAX_AUCTION_RESULTS=4
 local sword=h.item(170,'Sword','Weapon','Swords')
 local first={h.lot(sword,'First smith',1,100),h.lot(sword,'Second smith',1,120)}
 assert(A.Show()and A.Query('',0,true))
 h.awaitRequest(1);h.publish(first,4)
 equal(h.awaitRequest(2).subclass,1,'split visits the first Browse subclass')
 h.publish(first,4)
 equal(h.awaitRequest(3).page,1,'a subclass can share its first capped page with the parent')
 h.publish({h.lot(sword,'Third smith',1,130),h.lot(sword,'Fourth smith',1,140)},4)
 equal(h.awaitRequest(4).subclass,2,'a capped subclass does not block the next subclass')
 h.publish({},0);h.advance(2)
 assert(not A.ScanProgress.complete)
 equal(A.ScanProgress.listings,4,'only the accessible subclass pages are counted')
 equal(A.ScanProgress.reason,'Result cap reached','shared capped data stays partial')
end

local function nativeResamplingAndFilters()
 local h=fixture(true)
 local item=h.item(51,'Test Cloth')
 local first=h.lot(item,'Seller',2,60)
 h.native(item.name,0,10)
 h.publish({first},1);h.advance(.8)
 assert(h.observed[1].context.complete and not h.observed[1].context.fullItems)
 h.native(item.name,0,10)
 h.publish({first},1);h.advance(.8)
 equal(#h.observed,2,'a newly requested identical page refreshes the quote age')
 h.native('',0,nil,true)
 h.publish({first,h.lot(item,'Second',2,70),h.lot(item,'Third',2,80)},3);h.advance(.8)
 equal(#h.observed[3].rows,3,'native GetAll can return more than a normal page')
 assert(h.observed[3].context.fullItems)
end

local function movingCategoryRestarts()
 local h,A=fixture()
 h.classes={'Trade Goods'}
 local item=h.item(52,'Test Ore','Trade Goods')
 local first={h.lot(item,'Seller',1,90),h.lot(item,'Second',1,100)}
 assert(A.Show()and A.Query('',0,true))
 h.awaitRequest(1);h.publish(first,3)
 equal(h.awaitRequest(2).page,1,'initial category advances')
 h.publish({h.lot(item,'Third',1,110),h.lot(item,'Fourth',1,120)},4)
 h.advance(16)
 equal(h.awaitRequest(3).page,0,'changed totals restart the category at page one')
 h.publish(first,4)
 equal(h.awaitRequest(4).page,1,'restarted category advances')
 h.publish({h.lot(item,'Third',1,110),h.lot(item,'Fourth',1,120)},4);h.advance(1)
 assert(A.ScanProgress.complete)
 equal(A.ScanProgress.pages,2,'discarded page does not double-count progress')
 equal(A.ScanProgress.listings,4,'restarted category counts its new result set')
end

local function partialIdentityAndShoppingTarget()
 local h,A=fixture()
 local item=h.item(53,'Test Club')
 local variant=h.lot(item,'Other variant',1,1)
 variant.link=variant.link:gsub(':0|h',':-69|h')
 local competing=h.lot(item,'Seller',5,100)
 local stock=1
 EpochModsStormscion.MarketPrices.BagCount=function()return stock end
 assert(A.ShowExact({id=item.id,link=item.link,targetStock=4}))
 h.awaitRequest(1);h.publish({variant,competing},2);h.advance(1)
 equal(A.total,1,'exact base-item searches exclude random suffixes')
 A.buyNext:Click()
 assert(A.orderPrompt.message:GetText():find('2 above target',1,true))
 stock=4
 A.orderPrompt.yes:Click()
 equal(#h.bids,0,'arriving materials satisfy the target before confirmation')
 local result
 assert(A.QueuePriceRefresh({item.id},'Test',function(value)result=value end))
 h.awaitRequest(2)
 local unresolved=h.lot(item,nil,1,200)
 h.publish({unresolved},1);h.advance(2)
 assert(result and not result.complete and result.results[1].status=='partial')
 assert(not h.observed[#h.observed].context.fullItems)
 assert(A.ShowExact(item))
 h.awaitRequest(3);h.publish({},0);h.advance(2)
 equal(h.checked[#h.checked].status,'empty','a completed exact buy search records absence')
 equal(h.checked[#h.checked].context.source,'buy','the exact buy search retains its provenance')
 EpochModsStormscion.MarketPrices.Get=function()return {unitPrice=99,coverage='external'}end
 equal(A.GetSellPriceRecord(item.link),nil,'an unverified-age external quote does not fill Sell')
end

passiveBrowse()
nativePageIdentity()
exactBuyAndPurchase()
ownedQuoteAndRefresh()
persistentRecipeWatch()
dailyRecipeWatch()
recipeWatchYieldsToBrowse()
manualRecipeWatch()
watchedScan()
lateCancelledPage()
extendedThrottle()
resumedScanAndCap()
expiredScanCheckpoint()
fullMarketPriorityAndCoverage()
stockMarketSweep()
cappedStockSweep()
unansweredMarketCategory()
repeatedMarketPage()
cappedSubclassSharesFirstPage()
nativeResamplingAndFilters()
movingCategoryRestarts()
partialIdentityAndShoppingTarget()
do
 local h,A=fixture(false)
 local targets={['search:cloth']=5,['search:item48']=2}
 h.settings.shoppingTargets={['']=targets,Other={['search:cloth']=7}}
 local function click(text)
  for _,f in ipairs(h.frames)do
   if f:GetText()==text and f.scripts.OnClick then f:Click();return end
  end
  error(text)
 end
 h.settings.shopping={'Cloth'}
 A.box:SetText('cloth');click('Remove')
 assert(not targets['search:cloth']and h.settings.shoppingTargets.Other['search:cloth']==7)
 for i=1,48 do h.settings.shopping[i]='Item'..i end
 A.box:SetText('Silk');click('Save search')
 assert(#h.settings.shopping==48 and not targets['search:item48'])
end
do
 local h,A=fixture()
 local item=h.item(81,'Medium Leather')
 local first,second=h.lot(item,'Seller A',4,40),h.lot(item,'Seller B',5,60)
 local owned,remembered,completed=0,{},{}
 A.ItemsOwned=function(entry)equal(entry.id,item.id,'shopping target identity');return owned end
 A.RememberPurchase=function(lot)owned=owned+lot.count;remembered[#remembered+1]=lot end
 A.BatchResolved=function(lot,confirmed)completed[#completed+1]={lot,confirmed,A.total}end
 ERR_AUCTION_WON_S='You won an auction for %s'
 assert(A.ShowExact({id=item.id,link=item.link,targetStock=9},4,12))
 h.awaitRequest(1);h.publish({first,second},2);h.advance(.8)
 local bought,remaining=A.results[1],A.results[2]
 A.selected=bought
 local confirmation=assert(A.PreparePurchase(bought))
 assert(A.Purchase(bought,confirmation))
 assert(not A.Purchase(bought,confirmation),'a confirmation is consumed once')
 h.publish({first,second},2);h.advance(1)
 equal(A.total,2,'submitting a bid leaves the results visible')
 equal(#remembered,0,'an unchanged update does not confirm the buyout')
 h.fire('CHAT_MSG_SYSTEM',ERR_AUCTION_WON_S:format('Hardened Leather'),'')
 equal(#remembered,0,'unrelated auction win does not confirm')
 h.fire('CHAT_MSG_SYSTEM',ERR_AUCTION_WON_S:format('|cffffffff'..item.link..'|r'),'')
 equal(#remembered,1,'linked win confirms the submitted stack once')
 equal(remembered[1],bought,'the shopping callback receives the confirmed lot')
 equal(completed[1][3],1,'the batch callback sees the updated results')
 equal(A.results[1],remaining,'only the sold row was removed')
 equal(#h.sent,1,'the buyout does not run another search')
 A.selected=remaining
 assert(A.Purchase(remaining,assert(A.PreparePurchase(remaining))))
 equal(h.bids[2].index,2,'next buyout reuses the verified live index without querying')
 h.fire('UI_INFO_MESSAGE',0,ERR_AUCTION_WON_S:format(item.name))
 equal(owned,4,'a duplicate notice from the other event cannot confirm the next stack')
 h.advance(.3)
 h.fire('UI_INFO_MESSAGE',0,ERR_AUCTION_WON_S:format(item.name))
 equal(owned,9,'only confirmed units count toward the target')
 equal(#completed,2,'the batch receives one callback per confirmation')
 assert(A.status:GetText():find('Shopping target met',1,true))
 equal(#h.sent,1,'repeat purchase sends no full query')
 ERR_AUCTION_WON_S=nil
end

do
 local h,A=fixture()
 local item=h.item(82,'Medium Leather')
 local first,second=h.lot(item,'Seller A',4,40),h.lot(item,'Seller B',5,60)
 local resolved={}
 A.BatchPageReady=function(lot,valid)resolved[#resolved+1]={lot,valid}end
 ERR_AUCTION_HIGHER_BID='There is already a higher bid on that item.'
 assert(A.ShowExact(item))
 h.awaitRequest(1);h.publish({first,second},2);h.advance(.8)
 local stale,remaining=A.results[1],A.results[2]
 A.selected=stale
 assert(A.Purchase(stale,assert(A.PreparePurchase(stale))))
 h.fire('UI_ERROR_MESSAGE',ERR_AUCTION_HIGHER_BID)
 equal(h.awaitRequest(2).page,0,'a stale bid rechecks its server page')
 h.publish({second},1);h.advance(.8)
 equal(A.total,1,'only the confirmed missing listing leaves the results')
 equal(A.results[1],remaining,'the other listing is still displayed')
 assert(not A.CanPurchase(stale)and A.CanPurchase(remaining))
 equal(resolved[1][1],stale,'page readiness identifies the requested stack')
 equal(resolved[1][2],false,'the missing row cannot be confirmed')
 equal(#h.bids,1,'stale page recovery does not resubmit the bid')
 equal(#h.sent,2,'stale page recovery does not start a full search')
 ERR_AUCTION_HIGHER_BID=nil
end

do
 local h,A=fixture()
 local item=h.item(85,'Medium Leather')
 local row=h.lot(item,'Seller',4,40)
 ERR_AUCTION_WON_S='You won an auction for %s'
 assert(A.ShowExact(item))
 h.awaitRequest(1);h.publish({row,row},2);h.advance(.8)
 local first,second=A.results[1],A.results[2]
 A.selected=first
 assert(A.Purchase(first,assert(A.PreparePurchase(first))))
 h.fire('CHAT_MSG_SYSTEM',ERR_AUCTION_WON_S:format(item.name),'')
 equal(A.total,1,'the other identical listing stays displayed')
 A.selected=second
 assert(not A.PreparePurchase(second),'a stale cache cannot distinguish the identical remaining stack')
 equal(h.awaitRequest(2).page,0,'only that listing’s page is queried')
 h.publish({row},1);h.advance(.8)
 equal(#h.bids,1,'a validated replacement page never submits a buyout')
 assert(A.Purchase(second,assert(A.PreparePurchase(second))))
 equal(h.bids[2].index,1,'the second purchase uses the compacted page index')
 equal(#h.sent,2,'an identical listing requires at most its affected page')
 ERR_AUCTION_WON_S=nil
end

do
 local h,A=fixture()
 local item=h.item(83,'Medium Leather')
 local other=h.item(84,'Heavy Leather')
 local row=h.lot(item,'Seller',3,60)
 local remembered,batchResults=0,0
 ERR_AUCTION_WON_S='You won an auction for %s'
 A.RememberPurchase=function(lot)remembered=remembered+lot.count end
 A.BatchResolved=function(_,confirmed)assert(not confirmed);batchResults=batchResults+1 end
 assert(A.ShowExact(item))
 h.awaitRequest(1);h.publish({row},1);h.advance(.8)
 local lot=A.results[1]
 assert(A.ShowExact(item))
 equal(A.results[1],lot,'an explicit refresh retains previous results')
 A.selected=lot
 assert(not A.Purchase(lot),'retained results are disabled while the refresh waits')
 h.awaitRequest(2);h.advance(17)
 equal(h.awaitRequest(3).term,item.name,'a lost query event is retried once')
 h.advance(17)
 assert(not A.busy and not A.CanPurchase(lot))
 equal(A.results[1],lot,'failed refresh leaves the previous results visible')
 assert(A.ShowExact(item))
 h.awaitRequest(4);h.publish({row},1);h.advance(.8)
 lot=A.results[1];A.selected=lot
 assert(A.Purchase(lot,assert(A.PreparePurchase(lot))))
 h.reopen();h.advance(13)
 equal(batchResults,1,'an unconfirmed purchase times out after the auction house closes')
 assert(A.ShowExact(other))
 h.awaitRequest(5);h.publish({h.lot(other,'Other seller',1,50)},1);h.advance(.8)
 h.fire('CHAT_MSG_SYSTEM',ERR_AUCTION_WON_S:format(item.name),'')
 h.fire('UI_INFO_MESSAGE',0,ERR_AUCTION_WON_S:format(item.name))
 equal(remembered,3,'a late receipt after reopening is remembered exactly once')
 equal(batchResults,1,'the late receipt does not finish the batch a second time')
 equal(A.results[1].itemID,other.id,'a late receipt leaves the new search alone')
 ERR_AUCTION_WON_S=nil
end
do
 local h,A=fixture()
 local item=h.item(85,'Medium Leather')
 local first,second=h.lot(item,'Seller A',4,40),h.lot(item,'Seller B',5,60)
 local held,inMail=2,1
 A.ItemsOwned=function()return held+inMail,held,inMail end
 A.RememberPurchase=function(lot)inMail=inMail+lot.count end
 ERR_AUCTION_WON_S='You won an auction for %s'
 local ctrl,shift
 IsControlKeyDown=function()return ctrl end
 IsShiftKeyDown=function()return shift end
 assert(A.ShowExact({id=item.id,link=item.link,targetStock=12}))
 h.awaitRequest(1);h.publish({first,second},2);h.advance(.9)
 assert(A.box.template=='InputBoxTemplate' and A.box.searchIcon)
 assert(StormUIMarketScope.template=='UIDropDownMenuTemplate')
 assert(A.cartSummary:GetText():find('Bags 2 · Mail 1 · Need 9'))
 A.rows[1]:Click();shift=true;A.rows[2]:Click();shift=false
 assert(A.cartSummary:GetText():find('2 stacks · 9 items')and A.buy.enabled and not A.buyNext.enabled)
 ctrl=true;A.rows[1]:Click();assert(A.buy:GetText()=='Buy selected (1)')
 A.rows[1]:Click();ctrl=false
 held=4;A.buy:Click();assert(#h.bids==0 and not A.buy.enabled,'targets are checked again before spending')
 held=2;h.fire('PLAYER_MONEY');A.buy:Click()
 assert(not A.orderPrompt and #h.bids==1 and h.bids[1].copper==40)
 assert(not A.buy.enabled and A.buyNext.enabled and A.buyNext:GetText()=='Stop buying')
 A.buy:Click()
 h.advance(.5);assert(#h.bids==1 and A.total==2,'wait for a receipt')
 h.change({second},1)
 h.fire('CHAT_MSG_SYSTEM',ERR_AUCTION_WON_S:format(item.name))
 h.advance(1);assert(#h.bids==1,'receipts and timers cannot submit a protected buyout')
 assert(A.buy.enabled and A.buy:GetText()=='Buy stack 2/2'and A.status:GetText():find('5 × Medium Leather'))
 A.buy:Click();assert(#h.bids==2 and h.bids[2].index==1 and h.bids[2].copper==60)
 h.fire('CHAT_MSG_SYSTEM',ERR_AUCTION_WON_S:format(item.name));h.advance(.4)
 assert(inMail==10 and #h.sent==1 and A.total==0 and not A.buy.enabled)
 assert(A.cartSummary:GetText():find('Target met') and A.status:GetText():find('Bought 9 items'))
 ctrl=true
 first,second=h.lot(item,'Seller C',3,30),h.lot(item,'Seller D',5,61)
 assert(A.ShowExact(item));h.awaitRequest(2);h.publish({first,second},2);h.advance(1)
 A.rows[1]:Click();A.rows[2]:Click();A.buy:Click()
 assert(A.buyNext:GetText()=='Stop buying')
 A.buyNext:Click();h.fire('CHAT_MSG_SYSTEM',ERR_AUCTION_WON_S:format(item.name));h.advance(.5)
 assert(#h.bids==3 and A.total==1,'stop cancels remaining buyouts')
 assert(A.buy:GetText()=='Buy selected (1)'and A.buy.enabled,'the other marked stack remains available')
 ERR_AUCTION_WON_S,IsControlKeyDown,IsShiftKeyDown=nil,nil,nil
end
do
 local h,A=fixture()
 local item=h.item(86,'Medium Leather')
 local first,skip,last=h.lot(item,'First',2,20),h.lot(item,'Other',2,40),h.lot(item,'Last',2,60)
 ERR_AUCTION_WON_S='You won an auction for %s'
 IsControlKeyDown=function()return true end
 assert(A.ShowExact(item))
 h.awaitRequest(1);h.publish({first,skip},3)
 equal(h.awaitRequest(2).page,1,'search includes the other page')
 h.publish({last},3);h.advance(.9)
 A.SelectResult(A.results[1],1);A.SelectResult(A.results[3],3)
 A.buy:Click()
 equal(h.awaitRequest(3).page,0,'revalidate the first marked page')
 equal(#h.bids,0,'never use an index from the wrong page')
 h.publish({skip,first},3);h.advance(.9)
 assert(#h.bids==0 and A.buy.enabled,'page validation must wait for fresh hardware input')
 A.buy:Click()
 assert(#h.bids==1 and h.bids[1].index==2 and h.bids[1].copper==20)
 h.fire('CHAT_MSG_SYSTEM',ERR_AUCTION_WON_S:format(item.name))
 equal(h.awaitRequest(4).page,1,'revalidate the next marked page')
 h.publish({h.lot(item,'Last',2,90)},3);h.advance(.9)
 assert(#h.bids==1 and not A.search.picked,'a changed price stops the batch and clears the invalid selection')
 assert(A.total==1 and A.results[1].owner=='Other','unmarked stacks stay available')
 ERR_AUCTION_WON_S,IsControlKeyDown=nil,nil
end
do
 local h,A=fixture()
 local item=h.item(2319,'Medium Leather')
 local results={h.lot(item,'Seller',5,150)}
 assert(A.Show('Leather'))
 h.awaitRequest(1);h.publish(results,1);h.advance(.8)
 local summary
 assert(A.QueuePriceRefresh({item},'Shopping',function(result)summary=result end))
 local exact=h.awaitRequest(2)
 equal(exact.term,item.name,'name of the requested material')
 h.publish(results,1);h.advance(2)
 assert(summary and summary.completed==1 and summary.results[1].listings==1,
  'an exact refresh can return the same single page as a broader search')
 assert(A.Query('2319',0))
 equal(h.awaitRequest(3).term,item.name,'a saved numeric ID searches for the item name')
 h.publish(results,1);h.advance(.8)
 equal(A.total,1,'numeric ID returns a purchasable item')
end
do
 local h,A=fixture(false,nil,true)
 local item=h.item(2319,'Medium Leather')
 local posted,fee=0,14
 EpochModsStormscion.MarketPrices.Cut=function()return .05,'AH fee'end
 GetContainerNumSlots=function()return 0 end
 GetAuctionSellItemInfo=function()return item.name,'texture',1,1 end
 GetAuctionSellItemLink=function()return item.link end
 MoneyInputFrame_SetCopper=function(frame,value)frame.copper=value end
 MoneyInputFrame_GetCopper=function(frame)return frame.copper or 0 end
 CalculateAuctionDeposit=function()return fee end
 StartAuction=function(bid,price,duration,size,stacks)
  assert(bid>0 and price>=bid and duration==2 and size==1 and stacks==1)
  posted=posted+1
 end
 A.RequestSellQuote=function()return nil end
 assert(A.Show()and A.SetMode('sell'))
 local post
 for _,widget in ipairs(h.frames)do if widget:GetText()=='Post auctions'then post=widget end end
 assert(post and post:IsVisible()and post.enabled)
 post:Click()
 local prompt=A.orderPrompt
 assert(prompt:IsVisible()and prompt.anchor==post and prompt.message:GetText():find('Post 1 × 1',1,true))
 assert(prompt.prices[3].label:GetText()=='Deposit'and prompt.prices[3].value:GetText()=='14')
 assert(prompt.prices[1].label:GetText()=='Bid per stack'and prompt.prices[2].label:GetText()=='Buyout per stack')
 assert(A.SetMode('buy')and not prompt:IsShown()and not prompt.order)
 local trim=prompt.stormTrim
 A.ConfirmOrder(A.buy,'Buy Medium Leather?',{},function()error('unexpected submission')end,{{'Total price','31'}})
 assert(prompt.stormTrim==trim and prompt.prices[1].value:GetText()=='31'and not prompt.warning:IsShown())
 for i=2,3 do assert(not prompt.prices[i].label:IsShown()and not prompt.prices[i].value:IsShown())end
 prompt.no:Click()
 assert(A.SetMode('sell'))
 post:Click();assert(prompt.prices[3].label:IsShown()and prompt.prices[3].value:IsShown())
 fee=15;prompt.yes:Click()
 equal(posted,0,'changed deposit invalidates the confirmation')
 post:Click();prompt.yes:Click();prompt.yes:Click()
 equal(posted,1,'the current order can be submitted only once')
end
do
 local function sellFixture()
  local bidField={HookScript=function(self,_,callback)self.onChange=callback end}
  StormUIMarketSellBidCopper=bidField
  local h,A=fixture(false,nil,true)
  local item=h.item(2319,'Medium Leather')
  local variant={name=item.name,link=item.link:gsub(':0|h',':-69|h')}
  local other=h.item(4234,'Heavy Leather')
  h.bags,h.pickups,h.posts={},{},{}
  local create=CreateFrame
  CreateFrame=function(kind,name,parent,template)
   local widget=create(kind,name,parent,template)
   if kind=='GameTooltip'then widget.NumLines=function()return 1 end end
   return widget
  end
  h.bags[1]={item=item,count=8}
  local cursor
  GetContainerNumSlots=function(bag)return bag==0 and 5 or 0 end
  GetContainerItemLink=function(_,slot)return h.bags[slot]and h.bags[slot].item.link end
  GetContainerItemInfo=function(_,slot)
   local bag=h.bags[slot]
   if bag then return 'texture',bag.count,bag.locked end
  end
  GetItemInfo=function(link)
   local id=tonumber(link:match('item:(%d+)'))
   local found=h.items[id]
   if found then return found.name,link,1,nil,nil,'Trade Goods',nil,20,nil,nil,10 end
  end
  GetCursorInfo=function()if cursor then return 'item'end end
  ClearCursor=function()cursor=nil end
  PickupContainerItem=function(_,slot)
   assert(not cursor and h.bags[slot]and not h.bags[slot].locked)
   h.pickups[#h.pickups+1]=slot
   cursor=h.bags[slot]
  end
  ClickAuctionSellItemButton=function()
   if h.sell then cursor,h.sell=h.sell,nil
   elseif cursor then
    local total=0
    for _,bag in pairs(h.bags)do if bag.item==cursor.item then total=total+bag.count end end
    h.sell={item=cursor.item,count=cursor.count,total=total}
    cursor=nil
   end
   h.fire('NEW_AUCTION_UPDATE')
  end
  GetAuctionSellItemInfo=function()
   local sell=h.sell
   if sell then return sell.item.name,'texture',sell.count,1,nil,nil,nil,nil,sell.total end
  end
  GetAuctionSellItemLink=function()return h.sell and h.sell.item.link end
  MoneyInputFrame_SetCopper=function(frame,value)frame.copper=value end
  MoneyInputFrame_GetCopper=function(frame)return frame.copper or 0 end
  CalculateAuctionDeposit=function(duration,units)return duration*units end
  StartAuction=function(bid,buyout,duration,size,stacks)
   h.posts[#h.posts+1]={bid=bid,buyout=buyout,duration=duration,size=size,stacks=stacks}
  end
  EpochModsStormscion.MarketPrices.Cut=function()return .05,'AH fee'end
  A.GetSellPriceRecord=function()return nil end
  A.RequestSellQuote=function()return false end
  assert(A.Show()and A.SetMode('sell'))
  local duration,inputs
  for _,widget in ipairs(h.frames)do
   if widget:GetText()=='Post auctions'then h.post=widget end
   if widget:GetText()=='48h'then duration=widget end
  end
  inputs={}
  for _,widget in ipairs(h.frames)do
   if widget.parent==h.post.parent and widget.template=='InputBoxTemplate'then inputs[#inputs+1]=widget end
  end
  h.size,h.stacks=unpack(inputs)
  h.bid,h.buyout=StormUIMarketSellBid,StormUIMarketSellBuyout
  function h.select(quantity,stacks,bid,buyout)
   -- Refresh the bag list before using the same selection entry point as owned auctions.
   h.fire('BAG_UPDATE');h.advance(.05)
   assert(A.sell.StageItem(item.link,quantity))
   h.stacks:SetText(tostring(stacks))
   duration:Click()
   if bid then
    h.bid.copper,h.buyout.copper=bid,buyout
    bidField.onChange(bidField,true)
   end
  end
  function h.submit()
   assert(h.post.enabled and h.post:IsVisible())
   h.post:Click();A.orderPrompt.yes:Click()
  end
  return h,A,item,variant,other
 end

 local h,A,item,variant=sellFixture()
 h.bags[2]={item=item,count=3}
 h.bags[3]={item=variant,count=20}
 h.select(4,2,120,160)
 do
  local hover,pricing,old
  for _,widget in ipairs(h.frames)do
   if widget.parent==h.post.parent and widget.scripts.OnEnter and widget.scripts.OnHide then hover=widget end
  end
  assert(hover,'the selected Sell item has an interactive header')
  old=GameTooltip
  GameTooltip={SetOwner=function(self,owner)self.owner=owner end,IsOwned=function(self,owner)return self.owner==owner end,
   SetHyperlink=function(self,link)self.link=link end,Show=function(self)self.shown=true end,Hide=function(self)self.shown=false end}
  EpochModsStormscion.Disenchant={PriceContext=function(_,link,kind,count,total)pricing={link,kind,count,total}end}
  hover.scripts.OnEnter(hover)
  assert(GameTooltip.owner==hover and GameTooltip.shown and GameTooltip.link==item.link and item.link~=variant.link)
  assert(pricing[1]==item.link and pricing[2]=='Posting'and pricing[3]==4 and pricing[4]==160)
  hover.scripts.OnHide(hover);assert(not GameTooltip.shown)
  GameTooltip=old;EpochModsStormscion.Disenchant=nil
 end
 h.submit()
 h.fire('AUCTION_MULTISELL_UPDATE',1,2);h.advance(.1)
 equal(#h.pickups,1,'a partial batch does not restage')
 h.sell=nil
 h.fire('AUCTION_MULTISELL_UPDATE',2,2);h.fire('NEW_AUCTION_UPDATE');h.advance(.1)
 equal(#h.pickups,1,'a success event waits for the posted units to leave the bags')
 assert(h.post:IsVisible()and not h.post.enabled,'the item form stays visible but cannot post stale stock')
 h.bags[1],h.bags[2]=nil,nil
 h.bags[5]={item=item,count=3,locked=true}
 h.fire('BAG_UPDATE');h.advance(.1)
 equal(#h.pickups,1,'a locked matching stack is left alone')
 h.bags[5].locked=nil
 h.fire('ITEM_LOCK_CHANGED',0,5);h.advance(.1)
 equal(h.pickups[2],5,'restage finds the moved stack by its exact link')
 equal(#h.posts,1,'successful restaging never submits')
 assert(not A.orderPrompt:IsShown()and h.post.enabled)
 equal(h.size:GetText(),'3','the stack size clamps to the remainder')
 equal(h.stacks:GetText(),'1','the stack count clamps to the remainder')
 equal(h.bid.copper,90,'manual bid keeps its unit price on a smaller stack')
 equal(h.buyout.copper,120,'manual buyout keeps its unit price on a smaller stack')
 h.post:Click()
 equal(A.orderPrompt.order.fee,9,'the remainder has a fresh deposit')
 A.orderPrompt.yes:Click()
 equal(h.posts[2].duration,3,'a fresh confirmation keeps the posted duration')
 equal(h.posts[2].size,3,'a fresh confirmation submits the adjusted size')
 h.bags[5],h.sell=nil,nil
 h.fire('AUCTION_OWNED_LIST_UPDATE');h.fire('BAG_UPDATE');h.advance(.1)
 equal(#h.pickups,2,'the final stack never restages another variant of the same item')
 assert(not h.post.enabled and not h.post:IsVisible())

 h,A,item=sellFixture()
 h.select(3,1,1,0);h.post:Click()
 assert(A.orderPrompt.warning:IsShown()and A.orderPrompt.warning:GetText():find('Below vendor value',1,true))
 assert(A.orderPrompt.prices[2].value:GetText()=='None')
 A.orderPrompt.no:Click()
 h.select(3,1,81,0);h.post:Click()
 assert(not A.orderPrompt.warning:IsShown())
 A.orderPrompt.no:Click()

 h,A,item=sellFixture()
 h.select(3,1,81,0);h.submit()
 h.fire('AUCTION_OWNED_LIST_UPDATE');h.advance(.1)
 assert(A.sell.posting,'an owned-list event alone is insufficient while the old quantity is present')
 h.bags[1].count=5
 h.sell.count,h.sell.total=5,5
 h.fire('NEW_AUCTION_UPDATE');h.advance(.1)
 assert(not A.sell.posting and h.post.enabled)
 equal(#h.pickups,1,'a matching remainder already in the sell slot needs no pickup')
 equal(h.size:GetText(),'3','a stack size that still fits is preserved')
 equal(h.stacks:GetText(),'1','the requested stack count is preserved when more are available')
 equal(h.bid.copper,81,'an unchanged size preserves the manual bid')
 equal(h.buyout.copper,0,'restaging preserves an optional zero buyout')
 equal(#h.posts,1,'a retained sell slot never submits')

 local function delayedSale()
  local sale,auction,leather,_,other=sellFixture()
  sale.bags[2]={item=other,count=4}
  sale.select(4,1);sale.submit()
  sale.sell=nil
  sale.fire('AUCTION_OWNED_LIST_UPDATE');sale.advance(.1)
  equal(#sale.pickups,1,'the single-stack path also waits for inventory')
  return sale,auction,leather,other
 end
 local other
 h,A,item=delayedSale()
 local getCursor=GetCursorInfo
 GetCursorInfo=function()return 'item'end
 h.bags[1].count=3
 h.fire('BAG_UPDATE');h.advance(.1)
 equal(#h.pickups,1,'restaging waits for the occupied cursor')
 GetCursorInfo=getCursor
 GetMoney=function()return 0 end
 h.fire('CURSOR_UPDATE');h.advance(.1)
 equal(h.sell.item,item,'clearing the cursor restages the remaining item')
 equal(h.buyout.copper,38,'automatic pricing is recalculated for the remainder')
 assert(h.post:IsVisible()and not h.post.enabled,'restaging checks the deposit against current funds')
 equal(#h.posts,1,'a deferred single-stack restage never submits')

 h,A,item,other=delayedSale()
 assert(A.sell.StageItem(other.link,1))
 h.bags[1].count=4
 h.fire('BAG_UPDATE');h.advance(.1)
 equal(h.sell.item,other,'a different selection cancels delayed restaging')
 equal(#h.pickups,2,'the bag update leaves the manually selected item alone')
 equal(#h.posts,1,'changing the selection does not submit')

 h,A,item,other=delayedSale()
 h.sell={item=other,count=4,total=4}
 h.fire('NEW_AUCTION_UPDATE')
 h.bags[1].count=4
 h.fire('BAG_UPDATE');h.advance(.1)
 equal(h.sell.item,other,'a native sell slot selection takes precedence')
 equal(#h.pickups,1,'restaging leaves a native selection alone')
 assert(h.post.enabled)

 for _,stop in ipairs({'failure','timeout','close','close while posting','hide','expired'})do
  if stop=='close'or stop=='hide'or stop=='expired'then
   h,A,item=delayedSale()
   if stop=='close'then h.reopen()
   elseif stop=='hide'then assert(A.SetMode('buy')and A.SetMode('sell'))
   else h.advance(6)end
  else
   h,A,item=sellFixture()
   h.select(3,2);h.submit()
   h.fire('AUCTION_MULTISELL_UPDATE',1,2)
   h.sell=nil
   if stop=='failure'then h.fire('AUCTION_MULTISELL_FAILURE')
   elseif stop=='close while posting'then h.reopen();h.fire('AUCTION_MULTISELL_UPDATE',2,2)
   else h.advance(31)end
  end
  h.bags[1].count=4
  h.fire('BAG_UPDATE');h.fire('NEW_AUCTION_UPDATE');h.advance(.1)
  equal(#h.pickups,1,stop..' cancels restaging')
  equal(#h.posts,1,stop..' never submits again')
  assert(not A.sell.posting and not h.post.enabled)
 end
end
print('Auction coordinator tests passed')
