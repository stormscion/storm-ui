-- Native 3.3.5 auction-house companion. Transactions stay under explicit player control.
do
local E=EpochModsStormscion
local C=E.CPA
if not C or not C.RegisterModule then return end
local A={rows={}}
E.AuctionHouse=A
local defaults={enabled=false,shopping={},lists={},shoppingTargets={},recent={},scanScope=2,undercutCopper=1,
 recipePriceWatch={},recipeLists={},autoRefreshRecipePrices=true}
local scanScopes={'Watched items','All items'}
local PAGE_SIZE=NUM_AUCTION_ITEMS_PER_PAGE or 50
local HISTORY_AGE=30*86400
local SELL_QUOTE_AGE=2*3600
local SCAN_CHECKPOINT_AGE=86400
local SEARCH_INTERVAL,SCAN_INTERVAL,QUERY_RETRY=.5,1,.15
local SLOT_WAIT,RESPONSE_WAIT,LATE_GRACE=90,12,2
local SETTLE_TIME,ENRICH_TIME=.25,1.5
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
function A.Inset(parent,name)
 local frame=CreateFrame('Frame',name,parent)
 frame:SetFrameLevel(parent:GetFrameLevel())
 C.SetPanelAppearance(frame,'inset',.84)
 return frame
end
-- A scroll or a purchase can replace a row without a new mouse-enter.
function A.RefreshRowTooltip(row,entry)
 if not (GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(row))then return end
 if entry and entry.link then row:GetScript('OnEnter')(row)else GameTooltip:Hide()end
end
-- Keep Storm's confirmations inside Market. Never move a shared Blizzard
-- popup. The accept button sits just above the action that opened it.
function A.DismissOrder()
 if A.orderPrompt then A.orderPrompt:Hide()end
end
function A.ConfirmOrder(anchor,text,data,submit,prices,warning)
 local prompt=A.orderPrompt
 if not prompt then
  prompt=CreateFrame('Frame','StormUIMarketOrder',A.market)
  A.orderPrompt=prompt
  prompt:SetWidth(278)
  C.SetPanelAppearance(prompt,'confirmation')
  prompt:SetFrameStrata('DIALOG')
  prompt:SetClampedToScreen(true)
  prompt:EnableMouse(true)
  prompt.message=prompt:CreateFontString(nil,'OVERLAY','GameFontNormal')
  prompt.message:SetPoint('TOPLEFT',14,-13)
  prompt.message:SetWidth(250)
  prompt.message:SetJustifyH('LEFT')
  prompt.message:SetWordWrap(true)
  prompt.prices={}
  prompt.warning=prompt:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
  prompt.warning:SetTextColor(1,.55,.3)
  prompt.warning:SetWidth(250);prompt.warning:SetJustifyH('LEFT');prompt.warning:SetWordWrap(true)
  E.ResourceConfigUI.Divider(prompt,'BOTTOM',36,10,.85)
  local button=E.ResourceConfigUI.Button
  prompt.yes=button(prompt,YES or 'Yes',79,function()
   local accept,order=prompt.accept,prompt.order
   if not accept or not prompt:IsVisible()then return end
   prompt:Hide()
   accept(prompt,order)
  end)
  prompt.yes:SetPoint('BOTTOMRIGHT',-10,8)
  prompt.no=button(prompt,NO or 'No',79,A.DismissOrder)
  prompt.no:SetPoint('RIGHT',prompt.yes,'LEFT',-6,0)
  prompt:SetScript('OnHide',function(self)self.accept,self.order,self.anchor=nil,nil,nil end)
  if UISpecialFrames then table.insert(UISpecialFrames,'StormUIMarketOrder')end
 end
 prompt.order,prompt.accept,prompt.anchor=data,submit,anchor
 prompt.message:SetText(text)
 local y=13+math.max(14,prompt.message:GetStringHeight()or 0)+8
 for i,price in ipairs(prices)do
  local row=prompt.prices[i]
  if not row then
   row={label=prompt:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'),
        value=prompt:CreateFontString(nil,'OVERLAY','GameFontHighlight')}
   row.label:SetTextColor(.79,.84,.91);row.label:SetJustifyH('LEFT')
   row.value:SetJustifyH('RIGHT')
   row.label:SetPoint('RIGHT',row.value,'LEFT',-6,0)
   prompt.prices[i]=row
  end
  row.value:ClearAllPoints();row.value:SetPoint('RIGHT',prompt,'TOPRIGHT',-14,-y-9)
  row.label:SetPoint('LEFT',prompt,'TOPLEFT',14,-y-9)
  row.label:SetText(price[1]);row.value:SetText(price[2])
  row.label:Show();row.value:Show()
  y=y+18
 end
 for i=#prices+1,#prompt.prices do
  prompt.prices[i].label:Hide();prompt.prices[i].value:Hide()
 end
 if warning then
  prompt.warning:ClearAllPoints();prompt.warning:SetPoint('TOPLEFT',14,-y-4)
  prompt.warning:SetText(warning);prompt.warning:Show()
  y=y+4+math.max(14,prompt.warning:GetStringHeight()or 0)
 else prompt.warning:Hide()end
 prompt:SetHeight(y+44)
 prompt:ClearAllPoints()
 prompt:SetPoint('BOTTOMRIGHT',anchor,'TOP',50,5)
 prompt:Show()
end
local function addUnique(list,value,limit)
 for i=#list,1,-1 do if lower(list[i])==lower(value)then table.remove(list,i)end end
 table.insert(list,1,value)
 if #list>limit then return table.remove(list)end
end
local function itemID(item)
 if type(item)=='number'then return item>0 and item%1==0 and item or nil end
 if type(item)=='string'then
  local id=tonumber(item:match('item:(%d+)')or item:match('^(%d+)$'))
  if id and id>0 then return id end
 end
end
local function itemRef(item)
 local ref=type(item)=='table'and item or {}
 local link=type(ref.link)=='string'and ref.link:find('item:%d+')and ref.link
  or (type(item)=='string'and item:find('item:%d+')and item or nil)
 local id=itemID(link)or itemID(ref.id or ref.itemID)or itemID(item)
 local name=ref.name or (link and link:match('|h%[(.-)%]|h'))
 if not name and not id and type(item)=='string'then name=item end
 if type(name)=='string'then name=trim(name)else name=nil end
 if name==''or id and name==('Item '..id)then name=nil end
 local prices=E.MarketPrices
 local key,suffix
 if prices and prices.Key then
  local resolved
  key,resolved,suffix=prices.Key(link or id or name)
  id=resolved or id
 end
 if id or name then return {id=id,link=link,name=name,key=key,suffix=suffix}end
end
local function itemKey(item)
 return item.key or (item.id and tostring(item.id)or 'name:'..lower(item.name))
end
local function resolveName(item)
 local name=item.id and GetItemInfo and GetItemInfo(item.link or item.id)
 if name and name~=''then item.name,item.nameHint=trim(name),nil end
 return item.name
end
local function capture(index)
 local name,texture,count,quality,_,_,minBid,_,buyout,_,_,owner=GetAuctionItemInfo('list',index)
 if not name or name==''or type(count)~='number'or count<1 or type(buyout)~='number'or buyout<0 then return end
 local link=GetAuctionItemLink('list',index)
 if type(link)~='string'or link==''then link=nil end
 if type(owner)~='string'or owner==''then owner=nil end
 return {index=index,name=name,texture=texture,count=count,quality=quality,price=buyout,buyout=buyout,
  minBid=minBid,owner=owner,link=link,itemID=itemID(link)}
end
local function same(a,b)
 return a and b and a.count==b.count and a.price==b.price
  and a.link and a.link==b.link and a.owner and a.owner==b.owner
end
local function marketKey()
 return (GetRealmName()or'')..'/'..(UnitFactionGroup('player')or'')
end
function A.GetPriceRecord(item,maxAge)
 local prices=E.MarketPrices
 if prices and prices.Get then return prices.Get(item,maxAge)end
 local history=EpochModsStormscionDB and EpochModsStormscionDB.auctionMarket
 local realm=history and history[marketKey()]
 local ref=itemRef(item)
 local name=ref and resolveName(ref)
 local record=realm and name and realm[lower(name)]
 if maxAge and record and (not record.time or time()-record.time>maxAge)then return end
 return record
end
function A.LastPrice(item,maxAge)
 local record=A.GetPriceRecord(item,maxAge)
 if record and (record.status=='empty'or record.status=='no_buyout')then return end
 return record and (record.unitPrice or record.market or record.lowest or record.price)
end
function A.GetSellPriceRecord(item)
 local record=A.GetPriceRecord(item,SELL_QUOTE_AGE)
 if record and record.status~='empty'and record.status~='no_buyout'and record.coverage~='external'
  and record.coverage~='legacy'and record.unitPrice then return record end
end
function A.Undercut(value)
 local s=settings()
 if value~=nil then s.undercutCopper=math.max(0,math.min(9999,math.floor(tonumber(value)or 0)))end
 return s.undercutCopper or 1
end
A.SameListing=same
-- Keep just the three cheapest independent sellers, even across pages.
local function addOffer(offers,owner,buyout,count)
 local seller,price=lower(owner:match('^[^-]+')or owner),buyout/count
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
local function observe(rows,source,complete,fullItems)
 local prices=E.MarketPrices
 if not prices or not prices.Observe then return end
 local offers={}
 for _,row in ipairs(rows)do
  offers[#offers+1]={name=row.name,link=row.link,itemID=row.itemID,count=row.count,buyout=row.buyout,owner=row.owner}
 end
 if #offers>0 then prices.Observe(offers,{source=source,complete=complete,fullItems=fullItems})end
end
local function markChecked(item,status,complete,source)
 local prices=E.MarketPrices
 if prices and prices.MarkChecked then
  prices.MarkChecked(item,status,{source=source or 'refresh',complete=complete,fullItems=complete})
 end
end
local function ownerIsPlayer(owner)
 if not owner then return false end
 local player=UnitName('player')
 return player and lower(owner:match('^[^-]+')or owner)==lower(player)
end
-- The win message identifies the item but carries no listing ID. Keep timed-out
-- items reserved while the client is running so a late win cannot credit a new bid.
local unconfirmed={}
local function buyable(lot,money)
 return lot and A.search and A.search.listings[lot] and not A.busy and not A.purchaseRefresh
  and not A.purchasePending and not unconfirmed[lower(lot.name)]
  and lot.itemID and lot.link and lot.owner and not ownerIsPlayer(lot.owner)and lot.price>0 and lot.price<=money
end
local function nextStack(money,need)
 if need==0 then return end
 local smallest,at
 for index,lot in ipairs(A.results or {})do
  if buyable(lot,money)then
   if not need or lot.count<=need then return lot,index end
   if not smallest or lot.price<smallest.price then smallest,at=lot,index end
  end
 end
 return smallest,at
end
local function enabled()return E.ModuleEnabled('auctions') and not conflict()end
local function scanScope()return settings().scanScope==1 and 1 or 2 end
local function professionPrice(name)return A.LastPrice(name,HISTORY_AGE)end
function A.ProfessionPriceProvider()
 if E.ModuleEnabled('auctions')then
  if E.MarketPrices or not conflict()then return professionPrice end
  return Atr_GetAuctionPrice
 end
end
local function label(text)if A.status then A.status:SetText(text or '')end end
local function redraw()
 if not A.panel or not A.panel:IsShown()then return end
 local visible=math.max(0,math.min(ROWS,math.floor((A.panel:GetHeight()-BUY_ROWS_TOP-BUY_FOOTER)/BUY_ROW_HEIGHT)))
 A.visibleRows=visible
 local green,white=ITEM_QUALITY_COLORS or {},{r=1,g=.91,b=.71}
 for i,row in ipairs(A.rows)do
  local index=(A.offset or 0)+i
  local lot=i<=visible and index<=math.min(((A.page or 0)+1)*PAGE_SIZE,A.total or 0)and A.results[index]
  local old=row.lot
  row.lot=lot
  if lot~=old then A.RefreshRowTooltip(row,lot)end
  if lot then
   row.icon:SetTexture(lot.texture)
   local color=green[lot.quality or -1] or white
   row.name:SetTextColor(color.r,color.g,color.b)
   row.name:SetText(lot.name)
   row.stack:SetText(lot.count)
   row.unit:SetText(A.UnitPriceText(lot.price,lot.count))
   row.total:SetText(amount(lot.price))
   row.owner:SetText(ownerIsPlayer(lot.owner)and 'Yours' or lot.owner or '')
   local picked=A.search and A.search.picked
   if picked and picked[lot] or not picked and A.selected==lot then row.selected:Show()else row.selected:Hide()end
   row:Show()
  else row:Hide()end
 end
 if A.scopeControl then A.scopeControl:SetText(scanScopes[scanScope()])end
 if A.scanButton then A.scanButton:SetText(A.pageScan and 'Stop scan' or 'Scan market')end
 if not A.buy then return end
 local money=GetMoney()
 A.PaintCart(money)
 if (A.page or 0)>0 then A.back:Enable()else A.back:Disable()end
 if ((A.page or 0)+1)*PAGE_SIZE<(A.total or 0)then A.next:Enable()else A.next:Disable()end
 A.pageLabel:SetText(A.term and A.total and A.total>0 and
  ('%d / %d'):format((A.page or 0)+1,math.ceil(A.total/PAGE_SIZE))or '')
end

-- The client has one untagged browse cache. Keep ownership of a sent page
-- until it settles or drains, even when its UI job has already been cancelled.
local driver=CreateFrame('Frame')
local session={nextSend=0}
local quote,refresh,recipeRefresh,tick
local function wake()driver:SetScript('OnUpdate',tick)end

local function querySpec(term,class,subclass,className,subclassName)
 return {term=term,needle=lower(term),class=class or 0,subclass=subclass or 0,
  className=className,subclassName=subclassName}
end
local function sameQuery(a,b)
 return a and b and a.needle==b.needle and a.class==b.class and a.subclass==b.subclass
  and a.filtered==b.filtered and a.getAll==b.getAll
end
local function scopeFor(query,item,page)
 return {query=query,item=item,page=page or 0,rows={},seen={},pages=0,checked=0}
end
local function nativeBrowseVisible()
 return AuctionFrameBrowse and AuctionFrameBrowse:IsVisible()
end
local function itemMatches(item,row)
 if not item.id then return lower(row.name)==lower(item.name)end
 if row.itemID~=item.id then return false end
 if item.suffix==nil then return true end
 local _,_,suffix=E.MarketPrices.Key(row.link)
 return suffix==item.suffix
end
local function pageLimit()
 local limit=AUCTION_QUERY_RESULT_LIMIT or MAX_AUCTION_RESULTS or MAX_AUCTION_ITEMS
 if type(limit)=='number'and limit>=PAGE_SIZE then return limit end
 if type(MAX_AUCTION_PAGES)=='number'and MAX_AUCTION_PAGES>0 then return MAX_AUCTION_PAGES*PAGE_SIZE end
end
local function readPage(getAll)
 local count,total=GetNumAuctionItems('list')
 if type(count)~='number'or type(total)~='number'or count<0 or not getAll and count>PAGE_SIZE or total<count then return end
 local rows,base,identity={},{},{}
 local ready,known=true,true
 for index=1,count do
  local row=capture(index)
  if not row then return end
  rows[index]=row
  local key=row.name..'\31'..row.count..'\31'..row.buyout
  base[index]=key
  identity[index]=key..'\31'..(row.link or '')..'\31'..(row.owner or '')..'\31'..(row.minBid or '')
  local missingSeller=row.buyout>0 and not row.owner
  if not row.itemID or missingSeller then ready=false end
  if not row.link or missingSeller then known=false end
 end
 table.sort(base)
 table.sort(identity)
 return {count=count,total=total,rows=rows,base=table.concat(base,'\30'),
  identity=table.concat(identity,'\30'),ready=ready,known=known}
end
local function samePage(a,b)
 return a and b and a.total==b.total and a.base==b.base
  and (a.identity==b.identity or not a.known or not b.known)
end
local function pageShape(data,page,getAll)
 if getAll then return data.count==data.total end
 if page==nil then return data.count>0 end
 local remaining=data.total-page*PAGE_SIZE
 return remaining>=0 and data.count==math.min(remaining,PAGE_SIZE)
  and (data.count>0 or page==0 and data.total==0)
end
local function matchesQuery(rows,query,item)
 for _,row in ipairs(rows)do
  if query.needle~=''and not lower(row.name):find(query.needle,1,true)
   and not (item and item.id and row.itemID==item.id)then return false end
  if query.className and row.link and GetItemInfo then
   local _,_,_,_,_,class,subclass=GetItemInfo(row.link)
   if class and lower(class):gsub('s$','')~=lower(query.className):gsub('s$','')
    or query.subclassName and subclass and lower(subclass):gsub('s$','')~=lower(query.subclassName):gsub('s$','') then
    return false
   end
  end
 end
 return true
end
local function validatePage(data,pending)
 if data and pending.job and pending.job.singlePage and data.count==0 and data.total<=pending.page*PAGE_SIZE then
  return true
 end
 if not data or not pageShape(data,pending.page,pending.getAll)then return false,'Incomplete auction page' end
 local scope=pending.scope
 if scope and scope.total and scope.total~=data.total then return false,'The result count changed' end
 if pending.query and not matchesQuery(data.rows,pending.query,scope and scope.item)then
  return false,'Unrelated auction page'
 end
 if scope then
  for _,previous in ipairs(scope.seen[data.base]or {})do
   if samePage(data,previous)then return false,'Repeated auction page' end
  end
 end
 -- An unchanged cache is useful only if we already know which request
 -- populated it. An empty page has no item identity and gets the full grace.
 if data.count>0 and samePage(data,pending.before)and not pending.sameRequest then
  local query,cache=pending.query,session.cache
  -- A broad search for "Leather" can already be the entire result for
  -- "Medium Leather". Accept that equivalent page only after a fresh event
  -- and the full grace period, with known sellers and an exact item match.
  if scope and scope.item and pending.page==0 and data.known and data.count==data.total
   and cache and cache.page==0 and samePage(data,cache.data)and not cache.query.filtered
   and cache.query.class==0 and cache.query.subclass==0 and not cache.query.getAll
   and query.needle:find(cache.query.needle,1,true)then
   for _,row in ipairs(data.rows)do
    if not itemMatches(scope.item,row)then return false,'Unchanged auction cache'end
   end
   return true,nil,true
  end
  local limit=scope and scope.marketScan and data.ready and pending.page==0 and query.subclass>0 and cache
   and cache.query.class==query.class and cache.query.subclass==0 and samePage(data,cache.data)and pageLimit()
  -- A subclass can start with the same capped prefix as its parent. It is
  -- useful as a partial sample, and the cap still prevents complete coverage.
  if not limit or data.total<limit then return false,'Unchanged auction cache' end
 end
 return true
end
local function settled(pending,now)
 if not pending.eventAt or now<(pending.nextRead or 0)then return end
 pending.nextRead=now+(pending.getAll and SEARCH_INTERVAL or QUERY_RETRY)
 local data=readPage(pending.getAll)
 local valid,reason,waitForGrace=validatePage(data,pending)
 if not valid then pending.candidate=nil;pending.rejected=reason;return end
 local candidate=pending.candidate
 if not candidate or not samePage(data,candidate.data)then
  candidate={data=data,since=now};pending.candidate=candidate
 end
 local enriched=now-candidate.since>=ENRICH_TIME
 if (enriched or not waitForGrace and data.count>0 and data.ready)and now-math.max(pending.eventAt,candidate.since)>=SETTLE_TIME then
  return data
 end
end

local function captureNative(data,pending)
 if data.count==0 then return end
 local signature=data.total..'\30'..data.identity
 if session.nativeSignature==signature then return end
 session.nativeSignature=signature
 local limit=pageLimit()
 local complete=(pending.getAll or pending.page==0)and data.total==data.count and data.ready
  and (not limit or data.total<limit)
 local full=pending.query and not pending.query.filtered and not pending.interrupted
 observe(data.rows,'native',complete==true,complete==true and full==true)
end
local function listUpdated()
 local now=GetTime()
 local pending=session.foreign or session.flight
 if not pending then
  if session.origin=='ours'or now<(session.blockedUntil or 0)or not nativeBrowseVisible()then return end
  local native=session.nativeContext
  pending=session.native or {page=AuctionFrameBrowse.page,getAll=native and native.getAll,query=native and native.query,
   interrupted=native and native.interrupted,
   deadline=now+ENRICH_TIME+SETTLE_TIME+1}
  session.native=pending
 end
 pending.eventAt=now
 wake()
end
local function externalQuery(term,minLevel,maxLevel,slot,class,subclass,page,usable,quality,getAll)
 if not session.open or session.sending then return end
 local now=GetTime()
 local browsing=nativeBrowseVisible()
 if browsing then session.manualBrowse=true end
 -- A stock or third-party request can replace our page. Retry it from the
 -- same cursor only after the outside request has released the browse cache.
 local interrupted=session.flight~=nil or session.foreign~=nil
 local query=querySpec(type(term)=='string'and term or '',class,subclass)
 query.filtered=(tonumber(minLevel)or 0)>0 or (tonumber(maxLevel)or 0)>0 or (tonumber(slot)or 0)>0
  or usable==true or usable==1 or (tonumber(quality)or 0)>0 or nil
 query.getAll=(getAll==true or getAll==1)or nil
 local before,cache=readPage(query.getAll),session.cache
 local sameRequest=cache and cache.page==page and sameQuery(cache.query,query) and samePage(cache.data,before)
 session.live,session.native,session.flight,session.hold=nil,nil,nil,nil
 session.nativeSignature=nil
 session.origin='external'
 session.foreign={query=query,getAll=query.getAll,interrupted=interrupted,before=before,sameRequest=sameRequest,
  page=type(page)=='number'and page or nil,deadline=now+RESPONSE_WAIT+LATE_GRACE,
  capture=browsing}
 session.nextSend=math.max(session.nextSend,now+SEARCH_INTERVAL)
 wake()
end
local function cancel(job)if job then job.cancelled=true end end

local function consume(job,data)
 local scope=job.scope
 if job.singlePage then job.finish(job,true,nil,data);return end
 local page=scope.page
 scope.total=scope.total or data.total
 scope.retried=nil
 scope.pages=scope.pages+1
 scope.checked=scope.checked+data.count
 local seen=scope.seen[data.base]or {}
 scope.seen[data.base]=seen
 seen[#seen+1]={base=data.base,identity=data.identity,total=data.total,known=data.known}
 local rows={}
 for _,row in ipairs(data.rows)do
  row.page=page
  if not scope.item or itemMatches(scope.item,row)then
   rows[#rows+1]=row
   scope.rows[#scope.rows+1]=row
   if not row.itemID or row.buyout>0 and not row.owner then scope.unidentified=true end
   if scope.item and not scope.item.id then
    local key=row.link and E.MarketPrices and E.MarketPrices.Key(row.link)or row.itemID
    if not key or scope.matchedKey and key~=scope.matchedKey then scope.unidentified=true end
    scope.matchedKey=scope.matchedKey or key
   end
  elseif scope.item and scope.item.id and not row.itemID and lower(row.name)==lower(scope.item.name)then
   scope.unidentified=true
  end
 end
 local limit=pageLimit()
 local capped=limit and data.total>=limit
 local endOffset=page*PAGE_SIZE+data.count
 local last=endOffset>=data.total or (capped or false)and endOffset>=limit
 local complete=last and not capped and (scope.marketScan or not scope.unidentified) and scope.exactCoverage~=false
 local problem=capped and 'Result cap reached' or not scope.marketScan and scope.unidentified
  and 'Item or seller details unavailable' or nil
 if job.onPage then job.onPage(job,rows,data,complete,capped)end
 if job.scope~=scope or job.cancelled then return end
 if last then job.finish(job,complete,problem)
 else scope.page=page+1 end
end

local function pollOutside(now)
 local pending=session.foreign or session.native
 if not pending then return end
 local data=settled(pending,now)
 if not data and now<pending.deadline then return end
 if session.foreign then
  session.foreign=nil
  session.nativeContext=data and {query=pending.query,getAll=pending.getAll,interrupted=pending.interrupted}or nil
  session.cache=data and {query=pending.query,page=pending.page,data=data}or nil
  session.blockedUntil=now+SETTLE_TIME
  if data and pending.capture then captureNative(data,pending)end
 else
  session.native=nil
  if data then captureNative(data,pending)end
 end
end
local function pollActive(now)
 local flight=session.flight
 if not flight then return end
 local data=settled(flight,now)
 if data then
  session.flight=nil
  session.cache={query=flight.query,page=flight.page,data=data}
  if not flight.job.cancelled then
   session.live=session.cache
   session.live.search=flight.job.search or (flight.job==A.busy and flight.job or nil)
   consume(flight.job,data)
  end
 elseif now>=flight.deadline then
  session.flight=nil
  session.blockedUntil=now+LATE_GRACE
  if not flight.job.cancelled then
   local job=flight.job
   local reason=flight.rejected or 'No auction response'
   local changed=reason=='The result count changed'
   if job==A.purchaseRefresh and not flight.scope.retried then
    flight.scope.retried=true
    label('The auction page stalled. Retrying…')
   elseif not flight.scope.retried and not job.singlePage and not (changed and flight.scope.restarted)
    and (not flight.scope.marketScan or changed)then
    -- Restart a moving result set from page one. Otherwise retry this cursor once.
    if changed then
     if job.restart then job.restart(job) end
     job.scope=scopeFor(flight.query,flight.scope.item)
     job.scope.exactCoverage=flight.scope.exactCoverage
     job.scope.marketScan=flight.scope.marketScan
     job.scope.restarted=true
    end
    job.scope.retried=true
    if job==A.pageScan then job.onSend(job,'Retrying')end
    if job==A.busy then label('Auction results stalled. Retrying…')end
   else job.finish(job,false,reason)end
  end
 end
end

tick=function()
 if not session.open then driver:SetScript('OnUpdate',nil);return end
 local now=GetTime()
 pollOutside(now)
 pollActive(now)
 if A.purchasePending then return end
 local buyJob=A.purchaseRefresh or A.busy
 if buyJob then
  buyJob.pageDeadline=buyJob.pageDeadline or now+SLOT_WAIT+2*(RESPONSE_WAIT+2*LATE_GRACE)
  if now>=buyJob.pageDeadline then
   cancel(buyJob)
   buyJob.finish(buyJob,false,'Auction results timed out')
  end
 end
 if session.hold then
  if now<session.hold.untilTime then return end
  session.hold=nil
 end
 if session.flight or session.foreign or session.native then return end
 local job=A.purchaseRefresh or quote or A.busy or refresh or A.pageScan or recipeRefresh
 if not job then driver:SetScript('OnUpdate',nil);return end
 -- Leave native search results and the live Market buy page under player control.
 if job==recipeRefresh and (now<job.startAt or A.search or A.sell and A.sell.posting
  or session.manualBrowse and nativeBrowseVisible())then return end
 if not enabled()or now<session.nextSend or now<(session.blockedUntil or 0)then return end
 if job.prepare and not job.prepare(job,now)then return end
 job.waitUntil=job.waitUntil or (now+(job==A.purchaseRefresh and RESPONSE_WAIT or SLOT_WAIT))
 if now<(job.retryAt or 0)then return end
 local canSend=CanSendAuctionQuery('list')
 if not canSend or canSend==0 then
  if now>=job.waitUntil then job.finish(job,false,'The auction house stayed busy')
  else job.retryAt=now+QUERY_RETRY end
  return
 end
 local scope=job.scope
 local query,page=scope.query,scope.page
 local before,cache=readPage(),session.cache
 session.flight={job=job,scope=scope,query=query,page=page,before=before,
  sameRequest=cache and cache.page==page and sameQuery(cache.query,query) and samePage(cache.data,before),
  deadline=now+RESPONSE_WAIT+LATE_GRACE}
 session.live,session.native,session.nativeContext,session.origin=nil,nil,nil,'ours'
 session.nextSend=now+(job==A.pageScan and job.watched and SCAN_INTERVAL or SEARCH_INTERVAL)
 job.waitUntil,job.retryAt=nil,nil
 if job.onSend then job.onSend(job)end
 session.sending=true
 local class,subclass=query.class,query.subclass
 -- The stock Browse frame leaves these unset for an unrestricted search.
 if class==0 then class=nil end
 if subclass==0 then subclass=nil end
 local ok=pcall(QueryAuctionItems,query.term,'','',nil,class,subclass,page,nil,nil)
 session.sending=nil
 if not ok then
  session.flight=nil
  session.blockedUntil=now+LATE_GRACE
  if (job==A.busy or job==A.purchaseRefresh)and not scope.retried then
   scope.retried=true
   label('Auction query could not be sent. Retrying…')
  else job.finish(job,false,'Auction query could not be sent')end
 end
end

local function quoteEstimate(offers)
 -- The second offer corroborates the low end when there are three sellers.
 local corroborated=#offers==PRICE_SELLERS
 local offer=offers[corroborated and 2 or 1]
 if offer then return {buyout=offer.buyout,count=offer.count,corroborated=corroborated}end
end
function A.CancelSellQuote()
 cancel(quote);quote=nil
end
local function quotePage(job,rows,_,complete)
 local scope=job.scope
 observe(complete and scope.rows or rows,'sell',complete,complete)
end
local function finishQuote(job,complete)
 quote=nil
 local offers,bySize={},{}
 local units,unknown=0,false
 for _,row in ipairs(job.scope.rows)do
  units=units+row.count
  if row.buyout>0 then
   if not row.owner then unknown=true
   elseif not ownerIsPlayer(row.owner)then
    local stackOffers=bySize[row.count]or {}
    bySize[row.count]=stackOffers
    addOffer(stackOffers,row.owner,row.buyout,row.count)
    addOffer(offers,row.owner,row.buyout,row.count)
   end
  end
 end
 for stack,stackOffers in pairs(bySize)do bySize[stack]=quoteEstimate(stackOffers)end
 local raw=offers[1]
 if complete and #job.scope.rows==0 then markChecked(job.scope.item,'empty',true,'sell')end
 local lowestOffer=raw and {buyout=raw.buyout,count=raw.count}
 job.callback({units=units,listings=#job.scope.rows,lowest=quoteEstimate(offers),lowestOffer=lowestOffer,bySize=bySize,
  read=job.scope.pages>0,complete=complete,priced=complete and not unknown})
end
function A.RequestSellQuote(name,link,callback)
 local item=itemRef({name=name,link=link})
 local owned=A.extraPanels and A.extraPanels.owned
 local visible=A.sell and A.sell:IsVisible()or owned and owned:IsVisible()
 if not item or not item.id or not resolveName(item)or type(callback)~='function'or not session.open or not enabled()
  or not visible then return false end
 A.CancelSellQuote()
 quote={scope=scopeFor(querySpec(item.name),item),onPage=quotePage,finish=finishQuote,callback=callback}
 wake()
 return true
end

local function finishRefresh(batch,reason)
 if batch==recipeRefresh then recipeRefresh=nil
 elseif batch==refresh then refresh=nil
 else return end
 cancel(batch)
 local scope=batch.scope
 if scope then
  markChecked(scope.item,'partial',false)
  batch.results[#batch.results+1]={item=scope.item,status='partial',pages=scope.pages,
   listings=#scope.rows,reason=reason}
  batch.scope=nil
 end
 for i=batch.index,#batch.items do
  local item=batch.items[i]
  if not scope or item~=scope.item then
   batch.results[#batch.results+1]={item=item,status='cancelled',reason=reason}
  end
 end
 local summary={label=batch.label,results=batch.results,completed=batch.completed,total=#batch.items,
  complete=batch.completed==#batch.items,cancelled=reason~=nil,reason=reason}
 if batch.callback then
  local ok,message=pcall(batch.callback,summary)
  if not ok then
   if geterrorhandler then geterrorhandler()(message)else error(message)end
  end
 end
end
local function cancelRefresh(reason)
 if refresh then finishRefresh(refresh,reason)end
end
local function refreshPage(job,rows,_,complete)
 observe(complete and job.scope.rows or rows,'refresh',complete,complete)
end
local function rememberRecipeAttempt(job)
 if job.watchSettings then job.watchSettings.recipePriceCursor=itemKey(job.items[job.index])end
end
-- Match tradable variants, excluding the unique instance and viewer level.
-- Price history may combine enchantments; a listing comparison must not.
function A.ListingKey(link)
 local payload=type(link)=='string'and (link:match('^item:([%d:%-]+)$')or link:match('|Hitem:([%d:%-]+)|h'))
 if not payload then return end
 local fields={}
 for field in (payload..':'):gmatch('(.-):')do
  if field~=''and not field:match('^%-?%d+$')then return end
  fields[#fields+1]=tonumber(field)or 0
  if #fields==7 then break end
 end
 if not fields[1] or fields[1]<=0 then return end
 for i=#fields+1,7 do fields[i]=0 end
 return table.concat(fields,':')
end
local function finishRefreshItem(job,complete,reason)
 local scope=job.scope
 local item=scope and scope.item or job.items[job.index]
 local listings=scope and #scope.rows or 0
 local status=complete and (listings==0 and 'empty' or 'complete')or 'partial'
 if status=='complete'then
  local buyout
  for _,row in ipairs(scope.rows)do
   if row.buyout>0 and not ownerIsPlayer(row.owner)then buyout=true;break end
  end
  if not buyout then status='no_buyout'end
 end
 markChecked(item,status,complete)
 rememberRecipeAttempt(job)
 local result={item=item,status=status,pages=scope and scope.pages or 0,listings=listings,reason=reason}
 if job.listings and complete then
  local offers={}
  for _,row in ipairs(scope.rows)do
   if row.buyout>0 and not ownerIsPlayer(row.owner)then
    local key=A.ListingKey(row.link)
    if not key or not row.owner then offers=nil;break end
    local unit=row.buyout/row.count
    if not offers[key]or offers[key]>unit then offers[key]=unit end
   end
  end
  result.competitors=offers
 end
 job.results[#job.results+1]=result
 job.scope=nil;job.index=job.index+1;job.nameDeadline=nil
 if complete then job.completed=job.completed+1 end
 if job.index>#job.items then finishRefresh(job)end
end
local function prepareRefresh(job,now)
 if job.scope then return true end
 local item=job.items[job.index]
 job.nameDeadline=job.nameDeadline or now+RESPONSE_WAIT
 if now<(job.nameRetry or 0)then return false end
 local name=resolveName(item)
 if not name or name==''then
  if now>=job.nameDeadline then finishRefreshItem(job,false,'Item name unavailable')
  else job.nameRetry=now+QUERY_RETRY end
  return false
 end
 job.nameRetry=nil
 markChecked(item,'pending',false)
 job.scope=scopeFor(querySpec(trim(name)),item)
 return true
end
local function newRefresh(items,labelText,onFinish)
 return {items=items,index=1,completed=0,results={},label=labelText,
  callback=type(onFinish)=='function'and onFinish or nil,prepare=prepareRefresh,onPage=refreshPage,finish=finishRefreshItem}
end
function A.QueuePriceRefresh(items,labelText,onFinish,listings)
 if not session.open or session.leaving or not enabled()then return false,'Market queries are unavailable' end
 if refresh then return false,'A price refresh is already queued' end
 if type(items)~='table'then return false,'Provide items to refresh' end
 local refs,seen={},{}
 for _,value in ipairs(items)do
  local item=itemRef(value)
  if item then
   local key=itemKey(item)
   if not seen[key]then refs[#refs+1]=item;seen[key]=true end
  end
 end
 if #refs==0 then return false,'No items to refresh' end
 refresh=newRefresh(refs,labelText,onFinish)
 refresh.listings=listings==true
 wake()
 return true
end
function A.CancelPriceRefresh()
 if not refresh then return false end
 cancelRefresh('Price refresh cancelled')
 return true
end

function A.TrackRecipePrices(items)
 if type(items)~='table'then return false,'Provide recipe items to track' end
 local s=settings()
 local watch=s.recipePriceWatch or {}
 local found=false
 for _,value in ipairs(items)do
  local item=type(value)=='table'and itemRef(value)
  if item then
   local key=itemKey(item)
   local saved=watch[key]or {}
   saved.id=item.id or saved.id
   saved.name=item.name or saved.name
   saved.link=item.link or saved.link
   watch[key]=saved
   found=true
  end
 end
 if not found then return false,'No recipe items to track' end
 s.recipePriceWatch=watch
 return true
end
local function recipeItems(s,automatic)
 local watch=s.recipePriceWatch or {}
 local keys,items={},{}
 local lastCheck=automatic and E.MarketPrices and E.MarketPrices.LastCompleteCheck
 local now=time()
 for key in pairs(watch)do
  local checked=lastCheck and lastCheck(key)
  if not checked or checked>now or now-checked>=86400 then keys[#keys+1]=key end
 end
 table.sort(keys)
 -- Reopen after the last attempt, even if its response never arrived.
 local first=1
 if s.recipePriceCursor then
  for i,key in ipairs(keys)do
   if key>s.recipePriceCursor then first=i;break end
  end
 end
 for offset=0,#keys-1 do
  local index=(first+offset-1)%#keys+1
  local item=itemRef(watch[keys[index]])
  if item then items[#items+1]=item end
 end
 return items
end
function A.RecipePriceAutoRefresh(value)
 local s=settings()
 if value~=nil then
  s.autoRefreshRecipePrices=value
  if not value and recipeRefresh then finishRefresh(recipeRefresh,'Automatic recipe refresh disabled')end
 end
 return s.autoRefreshRecipePrices~=false
end
function A.RefreshRecipePrices(onFinish)
 local s=settings()
 local ok,reason=A.QueuePriceRefresh(recipeItems(s),'Tracked recipe prices',onFinish)
 if ok then refresh.watchSettings,refresh.onSend=s,rememberRecipeAttempt end
 return ok,reason
end
local function startRecipeRefresh()
 if session.recipeAutoStarted or not enabled()or not A.RecipePriceAutoRefresh()then return end
 local s=settings()
 local items=recipeItems(s,true)
 session.recipeAutoStarted=true
 if #items==0 then return end
 recipeRefresh=newRefresh(items,'Tracked recipe prices')
 recipeRefresh.watchSettings,recipeRefresh.onSend=s,rememberRecipeAttempt
 recipeRefresh.startAt=GetTime()+SEARCH_INTERVAL
 wake()
end

local function watchNames()
 local s=settings()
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
 table.sort(names)
 return names
end
local function auctionLabels(...)
 return {n=select('#',...),...}
end
local function scanRoots(watched)
 local roots={}
 if watched then
  for _,name in ipairs(watchNames())do roots[#roots+1]={name=name,query=querySpec(name)}end
  return roots,#roots
 end
 local classes=GetAuctionItemClasses and auctionLabels(GetAuctionItemClasses())or {n=0}
 local stock=classes.n>=12 -- Wrath's localized Browse order has Trade Goods sixth.
 local hasTradeGoods,hasReagents
 for index=1,classes.n do
  local name=classes[index]
  if type(name)=='string'and name~=''then
   local needle=lower(name)
   local reagents=needle=='reagent'or needle=='reagents'
   local trade=needle=='trade goods'or needle=='tradegoods'or needle=='profession materials'
   local equipment=needle=='weapon'or needle=='weapons'or needle=='armor'
   if stock and index<=2 then equipment=true end
   hasTradeGoods,hasReagents=hasTradeGoods or trade,hasReagents or reagents
   roots[#roots+1]={name=name,query=querySpec('',index,0,name),priority=(trade or reagents)and 1 or equipment and 3 or 2}
  end
 end
 if stock and not hasTradeGoods then
  for _,root in ipairs(roots)do if root.query.class==6 then root.priority=1 end end
 end
 table.sort(roots,function(a,b)
  return a.priority==b.priority and a.query.class<b.query.class or a.priority<b.priority
 end)
 if #roots==0 then return {{name='All items',query=querySpec('')}},1 end
 if not stock or hasReagents then return roots,#roots end
 -- Stock Browse has no separate Reagent filter. Give trade goods a head start,
 -- then page the unfiltered market once so classes without a filter are visible.
 local index=1
 while roots[index]and roots[index].priority==1 do index=index+1 end
 table.insert(roots,index,{name='All listings',query=querySpec(''),sweep=true})
 return roots,index
end
local function checkpoint(watched,roots)
 local db=EpochModsStormscionDB
 db.auctionScanProgress=db.auctionScanProgress or {}
 local prices=E.MarketPrices
 local realm=prices and prices.MarketKey and prices.MarketKey()or marketKey()
 local key=realm..(watched and '/watched' or '/all')
 local names=watched and {} or {'2'}
 for _,root in ipairs(roots)do names[#names+1]=watched and root.name or root.query.class..':'..root.name end
 local signature=table.concat(names,'\31')
 local saved=db.auctionScanProgress[key]
 if not saved or saved.signature~=signature or saved.finished then
  saved={signature=signature,categories={}}
  db.auctionScanProgress[key]=saved
 end
 local now=time()
 for index,category in pairs(saved.categories)do
  if not category.completedAt or now-category.completedAt>=SCAN_CHECKPOINT_AGE then
   saved.categories[index]=nil
  end
 end
 return saved
end
local function scanProgress(job,message)
 local sweep=job.roots[job.index]and job.roots[job.index].sweep and job.scope
 local progress={listings=job.listings,pages=job.pages,buyouts=job.buyouts,completed=job.completed,
  total=job.total,complete=job.completed==job.total,unresolved=job.unresolved,reason=message}
 if sweep and sweep.pages>0 then
  progress.listings,progress.pages,progress.buyouts=job.rootCount,job.rootPages,job.rootOffers
  progress.unresolved=job.rootUnresolved
 end
 A.ScanProgress=progress
 local summary=('%s · %d/%d searches complete · %d listings · %d buyouts'):format(
  job.watched and 'Watched' or 'All items',progress.completed,progress.total,progress.listings,progress.buyouts)
 if progress.unresolved>0 then summary=summary..(' · %d missing details'):format(progress.unresolved)end
 label(message and (summary..' · '..message)or summary)
end
local function stopScan(reason)
 local job=A.pageScan
 if not job then return end
 cancel(job);A.pageScan=nil
 scanProgress(job,reason or 'Stopped')
 redraw()
end
local function scanScopeFor(job,query)
 local scope=scopeFor(query)
 scope.marketScan=not job.watched or nil
 return scope
end
local function addCheckpoint(job,category)
 job.listings=job.listings+category.listings;job.pages=job.pages+category.pages;job.buyouts=job.buyouts+category.buyouts
 job.unresolved=job.unresolved+(category.unresolved or 0);job.completed=job.completed+1
end
local function startRoot(job)
 while job.index<=job.total do
  local root=job.roots[job.index]
  if not job.saved.categories[job.index]then
   job.scope=scanScopeFor(job,root.query)
   job.rootCount,job.rootPages,job.rootOffers,job.rootUnresolved=0,0,0,0
   job.parts,job.part,job.expected,job.rootPartial,job.rootReason=nil,nil,nil,nil,nil
   return true
  end
  job.index=job.index+1
 end
 job.saved.finished=job.completed==job.total
 stopScan(job.saved.finished and 'Finished' or job.partialReason or 'Partial scan')
end
local function splitRoot(job,total)
 local query=job.scope.query
 if job.parts or query.class==0 or not GetAuctionItemSubClasses then return false end
 local classes=auctionLabels(GetAuctionItemSubClasses(query.class))
 local parts={}
 for index=1,classes.n do
  local name=classes[index]
  if type(name)=='string'and name~=''then parts[#parts+1]=querySpec('',query.class,index,query.className,name)end
 end
 if #parts==0 then return false end
 job.listings=job.listings-job.rootCount;job.pages=job.pages-job.rootPages;job.buyouts=job.buyouts-job.rootOffers
 job.unresolved=job.unresolved-job.rootUnresolved
 job.rootCount,job.rootPages,job.rootOffers,job.rootUnresolved=0,0,0,0
 job.parts,job.part,job.expected=parts,1,total
 job.scope=scanScopeFor(job,parts[1])
 return true
end
local function scanMissing(row)
 return not row.itemID or row.buyout>0 and not row.owner
end
local function scanObservations(rows)
 local names,full,partial={},{},{}
 for _,row in ipairs(rows)do if scanMissing(row)then names[lower(row.name)]=true end end
 for _,row in ipairs(rows)do
  local list=names[lower(row.name)]and partial or full
  list[#list+1]=row
 end
 observe(full,'scan',true,true)
 observe(partial,'scan',false,false)
end
local function scanPage(job,rows,data,complete,capped)
 local scope=job.scope
 local sweep=job.roots[job.index].sweep
 if sweep and capped then
  observe(rows,'scan',false,false)
  job.finish(job,false,'Unfiltered market reached the result cap')
  return
 end
 if capped and splitRoot(job,data.total)then return end
 local buyouts,unresolved=0,0
 for _,row in ipairs(rows)do
  if row.buyout>0 and row.owner and not ownerIsPlayer(row.owner)then buyouts=buyouts+1 end
  if scanMissing(row)then unresolved=unresolved+1 end
 end
 job.rootCount=job.rootCount+data.count;job.listings=job.listings+data.count
 job.rootOffers=job.rootOffers+buyouts;job.buyouts=job.buyouts+buyouts
 job.rootPages=job.rootPages+1;job.pages=job.pages+1
 job.rootUnresolved=job.rootUnresolved+unresolved;job.unresolved=job.unresolved+unresolved
 if complete and scope.marketScan and scope.unidentified then scanObservations(scope.rows)
 else observe(complete and scope.rows or rows,'scan',complete,complete)end
 scanProgress(job)
end
local function finishScanScope(job,complete,reason)
 if reason=='The auction house stayed busy'then stopScan(reason);return end
 if job.roots[job.index].sweep then
  if complete then
   job.listings,job.pages,job.buyouts,job.unresolved=job.rootCount,job.rootPages,job.rootOffers,job.rootUnresolved
   job.completed=job.total
   job.index=job.total+1
   startRoot(job)
   return
  end
  job.listings=job.listings-job.rootCount;job.pages=job.pages-job.rootPages;job.buyouts=job.buyouts-job.rootOffers
  job.unresolved=job.unresolved-job.rootUnresolved
  job.total=#job.roots
  for index=job.index+1,job.total do
   local category=job.saved.categories[index]
   if category then addCheckpoint(job,category)end
  end
 end
 if not complete and job.scope.pages>0 and (reason=='Repeated auction page'or reason=='Incomplete auction page')
  and splitRoot(job,job.scope.total)then return end
 job.rootPartial=job.rootPartial or not complete
 job.rootReason=job.rootReason or reason
 if job.parts and job.part<#job.parts then
  job.part=job.part+1
  job.scope=scanScopeFor(job,job.parts[job.part])
  return
 end
 if not job.rootPartial and (not job.expected or job.rootCount>=job.expected)then
  job.saved.categories[job.index]={listings=job.rootCount,pages=job.rootPages,buyouts=job.rootOffers,
   unresolved=job.rootUnresolved,completedAt=time()}
  job.completed=job.completed+1
 else
  job.partialReason=job.rootReason or job.partialReason or 'Partial category'
 end
 job.index=job.index+1
 if startRoot(job)then scanProgress(job,reason)end
end
local function scanSending(job,action)
 local scope=job.scope
 local name=scope.query.subclassName or job.roots[job.index].name
 scanProgress(job,('%s%s, page %d'):format(action and (action..' ')or '',name,scope.page+1))
end
local function restartScanScope(job)
 local scope=job.scope
 local buyouts,unresolved=0,0
 for _,row in ipairs(scope.rows)do
  if row.buyout>0 and row.owner and not ownerIsPlayer(row.owner)then buyouts=buyouts+1 end
  if scanMissing(row)then unresolved=unresolved+1 end
 end
 job.rootCount=job.rootCount-scope.checked;job.listings=job.listings-scope.checked
 job.rootPages=job.rootPages-scope.pages;job.pages=job.pages-scope.pages
 job.rootOffers=job.rootOffers-buyouts;job.buyouts=job.buyouts-buyouts
 job.rootUnresolved=job.rootUnresolved-unresolved;job.unresolved=job.unresolved-unresolved
end
local function startScan()
 if A.pageScan then return false end
 local watched=scanScope()==1
 local roots,total=scanRoots(watched)
 if #roots==0 then label('Add or search for an item before scanning watched items.');return false end
 local saved=checkpoint(watched,roots)
 local job={watched=watched,roots=roots,saved=saved,index=1,total=total,listings=0,pages=0,buyouts=0,completed=0,unresolved=0,
  onPage=scanPage,onSend=scanSending,finish=finishScanScope,restart=restartScanScope}
 for index=1,total do
  local category=saved.categories[index]
  if category then addCheckpoint(job,category)end
 end
 A.pageScan=job
 startRoot(job)
 scanProgress(job,'Waiting for a query slot')
 wake();redraw()
 return true
end

local function buyOrder(a,b)
 local first,second=a.price*b.count,b.price*a.count
 if first~=second then return first<second end
 if a.price~=b.price then return a.price<b.price end
 if a.page~=b.page then return a.page<b.page end
 return a.index<b.index
end
local function showPage(page)
 local last=math.max(0,math.ceil((A.total or 0)/PAGE_SIZE)-1)
 A.page=math.max(0,math.min(page,last));A.offset=A.page*PAGE_SIZE
 redraw()
end
local function shoppingNeed(item)
 local target=item and item.targetStock
 if not target then return end
 local prices=E.MarketPrices
 local stock=A.ItemsOwned and A.ItemsOwned(item)
 if stock==nil and prices and prices.BagCount then stock=prices.BagCount(item)end
 if stock then return math.max(0,target-stock)end
end
local function buyProgress(job,reason)
 local scope=job.scope
 local count=scope and scope.checked or 0
 local pages=scope and scope.pages or 0
 local needed=shoppingNeed(job.item)
 label(('%d buyouts · %d listings checked · %d pages%s · %s'):format(
  A.total or 0,count,pages,needed and (' · %d still needed'):format(needed)or '',reason or 'Searching…'))
end
local function finishBuy(job,complete,reason)
 A.busy=nil
 if job.retaining and (complete or job.scope and job.scope.pages>0)then
  A.results,A.total,A.selected=job.results,#job.results,nil
  showPage(A.page)
 end
 if complete and job.scope.item and job.scope.item.id and #job.scope.rows==0 then
  markChecked(job.scope.item,'empty',true,'buy')
 end
 buyProgress(job,complete and 'Finished' or ('Partial results · '..(reason or 'Scope incomplete')))
 redraw()
end
local function buyPage(job,rows,_,complete)
 local scope=job.scope
 job.pageDeadline=nil
 observe(complete and scope.rows or rows,'buy',complete,complete and scope.item~=nil)
 for _,row in ipairs(rows)do
  if row.buyout>0 and row.count>=job.minQty and row.buyout<=job.maxCopper*row.count then
   job.listings[row]=true
   job.results[#job.results+1]=row
  end
 end
 table.sort(job.results,buyOrder)
 if not job.retaining then A.results,A.total=job.results,#job.results end
 buyProgress(job)
 redraw()
end
local function restartBuy(job)
 job.results,job.listings={},{}
 job.retaining=true
 A.selected=nil
 A.DismissOrder()
end
local function prepareBuy(job,now)
 if job.scope then return true end
 if now<(job.nameRetry or 0)then return false end
 local name=resolveName(job.item)
 if not name then
  job.nameDeadline=job.nameDeadline or now+RESPONSE_WAIT
  if now>=job.nameDeadline then finishBuy(job,false,'Item name unavailable')end
  job.nameRetry=now+QUERY_RETRY
  return false
 end
 local term=job.term or trim(name)
 A.term=term
 if A.box and A.box:GetText()==''then A.box:SetText(term)end
 job.scope=scopeFor(querySpec(term),job.item)
 job.scope.exactCoverage=not job.item.nameHint and lower(name):find(lower(term),1,true)~=nil
 return true
end
local function startBuy(term,item,minQty,maxCopper,recent)
 A.StopBatch()
 cancel(A.busy);cancel(A.purchaseRefresh)
 A.purchaseRefresh,session.hold,session.confirmation=nil,nil,nil
 local previous=A.search
 local displayTerm=term or item and item.name
 local job={term=term,item=item,minQty=math.max(1,tonumber(minQty)or 1),maxCopper=tonumber(maxCopper)or math.huge,
  results={},listings={},onPage=buyPage,finish=finishBuy,prepare=prepareBuy,restart=restartBuy}
 local oldItem=previous and previous.item
 job.retaining=previous and displayTerm==A.term and previous.minQty==job.minQty and previous.maxCopper==job.maxCopper
  and (not oldItem and not item or oldItem and item and oldItem.id==item.id and oldItem.suffix==item.suffix)
 if not job.retaining then A.results,A.total,A.page,A.offset=job.results,0,0,0 end
 A.term,A.selected=displayTerm,nil
 A.DismissOrder()
 if not item then job.scope=scopeFor(querySpec(term))end
 A.busy,A.search=job,job
 if recent and term then addUnique(settings().recent,term,16)end
 label(job.retaining and 'Refreshing auction results…' or 'Waiting for auction results…')
 wake();redraw()
 return true
end
function A.Query(term,page,full)
 if not session.open or not A.panel or not A.panel:IsVisible()or not enabled()then return false end
 if full then return startScan()end
 if itemID(term)then return A.ShowExact(term)end
 term=trim(term)
 if term==''then label('Enter an item name to search.');return false end
 if page and page>0 and term==A.term then showPage(page);return true end
 local item
 if GetItemInfo then
  local name,link=GetItemInfo(term)
  if name and link and lower(name)==lower(term)then item=itemRef({name=name,link=link})end
 end
 return startBuy(term,item,nil,nil,true)
end

local function listingIdentity(lot)
 return table.concat({lot.link or '',lot.owner or '',lot.count,lot.price},'\31')
end
local function listingCount(data,lot)
 local count=0
 for _,row in ipairs(data.rows)do if same(lot,row)then count=count+1 end end
 return count
end
local function trustedPage(live,fresh)
 if not fresh then return false end
 if fresh.total==live.data.total and fresh.identity==live.data.identity then return true end
 if not live.removed or not fresh.known or fresh.total>live.data.total then return false end
 -- A buyout can compact the client list without refilling the server page.
 local remaining={}
 for _,row in ipairs(live.data.rows)do
  local key=listingIdentity(row)
  remaining[key]=(remaining[key]or 0)+1
 end
 for _,row in ipairs(fresh.rows)do
  local key=listingIdentity(row)
  if not remaining[key]or remaining[key]==0 then return false end
  remaining[key]=remaining[key]-1
 end
 for key,count in pairs(remaining)do if count>(live.removed[key]or 0)then return false end end
 return true
end
local function liveListing(lot)
 local live=session.live
 if not live or live.search~=A.search or lot.page~=live.page then return end
 local fresh=readPage()
 if not trustedPage(live,fresh)then return end
 local key=listingIdentity(lot)
 local spent=session.spent and session.spent[key]
 if spent then
  if not fresh.known or live.page~=spent.page or not sameQuery(live.query,spent.query)
   or listingCount(fresh,lot)>=spent.count then return end
  session.spent[key]=nil
 end
 for _,row in ipairs(fresh.rows)do if same(lot,row)then return row,fresh end end
end
-- Discard only this listing. Identical stacks can still be for sale.
local function removeListing(search,lot)
 search.listings[lot]=nil
 if search.picked then
  search.picked[lot]=nil
  if not next(search.picked)then search.picked=nil end
 end
 search.anchor=nil
 if A.selected==lot then A.selected=nil end
 for index,result in ipairs(A.results or {})do
  if result==lot then
   table.remove(A.results,index)
   A.total=#A.results
   if A.page*PAGE_SIZE>=A.total and A.page>0 then showPage(A.page)
   elseif A.offset and A.offset>A.page*PAGE_SIZE then
    A.offset=math.min(A.offset,math.max(A.page*PAGE_SIZE,A.total-(A.visibleRows or ROWS)))
   end
   break
  end
 end
end
local function finishResolve(job,_,reason,data)
 A.purchaseRefresh=nil
 local valid=A.selected==job.lot and liveListing(job.lot)~=nil
 if valid then
  session.hold={untilTime=GetTime()+30,lot=job.lot}
  label('Listing verified. Click Buy to continue.')
 else
  if data and data.known and listingCount(data,job.lot)==0 then removeListing(job.search,job.lot)end
  if A.selected==job.lot then A.selected=nil end
  label(reason or 'The selected listing could not be verified on that page.')
 end
 redraw()
 if A.BatchPageReady then A.BatchPageReady(job.lot,valid)end
end
local function resolveListing(lot)
 local search=A.search
 A.purchaseRefresh={lot=lot,search=search,scope=scopeFor(search.scope.query,nil,lot.page),
  finish=finishResolve,singlePage=true}
 session.hold=nil
 label('Checking the selected listing’s auction page…')
 wake();redraw()
end
function A.CanPurchase(lot)
 return session.open and enabled()and A.panel and A.panel:IsVisible()and buyable(lot,GetMoney())
end
local function preparePurchase(lot)
 if not A.CanPurchase(lot)or lot~=A.selected then return false end
 if shoppingNeed(A.search.item)==0 then label('Your shopping target is met.');return false end
 local row,data=liveListing(lot)
 if not row then resolveListing(lot);return false end
 return true,row,data
end
function A.PreparePurchase(lot)
 session.confirmation=nil
 if not preparePurchase(lot)then return end
 session.confirmation={lot=lot,live=session.live}
 return session.confirmation
end

local purchaseEvents=CreateFrame('Frame')
local function finishPurchase(purchase,confirmed,reason,recheck)
 local lot,search=purchase.lot,purchase.search
 unconfirmed[lower(lot.name)]=nil
 if A.purchasePending==purchase then A.purchasePending=nil end
 if not A.purchasePending then purchaseEvents:SetScript('OnUpdate',nil)end
 if not A.purchasePending and not next(unconfirmed)then purchaseEvents:UnregisterAllEvents()end
 if confirmed then
  session.spent=session.spent or {}
  session.spent[purchase.key]={query=purchase.live.query,page=lot.page,count=purchase.count}
  local removed=purchase.live.removed or {}
  removed[purchase.key]=(removed[purchase.key]or 0)+1
  purchase.live.removed=removed
  removeListing(search,lot)
  if A.RememberPurchase then A.RememberPurchase(lot)end
  if A.search==search then
   local bought=('Bought %d × %s.'):format(lot.count,lot.name)
   label(shoppingNeed(search.item)==0 and (bought..' Shopping target met.')or bought)
  end
 elseif A.search==search then
  session.live=nil
  label(reason)
  if recheck and A.selected==lot and A.CanPurchase(lot)then resolveListing(lot)end
 end
 redraw()
 if not purchase.timedOut and A.BatchResolved then A.BatchResolved(lot,confirmed,reason)end
end
local function purchaseMessage(text,event)
 text=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('|H.-|h%[(.-)%]|h','%1')
 local last,now=session.purchaseReceipt,GetTime()
 if last and last.text==text and last.event~=event and now-last.time<SETTLE_TIME then return end
 for _,purchase in pairs(unconfirmed)do
  if text==purchase.won then
   session.purchaseReceipt={text=text,event=event,time=now}
   finishPurchase(purchase,true)
   return
  end
 end
end
purchaseEvents:SetScript('OnEvent',function(_,event,message,detail)
 if event~='CHAT_MSG_SYSTEM'and type(detail)=='string'then message=detail end
 if type(message)~='string'then return end
 if event=='CHAT_MSG_SYSTEM'or event=='UI_INFO_MESSAGE'then
  purchaseMessage(message,event)
 elseif A.purchasePending and (message==ERR_AUCTION_DATABASE_ERROR or message==ERR_AUCTION_HIGHER_BID
  or message==ERR_AUCTION_BID_OWN or message==ERR_AUCTION_ALREADY_BID or message==ERR_ITEM_NOT_FOUND
  or message==ERR_AUCTION_ITEM_NOT_FOUND)then
  finishPurchase(A.purchasePending,false,message,true)
 end
end)
local function purchaseUnconfirmed(purchase,reason)
 A.purchasePending=nil
 purchase.timedOut=true
 purchaseEvents:SetScript('OnUpdate',nil)
 if A.search==purchase.search then label(reason)end
 redraw()
 if A.BatchResolved then A.BatchResolved(purchase.lot,false,reason)end
end
local function pollPurchase()
 local purchase=A.purchasePending
 if GetTime()>=purchase.deadline then
  purchaseUnconfirmed(purchase,'Buyout outcome unknown. Check your mail for the item.')
 end
end
function A.Purchase(lot,confirmation)
 if confirmation and (confirmation~=session.confirmation or confirmation.lot~=lot)then return false end
 session.confirmation=nil
 local ready,row,data=preparePurchase(lot)
 if not ready then return false end
 if confirmation and confirmation.live~=session.live then
  label('The auction page changed. Confirm the listing again.')
  return false
 end
 local now=GetTime()
 local template=ERR_AUCTION_WON_S
 if template then template=template:gsub('%%1%$s','%%s')end
 local purchase={lot=lot,search=A.search,live=session.live,key=listingIdentity(lot),count=listingCount(data,lot),
  deadline=now+RESPONSE_WAIT,won=template and template:format(lot.name)}
 A.purchasePending=purchase
 unconfirmed[lower(lot.name)]=purchase
 session.hold=nil
 session.nextSend=math.max(session.nextSend,now+SEARCH_INTERVAL)
 purchaseEvents:RegisterEvent('CHAT_MSG_SYSTEM')
 purchaseEvents:RegisterEvent('UI_INFO_MESSAGE')
 purchaseEvents:RegisterEvent('UI_ERROR_MESSAGE')
 purchaseEvents:SetScript('OnUpdate',pollPurchase)
 label('Waiting for buyout confirmation…')
 wake();redraw()
 local ok=pcall(PlaceAuctionBid,'list',row.index,lot.price)
 if not ok and A.purchasePending==purchase then
  purchaseUnconfirmed(purchase,'Buyout call failed. Check your mail for the item.')
 end
 return ok
end

local function release()
 if A.StopBatch then A.StopBatch()end
 cancel(A.busy);cancel(A.purchaseRefresh)
 A.busy,A.purchaseRefresh,A.search,A.selected,A.results,A.term,A.total=nil,nil,nil,nil,nil,nil,nil
 A.offset,A.page=0,0
 session.hold,session.confirmation=nil,nil
 stopScan('Scan paused')
 A.DismissOrder()
end

local function choice(anchor,list,onClick)
 local choices={}
 for _,value in ipairs(list)do choices[#choices+1]={label=value,value=value}end
 if #choices==0 then label('No saved searches yet.');return end
 E.ResourceChoiceMenu(anchor,choices,nil,onClick)
end
local function shopping(s)return A.listName and s.lists[A.listName] or s.shopping end
local function forgetTarget(term)
 local cfg=settings()
 local targets=cfg.shoppingTargets
 local list=targets and targets[A.listName or '']
 if not term then return end
 local key='search:'..lower(term)
 if list then list[key]=nil end
 local recipe=cfg.recipeLists and cfg.recipeLists[A.listName]
 if recipe then recipe[key]=nil end
end
local function selectTab(index)
 local button=_G['AuctionFrameTab'..index]
 if button and button.Click then button:Click()
 elseif button and AuctionFrameTab_OnClick then AuctionFrameTab_OnClick(button,index)end
end
local function hidePanels()
 if A.panel then A.panel:Hide()end
 if A.sell then A.sell:Hide()end
 for _,panel in pairs(A.extraPanels or {})do panel:Hide()end
end
local function updateModeButton(button,mode)
 if button then
  if A.mode==mode then button:Disable()else button:Enable()end
 end
end
local function leaveRefresh(reason)
 session.leaving=true
 cancelRefresh(reason)
 session.leaving=nil
end
function A.SetMode(mode)
 if not A.market or not A.market:IsShown()or A.sell and A.sell.posting and mode~='sell'then return false end
 local panel
 if mode=='buy'then panel=A.panel
 elseif mode=='sell'then panel=A.sell
 else panel=A.extraPanels and A.extraPanels[mode]end
 if not panel then return false end
 if A.mode~=mode or not panel:IsShown()then
  if A.mode~=mode and A.mode then leaveRefresh('Market mode changed')end
  A.CancelSellQuote()
  hidePanels()
  A.mode=mode
  panel:Show()
 end
 updateModeButton(A.buyMode,'buy')
 updateModeButton(A.sellMode,'sell')
 for name,button in pairs(A.extraModes or {})do updateModeButton(button,name)end
 if mode=='buy'then
  if not A.search then label('Search for an item or select a saved search.')end
  redraw()
 end
 return true
end
-- A batch holds only the listings explicitly marked in the current search.
-- PlaceAuctionBid requires fresh hardware input for every stack. Receipts and
-- page callbacks can prepare a listing, but only BuyMarked may submit it.
do
 local batch
 local delay=CreateFrame('Frame')
 local function summary(search,money)
  local stacks,units,cost,valid=0,0,0,true
  for lot in pairs(search.picked)do
   stacks,units,cost=stacks+1,units+lot.count,cost+lot.price
   if not buyable(lot,money)then valid=false end
  end
  return stacks,units,cost,valid and cost<=money
 end
 function A.PaintCart(money)
  local search=A.search
  local item=search and search.item
  local need=shoppingNeed(item)
  local text=''
  local ready=need~=0 and buyable(A.selected,money)
  local caption='Buy selected stack'
  if search and search.picked then
   local stacks,units,cost,valid=summary(search,money)
   text=('%d stacks · %d items · %s'):format(stacks,units,amount(cost))
   if need and units>need then text='|cffffaa66+'..(units-need)..' above target|r · '..amount(cost)end
   if cost>money then text='|cffff8888Not enough gold|r · '..amount(cost)end
   ready=stacks>0 and valid and (not need or units<=need)
   caption=stacks>1 and ('Buy stack 1/'..stacks)or 'Buy selected (1)'
  elseif need and A.ItemsOwned then
   local _,bags,mail=A.ItemsOwned(item)
   text=('Bags %d · Mail %d · %s'):format(bags or 0,mail or 0,need==0 and 'Target met'or 'Need '..need)
  elseif A.selected then
   text=A.selected.count..' items · '..amount(A.selected.price)
  elseif A.total and A.total>0 then text='Ctrl-click or Shift-click stacks'end
  A.cartSummary:SetText(text)
  if batch then
   ready=ready and batch.ready and batch.rows[batch.index]==A.selected
   caption=A.purchasePending and 'Waiting…' or not batch.ready and 'Checking…'
    or ('Buy stack %d/%d'):format(batch.index,#batch.rows)
  end
  A.buy:SetText(caption)
  if ready then A.buy:Enable()else A.buy:Disable()end
  A.buyNext:SetText(batch and 'Stop buying' or 'Buy next stack')
  if batch or not (search and search.picked)and not A.purchaseRefresh and nextStack(money,need)then A.buyNext:Enable()else A.buyNext:Disable()end
 end
 function A.SelectResult(lot,index)
  local search=A.search
  if batch or not search or not lot or A.purchasePending then return end
  A.DismissOrder()
  local ctrl=IsControlKeyDown and IsControlKeyDown()
  local shift=IsShiftKeyDown and IsShiftKeyDown()
  ctrl,shift=ctrl and ctrl~=0,shift and shift~=0
  if A.selected~=lot then session.hold=nil;wake()end
  if not shift and not ctrl then
   search.picked=nil;search.anchor=index;A.selected=lot
  else
   if not buyable(lot,math.huge)then return end
   local picked=search.picked or {}
   if not search.picked and buyable(A.selected,math.huge)then picked[A.selected]=true end
   if shift then
    if not ctrl then picked={}end
    local anchor=search.anchor or index
    for i=math.min(anchor,index),math.max(anchor,index)do
     local row=A.results[i]
     if buyable(row,math.huge)then picked[row]=true end
    end
    search.anchor=anchor
   else
    picked[lot]=not picked[lot]or nil;search.anchor=index
   end
   search.picked=next(picked)and picked or nil
   A.selected=picked[lot]and lot or next(picked)
  end
  redraw()
 end
 function A.StopBatch(reason)
  if not batch then return false end
  delay:SetScript('OnUpdate',nil)
  local search=batch.search
  batch=nil
  if reason and search==A.search then label(reason);redraw()end
  return true
 end
 local function prepareNext()
  delay:SetScript('OnUpdate',nil)
  if not batch then return end
  local search=batch.search
  if search~=A.search or not A.panel:IsVisible()then A.StopBatch();return end
  local lot=batch.rows[batch.index]
  local needed=shoppingNeed(search.item)
  if not lot or needed==0 then
   search.picked,search.anchor=nil,nil
   A.StopBatch(('Bought %d items in %d stacks for %s.'):format(batch.units,batch.index-1,amount(batch.spent)))
   return
  end
  if not search.picked or not search.picked[lot]or needed and lot.count>needed or not A.CanPurchase(lot)then
   A.StopBatch('Selection changed. Review the remaining stacks.');return
  end
  A.selected=lot
  if not preparePurchase(lot)then
   if A.purchaseRefresh then batch.waiting=lot;return end
   A.StopBatch('Could not verify the selected stack.');return
  end
  batch.ready=true
  session.hold={untilTime=GetTime()+30,lot=lot}
  label(('Next · %d × %s for %s'):format(lot.count,lot.name,amount(lot.price)))
  redraw()
 end
 function A.BatchPageReady(lot,valid)
  if not batch or batch.waiting~=lot then return end
  batch.waiting=nil
  if valid then prepareNext()else A.StopBatch('Listing changed. Remaining stacks were not purchased.')end
 end
 function A.BatchResolved(lot,confirmed,reason)
  if not batch or batch.rows[batch.index]~=lot then return end
  if not confirmed then A.StopBatch(reason or 'Purchase stopped.');return end
  batch.index=batch.index+1
  batch.spent=batch.spent+lot.price;batch.units=batch.units+lot.count
  if batch.index>#batch.rows then prepareNext();return end
  label(('Bought %d of %d stacks · %s spent'):format(batch.index-1,#batch.rows,amount(batch.spent)))
  redraw()
  local ready=GetTime()+.25
  delay:SetScript('OnUpdate',function()if GetTime()>=ready then prepareNext()end end)
 end
 function A.BuyMarked()
  if batch and not batch.ready then return true end
  local search=A.search
  if not search or not search.picked then return false end
  local stacks,units,_,valid=summary(search,GetMoney())
  local need=shoppingNeed(search.item)
  if not valid or need and units>need then redraw();return true end
  if not batch then
   local rows={}
   for _,lot in ipairs(A.results)do if search.picked[lot]then rows[#rows+1]=lot end end
   if #rows~=stacks or stacks==0 then return true end
   A.DismissOrder()
   batch={rows=rows,search=search,index=1,spent=0,units=0}
  end
  local lot=batch.rows[batch.index]
  if batch.search~=search or not search.picked[lot]then
   A.StopBatch('Selection changed. Review the remaining stacks.');return true
  end
  batch.ready=nil
  A.selected=lot
  -- Re-check the live index and exact buyout on the click, even if the page
  -- was verified a moment ago. A changed page needs another click once ready.
  local confirmation=A.PreparePurchase(lot)
  if not confirmation then
   if A.purchaseRefresh then batch.waiting=lot
   else A.StopBatch('Could not verify the selected stack.')end
  elseif not A.Purchase(lot,confirmation)then
   A.StopBatch('Purchase stopped. Review the remaining stacks.')
  end
  return true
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
 local function updatePurse()purse:SetText('Balance  '..amount(GetMoney()));redraw()end
 market:SetScript('OnEvent',updatePurse)
 market:SetScript('OnShow',function(self)
  if AuctionFrameMoneyFrame and AuctionFrameMoneyFrame:IsShown()then
   self.restoreMoney=true;AuctionFrameMoneyFrame:Hide()
  end
  self:RegisterEvent('PLAYER_MONEY');updatePurse()
 end)
 market:SetScript('OnHide',function(self)
  self:UnregisterEvent('PLAYER_MONEY')
  leaveRefresh('Market closed')
  A.CancelSellQuote()
  hidePanels()
  A.mode=nil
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
 container:SetScript('OnMouseWheel',function(_,delta)
  local start=(A.page or 0)*PAGE_SIZE
  local last=math.min(start+PAGE_SIZE,A.total or 0)
  A.offset=math.max(start,math.min(last-(A.visibleRows or ROWS),(A.offset or start)-delta*3))
  redraw()
 end)
 container:Hide()
 local function btn(parent,text,w,x,y,fn)
  local button=U.Button(parent,text,w,fn)
  button:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
  return button
 end
 local buyInset=A.Inset(container)
 A.buyHeader=buyInset
 buyInset:SetPoint('TOPLEFT',container,'TOPLEFT',9,-8)
 buyInset:SetPoint('BOTTOMRIGHT',container,'BOTTOMRIGHT',-9,4)
 local box=E.UISearch.NativeInput(buyInset,240,63);box:SetPoint('TOPLEFT',18,-12)
 local search=E.UISearch.Attach(box,{native=true,placeholder='Search auctions',onSubmit=function(term)
  A.Query(term,0)
 end})
 local function chooseName(name)
  if itemID(name)then A.ShowExact(name)else box:SetText(name);search()end
 end
 btn(buyInset,'Search',77,266,-10,search)
 btn(buyInset,'Saved',93,352,-10,function(self)choice(self,shopping(settings()),chooseName)end)
 btn(buyInset,'Recent',75,454,-10,function(self)choice(self,settings().recent,chooseName)end)
 btn(buyInset,'Save search',100,538,-10,function()
  local term=trim(box:GetText());if term==''then return end
  forgetTarget(addUnique(shopping(settings()),term,48))
  label('Saved to '..(A.listName or'Favorites')..'.')
 end)
 btn(buyInset,'Remove',76,647,-10,function()
  local query=lower(trim(box:GetText()))
  local list=shopping(settings())
  for i,item in ipairs(list)do
   if lower(item)==query then
    forgetTarget(table.remove(list,i))
    label('Removed from '..(A.listName or'Favorites')..'.');return
   end
  end
 end)
 local last=btn(buyInset,'Last price',90,0,0,function()
  local record=A.GetPriceRecord(trim(box:GetText()))
  local unitPrice=record and (record.unitPrice or record.market or record.lowest or record.price)
  if unitPrice then
   local earlier=record.history and record.history[2]or record.previous and record.previous[1]
   local sellers=record.sellers or record.sellerCount
   local sample=sellers and (sellers==PRICE_SELLERS and ' · 3+ sellers' or (' · %d seller%s'):format(sellers,sellers==1 and ''or's'))or''
   label('Last unit estimate   '..amount(unitPrice)..sample..(earlier and ('    Previous   '..amount(earlier.price))or''))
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
 local listName=E.UISearch.NativeInput(buyInset,157,36);listName:SetPoint('TOPLEFT',102,-42)
 local function createList()
  local name=trim(listName:GetText())
  if name==''then label('Enter a list name and click New list.');return end
  local lists=settings().lists
  lists[name]=lists[name] or {};A.listName=name
  listName:SetText('');listName:ClearFocus();label('Shopping list   '..name)
 end
 E.UISearch.Attach(listName,{placeholder='List name',onSubmit=createList})
 btn(buyInset,'New list',76,267,-40,createList)
 local scopes={{value=2,label=scanScopes[2]},{value=1,label=scanScopes[1]}}
 A.scopeControl=E.UISearch.NativeDropdown(buyInset,'StormUIMarketScope',scanScopes[scanScope()],137,function(self)
  E.ResourceChoiceMenu(self,scopes,scanScope(),function(value)
   settings().scanScope=value;self:SetText(scanScopes[value])
  end)
 end)
 A.scopeControl:SetPoint('TOPLEFT',buyInset,'TOPLEFT',352,-40)
 U.Tip(A.scopeControl,'All items scans the auction categories. Watched items pages through saved and recent searches.')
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
  row:SetScript('OnClick',function(self)A.SelectResult(self.lot,(A.offset or 0)+i)end)
  row:SetScript('OnEnter',function(self)
   if self.lot and self.lot.link then
    GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetHyperlink(self.lot.link)
    GameTooltip:AddLine('Ctrl-click to toggle · Shift-click for a range',1,.82,.35)
    GameTooltip:Show()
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
 A.back=footer(btn(buyInset,'Previous',76,0,0,function()showPage(A.page-1)end),13,8)
 A.next=footer(btn(buyInset,'Next',70,0,0,function()showPage(A.page+1)end),96,8)
 A.pageLabel=footer(U.Text(buyInset,'',0,0,11,62),175,14)
 A.cartSummary=footer(U.Text(buyInset,'',0,0,10,216),238,14)
 local function submitBuy(_,lot)A.Purchase(lot)end
 local function confirmBuy(lot,anchor)
  if A.purchaseRefresh or not buyable(lot,GetMoney())then return end
  local item=A.search and A.search.item
  local needed=shoppingNeed(item)
  local description=lot.name..' ×'..lot.count
  if needed then
   if needed==0 then label('Your shopping target is met.');return end
   if lot.count>needed then description=description..(' (%d above target)'):format(lot.count-needed)end
  end
  A.ConfirmOrder(anchor,'Buy '..description..'?',lot,submitBuy,{{'Total price',amount(lot.price)}})
 end
 A.buy=btn(buyInset,'Buy selected stack',142,0,0,function()if not A.BuyMarked()then confirmBuy(A.selected,A.buy)end end)
 U.Tip(A.buy,'Ctrl-click stacks or Shift-click a range. Click once per stack. The next stack is checked and selected for you. Stop buying keeps the remaining selection.')
 A.buy:ClearAllPoints();A.buy:SetPoint('BOTTOMRIGHT',buyInset,'BOTTOMRIGHT',-13,8)
 A.buyNext=btn(buyInset,'Buy next stack',117,0,0,function()
  if A.StopBatch(A.purchasePending and 'Stopped. Waiting for the last buyout.' or 'Stopped. Remaining stacks are still selected.')then return end
  if A.purchaseRefresh then return end
  local lot,index=nextStack(GetMoney(),shoppingNeed(A.search and A.search.item))
  if not lot then return end
  A.search.picked,A.search.anchor=nil,index
  if A.selected~=lot then session.hold=nil;wake()end
  A.selected=lot
  local page=math.floor((index-1)/PAGE_SIZE)
  local first=page*PAGE_SIZE
  A.page,A.offset=page,math.max(first,index-(A.visibleRows or ROWS))
  redraw()
  confirmBuy(lot,A.buyNext)
 end)
 A.buyNext:ClearAllPoints();A.buyNext:SetPoint('RIGHT',A.buy,'LEFT',-9,0)
 A.box=box
 if A.BuildSell then A.sell=A.BuildSell(market,container)end
 A.buyMode=btn(market,'Buy',58,0,0,function()A.SetMode('buy')end)
 A.buyMode:ClearAllPoints();A.buyMode:SetPoint('TOPRIGHT',market,'TOPRIGHT',-104,-38)
 if A.sell then
  A.sellMode=btn(market,'Sell',58,0,0,function()A.SetMode('sell')end)
  A.sellMode:ClearAllPoints();A.sellMode:SetPoint('LEFT',A.buyMode,'RIGHT',5,0)
 end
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
  if A.market:IsShown()then A.market:Hide()
  elseif refresh then leaveRefresh('Auction tab changed')end
 end)
 if A.BuildMarketExtras then A.BuildMarketExtras(market,container)end
 if A.InstallMarketExtras and A.InstallMarketExtras~=A.BuildMarketExtras then A.InstallMarketExtras(market,container)end
 hidePanels()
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
  A.SetMode(A.sell and A.sell.posting and 'sell'or'buy')
 end
 if query and not (A.sell and A.sell.posting)then
  if A.mode~='buy'then A.SetMode('buy')end
  A.box:SetText(query);A.Query(query,0)
 end
 return true
end
function A.ShowExact(item,minQty,maxCopper,term)
 local ref=itemRef(item)
 if not ref or not A.Show()or not A.SetMode('buy')then return false end
 if term then
  term=trim(term)
  if term==''or ref.id and term==('Item '..ref.id)then term=nil end
 end
 local name=resolveName(ref)
 if type(item)=='table'then ref.targetStock=item.targetStock end
 if not name and term then ref.name,ref.nameHint=term,true end
 A.box:SetText(term or name or '')
 return startBuy(term,ref,minQty,maxCopper)
end
local function buildSellTools()
 if A.priceTools or not AuctionFrameAuctions or not AuctionsItemButton or not E.ResourceConfigUI then return end
 local U=E.ResourceConfigUI
 local button=U.Button(AuctionFrameAuctions,'Prices',74,function(self)
  local staged=GetAuctionSellItemInfo()
  if not staged then return end
  local stagedLink=GetAuctionSellItemLink and GetAuctionSellItemLink()
  local options={{value='compare',label='Compare prices'}}
  local record=A.GetSellPriceRecord(stagedLink or staged)
  local price=record and record.unitPrice
  if price and BuyoutPrice and MoneyInputFrame_SetCopper then
   options[#options+1]={value='fill',label='Use last price  '..amount(price)..' each'}
  end
  E.ResourceChoiceMenu(self,options,nil,function(action)
   local name,_,count=GetAuctionSellItemInfo()
   local link=GetAuctionSellItemLink and GetAuctionSellItemLink()
   if name~=staged or link~=stagedLink or not self:IsVisible()then return end
   if action=='compare'then
    if link then A.ShowExact(link,nil,nil,name)else A.Show(name)end
    return
   end
   local latest=A.GetSellPriceRecord(link or name)
   local unitPrice=latest and latest.unitPrice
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
driver:RegisterEvent('PLAYER_LOGIN')
local function openSession()
 if not session.open then
  session.open=true
  session.nativeSignature=nil
  driver:RegisterEvent('AUCTION_ITEM_LIST_UPDATE')
  driver:RegisterEvent('NEW_AUCTION_UPDATE')
 end
 if not session.hooked and hooksecurefunc and QueryAuctionItems then
  hooksecurefunc('QueryAuctionItems',externalQuery)
  session.hooked=true
 end
 startRecipeRefresh()
end
local function closeSession(reason)
 session.open=false
 session.manualBrowse,session.recipeAutoStarted=nil,nil
 if session.flight or session.foreign then session.blockedUntil=GetTime()+LATE_GRACE end
 session.flight,session.foreign,session.native,session.live,session.cache,session.hold=nil,nil,nil,nil,nil,nil
 session.nativeSignature,session.nativeContext=nil,nil
 driver:UnregisterEvent('AUCTION_ITEM_LIST_UPDATE')
 driver:UnregisterEvent('NEW_AUCTION_UPDATE')
 driver:SetScript('OnUpdate',nil)
 leaveRefresh(reason)
 if recipeRefresh then finishRefresh(recipeRefresh,reason)end
 A.CancelSellQuote()
 if A.market then A.market:Hide()end
 release()
end
function A.ApplySettings()
 if not E.ModuleEnabled('auctions')then
  closeSession('Auction module disabled')
  driver:UnregisterAllEvents()
  if A.open then A.open:Hide()end
  if A.priceTools then A.priceTools:Hide()end
  return
 end
 driver:RegisterEvent('ADDON_LOADED')
 driver:RegisterEvent('AUCTION_HOUSE_SHOW');driver:RegisterEvent('AUCTION_HOUSE_CLOSED')
 if conflict()then
  leaveRefresh('Auctionator is managing auction queries')
  if recipeRefresh then finishRefresh(recipeRefresh,'Auctionator is managing auction queries')end
  if A.market and A.market:IsShown()then selectTab(1);A.market:Hide()end
  if A.open then A.open:Hide()end
  if A.priceTools then A.priceTools:Hide()end
 end
 if AuctionFrame and AuctionFrame:IsShown()then
  openSession()
  if conflict()then return end
  if not A.panel then build()end
  buildSellTools()
  if A.open then A.open:Show()end
  updateSell()
 end
end
driver:SetScript('OnEvent',function(_,event,name)
 if event=='PLAYER_LOGIN'then A.ApplySettings()
 elseif event=='AUCTION_HOUSE_SHOW'then
  if E.ModuleEnabled('auctions')then openSession();A.ApplySettings()end
 elseif event=='ADDON_LOADED'and(name=='Blizzard_AuctionUI'or name=='Auctionator')then
  if not A.hooked and AuctionFrame and AuctionFrame.HookScript then
   AuctionFrame:HookScript('OnShow',A.ApplySettings);A.hooked=true
  end
  A.ApplySettings()
 elseif event=='AUCTION_ITEM_LIST_UPDATE'then listUpdated()
 elseif event=='NEW_AUCTION_UPDATE'and enabled()then updateSell()
 elseif event=='AUCTION_HOUSE_CLOSED'then
  closeSession('Auction house closed')
 end
end)
if E.Profiles then E.Profiles.RegisterDefaults('auctions',defaults)end
C.RegisterModule('auctions',A,{title='Auction House',sections={
 {id='auction_workflow',title='Market tools',fields={
  {type='readout',label='Market',readout=function()
    return conflict()and'Auctionator manages queries. Native Browse prices are still recorded.'or'Open the Market tab at the auction house.'
  end},
  {type='select',key='scanScope',label='Market scan scope',default=2,options=scanScopes,
    tooltip='All items scans the auction categories one page at a time. Watched items scans saved and recent searches. Interrupted scans resume from the first unfinished search.'},
 }},
}})
end
