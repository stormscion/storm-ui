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
  local entry,D=row.entry,E.Disenchant
  if D and D.PriceContext then
   if entry.need then D.PriceContext(GameTooltip,entry.link,'Need',entry.need)
   elseif entry.index and entry.price then D.PriceContext(GameTooltip,entry.link,'Listed',entry.count,entry.price)
   elseif entry.count then D.PriceContext(GameTooltip,entry.link,'Stack',entry.count)end
  end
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
   local old=row.entry
   row.entry=entry or nil
   if row.entry~=old and A.RefreshRowTooltip then A.RefreshRowTooltip(row,row.entry)end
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

local function edit(panel,placeholder,width,x,y,onChange,numeric,limit)
 local box=E.UISearch.NativeInput(panel.card,width-5,limit or (numeric and 10 or 64))
 box:SetPoint('TOPLEFT',x+5,y-2)
 box:SetTextInsets(5,18,0,0)
 if numeric then box:SetNumeric(true) end
 E.UISearch.Attach(box,{native=not numeric,placeholder=placeholder,placeholderX=5,onChange=onChange})
 return box
end

local function bagCount(entry)
 if P.BagCount then return P.BagCount(entry) end
 if GetItemCount then return GetItemCount(entry.id or entry.name,false) end
 return 0
end

function A.ItemsOwned(entry)
 local bags=bagCount(entry)
 local mail=J and J.MailCount and J.MailCount(entry)or 0
 return (bags or 0)+mail,bags or 0,mail
end
function A.RememberPurchase(lot)
 if J and J.RememberPurchase then J.RememberPurchase(lot)end
end

local function targetCount(value)
 value=tonumber(value)
 if value and value>0 and value<math.huge then return math.min(999999,math.ceil(value)) end
end

local function trim(value)
 return value:match('^%s*(.-)%s*$')
end

local function prepare(items,targets,recipe)
 local result,seen={},{}
 for _,item in ipairs(items or {}) do
  local searchKey=type(item)=='string'and 'search:'..item:lower()
  local material=recipe and searchKey and recipe[searchKey]
  local key,id,suffix=P.Key(material and (material.link or material.id)or item)
  local name,link=type(item)=='table' and item.name,type(item)=='table' and item.link
  if type(item)=='string' then
   if id and item:find('item:',1,true) then link=item elseif material or not id then name=trim(item) end
   if material then link=material.link end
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
   local targetKey=searchKey or key
   local entry=seen[key]
   if not entry then
    entry={id=id,link=link,name=name or (id and ('Item '..id)) or key,key=key,suffix=suffix,targetKey=targetKey,
     savedValues={},targetKeys={},quantity=material and material.quantity}
    seen[key]=entry
    result[#result+1]=entry
   end
   entry.savedValues[item]=true
   entry.targetKeys[targetKey]=true
   local quantity=type(item)=='table' and targetCount(item.quantity or item.count)
   local target=type(item)=='table' and targetCount(item.targetStock) or targets and targetCount(targets[targetKey])
   if target then entry.targetStock=max(entry.targetStock or 0,target) end
   if quantity then
    entry.quantity=(entry.quantity or 0)+quantity
    if not target then
     entry.targetStock=(entry.targetStock or A.ItemsOwned(entry))+quantity
    end
   end
  end
 end
 return result
end

local function shoppingPanel(parent,anchor)
 local panel,heading,selected,filter,target,minQty,maxPrice,browseButton,textSearch,refresh,applyTarget,remove,fetching
 local items,label={},'Shopping'
 local function priceStatus(entry)
  local quote=entry.quote
  local status=entry.check and entry.check.status or quote and quote.status
  if fetching and fetching.entries[entry.key] then
   return status=='pending' and 'Checking…' or 'In refresh'
  end
  if status=='empty' then return entry.id and 'None at last check' or 'No exact match' end
  if status=='no_buyout' then return 'No buyouts' end
  if status=='partial' then return 'Partial' end
  if status=='cancelled' then return 'Not checked' end
  if status=='pending' then return 'Checking…' end
  if quote and quote.status=='stale' then return 'Stale' end
  if quote and quote.status=='ambiguous' then return 'Ambiguous name' end
  return quote and (quote.coverage or quote.status) or 'Unpriced'
 end
 local function format(entry)
  local need=entry.targetStock and (entry.need==0 and 'Ready' or entry.need..' needed') or '—'
  local unit=entry.unitPrice
  local price=unit and A.UnitPriceText and A.UnitPriceText(unit,1) or money(unit)
  return entry.name,need,tostring(entry.bags),entry.mail>0 and tostring(entry.mail)or '—',
   price,money(entry.cost),priceStatus(entry)
 end
 local function syncTarget()
  target:SetText(selected and selected.targetStock and tostring(selected.targetStock) or '')
 end
 local function draw(reset)
  local needle=trim(filter:GetText()):lower()
  local visible,needed,unpriced,total={},0,0,0
  local selectedVisible
  for _,entry in ipairs(items) do
   if entry.id and entry.name=='Item '..entry.id then
    local name,link=GetItemInfo(entry.link or entry.id)
    if name then entry.name,entry.link=name,entry.link or link end
   end
   entry.stock,entry.bags,entry.mail=A.ItemsOwned(entry)
   entry.need=entry.targetStock and max(0,entry.targetStock-(entry.stock or 0))
   entry.quote=P.Get(entry,RECENT)
   if entry.check and (time()-entry.checkAt>RECENT or entry.quote and (entry.quote.checkedAt or 0)>entry.checkAt) then
    entry.check=nil
   end
   local status=entry.check and entry.check.status
   entry.unitPrice=status~='empty' and status~='no_buyout' and entry.quote and entry.quote.unitPrice or nil
   entry.cost=entry.need and entry.need>0 and entry.unitPrice and entry.need*entry.unitPrice or nil
   if entry.need and entry.need>0 then
    needed=needed+1
    if entry.cost then total=total+entry.cost else unpriced=unpriced+1 end
   end
   if entry.name:lower():find(needle,1,true) or entry.id and tostring(entry.id)==needle then
    visible[#visible+1]=entry
    if selected==entry then selectedVisible=true end
   end
  end
  if not selectedVisible and selected~=visible[1] then selected=visible[1];syncTarget() end
  if selected and selected.need~=0 then browseButton:Enable() else browseButton:Disable() end
  if selected and not selected.id and selected.need~=0 then textSearch:Enable() else textSearch:Disable() end
  if selected then applyTarget:Enable();remove:Enable() else applyTarget:Disable();remove:Disable() end
  local summary=#items==0 and 'Empty' or (#visible<#items and ('%d of %d items'):format(#visible,#items) or ('%d items'):format(#items))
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
 panel=tablePanel(parent,anchor,{{'Item',18,204},{'Remaining',226,79},{'Bags',311,40},{'Mail',356,39},
  {'Unit estimate',400,94},{'Est. cost',501,98},{'Coverage',606,113}},selectEntry,104,11)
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
   panel.Restore()
  end)
 end
 local lists=E.UISearch.NativeDropdown(panel.card,'StormUIMarketLists','Saved lists',133,listNames)
 lists:SetPoint('TOPRIGHT',panel.card,'TOPRIGHT',-14,-8)
 local add=edit(panel,'Item name, ID or link',264,18,-37,nil,nil,255)
 filter=edit(panel,'Filter this list',152,18,-67,function() if filter then draw(true) end end)
 target=edit(panel,'Target qty',110,178,-67,nil,true)
 minQty=edit(panel,'Min stack qty',120,397,-67,nil,true)
 maxPrice=edit(panel,'Max copper / item',142,525,-67,nil,true)
 U.Tip(minQty,'Only show listings with at least this many items per stack.')
 U.Tip(maxPrice,'Filter by maximum copper per item. Leave blank for any price.')
 local function browse()
  if not selected or not A.ShowExact then return end
  if selected.targetStock and A.ItemsOwned(selected)>=selected.targetStock then draw();return end
  local minimum=tonumber(minQty:GetText())
  local ceiling=tonumber(maxPrice:GetText())
  if minimum and minimum<1 or ceiling and ceiling<1 then
   panel.status:SetText('Enter positive stack and price limits, or leave them blank.')
   return
  end
  if not A.ShowExact(selected,minimum,ceiling) then
   panel.status:SetText('Stack search is unavailable. Check that Market is open.')
  end
 end
 browseButton=button(panel,'Find stacks',105,14,9,browse)
 U.Tip(browseButton,'Find buyout listings for the selected item ID or exact name, using the stack and price limits.')
 textSearch=button(panel,'Search by text',115,367,9,function()
  if not selected or selected.id then return end
  if selected.targetStock and A.ItemsOwned(selected)>=selected.targetStock then draw();return end
  if minQty:GetText()~='' or maxPrice:GetText()~='' then
   panel.status:SetText('Clear the stack and price limits to search by text, or click Find stacks for an exact match.')
  elseif not A.Show or not A.Show(selected.name) then
   panel.status:SetText('Text search is unavailable. Check that Market is open.')
  end
 end)
 U.Tip(textSearch,'Use a saved partial name to search Buy. Stack and price limits apply only to Find stacks.')
 local function stopRefresh()
  if not fetching then return end
  fetching=nil
  refresh:SetText('Refresh prices')
  if A.CancelPriceRefresh then A.CancelPriceRefresh() end
  return true
 end
 refresh=button(panel,'Refresh prices',116,129,9,function()
  if fetching then
   if A.CancelPriceRefresh then A.CancelPriceRefresh() end
   return
  end
  if #items==0 then return end
  draw()
  local wanted,batch={},{entries={}}
  for _,entry in ipairs(items) do
   if entry.need~=0 then
    wanted[#wanted+1]=entry
    batch.entries[entry.key]=entry
   end
  end
  if #wanted==0 then panel.status:SetText('All shopping targets are met.');return end
  if not A.QueuePriceRefresh then panel.status:SetText('Price refresh is unavailable.');return end
  fetching=batch
  local accepted,reason=A.QueuePriceRefresh(wanted,label,function(result)
   if fetching~=batch then return end
   fetching=nil
   refresh:SetText('Refresh prices')
   local buyouts,empty,noBuyout,partial=0,0,0,0
   local detail=result.reason
   local nameMiss
   for _,check in ipairs(result.results or {}) do
    local entry=batch.entries[P.Key(check.item)]
    if entry then entry.check,entry.checkAt=check,time() end
    if check.status=='complete' then buyouts=buyouts+1
    elseif check.status=='empty' then empty=empty+1;nameMiss=nameMiss or entry and not entry.id
    elseif check.status=='no_buyout' then noBuyout=noBuyout+1
    elseif check.status=='partial' then partial=partial+1;detail=detail or check.reason end
   end
   local message=('Checked %d of %d items'):format(result.completed,result.total)
   if buyouts>0 then message=message..(' · %d with buyouts'):format(buyouts) end
   if empty>0 then message=message..(' · %d with no exact match'):format(empty) end
   if noBuyout>0 then message=message..(' · %d without buyouts'):format(noBuyout) end
   if partial>0 then message=message..(' · %d partial'):format(partial) end
   detail=detail or nameMiss and 'Try Search by text for partial names.'
   panel.status:SetText(detail and message..'. '..detail or message..'.')
   draw()
  end)
  if not accepted then
   fetching=nil
   panel.status:SetText(reason or 'Price refresh is unavailable. Check that Market is open.')
  elseif fetching==batch then
   for _,entry in ipairs(wanted) do entry.check=nil end
   refresh:SetText('Stop refresh')
   panel.status:SetText(('Refreshing prices for %d item%s by exact name or ID…'):format(#wanted,#wanted==1 and '' or 's'))
   draw()
  end
 end)
 U.Tip(refresh,'Check exact prices for the whole list, including rows hidden by the filter. Items with met targets are skipped.')
 local function targetMap()
  local cfg=E.Settings('auctions')
  cfg.shoppingTargets=cfg.shoppingTargets or {}
  local key=A.listName or ''
  cfg.shoppingTargets[key]=cfg.shoppingTargets[key] or {}
  return cfg.shoppingTargets[key]
 end
 local function addItem()
  local value=trim(add:GetText())
  if value=='' then panel.status:SetText('Enter an item name, ID or link.');return end
  local candidate=prepare({value})[1]
  if not candidate or not candidate.id and value:match('^%d+$') then
   panel.status:SetText('Enter a valid item ID or link.');return
  end
  if not candidate.id and #value>63 then panel.status:SetText('Use up to 63 characters for an item name.');return end
  for _,entry in ipairs(items) do
   if entry.key==candidate.key or entry.targetKeys[candidate.targetKey] then
    filter:SetText('')
    selectEntry(entry)
    panel.status:SetText(entry.name..' is already in '..label..'.')
    return
   end
  end
  table.insert(panel.source,1,value)
  panel.Restore()
  panel.status:SetText('Added '..candidate.name..' to '..label..'.')
 end
 local addButton=U.Button(panel.card,'Add item',92,function() add:ClearFocus();addItem() end)
 addButton:SetPoint('TOPLEFT',panel.card,'TOPLEFT',296,-37)
 add:SetScript('OnEnterPressed',function() add:ClearFocus();addItem() end)
 local function setTarget()
  if not selected then return end
  local count=targetCount(target:GetText())
  selected.targetStock=count
  local targets=targetMap()
  for key in pairs(selected.targetKeys) do targets[key]=count end
  syncTarget();draw()
 end
 applyTarget=U.Button(panel.card,'Set target',92,setTarget)
 applyTarget:SetPoint('TOPLEFT',panel.card,'TOPLEFT',296,-67)
 target:SetScript('OnEnterPressed',setTarget)
 U.Tip(target,'Set a total for bags and mail together. Mail includes confirmed purchases in transit. Clear the field to remove the target.')
 remove=button(panel,'Remove item',102,255,9,function()
  if not selected then return end
  local cfg=E.Settings('auctions')
  local list=panel.source
  for i=#list,1,-1 do if selected.savedValues[list[i]] then table.remove(list,i) end end
  local targets=targetMap()
  local recipe=cfg.recipeLists and cfg.recipeLists[A.listName]
  for key in pairs(selected.targetKeys) do
   targets[key]=nil
   if recipe then recipe[key]=nil end
  end
  panel.Restore()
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
  self:RegisterEvent('MAIL_INBOX_UPDATE')
  P.Subscribe(panel,function() draw() end)
  panel.Restore()
  draw()
 end)
 panel:SetScript('OnHide',function(self)
  if stopRefresh() then panel.status:SetText('Price refresh stopped.') end
  self:UnregisterAllEvents()
  self:SetScript('OnUpdate',nil)
  P.Unsubscribe(panel)
 end)
 function panel.Set(source,title,targets,recipe)
  stopRefresh()
  label,items=title or 'Shopping',prepare(source,targets,recipe)
  selected=items[1]
  add:SetText('');filter:SetText('');minQty:SetText('');maxPrice:SetText('');syncTarget()
  for _,control in ipairs({filter,target,applyTarget,minQty,maxPrice}) do
   if #items>0 then control:Show() else control:Hide() end
  end
  if #items>0 then refresh:Enable() else refresh:Disable() end
  local saved=next(panel.config.lists)
  panel.status:SetText(#items>0 and 'Find stacks uses the selected item. Refresh prices checks the list.'
   or saved and 'Add an item above or choose a list from Saved lists.' or 'Add an item above by name, ID or link.')
  draw(true)
 end
 function panel.Restore()
  local cfg=E.Settings('auctions')
  cfg.lists=cfg.lists or {}
  cfg.shopping=cfg.shopping or {}
  if A.listName and not cfg.lists[A.listName]then A.listName=nil end
  local name=A.listName or false
  local source=name and cfg.lists[name] or cfg.shopping
  local signature=type(source)=='table' and table.concat(source,'\31') or ''
  if panel.source~=source or panel.listName~=name or panel.signature~=signature or panel.config~=cfg then
   panel.listName,panel.signature,panel.config,panel.source=name,signature,cfg,source
   panel.Set(source,name or 'Favorites',cfg.shoppingTargets and cfg.shoppingTargets[name or ''],cfg.recipeLists and cfg.recipeLists[name])
  end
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
 local cancelling,batch,checkPage,loadingPage
 local function selectEntry(lot)
  selection=lot
  redraw()
 end
 panel=tablePanel(parent,anchor,{{'Item',18,247},{'Qty',276,36},{'Buyout',324,108},
  {'Competitor / item',440,135},{'Status',586,130}},selectEntry,45)
 topText(panel,'Active listings',18,170)
 pageLabel=topText(panel,'',212,283)
 local function changePage(newPage)
  if batch or cancelling or not GetOwnerAuctionItems then return end
  page,selection,offsetAll,loadingPage=newPage,nil,{},true
  StaticPopup_Hide('STORM_UI_MARKET_CANCEL')
  panel.status:SetText('Loading listings…')
  redraw()
  GetOwnerAuctionItems(page)
 end
 local prev=U.Button(panel.card,'Previous',73,function()
  if page>0 then changePage(page-1)end
 end)
 prev:SetPoint('TOPRIGHT',panel.card,'TOPRIGHT',-90,-7)
 local nextPage=U.Button(panel.card,'Next',65,function()
  if GetOwnerAuctionItems and total and (page+1)*(NUM_AUCTION_ITEMS_PER_PAGE or 50)<total then
   changePage(page+1)
  end
 end)
 nextPage:SetPoint('TOPRIGHT',panel.card,'TOPRIGHT',-14,-7)
 local function state(lot)
  local key=A.ListingKey(lot.link)
  local quote=key and selectedQuotes[key]
  if quote and GetTime()-quote.time>1200 then quote=nil end
  local undercut=quote and quote.price and lot.price>0 and quote.price<lot.price/lot.count
  return lot.name,tostring(lot.count),money(lot.price),money(quote and quote.price),
   lot.price<=0 and 'Bid only' or quote and (undercut and 'Undercut' or quote.price and 'Competitive' or 'No buyouts') or 'Unchecked'
 end
 local function buttons()
  local canPage=not batch and not cancelling and GetOwnerAuctionItems
  if canPage and page>0 then prev:Enable() else prev:Disable() end
  if canPage and (page+1)*(NUM_AUCTION_ITEMS_PER_PAGE or 50)<(total or 0) then nextPage:Enable() else nextPage:Disable() end
  if selection and selection.link and not cancelling and not batch then cancel:Enable();compare:Enable();repost:Enable()
  else cancel:Disable();compare:Disable();repost:Disable() end
  checkPage:SetText(batch and 'Stop checking' or 'Check active listings')
  if batch or not cancelling and offsetAll and #offsetAll>0 then checkPage:Enable()else checkPage:Disable()end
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
  if loadingPage then loadingPage=nil;panel.status:SetText('')end
  redraw()
 end
 local confirm='STORM_UI_MARKET_CANCEL'
 StaticPopupDialogs[confirm]={text='Cancel %s?',button1=YES,button2=NO,timeout=0,hideOnEscape=1,
  OnAccept=function(_,lot)
   if not (lot and panel:IsVisible() and selection==lot and not cancelling and not batch) then return end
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
 local function check(lots)
  if batch then A.CancelPriceRefresh();return end
  if cancelling or not lots then return end
  local refs,variants={},{}
  for _,lot in ipairs(lots)do
   local key=A.ListingKey(lot.link)
   if key and lot.price>0 and not variants[key]then
    refs[#refs+1]={name=lot.name,link=lot.link}
    variants[key]=P.Key(lot.link)
   end
  end
  if #refs==0 then panel.status:SetText('No resolved buyout listings on this page.');return end
  local token={}
  batch=token
  local ok,reason=A.QueuePriceRefresh(refs,'Active listings',function(summary)
   if batch~=token then return end
   batch=nil
   if not panel:IsVisible()then return end
   local done=0
   for _,result in ipairs(summary.results)do
    if result.competitors then
     local key=P.Key(result.item)
     for variant,base in pairs(variants)do
      if key==base then
       selectedQuotes[variant]={price=result.competitors[variant],time=GetTime()}
       done=done+1
      end
     end
    end
   end
   panel.status:SetText(('Checked %d of %d variants · %s'):format(done,#refs,
    done==#refs and 'Lowest competitor buyout per item' or 'Partial results · unchecked prices are unknown'))
   redraw()
  end,true)
  if not ok then batch=nil;panel.status:SetText(reason or 'The auction house is busy.')
  elseif batch then
   for key in pairs(variants)do selectedQuotes[key]=nil end
   panel.status:SetText(('Checking %d variants on this page…'):format(#refs))
  end
  redraw()
 end
 compare=button(panel,'Check competition',143,130,9,function()if selection then check({selection})end end)
 checkPage=button(panel,'Check active listings',163,438,9,function()check(offsetAll)end)
 U.Tip(checkPage,'Compare each distinct buyout listing on this page. Excludes your own auctions. Stops when you leave My Auctions.')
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
  if batch then batch=nil;A.CancelPriceRefresh()end
  selectedQuotes={}
 end)
 return panel
end

local function activitySummary(t)
 local function coins(n) return n==0 and '0c' or money(n) end
 local net=t.net and ((t.net<0 and '|cffff9185-' or t.net>0 and '|cff85e6a5+' or '|cffffffff')..coins(math.abs(t.net))..'|r')
 local balance=net and ('Net  '..net) or (t.unknown..' missing amounts')
 return ('Bought (%d)  %s     Sold (%d)  %s     %s%s'):format(
  t.bought,coins(t.spent),t.sold,coins(t.earned),balance,t.expired>0 and ('     Expired  '..t.expired) or '')
end
local function pricesPanel(parent,anchor,inMarket)
 local draw,panel,query,selected,historyButton,refreshButton,deButton,autoButton,watchButton,which
 local refreshStatus
 which='Market estimates'
 local function selectEntry(entry) selected=entry;draw() end
 panel=tablePanel(parent,anchor,{{'Item',18,253},{'Price',282,129},{'Source',425,145},{'Seen',587,125}},selectEntry,45)
 query=edit(panel,'Filter items',225,18,-7,function() selected=nil;refreshStatus=nil;if draw then draw(true) end end)
 local modes=E.UISearch.NativeDropdown(panel.card,inMarket and 'StormUIMarketHistory' or 'StormUIOfflineHistory',which,154,function(self)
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
 local receipts,totals,receiptFilter
 draw=function(reset)
  local phrase=query:GetText()
  if J and (reset or receiptFilter~=phrase) then
   receipts,totals=J.Find(phrase)
   receiptFilter=phrase
  end
  local data=which=='Market estimates' and P.Find(phrase) or receipts or {}
  panel.Draw(data,format,selected,reset)
  if selected and selected.history and #selected.history>0 then historyButton:Enable() else historyButton:Disable() end
  if refreshButton then
   if selected and not selected.kind then refreshButton:Enable() else refreshButton:Disable() end
  end
  if deButton then deButton:SetText(selected and selected.link and 'Refresh item DE prices' or 'Refresh bag DE prices') end
  local message=which=='Market estimates' and 'Listing estimates per item · Select a row to see its daily history.'
   or 'Completed auction mail · Sold amounts show proceeds after fees.'
  if #data==0 then message='Nothing recorded for this filter.' end
  if totals and #receipts>0 then message=activitySummary(totals) end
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
 panel:SetScript('OnEvent',function() receiptFilter=nil;draw() end)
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
  local control=U.Button(parent,title,width,function() A.SetMode(mode) end)
  if previous then control:SetPoint('LEFT',previous,'RIGHT',5,0)
  else control:SetPoint('TOPLEFT',parent,'TOPLEFT',85,-38) end
  previous=control
  A.extraModes[mode]=control
 end
end

function A.OpenShoppingItems(items,label)
 if not E.ModuleEnabled('auctions') then return false,'Enable Auction House in Storm UI to use recipe shopping.' end
 local prepared=prepare(items)
 if #prepared==0 then return false,'There are no items to add to Shopping.' end
 -- Keep normal search strings for the Buy tab and watch scan. The per-list
 -- metadata lets Shopping recover exact materials even with a cold item cache.
 local cfg=E.Settings('auctions')
 cfg.lists=cfg.lists or {}
 cfg.recipeLists=cfg.recipeLists or {}
 cfg.shoppingTargets=cfg.shoppingTargets or {}
 label=label and label~=''and label or 'Crafting materials'
 local name,index=label,1
 while name=='Favorites'or cfg.lists[name]and (not cfg.recipeLists[name]or cfg.recipeLists[name].recipe~=label)do
  name=label..(index==1 and ' (recipe)'or ' (recipe '..index..')')
  index=index+1
 end
 local previous,oldTargets=cfg.recipeLists[name],cfg.shoppingTargets[name]
 local list,metadata,targets={},{recipe=label},{}
 for _,entry in ipairs(prepared)do
  local key='search:'..entry.name:lower()
  if not metadata[key]then list[#list+1]=entry.name end
  metadata[key]={id=entry.id,link=entry.suffix and entry.suffix~=0 and entry.link or nil,quantity=entry.quantity}
  targets[key]=entry.targetStock
 end
 -- Leave any personal searches added to this recipe's list in place.
 for _,term in ipairs(cfg.lists[name]or {})do
  local key='search:'..term:lower()
  if not previous[key]and not metadata[key]then
   list[#list+1]=term
   targets[key]=oldTargets and oldTargets[key]
  end
 end
 cfg.lists[name],cfg.recipeLists[name],cfg.shoppingTargets[name]=list,metadata,targets
 A.listName=name
 if A.Show and A.Show() and A.extraPanels and A.SetMode then
  if A.SetMode('shopping') then
   A.extraPanels.shopping.Restore()
   return true
  end
 end
 return true,'Saved '..name..' in Market → Shopping for your next auction visit.'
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
