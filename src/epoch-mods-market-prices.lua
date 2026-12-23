-- Auction observations and merchant prices shared by Market, professions and tooltips.
do
local E=EpochModsStormscion
local P={}
E.MarketPrices=P
local DAY=86400
local MAX_AGE,MAX_ITEMS,MAX_HISTORY=30*DAY,8000,14
local CONFIDENCE_AGE=2*3600
local floor,max=math.floor,math.max
local listeners={}
local activeKey,activeMarket,activeDB,sortedRecords,recordsByName
local nextPrune=0
local notified,notificationFrame
local liveVendors,liveVendorMarket

local function positive(value)
 value=tonumber(value)
 if value and value>0 and value<math.huge then return value end
end

local function identity(item)
 if type(item)=='table' then
  local link=item.link
  if type(link)=='string' and link:find('item:',1,true) then
   local key,id,suffix=identity(link)
   if id then return key,id,suffix end
  end
  return identity(item.itemID or item.id or item.name)
 end
 local id=positive(item)
 if id and id==floor(id) then return tostring(id),id,0 end
 if type(item)~='string' then return end
 local savedID,savedSuffix=item:match('^(%d+):(%-?%d+)$')
 if savedID then return item,tonumber(savedID),tonumber(savedSuffix) end
 local payload=item:match('item:([%d:%-]+)')
 if payload then
  local fields={}
  for part in (payload..':'):gmatch('(.-):') do fields[#fields+1]=part end
  id=positive(fields[1])
  if not id then return end
  local suffix=tonumber(fields[7]) or 0
  return suffix~=0 and (id..':'..suffix) or tostring(id),id,suffix
 end
 local name=item:match('^%s*(.-)%s*$')
 if name~='' then return 'name:'..name:lower(),nil,nil,name end
end
P.Key=identity

function P.BagCount(item)
 local key,id,suffix,name=identity(item)
 if suffix and suffix~=0 and GetContainerNumSlots and GetContainerItemLink and GetContainerItemInfo then
  local total=0
  for bag=0,NUM_BAG_SLOTS or 4 do
   for slot=1,GetContainerNumSlots(bag) do
    if identity(GetContainerItemLink(bag,slot))==key then
     local _,count=GetContainerItemInfo(bag,slot)
     total=total+(count or 0)
    end
   end
  end
  return total
 end
 local reference=id or name or type(item)=='table' and item.name
 if reference and GetItemCount then return GetItemCount(reference,false) end
end

local function house()
 local kind=GetAuctionHouseFaction and GetAuctionHouseFaction()
 if type(kind)=='string' then
  kind=kind:lower()
  if kind=='neutral' or kind=='alliance' or kind=='horde' or kind=='shared' then return kind end
 end
 local settings=E.Settings and E.Settings('auctions')
 if settings and settings.houseType==2 then return 'neutral' end
 if settings and settings.houseType==3 then return 'shared' end
 return (UnitFactionGroup('player') or ''):lower()
end

function P.MarketKey()
 return (GetRealmName() or '')..'/'..house()
end

function P.Cut()
 local settings=E.Settings and E.Settings('auctions')
 local custom=settings and tonumber(settings.auctionCut)
 if custom and custom>0 and custom<=100 then return custom/100,'Configured fee' end
 return house()=='neutral' and .15 or .05,'Estimated AH fee'
end

local function market()
 local db=EpochModsStormscionDB
 if not db then return end
 local key=P.MarketKey()
 if activeKey==key and activeDB==db then return activeMarket end
 db.auctionMarketV2=db.auctionMarketV2 or {}
 db.auctionMarketV2[key]=db.auctionMarketV2[key] or {items={},vendors={}}
 activeKey,activeMarket,activeDB=key,db.auctionMarketV2[key],db
 sortedRecords,recordsByName=nil,nil
 nextPrune=0
 return activeMarket
end

local function prune(book,now,force)
 if not force and now<nextPrune then return end
 nextPrune=now+120
 sortedRecords,recordsByName=nil,nil
 local items,sorted=book.items,{}
 for key,record in pairs(items) do
  if now-max(record.time or 0,record.checkedAt or 0)>MAX_AGE then
   items[key]=nil
  else
   sorted[#sorted+1]=key
  end
 end
 if #sorted>MAX_ITEMS then
  table.sort(sorted,function(a,b)
   local aTime=max(items[a].time or 0,items[a].checkedAt or 0)
   local bTime=max(items[b].time or 0,items[b].checkedAt or 0)
   return aTime==bTime and a<b or aTime>bTime
  end)
  for i=MAX_ITEMS+1,#sorted do items[sorted[i]]=nil end
 end
 book.count=math.min(MAX_ITEMS,#sorted)
end

local function entry(book,key)
 local record=book.items[key]
 if not record then
  record={}
  book.items[key]=record
  book.count=(book.count or 0)+1
 end
 return record
end

local function notify()
 if notified or not next(listeners) then return end
 notified=true
 notificationFrame=notificationFrame or CreateFrame('Frame')
 notificationFrame:SetScript('OnUpdate',function(self)
  self:SetScript('OnUpdate',nil)
  notified=nil
  for owner,callback in pairs(listeners) do
   local ok,message=pcall(callback,owner)
   if not ok and geterrorhandler then geterrorhandler()(message) end
  end
 end)
end
function P.Subscribe(owner,callback)
 if owner and type(callback)=='function' then listeners[owner]=callback end
end
function P.Unsubscribe(owner)
 if owner then listeners[owner]=nil end
end

local function addHistory(record,now)
 local list=record.history or {}
 record.history=list
 local snapshot={time=now,price=record.unitPrice,sellers=record.sellers,coverage=record.coverage}
 if list[1] and floor(list[1].time/DAY)==floor(now/DAY) then
  list[1]=snapshot
 else
  table.insert(list,1,snapshot)
 end
 for i=#list,1,-1 do
  if i>MAX_HISTORY or now-list[i].time>MAX_AGE then table.remove(list,i) end
 end
end

local function cheapest(group,seller,offer)
 local offers=group.offers
 for i,current in ipairs(offers) do
  if current.seller==seller then
   if current.price<=offer.price then return end
   table.remove(offers,i)
   break
  end
 end
 offer.seller=seller
 local index=#offers+1
 while index>1 and offer.price<offers[index-1].price do index=index-1 end
 if index<=3 then
  table.insert(offers,index,offer)
  offers[4]=nil
 end
end

local function noSupply(record)
 return record.noSupply or (record.status=='empty' or record.status=='no_buyout') and record.status
end

function P.Observe(rows,context)
 local book=market()
 if not book or type(rows)~='table' then return end
 context=context or {}
 local now=time()
 prune(book,now)
 local complete=context.complete and context.fullItems
 local source=context.source or 'browse'
 local groups,checked={},{}
 local player=UnitName('player')
 player=player and player:lower()
 for _,row in ipairs(rows) do
  local buyout,count=positive(row.buyout or row.price),positive(row.count or row.stack)
  local owner=row.owner and row.owner~='' and row.owner:match('^[^-]+')
  local seller=owner and owner:lower()
  if complete then
   local key,id=identity(row)
   if id then checked[key]=row end
  end
  if buyout and count and (not seller or seller~=player) then
   local key,id,suffix=identity(row)
   if key then
    local group=groups[key]
    if not group then
     group={id=id,suffix=suffix,name=row.name,link=row.link,offers={}}
     groups[key]=group
    end
    local offer={price=buyout/count,buyout=buyout,count=count}
    local low=group.low
    if not low or offer.price<low.price or offer.price==low.price and buyout<low.buyout then group.low=offer end
    if seller then cheapest(group,seller,offer) end
   end
  end
 end
 for key,row in pairs(checked) do
  if not groups[key] then P.MarkChecked(row,'no_buyout',{source=source}) end
 end
 for key,group in pairs(groups) do
  local record=entry(book,key)
  record.id,record.suffix=group.id,group.suffix
  record.name,record.link=group.name or record.name,group.link or record.link
  record.lowest,record.lowestAt,record.lowestBuyout,record.lowestCount=group.low.price,now,group.low.buyout,group.low.count
  local sellers=#group.offers
  local unavailable=noSupply(record)
  record.noSupply=sellers==0 and unavailable or nil
  record.checkedAt,record.status=now,complete and 'complete' or 'partial'
  if complete then record.lastCompleteAt=now end
  local candidate=group.offers[sellers>=3 and 2 or 1]
  local rank
  if sellers>=3 then rank=complete and 4 or 3
  elseif sellers>0 then rank=complete and 2 or 1
  else rank=0 end
  local coverage=complete and 'complete' or 'partial'
  local expired=now-(record.time or 0)>MAX_AGE
  -- A new page can update its observed low without replacing a corroborated estimate.
  if candidate and (expired or complete or unavailable or (not record.rank) or rank>=record.rank) then
   record.unitPrice,record.market,record.time=candidate.price,candidate.price,now
   record.sellers,record.source,record.coverage,record.rank=sellers,source,coverage,rank
   record.recent=nil
   addHistory(record,now)
  elseif candidate then
   record.recent={unitPrice=candidate.price,market=candidate.price,time=now,sellers=sellers,source=source,coverage=coverage}
  end
 end
 if book.count>MAX_ITEMS then prune(book,now,true) end
 if next(groups) then sortedRecords,recordsByName=nil,nil;notify() end
end

function P.MarkChecked(item,status,context)
 local key,id,suffix,name=identity(item)
 local book=market()
 if not book or not key then return end
 local now=time()
 prune(book,now)
 local record=entry(book,key)
 record.id,record.suffix=id,suffix
 record.name=record.name or name or (type(item)=='table' and item.name) or (id and GetItemInfo(id))
 -- Preserve confirmed availability separately from refresh progress.
 record.noSupply=noSupply(record)
 record.status=status or 'complete'
 record.checkedAt=now
 if record.status=='complete' or record.status=='empty' or record.status=='no_buyout' then
  record.lastCompleteAt=now
 end
 if type(context)=='table' then record.checkedSource=context.source end
 if record.status=='empty' or record.status=='no_buyout' then
  record.noSupply=record.status
  record.lowest,record.lowestAt,record.lowestBuyout,record.lowestCount=nil,nil,nil,nil
  record.recent=nil
 end
 if book.count>MAX_ITEMS then prune(book,now,true) end
 sortedRecords,recordsByName=nil,nil
 notify()
end

-- A pending or interrupted query must not extend the last successful check.
function P.LastCompleteCheck(key)
 local book=market()
 local record=book and book.items[key]
 if not record then return end
 if record.lastCompleteAt then return record.lastCompleteAt end
 -- Existing price books predate the dedicated completion timestamp.
 if record.status=='complete' or record.status=='empty' or record.status=='no_buyout' then
  return record.checkedAt
 end
end

local function external(item,id,suffix,name)
 local settings=E.Settings and E.Settings('auctions')
 if not settings or settings.useAuctionator==false then return end
 local api=Auctionator and Auctionator.API and Auctionator.API.v1
 local call,arg
 local link=type(item)=='table' and item.link or item
 if api and id and suffix==0 then call,arg=api.GetAuctionPriceByItemID,id
 elseif api and type(link)=='string' and link:find('item:',1,true) then call,arg=api.GetAuctionPriceByItemLink,link end
 local ok,value
 if call then ok,value=pcall(call,'Storm UI',arg) end
 if not positive(value) and Atr_GetAuctionPrice and name and not (suffix and suffix~=0) then
  ok,value=pcall(Atr_GetAuctionPrice,name)
 end
 value=ok and positive(value)
 if value then return {unitPrice=value,market=value,source='Auctionator',coverage='external',status='unverified age'} end
end

function P.Get(item,maxAge)
 local key,id,suffix,name=identity(item)
 if not key then return end
 local book=market()
 if not book then return end
 local now=time()
 local cutoff=maxAge or MAX_AGE
 local record=book.items[key]
 local function usable(value)
  return value and positive(value.unitPrice) and value.time and now>=value.time and now-value.time<=cutoff
 end
 if not id and name then
  -- Resolve loose names only when the local observations identify one variant.
  if not recordsByName then
   recordsByName={}
   for _,candidate in pairs(book.items) do
    if candidate.id and candidate.name then
     local needle=candidate.name:lower()
     if recordsByName[needle]==nil then recordsByName[needle]=candidate else recordsByName[needle]=false end
    end
   end
  end
  local match=recordsByName[name:lower()]
  if match==false then return {name=name,status='ambiguous'} end
  -- A cold-cache search may have only a name. Its completed absence must
  -- supersede an older ID estimate until another seller is actually observed.
  if match and not (record and noSupply(record) and
   (record.lastCompleteAt or record.checkedAt or 0)>max(match.time or 0,match.recent and match.recent.time or 0,match.lastCompleteAt or 0)) then
   record=match
  end
 end
 if record then
  local unavailable=noSupply(record)
  if unavailable then
   local checkedAt=record.lastCompleteAt or record.checkedAt
   local status=checkedAt and now>=checkedAt and now-checkedAt<=cutoff and unavailable or 'stale'
   return {id=record.id,name=record.name,link=record.link,status=status,checkedAt=checkedAt,
    history=record.history,time=record.time}
  end
  local recent=record.recent
  if usable(recent) and (not usable(record) or recent.time>record.time and now-record.time>CONFIDENCE_AGE) then
   return {id=record.id,name=record.name,link=record.link,unitPrice=recent.unitPrice,market=recent.market,
    time=recent.time,sellers=recent.sellers,source=recent.source,coverage=recent.coverage,status=record.status,
    lowest=record.lowest,lowestAt=record.lowestAt,history=record.history,checkedAt=record.checkedAt}
  end
  if usable(record) then return record end
 end
 name=name or record and record.name or id and GetItemInfo(id)
 local foreign=external(item,id,suffix,name)
 if foreign then return foreign end
 local kind=house()
 if name and (not suffix or suffix==0) and kind~='neutral' and kind~='shared' then
  local old=activeDB.auctionMarket
  local oldKey=(GetRealmName() or '')..'/'..(UnitFactionGroup('player') or '')
  old=old and old[oldKey] and old[oldKey][name:lower()]
  if old and old.time and now-old.time<=cutoff and positive(old.unitPrice or old.price) then
   return {name=name,unitPrice=old.unitPrice or old.price,market=old.unitPrice or old.price,time=old.time,
    source='Legacy cache',coverage='legacy',sellers=old.sellerCount,history=old.previous,status='unverified identity'}
  end
 end
 return record and {id=record.id,name=record.name,link=record.link,status=record.unitPrice and 'stale' or record.status,
  checkedAt=record.checkedAt,lowestAt=record.lowestAt,history=record.history}
end

function P.Find(query,limit)
 local book=market()
 local matches={}
 if not book then return matches end
 prune(book,time())
 if not sortedRecords then
  sortedRecords={}
  for key,record in pairs(book.items) do
   if record.name then sortedRecords[#sortedRecords+1]={key=key,record=record} end
  end
  table.sort(sortedRecords,function(a,b)
   local aTime=max(a.record.time or 0,a.record.checkedAt or 0)
   local bTime=max(b.record.time or 0,b.record.checkedAt or 0)
   return aTime==bTime and a.key<b.key or aTime>bTime
  end)
 end
 local needle=(query or ''):lower()
 local count=limit or 100
 for _,indexed in ipairs(sortedRecords) do
  if needle=='' or indexed.record.name:lower():find(needle,1,true) or indexed.key==needle then
   matches[#matches+1]=indexed.record
   if #matches>=count then break end
  end
 end
 return matches
end

function P.GetVendor(item)
 local key,id,suffix=identity(item)
 if suffix and suffix~=0 then return end
 local book=market()
 local live=book and liveVendorMarket==activeKey and liveVendors and liveVendors[key]
 local record=book and key and book.vendors[tostring(id or key)]
 if record and time()-record.time>MAX_AGE then record=nil end
 if live and (not record or not record.unlimited or live.unlimited and live.unitPrice<=record.unitPrice) then return live end
 return record
end

local function merchantPrices()
 if not (GetMerchantNumItems and GetMerchantItemLink and GetMerchantItemInfo) then return end
 if not (E.ModuleEnabled and E.ModuleEnabled('auctions')) then return end
 local book=market()
 if not book then return end
 local now=time()
 liveVendorMarket,liveVendors=activeKey,{}
 for i=1,GetMerchantNumItems() do
  local link=GetMerchantItemLink(i)
  local key,id,suffix=identity(link)
  local name,_,cost,bundle,stock,_,extended=GetMerchantItemInfo(i)
  if id and suffix==0 and positive(cost) and positive(bundle) and (not extended or extended==0) and (stock==-1 or stock and stock>0) then
   local prior=book.vendors[key]
   local unit=cost/bundle
   local quote={id=id,name=name,link=link,source='Vendor',time=now,unitPrice=unit,bundle=bundle,buyout=cost,
    unlimited=stock==-1,stock=stock,merchant=UnitName('npc')}
   local current=liveVendors[key]
   if not current or stock==-1 and not current.unlimited or quote.unlimited==current.unlimited and unit<current.unitPrice then
    local live={available=true}
    for field,value in pairs(quote) do live[field]=value end
    liveVendors[key]=live
   end
   if not prior or now-prior.time>MAX_AGE or (stock==-1 and not prior.unlimited) or
    (prior.unlimited==(stock==-1) and unit<=prior.unitPrice) then
    book.vendors[key]=quote
   end
  end
 end
 notify()
end
local vendorWatcher=CreateFrame('Frame')
vendorWatcher:RegisterEvent('MERCHANT_SHOW')
vendorWatcher:RegisterEvent('MERCHANT_UPDATE')
vendorWatcher:RegisterEvent('MERCHANT_CLOSED')
vendorWatcher:SetScript('OnEvent',function(_,event)
 if event=='MERCHANT_CLOSED' then liveVendors,liveVendorMarket=nil,nil;notify()
 else merchantPrices() end
end)
end
