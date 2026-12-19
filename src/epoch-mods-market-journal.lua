-- Record completed auction mail separately from listing observations.
do
local E=EpochModsStormscion
local J={}
E.MarketJournal=J
local DAY,MAX_RECORDS=86400,400
local floor=math.floor

local function records()
 local db=EpochModsStormscionDB
 if not db then return end
 local player=UnitName('player')
 if not player then return end
 local key=(GetRealmName() or '')..'/'..player
 db.auctionJournal=db.auctionJournal or {}
 db.auctionJournal[key]=db.auctionJournal[key] or {}
 return db.auctionJournal[key]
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
 if not (GetInboxNumItems and GetInboxHeaderInfo and GetInboxInvoiceInfo and E.ModuleEnabled('auctions')) then return end
 local log=records()
 if not log then return end
 local now=time()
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
 local needle=(query or ''):lower()
 for _,record in ipairs(records() or {}) do
  if record.name:lower():find(needle,1,true) then result[#result+1]=record end
 end
 return result
end

local driver=CreateFrame('Frame')
driver:RegisterEvent('MAIL_INBOX_UPDATE')
driver:SetScript('OnEvent',J.ReadInbox)
end
