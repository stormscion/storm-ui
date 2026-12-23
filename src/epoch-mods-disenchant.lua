-- Disenchant outcomes, cached valuation, and the Alt item price readout.
do
local E=EpochModsStormscion
local D={MaxQuoteAge=86400,RefreshLimit=24}
E.Disenchant=D
local stockLoadAttempted

local function loadStockReference()
 if not stockLoadAttempted and LoadAddOn then
  stockLoadAttempted=true
  LoadAddOn('StormUIDisenchantDataWrath')
 end
 return E.DisenchantDataWrath
end

local function itemID(item)
 local kind=type(item)
 if kind=='table' then return itemID(item.link) or itemID(item.id or item.itemID) end
 local id=tonumber(item)
 if kind=='string' and not id then
  id=tonumber(item:match('^item:(%d+)') or item:match('|Hitem:(%d+)'))
 end
 if id and id>0 and id<math.huge and id%1==0 then return id end
end

local function gearClass(id)
 return id==2 or id==4
end

local function classID(label)
 if not label then return end
 local weapon,armor
 if GetAuctionItemClasses then weapon,armor=GetAuctionItemClasses() end
 if label==(weapon or 'Weapon') then return 2 end
 if label==(armor or 'Armor') then return 4 end
end

local function itemLink(item)
 if type(item)=='table' then item=item.link end
 if type(item)=='string' and (item:match('^item:%d+') or item:match('|Hitem:%d+')) then return item end
end

local function details(item,id,readInfo)
 local input=type(item)=='table' and item or {}
 local link=itemLink(item)
 local name,quality,level,class,vendor,bindType,classKnown,stackSize
 if GetItemInfo and readInfo and not (input.classID and input.quality and input.itemLevel) then
  local cachedName,_,q,ilvl,_,kind,_,stack,_,_,price,numericClass,_,binding=GetItemInfo(link or id)
  stackSize=stack
  name,quality,level,class,vendor,bindType=cachedName,q,ilvl,numericClass or classID(kind),price,binding
  classKnown=numericClass~=nil or kind~=nil
 end
 return {id=id,link=link or ('item:'..id),name=name or input.name or ('Item '..id),
  classID=input.classID or class,quality=input.quality or quality,itemLevel=input.itemLevel or level,
  stackSize=stackSize,vendor=input.vendor or vendor,bindType=input.bindType or bindType},input.classID~=nil or classKnown
end

local function rebornRealm()
 local realm=GetRealmName and (GetRealmName() or ''):lower() or ''
 return realm=='glittermurk' or realm:find('epoch',1,true)~=nil or realm:find('reborn',1,true)~=nil
  or E.SpellRules and E.SpellRules.Active and E.SpellRules.Active()=='Epoch'
end

local function material(id,name,link)
 return {id=id,name=name or ('Item '..id),link=link or ('item:'..id)}
end

local function appendOutcome(result,entry,name,link)
 local id,chance,low,high,group=unpack(entry)
 local outcome=material(id,name,link)
 outcome.chance,outcome.min,outcome.max,outcome.group=chance,low,high,group
 outcome.expected=chance*(low+high)/2
 result.outcomes[#result.outcomes+1]=outcome
end

local function verified(result,record)
 local item=result.item
 if type(record)~='table' or type(record.provenance)~='string' or record.provenance=='' or not gearClass(record.classID)
  or type(record.quality)~='number' or type(record.itemLevel)~='number' then return end
 if (item.classID and record.classID~=item.classID) or (item.quality and record.quality~=item.quality)
  or (item.itemLevel and record.itemLevel~=item.itemLevel) then return end
 if record.eligible==false then
  result.status='ineligible'
 elseif type(record.outcomes)=='table' and #record.outcomes>0 then
  for _,row in ipairs(record.outcomes) do
   if not (type(row)=='table' and type(row.id)=='number' and itemID(row.id) and type(row.name)=='string' and row.name~=''
    and type(row.chance)=='number' and row.chance>0
    and row.chance<=1 and type(row.min)=='number' and type(row.max)=='number'
    and row.min>=1 and row.min%1==0 and row.max>=row.min and row.max%1==0) then return end
  end
  result.status,result.outcomes='available',{}
  for _,row in ipairs(record.outcomes) do
   appendOutcome(result,{row.id,row.chance,row.min,row.max,row.group},row.name,row.link)
  end
 else return end
 result.source,result.provenance='reborn-verified',record.provenance
 result.noDrop,result.skill=record.noDrop,record.skill
 result.isGear=true
end

local function lookup(item,fromTooltip)
 local id=itemID(item)
 if not id then return end
 local reborn=rebornRealm()
 local overrides=E.DisenchantDataReborn
 local override=reborn and overrides and overrides[id]
 local readInfo=fromTooltip or itemLink(item)
 local info,classKnown=details(item,id,readInfo)
 local result={item=info,status='unknown',source=reborn and 'reborn-unknown' or 'wrath-unknown',
  isGear=gearClass(info.classID)}
 if override then
  if not classKnown or result.isGear then verified(result,override) end
  return result
 end

 local stock=E.DisenchantDataWrath
 local supportedQuality=not info.quality or (info.quality>=2 and info.quality<=4)
 if not stock and supportedQuality and (result.isGear or not fromTooltip and not classKnown) then
  stock=loadStockReference()
  if not stock then result.reason='data-unavailable' end
 end
 local profileID=stock and stock.items[id]
 local profile=profileID and stock.profiles[profileID]
 local class,quality,level,template,skill,bindType,wrathBuild
 if profile then class,quality,level,template,skill,bindType,wrathBuild=unpack(profile) end
 if reborn and not readInfo and wrathBuild==1 then
  info,classKnown=details(item,id,true)
  result.item=info
 end
 result.isGear=gearClass(info.classID) or not classKnown and gearClass(class)
 if profile and ((classKnown and info.classID~=class)
  or (info.quality and info.quality~=quality) or (info.itemLevel and info.itemLevel~=level)) then
  return result
 end
 if reborn then
  -- Only a matching stock item is a basis for an estimate on a custom realm.
  if not (wrathBuild==1 and info.classID==class and info.quality==quality and info.itemLevel==level) then return result end
 elseif (classKnown and not gearClass(info.classID)) or (info.quality and (info.quality<2 or info.quality>4)) then
  result.status,result.source='ineligible','wrath-stock'
  return result
 end
 if not profile then return result end
 if template==0 then
  if not reborn then result.status,result.source,result.provenance='ineligible','wrath-stock',stock.provenance end
  return result
 end
 local loot=stock.templates[template]
 if not loot then return result end
 result.status,result.source,result.provenance='available',reborn and 'wrath-estimate' or 'wrath-stock',stock.provenance
 result.template,result.noDrop,result.outcomes=template,loot.noDrop,{}
 info.classID,info.quality,info.itemLevel=class,quality,level
 if not reborn then
  result.skill=skill
  info.bindType=info.bindType or bindType
 end
 for _,row in ipairs(loot) do appendOutcome(result,row,stock.names[row[1]]) end
 return result
end

function D.Lookup(item)
 return lookup(item)
end

local function priceStatus(quote)
 if not quote then return 'missing' end
 if quote.status=='stale' or (type(quote.time)=='number' and time and time()-quote.time>D.MaxQuoteAge) then return 'stale' end
 if quote.status=='empty' or quote.status=='no_buyout' then return 'empty' end
 local price=quote.unitPrice
 if type(price)~='number' or not (price>0 and price<math.huge) then return 'missing' end
 if quote.status=='unverified age' or quote.status=='unverified identity' then return 'unverified' end
 return 'priced'
end

local function value(result)
 if not result or result.status~='available' then return end
 local prices=E.MarketPrices
 local cut,cutSource
 if prices and prices.Cut then cut,cutSource=prices.Cut() end
 if type(cut)~='number' or not (cut>=0 and cut<=1) then cut,cutSource=nil,nil end
 local get=prices and prices.Get
 local byID,subtotal,priced={},0,0
 result.missing,result.stale,result.unverified={},{},{}
 for _,outcome in ipairs(result.outcomes) do
  local quote=byID[outcome.id]
  if not quote then
   local record=get and get(outcome,D.MaxQuoteAge)
   quote={record=record,status=priceStatus(record)}
   byID[outcome.id]=quote
   if quote.status=='priced' then
    priced=priced+1
   else
    local list=result[quote.status] or result.missing
    list[#list+1]=outcome
   end
  end
  outcome.quote,outcome.priceStatus=quote.record,quote.status
  if quote.status=='priced' then
   outcome.gross=outcome.expected*quote.record.unitPrice
   subtotal=subtotal+outcome.gross
  end
 end
 result.cut,result.cutSource=cut,cutSource
 result.vendor=result.item.vendor
 if priced>0 then
  result.knownGross=subtotal
  result.knownValue=cut and subtotal*(1-cut)
 end
 result.complete=#result.missing==0 and #result.stale==0 and #result.unverified==0
 if result.complete then result.gross,result.net=result.knownGross,result.knownValue end
 local item=result.item
 if get and (not item.bindType or item.bindType==0 or item.bindType==2 or item.bindType==3) then
  local direct=get(item,D.MaxQuoteAge)
  local status=priceStatus(direct)
  result.directQuote,result.directStatus=direct,status
  if status=='priced' then
   result.directGross=direct.unitPrice
   result.directNet=cut and direct.unitPrice*(1-cut)
   if result.net and result.directNet then result.margin=result.net-result.directNet end
  end
 end
 return result
end

function D.Value(item)
 return value(lookup(item))
end

function D.Materials(item)
 local result=lookup(item)
 if not result or result.status~='available' then return end
 local items,seen={},{}
 for _,outcome in ipairs(result.outcomes) do
  if not seen[outcome.id] then
   seen[outcome.id]=true
   items[#items+1]=material(outcome.id,outcome.name,outcome.link)
  end
 end
 return items
end

function D.BagItems()
 local items={}
 if not (GetContainerNumSlots and GetContainerItemLink) then return items end
 for bag=0,NUM_BAG_SLOTS or 4 do
  for slot=1,GetContainerNumSlots(bag) or 0 do
   local link=GetContainerItemLink(bag,slot)
   if link then items[#items+1]=link end
  end
 end
 return items
end

function D.CollectMaterials(items)
 local materials,gear,seen={},{},{}
 for _,item in ipairs(items or {}) do
  local id=itemID(item)
  if id and not gear[id] then
   local found=D.Materials(item)
   if found then
    gear[id]=true
    for _,mat in ipairs(found) do
     if not seen[mat.id] then
      if #materials==D.RefreshLimit then return materials,true end
      seen[mat.id]=true
      materials[#materials+1]=mat
     end
    end
   end
  end
 end
 return materials,false
end

-- Call from an explicit player click. The Auction House owns the queries.
function D.QueueMaterialRefresh(items,label,callback)
 local auction=E.AuctionHouse
 if not (auction and auction.QueuePriceRefresh) then return false,'Auction House price refresh is unavailable.' end
 local materials,truncated=D.CollectMaterials(items)
 if #materials==0 then return false,'No known disenchant materials for these items.' end
 if truncated then return false,('Choose a smaller selection to refresh up to %d materials.'):format(D.RefreshLimit) end
 local locale=GetLocale and GetLocale()
 if locale and locale~='enUS' and locale~='enGB' then
  -- Have the explicit refresh resolve local auction search names from the IDs.
  for _,item in ipairs(materials) do item.name=nil end
 end
 return auction.QueuePriceRefresh(materials,label or 'Disenchant materials',callback)
end

local C=E.CPA
local I=E.Interface
local schema=C and C.schemas and C.schemas.interface
local setting='tooltipDisenchant'
if schema then
 local section
 for _,candidate in ipairs(schema.sections) do
  if candidate.id=='tooltipVendor' then section=candidate;break end
 end
 if not section then
  section={id='tooltipVendor',title='Item tooltip prices',fields={}}
  schema.sections[#schema.sections+1]=section
 end
 section.fields[#section.fields+1]={key=setting,type='toggle',default=false,
  label='Show disenchant outcomes on Alt',
  tooltip='Hold Alt over equipment to see possible materials and cached Auction House values.'}
 if I and C.Set then
  function I.ResetDisenchantTooltip() C.Set('interface',setting,false) end
  section.fields[#section.fields+1]={type='action',method='ResetDisenchantTooltip',label='Reset disenchant tooltip'}
 end
end
if not (C and C.Get and GameTooltip and GameTooltip.HookScript and CreateFrame) then return end

local function active()
 return E.ModuleEnabled('tooltips') and IsAltKeyDown and IsAltKeyDown()
end

local function coins(amount)
 local copper=math.floor(math.abs(amount)+.5)
 local text=GetCoinTextureString and GetCoinTextureString(copper,10) or (copper..'c')
 return amount<0 and copper>0 and ('-'..text) or text
end

local priceLabels={missing='no quote',empty='no listings',stale='stale quote',unverified='unverified quote'}
local qualityLabels={[2]=ITEM_QUALITY2_DESC or 'Uncommon',[3]=ITEM_QUALITY3_DESC or 'Rare',[4]=ITEM_QUALITY4_DESC or 'Epic'}

local function render(tip,result)
 tip:AddLine('Disenchant',1,.82,0)
 if result.source=='wrath-estimate' then
  local gear=result.item
  tip:AddLine(('Reborn estimate · Wrath reference · %s %s · item level %d'):format(
   qualityLabels[gear.quality],gear.classID==2 and 'weapon' or 'armor',gear.itemLevel),.84,.76,.56,true)
 elseif result.source=='reborn-verified' then
  tip:AddLine('Verified Reborn item data',.84,.76,.56)
 elseif result.source=='wrath-stock' then
  tip:AddLine('Wrath reference',.84,.76,.56)
 end
 if result.status~='available' then
  local status=result.status=='ineligible' and 'Cannot be disenchanted'
   or result.reason=='data-unavailable' and 'Wrath reference data unavailable'
   or result.source=='reborn-unknown' and 'Reborn outcomes unknown' or 'Disenchant outcomes unknown'
  tip:AddLine(status,.82,.82,.82)
  return
 end
 for _,outcome in ipairs(result.outcomes) do
  local count=outcome.min==outcome.max and tostring(outcome.min) or (outcome.min..'–'..outcome.max)
  local label=outcome.name
  if priceLabels[outcome.priceStatus] then label=label..' ('..priceLabels[outcome.priceStatus]..')' end
  tip:AddDoubleLine(label,('%g%% × %s'):format(outcome.chance*100,count),.9,.9,.9,1,1,1)
 end
 if result.noDrop and result.noDrop>0 then
  tip:AddDoubleLine('No materials',('%g%%'):format(result.noDrop*100),.8,.8,.8,.8,.8,.8)
 end
 if result.net then
  tip:AddDoubleLine('Expected materials (AH net)',coins(result.net),.7,.9,1,1,1,1)
 elseif result.knownValue then
  tip:AddDoubleLine('Priced materials only (AH net)',coins(result.knownValue),.7,.9,1,1,1,1)
 elseif result.knownGross then
  tip:AddDoubleLine(result.complete and 'Expected materials (AH gross)' or 'Priced materials only (AH gross)',
   coins(result.knownGross),.7,.9,1,1,1,1)
 end
 if result.directGross then
  local label=result.directNet and 'Direct AH quote (net, if tradable)' or 'Direct AH quote (gross, if tradable)'
  tip:AddDoubleLine(label,coins(result.directNet or result.directGross),.8,.8,.8,1,1,1)
 end
 if result.margin then
  tip:AddDoubleLine('Estimated DE margin vs direct AH',coins(result.margin),.7,.9,1,1,1,1)
 end
end

-- The same item can have a different count in every slot. Only trust the
-- hovered source, and keep the actual offer separate from the AH estimate.
local function matches(a,b)
 a,b=itemLink(a),itemLink(b)
 if not a or not b then return false end
 if a==b then return true end
 local key=E.MarketPrices and E.MarketPrices.Key
 if key then local k=key(a);return k and k==key(b)end
 return a:match('item:[^|]+')==b:match('item:[^|]+')
end
local function stackContext(tip,owner,link)
 if tip.stormPriceOwner==owner and tip.stormPriceLink==link then
  return tip.stormPriceCount,tip.stormPriceKind,tip.stormPriceTotal
 end
 local lot=owner and owner.lot
 if type(lot)=='table'and matches(lot.link,link)then
  if lot.price then return lot.count,'Listed',lot.price end
  return lot.count,'In bags'
 end
 local stack=owner and owner.stack
 if type(stack)=='table'and matches(stack.link,link)then return stack.count,'Stack' end
 if tip.stormDetailOwner~=owner then return end
 local method,a,b=tip.stormDetailMethod,tip.stormDetailA,tip.stormDetailB
 if method=='SetInventoryItem' then
  local name=owner and owner.GetName and owner:GetName()
  b=name and tonumber(name:match('^BankFrameItem(%d+)$'))
  if not b then return end
  a=BANK_CONTAINER or -1
 elseif method=='SetAuctionItem' and GetAuctionItemInfo then
  if GetAuctionItemLink and not matches(GetAuctionItemLink(a,b),link)then return end
  local _,_,n,_,_,_,_,_,buyout=GetAuctionItemInfo(a,b)
  return n,'Listed',buyout
 elseif method=='SetAuctionSellItem' and GetAuctionSellItemInfo then
  return (select(3,GetAuctionSellItemInfo()))
 elseif method=='SetMerchantItem' and GetMerchantItemInfo then
  if GetMerchantItemLink and not matches(GetMerchantItemLink(a),link)then return end
  local _,_,price,n,_,_,extended=GetMerchantItemInfo(a)
  return n,'Bundle',(not extended or extended==0)and price or nil
 elseif method~='SetBagItem' then return end
 local read=E.Client and E.Client.GetContainerItem
 if read then
  local _,current,count=read(a,b)
  if matches(current,link)then return count end
 elseif GetContainerItemLink and GetContainerItemInfo and matches(GetContainerItemLink(a,b),link)then
  return (select(2,GetContainerItemInfo(a,b)))
 end
end

local function unitCoins(unit)
 if unit%1==0 then return coins(unit)end
 local auction=E.AuctionHouse
 if auction and auction.UnitPriceText then return auction.UnitPriceText(unit,1)end
 return ('%.2fc'):format(unit)
end
local function priceRows(tip,unit,vendor,full,count,kind,total)
 local function row(label,n)
  local parts={}
  if total then
   local source=kind=='Bundle'and 'Buy' or 'Buyout'
   if n~=count and n>1 then source='At rate' end
   parts[#parts+1]='|cff9ce5ff'..source..'|r '..(n==count and coins(total)or unitCoins(total/count*n))
  end
  if unit then parts[#parts+1]='|cffffd36bAH|r '..(n==1 and unitCoins(unit)or coins(unit*n))end
  if vendor then parts[#parts+1]='|cffb4c6d8Sell|r '..coins(vendor*n)end
  tip:AddDoubleLine(label,table.concat(parts,'   '),.91,.91,.91,1,1,1)
 end
 row('Each',1)
 if count>1 then
  local label=kind or 'Stack'
  if count==full and label=='Stack'then label='Full' end
  row(label..' ×'..count,count)
 end
 if full and full>1 and full~=count then row('Full ×'..full,full)end
end

local driver=CreateFrame('Frame')
local panel,shownTip,shownOwner,shownLink,shownCount,shownDE,subscribed
local shownKind,shownTotal,pendingItem
local function waitForItem(id)
 if pendingItem==id then return end
 pendingItem=id
 if id then driver:RegisterEvent('GET_ITEM_INFO_RECEIVED')
 else driver:UnregisterEvent('GET_ITEM_INFO_RECEIVED')end
end
local function hide()
 waitForItem(nil)
 if panel then panel:Hide() end
 if subscribed then subscribed.Unsubscribe(driver);subscribed=nil end
 shownTip,shownOwner,shownLink,shownCount,shownDE=nil,nil,nil,nil,nil
end

local function currentItem(tip)
 if not (tip and tip:IsShown()) then return end
 if tip.stormPriceOwner==tip:GetOwner()and tip.stormPriceLink then return tip.stormPriceLink end
 local name,link=tip:GetItem()
 if name and link then return link end
end

local update
local function schedule()
 driver:SetScript('OnUpdate',update)
end

-- For custom rows and native sources that do not expose their context via
-- GetItem(). Store only the current hover, even if Alt is pressed later.
function D.PriceContext(tip,link,kind,count,total)
 if not itemLink(link)then return end
 tip.stormPriceOwner,tip.stormPriceLink=tip:GetOwner(),link
 tip.stormPriceKind,tip.stormPriceCount,tip.stormPriceTotal=kind,count,total
 if active()then schedule()end
end

update=function()
 driver:SetScript('OnUpdate',nil)
 if not active() then hide();return end
 local tip=GameTooltip
 local link=currentItem(tip)
 if not link then tip=ItemRefTooltip;link=currentItem(tip) end
 if not link then hide();return end
 local owner=tip:GetOwner()
 local count,kind,total=stackContext(tip,owner,link)
 count=type(count)=='number'and count>=1 and count%1==0 and count or 1
 total=type(total)=='number'and total>0 and total or nil
 local showDE=C.Get('interface',setting,false)
 if tip==shownTip and owner==shownOwner and link==shownLink and count==shownCount and showDE==shownDE
  and kind==shownKind and total==shownTotal and panel:IsShown() then return end
 local auction=E.AuctionHouse
 local unit=auction and auction.LastPrice and auction.LastPrice(link)
 unit=type(unit)=='number'and unit>0 and unit<math.huge and unit or nil
 local result=showDE and lookup(link,true)
 local full,vendor
 if result then full,vendor=result.item.stackSize,result.item.vendor
 elseif GetItemInfo then
  local _,_,_,_,_,_,_,size,_,_,sell=GetItemInfo(link)
  full,vendor=size,sell
 end
 vendor=type(vendor)=='number'and vendor>0 and vendor or nil
 full=type(full)=='number'and full>=1 and full or nil
 if result and result.isGear then result=value(result) or result else result=nil end
 -- A single vendor amount on its own already has a native Sell Price row.
 if not unit and not total and not result and (not vendor or count==1 and (full or 1)==1)then
  hide();if not full then waitForItem(itemID(link))end;return
 end
 waitForItem(not full and itemID(link)or nil)
 if not panel then
  panel=CreateFrame('GameTooltip','StormUIDisenchantTooltip',UIParent,'GameTooltipTemplate')
  panel:SetClampedToScreen(true)
  panel:EnableMouse(false)
 end
 -- A bag button can hide and rebuild its tooltip during the same refresh.
 -- Anchor to the native tip, but do not inherit its temporary hide.
 panel:SetOwner(UIParent,'ANCHOR_NONE')
 panel:ClearLines()
 if unit or vendor or total then priceRows(panel,unit,vendor,full,count,kind,total)end
 if result then render(panel,result) end
 panel:ClearAllPoints()
 local below=(tip:GetBottom() or 0)*tip:GetEffectiveScale()
 panel:SetPoint('TOPLEFT',tip,'BOTTOMLEFT',0,-4)
 panel:Show()
 if below<(panel:GetHeight()+4)*panel:GetEffectiveScale() then
  panel:ClearAllPoints()
  panel:SetPoint('BOTTOMLEFT',tip,'TOPLEFT',0,4)
 end
 shownTip,shownOwner,shownLink,shownCount,shownDE=tip,owner,link,count,showDE
 shownKind,shownTotal=kind,total
 local prices=E.MarketPrices
 if not subscribed and prices and prices.Subscribe and prices.Unsubscribe then
  subscribed=prices
  prices.Subscribe(driver,function() shownLink=nil;schedule() end)
 end
end

local function install(tip)
 if not tip or not tip.HookScript then return end
 tip:HookScript('OnTooltipSetItem',function() if active() then schedule() end end)
 local function onReset()
  tip.stormPriceOwner,tip.stormPriceLink,tip.stormPriceKind,tip.stormPriceCount,tip.stormPriceTotal=nil,nil,nil,nil,nil
  -- Resolve the final owner and item once after native callbacks finish.
  if shownTip==tip or active() then schedule() end
 end
 tip:HookScript('OnTooltipCleared',onReset)
 tip:HookScript('OnHide',onReset)
end
install(GameTooltip)
install(ItemRefTooltip)
-- These native tooltips carry a quantity but have no bag or auction slot.
-- Remember the source even when Alt is pressed after entering the item.
if hooksecurefunc then
 local function source(method,info,kind)
  if not GameTooltip[method]or not info then return end
  hooksecurefunc(GameTooltip,method,function(tip,a,b)
   local _,link=tip:GetItem()
   if not link then return end
   local count,scope=info(a,b)
   D.PriceContext(tip,link,scope or kind,count)
  end)
 end
 source('SetTradeSkillItem',function(index,reagent)
  if reagent and reagent>0 and GetTradeSkillReagentInfo then
   return (select(3,GetTradeSkillReagentInfo(index,reagent))),'Need'
  elseif GetTradeSkillNumMade then
   local lo,hi=GetTradeSkillNumMade(index)
   if not hi or lo==hi then return lo,'Makes' end
  end
 end)
 source('SetLootItem',GetLootSlotInfo and function(i)return (select(3,GetLootSlotInfo(i)))end,'Loot')
 source('SetInboxItem',GetInboxItem and function(i,slot)return (select(3,GetInboxItem(i,slot or 1)))end,'Mail')
 source('SetBuybackItem',GetBuybackItemInfo and function(i)return (select(4,GetBuybackItemInfo(i)))end,'Stack')
 source('SetQuestItem',GetQuestItemInfo and function(kind,i)return (select(3,GetQuestItemInfo(kind,i)))end,'Quest')
 source('SetQuestLogItem',function(kind,i)
  local info=kind=='reward'and GetQuestLogRewardInfo or kind=='choice'and GetQuestLogChoiceInfo
  if info then return (select(3,info(i)))end
 end,'Reward')
end
driver:RegisterEvent('MODIFIER_STATE_CHANGED')
driver:SetScript('OnEvent',function(_,event,key)
 if event=='GET_ITEM_INFO_RECEIVED'then
  if key==pendingItem then waitForItem(nil);shownLink=nil;schedule()end
 elseif key=='LALT' or key=='RALT' then
  if active() then schedule() else hide() end
 end
end)
if I and I.RegisterSurfaceApply then I.RegisterSurfaceApply('tooltips',schedule) end
end
