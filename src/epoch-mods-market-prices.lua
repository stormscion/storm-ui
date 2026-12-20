-- Auction observations and merchant prices shared by Market, professions and tooltips.
do
local E=EpochModsStormscion
local P={}
E.MarketPrices=P
local DAY=86400
local MAX_AGE,MAX_ITEMS,MAX_HISTORY=30*DAY,8000,14
local floor,max=math.floor,math.max
local listeners={}
local activeKey,activeMarket,activeDB,sortedRecords
local nextPrune=0
local notified,notificationFrame

local function positive(value)
 value=tonumber(value)
 if value and value>0 and value<math.huge then return value end
end

local function identity(item)
 if type(item)=='table' then
  return identity(item.link and item.link~='' and item.link or item.itemID or item.id or item.name)
 end
 local id=positive(item)
 if id and id==floor(id) then return tostring(id),id,0 end
 if type(item)~='string' then return end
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
 sortedRecords=nil
 nextPrune=0
 return activeMarket
end

local function prune(book,now,force)
 if not force and now<nextPrune then return end
 nextPrune=now+120
 sortedRecords=nil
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
   local aTime,bTime=items[a].time or items[a].checkedAt or 0,items[b].time or items[b].checkedAt or 0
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

function P.Observe(rows,context)
 local book=market()
 if not book or type(rows)~='table' then return end
 context=context or {}
 local now=time()
 prune(book,now)
 local complete=context.complete and context.fullItems
 local source=context.source or 'browse'
 local groups={}
 local player=UnitName('player')
 player=player and player:lower()
 for _,row in ipairs(rows) do
  local buyout,count=positive(row.buyout or row.price),positive(row.count or row.stack)
  local owner=row.owner and row.owner~='' and row.owner:match('^[^-]+')
  local seller=owner and owner:lower()
  if buyout and count and (not seller or seller~=player) then
   local key,id,suffix=identity(row.link or row.itemID or row.id or row.name)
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
 for key,group in pairs(groups) do
  local record=entry(book,key)
  record.id,record.suffix=group.id,group.suffix
  record.name,record.link=group.name or record.name,group.link or record.link
  record.lowest,record.lowestAt,record.lowestBuyout,record.lowestCount=group.low.price,now,group.low.buyout,group.low.count
  record.checkedAt,record.status=now,complete and 'complete' or 'partial'
  if complete then record.lastCompleteAt=now end
  local sellers=#group.offers
  local candidate=group.offers[sellers>=3 and 2 or 1] or group.low
  local rank
  if sellers>=3 then rank=complete and 4 or 3
  elseif sellers>0 then rank=complete and 2 or 1
  else rank=0 end
  local coverage=complete and 'complete' or 'partial'
  local expired=now-(record.time or 0)>MAX_AGE
  -- A new page can update its observed low without replacing a corroborated estimate.
  if expired or (not record.rank) or rank>=record.rank then
   record.unitPrice,record.market,record.time=candidate.price,candidate.price,now
   record.sellers,record.source,record.coverage,record.rank=sellers,source,coverage,rank
   record.recent=nil
   addHistory(record,now)
  else
   record.recent={unitPrice=candidate.price,market=candidate.price,time=now,sellers=sellers,source=source,coverage=coverage}
  end
 end
 if book.count>MAX_ITEMS then prune(book,now,true) end
 if next(groups) then sortedRecords=nil;notify() end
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
 record.status=status or 'complete'
 record.checkedAt=now
 if record.status=='complete' or record.status=='empty' or record.status=='no_buyout' then
  record.lastCompleteAt=now
 end
 if type(context)=='table' then record.checkedSource=context.source end
 if record.status=='empty' or record.status=='no_buyout' then
  record.lowest,record.lowestAt,record.lowestBuyout,record.lowestCount=nil,nil,nil,nil
  record.recent=nil
 end
 if book.count>MAX_ITEMS then prune(book,now,true) end
 sortedRecords=nil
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
 if api and id and suffix==0 then call,arg=api.GetAuctionPriceByItemID,id
 elseif api and type(item)=='string' and item:find('item:',1,true) then call,arg=api.GetAuctionPriceByItemLink,item end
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
  return value and value.unitPrice and value.time and now-value.time<=cutoff
 end
 if usable(record) then return record end
 if record and usable(record.recent) then
  local recent=record.recent
  return {id=record.id,name=record.name,link=record.link,unitPrice=recent.unitPrice,market=recent.market,
   time=recent.time,sellers=recent.sellers,source=recent.source,coverage=recent.coverage,status=record.status,
   lowest=record.lowest,lowestAt=record.lowestAt,history=record.history}
 end
 name=name or record and record.name or id and GetItemInfo(id)
 if not id and name then
  -- Common loose searches use names, but changing variants may share a name.
  local match,needle=nil,name:lower()
  for _,candidate in pairs(book.items) do
   if candidate.id and candidate.name and candidate.name:lower()==needle and usable(candidate) then
    if match then match=nil;break end
    match=candidate
   end
  end
  if match then return match end
 end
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
   local aTime,bTime=a.record.time or a.record.checkedAt or 0,b.record.time or b.record.checkedAt or 0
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
 local key,id=identity(item)
 local book=market()
 local record=book and key and book.vendors[tostring(id or key)]
 if record and time()-record.time<=MAX_AGE then return record end
end

local function merchantPrices()
 if not (GetMerchantNumItems and GetMerchantItemLink and GetMerchantItemInfo) then return end
 if not (E.ModuleEnabled and E.ModuleEnabled('auctions')) then return end
 local book=market()
 if not book then return end
 local now=time()
 local changed
 for i=1,GetMerchantNumItems() do
  local link=GetMerchantItemLink(i)
  local key,id,suffix=identity(link)
  local name,_,cost,bundle,stock,_,extended=GetMerchantItemInfo(i)
  if id and suffix==0 and positive(cost) and positive(bundle) and (not extended or extended==0) and (stock==-1 or stock and stock>0) then
   local prior=book.vendors[key]
   local unit=cost/bundle
   if not prior or now-prior.time>MAX_AGE or (stock==-1 and not prior.unlimited) or
    (prior.unlimited==(stock==-1) and unit<=prior.unitPrice) then
    book.vendors[key]={id=id,name=name,link=link,source='Vendor',time=now,unitPrice=unit,bundle=bundle,buyout=cost,
     unlimited=stock==-1,stock=stock,merchant=UnitName('npc')}
    changed=true
   end
  end
 end
 if changed then notify() end
end
local vendorWatcher=CreateFrame('Frame')
vendorWatcher:RegisterEvent('MERCHANT_SHOW')
vendorWatcher:RegisterEvent('MERCHANT_UPDATE')
vendorWatcher:SetScript('OnEvent',merchantPrices)
end
