local E=EpochModsStormscion
local A,P=E.AuctionHouse,E.MarketPrices
if not A then return end

local floor,min,max=math.floor,math.min,math.max
local ROW_HEIGHT=23
local RESTAGE_WINDOW=5
local LIST_TOP,LIST_BOTTOM,LIST_PADDING=62,4,3
local function itemKey(link)return link and (link:match('|H(item:[^|]+)|h')or link)end
local function coin(value)
 return GetCoinTextureString and GetCoinTextureString(value,12)or tostring(value)
end
local function editNumber(box)
 return max(0,floor(tonumber(box:GetText())or 0))
end
local function suggestedPrice(market,vendor,quantity,undercut)
 local buyout
 if market then buyout=max(1,floor((market-undercut)*quantity+.00001))
 elseif vendor>0 then buyout=math.ceil(vendor*quantity*1.25)
 else return end
 local bid=max(1,floor(buyout*.95))
 if not market then bid=max(bid,vendor*quantity)end
 return buyout,bid
end

function A.BuildSell(parent,buyPanel)
 local U=E.ResourceConfigUI
 local panel=CreateFrame('Frame',nil,parent)
 panel:Hide();panel:SetAllPoints(buyPanel);panel:EnableMouse(true)
 panel:SetFrameLevel(buyPanel:GetFrameLevel())
 local offerInset=A.Inset(panel)
 offerInset:SetPoint('TOPLEFT',panel,'TOPLEFT',273,-8)
 offerInset:SetPoint('BOTTOMRIGHT',panel,'BOTTOMRIGHT',-9,LIST_BOTTOM)
 local form=CreateFrame('Frame',nil,offerInset)
 form:SetAllPoints(offerInset);form:Hide()
 local function button(text,w,x,y,fn)
  local control=U.Button(form,text,w,fn);control:SetPoint('TOPLEFT',form,'TOPLEFT',x,y)
  return control
 end
 local bagInset=A.Inset(panel)
 bagInset:SetPoint('TOPLEFT',panel,'TOPLEFT',9,-8);bagInset:SetPoint('BOTTOMRIGHT',panel,'BOTTOMLEFT',262,LIST_BOTTOM)
 local search=E.UISearch.NativeInput(panel,225,60);search:SetPoint('TOPLEFT',25,-34)
 local heading=U.Text(panel,'Items in your bags',20,-15,11,230);heading:SetTextColor(.98,.84,.55)
 local prompt=U.Text(panel,'Select an item from your bags to sell.',287,-21,12,340)
 local portrait=form:CreateTexture(nil,'ARTWORK');portrait:SetSize(34,34);portrait:SetPoint('TOPLEFT',14,-12)
 portrait:SetTexCoord(.075,.925,.075,.925)
 local rim=form:CreateTexture(nil,'OVERLAY');rim:SetAllPoints(portrait)
 rim:SetTexture([[Interface\Buttons\UI-Quickslot2]]);rim:SetTexCoord(12/64,51/64,12/64,51/64)
 local item=U.Text(form,'',60,-13,14,420)
 local amount=U.Text(form,'',60,-36,10,410);amount:SetTextColor(.76,.75,.69)
 local marketCard=A.Inset(form);marketCard:SetHeight(73)
 marketCard:SetPoint('TOPLEFT',form,'TOPLEFT',12,-58)
 marketCard:SetPoint('TOPRIGHT',form,'TOPRIGHT',-12,-58)
 local marketHeading=U.Text(marketCard,'Auction house',12,-9,11,101);marketHeading:SetTextColor(.98,.84,.55)
 local marketStatus=U.Text(marketCard,'',113,-10,10,156);marketStatus:SetTextColor(.75,.73,.65)
 U.Text(marketCard,'Currently listed',12,-29,10,155):SetTextColor(.75,.73,.65)
 local marketLabel=U.Text(marketCard,'Competing buyout',245,-29,10,194)
 marketLabel:SetTextColor(.75,.73,.65)
 local marketCount=U.Text(marketCard,'',12,-44,12,168)
 local marketPrice=U.Text(marketCard,'',245,-43,11,196)
 local marketStack=U.Text(marketCard,'',245,-57,10,196)
 local marketRefresh=U.Button(marketCard,'Refresh',65)
 marketRefresh:SetPoint('TOPRIGHT',marketCard,'TOPRIGHT',-7,-4)
 U.Divider(form,'TOP',-140,12,.6)
 U.Divider(form,'TOP',-277,12,.6)
 local offer=U.Text(form,'',14,-286,11,460)
 local priceHint=U.Text(form,'',14,-303,10,340)
 local deposit=U.Text(form,'',0,0,11,220)
 deposit:ClearAllPoints();deposit:SetPoint('BOTTOMLEFT',form,'BOTTOMLEFT',14,17)
 local proceeds=U.Text(form,'',14,-321,10,450)
 proceeds:SetTextColor(.83,.82,.76)
 local status=U.Text(offerInset,'',0,0,10,351)
 status:ClearAllPoints();status:SetPoint('BOTTOMLEFT',offerInset,'BOTTOMLEFT',14,4)

 local function numberField()
  local box=E.UISearch.NativeInput(form,68,4)
  box:SetNumeric(true)
  return box
 end
 local function input(label,x,y)
  U.Text(form,label,x,y,11,150)
  local box=numberField();box:SetPoint('TOPLEFT',x,y-17)
  return box
 end
 local size=input('Items per stack',14,-150)
 local stacks=input('Stacks',150,-150)
 U.Text(form,'Undercut per item',310,-257,10,110)
 local undercut=numberField();undercut:SetWidth(43);undercut:SetPoint('TOPLEFT',419,-251)
 local copper=form:CreateTexture(nil,'ARTWORK')
 copper:SetTexture([[Interface\MoneyFrame\UI-CopperIcon]])
 copper:SetSize(12,12);copper:SetPoint('LEFT',undercut,'RIGHT',7,0)
 undercut:SetText(tostring(A.Undercut()))
 U.Tip(undercut,'Copper to subtract per item. With three or more sellers, the estimate uses the second-lowest offer. Matching stacks take priority when they have enough sellers. Zero matches the estimate.')
 local function money(label,name,y)
  U.Text(form,label,14,y,11,215)
  local frame=CreateFrame('Frame',name,form,'MoneyInputFrameTemplate')
  frame:SetPoint('TOPLEFT',form,'TOPLEFT',258,y+7)
  return frame
 end
 local buyout=money('Buyout per stack','StormUIMarketSellBuyout',-204)
 local bid=money('Starting bid per stack','StormUIMarketSellBid',-229)
 U.Text(form,'Duration',14,-257,11,71)
 local durations={}
 local duration=2
 local rows,catalog,filtered={},{},{}
 local stage,lastPrice,cachedQuote,market,looking,posting,restage,scanning,busy
 local itemHover=CreateFrame('Frame',nil,form)
 itemHover:SetPoint('TOPLEFT',portrait,'TOPLEFT',-2,2)
 itemHover:SetPoint('BOTTOMRIGHT',form,'TOPRIGHT',-12,-53)
 itemHover:EnableMouse(true)
 local function showSelectedItem(self)
  if not stage or not stage.link then return end
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetHyperlink(stage.link)
  local D,n=E.Disenchant,editNumber(size)
  if D and D.PriceContext and n>0 and n<=stage.maxStack then
   D.PriceContext(GameTooltip,stage.link,'Posting',n,MoneyInputFrame_GetCopper(buyout))
  end
  GameTooltip:Show()
  local rack=E.GearRack
  if rack and rack.WatchItemTooltip then rack.WatchItemTooltip(self,showSelectedItem)end
 end
 itemHover:SetScript('OnEnter',showSelectedItem)
 itemHover:SetScript('OnLeave',GameTooltip_Hide)
 itemHover:SetScript('OnHide',function(self)if GameTooltip and GameTooltip:IsOwned(self)then GameTooltip:Hide()end end)
 local function preferences()
  local settings=E.Settings('auctions')
  settings.postingPreferences=settings.postingPreferences or {}
  return settings.postingPreferences
 end
 local manualPrice
 local offset=0
 local watcher=CreateFrame('Frame')
 local tooltip
 local function bound(bag,slot)
  if GetContainerItemQuestInfo then
   local quest,questID=GetContainerItemQuestInfo(bag,slot)
   if quest==true or quest==1 or (tonumber(questID)or 0)>0 then return true end
  end
  if not tooltip then tooltip=CreateFrame('GameTooltip','StormUIMarketBagScanner',UIParent,'GameTooltipTemplate')end
  tooltip:SetOwner(UIParent,'ANCHOR_NONE');tooltip:ClearLines();tooltip:SetBagItem(bag,slot)
  for i=2,tooltip:NumLines()do
   local line=_G['StormUIMarketBagScannerTextLeft'..i]
   local value=line and line:GetText()
   if value and (value==ITEM_SOULBOUND or value==ITEM_ACCOUNTBOUND or value==ITEM_BIND_TO_BNETACCOUNT or value==ITEM_CONJURED)then
    tooltip:Hide();return true
   end
  end
  tooltip:Hide()
  return false
 end
 -- Posting needs an exact quantity, including the locked stack in the sell
 -- slot. Don't rescan tooltips or replace the visible catalogue to count it.
 local function countStock(wanted)
  local stock=0
  for bag=0,NUM_BAG_SLOTS or 4 do
   for slot=1,GetContainerNumSlots(bag)do
    if itemKey(GetContainerItemLink(bag,slot))==wanted then
     local _,count=GetContainerItemInfo(bag,slot)
     stock=stock+(count or 0)
    end
   end
  end
  return stock
 end
 local function rebuild(wanted)
  local grouped={}
  local stock=0
  catalog={}
  for bag=0,NUM_BAG_SLOTS or 4 do
   for slot=1,GetContainerNumSlots(bag)do
    local link=GetContainerItemLink(bag,slot)
    local texture,count,locked=GetContainerItemInfo(bag,slot)
    local key=itemKey(link)
    if wanted and key==wanted then stock=stock+(count or 0)end
    if key and count and count>0 and not locked then
     local name,_,quality,_,_,category,_,stackSize,_,_,vendor=GetItemInfo(link)
     if name and not bound(bag,slot)then
      local lot=grouped[key]
      if not lot then
       lot={key=key,link=link,name=name,category=category or 'Other',texture=texture,
        quality=quality,maxStack=max(1,stackSize or 1),vendor=vendor or 0,bag=bag,slot=slot,count=0}
       grouped[key]=lot;catalog[#catalog+1]=lot
      end
      lot.count=lot.count+count
     end
    end
   end
  end
  table.sort(catalog,function(a,b)
   if a.category~=b.category then return a.category<b.category end
   if a.name~=b.name then return a.name<b.name end
   return a.key<b.key
  end)
  return stock
 end
 local function showRows()
  local selection=stage or restage and restage.order.stage
  local maxRows=min(#rows,max(0,floor((panel:GetHeight()-LIST_TOP-LIST_BOTTOM-LIST_PADDING)/ROW_HEIGHT)))
  offset=max(0,min(offset,#filtered-maxRows))
  for i,row in ipairs(rows)do
   local entry=i<=maxRows and filtered[offset+i]
   local lot=entry and entry.lot
   local old=row.lot
   row.lot=lot
   if lot~=old then A.RefreshRowTooltip(row,lot)end
   if entry then
    row.label:SetText(lot and lot.name or entry.category)
    local palette=lot and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[lot.quality]
    if palette then row.label:SetTextColor(palette.r,palette.g,palette.b)else row.label:SetTextColor(1,.82,.35)end
    row.count:SetText(lot and tostring(lot.count)or '')
    row.icon:SetTexture(lot and lot.texture or nil)
    if lot and selection and lot.key==selection.key then row.selected:Show()else row.selected:Hide()end
    row:Show()
   else row:Hide()end
  end
 end
 local function filter(reset)
  local query=(search:GetText()or ''):lower()
  local group
  filtered={}
  for _,lot in ipairs(catalog)do
   if query==''or lot.name:lower():find(query,1,true)or lot.category:lower():find(query,1,true)then
    if lot.category~=group then group=lot.category;filtered[#filtered+1]={category=group}end
    filtered[#filtered+1]={lot=lot}
   end
  end
  if reset then offset=0 end
  showRows()
 end

 local function sellSlot()
  local name,texture,count,quality,_,_,_,_,total=GetAuctionSellItemInfo()
  local key=GetAuctionSellItemLink and itemKey(GetAuctionSellItemLink())
  return name,texture,count,quality,max(count or 0,total or 0),key
 end
 local post,selectLot
 local function competition(quantity)
  local overall=market and market.lowest
  local sameSize=market and market.bySize[quantity]
  if sameSize and (sameSize.corroborated or not overall or not overall.corroborated)then return sameSize,true end
  return overall,false
 end
 local function useCached(listing)
  return lastPrice and (not market or not market.priced)
   and (not listing or not listing.corroborated and cachedQuote and (cachedQuote.sellers or 0)>=3)
 end
 local function validate()
  if not stage or posting or (looking and not manualPrice)or not panel:IsVisible()or (GetCursorInfo and GetCursorInfo())then return end
  local name,texture,_,quality,total,key=sellSlot()
  if name~=stage.name or texture~=stage.texture or quality~=stage.quality or key and key~=stage.key then return end
  local n,q=editNumber(size),editNumber(stacks)
  if n<1 or n>stage.maxStack or q<1 or n*q>total then return end
  local start,price=MoneyInputFrame_GetCopper(bid),MoneyInputFrame_GetCopper(buyout)
  if start<1 or price>0 and price<start then return end
  local fee=CalculateAuctionDeposit(duration,n*q)
  local vendor=stage.vendor*n
  return {stage=stage,size=n,stacks=q,bid=start,buyout=price,duration=duration,fee=max(0,fee or 0),
   vendor=vendor,belowVendor=start<vendor}
 end
 local function details()
  if restage then
   -- Keep the selected item on screen while waiting for the server to
   -- remove the posted units. The previous quote is no longer actionable.
   amount:SetText('Updating remaining stock…');deposit:SetText('')
   marketRefresh:Disable();post:Disable()
   return
  end
  local _,_,_,_,total=sellSlot()
  if not stage then post:Disable();form:Hide();prompt:Show();return end
  prompt:Hide();form:Show()
  item:SetText(stage.name);portrait:SetTexture(stage.texture)
  local color=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[stage.quality]
  if color then item:SetTextColor(color.r,color.g,color.b)else item:SetTextColor(.98,.90,.74)end
  amount:SetText(('%d available · Max stack %d'):format(total,stage.maxStack))
  if GameTooltip and GameTooltip:IsOwned(itemHover)then showSelectedItem(itemHover)end
  local n=editNumber(size)
  local listing,matched=competition(n)
  marketLabel:SetText(listing and (matched and 'Matching stack estimate' or 'Unit price estimate')or 'Competing buyout')
  if looking then marketStatus:SetText('Checking…')
  elseif not market or not market.read then marketStatus:SetText('Lookup unavailable')
  elseif not market.complete or not market.priced then marketStatus:SetText('Partial results')
  else marketStatus:SetText('')end
  if market and market.read then
   local suffix=market.complete and '' or '+'
   marketCount:SetText(('%d%s %s · %d%s %s'):format(market.units,suffix,market.units==1 and suffix==''and 'item'or 'items',
    market.listings,suffix,market.listings==1 and suffix==''and 'auction'or 'auctions'))
   marketPrice:SetText(listing and ('Per item  '..A.UnitPriceText(listing.buyout,listing.count))or market.priced and 'None listed'or '—')
   marketStack:SetText(listing and listing.count>1 and ('Stack of %d  %s'):format(listing.count,coin(listing.buyout))or '')
  else marketCount:SetText('—');marketPrice:SetText('—');marketStack:SetText('')end
  if looking or posting then marketRefresh:Disable()else marketRefresh:Enable()end
  local hint=''
  if not manualPrice then
   if looking then hint='Waiting for the market price. Edit a price to post manually.'
   elseif useCached(listing) then
    local source=cachedQuote and cachedQuote.source or 'Market history'
    local coverage=cachedQuote and cachedQuote.coverage
    hint='Suggested from '..source..(coverage and (' · '..coverage) or '')..'.'
   elseif listing and market and not market.priced then hint='Suggested from partial listings.'
   elseif listing then hint=''
   elseif not lastPrice and stage.vendor>0 then hint='Suggested from vendor value + 25%.'
   elseif not lastPrice then hint='Enter a bid and optional buyout.'end
  end
  local buyoutTotal=MoneyInputFrame_GetCopper(buyout)
  if n>1 and buyoutTotal>0 then
   offer:SetText(('Buyout  %d × %s = %s per stack'):format(n,A.UnitPriceText(buyoutTotal,n),coin(buyoutTotal)))
  elseif n==1 and buyoutTotal>0 then offer:SetText('Buyout  '..coin(buyoutTotal)..' per item')
  else offer:SetText('')end
  local order=validate()
  local cut,feeLabel=.05,'Estimated AH fee'
  if P then cut,feeLabel=P.Cut() end
  proceeds:SetText(n>0 and buyoutTotal>0 and
   ('After %.0f%% fee  %s per stack  ·  %s'):format(cut*100,coin(floor(buyoutTotal*(1-cut))),feeLabel) or '')
  if order and order.belowVendor then
   priceHint:SetTextColor(1,.48,.28)
   priceHint:SetText('Starting bid is below vendor value  '..coin(order.vendor))
  else
   priceHint:SetTextColor(.75,.73,.65);priceHint:SetText(hint)
  end
  deposit:SetText(order and ('Deposit  '..coin(order.fee))or '')
  if order and order.fee<=GetMoney()then post:Enable()else post:Disable()end
 end
 local function applyPrice()
  if not stage or manualPrice then details();return end
  local n=max(1,editNumber(size))
  local listing=competition(n)
  local marketUnit=useCached(listing) and lastPrice or listing and listing.buyout/listing.count
  local price,start=suggestedPrice(marketUnit,stage.vendor,n,A.Undercut())
  MoneyInputFrame_SetCopper(buyout,price or 0);MoneyInputFrame_SetCopper(bid,start or 0)
  details()
 end
 local function refreshQuote()
  local selected=stage
  if not selected or posting then return end
  market=nil
  looking=A.RequestSellQuote(selected.name,selected.link,function(result)
   if selected~=stage or posting then return end
   market,looking=result,nil
   if result.priced and not result.lowest then lastPrice=nil;cachedQuote=nil end
   applyPrice()
  end)
  details()
 end
 marketRefresh:SetScript('OnClick',refreshQuote)
 local function clearStage()
  stage,lastPrice,cachedQuote,market,looking,manualPrice=nil,nil,nil,nil,nil,nil
  A.CancelSellQuote()
 end
 local function stageItem(lot,name,texture,quality,total,previous)
  stage={name=name,texture=texture,quality=quality,key=lot.key,link=lot.link,maxStack=lot.maxStack,vendor=lot.vendor}
  cachedQuote=A.GetSellPriceRecord(lot.link)
  lastPrice=cachedQuote and cachedQuote.unitPrice
  local key=P and P.Key(lot.link) or lot.key
  local saved=previous and previous.order or preferences()[key]
  duration=saved and saved.duration or 2
  if duration<1 or duration>#durations then duration=2 end
  for index,control in ipairs(durations)do if index==duration then control:Disable()else control:Enable()end end
  local n=max(1,min(saved and saved.size or lot.maxStack,lot.maxStack,total))
  local q=max(1,floor(total/n))
  if previous then q=min(q,saved.stacks)end
  size:SetText(tostring(n));stacks:SetText(tostring(q))
  if previous and previous.manual then
   manualPrice=true
   MoneyInputFrame_SetCopper(bid,max(1,floor(saved.bid*n/saved.size+.5)))
   MoneyInputFrame_SetCopper(buyout,saved.buyout>0 and max(1,floor(saved.buyout*n/saved.size+.5))or 0)
  end
  applyPrice();refreshQuote()
 end
 function panel.StageItem(link,quantity)
  if not panel:IsVisible() or posting then return end
  local key=P and P.Key(link) or itemKey(link)
  for _,lot in ipairs(catalog) do
   if (P and P.Key(lot.link) or lot.key)==key then
    selectLot(lot)
    if stage and quantity and quantity>0 and quantity<=stage.maxStack and quantity<=lot.count then
     size:SetText(tostring(quantity));stacks:SetText('1')
    end
    return stage~=nil
   end
  end
  status:SetText('There is no matching item in your bags. Retrieve returned auctions from your mailbox.')
 end
 local function syncSellSlot()
  local name,texture,count,quality,total,key=sellSlot()
  if stage and name==stage.name and texture==stage.texture and quality==stage.quality and (not key or key==stage.key)then
   details();return
  end
  clearStage()
  local link=name and GetAuctionSellItemLink and GetAuctionSellItemLink()
  if count and key and link then
   local cached,_,_,_,_,_,_,maxStack,_,_,vendor=GetItemInfo(link)
   if cached then
    busy=true
    stageItem({key=key,link=link,maxStack=max(1,maxStack or 1),vendor=vendor or 0},name,texture,quality,total)
    busy=nil
    return
   end
  end
  details()
 end
 local function stageBagLot(lot,previous)
  if GetAuctionSellItemInfo()or GetCursorInfo()or itemKey(GetContainerItemLink(lot.bag,lot.slot))~=lot.key then return end
  PickupContainerItem(lot.bag,lot.slot)
  if GetCursorInfo()=='item'then ClickAuctionSellItemButton(AuctionsItemButton,'LeftButton')end
  if GetCursorInfo()then ClearCursor()end
  local name,texture,count,quality,total,key=sellSlot()
  if count and count>0 and name==lot.name and texture==lot.texture and (not key or key==lot.key)then
   stageItem(lot,name,texture,quality,previous and min(lot.count,total)or total,previous)
  end
 end
 selectLot=function(lot)
  if not lot or posting or GetCursorInfo()then return end
  if itemKey(GetContainerItemLink(lot.bag,lot.slot))~=lot.key then
   status:SetText('Your bags changed. Select the item again.');rebuild();filter();return
  end
  restage=nil
  busy=true
  clearStage()
  if GetAuctionSellItemInfo()then
   ClickAuctionSellItemButton(AuctionsItemButton,'LeftButton')
   if GetCursorInfo()then ClearCursor()end
  end
  stageBagLot(lot)
  busy=nil
  status:SetText(stage and '' or 'The auction house could not accept that item.')
  details();showRows()
 end
 for i=1,14 do
  local row=CreateFrame('Button',nil,panel);row:SetPoint('TOPLEFT',16,-LIST_TOP-(i-1)*ROW_HEIGHT);row:SetSize(238,ROW_HEIGHT)
  row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]],'ADD')
  row.selected=row:CreateTexture(nil,'BACKGROUND');row.selected:SetAllPoints(row)
  row.selected:SetTexture([[Interface\Buttons\WHITE8X8]])
  row.selected:SetVertexColor(.78,.57,.25,.22);row.selected:Hide()
  row.icon=row:CreateTexture(nil,'ARTWORK');row.icon:SetSize(17,17);row.icon:SetPoint('LEFT',2,0)
  row.label=U.Text(row,'',24,-4,10,184)
  row.count=U.Text(row,'',207,-4,10,30);row.count:SetJustifyH('RIGHT')
  row:SetScript('OnClick',function(self)selectLot(self.lot)end)
  row:SetScript('OnEnter',function(self)
   if self.lot then GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetHyperlink(self.lot.link);GameTooltip:Show()end
  end)
  row:SetScript('OnLeave',GameTooltip_Hide)
  rows[i]=row
 end
 E.UISearch.Attach(search,{native=true,placeholder='Filter bag items',onChange=function()filter(true)end})
 local function scroll(_,delta)
  offset=offset-delta*3;showRows()
 end
 local list=CreateFrame('Frame',nil,panel)
 list:SetPoint('TOPLEFT',panel,'TOPLEFT',16,-LIST_TOP);list:SetPoint('BOTTOMRIGHT',panel,'BOTTOMLEFT',254,LIST_BOTTOM+LIST_PADDING)
 list:EnableMouseWheel(true);list:SetScript('OnMouseWheel',scroll)
 for _,row in ipairs(rows)do row:EnableMouseWheel(true);row:SetScript('OnMouseWheel',scroll)end

 local fullStacks=button('All full stacks',110,0,0,function()
  if not stage or posting then return end
  local _,_,_,_,total=sellSlot()
  local n=min(stage.maxStack,total)
  if n>0 then size:SetText(tostring(n));stacks:SetText(tostring(floor(total/n)))end
  details()
 end)
 fullStacks:ClearAllPoints();fullStacks:SetPoint('TOPRIGHT',form,'TOPRIGHT',-14,-167)
 for i,label in ipairs({'12h','24h','48h'})do
  durations[i]=button(label,43,87+(i-1)*49,-251,function()
   duration=i
   for index,control in ipairs(durations)do if index==duration then control:Disable()else control:Enable()end end
   details()
  end)
 end
 durations[duration]:Disable()
 local function remember(order)
  local book=preferences()
  local key=P and P.Key(order.stage.link) or order.stage.key
  book[key]={size=order.size,duration=order.duration,time=time()}
  local keys={}
  for id in pairs(book) do keys[#keys+1]=id end
  if #keys>256 then
   table.sort(keys,function(a,b) return (book[a].time or 0)>(book[b].time or 0) end)
   for i=257,#keys do book[keys[i]]=nil end
  end
 end
 local function finish(message,succeeded)
  if posting and posting.completed>0 then remember(posting.order) end
  restage=succeeded and not posting.hidden and panel:IsVisible() and posting or nil
  posting,panel.posting=nil,nil
  clearStage()
  scanning=nil
  if panel:IsVisible()then
   status:SetText(message)
   if restage then
    restage.deadline=GetTime()+RESTAGE_WINDOW
    scanning=true
    details()
   else rebuild();filter();details()end
  else watcher:UnregisterAllEvents()end
  if not restage then watcher:SetScript('OnUpdate',nil)end
 end
 local function tryRestage(stock)
  local previous=restage
  local sold=previous.order.stage
  local name,texture,_,quality,total,key=sellSlot()
  if name then
   if name~=sold.name or texture~=sold.texture or quality~=sold.quality or key and key~=sold.key then
    restage=nil;syncSellSlot()
   elseif key==sold.key and total>0 and total<=previous.slotRemaining and not GetCursorInfo()then
    restage=nil
    busy=true
    stageItem(sold,name,texture,quality,total,previous)
    busy=nil
   end
   return
  end
  -- The sell slot may clear before the bags lose the posted units.
  if stock>previous.bagRemaining or GetCursorInfo()then return end
  for _,lot in ipairs(catalog)do
   if lot.key==sold.key then
    busy=true
    stageBagLot(lot,previous)
    busy=nil
    if stage then restage=nil end
    return
   end
  end
  if stock==0 and previous.bagRemaining==0 then restage=nil end
 end
 local function update()
  if posting then
   if GetTime()>posting.deadline then finish('Posting status unknown. Check the Auctions tab before trying again.')end
   return
  end
  if restage and GetTime()>restage.deadline then restage=nil;scanning=true end
  if scanning then
   scanning=nil
   local stock=rebuild(restage and restage.order.stage.key)
   if restage then tryRestage(stock)end
   filter();details()
  end
  if not restage then watcher:SetScript('OnUpdate',nil)end
 end
 local function submit(self,order)
  local current=validate()
  if not current or not order or order.stage~=current.stage or order.size~=current.size or order.stacks~=current.stacks
   or order.bid~=current.bid or order.buyout~=current.buyout or order.duration~=current.duration
   or order.fee~=current.fee or current.fee>GetMoney()then
   status:SetText('The auction details changed. Review them and try again.')
   return
  end
  local units=order.size*order.stacks
  local _,_,_,_,total=sellSlot()
  local stock=countStock(order.stage.key)
  if stock<units then stock=total end
  panel.posting=true
  A.CancelSellQuote();looking=nil
  posting={deadline=GetTime()+30,stacks=order.stacks,completed=0,order=order,manual=manualPrice,
   bagRemaining=stock-units,slotRemaining=total-units}
  watcher:SetScript('OnUpdate',update)
  status:SetText(('Posting %d stacks…'):format(order.stacks));details()
  StartAuction(order.bid,order.buyout,order.duration,order.size,order.stacks)
 end
 post=button('Post auctions',135,0,0,function()
  local order=validate()
  if order and order.fee<=GetMoney()then
   local prices={{'Bid per stack',coin(order.bid)},{'Buyout per stack',order.buyout>0 and coin(order.buyout)or 'None'},
    {'Deposit',coin(order.fee)}}
   local warning=order.belowVendor and 'Below vendor value per stack  '..coin(order.vendor)
   A.ConfirmOrder(post,('Post %d × %d %s?'):format(order.stacks,order.size,stage.name),order,submit,prices,warning)
  end
 end)
 post:ClearAllPoints();post:SetPoint('BOTTOMRIGHT',form,'BOTTOMRIGHT',-14,12)
 size:SetScript('OnTextChanged',function()if not busy then applyPrice()end end)
 stacks:SetScript('OnTextChanged',function()if not busy then details()end end)
 undercut:SetScript('OnTextChanged',function(self)
  A.Undercut(self:GetText())
  if not manualPrice then applyPrice()end
 end)
 for _,frame in ipairs({buyout,bid})do
  for _,part in ipairs({'Gold','Silver','Copper'})do
   local field=_G[frame:GetName()..part]
   if field then field:HookScript('OnTextChanged',function(_,userInput)
    if userInput then manualPrice=true;details()end
   end)end
  end
 end
 local events={'BAG_UPDATE','ITEM_LOCK_CHANGED','CURSOR_UPDATE','NEW_AUCTION_UPDATE','AUCTION_OWNED_LIST_UPDATE','AUCTION_MULTISELL_START',
  'AUCTION_MULTISELL_UPDATE','AUCTION_MULTISELL_FAILURE','AUCTION_HOUSE_CLOSED'}
 watcher:SetScript('OnEvent',function(_,event,created,total)
  if event=='AUCTION_HOUSE_CLOSED'then
   finish('');watcher:UnregisterAllEvents()
  elseif posting then
   if event=='AUCTION_MULTISELL_UPDATE'and type(created)=='number'then
    posting.deadline=GetTime()+30;posting.completed=created
    if created>=posting.stacks then finish(('Posted %d stacks.'):format(created),true)
    else status:SetText(('Posting %d of %d stacks…'):format(created,total or posting.stacks))end
   elseif event=='AUCTION_MULTISELL_FAILURE'then
    finish(('Posting stopped after %d of %d stacks. Check the Auctions tab.'):format(posting.completed,posting.stacks))
   elseif event=='AUCTION_MULTISELL_START'then posting.deadline=GetTime()+30
   elseif posting.stacks==1 then
    if event=='AUCTION_OWNED_LIST_UPDATE'then posting.ownedUpdated=true end
    if posting.ownedUpdated and (event=='AUCTION_OWNED_LIST_UPDATE'or event=='NEW_AUCTION_UPDATE'or event=='BAG_UPDATE')then
     local name,_,_,_,available,key=sellSlot()
     if not name or key==posting.order.stage.key and available<=posting.slotRemaining then
      posting.completed=1;finish('Posted 1 stack.',true)
     end
    end
   end
  elseif panel:IsVisible()and not busy then
   if restage and (event=='NEW_AUCTION_UPDATE'or event=='BAG_UPDATE'or event=='ITEM_LOCK_CHANGED'or event=='CURSOR_UPDATE')then
    scanning=true
   elseif event=='NEW_AUCTION_UPDATE'then
    syncSellSlot();showRows()
   elseif event=='BAG_UPDATE'and not scanning then
    scanning=true
    watcher:SetScript('OnUpdate',update)
   end
  end
 end)
 panel:SetScript('OnShow',function()
  for _,event in ipairs(events)do watcher:RegisterEvent(event)end
  if not posting then rebuild();syncSellSlot();filter()end
 end)
 panel:SetScript('OnHide',function()
  A.DismissOrder()
  if posting then posting.hidden=true
  else
   restage,scanning=nil,nil;watcher:SetScript('OnUpdate',nil);watcher:UnregisterAllEvents()
   clearStage()
  end
 end)
 return panel
end
