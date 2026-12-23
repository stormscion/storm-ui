-- Record completed auction mail separately from listing observations.
do
local E=EpochModsStormscion
local J={}
E.MarketJournal=J
local DAY,MAX_RECORDS=86400,400
local floor=math.floor

local function character()
 local db=EpochModsStormscionDB
 if not db then return end
 local player=UnitName('player')
 if not player then return end
 return db,(GetRealmName() or '')..'/'..player
end
local function records()
 local db,key=character()
 if not db then return end
 db.auctionJournal=db.auctionJournal or {}
 db.auctionJournal[key]=db.auctionJournal[key] or {}
 return db.auctionJournal[key]
end

-- Shopping uses current, claimable attachments, never historical purchases.
-- Retain only item keys, counts and expiry times for this character.
local function stock(create)
 local db,key=character()
 if not db then return end
 local all=db.auctionMailStock
 if not create then return all and all[key]end
 if not all then all={};db.auctionMailStock=all end
 if not all[key]then all[key]={contents={},incoming={}}end
 return all[key]
end
local function units(rows,now)
 local count=0
 if rows then for _,row in ipairs(rows)do if row.expires>now then count=count+row.count end end end
 return count
end
function J.MailCount(item)
 local saved=stock(false)
 local key=saved and E.MarketPrices.Key(item)
 if not key then return 0 end
 local now=time()
 return units(saved.contents[key],now)+units(saved.incoming[key],now)
end
local function addStack(map,key,count,expires)
 local list=map[key]or{}
 map[key]=list
 list[#list+1]={count=count,expires=expires}
end
function J.RememberPurchase(lot)
 local key=lot and E.MarketPrices.Key(lot)
 if not key or not lot.count or lot.count<=0 then return end
 local saved=stock(true)
 if saved then addStack(saved.incoming,key,lot.count,time()+30*DAY)end
end
local function readStock(now)
 if not GetInboxItem or not GetInboxItemLink then return end
 local saved=stock(true)
 if not saved then return end
 local loaded,total=GetInboxNumItems()
 local contents,bought={},{}
 for i=1,loaded do
  local _,_,_,_,_,cod,days,attached=GetInboxHeaderInfo(i)
  if not days then return end
  if days>0 and (cod or 0)==0 and attached and attached~=0 then
   local count=0
   local invoice=GetInboxInvoiceInfo and GetInboxInvoiceInfo(i)
   for slot=1,ATTACHMENTS_MAX_RECEIVE or 12 do
    local link=GetInboxItemLink(i,slot)
    local key=link and E.MarketPrices.Key(link)
    if key then
     local quantity=select(3,GetInboxItem(i,slot))
     if not quantity or quantity<=0 then return end
     addStack(contents,key,quantity,now+days*DAY)
     if invoice=='buyer'then bought[key]=(bought[key]or 0)+quantity end
     count=count+1
     if count==attached then break end
    end
   end
   if count==0 or type(attached)=='number'and count<attached then return end
  end
 end
 -- Match new auction attachments once. A mailbox update may precede the
 -- invoice cache or arrive while purchases are still in transit.
 for key,rows in pairs(saved.incoming)do
  local arrived=math.max(0,(bought[key]or 0)-(saved.bought and saved.bought[key]or 0))
  if not GetInboxInvoiceInfo or not bought[key]then
   arrived=math.max(0,units(contents[key],now)-units(saved.contents[key],now))
  end
  for i=#rows,1,-1 do
   local row=rows[i]
   if row.expires>now then
    local claimed=math.min(row.count,arrived)
    row.count,arrived=row.count-claimed,arrived-claimed
   end
   if row.count==0 or row.expires<=now then table.remove(rows,i)end
  end
  if #rows==0 then saved.incoming[key]=nil end
 end
 saved.contents,saved.bought=contents,bought
 saved.partial=total and loaded<total or nil
end

local function subjectName(subject,format)
 if not (type(format)=='string' and type(subject)=='string') then return end
 local start,stop=format:find('%s',1,true)
 if not start then return end
 local before,after=format:sub(1,start-1),format:sub(stop+1)
 if subject:sub(1,#before)==before and (after=='' or subject:sub(-#after)==after) then
  return subject:sub(#before+1,#subject-#after)
 end
end

local function read(index,now)
 local _,_,sender,subject,money,_,days,attachments,_,_,_,canReply=GetInboxHeaderInfo(index)
 if not (sender and days and days>0) then return end
 local kind,name,partner,bid,buyout,deposit,cut=GetInboxInvoiceInfo(index)
 local link=attachments and attachments~=0 and GetInboxItemLink and GetInboxItemLink(index,1)
 local count=link and select(3,GetInboxItem(index,1))
 local expired
 if kind=='seller' and money and money>0 then
  kind='Sold'
 elseif kind=='buyer' and link then
  kind='Bought'
 elseif not kind and link and (not canReply or canReply==0) then
  expired=subjectName(subject,AUCTION_EXPIRED_MAIL_SUBJECT)
  if not expired then return end
  kind,name='Expired',expired
 else return end
 name=name or (link and GetItemInfo(link))
 if not name then return end
 local gross=math.max(tonumber(bid) or 0,0)
 local net=kind=='Sold' and math.max(0,money-(tonumber(deposit) or 0)) or nil
 if gross<=0 and kind=='Sold' then gross=net+(tonumber(cut) or 0) end
 if gross<=0 and kind=='Bought' then gross=tonumber(buyout) or 0 end
 local signature=table.concat({kind,sender,subject or '',partner or '',tostring(gross),tostring(money or 0),
  tostring(count or 0),E.MarketPrices.Key(link or name) or name},'\031')
 return {signature=signature,kind=kind,name=name,link=link,count=count,gross=gross,net=net,time=now,
  expires=floor(now+days*DAY+.5)}
end

function J.ReadInbox()
 if not (GetInboxNumItems and GetInboxHeaderInfo and E.ModuleEnabled('auctions')) then return end
 local now=time()
 readStock(now)
 if not GetInboxInvoiceInfo then return end
 local log=records()
 if not log then return end
 local prior,counted={},{}
 for i=#log,1,-1 do
  local record=log[i]
  if now-record.time>60*DAY then
   table.remove(log,i)
  elseif record.expires>=now-30 then
   local group=prior[record.signature] or {}
   group[#group+1]=record
   prior[record.signature]=group
  end
 end
 for i=1,GetInboxNumItems() do
  local record=read(i,now)
  if record then
   local match
   for _,candidate in ipairs(prior[record.signature] or {}) do
    if not counted[candidate] and math.abs(candidate.expires-record.expires)<=5 then match=candidate;break end
   end
   if match then counted[match]=true else table.insert(log,1,record) end
  end
 end
 while #log>MAX_RECORDS do table.remove(log) end
end

function J.Find(query)
 local result={}
 local totals={bought=0,sold=0,spent=0,earned=0,expired=0,unknown=0}
 local needle=(query or ''):lower()
 for _,record in ipairs(records() or {}) do
  if record.name:lower():find(needle,1,true) then
   result[#result+1]=record
   -- Invoices are for the whole auction. A seller receipt already excludes
   -- the AH cut and its net field also excludes the returned deposit.
   if record.kind=='Bought' then
    totals.bought=totals.bought+1
    if record.gross and record.gross>0 then totals.spent=totals.spent+record.gross
    else totals.unknown=totals.unknown+1 end
   elseif record.kind=='Sold' then
    totals.sold=totals.sold+1
    if record.net then totals.earned=totals.earned+record.net
    else totals.unknown=totals.unknown+1 end
   elseif record.kind=='Expired' then totals.expired=totals.expired+1 end
  end
 end
 if totals.unknown==0 then totals.net=totals.earned-totals.spent end
 return result,totals
end

local driver=CreateFrame('Frame')
local open=false
driver:RegisterEvent('MAIL_SHOW')
driver:RegisterEvent('MAIL_CLOSED')
driver:RegisterEvent('MAIL_INBOX_UPDATE')
driver:SetScript('OnEvent',function(_,event)
 if event=='MAIL_CLOSED'then open=false
 elseif event=='MAIL_SHOW'then
  open=true
  if GetInboxNumItems and GetInboxNumItems()>0 then J.ReadInbox()end
 elseif open then J.ReadInbox()end
end)
end
