-- Native 3.3.5 auction-house companion. Transactions stay under explicit player control.
do
local E=EpochModsStormscion
local C=E.CPA
if not C or not C.RegisterModule then return end
local A={rows={}}
E.AuctionHouse=A
local defaults={enabled=false,shopping={},lists={},recent={},scanScope=2,undercutCopper=1}
local scanScopes={'Watched items','All items'}
local PAGE_SIZE=NUM_AUCTION_ITEMS_PER_PAGE or 50
local MAX_HISTORY,HISTORY_AGE=6000,30*86400
local SEARCH_INTERVAL,SCAN_INTERVAL,QUERY_RETRY=.5,1,.15
local SCAN_WAIT,SCAN_PAGE_WAIT,WATCH_SCAN_LIMIT=20,90,12
local PRICE_SELLERS=3
local ROWS=13
local BUY_ROW_HEIGHT,BUY_ROWS_TOP,BUY_FOOTER=22,101,55
local function settings()return E.Settings('auctions')end
local function conflict()return IsAddOnLoaded and IsAddOnLoaded('Auctionator')end
local function trim(name)return (name or ''):match('^%s*(.-)%s*$'):sub(1,63)end
local function lower(name)return name:lower()end
local function amount(copper)
 if type(copper)~='number'or copper<=0 then return '—'end
 return GetCoinTextureString and GetCoinTextureString(math.floor(copper),12) or tostring(math.floor(copper))
end
function A.UnitPriceText(total,count)
 if total%count==0 then return amount(total/count)end
 local hundredths=math.floor(total*100/count+.5)
 local higherCoins=math.floor(hundredths/10000)*100
 local copper=('%.2f'):format((hundredths%10000)/100)
 return '≈ '..(higherCoins>0 and amount(higherCoins)..' ' or '')..copper..'|TInterface\\MoneyFrame\\UI-CopperIcon:12:12|t'
end
function A.Inset(parent)
 local frame=CreateFrame('Frame',nil,parent)
 frame:SetFrameLevel(parent:GetFrameLevel())
 frame:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],
  edgeSize=9,insets={left=3,right=3,top=3,bottom=3}})
 frame:SetBackdropColor(.09,.075,.055,.80);frame:SetBackdropBorderColor(.59,.47,.31,.76)
 return frame
end
local function addUnique(list,value,limit)
 for i=#list,1,-1 do if lower(list[i])==lower(value)then table.remove(list,i)end end
 table.insert(list,1,value)
 if #list>limit then table.remove(list)end
end
local function read(index)
 local name,texture,count,quality,_,_,_,_,buyout,_,_,owner=GetAuctionItemInfo('list',index)
 if not name or not buyout or buyout<=0 or not count or count<=0 then return end
 local link=GetAuctionItemLink('list',index)
 -- The browse cache may send empty placeholders before the listing identity.
 return name,texture,count,buyout,owner~=''and owner or nil,link~=''and link or nil,quality
end
local function capture(index)
 local name,texture,count,buyout,owner,link,quality=read(index)
 if not name then return end
 return {index=index,name=name,texture=texture,count=count,price=buyout,owner=owner,link=link,quality=quality}
end
local function same(a,b)
 return a and b and a.name==b.name and a.count==b.count and a.price==b.price
  and a.link and a.link==b.link and a.owner and a.owner==b.owner
end
function A.LastPrice(name,maxAge)
 local history=EpochModsStormscionDB.auctionMarket
 local key=(GetRealmName()or'')..'/'..(UnitFactionGroup('player')or'')
 local record=history and history[key]and history[key][lower(name)]
 if maxAge and record and (not record.time or time()-record.time>maxAge)then return end
 return record and (record.unitPrice or record.price)
end
function A.Undercut(value)
 local s=settings()
 if value~=nil then s.undercutCopper=math.max(0,math.min(9999,math.floor(tonumber(value)or 0)))end
 return s.undercutCopper or 1
end
A.SameListing=same
local function data()
 local db=EpochModsStormscionDB
 db.auctionMarket=db.auctionMarket or {}
 local key=(GetRealmName()or'')..'/'..(UnitFactionGroup('player')or'')
 db.auctionMarket[key]=db.auctionMarket[key] or {}
 return db.auctionMarket[key]
end
-- Keep just the three cheapest independent sellers, even across pages.
local function addOffer(offers,owner,buyout,count)
 local seller,price=lower(owner),buyout/count
 for i,offer in ipairs(offers)do
  if offer.seller==seller then
   if offer.price<=price then return end
   table.remove(offers,i)
   break
  end
 end
 local index=#offers+1
 while index>1 and price<offers[index-1].price do index=index-1 end
 if index>PRICE_SELLERS then return end
 table.insert(offers,index,{seller=seller,price=price,buyout=buyout,count=count})
 offers[PRICE_SELLERS+1]=nil
end
local function estimate(offers)
 -- The second offer corroborates the low end when there are three sellers.
 return offers[#offers==PRICE_SELLERS and 2 or 1]
end
local function commit(sample)
 local history=data();local now=time()
 for key,entry in pairs(sample)do
  local offer=estimate(entry.offers)
  local record={name=entry.name,time=now,price=math.max(1,math.floor(offer.price+.5)),
   unitPrice=offer.price,sellerCount=#entry.offers}
  local previous=history[key]
  if previous then
   record.previous=previous.previous
   if previous.price~=record.price and previous.time~=now then
    record.previous=record.previous or {}
    table.insert(record.previous,1,{price=previous.price,time=previous.time})
    if #record.previous>4 then table.remove(record.previous)end
   end
  end
  history[key]=record
 end
 local records={}
 for key,record in pairs(history)do
  if not record.time or now-record.time>HISTORY_AGE then history[key]=nil
  else records[#records+1]=key end
 end
 if #records>MAX_HISTORY then
  table.sort(records,function(a,b)
   local delta=history[a].time-history[b].time
   return delta==0 and a<b or delta>0
  end)
  for i=MAX_HISTORY+1,#records do history[records[i]]=nil end
 end
end
local function observe(sample,name,buyout,count,owner)
 local key=lower(name)
 local entry=sample[key]
 if not entry then entry={name=name,offers={}};sample[key]=entry end
 addOffer(entry.offers,owner,buyout,count)
end
local function ownerIsPlayer(owner)
 if not owner then return false end
 return (owner:match('^[^-]+')or owner)==UnitName('player')
end
local function enabled()return E.ModuleEnabled('auctions') and not conflict()end
local function scanScope()return settings().scanScope==1 and 1 or 2 end
local function professionPrice(name)return A.LastPrice(name,HISTORY_AGE)end
function A.ProfessionPriceProvider()
 if conflict()then return Atr_GetAuctionPrice end
 if enabled()then return professionPrice end
end
local function label(text)A.status:SetText(text or '')end
local function redraw()
 if not A.panel or not A.panel:IsShown()then return end
 local visible=math.max(0,math.min(ROWS,math.floor((A.panel:GetHeight()-BUY_ROWS_TOP-BUY_FOOTER)/BUY_ROW_HEIGHT)))
 A.visibleRows=visible
 local green,white=ITEM_QUALITY_COLORS or {},{r=1,g=.91,b=.71}
 for i,row in ipairs(A.rows)do
  local lot=i<=visible and A.results and A.results[(A.offset or 0)+i]
  row.lot=lot
  if lot then
   row.icon:SetTexture(lot.texture)
   local color=green[lot.quality or -1] or white
   row.name:SetTextColor(color.r,color.g,color.b)
   row.name:SetText(lot.name)
   row.stack:SetText(lot.count)
   row.unit:SetText(A.UnitPriceText(lot.price,lot.count))
   row.total:SetText(amount(lot.price))
   row.owner:SetText(ownerIsPlayer(lot.owner)and 'Yours' or lot.owner or '')
   if A.selected==lot then row.selected:Show()else row.selected:Hide()end
   row:Show()
  else row:Hide()end
 end
 local transaction=A.selected
 if A.scopeControl then A.scopeControl:SetText(scanScopes[scanScope()])end
 if A.scanButton then A.scanButton:SetText(A.pageScan and 'Stop scan' or 'Scan market')end
 local pending=A.busy or A.pageScan or A.purchaseRefresh or A.queuedSearch
 if transaction and transaction.link and transaction.owner and not ownerIsPlayer(transaction.owner) and not pending and transaction.price<=GetMoney()then A.buy:Enable()
 else A.buy:Disable()end
 if not pending and (A.page or 0)>0 then A.back:Enable()else A.back:Disable()end
 if not pending and ((A.page or 0)+1)*PAGE_SIZE<(A.total or 0) then A.next:Enable()else A.next:Disable()end
 A.pageLabel:SetText(A.term and ('Page '..((A.page or 0)+1))or '')
end

-- The browse list is shared by all native auction searches. Keep one sent
-- page in flight even when a different item is selected or Sell is closed.
local quoteFrame=CreateFrame('Frame')
local quote,writtenQuote
local function idleQuote()
 if quote or writtenQuote then return end
 quoteFrame:UnregisterEvent('AUCTION_ITEM_LIST_UPDATE')
 quoteFrame:SetScript('OnUpdate',nil)
end
function A.CancelSellQuote(closed)
 quote=nil
 if closed then writtenQuote=nil end
 idleQuote()
end
local function quoteEstimate(offers)
 local offer=estimate(offers)
 if offer then return {buyout=offer.buyout,count=offer.count,corroborated=#offers==PRICE_SELLERS}end
end
local function finishQuote(request,coverage)
 if quote~=request then return end
 quote=nil
 local bySize={}
 for stack,offers in pairs(request.bySize)do bySize[stack]=quoteEstimate(offers)end
 request.callback({units=request.units,listings=request.listings,lowest=quoteEstimate(request.offers),bySize=bySize,
  read=request.read,complete=coverage and not request.partialCounts,
  priced=coverage and not request.partialCounts and not request.partialPrices})
 idleQuote()
end
local function readQuotePage(request)
 local count,total=GetNumAuctionItems('list')
 count=math.min(count or 0,PAGE_SIZE)
 local offset=request.page*PAGE_SIZE
 total=total or (offset+count)
 -- A preliminary zero-row update can arrive before the real page.
 if count==0 and total>offset then return false end
 count=math.min(count,math.max(0,total-offset))
 request.read=true
 for index=1,count do
  local name,_,stack,_,_,_,_,_,buyout,_,_,owner=GetAuctionItemInfo('list',index)
  if not name then request.partialCounts=true
  elseif lower(name)==request.name then
   local link=GetAuctionItemLink('list',index)
   local id=link and link:match('item:(%d+)')
   if not id or type(stack)~='number'or stack<1 then request.partialCounts=true
   elseif id==request.id then
    request.units=request.units+stack;request.listings=request.listings+1
    if type(buyout)=='number'and buyout>0 then
     if not owner or owner==''then request.partialPrices=true
     elseif not ownerIsPlayer(owner)then
      local offers=request.bySize[stack]
      if not offers then offers={};request.bySize[stack]=offers end
      addOffer(offers,owner,buyout,stack)
      addOffer(request.offers,owner,buyout,stack)
     end
    end
   end
  end
 end
 if offset+count>=total or count==0 then finishQuote(request,true)
 else request.page=request.page+1 end
 return true
end
local function updateQuote()
 local now=GetTime()
 local pending=writtenQuote
 if pending then
  if now>=pending.deadline then
   writtenQuote=nil
   if pending.request then finishQuote(pending.request,false)end
  elseif pending.readAt and now>=pending.readAt then
   if not pending.request or quote~=pending.request or readQuotePage(pending.request)then writtenQuote=nil
   else pending.readAt=nil end
  end
  if writtenQuote then return end
 end
 if not quote then idleQuote();return end
 if now>=quote.deadline then finishQuote(quote,false);return end
 if not enabled()or not A.sell or not A.sell:IsVisible()then A.CancelSellQuote();return end
 if now<(quote.nextAt or 0)or (A.lastSearch and now-A.lastSearch<SEARCH_INTERVAL)then return end
 if not CanSendAuctionQuery()then quote.nextAt=now+QUERY_RETRY;return end
 A.lastSearch=now
 writtenQuote={request=quote,deadline=quote.deadline}
 QueryAuctionItems(quote.term,'','',nil,0,0,quote.page,nil,nil)
end
local function wakeQuote()
 quoteFrame:RegisterEvent('AUCTION_ITEM_LIST_UPDATE')
 quoteFrame:SetScript('OnUpdate',updateQuote)
end
quoteFrame:SetScript('OnEvent',function()
 if writtenQuote and not writtenQuote.readAt then writtenQuote.readAt=GetTime()+.15 end
end)
function A.RequestSellQuote(name,link,callback)
 local id=link and link:match('item:(%d+)')
 if not id or not enabled()or not A.sell or not A.sell:IsVisible()then return false end
 quote={name=lower(name),term=trim(name),id=id,page=0,units=0,listings=0,bySize={},offers={},callback=callback,
  deadline=GetTime()+SCAN_WAIT}
 wakeQuote()
 return true
end
local function drainBuyRequest()
 if A.busy and not writtenQuote then
  writtenQuote={deadline=A.busy.drainUntil or GetTime()+SCAN_WAIT}
  wakeQuote()
 end
end
local function release()
 drainBuyRequest()
 if A.panel then A.panel:UnregisterEvent('AUCTION_ITEM_LIST_UPDATE');A.panel:SetScript('OnUpdate',nil)end
 A.busy,A.selected,A.results,A.offset,A.total,A.term,A.sample=nil,nil,nil,0,nil,nil,nil
 A.pageScan,A.purchaseRefresh,A.queuedSearch=nil,nil,nil
 if StaticPopup_Hide then StaticPopup_Hide('STORM_UI_MARKET_BUY')end
end
local function watchNames()
 local s=settings()
 if scanScope()==2 then return end
 local names,seen={},{}
 local function add(list)
  if type(list)~='table'then return end
  for _,name in ipairs(list)do
   if type(name)=='string'then
    local term=lower(trim(name))
    if term~=''and not seen[term]then names[#names+1]=term;seen[term]=true end
   end
  end
 end
 add(s.shopping);add(s.recent)
 if type(s.lists)=='table'then for _,list in pairs(s.lists)do add(list)end end
 return names
end
local function watchedMatch(scan,name)
 if not scan.names then return true end
 local found=scan.matches[name]
 if found~=nil then return found end
 local key=lower(name)
 for _,term in ipairs(scan.names)do
  if key:find(term,1,true)then scan.matches[name]=true;return true end
 end
 scan.matches[name]=false
 return false
end
local function sampleListings(scan,count)
 for index=1,count do
  local name,_,count,_,_,_,_,_,buyout,_,_,owner=GetAuctionItemInfo('list',index)
  if name and count and count>0 and buyout and buyout>0
   and owner and owner~=''and not ownerIsPlayer(owner)and watchedMatch(scan,name)then
   scan.buyouts=scan.buyouts+1
   observe(scan.sample,name,buyout,count,owner)
  end
 end
end
local function finishScan(scan,source)
 if next(scan.sample)then commit(scan.sample)end
 A.busy,A.pageScan=nil,nil
 A.panel:SetScript('OnUpdate',nil)
 local history=data()
 local updated=0;for key in pairs(scan.sample)do if history[key]then updated=updated+1 end end
 local scope=scan.names and 'Watched' or 'All items'
 local buyouts=scan.buyouts
 local summary=('%s · %d item price%s · %d matching buyout%s · %d listing%s checked'):format(
  scope,updated,updated==1 and ''or's',buyouts,buyouts==1 and ''or's',scan.count,scan.count==1 and ''or's')
 label(source and (summary..' · '..source)or summary)
 redraw()
end
local function stopScan()
 drainBuyRequest()
 finishScan(A.pageScan,'Stopped')
end
local function startPageScan(names,now)
 local classes=not names and GetAuctionItemClasses and {GetAuctionItemClasses()} or {}
 A.pageScan={names=names,classes=classes,matches={},sample={},page=0,category=1,count=0,buyouts=0,
  nextAt=now,deadline=now+SCAN_PAGE_WAIT}
 label('Waiting for the auction house to accept a scan page.')
end
local function readScanPage(scan,now)
 local count,total=GetNumAuctionItems('list')
 count=math.min(count or 0,PAGE_SIZE)
 local offset=scan.page*PAGE_SIZE
 if count==0 and total and total>offset then return false end
 sampleListings(scan,count);scan.count=scan.count+count
 A.busy=nil
 scan.nextAt,scan.deadline=math.max(now,A.lastSearch+SCAN_INTERVAL),now+SCAN_PAGE_WAIT
 if not scan.names and count>0 and (total and offset+PAGE_SIZE<total or not total and count==PAGE_SIZE)then
  scan.page=scan.page+1
 else
  scan.page=0;scan.category=scan.category+1
  local limit=scan.names and math.min(#scan.names,WATCH_SCAN_LIMIT) or math.max(1,#scan.classes)
  if scan.category>limit then finishScan(scan,scan.names and 'Search sample' or nil)end
 end
 return true
end
local function readySearch(now)
 return not writtenQuote and (not A.lastSearch or now-A.lastSearch>=SEARCH_INTERVAL)and CanSendAuctionQuery()
end
local function startSearch(term,page,now,refreshing)
 if page==0 or refreshing or not A.sample then
  if page==0 and not refreshing then addUnique(settings().recent,term,16)end
  A.sample={}
 end
 A.queuedSearch,A.purchaseRefresh,A.selected=nil,nil,nil
 A.lastSearch=now
 A.busy={start=now,page=page,term=term}
 label('Waiting for auction results…')
 redraw()
 QueryAuctionItems(term,'','',nil,0,0,page,nil,nil)
end
local function timeout()
 local now=GetTime()
 local request=A.busy
 local scan=A.pageScan
 if scan then
  if request then
   if request.readAt and now>=request.readAt then
    request.readAt=nil
    if readScanPage(scan,now)then return end
   end
   if now-request.start>=SCAN_PAGE_WAIT then
    drainBuyRequest()
    finishScan(scan,'No response to the last page')
   end
  elseif now>=scan.deadline then
   finishScan(scan,'The auction house did not free a query slot')
  elseif now>=scan.nextAt then
   scan.nextAt=now+.25
   if not readySearch(now)then
    if not scan.waiting then
     scan.waiting=true
     label(('Waiting for the auction house · %d listings checked'):format(scan.count))
    end
    return
   end
   scan.waiting=nil
   local term=scan.names and scan.names[scan.category] or ''
   local class=scan.classes[scan.category] and scan.category or 0
   local name=scan.names and term or scan.classes[class] or 'All items'
   A.lastSearch=now;A.busy={start=now,drainUntil=now+SCAN_PAGE_WAIT+SCAN_WAIT}
   label(('Scanning %s (page %d) \194\183 %d listings checked'):format(name,scan.page+1,scan.count))
   QueryAuctionItems(term,'','',nil,class,0,scan.page,nil,nil)
  end
  return
 end
 if request and now-request.start>SCAN_WAIT then
  A.busy=nil
  if not A.queuedSearch then
   A.panel:SetScript('OnUpdate',nil)
   label('No auction response received. Try the search again.')
  end
  redraw()
 elseif not A.busy and A.queuedSearch then
  local pending=A.queuedSearch
  if not pending.deadline then pending.deadline=now+SCAN_WAIT end
  if now>=pending.deadline then
   A.queuedSearch=nil;A.panel:SetScript('OnUpdate',nil)
   label('The auction house stayed busy. Search again.');redraw()
  elseif now>=pending.nextAt then
   pending.nextAt=now+QUERY_RETRY
   if readySearch(now)then startSearch(pending.term,pending.page,now)end
  end
 elseif not A.busy and A.purchaseRefresh then
  local pending=A.purchaseRefresh
  if now>pending.deadline then
   A.purchaseRefresh=nil;A.panel:SetScript('OnUpdate',nil)
   label('Buyout requested. Waiting for auction results timed out.');redraw()
  elseif now>=pending.nextAt then
   pending.nextAt=now+QUERY_RETRY
   if readySearch(now)then startSearch(pending.term,pending.page,now,true)end
  end
 end
end
local function receive()
 if A.pageScan then
  if A.busy and not A.busy.readAt then A.busy.readAt=GetTime()+.5 end
  return
 end
 if not A.busy then
  local changed
  for _,lot in ipairs(A.results or {})do
   if not lot.owner or not lot.link then
    local fresh=capture(lot.index)
    if fresh and lot.name==fresh.name and lot.count==fresh.count and lot.price==fresh.price
     and (not lot.link or lot.link==fresh.link)then
     changed=changed or (not lot.owner and fresh.owner)or(not lot.link and fresh.link)
     lot.owner,lot.link=lot.owner or fresh.owner,lot.link or fresh.link
    end
   end
  end
  if changed then redraw()end
  return
 end
 local count,total=GetNumAuctionItems('list')
 if (count or 0)==0 and total and total>A.busy.page*PAGE_SIZE then return end
 local results,sample={},A.sample
 for index=1,math.min(count or 0,PAGE_SIZE)do
  local lot=capture(index)
  if lot then
   results[#results+1]=lot
   if lot.owner and not ownerIsPlayer(lot.owner)then observe(sample,lot.name,lot.price,lot.count,lot.owner)end
  end
 end
 table.sort(results,function(a,b)
  local first,second=a.price*b.count,b.price*a.count
  if first==second then return a.price==b.price and a.index<b.index or a.price<b.price end
  return first<second
 end)
 commit(sample)
 A.page,A.term=A.busy.page,A.busy.term
 A.results,A.total,A.selected,A.offset,A.busy=results,total or count,nil,0,nil
 if not A.queuedSearch then
  A.panel:SetScript('OnUpdate',nil)
  label(('Showing %d buyouts from this page.'):format(#results))
 end
 redraw()
end
function A.Query(term,page,full)
 term,page=trim(term),page or 0
 if not A.panel or not A.panel:IsShown()or not enabled()then return end
 if term==''and not full then label('Enter an item name to search.');return end
 if A.pageScan then
  label('Market scan in progress.');return
 end
 local now=GetTime()
 if not full then
  A.panel:SetScript('OnUpdate',timeout)
  if A.busy or not readySearch(now)then
   A.purchaseRefresh,A.selected=nil,nil
   A.queuedSearch={term=term,page=page,nextAt=now}
   label('Search queued for '..term..'.');redraw()
  else startSearch(term,page,now)end
  return true
 end
 if A.busy or A.queuedSearch or A.purchaseRefresh or writtenQuote then
  label('Waiting for the current auction query.');return
 end
 local names=watchNames()
 if names and #names==0 then label('Add or search for an item before scanning watched items.');return end
 A.selected=nil
 startPageScan(names,now)
 A.panel:SetScript('OnUpdate',timeout);redraw()
 return true
end
local function refreshAfterPurchase()
 if not A.term then return end
 local now=GetTime()
 A.purchaseRefresh={term=A.term,page=A.page,nextAt=now+SEARCH_INTERVAL,deadline=now+SCAN_WAIT}
 A.panel:SetScript('OnUpdate',timeout)
end
local function purchase(lot)
 if not enabled()or not A.panel or not A.panel:IsShown()or A.busy or A.pageScan or A.purchaseRefresh or A.queuedSearch then return false end
 if not same(lot,capture(lot.index))
  or ownerIsPlayer(lot.owner)or GetMoney()<lot.price then
  label('That listing changed or is unavailable. Refreshing…')
  A.selected=nil;refreshAfterPurchase();redraw()
  return false
 end
 for i,result in ipairs(A.results or{})do if result==lot then table.remove(A.results,i);break end end
 A.offset=math.max(0,math.min(A.offset or 0,#(A.results or{})-(A.visibleRows or ROWS)))
 A.selected=nil
 refreshAfterPurchase()
 PlaceAuctionBid('list',lot.index,lot.price)
 label('Buyout requested. Refreshing this page…')
 redraw()
 return true
end
A.Purchase=purchase
local function choice(anchor,list,onClick)
 local choices={}
 for _,value in ipairs(list)do choices[#choices+1]={label=value,value=value}end
 if #choices==0 then label('No saved searches yet.');return end
 E.ResourceChoiceMenu(anchor,choices,nil,onClick)
end
local function shopping(s)return A.listName and s.lists[A.listName] or s.shopping end
local function selectTab(index)
 local button=_G['AuctionFrameTab'..index]
 if button and button.Click then button:Click()
 elseif button and AuctionFrameTab_OnClick then AuctionFrameTab_OnClick(button,index)end
end
local function setMode(mode)
 if A.sell and A.sell.posting and mode~='sell'then return end
 mode=A.sell and mode or 'buy'
 A.mode=mode
 if mode=='sell'then
  A.panel:Hide();A.sell:Show()
  A.buyMode:Enable();A.sellMode:Disable()
 else
  if A.sell then A.sell:Hide();A.sellMode:Enable()end
  A.panel:RegisterEvent('AUCTION_ITEM_LIST_UPDATE')
  A.panel:Show();A.buyMode:Disable()
  label('Search for an item or select a saved search.')
  redraw()
 end
end
local function build()
 local U=E.ResourceConfigUI
 if not U or not AuctionFrame or not AuctionFrameBrowse or not AuctionFrameTab3 or not AuctionFrameTab_OnClick then return end
 local market=CreateFrame('Frame',nil,AuctionFrame)
 market:Hide();market:SetAllPoints(AuctionFrame)
 A.market=market
 local title=market:CreateFontString(nil,'OVERLAY','GameFontNormal')
 title:SetPoint('TOP',AuctionFrame,'TOP',0,-18);title:SetText('Market')
 local surface=CreateFrame('Frame',nil,market)
 surface:SetPoint('TOPLEFT',AuctionFrame,'TOPLEFT',10,-64)
 surface:SetPoint('BOTTOMRIGHT',AuctionFrame,'BOTTOMRIGHT',-8,9)
 local solid=surface:CreateTexture(nil,'BACKGROUND',nil,-8)
 solid:SetAllPoints();solid:SetTexture([[Interface\Buttons\WHITE8X8]]);solid:SetVertexColor(.035,.03,.025,1)
 if C.SetBagPanelAppearance then C.SetBagPanelAppearance(surface)end
 local purse=surface:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
 purse:SetPoint('BOTTOMLEFT',surface,'BOTTOMLEFT',17,12)
 local function updatePurse()purse:SetText('Balance  '..amount(GetMoney()))end
 market:SetScript('OnEvent',updatePurse)
 market:SetScript('OnShow',function(self)
  if AuctionFrameMoneyFrame and AuctionFrameMoneyFrame:IsShown()then
   self.restoreMoney=true;AuctionFrameMoneyFrame:Hide()
  end
  self:RegisterEvent('PLAYER_MONEY');updatePurse()
 end)
 market:SetScript('OnHide',function(self)
  self:UnregisterEvent('PLAYER_MONEY')
  if self.restoreMoney then AuctionFrameMoneyFrame:Show();self.restoreMoney=nil end
 end)
 local footerClose=U.Button(surface,'Close',76,function()HideUIPanel(AuctionFrame)end)
 footerClose:SetPoint('BOTTOMRIGHT',surface,'BOTTOMRIGHT',-13,9)
 local container=CreateFrame('Frame',nil,market)
 container:SetPoint('TOPLEFT',surface,'TOPLEFT',4,-4)
 container:SetPoint('BOTTOMRIGHT',surface,'BOTTOMRIGHT',-6,33)
 container:SetFrameLevel(surface:GetFrameLevel()+1)
 container:EnableMouse(true);container:EnableMouseWheel(true)
 A.panel=container
 container:SetScript('OnHide',release)
 container:SetScript('OnEvent',function(_,event)if event=='AUCTION_ITEM_LIST_UPDATE'then receive()end end)
 container:SetScript('OnMouseWheel',function(_,delta)
  A.offset=math.max(0,math.min((A.results and #A.results or 0)-(A.visibleRows or ROWS),(A.offset or 0)-delta*3))
  redraw()
 end)
 container:Hide()
 local function btn(parent,text,w,x,y,fn)
  local button=U.Button(parent,text,w,fn)
  button:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
  return button
 end
 local buyInset=A.Inset(container)
 buyInset:SetPoint('TOPLEFT',container,'TOPLEFT',9,-8)
 buyInset:SetPoint('BOTTOMRIGHT',container,'BOTTOMRIGHT',-9,4)
 local box=U.EditBox(buyInset,245,24);box:SetPoint('TOPLEFT',13,-10);box:SetMaxLetters(63)
 box:SetTextInsets(8,20,2,0)
 local search=E.UISearch.Attach(box,{placeholder='Search auctions',placeholderX=8,onSubmit=function(term)
  A.Query(term,0)
 end})
 local function chooseName(name)box:SetText(name);search()end
 btn(buyInset,'Search',77,266,-10,search)
 btn(buyInset,'Shopping',93,352,-10,function(self)choice(self,shopping(settings()),chooseName)end)
 btn(buyInset,'Recent',75,454,-10,function(self)choice(self,settings().recent,chooseName)end)
 btn(buyInset,'Save search',100,538,-10,function()
  local term=trim(box:GetText());if term==''then return end
  addUnique(shopping(settings()),term,48);label('Saved to '..(A.listName or'Favorites')..'.')
 end)
 btn(buyInset,'Remove',76,647,-10,function()
  local query=lower(trim(box:GetText()))
  local list=shopping(settings())
  for i,item in ipairs(list)do
   if lower(item)==query then table.remove(list,i);label('Removed from '..(A.listName or'Favorites')..'.');return end
  end
 end)
 local last=btn(buyInset,'Last price',90,0,0,function()
  local record=data()[lower(trim(box:GetText()))]
  if record then
   local earlier=record.previous and record.previous[1]
   local sellers=record.sellerCount
   local sample=sellers and (sellers==PRICE_SELLERS and ' · 3+ sellers' or (' · %d seller%s'):format(sellers,sellers==1 and ''or's'))or''
   label('Last unit estimate   '..amount(record.price)..sample..(earlier and ('    Previous   '..amount(earlier.price))or''))
  else label('No price recorded for this name.')end
 end)
 local scan=btn(buyInset,'Scan market',104,0,0,function()
  if A.pageScan then stopScan()else A.Query('',0,true)end
 end)
 A.scanButton=scan
 scan:ClearAllPoints();scan:SetPoint('TOPRIGHT',buyInset,'TOPRIGHT',-13,-40)
 last:ClearAllPoints();last:SetPoint('RIGHT',scan,'LEFT',-9,0)
 btn(buyInset,'Lists',75,13,-40,function(self)
  local options={{value=false,label='Favorites'}}
  local names={}
  for name in pairs(settings().lists)do names[#names+1]=name end
  table.sort(names)
  for _,name in ipairs(names)do options[#options+1]={value=name,label=name}end
  E.ResourceChoiceMenu(self,options,A.listName or false,function(name)
   A.listName=name or nil;label('Shopping list   '..(name or'Favorites'))
  end)
 end)
 local listName=U.EditBox(buyInset,162,24);listName:SetPoint('TOPLEFT',97,-40);listName:SetMaxLetters(36)
 local function createList()
  local name=trim(listName:GetText())
  if name==''then label('Enter a list name and click New list.');return end
  local lists=settings().lists
  lists[name]=lists[name] or {};A.listName=name
  listName:SetText('');listName:ClearFocus();label('Shopping list   '..name)
 end
 listName:SetScript('OnEnterPressed',createList)
 btn(buyInset,'New list',76,267,-40,createList)
 local scopes={{value=2,label=scanScopes[2]},{value=1,label=scanScopes[1]}}
 A.scopeControl=U.Dropdown(buyInset,scanScopes[scanScope()],137,function(self)
  E.ResourceChoiceMenu(self,scopes,scanScope(),function(value)
   settings().scanScope=value;self:SetText(scanScopes[value])
  end)
 end)
 A.scopeControl:SetPoint('TOPLEFT',buyInset,'TOPLEFT',352,-40)
 U.Tip(A.scopeControl,'All items scans every auction category, one page at a time. Watched items samples saved and recent searches.')
 U.Divider(buyInset,'TOP',-71,12,.65)
 U.Divider(buyInset,'BOTTOM',51,12,.65)
 U.Text(buyInset,'Item',18,-78,11,242)
 U.Text(buyInset,'Qty',280,-78,11,39)
 U.Text(buyInset,'Unit price',332,-78,11,124)
 U.Text(buyInset,'Stack price',470,-78,11,127)
 U.Text(buyInset,'Seller',611,-78,11,133)
 for i=1,ROWS do
  local row=CreateFrame('Button',nil,buyInset);row:SetHeight(BUY_ROW_HEIGHT)
  local y=8-BUY_ROWS_TOP-(i-1)*BUY_ROW_HEIGHT
  row:SetPoint('TOPLEFT',buyInset,'TOPLEFT',12,y)
  row:SetPoint('TOPRIGHT',buyInset,'TOPRIGHT',-12,y)
  row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]],'ADD')
  row.selected=row:CreateTexture(nil,'BACKGROUND');row.selected:SetAllPoints()
  row.selected:SetTexture([[Interface\Buttons\WHITE8X8]]);row.selected:SetVertexColor(.7,.47,.12,.32);row.selected:Hide()
  row.icon=row:CreateTexture(nil,'ARTWORK');row.icon:SetSize(18,18);row.icon:SetPoint('LEFT',3,0);row.icon:SetTexCoord(.07,.93,.07,.93)
  row.name=U.Text(row,'',28,-4,11,236)
  row.stack=U.Text(row,'',268,-4,11,40)
  row.unit=U.Text(row,'',320,-4,11,124)
  row.total=U.Text(row,'',458,-4,11,127)
  row.owner=U.Text(row,'',599,-4,11,133)
  row:SetScript('OnClick',function(self)A.selected=self.lot;redraw()end)
  row:SetScript('OnEnter',function(self)
   if self.lot and self.lot.link then
    GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetHyperlink(self.lot.link);GameTooltip:Show()
   end
  end)
  row:SetScript('OnLeave',function()GameTooltip:Hide()end)
  row:Hide();A.rows[i]=row
 end
 local function footer(widget,x,y)
  widget:ClearAllPoints();widget:SetPoint('BOTTOMLEFT',buyInset,'BOTTOMLEFT',x,y)
  return widget
 end
 A.status=footer(U.Text(buyInset,'',0,0,10,700),14,35)
 A.back=footer(btn(buyInset,'Previous',76,0,0,function()A.Query(A.term,A.page-1)end),13,8)
 A.next=footer(btn(buyInset,'Next',70,0,0,function()A.Query(A.term,A.page+1)end),96,8)
 A.pageLabel=footer(U.Text(buyInset,'',0,0,11,120),180,14)
 A.buy=btn(buyInset,'Buy selected stack',142,0,0,function()
  local lot=A.selected
  if not lot then return end
  StaticPopup_Show('STORM_UI_MARKET_BUY',lot.name..' ×'..lot.count,amount(lot.price),lot)
 end)
 A.buy:ClearAllPoints();A.buy:SetPoint('BOTTOMRIGHT',buyInset,'BOTTOMRIGHT',-13,8)
 StaticPopupDialogs.STORM_UI_MARKET_BUY={text='Buy %s for %s?',button1=YES,button2=NO,
  OnAccept=function(self,lot)if lot then purchase(lot)end end,timeout=0,hideOnEscape=1,whileDead=0}
 A.box=box
 if A.BuildSell then A.sell=A.BuildSell(market,container)end
 A.buyMode=btn(market,'Buy',58,0,0,function()if A.mode~='buy'then setMode('buy')end end)
 A.buyMode:ClearAllPoints();A.buyMode:SetPoint('TOPRIGHT',market,'TOPRIGHT',-104,-38)
 if A.sell then
  A.sellMode=btn(market,'Sell',58,0,0,function()if A.mode~='sell'then setMode('sell')end end)
  A.sellMode:ClearAllPoints();A.sellMode:SetPoint('LEFT',A.buyMode,'RIGHT',5,0)
 else A.buyMode:Hide()end
 local index=(AuctionFrame.numTabs or 3)+1
 while _G['AuctionFrameTab'..index]do index=index+1 end
 A.open=CreateFrame('Button','AuctionFrameTab'..index,AuctionFrame,'AuctionTabTemplate')
 A.open:SetID(index);A.open:SetText('Market')
 A.open:SetPoint('TOPLEFT',_G['AuctionFrameTab'..(index-1)],'TOPRIGHT',-8,0)
 PanelTemplates_SetNumTabs(AuctionFrame,index)
 PanelTemplates_TabResize(A.open,0)
 if PanelTemplates_UpdateTabs then PanelTemplates_UpdateTabs(AuctionFrame)end
 A.open:SetScript('OnClick',function()A.Show()end)
 hooksecurefunc('AuctionFrameTab_OnClick',function()
  if A.market:IsShown()then A.market:Hide();A.panel:Hide();if A.sell then A.sell:Hide()end end
 end)
end
function A.Show(query)
 if not enabled()or not AuctionFrame or not AuctionFrame:IsShown()then return false end
 if not A.panel then build()end
 if not A.panel then return false end
 if not A.market:IsShown()then
  if AuctionFrame.selectedTab~=1 or not AuctionFrameBrowse:IsShown()then selectTab(1)
  elseif PlaySound then PlaySound('igCharacterInfoTab')end
  AuctionFrameBrowse:Hide()
  PanelTemplates_SetTab(AuctionFrame,A.open:GetID())
  A.market:Show()
  setMode(A.sell and A.sell.posting and 'sell'or'buy')
 end
 if query and not (A.sell and A.sell.posting)then
  if A.mode~='buy'then setMode('buy')end
  A.box:SetText(query);A.Query(query,0)
 end
 return true
end
local function buildSellTools()
 if A.priceTools or not AuctionFrameAuctions or not AuctionsItemButton or not E.ResourceConfigUI then return end
 local U=E.ResourceConfigUI
 local button=U.Button(AuctionFrameAuctions,'Prices',74,function(self)
  local staged=GetAuctionSellItemInfo()
  if not staged then return end
  local options={{value='compare',label='Compare prices'}}
  local price=A.LastPrice(staged,HISTORY_AGE)
  if price and BuyoutPrice and MoneyInputFrame_SetCopper then
   options[#options+1]={value='fill',label='Use last price  '..amount(price)..' each'}
  end
  E.ResourceChoiceMenu(self,options,nil,function(action)
   local name,_,count=GetAuctionSellItemInfo()
   if name~=staged or not self:IsVisible()then return end
   if action=='compare'then A.Show(name);return end
   local unitPrice=A.LastPrice(name,HISTORY_AGE)
   if not unitPrice or not count or count<=0 then return end
   local each=PRICE_TYPE_UNIT~=nil and AuctionFrameAuctions.priceType==PRICE_TYPE_UNIT
   local size=AuctionsStackSizeEntry and AuctionsStackSizeEntry:GetNumber()or count
   local total=math.max(1,math.floor(unitPrice*(each and 1 or (size>0 and size or count))+.5))
   MoneyInputFrame_SetCopper(BuyoutPrice,total)
   if StartPrice then MoneyInputFrame_SetCopper(StartPrice,math.max(1,math.floor(total*.95)))end
  end)
 end)
 -- The native listings start at x=219. Keep this above the staged item on the left.
 button:SetPoint('TOPRIGHT',AuctionsItemButton,'TOPLEFT',178,25)
 button:SetHeight(20)
 U.Tip(button,'Compare listings or fill the last recorded price for this item.')
 A.priceTools=button
end
local function updateSell()
 if not A.priceTools then return end
 if GetAuctionSellItemInfo()then A.priceTools:Show()else A.priceTools:Hide()end
end
local driver=CreateFrame('Frame')
driver:RegisterEvent('PLAYER_LOGIN')
function A.ApplySettings()
 driver:UnregisterAllEvents()
 if A.market and A.market:IsShown()and AuctionFrame:IsShown()then selectTab(1)end
 if A.market then A.market:Hide();A.panel:Hide();if A.sell then A.sell:Hide()end;A.open:Hide()end
 if A.priceTools then A.priceTools:Hide()end
 if not E.ModuleEnabled('auctions')then return end
 driver:RegisterEvent('ADDON_LOADED')
 if conflict()then return end
 driver:RegisterEvent('AUCTION_HOUSE_SHOW');driver:RegisterEvent('AUCTION_HOUSE_CLOSED')
 if AuctionFrame and AuctionFrame:IsShown()then
  if not A.panel then build()end
  buildSellTools()
  if A.open then A.open:Show()end
  updateSell()
  driver:RegisterEvent('NEW_AUCTION_UPDATE')
 end
end
driver:SetScript('OnEvent',function(_,event,name)
 if event=='PLAYER_LOGIN'or event=='AUCTION_HOUSE_SHOW'then A.ApplySettings()
 elseif event=='ADDON_LOADED'and(name=='Blizzard_AuctionUI'or name=='Auctionator')then
  if not A.hooked and AuctionFrame and AuctionFrame.HookScript then
   AuctionFrame:HookScript('OnShow',function()if enabled()then A.ApplySettings()end end);A.hooked=true
  end
  A.ApplySettings()
 elseif event=='NEW_AUCTION_UPDATE'then updateSell()
 elseif event=='AUCTION_HOUSE_CLOSED'then
  driver:UnregisterEvent('NEW_AUCTION_UPDATE')
  if A.market then A.market:Hide();A.panel:Hide();if A.sell then A.sell:Hide()end end
  A.CancelSellQuote(true)
 end
end)
if E.Profiles then E.Profiles.RegisterDefaults('auctions',defaults)end
C.RegisterModule('auctions',A,{title='Auction House',sections={
 {id='auction_workflow',title='Market tools',fields={
  {type='readout',label='Market',readout=function()
   return conflict()and'Disable standalone Auctionator and reload to use Storm UI Market.'or'Open the Market tab at the auction house.'
  end},
  {type='select',key='scanScope',label='Market scan scope',default=2,options=scanScopes,
   tooltip='All items scans every auction category one page at a time and waits for the auction house between requests. Watched items samples up to 12 saved or recent searches.'},
 }},
}})
end
