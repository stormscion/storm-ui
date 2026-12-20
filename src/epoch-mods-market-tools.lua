do
local E=EpochModsStormscion
local A,P,J=E.AuctionHouse,E.MarketPrices,E.MarketJournal
local C=E.CPA
if not A or not P or not C then return end
local U
local floor,max=math.floor,math.max
local RECENT=2*3600
local function money(value)
 if not value or value<=0 then return '—' end
 return GetCoinTextureString and GetCoinTextureString(floor(value+.5),12) or tostring(floor(value+.5))
end

local function tooltip(row)
 if row.entry and row.entry.link then
  GameTooltip:SetOwner(row,'ANCHOR_RIGHT')
  GameTooltip:SetHyperlink(row.entry.link)
  GameTooltip:Show()
 end
end

local function tablePanel(parent,anchor,columns,selectRow,top,base)
 local panel=CreateFrame('Frame',nil,parent)
 if anchor then panel:SetAllPoints(anchor) else panel:SetAllPoints(parent) end
 panel:EnableMouse(true)
 panel:Hide()
 local card=A.Inset(panel)
 card:SetPoint('TOPLEFT',panel,'TOPLEFT',9,-8)
 card:SetPoint('BOTTOMRIGHT',panel,'BOTTOMRIGHT',-9,4)
 local rows,offset={},0
 local number=base or 12
 local header=top or 46
 for _,column in ipairs(columns) do
  U.Text(card,column[1],column[2],-header,11,column[3]):SetTextColor(.96,.81,.51)
 end
 U.Divider(card,'TOP',-header-16,12,.6)
 local status=U.Text(card,'',0,0,10,670)
 status:ClearAllPoints()
 status:SetPoint('BOTTOMLEFT',card,'BOTTOMLEFT',14,41)
 panel.card,panel.status=card,status
 for i=1,number do
  local row=CreateFrame('Button',nil,card)
  local y=-header-21-(i-1)*22
  row:SetPoint('TOPLEFT',card,'TOPLEFT',12,y)
  row:SetPoint('TOPRIGHT',card,'TOPRIGHT',-12,y)
  row:SetHeight(22)
  row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]],'ADD')
  row.mark=row:CreateTexture(nil,'BACKGROUND')
  row.mark:SetAllPoints()
  row.mark:SetTexture([[Interface\Buttons\WHITE8X8]])
  row.mark:SetVertexColor(.78,.56,.24,.24)
  row.icon=row:CreateTexture(nil,'ARTWORK')
  row.icon:SetSize(17,17)
  row.icon:SetPoint('LEFT',4,0)
  row.cells={}
  for n,column in ipairs(columns) do
   local x=column[2]-12+(n==1 and 24 or 0)
   row.cells[n]=U.Text(row,'',x,-4,11,column[3]-(n==1 and 24 or 0))
  end
  row:SetScript('OnEnter',tooltip)
  row:SetScript('OnLeave',GameTooltip_Hide)
  row:SetScript('OnClick',function(self) if self.entry and selectRow then selectRow(self.entry) end end)
  row:Hide()
  rows[i]=row
 end
 local data,render,selected={},nil,nil
 function panel.Draw(entries,formatter,selection,reset)
  data,render,selected=entries,formatter,selection
  local slots=max(0,math.min(number,floor((card:GetHeight()-header-75)/22)))
  offset=math.min(offset,max(0,#data-slots))
  if reset then offset=0 end
  for i,row in ipairs(rows) do
   local entry=i<=slots and data[offset+i]
   row.entry=entry or nil
   if entry then
    local values={render(entry)}
    for j,cell in ipairs(row.cells) do cell:SetText(values[j] or '') end
    local icon=entry.texture or (GetItemIcon and GetItemIcon(entry.link or entry.id or 0))
    row.icon:SetTexture(icon)
    if selection==entry then row.mark:Show() else row.mark:Hide() end
    row:Show()
   else row:Hide() end
  end
 end
 local function scroll(_,delta)
  offset=max(0,offset-3*delta)
  if render then panel.Draw(data,render,selected) end
 end
 card:EnableMouseWheel(true)
 card:SetScript('OnMouseWheel',scroll)
 for _,row in ipairs(rows) do row:EnableMouseWheel(true);row:SetScript('OnMouseWheel',scroll) end
 return panel
end

local function button(panel,label,width,x,y,action)
 local control=U.Button(panel.card,label,width,action)
 control:ClearAllPoints()
 control:SetPoint('BOTTOMLEFT',panel.card,'BOTTOMLEFT',x,y)
 return control
end

local function topText(panel,text,x,w)
 return U.Text(panel.card,text,x,-12,11,w)
end

local function edit(panel,placeholder,width,x,y,onChange,numeric)
 local box=U.EditBox(panel.card,width,23)
 box:SetPoint('TOPLEFT',x,y)
 box:SetMaxLetters(numeric and 10 or 64)
 box:SetTextInsets(7,6,0,0)
 if numeric then box:SetNumeric(true) end
 E.UISearch.Attach(box,{placeholder=placeholder,placeholderX=7,onChange=onChange})
 return box
end

local function bagCount(entry)
 if P.BagCount then return P.BagCount(entry) end
 if GetItemCount then return GetItemCount(entry.id or entry.name,false) end
 return 0
end

local function targetCount(value)
 value=tonumber(value)
 if value and value>0 and value<math.huge then return math.min(999999,math.ceil(value)) end
end

local function prepare(items,targets)
 local result,seen={},{}
 for _,item in ipairs(items or {}) do
  local key,id,suffix=P.Key(item)
  local name,link=type(item)=='table' and item.name,type(item)=='table' and item.link
  if type(item)=='string' then
   if item:find('item:',1,true) then link=item elseif not id then name=item end
  end
  if not id and name then
   local cached,cachedLink=GetItemInfo(name)
   if cached and cached:lower()==name:lower() and cachedLink then key,id,suffix=P.Key(cachedLink);link=cachedLink end
  end
  if id then
   local cached,cachedLink=GetItemInfo(link or id)
   name=link and link:match('|h%[(.-)%]|h') or cached or name
   link=link or cachedLink
  end
  if key then
   local entry=seen[key]
   if not entry then
    local targetKey=type(item)=='string' and 'search:'..item:lower() or key
    entry={id=id,link=link,name=name or (id and ('Item '..id)) or key,key=key,suffix=suffix,targetKey=targetKey,
     classified=id~=nil or name~=nil,savedValue=item}
    seen[key]=entry
    result[#result+1]=entry
   end
   local quantity=type(item)=='table' and targetCount(item.quantity or item.count)
   local target=type(item)=='table' and targetCount(item.targetStock) or targets and targets[entry.targetKey]
   if target then entry.targetStock=max(entry.targetStock or 0,target) end
   if quantity then
    entry.quantity=(entry.quantity or 0)+quantity
    if not target then
     entry.targetStock=(entry.targetStock or (bagCount(entry) or 0))+quantity
    end
   end
  end
 end
 return result
end

local function shoppingPanel(parent,anchor)
 local panel,heading,selected,filter,target,minQty,maxPrice,browseButton,refresh,applyTarget,remove,fetching
 local items,label={},'Shopping'
 local function format(entry)
  local stock,quote=entry.stock,entry.quote
  local need=entry.targetStock and (entry.need==0 and 'Ready' or entry.need..' needed') or '—'
  local price=quote and money(quote.unitPrice) or '—'
  local status=quote and (quote.status=='empty' and 'None at last check' or quote.status=='no_buyout' and 'No buyouts'
   or quote.status=='pending' and 'Checking…' or quote.status=='stale' and 'Stale'
   or quote.coverage or quote.status) or 'Unpriced'
  return entry.name,need,stock and tostring(stock) or '—',price,status
 end
 local function syncTarget()
  target:SetText(selected and selected.targetStock and tostring(selected.targetStock) or '')
 end
 local function draw(reset)
  local needle=filter:GetText():lower()
  local visible,needed,unpriced,total={},0,0,0
  local selectedVisible
  for _,entry in ipairs(items) do
   if entry.id and entry.name=='Item '..entry.id then
    local name,link=GetItemInfo(entry.link or entry.id)
    if name then entry.name,entry.link=name,entry.link or link end
   end
   entry.stock=bagCount(entry)
   entry.need=entry.targetStock and max(0,entry.targetStock-(entry.stock or 0))
   entry.quote=P.Get(entry,RECENT)
   if entry.need and entry.need>0 then
    needed=needed+1
    if entry.quote and entry.quote.unitPrice then total=total+entry.need*entry.quote.unitPrice else unpriced=unpriced+1 end
   end
   if entry.name:lower():find(needle,1,true) then
    visible[#visible+1]=entry
    if selected==entry then selectedVisible=true end
   end
  end
  if not selectedVisible and selected~=visible[1] then selected=visible[1];syncTarget() end
  if selected and selected.classified and selected.need~=0 then browseButton:Enable() else browseButton:Disable() end
  if selected then applyTarget:Enable();remove:Enable() else applyTarget:Disable();remove:Disable() end
  local summary=#items==0 and 'This list is empty.' or ('%d items'):format(#items)
  if needed>0 then
   summary=summary..(' · %d still needed'):format(needed)
   if total>0 then summary=summary..' · '..(unpriced>0 and 'Priced subtotal ' or 'Est. remaining ')..money(total) end
   if unpriced>0 then summary=summary..(' · %d unpriced'):format(unpriced) end
  end
  heading:SetText(label..'  ·  '..summary)
  panel.Draw(visible,format,selected,reset)
 end
 local function selectEntry(entry)
  selected=entry
  syncTarget()
  draw()
 end
 panel=tablePanel(parent,anchor,{{'Item',18,249},{'Shopping qty',276,106},{'In bags',387,78},
  {'Unit estimate',474,111},{'Coverage',598,119}},selectEntry,74,11)
 heading=topText(panel,'Shopping',18,530)
 local function listNames(self)
  local cfg=E.Settings('auctions')
  local names={}
  for name in pairs(cfg.lists or {}) do names[#names+1]=name end
  table.sort(names)
  local options={{value=false,label='Favorites'}}
  for _,name in ipairs(names) do options[#options+1]={value=name,label=name} end
  E.ResourceChoiceMenu(self,options,A.listName or false,function(name)
   A.listName=name or nil
   A.shoppingRequest=nil
   panel.Restore()
  end)
 end
 local lists=U.Dropdown(panel.card,'Saved lists',133,listNames)
 lists:SetPoint('TOPRIGHT',panel.card,'TOPRIGHT',-14,-8)
 filter=edit(panel,'Filter this list',152,18,-37,function() if filter then draw(true) end end)
 target=edit(panel,'Target in bags',110,178,-37,nil,true)
 minQty=edit(panel,'Min stack qty',120,397,-37,nil,true)
 maxPrice=edit(panel,'Max copper / item',142,525,-37,nil,true)
 U.Tip(minQty,'Only show listings with at least this many items per stack.')
 U.Tip(maxPrice,'Filter by maximum copper per item. Leave blank for any price.')
 local function browse()
  if not selected or not selected.classified or not A.ShowExact then return end
  if selected.targetStock and (bagCount(selected) or 0)>=selected.targetStock then draw();return end
  local minimum=tonumber(minQty:GetText())
  local ceiling=tonumber(maxPrice:GetText())
  if not A.ShowExact(selected,minimum,ceiling,selected.name) then
   panel.status:SetText('Open the auction house to find stacks.')
  end
 end
 browseButton=button(panel,'Find stacks',105,14,9,browse)
 refresh=button(panel,'Refresh prices',116,129,9,function()
  if fetching then
   if A.CancelPriceRefresh then A.CancelPriceRefresh() end
   return
  end
  if #items==0 then return end
  local accepted,reason
  local wanted={}
  for _,entry in ipairs(items) do if entry.need~=0 then wanted[#wanted+1]=entry end end
  if #wanted==0 then panel.status:SetText('All targets are in your bags.');return end
  if A.QueuePriceRefresh then accepted,reason=A.QueuePriceRefresh(wanted,label,function(result)
   fetching=nil
   refresh:SetText('Refresh prices')
   local message=type(result)=='table' and (result.reason or ('Checked %d of %d items.'):format(result.completed,result.total))
   panel.status:SetText(message or 'Price refresh finished. Each row shows its coverage.')
   draw()
  end) end
  fetching=accepted
  if fetching then refresh:SetText('Stop refresh') end
  panel.status:SetText(accepted and 'Refreshing exact items…' or reason or 'Open the auction house to refresh prices.')
 end)
 local function targetMap()
  local cfg=E.Settings('auctions')
  cfg.shoppingTargets=cfg.shoppingTargets or {}
  local key=A.listName or ''
  cfg.shoppingTargets[key]=cfg.shoppingTargets[key] or {}
  return cfg.shoppingTargets[key]
 end
 local function setTarget()
  if not selected then return end
  local count=targetCount(target:GetText())
  selected.targetStock=count
  if not panel.request then targetMap()[selected.targetKey]=count end
  syncTarget();draw()
 end
 applyTarget=U.Button(panel.card,'Set target',92,setTarget)
 applyTarget:SetPoint('TOPLEFT',panel.card,'TOPLEFT',296,-37)
 target:SetScript('OnEnterPressed',setTarget)
 U.Tip(target,'Set the total you want in your bags. Clear the field to remove the target.')
 remove=button(panel,'Remove item',102,255,9,function()
  if not selected then return end
  if not panel.request then
   local cfg=E.Settings('auctions')
   local list=A.listName and cfg.lists[A.listName] or cfg.shopping
   for i=#list,1,-1 do if list[i]==selected.savedValue then table.remove(list,i) end end
   targetMap()[selected.targetKey]=nil
  end
  for i,entry in ipairs(items) do if entry==selected then table.remove(items,i);break end end
  selected=nil;syncTarget();draw()
 end)
 panel:SetScript('OnEvent',function(self)
  self:SetScript('OnUpdate',function()
   self:SetScript('OnUpdate',nil)
   draw()
  end)
 end)
 panel:SetScript('OnShow',function(self)
  self:RegisterEvent('BAG_UPDATE')
  self:RegisterEvent('GET_ITEM_INFO_RECEIVED')
  P.Subscribe(panel,function() draw() end)
  draw()
 end)
 panel:SetScript('OnHide',function(self)
  self:UnregisterAllEvents()
  self:SetScript('OnUpdate',nil)
  P.Unsubscribe(panel)
 end)
 function panel.Set(source,title,prepared,targets)
  if fetching and A.CancelPriceRefresh then A.CancelPriceRefresh() end
  label,items=title or 'Shopping',prepared and source or prepare(source,targets)
  selected=items[1]
  filter:SetText('');minQty:SetText('');maxPrice:SetText('');syncTarget()
  if #items>0 then refresh:Enable() else refresh:Disable() end
  panel.status:SetText(#items>0 and 'Auctions sell by whole stack. Check the quantity before buying.' or 'This list is empty.')
  draw(true)
 end
 function panel.Restore()
  local request=A.shoppingRequest
  if request then
   if panel.request~=request then panel.Set(request.items,request.label,true) end
   panel.request=request
   return
  end
  local name=A.listName or false
  local cfg=E.Settings('auctions')
  local source=name and cfg.lists[name] or cfg.shopping
  local signature=type(source)=='table' and table.concat(source,'\31') or ''
  if panel.request or panel.listName~=name or panel.signature~=signature or panel.config~=cfg then
   panel.Set(source,name or 'Favorites',false,cfg.shoppingTargets and cfg.shoppingTargets[name or ''])
   panel.listName,panel.signature,panel.config=name,signature,cfg
  end
  panel.request=nil
 end
 return panel
end

local function ownedLot(i)
 local name,texture,count,quality,_,_,minBid,_,buyout,bid,bidder,_,status=GetAuctionItemInfo('owner',i)
 if not name or not count or count<=0 or status==1 then return end
 return {index=i,name=name,texture=texture,count=count,quality=quality,minBid=minBid,price=buyout or 0,
  bid=bid,bidder=bidder,link=GetAuctionItemLink('owner',i),duration=GetAuctionItemTimeLeft and GetAuctionItemTimeLeft('owner',i)}
end

local function ownedPanel(parent,anchor)
 local panel,selection,redraw,cancel,compare,repost,offsetAll,total,pageLabel
 local page=0
 local selectedQuotes={}
 local request,cancelling
 local function selectEntry(lot)
  selection=lot
  redraw()
 end
 panel=tablePanel(parent,anchor,{{'Item',18,247},{'Qty',276,36},{'Buyout',324,108},
  {'Competitor / item',440,135},{'Status',586,130}},selectEntry,45)
 topText(panel,'Active listings',18,170)
 pageLabel=topText(panel,'',212,283)
 local prev=U.Button(panel.card,'Previous',73,function()
  if page>0 and GetOwnerAuctionItems then page=page-1;GetOwnerAuctionItems(page) end
 end)
 prev:SetPoint('TOPRIGHT',panel.card,'TOPRIGHT',-90,-7)
 local nextPage=U.Button(panel.card,'Next',65,function()
  if GetOwnerAuctionItems and total and (page+1)*(NUM_AUCTION_ITEMS_PER_PAGE or 50)<total then
   page=page+1;GetOwnerAuctionItems(page)
  end
 end)
 nextPage:SetPoint('TOPRIGHT',panel.card,'TOPRIGHT',-14,-7)
 local function state(lot)
  local key=P.Key(lot.link)
  local quote=key and selectedQuotes[key]
  if quote and GetTime()-quote.time>1200 then quote=nil end
  local undercut=quote and quote.price and lot.price>0 and quote.price<lot.price/lot.count
  return lot.name,tostring(lot.count),money(lot.price),money(quote and quote.price),
   quote and (undercut and 'Undercut' or quote.price and 'Competitive' or 'No buyouts') or 'Unchecked'
 end
 local function buttons()
  if selection and selection.link and not request and not cancelling then cancel:Enable();compare:Enable();repost:Enable()
  else cancel:Disable();compare:Disable();repost:Disable() end
 end
 redraw=function()
  panel.Draw(offsetAll or {},state,selection)
  buttons()
 end
 local function refresh()
  local count
  count,total=GetNumAuctionItems('owner')
  offsetAll={}
  selection=nil
  cancelling=nil
  panel:SetScript('OnUpdate',nil)
  for i=1,count or 0 do
   local lot=ownedLot(i)
   if lot then offsetAll[#offsetAll+1]=lot end
  end
  pageLabel:SetText(('%d listings  ·  Page %d'):format(total or count or 0,page+1))
  if page>0 then prev:Enable() else prev:Disable() end
  if (page+1)*(NUM_AUCTION_ITEMS_PER_PAGE or 50)<(total or 0) then nextPage:Enable() else nextPage:Disable() end
  redraw()
 end
 local confirm='STORM_UI_MARKET_CANCEL'
 StaticPopupDialogs[confirm]={text='Cancel %s?',button1=YES,button2=NO,timeout=0,hideOnEscape=1,
  OnAccept=function(_,lot)
   if not (lot and panel:IsVisible() and selection==lot and not cancelling) then return end
   local live=ownedLot(lot.index)
   if not live or live.link~=lot.link or live.count~=lot.count or live.price~=lot.price or
    live.minBid~=lot.minBid or live.bid~=lot.bid or live.bidder~=lot.bidder then
    panel.status:SetText('The listing changed. Select it again.')
    refresh()
    return
   end
   cancelling=GetTime()+8
   buttons()
   panel:SetScript('OnUpdate',function()
    if GetTime()<cancelling then return end
    refresh()
    panel.status:SetText('Cancellation status unknown. Check the current listing before retrying.')
   end)
   panel.status:SetText('Cancellation requested. Check your mail once the listing clears.')
   CancelAuction(lot.index)
  end}
 cancel=button(panel,'Cancel auction',108,14,9,function()
  if selection and selection.link then
   StaticPopup_Show(confirm,selection.name..' ×'..selection.count,nil,selection)
  end
 end)
 compare=button(panel,'Check competition',143,130,9,function()
  local lot=selection
  if not lot or not lot.link or not A.RequestSellQuote then return end
  request=A.RequestSellQuote(lot.name,lot.link,function(result)
   request=nil
   if not panel:IsVisible() then return end
   local key=P.Key(lot.link)
   local quote=result.lowestOffer or result.lowest
   if not result.complete or not result.priced then
    panel.status:SetText('Comparison incomplete. Try again when the house is idle.')
   elseif key then
    selectedQuotes[key]={price=quote and quote.buyout/quote.count,time=GetTime()}
    panel.status:SetText('Comparison refreshed. Status excludes your own auctions.')
   end
   redraw()
  end)
  panel.status:SetText(request and 'Checking competitor stacks…' or 'The auction house is busy.')
  buttons()
 end)
 repost=button(panel,'Stage another stack',149,281,9,function()
  local lot=selection
  if not (lot and lot.link and A.sell and A.sell.StageItem) then return end
  A.SetMode('sell')
  A.sell.StageItem(lot.link,lot.count)
 end)
 U.Tip(repost,'Stage a stack of this item already in your bags. Retrieve canceled or expired auctions from your mailbox first.')
 panel:SetScript('OnEvent',refresh)
 panel:SetScript('OnShow',function(self)
  page=0
  self:RegisterEvent('AUCTION_OWNED_LIST_UPDATE')
  if GetOwnerAuctionItems then GetOwnerAuctionItems(page) end
  refresh()
 end)
 panel:SetScript('OnHide',function(self)
  self:UnregisterAllEvents()
  self:SetScript('OnUpdate',nil)
  cancelling=nil
  StaticPopup_Hide(confirm)
  if request and A.CancelSellQuote then A.CancelSellQuote();request=nil end
 end)
 return panel
end

local function pricesPanel(parent,anchor,inMarket)
 local draw,panel,query,selected,historyButton,refreshButton,deButton,autoButton,watchButton,which
 local refreshStatus
 which='Market estimates'
 local function selectEntry(entry) selected=entry;draw() end
 panel=tablePanel(parent,anchor,{{'Item',18,253},{'Price',282,129},{'Source',425,145},{'Seen',587,125}},selectEntry,45)
 query=edit(panel,'Filter items',225,18,-7,function() selected=nil;refreshStatus=nil;if draw then draw(true) end end)
 local modes=U.Dropdown(panel.card,which,154,function(self)
  E.ResourceChoiceMenu(self,{{label='Market estimates',value='Market estimates'},
   {label='My auction activity',value='My auction activity'}},which,function(value)
   which=value
   self:SetText(value)
   selected=nil
   refreshStatus=nil
   draw(true)
  end)
 end)
 modes:SetPoint('TOPRIGHT',panel.card,'TOPRIGHT',-14,-7)
 local function format(row)
  local seen=date('%b %d',row.time or row.checkedAt or time())
  if row.kind then
   local name=row.name..(row.count and (' ×'..row.count) or '')
   return name,money(row.kind=='Sold' and row.net or row.gross),row.kind,seen
  end
  local status=row.noSupply or row.status
  if status=='empty' or status=='no_buyout' then
   return row.name,'—',status=='empty' and 'None at last check' or 'No buyouts at last check',
    date('%b %d',row.lastCompleteAt or row.checkedAt or time())
  end
  local source=row.source or status
  if row.coverage=='partial' and row.source then source=source..' · partial' end
  return row.name,money(row.unitPrice),source,seen
 end
 draw=function(reset)
  local phrase=query:GetText()
  local data=which=='Market estimates' and P.Find(phrase) or J and J.Find(phrase) or {}
  panel.Draw(data,format,selected,reset)
  if selected and selected.history and #selected.history>0 then historyButton:Enable() else historyButton:Disable() end
  if refreshButton then
   if selected and not selected.kind then refreshButton:Enable() else refreshButton:Disable() end
  end
  if deButton then deButton:SetText(selected and selected.link and 'Refresh item DE prices' or 'Refresh bag DE prices') end
  local message=which=='Market estimates' and 'Listing estimates per item · Select a row to see its daily history.'
   or 'Completed auction mail · Sold amounts show proceeds after fees.'
  if #data==0 then message='Nothing recorded for this filter.' end
  panel.status:SetText(refreshStatus or message)
 end
 historyButton=button(panel,'Daily history',104,14,9,function(self)
  if not selected or not selected.history then return end
  local options={}
  for i,record in ipairs(selected.history) do
   options[i]={value=i,label=('%s   %s   %s'):format(date('%b %d',record.time),money(record.price),record.coverage or '')}
  end
  if #options>0 then E.ResourceChoiceMenu(self,options,nil,function() end) end
 end)
 local function updated(result)
  local message=type(result)=='table' and (result.reason or ('Checked %d of %d items.'):format(result.completed,result.total))
  refreshStatus=message or 'Price refresh finished.'
  draw()
 end
 local function updateWatchControls()
  local auto=A.RecipePriceAutoRefresh()
  autoButton:SetText(auto and 'Auto refresh: On' or 'Auto refresh: Off')
  if auto then watchButton:Hide() else watchButton:Show() end
 end
 if inMarket then
  refreshButton=button(panel,'Refresh item',102,127,9,function()
   if not selected or selected.kind then return end
   local ok,reason=A.QueuePriceRefresh({selected},selected.name,updated)
   refreshStatus=ok and 'Refreshing item…' or reason or 'Price refresh unavailable.'
   panel.status:SetText(refreshStatus)
  end)
  deButton=button(panel,'Refresh bag DE prices',172,238,9,function()
   local D=E.Disenchant
   if not D then refreshStatus='Disenchant data unavailable.';panel.status:SetText(refreshStatus);return end
   local items=selected and selected.link and {selected.link} or D.BagItems()
   local ok,reason=D.QueueMaterialRefresh(items,nil,updated)
   refreshStatus=ok and 'Refreshing disenchant materials…' or reason or 'Price refresh unavailable.'
   panel.status:SetText(refreshStatus)
  end)
  U.Tip(deButton,'Refresh only the materials from the selected item. With no selection, check the equipment in your bags.')
  autoButton=button(panel,'',140,419,9,function()
   A.RecipePriceAutoRefresh(not A.RecipePriceAutoRefresh())
   updateWatchControls()
  end)
  U.Tip(autoButton,'At the auction house, check only recipe items without a completed check in the last 24 hours.')
  watchButton=button(panel,'Refresh watched',143,568,9,function()
   local ok,reason=A.RefreshRecipePrices(updated)
   refreshStatus=ok and 'Refreshing tracked recipe prices…' or reason or 'Price refresh unavailable.'
   panel.status:SetText(refreshStatus)
  end)
  U.Tip(watchButton,'Check prices for all tracked recipe items.')
 end
 panel:SetScript('OnShow',function(self)
  self:RegisterEvent('MAIL_INBOX_UPDATE')
  P.Subscribe(panel,function() draw() end)
  if autoButton then updateWatchControls() end
  draw(true)
 end)
 panel:SetScript('OnEvent',function() if which=='My auction activity' then draw() end end)
 panel:SetScript('OnHide',function(self) self:UnregisterAllEvents();P.Unsubscribe(panel);selected=nil;refreshStatus=nil end)
 return panel
end

local function offline()
 U=U or E.ResourceConfigUI
 if not U then return end
 local frame=A.priceWindow
 if frame then
  if frame:IsShown() then frame:Hide() else frame:Show() end
  return
 end
 frame=CreateFrame('Frame','StormUIPriceHistory',UIParent)
 A.priceWindow=frame
 frame:SetSize(753,422)
 frame:SetPoint('CENTER')
 frame:SetFrameStrata('DIALOG')
 frame:SetClampedToScreen(true)
 frame:SetMovable(true)
 frame:EnableMouse(true)
 frame:RegisterForDrag('LeftButton')
 frame:SetScript('OnDragStart',frame.StartMoving)
 frame:SetScript('OnDragStop',frame.StopMovingOrSizing)
 if C.SetBagPanelAppearance then C.SetBagPanelAppearance(frame) end
 local close=CreateFrame('Button',nil,frame,'UIPanelCloseButton')
 close:SetPoint('TOPRIGHT',-5,-4)
 U.Text(frame,'Auction price history',19,-13,13,285)
 local anchor=CreateFrame('Frame',nil,frame)
 anchor:SetPoint('TOPLEFT',3,-27)
 anchor:SetPoint('BOTTOMRIGHT',-3,5)
 pricesPanel(frame,anchor):Show()
 if UISpecialFrames then table.insert(UISpecialFrames,'StormUIPriceHistory') end
 frame:Show()
end

function A.BuildMarketExtras(parent,anchor)
 U=E.ResourceConfigUI
 if not U or A.extraPanels then return end
 A.extraPanels={shopping=shoppingPanel(parent,anchor),owned=ownedPanel(parent,anchor),prices=pricesPanel(parent,anchor,true)}
 A.extraModes={}
 local previous
 for _,tab in ipairs({{'shopping','Shopping',93},{'owned','My auctions',105},{'prices','Prices',76}}) do
  local mode,title,width=tab[1],tab[2],tab[3]
  local control=U.Button(parent,title,width,function()
   if mode=='shopping' then A.extraPanels.shopping.Restore() end
   A.SetMode(mode)
  end)
  if previous then control:SetPoint('LEFT',previous,'RIGHT',5,0)
  else control:SetPoint('TOPLEFT',parent,'TOPLEFT',23,-38) end
  previous=control
  A.extraModes[mode]=control
 end
end

function A.OpenShoppingItems(items,label)
 if not E.ModuleEnabled('auctions') then return false,'Enable Auction House in Storm UI to use recipe shopping.' end
 local prepared=prepare(items)
 if #prepared==0 then return false,'There are no items to add to Shopping.' end
 A.shoppingRequest={items=prepared,label=label}
 if A.Show and A.Show() and A.extraPanels and A.SetMode then
  if A.SetMode('shopping') then
   A.extraPanels.shopping.Restore()
   return true
  end
 end
 return true,'Saved for Market → Shopping on your next auction visit.'
end

SLASH_STORMUIMARKET1='/stormmarket'
SlashCmdList.STORMUIMARKET=function()
 if E.ModuleEnabled('auctions') then offline() end
end

local schema=C.schemas and C.schemas.auctions
if schema then
 schema.sections[#schema.sections+1]={id='market_sources',title='Prices and fees',fields={
  {type='toggle',key='useAuctionator',label='Use Auctionator prices when available',default=true,
   tooltip='Uses the other addon’s stored quote when Storm UI has no current estimate.'},
  {type='select',key='houseType',label='Auction house fallback',default=1,
   options={'Faction house','Neutral house','Shared house'},tooltip='Used when the client cannot identify the auction house. Each house keeps a separate price history.'},
  {type='range',key='auctionCut',label='Auction fee override (%)',min=0,max=100,step=1,default=0,
   tooltip='Enter 0 to estimate the fee from the auction house type.'},
  {type='action',label='Open price history',method=offline},
 }}
end
end
