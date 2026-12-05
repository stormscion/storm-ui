-- Run a bounded purchase queue for one merchant visit. Each request must
-- appear in the carried inventory before the next one can be sent.
local E=EpochModsStormscion
local C=E.CPA
if not C or not C.Set then return end
local A={};E.Automation=A
local driver=CreateFrame('Frame');A.driver=driver
local job,opened
function A.IsRestocking()return job~=nil end
local function integer(value,default,low,high)
 value=tonumber(value)
 if not value or value~=value then value=default end
 return math.max(low,math.min(high,math.floor(value)))
end
local function itemID(link,kind)
 return type(link)=='string' and tonumber(link:match(kind..':(%d+)')) or nil
end
local function preferences()
 local s=E.Settings('automation')
 return s.restock
end
local function permitted()
 local s=preferences()
 return s and s.enabled==true and not(E.Profiles and E.Profiles.draft)
    and not InCombatLockdown() and not UnitIsDeadOrGhost('player')
    and not IsShiftKeyDown() and not GetCursorInfo()
end
local function stop()
 local previous=job
 job=nil;driver:SetScript('OnUpdate',nil);driver:UnregisterEvent('UI_ERROR_MESSAGE')
 local sorter=E.Bags and E.Bags.AutoSort
 if previous and sorter then sorter.VendorActionsFinished(previous.changed)end
end

local function learnedReagents(entries)
 local spellItems,highest,learned={},{},{}
 for _,entry in ipairs(entries)do for i=3,#entry do spellItems[entry[i]]=entry[1]end end
 local function observe(id,name,rank)
  if not id or not name then return end
  local best=highest[name]
  if not best or rank>best.rank then highest[name]={rank=rank,id=id}
  elseif rank==best.rank and not spellItems[best.id] and spellItems[id]then best.id=id end
 end
 if E.SpellRules then
  local _,slots=E.SpellRules.Spellbook()
  for _,slot in ipairs(slots)do observe(slot.id,slot.name,slot.number)end
 else
  local book=BOOKTYPE_SPELL or'spell'
  for tab=1,GetNumSpellTabs()do
   local _,_,offset,count=GetSpellTabInfo(tab)
   for slot=(offset or 0)+1,(offset or 0)+(count or 0) do
    local id=itemID(GetSpellLink(slot,book),'spell')
    if id then
     local name,rank=GetSpellInfo(id)
     observe(id,name,tonumber(tostring(rank or''):match('%d+'))or 0)
    end
   end
  end
 end
 for _,best in pairs(highest)do local id=spellItems[best.id];if id then learned[id]=true end end
 return learned
end

local function capacity(id,link,maxStack)
 local remaining=0;local itemFamily=GetItemFamily(link)or 0
 for bag=0,(NUM_BAG_SLOTS or 4) do
  local free,bagFamily=GetContainerNumFreeSlots(bag)
  if free and ((bagFamily or 0)==0 or bit.band(itemFamily,bagFamily)~=0)then
   remaining=remaining+free*maxStack
   if maxStack>1 then
    for slot=1,GetContainerNumSlots(bag)do
     local _,count,locked=GetContainerItemInfo(bag,slot)
     if count and not locked and count<maxStack and itemID(GetContainerItemLink(bag,slot),'item')==id then
      remaining=remaining+maxStack-count
     end
    end
   end
  end
 end
 return remaining
end

local function advance()
 local now=GetTime()
 if not job or now<job.next then return end
 job.next=now+.15
 if not permitted() or now>=job.deadline then stop();return end
 if not MerchantFrame or not MerchantFrame:IsShown()then
  if now>=job.openUntil then stop()end
  return
 end
 if job.pending then
  local p=job.pending
  if GetItemCount(p.id,false)<p.expected then
   if now>=p.deadline then stop()end
   return
  end
  job.pending=nil;job.changed=true;driver:UnregisterEvent('UI_ERROR_MESSAGE')
 end
 if MerchantFrame.selectedTab~=1 then stop();return end
 local B=E.Bags;local Q=B and B.QoL
 if (B and B.IsOrganizing())or(Q and Q.IsMerchantBusy and Q.IsMerchantBusy())then return end
 job.readyUntil=job.readyUntil or now+4
 local n=GetMerchantNumItems()
 if n<1 then if now>=job.readyUntil then stop()end;return end
 if not job.learned then job.learned=learnedReagents(job.entries)end
 local s=preferences()
 local reserve=integer(s.reserve,5,0,10000)*10000
 local money=math.min(job.money or math.huge,GetMoney())
 local availableGold=money-reserve
 if availableGold<0 then stop();return end
 local uncached
 for index=1,n do
  local link=GetMerchantItemLink(index);local id=itemID(link,'item')
  if not id then uncached=true end
  if id and job.learned[id] then
   local entry=s.items and s.items[tostring(id)]
   if not entry or entry.enabled~=false then
    local _,_,price,bundle,stock,_,extended=GetMerchantItemInfo(index)
    if (not extended or extended==0)and type(price)=='number' and price>0 and bundle and bundle>=1 and stock and stock~=0 then
     local maxStack=select(8,GetItemInfo(link))
     if maxStack and maxStack>=1 then
      local count=GetItemCount(id,false)
      local deficit=integer(entry and entry.stacks,1,1,10)*maxStack-count
      if deficit>0 then
       local units=capacity(id,link,maxStack)
       local lots=math.min(math.ceil(deficit/bundle),math.floor(units/bundle),math.floor(availableGold/price),
          stock<0 and math.huge or math.floor(stock/bundle),math.max(1,math.floor(maxStack/bundle)))
       if lots>=1 then
        job.money=money-price*lots
        job.pending={id=id,expected=count+bundle*lots,deadline=now+3}
        driver:RegisterEvent('UI_ERROR_MESSAGE')
        if not pcall(BuyMerchantItem,index,lots)then stop()end
        return
       end
      end
     else uncached=true end
    end
   end
  end
 end
 if not uncached or now>=job.readyUntil then stop()end
end

function A.ApplySettings()
 stop()
 local s=preferences()
 if s and s.enabled==true then
  driver:RegisterEvent('MERCHANT_SHOW');driver:RegisterEvent('MERCHANT_CLOSED')
 else
  driver:UnregisterEvent('MERCHANT_SHOW');driver:UnregisterEvent('MERCHANT_CLOSED')
  opened=nil
 end
end
function A.ResetRestocking()
 C.Set('automation','restock',{enabled=false,reserve=5,items={}})
 A.ApplySettings()
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_LOGIN'then
  A.ApplySettings()
 elseif event=='MERCHANT_CLOSED'then
  opened=nil;stop()
 elseif event=='UI_ERROR_MESSAGE'then
  if job and job.pending then stop()end
 elseif event=='MERCHANT_SHOW'and not opened then
  opened=true
  if not permitted()or not GetSpellLink or not GetNumSpellTabs or not GetSpellTabInfo then return end
  local _,class=UnitClass('player')
  for _,entry in ipairs(E.ReagentCatalogue)do
   if entry[1]==class then
    local now=GetTime()
    job={entries=entry[3],next=now+.35,openUntil=now+5,deadline=now+35}
    local bags=E.Bags
    if bags and bags.InterruptAutomaticSort then bags.InterruptAutomaticSort()end
    driver:SetScript('OnUpdate',advance)
    break
   end
  end
 end
end)
